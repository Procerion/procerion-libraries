(* Control 0.1.0 / MIT. Two-unit lead/lag command selection, Demand=0..2.
   Automatic rotation at the end of an enabled demand cycle. Rotate rising
   edges queue one rotation until idle; multiple requests coalesce.
   Single-unit fallback stays selected until it becomes unavailable or the
   single-demand stage ends. Availability comes from external interlocks.
   Outputs are commands, not running feedback. No physical timing/interlocks,
   runtime counters, clock or I/O. Non-retentive per-instance state. *)
FUNCTION_BLOCK FB_LEAD_LAG
VAR_INPUT
    Demand : INT := 0;
    AvailableA : BOOL := TRUE;
    AvailableB : BOOL := TRUE;
    Rotate : BOOL := FALSE;
    AutoAlternate : BOOL := TRUE;
    InitialLeadA : BOOL := TRUE;
    Enable : BOOL := TRUE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    RunA : BOOL := FALSE;
    RunB : BOOL := FALSE;
    LeadA : BOOL := TRUE;
    Valid : BOOL := FALSE;
    UnmetDemand : BOOL := FALSE;
    CommandedCount : INT := 0;
    RotationPending : BOOL := FALSE;
END_VAR
VAR
    Initialized : BOOL := FALSE;
    PreviousRotate : BOOL := FALSE;
    RotateEdge : BOOL;
    HadDemand : BOOL := FALSE;
    Pending : BOOL := FALSE;
    WasSingle : BOOL := FALSE;
    SelectedA : BOOL := TRUE;
END_VAR
RunA := FALSE;
RunB := FALSE;
CommandedCount := 0;
UnmetDemand := FALSE;
Valid := (Demand >= 0) AND (Demand <= 2);
RotateEdge := Rotate AND NOT PreviousRotate;
PreviousRotate := Rotate;
IF NOT Initialized OR Reset THEN
    LeadA := InitialLeadA;
    Initialized := TRUE;
    Pending := FALSE;
    HadDemand := FALSE;
    WasSingle := FALSE;
END_IF;
IF NOT Enable OR Reset OR NOT Valid THEN
    Pending := FALSE;
    HadDemand := FALSE;
    WasSingle := FALSE;
ELSE
    IF RotateEdge OR (AutoAlternate AND HadDemand AND (Demand = 0)) THEN Pending := TRUE; END_IF;
    IF (Demand = 0) AND Pending THEN
        LeadA := NOT LeadA;
        Pending := FALSE;
    END_IF;
    HadDemand := Demand > 0;
    IF Demand = 1 THEN
        IF NOT WasSingle THEN SelectedA := LeadA; END_IF;
        IF SelectedA AND NOT AvailableA AND AvailableB THEN
            SelectedA := FALSE;
        ELSIF NOT SelectedA AND NOT AvailableB AND AvailableA THEN
            SelectedA := TRUE;
        END_IF;
        RunA := SelectedA AND AvailableA;
        RunB := NOT SelectedA AND AvailableB;
        WasSingle := TRUE;
    ELSE
        WasSingle := FALSE;
        IF Demand = 2 THEN
            RunA := AvailableA;
            RunB := AvailableB;
        END_IF;
    END_IF;
    IF RunA THEN CommandedCount := CommandedCount + 1; END_IF;
    IF RunB THEN CommandedCount := CommandedCount + 1; END_IF;
    UnmetDemand := CommandedCount < Demand;
END_IF;
RotationPending := Pending;
END_FUNCTION_BLOCK
