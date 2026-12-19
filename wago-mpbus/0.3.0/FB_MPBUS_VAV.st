(* Procerion WAGO MP-Bus 0.3.0 / MIT
   Belimo VAV controller with the classic VAV profile on the MP-Bus (for example LMV-D3-MP,
   NMV-D3-MP), through FB_MPBUS_MASTER. One block per MP address 1..8.

   While Enable is TRUE the block writes the setpoint and reads the damper position, the
   relative air volume and the error state every PollTime. On Enable it also reads the nominal
   volume flow Vnom and the limits. Commands (command field after the start byte):
     37 set relative setpoint (percent x 100, high byte first)   41 read position
     57 read relative air volume                                 30 read Vnom (first word)
     59 read Vmin/Vmid/Vmax                                      61 write Vmin/Vmid/Vmax
     14 override (0 normal, 1 open, 2 close)                     26 read error state
     29 reset error state (FF)
   Percent values are hundredths on the bus: 50 % is 5000 (13 88). AirVolume, MinAirVolume and
   MaxAirVolume are percent; AirVolumeM3h is AirVolumePct x Vnom / 100.

   SetLimits (rising edge) writes MinAirVolume and MaxAirVolume, with Vmid in the middle;
   ReadLimits (rising edge) reads them back into Vmin/Vmax (they are also read on Enable).
   ManualOpen / ManualClose override the setpoint (open wins); both FALSE is normal operation.
   Reset (rising edge) resets the device's error state. The error bits come from command 26:
   Hunting (bit 0), ControlRangeIncreased (bit 1), MechanicalOverload (bit 2).

   Which range the setpoint refers to (0..100 % of Vnom or of Vmin..Vmax) depends on the device
   profile; see the README. Override codes for min/mid/max are not known, so this block offers
   only open and close. Statically checked against the command field reference, not yet
   verified with a real VAV controller.

   Ready: the last poll went through without errors. ErrorId: 2 timeout, 3 module error,
   4 master off, 7 device error (number in ErrorCode), 10 Address not 1..8, 11 limits invalid
   (MinAirVolume > MaxAirVolume or outside 0..100). *)
FUNCTION_BLOCK FB_MPBUS_VAV
VAR_IN_OUT
    Master : FB_MPBUS_MASTER;
END_VAR
VAR_INPUT
    Enable : BOOL := FALSE;
    Address : INT := 1;
    PollTime : TIME := T#5s;
    AirVolume : REAL := 0.0;
    MinAirVolume : REAL := 0.0;
    MaxAirVolume : REAL := 100.0;
    SetLimits : BOOL := FALSE;
    ReadLimits : BOOL := FALSE;
    ManualOpen : BOOL := FALSE;
    ManualClose : BOOL := FALSE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Position : REAL := 0.0;
    AirVolumePct : REAL := 0.0;
    AirVolumeM3h : REAL := 0.0;
    Vnom : REAL := 0.0;
    Vmin : REAL := 0.0;
    Vmax : REAL := 0.0;
    Hunting : BOOL := FALSE;
    ControlRangeIncreased : BOOL := FALSE;
    MechanicalOverload : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ErrorCode : INT := 0;
