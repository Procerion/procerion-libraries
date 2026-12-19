# Procerion Foundation 0.4.0

Adds FB_ALARM; previous exports are byte-for-byte unchanged from 0.3.0.
MIT, STruC++ 0.7.0. Foundation is descriptive metadata; use FB_ALARM as the ST
type name. Preview/install from Libraries > Foundation example. Existing project
references remain locked; automatic package upgrades are not implemented.

## FB_ALARM contract

While enabled, a continuously TRUE Condition activates the alarm after DelayS.
Each observed call credits CycleTimeS, including the first TRUE sample. Pending
indicates a delayed condition not yet active. A FALSE sample cancels the pending
interval and immediately clears Active. Zero delay activates on the first call.
Changing DelayS re-evaluates the threshold during pending timing; an already
active condition stays active regardless of subsequent DelayS changes.

Every activation sets Latched and Unacknowledged. Acknowledge on a rising edge
clears Unacknowledged, including while the condition is active. It never clears
Active or Latched. A new activation on the same call wins over acknowledgement.
Holding Acknowledge cannot acknowledge future activations; release and press
again. A TRUE Acknowledge on the first valid call is a rising edge.

Reset clears Latched only when Active=FALSE and Unacknowledged=FALSE. Thus an
inactive, unacknowledged alarm needs acknowledgement before reset. Ack and Reset
can be used together on an inactive alarm. Held Reset cannot hide an active or
unacknowledged alarm; it clears history once both conditions allow it. Reset
does not cancel a pending condition or disable monitoring.

Enable=FALSE clears Active/Pending and pending timing but preserves Latched and
Unacknowledged. Acknowledge/reset still work while disabled with valid timing.
Re-enabling requires a new full delay and creates a new activation if the
condition remains TRUE. It does not automatically acknowledge old history.

DelayS must be finite and nonnegative; CycleTimeS finite and strictly positive,
also while disabled, acknowledging or resetting. Invalid timing holds Active,
Latched and Unacknowledged, clears Pending/timing and sets Valid FALSE. Ack edges
are consumed even on invalid calls, so recovery cannot silently acknowledge an
alarm; release and press again. Recovery restarts a pending delay from zero.
An alarm active before invalid timing stays active until a valid call observes
a FALSE condition or disables monitoring. An unrepresentable accumulation step
also sets Valid FALSE and cancels pending timing without clearing alarm history.

Timing uses caller-supplied REAL seconds with LREAL accumulation. At the delay
threshold, tolerance is min(DelayS * 1e-6, CycleTimeS * 1e-4), as in debounce.
The block reads no clock, measures no jitter, and cannot observe inter-call
glitches. State is independent per instance and non-retentive: a fresh instance
starts with all alarm status FALSE. No alarm journal, timestamps, notification
delivery or automatic persistent storage are provided by this source block.

Main.st is an offline example. Tests cover alarm state transitions and generated
ST/FBD code without contacting devices or uploading to a PLC.
