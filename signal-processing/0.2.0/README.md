# Procerion Signal Processing 0.2.0

Exports FB_HYSTERESIS (unchanged from 0.1.0) and the new FB_ANALOG_SCALE.
Requires STruC++ 0.7.0, using REAL/BOOL ports in ST and FBD. License: MIT.
Namespace Signal remains descriptive metadata; use the unqualified ST type names.

In Libraries, browse the library.toml in this directory to preview/install 0.2.0.
The example button opens the latest bundled release. Add to
a new target without a Signal Processing reference. Existing 0.1.0 projects
retain their embedded sources and hashes; automatic replacement/version switching
is not implemented. The original 0.1.0 manifest remains in the parent directory.

FB_ANALOG_SCALE computes:

`Scaled = OutMin + (Raw - RawMin) / (RawMax - RawMin) * (OutMax - OutMin)`

RawMin must be strictly below RawMax. OutMin/OutMax may ascend, descend, or be
equal for a constant output. Raw and input bounds use the same unit; output bounds
choose the engineering unit. Main.st demonstrates 4–20 mA to 0–100 percent and
feeds that result to FB_HYSTERESIS. There are no physical I/O addresses.
This example does not establish the WAGO 750-466 register encoding or calibration.

Clamp defaults TRUE: values below/above the raw bounds produce OutMin/OutMax.
UnderRange and OverRange report the original value; Clamped is TRUE only when
an excursion was clamped. At an exact endpoint, all excursion flags are FALSE.
With Clamp FALSE, finite results are extrapolated beyond the output bounds.
Valid stays TRUE for an excursion with valid parameters and finite arithmetic.
Use the excursion flags separately for measurement-range alarms.

Invalid input bounds, NaN/infinity in input/settings, or non-finite intermediate
spans/results produce Scaled=0, Valid=FALSE and all excursion/clamp flags FALSE.
Consumers must use Valid when deciding whether to accept Scaled. A later valid
call recalculates every output; no prior valid result is silently held.
The block is stateless, non-retentive, and uses single-precision REAL arithmetic.

Package manifests carry SHA-256 for exported sources. Installation is passive;
schema 6 embeds locked project sources. Dependencies, general namespace resolution,
version switching, updates and uninstall are still future work.
