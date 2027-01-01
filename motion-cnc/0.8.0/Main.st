(* Requires Procerion Motion / CNC and Procerion Foundation.
   Offline example with a 100 ms cyclic task. CycleTime must match the
   elapsed time supplied by the application in a running installation. *)
PROGRAM Main
VAR
    Run : BOOL := FALSE;
    Reverse : BOOL := FALSE;
    CycleTime : TIME := T#100ms;
    Generator : FB_PULSE_GENERATOR;
    Sequence : FB_STEP_DIR_SEQUENCE;
    Step, Direction, Done, Error : BOOL;
    CommandedSteps : DINT;
END_VAR

Generator(Enable := Sequence.PulseEnable, OnTime := T#1s, OffTime := T#1s,
          CycleTime := CycleTime);
Sequence(Enable := TRUE, Execute := Run, Reverse := Reverse, Steps := 8,
         PulseIn := Generator.Q, PulseValid := Generator.Valid);
Step := Sequence.Step;
Direction := Sequence.Direction;
Done := Sequence.Done;
Error := Sequence.Error;
CommandedSteps := Sequence.CommandedSteps;
END_PROGRAM
