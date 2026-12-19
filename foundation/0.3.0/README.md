# Procerion Foundation 0.3.0

Adds FB_RUNTIME_COUNTER; FB_DEBOUNCE and FB_WATCHDOG are unchanged from 0.2.0.
MIT, STruC++ 0.7.0. Foundation is descriptive metadata; use FB_RUNTIME_COUNTER
as the ST type name. Libraries > Foundation example previews this release.
Older installed versions and project locks remain unchanged.

Enable credits the supplied CycleTimeS on every enabled call, including the
first. Disabled calls hold the value; time is never credited through invalid
calls. CycleTimeS must always be finite and strictly positive, including on
reset/restore calls. The block reads no clock and does not measure task jitter.

TotalSeconds is an exact nonnegative DINT count of whole seconds. FractionS is
the fractional part in REAL seconds, in [0,1); internal accumulation uses LREAL.
Hours is a rounded REAL display value, not a checkpoint or an exact total.
This avoids accumulating a lifetime total in a single REAL. The caller must
supply elapsed seconds; decimal REAL inputs retain their floating-point error.
No per-call rounding to an integer second or upward timing tolerance is applied.

Reset precedes Restore and Enable: it clears all accumulated time and overflow.
Restore replaces the count using SavedSeconds >= 0 and 0 <= SavedFractionS < 1.
Neither reset nor restore also counts a cycle. Held reset holds zero; held restore
keeps replacing the value. Invalid restore data holds the previous count and
sets Valid FALSE. Saved values are ignored when Restore is FALSE or Reset wins.
Use an explicit one-call restore while Enable is FALSE before resuming counting.

Save TotalSeconds and FractionS as one consistent external checkpoint. The
fraction is a bounded REAL approximation; rounding very near 1 is capped at
0.99999994 so a checkpoint remains valid. Restore has at most one REAL rounding
error in the subsecond fraction; whole seconds remain exact. Tests restore a
checkpoint into a fresh instance, including a large whole-second count.

Exceeding the DINT whole-second range latches Overflow, saturates TotalSeconds
at 2147483647 and clears FractionS. Further calls do not count until a valid
reset/restore. Valid is FALSE while overflow is latched (also while disabled).
Running is TRUE only when the current call successfully counts time. Invalid
timing or unrepresentable accumulation holds the value and sets Valid/Running
FALSE. Independent instances have independent state.

IMPORTANT: this release provides checkpoint/restore, not automatic retention.
A fresh instance starts at zero. No file/database is written, no RETAIN storage
backend is configured, and runtime restart/power-loss persistence is not proved.
The application must arrange durable, atomic storage and recovery of a checkpoint;
time since the last saved checkpoint can be lost. Automatic retentive storage
and its LAB restart/power-loss tests remain open in ROADMAP.
