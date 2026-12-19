# Procerion WAGO power measurement 0.1.0

3-phase power measurement module 750-495 (and 750-495/000-001, the XTR variants
750-495/040-00x) with the Procerion runtime, on the K-bus of a PFC200 (`"io": {"kind": "kbus"}`)
or behind a PROFINET coupler 750-375 (the module's 24 bytes as a port). MIT, STruC++ 0.7.0.
Written from the process image description in the public module manual (750-495/040-00x,
version 1.2.0, chapter "Process Image" and the table of measured values); no WAGO library code
is used.

## FB_POWER_495

Reads the usual values in engineering units. The module sends four 32-bit values at a time,
chosen with a collection and four measured value IDs; the block asks for six groups in turn and
takes a group when the module echoes the collection and the four IDs:

| Group | IDs | Values |
|---|---|---|
| 1 | 4, 5, 6, 16 | `Voltage[1..3]` (V, L-N), `Frequency` (Hz, L1) |
| 2 | 1, 2, 3, 97 | `Current[1..3]`, `CurrentN` (A) |
| 3 | 7, 8, 9, 22 | `ActivePower[1..3]` (W, signed), `CosPhi[1]` |
| 4 | 10, 11, 12, 23 | `ReactivePower[1..3]` (var, signed), `CosPhi[2]` |
| 5 | 13, 14, 15, 24 | `ApparentPower[1..3]` (VA), `CosPhi[3]` |
| 6 | 31, 32, 33, 18 | `LineVoltage[1..3]` (V: L1-L2, L1-L3, L2-L3), `Frequency` (L3) |

`TotalActivePower`, `TotalReactivePower` and `TotalApparentPower` are the sums of the phases.
Each step also asks for the next status (L1, L2, L3, module): `Undervoltage[1..3]`,
`Overvoltage[1..3]`, `Overcurrent[1..3]` (the module's thresholds) and `CounterClockwise`
(rotary field). From the status byte every call: `ErrorL1..3`, `ErrorModule`, `Warning`
(values not yet settled), `Calibration`; `OutOfRange` when the module limited a value in the
current round.

```
PowerIn AT %IB40 : ARRAY[0..23] OF BYTE;
PowerOut AT %QB16 : ARRAY[0..23] OF BYTE;
Power : FB_POWER_495;

Power(Inputs := PowerIn, Outputs := PowerOut, Variant := 0, CycleTime := T#10ms);
```

`Variant` 0 = 1 A current inputs, 1 = 5 A (/000-001, /040-001); it sets the current step
(0.1 mA or 0.5 mA) and the power step (0.01 or 0.05 W/var/VA). Voltage 0.01 V, frequency
0.001 Hz and cos phi 0.01 are the same for both. The Rogowski variant (/000-002) is not
supported yet. A value the module marks invalid gives 0.0.

`Valid` is TRUE once every group has been read since `Enable` and there is no error.
`ErrorId`: 1 the module's ERROR bit (see the group errors), 2 the module did not confirm the IDs
within `Timeout` (T#2s), 3 `Variant`. `Rounds` counts the completed rounds. `CycleTime` is the
task's cycle time; the block counts calls for the timeout. With a 10 ms task and the module
answering in the next bus cycle, a round of six groups takes about 120 ms.

## FB_POWER_495_VALUES

Any four values by collection and ID, as raw 32-bit words in `Raw[1..4]` (DWORD), with
`Ready` once the module confirms them: energy (for example 73 total active energy, 74/75 import
and export total), maximum and minimum values, phase angle (19..21), and the harmonic analysis
collections 20, 21 and 22. Convert with `DWORD_TO_DINT` (signed) or `DWORD_TO_UDINT` and scale
with the factor in the manual. `OutOfRange[1..4]` per value.

Only one block may drive a module's outputs at a time; switch between them as `Main.st` does.

## Not yet

- Register communication (COM = 1): setting the thresholds, the energy units and the
  converter ratios is done with WAGO-I/O-CHECK or the PROFINET parameters in Studio.
- Lab test against a real module (the simulated module in
  `crates/procerion-runtime/tests/wago_power.rs` follows the manual).
