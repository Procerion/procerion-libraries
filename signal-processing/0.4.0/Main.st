(* Offline analogue smoothing example, no physical I/O. *)
PROGRAM Main
VAR
    Filter : FB_MOVING_AVERAGE;
    Measurement : REAL := 10.0;
    ResetFilter : BOOL := FALSE;
    Smoothed : REAL;
    FilterValid : BOOL;
    WindowFull : BOOL;
END_VAR
Filter(Input := Measurement, WindowSize := 4, Enable := TRUE, Reset := ResetFilter);
Smoothed := Filter.Value;
FilterValid := Filter.Valid;
WindowFull := Filter.Full;
END_PROGRAM
