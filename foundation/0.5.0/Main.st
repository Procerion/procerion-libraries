(* Offline blink example. Each call after enable represents 10 ms. *)
PROGRAM Main
VAR
    Blink : FB_PULSE_GENERATOR;
    EnableBlink : BOOL := TRUE;
    ResetBlink : BOOL := FALSE;
    Lamp : BOOL;
    TimingValid : BOOL;
END_VAR
Blink(Enable := EnableBlink, OnTimeS := 0.03, OffTimeS := 0.02,
    CycleTimeS := 0.01, Reset := ResetBlink);
Lamp := Blink.Q;
TimingValid := Blink.Valid;
END_PROGRAM
