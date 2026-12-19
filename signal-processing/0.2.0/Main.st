(* Offline example: RawCurrent is a current value in mA, not WAGO ADC counts. *)
PROGRAM Main
VAR
    Scale : FB_ANALOG_SCALE;
    Hysteresis : FB_HYSTERESIS;
    RawCurrent : REAL := 12.0;
    Percentage : REAL;
    Active : BOOL;
    SignalValid : BOOL;
END_VAR
Scale(Raw := RawCurrent, RawMin := 4.0, RawMax := 20.0,
    OutMin := 0.0, OutMax := 100.0, Clamp := TRUE);
Percentage := Scale.Scaled;
SignalValid := Scale.Valid;
Hysteresis(Value := Percentage, Lower := 40.0, Upper := 60.0,
    Reset := NOT SignalValid);
Active := Hysteresis.Q;
END_PROGRAM
