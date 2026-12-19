(* Procerion WAGO MP-Bus 0.4.0 / MIT
   Belimo MP damper or linear actuator, through FB_MPBUS_MASTER. One block per MP address 1..8.

   While Enable is TRUE the block writes Setpoint (percent) and reads the position and the error
   state every PollTime. Commands: 37 set relative setpoint (percent x 100, high byte first),
   41 read position, 14 override (Override 0 normal, 1 open, 2 close; sent when it changes),
   26 read error state, 29 reset error state (Reset, rising edge). Error bits from command 26:
   Hunting (bit 0), ControlRangeIncreased (bit 1), MechanicalOverload (bit 2), as for the VAV
   controller; check them against the actuator's documentation.

   Statically checked against the command field reference, not yet verified with a real
   actuator. Ready: the last poll went through without errors. ErrorId: 2 timeout, 3 module
   error, 4 master off, 7 device error (number in ErrorCode), 10 Address not 1..8,
   11 Override not 0..2. *)
FUNCTION_BLOCK FB_MPBUS_DAMPER
VAR_IN_OUT
    Master : FB_MPBUS_MASTER;
END_VAR
VAR_INPUT
    Enable : BOOL := FALSE;
    Address : INT := 1;
    PollTime : TIME := T#5s;
    Setpoint : REAL := 0.0;
    Override : INT := 0;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Position : REAL := 0.0;
    Hunting : BOOL := FALSE;
    ControlRangeIncreased : BOOL := FALSE;
    MechanicalOverload : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ErrorCode : INT := 0;
END_VAR
VAR
    EnableOld : BOOL := FALSE;
    ResetOld : BOOL := FALSE;
    NeedReset : BOOL := FALSE;
    ModeSent : INT := -1;
    RetryMode : BOOL := FALSE;
    PollStep : INT := 0;
    PollOk : BOOL := TRUE;
    ElapsedMs : REAL := 0.0;
    Job : INT := 0;
    Waiting : BOOL := FALSE;
    Sent : INT := 0;
    Slot : INT := 1; (* always a valid slot: ST evaluates both sides of AND *)
    Value : DINT := 0;
    Flags : BYTE := 0;
    Result : INT := 0;
    a : INT;
    i : INT;
END_VAR

IF NOT Enable THEN
    Ready := FALSE;
    Busy := FALSE;
    Job := 0;
    Waiting := FALSE;
    PollStep := 0;
ELSE
    IF NOT EnableOld THEN
        ModeSent := -1;
        PollStep := 0;
        ElapsedMs := DINT_TO_REAL(TIME_TO_DINT(PollTime));
        Error := FALSE;
        ErrorId := 0;
        ErrorCode := 0;
    END_IF;
    IF Reset AND NOT ResetOld THEN
        NeedReset := TRUE;
        Error := FALSE;
        ErrorId := 0;
        ErrorCode := 0;
    END_IF;
    ElapsedMs := ElapsedMs + DINT_TO_REAL(TIME_TO_DINT(Master.CycleTime));

    IF (Address < 1) OR (Address > 8) OR (Override < 0) OR (Override > 2) THEN
        Error := TRUE;
        IF (Address < 1) OR (Address > 8) THEN
            ErrorId := 10;
        ELSE
            ErrorId := 11;
        END_IF;
        Ready := FALSE;
        Job := 0;
        Waiting := FALSE;
    ELSIF Job = 0 THEN
        IF NeedReset THEN
            Job := 9;
        ELSIF Override <> ModeSent THEN
            Job := 1;
        ELSIF PollStep > 0 THEN
            IF PollStep = 1 THEN
                Job := 2;
            ELSIF PollStep = 2 THEN
                Job := 3;
            ELSE
                Job := 8;
            END_IF;
        ELSIF ElapsedMs >= DINT_TO_REAL(TIME_TO_DINT(PollTime)) THEN
            ElapsedMs := 0.0;
            PollStep := 1;
            PollOk := TRUE;
            Job := 2;
            IF RetryMode THEN
                ModeSent := -1;
                RetryMode := FALSE;
            END_IF;
        END_IF;
        Slot := Address;
        Waiting := FALSE;
    END_IF;

    IF (Job <> 0) AND NOT Waiting AND NOT Master.JobPending[Slot] THEN
        FOR i := 2 TO 7 DO
            Master.JobField[Slot, i] := 0;
        END_FOR;
        a := 1;
        IF Job = 1 THEN
            Master.JobField[Slot, 1] := 14;
            Master.JobField[Slot, 2] := INT_TO_BYTE(Override);
            a := 2;
        ELSIF Job = 2 THEN
            Value := REAL_TO_DINT(LIMIT(0.0, Setpoint, 100.0) * 100.0);
            Master.JobField[Slot, 1] := 37;
            Master.JobField[Slot, 2] := DINT_TO_BYTE(Value / 256);
            Master.JobField[Slot, 3] := DINT_TO_BYTE(Value MOD 256);
            a := 3;
        ELSIF Job = 3 THEN
            Master.JobField[Slot, 1] := 41;
        ELSIF Job = 8 THEN
            Master.JobField[Slot, 1] := 26;
        ELSE
            Master.JobField[Slot, 1] := 29;
            Master.JobField[Slot, 2] := 16#FF;
            a := 2;
        END_IF;
        Master.JobField[Slot, 0] := INT_TO_BYTE(((Slot - 1) MOD 4) * 4 + ((Slot - 1) / 4) * 128 + a * 16);
        Sent := Master.JobCount[Slot];
        Master.JobPending[Slot] := TRUE;
        Waiting := TRUE;
    ELSIF (Job <> 0) AND Waiting AND (Master.JobCount[Slot] <> Sent) THEN
        Waiting := FALSE;
        Result := Master.JobError[Slot];
        Value := BYTE_TO_DINT(Master.JobReply[Slot, 2]) * 256 + BYTE_TO_DINT(Master.JobReply[Slot, 3]);
        IF Result <> 0 THEN
            Error := TRUE;
            ErrorId := Result;
            ErrorCode := Master.JobErrorCode[Slot];
            PollOk := FALSE;
            Ready := FALSE;
            IF Job = 1 THEN
                ModeSent := Override;
                RetryMode := TRUE;
            ELSIF Job = 9 THEN
                NeedReset := FALSE;
            END_IF;
        ELSIF Job = 1 THEN
            ModeSent := Override;
        ELSIF Job = 3 THEN
            Position := DINT_TO_REAL(Value) / 100.0;
        ELSIF Job = 8 THEN
            Flags := Master.JobReply[Slot, 2];
            Hunting := (Flags AND 1) <> 0;
            ControlRangeIncreased := (Flags AND 2) <> 0;
            MechanicalOverload := (Flags AND 4) <> 0;
        ELSIF Job = 9 THEN
            NeedReset := FALSE;
        END_IF;
        IF (Job = 2) OR (Job = 3) OR (Job = 8) THEN
            IF (PollStep >= 3) OR (Result <> 0) THEN
                PollStep := 0;
                IF PollOk THEN
                    Ready := TRUE;
                    Error := FALSE;
                    ErrorId := 0;
                    ErrorCode := 0;
                END_IF;
            ELSE
                PollStep := PollStep + 1;
            END_IF;
        END_IF;
        Job := 0;
    END_IF;
    Busy := Job <> 0;
END_IF;
EnableOld := Enable;
ResetOld := Reset;
END_FUNCTION_BLOCK
