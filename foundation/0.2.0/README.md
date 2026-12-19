# Procerion Foundation 0.2.0

Adds FB_WATCHDOG; FB_DEBOUNCE is byte-for-byte unchanged from 0.1.0.
MIT, STruC++ 0.7.0. Foundation is descriptive metadata; use FB_WATCHDOG
as the ST type name. Preview/install with Libraries > Foundation example.
Existing 0.1.0 references stay locked; automatic upgrades are not supported.

FB_WATCHDOG observes both rising and falling Heartbeat edges while enabled.
The first enabled call records a baseline and credits CycleTimeS, but cannot
count as an edge. Healthy remains FALSE until a subsequent observed change.
Pulse is TRUE for exactly the call that observes an edge. An edge clears
TimedOut and restarts the interval at zero; that call adds no elapsed time.
At TimeoutS without an observed edge, TimedOut becomes TRUE and Healthy FALSE.
An observed edge takes precedence over a timeout on the same call and restores
Healthy automatically. This is not a latched alarm; use a separate alarm block
if acknowledgement is required. Constant TRUE and constant FALSE both time out.

Enable=FALSE clears monitoring, Healthy, TimedOut and Pulse. Re-enabling captures
a fresh baseline. Reset while enabled captures the current level and clears
elapsed time, edges and both status outputs. Held reset prevents monitoring.
After reset, an actual observed edge is required before Healthy can become TRUE.

TimeoutS and CycleTimeS must be finite and strictly positive REAL seconds.
Invalid timing clears monitoring and sets Valid/Healthy/TimedOut/Pulse FALSE,
including during disable/reset. A valid disabled/reset block has Valid TRUE.
Recovery captures a fresh baseline and requires a subsequent edge for Healthy.
Each instance has independent, non-retentive state.

Caller-supplied time accumulates internally in LREAL and is capped at TimeoutS.
Rounding tolerance is min(TimeoutS * 1e-6, CycleTimeS * 1e-4), as in debounce.
A delay change applies against the recorded interval on the next non-edge call;
increasing it can clear TimedOut. Configure timeouts while disabled/reset if
that behavior is unwanted. An unrepresentable accumulation step is invalid.

This block reads no clock or network, measures no task jitter, and cannot detect
multiple heartbeat changes between calls. Choose sampling and timeout settings
for the actual heartbeat period. Main.st and native tests are offline examples;
they do not prove device connectivity or physical I/O behavior.
