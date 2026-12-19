(* Offline bench example. Set Run low before starting a sequence.
   Loopback illustrates the verifier; in Blink use WAGO output readback. *)
PROGRAM Main
VAR
    Run : BOOL := FALSE;
    Reverse : BOOL := FALSE;
    RequestedSteps : INT := 8;
    Sequence : FB_LAB_STEPPER_PULSES;
    Verify : FB_LAB_STEP_READBACK;
    ObservedSteps : INT;
    ReadbackChecked, ReadbackMismatch : BOOL;
END_VAR

Sequence(Run := Run, Reverse := Reverse, Steps := RequestedSteps);
Verify(Busy := Sequence.Busy, Done := Sequence.Done, Aborted := Sequence.Aborted,
       Readback := Sequence.Step, Commanded := Sequence.CommandedSteps);
ObservedSteps := Verify.Observed;
ReadbackChecked := Verify.Checked;
ReadbackMismatch := Verify.Mismatch;
END_PROGRAM
