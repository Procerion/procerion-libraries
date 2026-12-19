(* Procerion Foundation 0.7.0 / MIT
   Explicit sampled elapsed seconds; Enable credits the current call.
   Reset precedes Restore; neither operation also counts a cycle.
   Save TotalSeconds/FractionS together externally; restore with Enable FALSE.
   No automatic persistent storage or clock access. Non-retentive instance.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_RUNTIME_COUNTER
VAR_INPUT
    Enable : BOOL := FALSE;
    CycleTime : TIME := T#10ms;
    Reset : BOOL := FALSE;
    Restore : BOOL := FALSE;
    SavedSeconds : DINT := 0;
    SavedFractionS : REAL := 0.0;
END_VAR
VAR_OUTPUT
    TotalSeconds : DINT := 0;
    FractionS : REAL := 0.0;
    Hours : REAL := 0.0;
    Valid : BOOL := FALSE;
    Overflow : BOOL := FALSE;
    Running : BOOL := FALSE;
END_VAR
VAR
    CycleTimeS : REAL;
    Fraction : LREAL := 0.0;
    NextFraction : LREAL;
    WholeSeconds : LREAL;
    CarrySeconds : DINT;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
Running := FALSE;
Valid := (CycleTimeS > 0.0) AND (ABS(CycleTimeS) <= RealLimit);
IF Valid THEN
    IF Reset THEN
        TotalSeconds := 0;
        Fraction := 0.0;
        Overflow := FALSE;
    ELSIF Restore THEN
        IF (SavedSeconds >= 0) AND (SavedFractionS >= 0.0) AND (SavedFractionS < 1.0) THEN
            TotalSeconds := SavedSeconds;
            Fraction := SavedFractionS;
            Overflow := FALSE;
        ELSE
            Valid := FALSE;
        END_IF;
    ELSIF Overflow THEN
        Valid := FALSE;
    ELSIF Enable THEN
        NextFraction := Fraction + CycleTimeS;
        WholeSeconds := TRUNC(NextFraction);
        IF WholeSeconds > DINT_TO_LREAL(2147483647 - TotalSeconds) THEN
            TotalSeconds := 2147483647;
            Fraction := 0.0;
            Overflow := TRUE;
            Valid := FALSE;
        ELSIF NextFraction <= Fraction THEN
            Valid := FALSE;
        ELSE
            CarrySeconds := LREAL_TO_DINT(WholeSeconds);
            TotalSeconds := TotalSeconds + CarrySeconds;
            Fraction := NextFraction - WholeSeconds;
            Running := TRUE;
        END_IF;
    END_IF;
END_IF;
(* Keep checkpoint fraction strictly below 1 despite REAL rounding. *)
FractionS := MIN(LREAL_TO_REAL(Fraction), 0.99999994);
Hours := LREAL_TO_REAL((DINT_TO_LREAL(TotalSeconds) + Fraction) / 3600.0);
END_FUNCTION_BLOCK
