# Procerion Signal Processing 0.7.0

0.7.0 takes times as TIME, the way TON and TOF do (for example `T#500ms`,
`T#5s`, `T#1h`), instead of REAL seconds. Behaviour is otherwise unchanged from 0.6.0;
the blocks still compute in seconds inside, and the other exports are unchanged.

| Block | 0.6.0 → 0.7.0 |
|---|---|
| `FB_RAMP` | `UpTimeS`, `DownTimeS`, `CycleTimeS` → `UpTime`, `DownTime`, `CycleTime` |
| `FB_RATE_LIMITER` | `CycleTimeS` → `CycleTime` (`RisePerS`/`FallPerS` stay rates per second) |

0.6.0 added `FB_SENSOR_VALIDATION`.
MIT, STruC++ 0.7.0. Signal is package metadata; the ST name is
FB_SENSOR_VALIDATION. Preview/install with Libraries > Signal Processing example.
Existing project locks are preserved; updates remain explicit.

## Sensor validation contract

Input, MinValid and MaxValid use the same engineering unit. Bounds must be finite
and strictly ordered. Both endpoints are accepted. Valid means enabled, finite,
in range and without SensorFault. Value passes Input through only while Valid;
otherwise Value is zero. Always gate consumers with Valid: zero is not a last-good
value or a universally appropriate fallback.

While enabled, Fault combines ConfigurationError (invalid bounds), NonFinite
(NaN/infinity), BelowMin, AboveMax and ExternalFault (the SensorFault input).
Reason flags can coexist. BelowMin/AboveMax are evaluated only with finite input
and valid bounds; they do not pretend to classify NaN or a malformed range.
Fault clears automatically on the next valid sample; there is no latch, reset
input, debounce or delay. Use FB_ALARM for alarm memory/acknowledgement.

Disable clears Value and all status flags, including Valid and Fault. Re-enabling
checks the current sample immediately, without retained measurements. Invalid
samples never leave an older Value looking valid. Instances are independent.

Main.st checks an already scaled 4-20 mA value with strict 4/20 mA limits. Set
application-specific bounds for under/overrange tolerances. The block does not
read registers, decode a module's diagnostics or determine wiring integrity on
its own. Feed known module/driver quality failures into SensorFault; a broken
wire can only be flagged through that input or an observed out-of-range value.
In-range frozen readings require separate freshness/watchdog checks. There is
no assumed WAGO raw encoding or physical-channel verification.

The package works from ST and FBD with all reason outputs available. Its offline
tests cover boundaries, bad ranges, non-finite values, external faults, disable,
recovery and independent instances. No PLC upload or I/O operation is performed.
