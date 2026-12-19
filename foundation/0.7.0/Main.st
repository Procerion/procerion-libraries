(* Offline state helper. Program logic owns the transition rules. *)
PROGRAM Main
VAR
    Sequence : FB_STATE_MACHINE;
    DesiredState : INT := 1;
    TransitionCommand : BOOL := FALSE;
    AllowStep : BOOL := TRUE;
    ResetSequence : BOOL := FALSE;
    CurrentState : INT;
    StateEntered : BOOL;
    StateTimedOut : BOOL;
    StateValid : BOOL;
END_VAR
Sequence(RequestedState := DesiredState, Request := TransitionCommand,
    Allowed := AllowStep, InitialState := 0, MaxState := 7,
    Timeout := T#300ms, CycleTime := T#100ms, Enable := TRUE, Reset := ResetSequence);
CurrentState := Sequence.State;
StateEntered := Sequence.Entered;
StateTimedOut := Sequence.TimedOut;
StateValid := Sequence.Valid;
END_PROGRAM
