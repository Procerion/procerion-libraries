(* Foundation 0.7.0 / MIT. Explicit state-transition helper, not a graph engine.
   Request rising edge + Allowed accepts a different RequestedState in 0..MaxState.
   Same-state requests do not re-enter or reset time. Rejections pulse Rejected.
   First enabled valid call/Reset enters InitialState without crediting time.
   Disabled/invalid calls freeze state/time but consume Request edges.
   Timeout=0 disables timeout. Timeout reports elapsed threshold, no auto-transition.
   CycleTime is explicit elapsed time. Non-retentive private instance state.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_STATE_MACHINE
VAR_INPUT
    RequestedState : INT := 0;
    Request : BOOL := FALSE;
    Allowed : BOOL := TRUE;
    InitialState : INT := 0;
    MaxState : INT := 32767;
    Timeout : TIME := T#0s;
    CycleTime : TIME := T#10ms;
    Enable : BOOL := TRUE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    State : INT := 0;
    Entered : BOOL := FALSE;
    TimedOut : BOOL := FALSE;
    Rejected : BOOL := FALSE;
    Elapsed : TIME := T#0s;
    Valid : BOOL := FALSE;
END_VAR
VAR
    TimeoutS : REAL;
    CycleTimeS : REAL;
    ElapsedS : REAL := 0.0;
    Initialized : BOOL := FALSE;
    PreviousRequest : BOOL := FALSE;
    RequestEdge : BOOL;
    InternalElapsedS : LREAL := 0.0;
    NextElapsedS : LREAL;
    ToleranceS : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
TimeoutS := TIME_TO_REAL(Timeout) / 1000.0;
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
Entered := FALSE;
Rejected := FALSE;
RequestEdge := Request AND NOT PreviousRequest;
PreviousRequest := Request;
Valid := (MaxState >= 0) AND (InitialState >= 0) AND (InitialState <= MaxState)
    AND (TimeoutS >= 0.0) AND (TimeoutS <= RealLimit)
    AND (CycleTimeS > 0.0) AND (CycleTimeS <= RealLimit)
    AND (NOT Initialized OR Reset OR (State <= MaxState));
IF Valid THEN
    IF Reset OR (Enable AND NOT Initialized) THEN
        State := InitialState;
        Initialized := TRUE;
        Entered := TRUE;
        InternalElapsedS := 0.0;
        ElapsedS := 0.0;
        TimedOut := FALSE;
    ELSIF Enable AND Initialized THEN
        IF RequestEdge THEN
            IF NOT Allowed OR (RequestedState < 0) OR (RequestedState > MaxState) THEN
                Rejected := TRUE;
            ELSIF RequestedState <> State THEN
                State := RequestedState;
                Entered := TRUE;
                InternalElapsedS := 0.0;
                ElapsedS := 0.0;
                TimedOut := FALSE;
            END_IF;
        END_IF;
        IF NOT Entered THEN
            NextElapsedS := MIN(REAL_TO_LREAL(RealLimit), InternalElapsedS + REAL_TO_LREAL(CycleTimeS));
            IF (NextElapsedS <= InternalElapsedS) AND (InternalElapsedS < REAL_TO_LREAL(RealLimit)) THEN
                Valid := FALSE;
            ELSE
                InternalElapsedS := NextElapsedS;
                ElapsedS := LREAL_TO_REAL(InternalElapsedS);
                ToleranceS := MIN(TimeoutS * 0.000001, CycleTimeS * 0.0001);
                TimedOut := (TimeoutS > 0.0) AND (InternalElapsedS >= TimeoutS - ToleranceS);
            END_IF;
        END_IF;
    END_IF;
END_IF;
(* REAL seconds out as TIME. *)
Elapsed := REAL_TO_TIME(ElapsedS * 1000.0);
END_FUNCTION_BLOCK
