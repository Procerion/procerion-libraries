(* Procerion Foundation 0.2.0 / MIT
   Both observed heartbeat edges refresh the timeout. No Healthy before an edge.
   First enabled call captures a baseline and credits CycleTimeS.
   Reset/disable discard the baseline; reset captures the current level.
   Invalid timing clears monitoring state; recovery requires a new observed edge.
   Caller-supplied REAL seconds; no clock, network or inter-call edge detection. *)
FUNCTION_BLOCK FB_WATCHDOG
VAR_INPUT
    Enable : BOOL := TRUE;
    Heartbeat : BOOL := FALSE;
    TimeoutS : REAL := 1.0;
    CycleTimeS : REAL := 0.01;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Healthy : BOOL := FALSE;
    TimedOut : BOOL := FALSE;
    Valid : BOOL := FALSE;
    Pulse : BOOL := FALSE;
END_VAR
VAR
    Initialized : BOOL := FALSE;
    Previous : BOOL := FALSE;
    SeenEdge : BOOL := FALSE;
    ElapsedS : LREAL := 0.0;
    NextElapsedS : LREAL;
    ToleranceS : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

Pulse := FALSE;
Valid := (TimeoutS > 0.0) AND (CycleTimeS > 0.0)
    AND (ABS(TimeoutS) <= RealLimit) AND (ABS(CycleTimeS) <= RealLimit);
IF NOT Valid OR NOT Enable THEN
    Initialized := FALSE;
    SeenEdge := FALSE;
    ElapsedS := 0.0;
    Healthy := FALSE;
    TimedOut := FALSE;
ELSIF Reset THEN
    Initialized := TRUE;
    Previous := Heartbeat;
    SeenEdge := FALSE;
    ElapsedS := 0.0;
    Healthy := FALSE;
    TimedOut := FALSE;
ELSE
    IF NOT Initialized THEN
        Previous := Heartbeat;
        Initialized := TRUE;
    ELSIF Heartbeat <> Previous THEN
        Previous := Heartbeat;
        SeenEdge := TRUE;
        ElapsedS := 0.0;
        Pulse := TRUE;
    END_IF;
    IF NOT Pulse THEN
        ToleranceS := MIN(TimeoutS * 0.000001, CycleTimeS * 0.0001);
        NextElapsedS := ElapsedS + CycleTimeS;
        IF NextElapsedS >= TimeoutS - ToleranceS THEN
            ElapsedS := TimeoutS;
            TimedOut := TRUE;
        ELSIF NextElapsedS <= ElapsedS THEN
            Valid := FALSE;
            Initialized := FALSE;
            SeenEdge := FALSE;
            ElapsedS := 0.0;
            TimedOut := FALSE;
        ELSE
            ElapsedS := NextElapsedS;
            TimedOut := FALSE;
        END_IF;
    ELSE
        TimedOut := FALSE;
    END_IF;
    Healthy := Valid AND SeenEdge AND NOT TimedOut;
END_IF;
END_FUNCTION_BLOCK
