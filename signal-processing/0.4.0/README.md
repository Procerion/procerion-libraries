# Procerion Signal Processing 0.4.0

Adds `FB_MOVING_AVERAGE`; the three earlier exports are byte-for-byte unchanged.
MIT, STruC++ 0.7.0. Signal is package metadata; use FB_MOVING_AVERAGE as the ST
name. Preview/install with Libraries > Signal Processing example. Existing
project locks are retained; automatic upgrades are not performed.

## Moving average contract

Each enabled invocation accepts one finite REAL Input. WindowSize is INT 1..64.
Value is the arithmetic mean of the latest WindowSize samples. During warm-up,
it divides by the actual Samples count, never by zero or by unfilled slots.
Valid means that this invocation accepted a sample and produced a mean. Full is
TRUE when Samples reaches WindowSize. A one-sample window passes Input through.

Reset or Enable=FALSE clears history, Value, Samples, Full and Valid, without
accepting a sample. An invalid window, NaN or infinity does the same. Recovery
starts with the first new valid sample; stale samples cannot reappear. Changing
WindowSize restarts the window and accepts the current Input as sample one.
Invalid samples are not silently skipped and old values are not held as valid.

The ring buffer reserves 64 REALs per instance, with LREAL summation recomputed
on each call (at most 64 additions). This avoids long-term rolling-sum drift
and REAL accumulator overflow; ordinary floating-point rounding still applies.
Samples are equally weighted. Use regular calls for time-uniform smoothing;
this is not a time-weighted or low-pass filter. State is private per instance
and non-retentive. Runtime restart empties the window.

Main.st demonstrates a four-sample filter. Install the package for ST use or
refresh project blocks to place it in FBD. No channel mapping or PLC deployment
is performed. Native tests verify sample sequences, wraparound, restart, invalid
values, extreme finite inputs and independent instances; physical I/O is unverified.
