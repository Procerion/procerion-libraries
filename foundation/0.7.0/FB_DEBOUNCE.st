(* Procerion Foundation 0.7.0 / MIT
   Input must differ from Q continuously for OnDelay/OffDelay.
   Each observed call credits CycleTime, including the first differing sample.
   Matching input cancels a pending change. Reset forces Q FALSE without a pulse.
   Invalid times hold Q and restart pending timing; Valid/Busy/pulses are FALSE.
   REAL seconds at the interface, LREAL accumulation internally. Non-retentive.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_DEBOUNCE
VAR_INPUT
    Input : BOOL := FALSE;
    OnDelay : TIME := T#50ms;
    OffDelay : TIME := T#50ms;
    CycleTime : TIME := T#10ms;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Q : BOOL := FALSE;
    Valid : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Rising : BOOL := FALSE;
    Falling : BOOL := FALSE;
END_VAR
VAR
    OnDelayS : REAL;
    OffDelayS : REAL;
    CycleTimeS : REAL;
    ElapsedS : LREAL := 0.0;
    NextElapsedS : LREAL;
    DelayS : REAL;
    ToleranceS : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
OnDelayS := TIME_TO_REAL(OnDelay) / 1000.0;
OffDelayS := TIME_TO_REAL(OffDelay) / 1000.0;
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
Busy := FALSE;
Rising := FALSE;
Falling := FALSE;
Valid := (OnDelayS >= 0.0) AND (OffDelayS >= 0.0) AND (CycleTimeS > 0.0)
    AND (ABS(OnDelayS) <= RealLimit) AND (ABS(OffDelayS) <= RealLimit)
    AND (ABS(CycleTimeS) <= RealLimit);
IF NOT Valid THEN
    ElapsedS := 0.0;
ELSIF Reset THEN
    Q := FALSE;
    ElapsedS := 0.0;
ELSIF Input = Q THEN
    ElapsedS := 0.0;
ELSE
    IF Input THEN
        DelayS := OnDelayS;
    ELSE
        DelayS := OffDelayS;
    END_IF;
    ToleranceS := MIN(DelayS * 0.000001, CycleTimeS * 0.0001);
    NextElapsedS := ElapsedS + CycleTimeS;
    IF NextElapsedS >= DelayS - ToleranceS THEN
        Q := Input;
        Rising := Input;
        Falling := NOT Input;
        ElapsedS := 0.0;
    ELSIF NextElapsedS <= ElapsedS THEN
        Valid := FALSE;
        ElapsedS := 0.0;
    ELSE
        ElapsedS := NextElapsedS;
        Busy := TRUE;
    END_IF;
END_IF;
END_FUNCTION_BLOCK
