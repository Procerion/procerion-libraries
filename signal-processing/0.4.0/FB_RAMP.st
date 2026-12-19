(* Procerion Signal Processing 0.3.0 / MIT
   Rates: Span / UpTimeS and Span / DownTimeS, in units per second.
   CycleTimeS is caller-supplied elapsed time in seconds, not an internal clock.
   Zero direction time jumps to Target. Reset writes InitialValue without a step.
   First valid non-reset call starts from InitialValue and takes one step.
   Invalid parameters/rate or a step below REAL resolution: hold Value,
   Valid=FALSE, Busy=FALSE. State is instance-local and non-retentive. *)
FUNCTION_BLOCK FB_RAMP
VAR_INPUT
    Target : REAL := 0.0;
    InitialValue : REAL := 0.0;
    Span : REAL := 100.0;
    UpTimeS : REAL := 10.0;
    DownTimeS : REAL := 5.0;
    CycleTimeS : REAL := 0.1;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Value : REAL := 0.0;
    Valid : BOOL := FALSE;
    Busy : BOOL := FALSE;
END_VAR
VAR
    Initialized : BOOL := FALSE;
    Working : REAL;
    Candidate : REAL;
    StepSize : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

Busy := FALSE;
Valid := (Span > 0.0) AND (UpTimeS >= 0.0) AND (DownTimeS >= 0.0)
    AND (CycleTimeS > 0.0)
    AND (ABS(Target) <= RealLimit) AND (ABS(InitialValue) <= RealLimit)
    AND (ABS(Span) <= RealLimit) AND (ABS(UpTimeS) <= RealLimit)
    AND (ABS(DownTimeS) <= RealLimit) AND (ABS(CycleTimeS) <= RealLimit);
IF Valid THEN
    Working := Value;
    IF NOT Initialized OR Reset THEN
        Working := InitialValue;
    END_IF;
    IF NOT Reset THEN
        IF Working < Target THEN
            IF UpTimeS = 0.0 THEN
                Working := Target;
            ELSE
                StepSize := (Span / UpTimeS) * CycleTimeS;
                Valid := (StepSize > 0.0) AND (ABS(StepSize) <= RealLimit);
                IF Valid THEN
                    Candidate := Working + StepSize;
                    IF Candidate >= Target THEN
                        Working := Target;
                    ELSIF Candidate = Working THEN
                        Valid := FALSE;
                    ELSE
                        Working := Candidate;
                    END_IF;
                END_IF;
            END_IF;
        ELSIF Working > Target THEN
            IF DownTimeS = 0.0 THEN
                Working := Target;
            ELSE
                StepSize := (Span / DownTimeS) * CycleTimeS;
                Valid := (StepSize > 0.0) AND (ABS(StepSize) <= RealLimit);
                IF Valid THEN
                    Candidate := Working - StepSize;
                    IF Candidate <= Target THEN
                        Working := Target;
                    ELSIF Candidate = Working THEN
                        Valid := FALSE;
                    ELSE
                        Working := Candidate;
                    END_IF;
                END_IF;
            END_IF;
        END_IF;
    END_IF;
    IF Valid THEN
        Value := Working;
        Initialized := TRUE;
        Busy := NOT Reset AND (Value <> Target);
    END_IF;
END_IF;
END_FUNCTION_BLOCK
