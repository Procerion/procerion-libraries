(* Offline heartbeat example. Every call represents 10 ms; no physical I/O. *)
PROGRAM Main
VAR
    Monitor : FB_WATCHDOG;
    RemoteHeartbeat : BOOL := FALSE;
    ConnectionHealthy : BOOL;
    ConnectionLost : BOOL;
    TimingValid : BOOL;
END_VAR
Monitor(Enable := TRUE, Heartbeat := RemoteHeartbeat, TimeoutS := 0.05,
    CycleTimeS := 0.01, Reset := FALSE);
ConnectionHealthy := Monitor.Healthy;
ConnectionLost := Monitor.TimedOut;
TimingValid := Monitor.Valid;
END_PROGRAM
