(* Foundation 0.5.0 / MIT. Explicit elapsed time, no system clock or I/O.
   Enable starts HIGH immediately, without crediting time on that call.
   Later calls credit CycleTimeS. At most one edge per call; CycleTimeS must
   not exceed either phase duration. Fractional remainder is preserved.
   Reset/disable/invalid timing force LOW without edge pulses and restart.
   Changing OnTimeS/OffTimeS restarts HIGH. Non-retentive instance state. *)
FUNCTION_BLOCK FB_PULSE_GENERATOR
VAR_INPUT
    Enable : BOOL := FALSE;
    OnTimeS : REAL := 0.5;
    OffTimeS : REAL := 0.5;
    CycleTimeS : REAL := 0.01;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Q : BOOL := FALSE;
    Valid : BOOL := FALSE;
    Running : BOOL := FALSE;
    Rising : BOOL := FALSE;
    Falling : BOOL := FALSE;
END_VAR
VAR
    Initialized : BOOL := FALSE;
    PreviousOnS : REAL;
    PreviousOffS : REAL;
    ElapsedS : LREAL := 0.0;
    NextElapsedS : LREAL;
    DurationS : REAL;
    ToleranceS : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR
Rising := FALSE;
Falling := FALSE;
Running := FALSE;
Valid := (OnTimeS > 0.0) AND (OffTimeS > 0.0) AND (CycleTimeS > 0.0)
    AND (OnTimeS <= RealLimit) AND (OffTimeS <= RealLimit)
    AND (CycleTimeS <= OnTimeS) AND (CycleTimeS <= OffTimeS);
IF NOT Valid OR Reset OR NOT Enable THEN
    Q := FALSE;
    Initialized := FALSE;
    ElapsedS := 0.0;
ELSIF NOT Initialized OR (PreviousOnS <> OnTimeS) OR (PreviousOffS <> OffTimeS) THEN
    Rising := NOT Q;
    Q := TRUE;
    Running := TRUE;
    Initialized := TRUE;
    PreviousOnS := OnTimeS;
    PreviousOffS := OffTimeS;
    ElapsedS := 0.0;
ELSE
    IF Q THEN DurationS := OnTimeS; ELSE DurationS := OffTimeS; END_IF;
    ToleranceS := MIN(DurationS * 0.000001, CycleTimeS * 0.0001);
    NextElapsedS := ElapsedS + CycleTimeS;
    IF NextElapsedS <= ElapsedS THEN
        Valid := FALSE;
        Q := FALSE;
        Initialized := FALSE;
        ElapsedS := 0.0;
    ELSE
        Running := TRUE;
        IF NextElapsedS >= DurationS - ToleranceS THEN
            Q := NOT Q;
            Rising := Q;
            Falling := NOT Q;
            ElapsedS := MAX(0.0, NextElapsedS - DurationS);
        ELSE
            ElapsedS := NextElapsedS;
        END_IF;
    END_IF;
END_IF;
END_FUNCTION_BLOCK
