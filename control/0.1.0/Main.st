(* Offline two-pump command selection. Availability is supplied explicitly. *)
PROGRAM Main
VAR
    PumpGroup : FB_LEAD_LAG;
    RequestedUnits : INT := 1;
    PumpAAvailable : BOOL := TRUE;
    PumpBAvailable : BOOL := TRUE;
    RotateButton : BOOL := FALSE;
    ResetGroup : BOOL := FALSE;
    CommandA : BOOL;
    CommandB : BOOL;
    CapacityMissing : BOOL;
    RequestValid : BOOL;
END_VAR
PumpGroup(Demand := RequestedUnits, AvailableA := PumpAAvailable,
    AvailableB := PumpBAvailable, Rotate := RotateButton, AutoAlternate := TRUE,
    InitialLeadA := TRUE, Enable := TRUE, Reset := ResetGroup);
CommandA := PumpGroup.RunA;
CommandB := PumpGroup.RunB;
CapacityMissing := PumpGroup.UnmetDemand;
RequestValid := PumpGroup.Valid;
END_PROGRAM
