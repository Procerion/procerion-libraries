(* Procerion Energy - EV charging 0.1.0 / MIT
   Shares the power the grid connection has left between up to 8 chargers (IEC 61851 mode 3:
   a charger is given a current between its minimum and its maximum, or 0 = pause).

   The power for the chargers is GridLimitKW minus the rest of the building's load, where the
   rest is the measured grid import GridPowerKW (+ import, - export, the chargers included)
   minus what the chargers draw now (ChargerKW). When GridValid is FALSE (no fresh meter value,
   for example HanOk from the energy metering template), FallbackKW is used instead.

   Chargers with a car that wants power (Connected) are taken in order of Priority (lower
   first), the ones already charging before the others of the same priority, then by number.
   Each gets its minimum while the power lasts; one whose minimum does not fit is paused. What
   is left is shared equally among the charging ones, each up to its maximum.
   A paused charger starts again only after RestartDelay (cars and chargers do not like to be
   switched on and off); a car that is newly connected starts at once.

   Per charger: Phases 1 or 3 (0 = 3), MinCurrentA (0 = 6 A), MaxCurrentA (0 = 16 A), all in
   amperes per phase at VoltageV (phase to neutral). Call once per cycle; CycleTime is the
   task's cycle.

   Outputs: CurrentA (the setpoint to send, 0 = pause), Charging, PowerKW (what was given),
   AvailableKW (for the chargers), AllocatedKW, OtherLoadKW, SpareKW (left over), Waiting
   (connected but paused), Valid, ErrorId (1 Count, 2 a charger's phases or currents,
   3 GridLimitKW, FallbackKW, VoltageV or CycleTime). *)
FUNCTION_BLOCK FB_EV_POWER_ALLOCATION
VAR_INPUT
    Enable : BOOL := TRUE;
    GridLimitKW : REAL := 0.0;
    GridPowerKW : REAL := 0.0;
    GridValid : BOOL := TRUE;
    FallbackKW : REAL := 0.0;
    Count : INT := 0;
    Connected : ARRAY[1..8] OF BOOL;
    ChargerKW : ARRAY[1..8] OF REAL;
    Phases : ARRAY[1..8] OF INT;
    MinCurrentA : ARRAY[1..8] OF REAL;
    MaxCurrentA : ARRAY[1..8] OF REAL;
    Priority : ARRAY[1..8] OF INT;
    VoltageV : REAL := 230.0;
    RestartDelay : TIME := T#60s;
    CycleTime : TIME := T#100ms;
END_VAR
VAR_OUTPUT
    CurrentA : ARRAY[1..8] OF REAL;
    Charging : ARRAY[1..8] OF BOOL;
    PowerKW : ARRAY[1..8] OF REAL;
    AvailableKW : REAL := 0.0;
    AllocatedKW : REAL := 0.0;
    OtherLoadKW : REAL := 0.0;
    SpareKW : REAL := 0.0;
    Waiting : INT := 0;
    Valid : BOOL := FALSE;
    ErrorId : INT := 0;
END_VAR
VAR
    Started : BOOL := FALSE;
    PausedMs : ARRAY[1..8] OF DINT;
    WasConnected : ARRAY[1..8] OF BOOL;
    Was : ARRAY[1..8] OF BOOL;
    Admitted : ARRAY[1..8] OF BOOL;
    Full : ARRAY[1..8] OF BOOL;
    Picked : ARRAY[1..8] OF BOOL;
    MinKW : ARRAY[1..8] OF REAL;
    MaxKW : ARRAY[1..8] OF REAL;
    Volts : ARRAY[1..8] OF REAL;
    Lines : INT;
    LowA : REAL;
    HighA : REAL;
    Measured : REAL;
    Left : REAL;
    Share : REAL;
    Open : INT;
    Best : INT;
    Better : BOOL;
    Round : INT;
    Capped : BOOL;
    StepMs : DINT;
    DelayMs : DINT;
    Never : DINT := 2000000000;
    i : INT;
    k : INT;
    n : INT;
END_VAR

IF NOT Started THEN
    FOR i := 1 TO 8 DO
        PausedMs[i] := Never;
    END_FOR;
    Started := TRUE;
END_IF;

(* What the chargers had last call. *)
FOR i := 1 TO 8 DO
    Was[i] := Charging[i];
    CurrentA[i] := 0.0;
    Charging[i] := FALSE;
    PowerKW[i] := 0.0;
    Admitted[i] := FALSE;
    Full[i] := FALSE;
    Picked[i] := FALSE;
    MinKW[i] := 0.0;
    MaxKW[i] := 0.0;
    Volts[i] := 0.0;
END_FOR;
AvailableKW := 0.0;
AllocatedKW := 0.0;
OtherLoadKW := 0.0;
SpareKW := 0.0;
Waiting := 0;
ErrorId := 0;
n := Count;

IF (Count < 0) OR (Count > 8) THEN
    ErrorId := 1;
    n := 0;
