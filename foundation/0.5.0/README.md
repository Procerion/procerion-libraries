# Procerion Foundation 0.5.0

Adds `FB_PULSE_GENERATOR`; the four previous exports remain byte-for-byte unchanged.
MIT, STruC++ 0.7.0. Foundation is package metadata; the ST type name is
`FB_PULSE_GENERATOR`. Preview/install with Libraries > Foundation example.
Existing project locks are retained; upgrades remain explicit.

## Pulse generator contract

`Enable` starts `Q=TRUE` immediately, with `Rising=TRUE`. This first call does
not count elapsed time. Later calls advance by explicit `CycleTimeS` seconds.
`OnTimeS` and `OffTimeS` set HIGH and LOW durations independently. Each transition
sets exactly one one-call `Rising`/`Falling` flag. Remainder time is carried into
the next phase. Outputs are sampled at calls; transitions are quantized to calls,
with floating-point threshold tolerance bounded by 0.01% of the cycle step.
Call once per intended task cycle and supply its actual elapsed interval.

All times must be finite and strictly positive. `CycleTimeS` must not exceed
either phase duration, so no invocation hides multiple transitions. Invalid
settings force Q/Running/edge flags FALSE and Valid FALSE. After valid settings
return, enabling starts a new HIGH phase. No wall clock, network or timer FB is used.
An unrepresentable accumulation step also invalidates and restarts the block.

Disable or Reset forces LOW and clears timing without emitting Falling.
Valid describes the timing parameters even when disabled/reset. Changing either
phase duration restarts HIGH; Rising is emitted only if Q was LOW. Changing CycleTimeS alone advances
with the new interval. Running is TRUE only while enabled, valid and not reset.
State is private per instance, non-retentive and resets after runtime restart.

Main.st is a 30 ms HIGH / 20 ms LOW offline example at 10 ms steps. Install the
package, use its FB in ST or refresh project blocks to place it in FBD. No I/O
mapping, PLC upload or physical timing verification is implied.
