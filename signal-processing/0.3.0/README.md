# Procerion Signal Processing 0.3.0

Exports FB_RAMP plus unchanged FB_HYSTERESIS and FB_ANALOG_SCALE from 0.2.0.
Compiler profile: STruC++ 0.7.0. License: MIT. Namespace Signal is descriptive;
use the unqualified ST type names. Existing 0.1.0/0.2.0 references are unchanged.
Browse this directory’s library.toml from Libraries and add to a new target.
The example button previews the latest bundled release.
Automatic version switching and dependency resolution are not implemented.

FB_RAMP moves Value towards Target, without overshoot. Rates are fixed by the
reference Span: upward rate = Span / UpTimeS; downward rate = Span / DownTimeS.
For Span=100, UpTimeS=10 and DownTimeS=5, rates are 10 and 20 units/second.
Target can be any finite REAL; Span is a positive reference distance, not a
minimum/maximum output clamp. A target change continues from the current Value.

CycleTimeS is the positive elapsed time supplied by the caller, in seconds.
Set it to the actual call interval or supply measured elapsed time. The block
does not read a clock or infer the PLC task period, missed calls or jitter.
All time ports are REAL seconds so they work with the current ST/FBD port model.
This is a linear rate ramp, not repeated interpolation of remaining distance.

Zero UpTimeS or DownTimeS jumps directly to Target in that direction.
Reset sets Value to InitialValue, Valid TRUE and Busy FALSE when parameters
are valid; holding Reset keeps that value. The first valid call without Reset
starts at InitialValue and immediately takes one step. InitialValue changes
after initialization apply only on Reset. Busy is TRUE while a valid non-reset
call still has distance to Target. Each instance has independent, non-retentive state.

Negative times, nonpositive Span/CycleTimeS, NaN/infinity in inputs/settings,
non-finite/zero calculated step, or a step below REAL precision at the current
value give Valid FALSE and Busy FALSE. Value holds its previous finite value;
before initialization that value is zero. Invalid calls do not commit a reset
or initialization. Valid calls recover from that held value without resetting.
Rate calculations use single-precision REAL; extreme parameters can overflow
or underflow even if each parameter is finite. Callers must use Valid.

Main.st composes analog scaling, ramping and hysteresis using a nominal 100 ms
call interval. This is an offline example, not a WAGO register definition or
a timing/scheduling verification of OpenPLC. No network or physical I/O is used.
Schema 6 embeds source snapshots with version/hash locks; publishers are not
authenticated by these hashes. Updates, uninstall and general namespaces remain future work.