ELSIF (GridLimitKW < 0.0) OR (FallbackKW < 0.0) OR (VoltageV <= 0.0) OR (CycleTime <= T#0ms) THEN
    ErrorId := 3;
END_IF;
FOR i := 1 TO n DO
    Lines := Phases[i];
    IF Lines = 0 THEN
        Lines := 3;
    END_IF;
    LowA := MinCurrentA[i];
    IF LowA = 0.0 THEN
        LowA := 6.0;
    END_IF;
    HighA := MaxCurrentA[i];
    IF HighA = 0.0 THEN
        HighA := 16.0;
    END_IF;
    IF ((Lines <> 1) AND (Lines <> 3)) OR (LowA < 0.0) OR (HighA < LowA) THEN
        IF ErrorId = 0 THEN
            ErrorId := 2;
        END_IF;
    ELSE
        Volts[i] := VoltageV * INT_TO_REAL(Lines);
        MinKW[i] := LowA * Volts[i] / 1000.0;
        MaxKW[i] := HighA * Volts[i] / 1000.0;
    END_IF;
END_FOR;
Valid := ErrorId = 0;

IF Valid AND Enable THEN
    Measured := 0.0;
    FOR i := 1 TO n DO
        Measured := Measured + ChargerKW[i];
    END_FOR;
    OtherLoadKW := GridPowerKW - Measured;
    IF GridValid THEN
        AvailableKW := GridLimitKW - OtherLoadKW;
    ELSE
        AvailableKW := FallbackKW;
    END_IF;
    IF AvailableKW < 0.0 THEN
        AvailableKW := 0.0;
    END_IF;
    DelayMs := TIME_TO_DINT(RestartDelay);

    (* The minimum to each, in order. *)
    Left := AvailableKW;
    FOR k := 1 TO n DO
        Best := 0;
        FOR i := 1 TO n DO
            IF NOT Picked[i] THEN
                IF Best = 0 THEN
                    Better := TRUE;
                ELSIF Priority[i] <> Priority[Best] THEN
                    Better := Priority[i] < Priority[Best];
                ELSE
                    Better := Was[i] AND NOT Was[Best];
                END_IF;
                IF Better THEN
                    Best := i;
                END_IF;
            END_IF;
        END_FOR;
        Picked[Best] := TRUE;
        IF Connected[Best] AND (Was[Best] OR (PausedMs[Best] >= DelayMs)) THEN
            IF MinKW[Best] <= Left THEN
                Admitted[Best] := TRUE;
                PowerKW[Best] := MinKW[Best];
                Left := Left - MinKW[Best];
            END_IF;
        END_IF;
    END_FOR;

    (* The rest shared equally, each up to its maximum. *)
    FOR Round := 1 TO 9 DO
        Open := 0;
        FOR i := 1 TO n DO
            IF Admitted[i] AND NOT Full[i] THEN
                Open := Open + 1;
            END_IF;
        END_FOR;
        IF (Open > 0) AND (Left > 0.0) THEN
            Share := Left / INT_TO_REAL(Open);
            Capped := FALSE;
            FOR i := 1 TO n DO
                IF Admitted[i] AND NOT Full[i] THEN
                    IF MaxKW[i] - PowerKW[i] <= Share THEN
                        Left := Left - (MaxKW[i] - PowerKW[i]);
                        PowerKW[i] := MaxKW[i];
                        Full[i] := TRUE;
                        Capped := TRUE;
                    END_IF;
                END_IF;
            END_FOR;
            IF NOT Capped THEN
                FOR i := 1 TO n DO
                    IF Admitted[i] AND NOT Full[i] THEN
                        PowerKW[i] := PowerKW[i] + Share;
                    END_IF;
                END_FOR;
                Left := 0.0;
            END_IF;
        END_IF;
    END_FOR;
    SpareKW := Left;

    FOR i := 1 TO n DO
        IF Admitted[i] THEN
            Charging[i] := TRUE;
            CurrentA[i] := PowerKW[i] * 1000.0 / Volts[i];
            AllocatedKW := AllocatedKW + PowerKW[i];
        ELSIF Connected[i] THEN
            Waiting := Waiting + 1;
        END_IF;
    END_FOR;
END_IF;

(* How long each has been paused; a new car does not wait. *)
StepMs := TIME_TO_DINT(CycleTime);
FOR i := 1 TO 8 DO
    IF (i > n) OR NOT Connected[i] OR NOT WasConnected[i] THEN
        PausedMs[i] := Never;
    ELSIF Charging[i] THEN
        PausedMs[i] := 0;
    ELSIF Was[i] THEN
        PausedMs[i] := 0;
    ELSIF PausedMs[i] < Never - StepMs THEN
        PausedMs[i] := PausedMs[i] + StepMs;
    END_IF;
    WasConnected[i] := (i <= n) AND Connected[i];
END_FOR;
END_FUNCTION_BLOCK
