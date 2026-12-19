(* Procerion EV chargers 0.2.0 / MIT
   A Vestel EVC04 charger (also sold as Malmbergs EVC04 and under other names) over Modbus TCP,
   after Vestel's «EVC04 Modbus TCP/IP Specification» v1.5: port 502, unit 255, at most one
   Modbus master at a time (so not together with another energy manager). Modbus TCP must be
   turned on in the charger (installer settings, local load management).
   Needs the serial (FB_SERIAL_PORT) and modbus (FB_MODBUS_MASTER) libraries in the project.

     Charger(Enable := TRUE, Address := 'tcp://192.0.2.50:502', CurrentA := Allocation.CurrentA[1]);

   Every Interval the block writes the charging current (register 5004, whole amperes, below
   6 A it writes 0, which pauses the charging) and the alive register (6000 := 1), and reads the
   state, the cable, the fault code, the current and the power; every tenth round also the
   voltages, the meter, the session and the current limits. When the PLC stops writing, the
   charger goes to FailsafeCurrentA after FailsafeTimeout (both written after each connection
   and when they change; 0 A stops the charging if the PLC is gone).

   ReadOnly := TRUE only reads: for a charger an OCPP central system controls (with OCPP on,
   the charger refuses writes to 2000, 2002, 5004 and 6000 with exception 2). Without the alive
   register the charger closes the connection after its failsafe time (20 s), so the block
   closes it itself after RenewAfter (15 s) between two rounds and connects again at once;
   Online stays TRUE through that. CurrentA, FailsafeCurrentA and FailsafeTimeout are not used.

   ReadFunction 4 reads input registers (Vestel's read-only registers); if the charger refuses
   that (exception 1 or 2 on the first read) the block tries holding registers (3) and shows it
   in ReadFunctionUsed.

   Outputs: Online (the last round went through), CarConnected (cable state 2 or 3), Charging,
   State (OCPP: 0 Available, 1 Preparing, 2 Charging, 3 SuspendedEVSE, 4 SuspendedEV,
   5 Finishing, 6 Reserved, 7 Unavailable, 8 Faulted), EquipmentState (0 initializing,
   1 running, 2 fault, 3 disabled, 4 updating), CableState (0 none, 1 cable, 2 vehicle,
   3 vehicle and locked), FaultCode, CurrentL1..L3 (A), VoltageL1..L3 (V), PowerKW, MeterKWh,
   SessionKWh, SessionDuration, SessionMaxA, EvseMinA, EvseMaxA, CableMaxA, WrittenA (what was
   last written to 5004), Error, ErrorId (the Modbus master's: 2 no answer, 3 exception, 4 broken
   answers; 10 + the port's error when the connection is down), ExceptionCode, Failures. *)
FUNCTION_BLOCK FB_VESTEL_EVC04
VAR_INPUT
    Enable : BOOL := TRUE;
    Address : STRING(63) := 'tcp://192.0.2.50:502';
    CurrentA : REAL := 0.0;
    FailsafeCurrentA : INT := 6;
    FailsafeTimeout : TIME := T#20s;
    Interval : TIME := T#1s;
    Timeout : TIME := T#1s;
    ReadFunction : INT := 4;
    ReadOnly : BOOL := FALSE;
    RenewAfter : TIME := T#15s;
END_VAR
VAR_OUTPUT
    Online : BOOL := FALSE;
    CarConnected : BOOL := FALSE;
    Charging : BOOL := FALSE;
    State : INT := 0;
    EquipmentState : INT := 0;
    CableState : INT := 0;
    FaultCode : UDINT := 0;
    CurrentL1 : REAL := 0.0;
    CurrentL2 : REAL := 0.0;
    CurrentL3 : REAL := 0.0;
    VoltageL1 : REAL := 0.0;
    VoltageL2 : REAL := 0.0;
    VoltageL3 : REAL := 0.0;
    PowerKW : REAL := 0.0;
    MeterKWh : LREAL := 0.0;
    SessionKWh : REAL := 0.0;
    SessionDuration : TIME := T#0s;
    SessionMaxA : INT := 0;
    EvseMinA : INT := 0;
    EvseMaxA : INT := 0;
    CableMaxA : INT := 0;
    WrittenA : INT := 0;
    ReadFunctionUsed : INT := 0;
    Rounds : UDINT := 0;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ExceptionCode : INT := 0;
    Failures : UDINT := 0;
END_VAR
VAR
    Port : FB_SERIAL_PORT;
    Bus : FB_MODBUS_MASTER;
    Every : TON;
    Go : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Job : INT := 0;
    Round : UDINT := 0;
    Slow : BOOL := FALSE;
    Setup : BOOL := TRUE;
    SetupCurrent : INT := -1;
    SetupTimeout : TIME := T#0s;
    WasReady : BOOL := FALSE;
    Switched : BOOL := FALSE;
    RoundFailed : BOOL := FALSE;
    Fc : INT;
    Reg : DINT;
    Qty : INT;
    Value : WORD;
    Wanted : INT;
    Seconds : DINT;
    High : UDINT;
    Low : UDINT;
    Both : UDINT;
    Open : TON;
    Renew : BOOL := FALSE;
    Renewing : BOOL := FALSE;
END_VAR

(* The jobs of a round, in order: 1-2 the failsafe settings (after a connection or a change),
   3-4 the current and alive, 5-9 the fast readings, 10-20 the slow ones (every tenth round). *)

(* Read-only: the connection is closed for one call between two rounds before the charger
   closes it, and opened again at once. *)
Open(IN := Port.Ready AND ReadOnly AND (RenewAfter > T#0s), PT := RenewAfter);
Renew := Open.Q AND NOT Busy AND NOT Go;
IF Renew THEN
    Renewing := TRUE;
END_IF;
Port(Enable := Enable AND NOT Renew, Port := Address, Send := Bus.Send, TxData := Bus.TxData, TxCount := Bus.TxCount);
IF Port.Ready AND NOT WasReady THEN
    Setup := TRUE;
END_IF;
IF Port.Ready OR Port.Error OR NOT Enable THEN
    Renewing := FALSE;
END_IF;
WasReady := Port.Ready;
IF (FailsafeCurrentA <> SetupCurrent) OR (FailsafeTimeout <> SetupTimeout) THEN
    Setup := TRUE;
END_IF;
IF ReadFunctionUsed = 0 THEN
    ReadFunctionUsed := ReadFunction;
END_IF;

Wanted := 0;
IF CurrentA >= 6.0 THEN
    Wanted := REAL_TO_INT(TRUNC(MIN(CurrentA, 80.0)));
END_IF;

(* What the next job asks. *)
Fc := ReadFunctionUsed;
Reg := 0;
Qty := 1;
Value := 0;
CASE Job OF
    1: Fc := 6; Reg := 2000; Value := INT_TO_WORD(MAX(FailsafeCurrentA, 0));
    2: Fc := 6; Reg := 2002;
       Seconds := TIME_TO_DINT(FailsafeTimeout) / 1000;
       Value := DINT_TO_WORD(MIN(MAX(Seconds, 0), 65535));
    3: Fc := 6; Reg := 5004; Value := INT_TO_WORD(Wanted);
    4: Fc := 6; Reg := 6000; Value := 1;
    5: Reg := 1000; Qty := 3;
    6: Reg := 1004;
    7: Reg := 1006; Qty := 2;
    8: Reg := 1008;
    9: Reg := 1020; Qty := 2;
    10: Reg := 1010;
    11: Reg := 1012;
    12: Reg := 1014;
    13: Reg := 1016;
    14: Reg := 1018;
    15: Reg := 1036; Qty := 2;
    16: Reg := 1100;
    17: Reg := 1102;
    18: Reg := 1104;
    19: Reg := 1106;
    20: Reg := 1502; Qty := 2;
    21: Reg := 1508; Qty := 2;
END_CASE;
Bus.Values[0] := Value;
Bus(Execute := Go, Tcp := TRUE, Unit := 255, FunctionCode := Fc, Address := Reg, Quantity := Qty,
    Timeout := Timeout, Retries := 1, RxData := Port.RxData, RxCount := Port.RxCount);

Every(IN := NOT Every.Q, PT := Interval);

IF NOT Enable OR NOT Port.Ready THEN
    Go := FALSE;
    Busy := FALSE;
    Job := 0;
    IF NOT Renewing THEN
        Online := FALSE;
    END_IF;
    IF Enable AND Port.Error THEN
        Error := TRUE;
        ErrorId := 10 + DINT_TO_INT(-Port.ErrorId);
    END_IF;
ELSIF Go THEN
    IF Bus.Done OR Bus.Error THEN
        Go := FALSE;
        IF Bus.Done THEN
            High := WORD_TO_UDINT(Bus.Registers[0]);
            Low := WORD_TO_UDINT(Bus.Registers[1]);
            Both := High * 65536 + Low;
            CASE Job OF
                1: SetupCurrent := FailsafeCurrentA;
                2: SetupTimeout := FailsafeTimeout; Setup := FALSE;
                3: WrittenA := Wanted;
                5: State := WORD_TO_INT(Bus.Registers[0]);
                   Charging := Bus.Registers[1] = 1;
                   EquipmentState := WORD_TO_INT(Bus.Registers[2]);
                6: CableState := WORD_TO_INT(Bus.Registers[0]);
                   CarConnected := CableState >= 2;
                7: FaultCode := Both;
                8: CurrentL1 := UDINT_TO_REAL(High) / 1000.0;
                9: PowerKW := UDINT_TO_REAL(Both) / 1000.0;
                10: CurrentL2 := UDINT_TO_REAL(High) / 1000.0;
                11: CurrentL3 := UDINT_TO_REAL(High) / 1000.0;
                12: VoltageL1 := UDINT_TO_REAL(High);
                13: VoltageL2 := UDINT_TO_REAL(High);
                14: VoltageL3 := UDINT_TO_REAL(High);
                15: MeterKWh := UDINT_TO_LREAL(Both) / 10.0;
                16: SessionMaxA := WORD_TO_INT(Bus.Registers[0]);
                17: EvseMinA := WORD_TO_INT(Bus.Registers[0]);
                18: EvseMaxA := WORD_TO_INT(Bus.Registers[0]);
                19: CableMaxA := WORD_TO_INT(Bus.Registers[0]);
                20: SessionKWh := UDINT_TO_REAL(Both) / 1000.0;
                21: SessionDuration := DINT_TO_TIME(UDINT_TO_DINT(MIN(Both, 2000000)) * 1000);
            END_CASE;
        ELSE
            ErrorId := Bus.ErrorId;
            ExceptionCode := Bus.ExceptionCode;
            Failures := Failures + 1;
            IF (Job = 5) AND (Bus.ErrorId = 3) AND ((Bus.ExceptionCode = 1) OR (Bus.ExceptionCode = 2))
                AND NOT Switched THEN
                (* The charger keeps these as holding registers: ask again with function 3. *)
                Switched := TRUE;
                IF ReadFunctionUsed = 4 THEN
                    ReadFunctionUsed := 3;
                ELSE
                    ReadFunctionUsed := 4;
                END_IF;
                Job := Job - 1;
            ELSE
                RoundFailed := TRUE;
                IF Bus.ErrorId = 2 THEN
                    (* No answer: leave the rest of the round, alive is tried again next round. *)
                    Job := 99;
                END_IF;
            END_IF;
        END_IF;
        (* The next job of this round. *)
        Job := Job + 1;
        IF (Job = 1) AND NOT Setup THEN
            Job := 3;
        END_IF;
        IF (Job = 2) AND NOT Setup THEN
            Job := 3;
        END_IF;
        IF ReadOnly AND (Job < 5) THEN
            Job := 5;
        END_IF;
        IF (Job > 9) AND NOT Slow THEN
            Job := 99;
        END_IF;
        IF Job > 21 THEN
            Job := 0;
            Busy := FALSE;
            Rounds := Rounds + 1;
            Online := NOT RoundFailed;
            Error := RoundFailed;
            IF NOT RoundFailed THEN
                ErrorId := 0;
                ExceptionCode := 0;
            END_IF;
        END_IF;
    END_IF;
ELSIF Busy THEN
    (* One call with Execute FALSE between two jobs, so the master sees a new edge. *)
    Go := TRUE;
ELSIF Every.Q OR (Round = 0) THEN
    Round := Round + 1;
    Slow := (Round MOD 10) = 1;
    RoundFailed := FALSE;
    Busy := TRUE;
    Go := TRUE;
    IF ReadOnly THEN
        Job := 5;
    ELSIF Setup THEN
        Job := 1;
    ELSE
        Job := 3;
    END_IF;
END_IF;
END_FUNCTION_BLOCK