END_VAR
VAR
    EnableOld : BOOL := FALSE;
    SetOld : BOOL := FALSE;
    ReadOld : BOOL := FALSE;
    ResetOld : BOOL := FALSE;
    NeedVnom : BOOL := FALSE;
    NeedRead : BOOL := FALSE;
    NeedWrite : BOOL := FALSE;
    NeedReset : BOOL := FALSE;
    Mode : INT := 0;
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
    Low : DINT := 0;
    High : DINT := 0;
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
        NeedVnom := TRUE;
        NeedRead := TRUE;
        ModeSent := -1;
        PollStep := 0;
        ElapsedMs := DINT_TO_REAL(TIME_TO_DINT(PollTime));
        Error := FALSE;
        ErrorId := 0;
        ErrorCode := 0;
    END_IF;
    IF SetLimits AND NOT SetOld THEN
        NeedWrite := TRUE;
    END_IF;
    IF ReadLimits AND NOT ReadOld THEN
        NeedRead := TRUE;
    END_IF;
    IF Reset AND NOT ResetOld THEN
        NeedReset := TRUE;
        Error := FALSE;
        ErrorId := 0;
        ErrorCode := 0;
    END_IF;
    IF ManualOpen THEN
        Mode := 1;
    ELSIF ManualClose THEN
        Mode := 2;
    ELSE
        Mode := 0;
    END_IF;
    ElapsedMs := ElapsedMs + DINT_TO_REAL(TIME_TO_DINT(Master.CycleTime));

    IF (Address < 1) OR (Address > 8) THEN
        Error := TRUE;
        ErrorId := 10;
        Ready := FALSE;
        Job := 0;
        Waiting := FALSE;
    ELSIF Job = 0 THEN
        (* The next job: one-off requests first, then the poll cycle. *)
        IF NeedReset THEN
            Job := 9;
        ELSIF Mode <> ModeSent THEN
            Job := 1;
        ELSIF NeedWrite THEN
            NeedWrite := FALSE;
            IF (MinAirVolume < 0.0) OR (MaxAirVolume > 100.0) OR (MinAirVolume > MaxAirVolume) THEN
                Error := TRUE;
                ErrorId := 11;
            ELSE
                Job := 7;
            END_IF;
        ELSIF NeedVnom THEN
            Job := 5;
        ELSIF NeedRead THEN
            Job := 6;
        ELSIF PollStep > 0 THEN
            IF PollStep = 1 THEN
                Job := 2;
            ELSIF PollStep = 2 THEN
                Job := 3;
            ELSIF PollStep = 3 THEN
                Job := 4;
            ELSE
                Job := 8;
            END_IF;
        ELSIF ElapsedMs >= DINT_TO_REAL(TIME_TO_DINT(PollTime)) THEN
            ElapsedMs := 0.0;
            PollStep := 1;
            PollOk := TRUE;
            Job := 2;
            (* What failed before is tried again once per poll cycle. *)
            IF RetryMode THEN
                ModeSent := -1;
                RetryMode := FALSE;
            END_IF;
            IF Vnom = 0.0 THEN
                NeedVnom := TRUE;
            END_IF;
        END_IF;
        Slot := Address;
        Waiting := FALSE;
    END_IF;

    IF (Job <> 0) AND NOT Waiting AND NOT Master.JobPending[Slot] THEN
        (* Command field: start byte, command, parameters. *)
        FOR i := 2 TO 7 DO
            Master.JobField[Slot, i] := 0;
        END_FOR;
        a := 1;
        IF Job = 1 THEN
            Master.JobField[Slot, 1] := 14;
            Master.JobField[Slot, 2] := INT_TO_BYTE(Mode);
            a := 2;
        ELSIF Job = 2 THEN
            Value := REAL_TO_DINT(LIMIT(0.0, AirVolume, 100.0) * 100.0);
            Master.JobField[Slot, 1] := 37;
            Master.JobField[Slot, 2] := DINT_TO_BYTE(Value / 256);
            Master.JobField[Slot, 3] := DINT_TO_BYTE(Value MOD 256);
            a := 3;
        ELSIF Job = 3 THEN
            Master.JobField[Slot, 1] := 41;
        ELSIF Job = 4 THEN
            Master.JobField[Slot, 1] := 57;
        ELSIF Job = 5 THEN
            Master.JobField[Slot, 1] := 30;
        ELSIF Job = 6 THEN
            Master.JobField[Slot, 1] := 59;
        ELSIF Job = 7 THEN
            Low := REAL_TO_DINT(MinAirVolume * 100.0);
            High := REAL_TO_DINT(MaxAirVolume * 100.0);
            Value := (Low + High) / 2;
            Master.JobField[Slot, 1] := 61;
            Master.JobField[Slot, 2] := DINT_TO_BYTE(Low / 256);
            Master.JobField[Slot, 3] := DINT_TO_BYTE(Low MOD 256);
            Master.JobField[Slot, 4] := DINT_TO_BYTE(Value / 256);
            Master.JobField[Slot, 5] := DINT_TO_BYTE(Value MOD 256);
            Master.JobField[Slot, 6] := DINT_TO_BYTE(High / 256);
            Master.JobField[Slot, 7] := DINT_TO_BYTE(High MOD 256);
            a := 7;
        ELSIF Job = 8 THEN
            Master.JobField[Slot, 1] := 26;
        ELSE
            Master.JobField[Slot, 1] := 29;
            Master.JobField[Slot, 2] := 16#FF;
            a := 2;
        END_IF;
        (* a is now the length L; the start byte carries it with the address. *)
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
        ELSIF Job = 1 THEN
            ModeSent := Mode;
        ELSIF Job = 3 THEN
            Position := DINT_TO_REAL(Value) / 100.0;
        ELSIF Job = 4 THEN
            AirVolumePct := DINT_TO_REAL(Value) / 100.0;
            AirVolumeM3h := AirVolumePct * Vnom / 100.0;
        ELSIF Job = 5 THEN
            Vnom := DINT_TO_REAL(Value);
            NeedVnom := FALSE;
        ELSIF Job = 6 THEN
            Vmin := DINT_TO_REAL(Value) / 100.0;
            Vmax := DINT_TO_REAL(BYTE_TO_DINT(Master.JobReply[Slot, 6]) * 256
                + BYTE_TO_DINT(Master.JobReply[Slot, 7])) / 100.0;
            NeedRead := FALSE;
        ELSIF Job = 7 THEN
            NeedRead := TRUE;
        ELSIF Job = 8 THEN
            Flags := Master.JobReply[Slot, 2];
            Hunting := (Flags AND 1) <> 0;
            ControlRangeIncreased := (Flags AND 2) <> 0;
            MechanicalOverload := (Flags AND 4) <> 0;
        ELSIF Job = 9 THEN
            NeedReset := FALSE;
        END_IF;
        (* A failed one-off request is not repeated at once; the poll cycle goes on. *)
        IF Result <> 0 THEN
            IF Job = 1 THEN
                ModeSent := Mode;
                RetryMode := TRUE;
            ELSIF Job = 5 THEN
                NeedVnom := FALSE;
            ELSIF Job = 6 THEN
                NeedRead := FALSE;
            ELSIF Job = 9 THEN
                NeedReset := FALSE;
            END_IF;
        END_IF;
        IF (Job >= 2) AND (Job <= 4) OR (Job = 8) THEN
            IF (PollStep >= 4) OR (Result <> 0) THEN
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
SetOld := SetLimits;
ReadOld := ReadLimits;
ResetOld := Reset;
END_FUNCTION_BLOCK
