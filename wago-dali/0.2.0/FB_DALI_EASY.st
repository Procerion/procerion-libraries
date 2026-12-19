(* Procerion WAGO DALI 0.2.0 / MIT
   DALI Multi-Master 753-647 in "Easy mode" on the WAGO K-bus, written from the process image
   description in the module manual. No WAGO library code is used. The DALI line must already
   be addressed (short addresses 0..63, groups); the module's factory default is Easy mode.

   Inputs/Outputs are the module's 24 bytes in the process image, for example
     DaliIn AT %IB88 : ARRAY[0..23] OF BYTE;  DaliOut AT %QB32 : ARRAY[0..23] OF BYTE;
   (addresses from the K-bus table the runtime prints at start).

   Easy mode works like push buttons: a short press (< 500 ms) switches, a long press dims.
   Output bits per target: short address n: byte 2 + n / 4, bits A = (n MOD 4) * 2 and B = A + 1;
   group g: byte 18 + g / 4, same bits; broadcast: byte 0 (bit 0 ON, 1 OFF, 2 ON/OFF and dim);
   scene s: byte 22 + s / 8, bit s MOD 8. Input bits: A = ON, B = error, for addresses and
   groups; byte 0 bit 0 = two-button mode, bit 2 = broadcast ON.

   Command (rising edge of Execute): 1 ON, 2 OFF, 3 TOGGLE, 4 BRIGHTER, 5 DARKER, 6 SCENE.
   Target: 0..63 short address, 64..79 group 0..15, 80 broadcast. Scene: 0..15 (Command 6).
   BRIGHTER/DARKER hold the button for DimTime (at least 0.6 s). In one-button mode (set with
   the WAGO DALI Configurator) the module alternates the dim direction itself, and ON/OFF of a
   short address use the status to decide whether to press. TwoButtonMode shows the mode.
   One command at a time: Busy until the button is released and a pause has passed, then Done
   for one call. ErrorId: 1 Target, 2 Command, 3 Scene, 4 CycleTime, 5 Execute while Busy.
   WatchdogPeriod > 0 toggles the module watchdog bit (byte 0 bit 4) at that period; the
   watchdog itself is off by default and is set up with the DALI Configurator.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_DALI_EASY
VAR_IN_OUT
    Inputs : ARRAY[0..23] OF BYTE;
    Outputs : ARRAY[0..23] OF BYTE;
END_VAR
VAR_INPUT
    Execute : BOOL := FALSE;
    Command : INT := 0;
    Target : INT := 0;
    Scene : INT := 0;
    DimTime : TIME := T#1s;
    CycleTime : TIME := T#10ms;
    WatchdogPeriod : TIME := T#0s;
END_VAR
VAR_OUTPUT
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    TwoButtonMode : BOOL := FALSE;
    BroadcastOn : BOOL := FALSE;
    On : ARRAY[0..63] OF BOOL;
    Failure : ARRAY[0..63] OF BOOL;
    GroupOn : ARRAY[0..15] OF BOOL;
    GroupFailure : ARRAY[0..15] OF BOOL;
END_VAR
VAR
    DimTimeS : REAL;
    CycleTimeS : REAL;
    WatchdogPeriodS : REAL;
    Image : ARRAY[0..23] OF BYTE;
    ExecuteOld : BOOL := FALSE;
    PressByte : INT := -1;
    PressMask : BYTE := 0;
    HoldS : REAL := 0.0;
    PauseS : REAL := 0.0;
    ElapsedS : REAL := 0.0;
    Pressed : BOOL := FALSE;
    WatchdogS : REAL := 0.0;
    WatchdogBit : BOOL := FALSE;
    ByteIndex : INT;
    BitA : INT;
    Bit : INT;
    UseB : BOOL;
    Skip : BOOL;
    Cmd : INT;
    IsOn : BOOL;
    i : INT;
END_VAR

(* TIME inputs as REAL seconds. *)
DimTimeS := TIME_TO_REAL(DimTime) / 1000.0;
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
WatchdogPeriodS := TIME_TO_REAL(WatchdogPeriod) / 1000.0;
Done := FALSE;
Error := FALSE;
ErrorId := 0;

(* Status from the inputs. *)
TwoButtonMode := (Inputs[0] AND 1) <> 0;
BroadcastOn := (Inputs[0] AND 4) <> 0;
FOR i := 0 TO 63 DO
    ByteIndex := 2 + i / 4;
    BitA := (i MOD 4) * 2;
    On[i] := (SHR(Inputs[ByteIndex], BitA) AND 1) <> 0;
    Failure[i] := (SHR(Inputs[ByteIndex], BitA + 1) AND 1) <> 0;
END_FOR;
FOR i := 0 TO 15 DO
    ByteIndex := 18 + i / 4;
    BitA := (i MOD 4) * 2;
    GroupOn[i] := (SHR(Inputs[ByteIndex], BitA) AND 1) <> 0;
    GroupFailure[i] := (SHR(Inputs[ByteIndex], BitA + 1) AND 1) <> 0;
END_FOR;

IF CycleTimeS <= 0.0 THEN
    Error := TRUE;
    ErrorId := 4;
    Busy := FALSE;
    Pressed := FALSE;
    PressByte := -1;
ELSIF Execute AND NOT ExecuteOld THEN
    IF Busy THEN
        Error := TRUE;
        ErrorId := 5;
    ELSIF (Target < 0) OR (Target > 80) THEN
        Error := TRUE;
        ErrorId := 1;
    ELSIF (Command < 1) OR (Command > 6) THEN
        Error := TRUE;
        ErrorId := 2;
    ELSIF (Command = 6) AND ((Scene < 0) OR (Scene > 15)) THEN
        Error := TRUE;
        ErrorId := 3;
    ELSE
        (* Which button, and for how long. *)
        Cmd := Command;
        Skip := FALSE;
        UseB := FALSE;
        HoldS := 0.1;
        IF Cmd = 6 THEN
            ByteIndex := 22 + Scene / 8;
            Bit := Scene MOD 8;
        ELSIF Target = 80 THEN
            ByteIndex := 0;
            IF Cmd = 1 THEN
                Bit := 0;
            ELSIF Cmd = 2 THEN
                Bit := 1;
            ELSIF Cmd = 3 THEN
                IF BroadcastOn THEN
                    Bit := 1;
                ELSE
                    Bit := 0;
                END_IF;
            ELSE
                Bit := 2;
            END_IF;
        ELSE
            IF Target < 64 THEN
                ByteIndex := 2 + Target / 4;
                BitA := (Target MOD 4) * 2;
                IsOn := On[Target];
            ELSE
                ByteIndex := 18 + (Target - 64) / 4;
                BitA := ((Target - 64) MOD 4) * 2;
                IsOn := GroupOn[Target - 64];
            END_IF;
            IF Cmd = 3 THEN
                (* TOGGLE: ON or OFF from the status. *)
                IF IsOn THEN
                    Cmd := 2;
                ELSE
                    Cmd := 1;
                END_IF;
            END_IF;
            IF TwoButtonMode THEN
                (* A: short ON, long brighter. B: short OFF, long darker. *)
                UseB := (Cmd = 2) OR (Cmd = 5);
            ELSIF Target >= 64 THEN
                (* Groups, one-button: A short ON/OFF, long dim; B short OFF. *)
                IF Cmd = 1 THEN
                    Skip := IsOn;
                ELSIF Cmd = 2 THEN
                    UseB := TRUE;
                END_IF;
            ELSE
                (* Short addresses, one-button: A toggles; press only if needed. *)
                IF Cmd = 1 THEN
                    Skip := IsOn;
                ELSIF Cmd = 2 THEN
                    Skip := NOT IsOn;
                END_IF;
            END_IF;
            IF UseB THEN
                Bit := BitA + 1;
            ELSE
                Bit := BitA;
            END_IF;
        END_IF;
        IF (Cmd = 4) OR (Cmd = 5) THEN
            HoldS := MAX(DimTimeS, 0.6);
        END_IF;
        IF Skip THEN
            Done := TRUE;
        ELSE
            PressByte := ByteIndex;
            PressMask := SHL(BYTE#1, Bit);
            Pressed := TRUE;
            Busy := TRUE;
            ElapsedS := 0.0;
            PauseS := 0.2;
        END_IF;
    END_IF;
ELSIF Busy THEN
    ElapsedS := ElapsedS + CycleTimeS;
    (* Half a cycle of tolerance: REAL sums of CycleTimeS fall just short. *)
    IF Pressed AND (ElapsedS >= HoldS - CycleTimeS * 0.5) THEN
        Pressed := FALSE;
        ElapsedS := 0.0;
    ELSIF NOT Pressed AND (ElapsedS >= PauseS - CycleTimeS * 0.5) THEN
        Busy := FALSE;
        Done := TRUE;
        PressByte := -1;
    END_IF;
END_IF;
ExecuteOld := Execute;

IF (WatchdogPeriodS > 0.0) AND (CycleTimeS > 0.0) THEN
    WatchdogS := WatchdogS + CycleTimeS;
    IF WatchdogS >= WatchdogPeriodS THEN
        WatchdogS := 0.0;
        WatchdogBit := NOT WatchdogBit;
    END_IF;
END_IF;

(* Outputs: all buttons released except the one being pressed. *)
FOR i := 0 TO 23 DO
    Image[i] := 0;
END_FOR;
IF Pressed AND (PressByte >= 0) THEN
    Image[PressByte] := PressMask;
END_IF;
IF WatchdogBit THEN
    Image[0] := Image[0] OR 16;
END_IF;
FOR i := 0 TO 23 DO
    Outputs[i] := Image[i];
END_FOR;
END_FUNCTION_BLOCK
