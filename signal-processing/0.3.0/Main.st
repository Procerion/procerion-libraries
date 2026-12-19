(* Offline composition: current in mA -> percentage -> ramp -> hysteresis.
   CycleTimeS=0.1 models a 100 ms call interval; there are no physical addresses. *)
PROGRAM Main
VAR
    Scale : FB_ANALOG_SCALE;
    Ramp : FB_RAMP;
    Hysteresis : FB_HYSTERESIS;
    RawCurrent : REAL := 4.0;
    Percentage : REAL;
    Ramped : REAL;
    Active : BOOL;
    SignalValid : BOOL;
END_VAR
Scale(Raw := RawCurrent, RawMin := 4.0, RawMax := 20.0,
    OutMin := 0.0, OutMax := 100.0, Clamp := TRUE);
Percentage := Scale.Scaled;
Ramp(Target := Percentage, InitialValue := 0.0, Span := 100.0,
    UpTimeS := 10.0, DownTimeS := 5.0, CycleTimeS := 0.1,
    Reset := NOT Scale.Valid);
Ramped := Ramp.Value;
SignalValid := Scale.Valid AND Ramp.Valid;
Hysteresis(Value := Ramped, Lower := 40.0, Upper := 60.0,
    Reset := NOT SignalValid);
Active := Hysteresis.Q;
END_PROGRAM
