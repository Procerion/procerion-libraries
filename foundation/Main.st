(* Offline switch filtering. Each call represents 10 ms; no physical addresses. *)
PROGRAM Main
VAR
    Filter : FB_DEBOUNCE;
    RawSwitch : BOOL := FALSE;
    CleanSwitch : BOOL;
    ChangedOn : BOOL;
    ChangedOff : BOOL;
    SignalValid : BOOL;
END_VAR
Filter(Input := RawSwitch, OnDelayS := 0.05, OffDelayS := 0.02,
    CycleTimeS := 0.01, Reset := FALSE);
CleanSwitch := Filter.Q;
ChangedOn := Filter.Rising;
ChangedOff := Filter.Falling;
SignalValid := Filter.Valid;
END_PROGRAM
