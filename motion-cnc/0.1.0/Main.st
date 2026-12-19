(* Requires Procerion Motion / CNC and Procerion Foundation.
   Offline example with a 100 ms cyclic task. CycleTimeS must match the
   elapsed time supplied by the application in a running installation. *)
PROGRAM Main
VAR
    Run : BOOL := FALSE;
    Reverse : BOOL := FALSE;
    CycleTimeS : REAL := 0.1;
    Generator : FB_PULSE_GENERATOR;
    Sequence : FB_STEP_DIR_SEQUENCE;
    Step, Direction, Done, Error : BOOL;
    CommandedSteps : DINT;
END_VAR

Generator(Enable := Sequence.PulseEnable, OnTimeS := 1.0, OffTimeS := 1.0,
          CycleTimeS := CycleTimeS);
Sequence(Enable := TRUE, Execute := Run, Reverse := Reverse, Steps := 8,
         PulseIn := Generator.Q, PulseValid := Generator.Valid);
Step := Sequence.Step;
Direction := Sequence.Direction;
Done := Sequence.Done;
Error := Sequence.Error;
CommandedSteps := Sequence.CommandedSteps;
END_PROGRAM
