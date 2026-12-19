(* Offline library example: Values can be changed from a native test harness.
   No physical addresses or network operations. *)
PROGRAM Main
VAR
    Controller : FB_HYSTERESIS;
    Measurement : REAL := 25.0;
    Active : BOOL;
    Valid : BOOL;
END_VAR
Controller(Value := Measurement, Lower := 20.0, Upper := 30.0, Reset := FALSE);
Active := Controller.Q;
Valid := Controller.Valid;
END_PROGRAM
