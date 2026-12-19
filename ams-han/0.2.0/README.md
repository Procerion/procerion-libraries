# Procerion AMS HAN 0.2.0

The HAN port of Norwegian smart electricity meters (AMS) with the Procerion runtime. MIT,
STruC++ 0.7.0. Written from the public DLMS/COSEM HDLC description and the meter vendors'
HAN documentation; no vendor library code is used.

The meter pushes a message every few seconds over M-Bus physics, with the meter as the M-Bus
master. A slave level converter turns it into an RS-232 line, typically 2400 baud, 8 data bits,
even parity, 1 stop bit (Kamstrup: no parity). Nothing is sent to the meter, and the grid
company opens the HAN port on request. An M-Bus master module (WAGO 753-649) or a master level
converter (Relay PW20) cannot read it: the HAN port is itself the M-Bus master.

With Relay's PW001G (M-Bus slave level converter, from its data sheet, version 2.0):
- RS-232 one to one: its terminals are named as seen from the computer, so its RX (the line the
  computer receives on, DB9 pin 2) goes to the PLC's RX, TX (pin 3) to TX, and ground.
- Power: 5–30 V DC on V+/V− (for example the PLC's 24 V), or DTR/RTS on the DB9 held active.
  A PLC port without DTR/RTS needs the external supply.
- Echoes are suppressed, and the RS-232 side is isolated from the M-Bus.
- 300–9600 baud; it takes the line's settings, so set the port as the meter sends.

The line can be the PLC's own serial port (`/dev/serial` on a PFC200, or a USB adapter) with
`FB_SERIAL_PORT` from `libraries/serial` (adapter 0.11.2), or a serial module on the K-bus
(750-650/652) with `libraries/wago-serial`.

## Blocks

`FB_HAN_FRAME` takes the bytes received since the last call and finds HDLC frames between
`0x7E` flags. It reads the length from the format field and checks HCS and FCS
(CRC-16/X.25). `Info[0..InfoLength-1]` holds the information field, and `FrameReady` pulses
for one call. The counters are `Frames`, `CrcErrors` and `Dropped`. Segmented frames are not
supported.

`FB_HAN_DECODE` decodes the DLMS data-notification in `Info` when `Execute` is TRUE:

| Format | Meters | Body | Resolution |
|---|---|---|---|
| 1 | Aidon | OBIS + value + scaler/unit | from the message |
| 2 | Kamstrup | OBIS + value | current 0.01 A, voltage 1 V, energy 0.01 kWh |
| 3 | Kaifa (the meters Nuri installed) | values by position (1, 9, 13, 14 or 18 elements) | current 0.001 A, voltage 0.1 V, energy 1 Wh |

Outputs:
- Power in W or var: `ActivePowerImport`, `ActivePowerExport`, `ReactivePowerImport`, `ReactivePowerExport`.
- `CurrentL1..L3` in A and `VoltageL1..L3` in V.
- Energy in kWh or kvarh: `EnergyImport`, `EnergyExport`, `ReactiveEnergyImport`, `ReactiveEnergyExport`.
- The meter clock: `ClockYear` .. `ClockSecond` and `ClockValid`.
- The meter's own texts, as ASCII bytes with a length: `ListVersion`, `MeterId` and `MeterType`. `MeterIdNumber` gives the meter ID as a number.
- `ListNumber`: 1 for power only, 2 adds current and voltage, 3 adds energy.

The block finds the format in each message, so it needs no input for the meter. `Vendor` (new
in 0.2.0) says which meter it is: 1 Aidon, 2 Kamstrup, 3 Kaifa, from the list version text
(`AIDON_…`, `Kamstrup_…`, `KFM_…`) or, before that text has come, from the format.
`ExpectedVendor` (0 = any) is a check: a message from another kind of meter is not decoded and
gives ErrorId 5. Other HAN readers that pick the meter by an input read fixed byte positions;
this one follows the DLMS structure, so a single-phase meter, a shorter list or a new list
version with the same OBIS codes is read as well.

Values that are not in a message keep their last value. OBIS codes are matched on C.D, so
1.0.1.7.0 and 1.1.1.7.0 are the same.

With the PLC's own port:

```
Han : FB_SERIAL_PORT;   Frame : FB_HAN_FRAME;   Meter : FB_HAN_DECODE;

Han(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2);
Frame(Data := Han.RxData, Count := Han.RxCount);
Meter(Execute := Frame.FrameReady, Info := Frame.Info, InfoLength := Frame.InfoLength);
```

With a serial module:

```
Port : FB_SERIAL_4;   Frame : FB_HAN_FRAME;   Meter : FB_HAN_DECODE;

Port(Inputs := SerIn, Outputs := SerOut, Enable := TRUE, RxClear := Clear);
Frame(Data := Port.RxData, Count := Port.RxCount);
Meter(Execute := Frame.FrameReady, Info := Frame.Info, InfoLength := Frame.InfoLength);
Clear := Port.RxCount > 0;
```

`Main.st` is the lab program (position 24 on the lab node), with a raw byte log for
capturing frames.

## Status

The blocks are tested in `crates/procerion-runtime/tests/ams_han.rs` with frames built from
the documented layouts. They have not been run against a real meter yet. Test that in the
lab, and add frames captured from the meter to the test.
