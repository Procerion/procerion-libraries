(* Offline rate-limited setpoint, each call represents 100 ms. *)
PROGRAM Main
VAR
    RateLimit : FB_RATE_LIMITER;
    Requested : REAL := 100.0;
    ResetLimit : BOOL := FALSE;
    Applied : REAL;
    LimitValid : BOOL;
    Changing : BOOL;
END_VAR
RateLimit(Target := Requested, RisePerS := 2.0, FallPerS := 4.0,
    CycleTimeS := 0.1, InitialValue := 10.0, Enable := TRUE, Reset := ResetLimit);
Applied := RateLimit.Value;
LimitValid := RateLimit.Valid;
Changing := RateLimit.Busy;
END_PROGRAM
