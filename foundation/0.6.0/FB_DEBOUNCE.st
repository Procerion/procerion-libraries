(* Procerion Foundation 0.1.0 / MIT
   Input must differ from Q continuously for OnDelayS/OffDelayS.
   Each observed call credits CycleTimeS, including the first differing sample.
   Matching input cancels a pending change. Reset forces Q FALSE without a pulse.
   Invalid times hold Q and restart pending timing; Valid/Busy/pulses are FALSE.
   REAL seconds at the interface, LREAL accumulation internally. Non-retentive. *)
FUNCTION_BLOCK FB_DEBOUNCE
VAR_INPUT
    Input : BOOL := FALSE;
    OnDelayS : REAL := 0.05;
    OffDelayS : REAL := 0.05;
    CycleTimeS : REAL := 0.01;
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
    ElapsedS : LREAL := 0.0;
    NextElapsedS : LREAL;
    DelayS : REAL;
    ToleranceS : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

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
