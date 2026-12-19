(* Finite STEP/DIR sequence using an external pulse source.
   Call once per task scan. PulseEnable requests pulses; keep PulseIn low
   while disabled. Direction is set before pulses are enabled and held
   through completion. CommandedSteps counts rising edges of Step. *)
FUNCTION_BLOCK FB_STEP_DIR_SEQUENCE
VAR_INPUT
    Enable : BOOL := FALSE;
    Execute : BOOL := FALSE;
    Abort : BOOL := FALSE;
    Reverse : BOOL := FALSE;
    Steps : DINT := 0;
    PulseIn : BOOL := FALSE;
    PulseValid : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    PulseEnable : BOOL := FALSE;
    Step : BOOL := FALSE;
    Direction : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Aborted : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorID : UINT := 0;
    CommandedSteps : DINT := 0;
END_VAR
VAR
    Armed : BOOL := FALSE;
    Target : DINT;
END_VAR

IF NOT Execute THEN
    Armed := TRUE;
END_IF;

IF Busy THEN
    IF Abort OR NOT Enable THEN
        Aborted := TRUE;
        Busy := FALSE;
    ELSIF NOT PulseValid OR (NOT PulseEnable AND PulseIn) THEN
        Error := TRUE;
        ErrorID := 2;
        Busy := FALSE;
    ELSIF PulseEnable THEN
        IF PulseIn AND NOT Step THEN
            CommandedSteps := CommandedSteps + 1;
        END_IF;
        Step := PulseIn;
        IF (CommandedSteps = Target) AND NOT Step THEN
            Done := TRUE;
            Busy := FALSE;
        END_IF;
    END_IF;
ELSIF Armed AND Execute AND Enable AND NOT Abort THEN
    Done := FALSE;
    Aborted := FALSE;
    ErrorID := 0;
    CommandedSteps := 0;
    IF Steps <= 0 THEN
        ErrorID := 1;
    ELSIF NOT PulseValid OR PulseIn THEN
        ErrorID := 2;
    ELSE
        Target := Steps;
        Direction := Reverse;
        Busy := TRUE;
    END_IF;
    Error := ErrorID <> 0;
    Armed := FALSE;
    (* Hold PulseEnable low through the scan that changes Direction. *)
    RETURN;
END_IF;

IF Execute THEN
    Armed := FALSE;
END_IF;
PulseEnable := Busy;
IF NOT Busy THEN
    Step := FALSE;
END_IF;
END_FUNCTION_BLOCK
