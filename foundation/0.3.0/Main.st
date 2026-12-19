(* Offline runtime counter. One call represents 10 ms; no physical I/O/storage. *)
PROGRAM Main
VAR
    Meter : FB_RUNTIME_COUNTER;
    MotorRunning : BOOL := FALSE;
    ResetHours : BOOL := FALSE;
    RestoreCheckpoint : BOOL := FALSE;
    CheckpointSeconds : DINT := 0;
    CheckpointFractionS : REAL := 0.0;
    OperatingSeconds : DINT;
    OperatingHours : REAL;
    CounterValid : BOOL;
END_VAR
Meter(Enable := MotorRunning, CycleTimeS := 0.01, Reset := ResetHours,
    Restore := RestoreCheckpoint, SavedSeconds := CheckpointSeconds,
    SavedFractionS := CheckpointFractionS);
OperatingSeconds := Meter.TotalSeconds;
OperatingHours := Meter.Hours;
CounterValid := Meter.Valid;
END_PROGRAM
