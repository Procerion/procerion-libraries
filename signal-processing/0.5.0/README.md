# Procerion Signal Processing 0.5.0

Adds `FB_RATE_LIMITER`; all four previous exports are byte-for-byte unchanged.
MIT, STruC++ 0.7.0. Signal is package metadata; use FB_RATE_LIMITER as the ST
name. Preview/install with Libraries > Signal Processing example. Existing
project locks are retained; updates remain explicit.

## Rate limiter contract

Target and Value use the same engineering unit. RisePerS/FallPerS are separate
nonnegative limits in units per second. Each enabled call takes one step of
rate * CycleTimeS toward Target and clamps at Target without overshoot.
CycleTimeS is strictly positive elapsed seconds supplied by the caller; there
is no internal clock. Zero rate holds in that direction, with Busy TRUE while
the enabled output differs from Target. Zero never means an instantaneous jump.

The first valid call starts from InitialValue and, if enabled and not reset,
takes one step immediately. Reset sets InitialValue without a step, even when
disabled. Enable=FALSE holds the previous Value; a first disabled valid call
initializes Value from InitialValue. Re-enabling resumes from that value.
Changing Target or rates uses the current Value; changing InitialValue alone
does not change an initialized instance until Reset.

Valid requires finite Target/InitialValue, finite nonnegative rates and finite
positive CycleTimeS, including when reset or disabled. Invalid settings hold
Value and initialization state, with Valid/Busy FALSE. A strictly positive
step too small to change the output REAL is also invalid and holds state;
sub-resolution increments are not accumulated. A zero rate is valid.
Busy is TRUE only when enabled, valid, not reset and Value differs from Target.

LREAL intermediate multiplication/addition allows large finite rate/time values
without REAL intermediate overflow. The result is clamped before conversion.
Output still has REAL rounding, so limits are subject to its precision. Timing
and engineering-unit consistency are the caller's responsibility. State is
private per instance and non-retentive. This block is not a protective limiter
or physical control validation. Main.st is an offline setpoint example; no
I/O mapping or PLC deployment is performed.
