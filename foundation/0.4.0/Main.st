(* Offline alarm example; each call represents 10 ms. No physical I/O. *)
PROGRAM Main
VAR
    Alarm : FB_ALARM;
    Fault : BOOL := FALSE;
    AckButton : BOOL := FALSE;
    ResetButton : BOOL := FALSE;
    FaultActive : BOOL;
    FaultLatched : BOOL;
    NeedsAcknowledgement : BOOL;
    AlarmValid : BOOL;
END_VAR
Alarm(Enable := TRUE, Condition := Fault, DelayS := 0.03, CycleTimeS := 0.01,
    Acknowledge := AckButton, Reset := ResetButton);
FaultActive := Alarm.Active;
FaultLatched := Alarm.Latched;
NeedsAcknowledgement := Alarm.Unacknowledged;
AlarmValid := Alarm.Valid;
END_PROGRAM
