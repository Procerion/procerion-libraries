# Procerion WAGO MP-Bus 0.4.0

MP-Bus master module 750-643 (Belimo MP-Bus) on the WAGO K-bus with the Procerion runtime
(`"io": {"kind": "kbus"}`). MIT, STruC++ 0.7.0. No WAGO library code is used.

0.2.0 added a master with a job queue and device blocks for Belimo VAV controllers, constant
volume (CAV), dampers and single commands. 0.3.0 takes times as TIME, the way TON and TOF do:
`Timeout` (default `T#4s` on the master, `T#5s` on `FB_MPBUS`) and `CycleTime` (default
`T#10ms`) replace `TimeoutS` and `CycleTimeS` in seconds. 0.4.0 adds `FB_MPBUS_ADDRESS`, which gives
a device its MP address through the module's addressing macros.

## Blocks

| Block | Purpose |
|---|---|
| `FB_MPBUS_MASTER` | One per 750-643. Owns the module and sends the device blocks' jobs one at a time. |
| `FB_MPBUS_VAV` | VAV controller: setpoint, position, air volume (% and m³/h), Vnom, Vmin/Vmax, override open/close, error bits. |
| `FB_MPBUS_CAV` | VAV controller with fixed steps: closed, min, mid, max, open. |
| `FB_MPBUS_DAMPER` | Damper or linear actuator: setpoint, position, override, error bits. |
| `FB_MPBUS_COMMAND` | One command with up to six parameter bytes, for commissioning. |
| `FB_MPBUS_ADDRESS` | Gives a device its address 1..8: by its address button (learn) or by its serial number. |
| `FB_MPBUS` | The module protocol (handshake, two packets per message), used by the master. |

Every device block has a `Master` port (VAR_IN_OUT) that takes the master, and an MP address
1..8; one device block per address. In FBD, give the master the module as its port (`S13` for
slot 13 on the local K-bus) and choose the master block on each device block's `Master` port.

```
MpIn AT %IB32 : ARRAY[0..7] OF BYTE;
MpOut AT %QB0 : ARRAY[0..7] OF BYTE;
Master : FB_MPBUS_MASTER;
Box1 : FB_MPBUS_VAV;

Master(Inputs := MpIn, Outputs := MpOut, Enable := TRUE, CycleTime := T#10ms);
Box1(Master := Master, Enable := TRUE, Address := 1, PollTime := T#5s, AirVolume := Setpoint);
```

`CycleTime` on the master is the task cycle (for example `T#10ms`); the master counts its
`Timeout` with it, and the device blocks their `PollTime`. Do not map the 750-643 as a block
in the device view as well: the module would get two masters.

## Addressing

Devices fresh from the factory have no MP address and do not answer on 1..8 (the module reports
error 254). `FB_MPBUS_ADDRESS` gives one device its address through the module's function macros
(message code 6):

- `Mode := 1` (learn): Execute, then press the address button on the device within
  `LearnTime` (default `T#2m`). `Busy` stays TRUE while the module waits; ErrorId 2 when no
  button was pressed.
- `Mode := 2` (serial number): the device with `SerialNumber[0..6]` gets the address.

`Done` gives the device's start byte (`StartByte`) and serial number (`Serial[0..6]`). Disable the
device block that uses the same address while addressing. Not verified on a real module: the
unit and byte order of the waiting time (seconds, high byte first) and the length of the serial
number in the request (seven bytes) are assumptions.

```
Addr : FB_MPBUS_ADDRESS;
Addr(Master := Master, Execute := Learn, Mode := 1, Address := 1, LearnTime := T#2m);
```

## Command fields

A job is a command field: start byte, command, up to six parameter bytes. The start byte holds
the length L (the command byte plus the parameter bytes) in bits 6..4, bits 1..0 of
address - 1 in bits 3..2 and bit 2 of address - 1 in bit 7:

| Address | L=1 | L=2 | L=3 | L=7 |
|---:|---|---|---|---|
| 1 | 10 | 20 | 30 | 70 |
| 2 | 14 | 24 | 34 | 74 |
| 5 | 90 | A0 | B0 | F0 |
| 8 | 9C | AC | BC | FC |

16-bit values travel high byte first; percent values are hundredths (50 % = 5000 = `13 88`).
The master sends a field as message code 5 (COM_T2); the reply R[0..9] has its first value word
in R[2], R[3]. R[1] bit 7 marks a device error with its number in R[2].

| Function | Command | Field, address 1 |
|---|---|---|
| Set relative setpoint | 37 | `30 25 13 88` (50 %) |
| Read position | 41 | `10 29` |
| Read relative air volume | 57 | `10 39` |
| Read Vnom (first word) | 30 | `10 1E` |
| Read Vmin/Vmid/Vmax | 59 | `10 3B` |
| Write Vmin/Vmid/Vmax | 61 | `70 3D 07 D0 0F A0 17 70` (20/40/60 %) |
| Override | 14 | `20 0E 00` normal, `01` open, `02` close |
| Read error state | 26 | `10 1A`; R[2] bit 0 hunting, 1 control range increased, 2 mechanical overload |
| Reset error state | 29 | `20 1D FF` |
| Read serial number | 50 | `10 32` |

Errors (`ErrorId`): 2 timeout (`Timeout`), 3 module error (number in `ErrorCode`; 254 when no device
answers), 4 master off, 7 device error (number in `ErrorCode`), 10 address not 1..8,
11 invalid parameters.

## Not verified yet

These blocks are statically checked against a command field reference (the tables above) and
tested against a simulated module and simulated
devices. They are not verified with a real Belimo device. Open points:

- Which range the VAV setpoint refers to: 0..100 % of Vnom, or Vmin..Vmax. `FB_MPBUS_CAV`
  assumes Vmin..Vmax (min = 0 %, mid = 50 %, max = 100 %).
- Override codes for min/mid/max are not known; only open (1) and close (2) are used.
- Vmid in the reply to command 59 is not read (only Vmin and Vmax).
- The error bits of command 26 for dampers are taken from the VAV profile.
- Devices with the data pool profile (VRU..-BAC, newer SR actuators) use other commands
  (data pool IDs) and are not covered.
- Only the newer module handshake is implemented (the one verified with the module test on the
  lab 750-8212); older 750-643 firmware is not supported.

First lab check: a known address, `FB_MPBUS_COMMAND` with command 50 (serial number), then
position and air volume, before writing a setpoint.
