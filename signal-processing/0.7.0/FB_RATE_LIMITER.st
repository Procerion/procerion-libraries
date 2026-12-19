(* Signal Processing 0.7.0 / MIT. Direct rise/fall limits in units/second.
   One step per enabled call using explicit elapsed CycleTime.
   Zero direction rate holds the value; it never means an unlimited rate.
   Reset sets InitialValue without a step. Disabled calls hold Value.
   First valid call initializes from InitialValue; invalid settings hold state.
   LREAL step arithmetic avoids intermediate REAL overflow. A positive step
   below output REAL resolution is rejected (Valid=FALSE), not accumulated.
   Non-retentive. No clock, network or physical I/O.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_RATE_LIMITER
VAR_INPUT
    Target : REAL := 0.0;
    RisePerS : REAL := 1.0;
    FallPerS : REAL := 1.0;
    CycleTime : TIME := T#10ms;
    InitialValue : REAL := 0.0;
    Enable : BOOL := TRUE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Value : REAL := 0.0;
    Valid : BOOL := FALSE;
    Busy : BOOL := FALSE;
END_VAR
VAR
    CycleTimeS : REAL;
    Initialized : BOOL := FALSE;
    Working : REAL;
    Candidate : REAL;
    StepSize : LREAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
Busy := FALSE;
Valid := (RisePerS >= 0.0) AND (FallPerS >= 0.0) AND (CycleTimeS > 0.0)
    AND (ABS(Target) <= RealLimit) AND (ABS(InitialValue) <= RealLimit)
    AND (RisePerS <= RealLimit) AND (FallPerS <= RealLimit)
    AND (CycleTimeS <= RealLimit);
IF Valid THEN
    Working := Value;
    IF NOT Initialized OR Reset THEN Working := InitialValue; END_IF;
    Candidate := Working;
    IF Enable AND NOT Reset THEN
        IF Working < Target THEN
            StepSize := REAL_TO_LREAL(RisePerS) * REAL_TO_LREAL(CycleTimeS);
            Candidate := LREAL_TO_REAL(MIN(REAL_TO_LREAL(Target), REAL_TO_LREAL(Working) + StepSize));
            IF (RisePerS > 0.0) AND (Candidate = Working) THEN Valid := FALSE; END_IF;
        ELSIF Working > Target THEN
            StepSize := REAL_TO_LREAL(FallPerS) * REAL_TO_LREAL(CycleTimeS);
            Candidate := LREAL_TO_REAL(MAX(REAL_TO_LREAL(Target), REAL_TO_LREAL(Working) - StepSize));
            IF (FallPerS > 0.0) AND (Candidate = Working) THEN Valid := FALSE; END_IF;
        END_IF;
    END_IF;
    IF Valid THEN
        Value := Candidate;
        Initialized := TRUE;
        Busy := Enable AND NOT Reset AND (Value <> Target);
    END_IF;
END_IF;
END_FUNCTION_BLOCK
