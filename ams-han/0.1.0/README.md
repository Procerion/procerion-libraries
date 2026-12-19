# Procerion AMS HAN 0.1.0

The HAN port of Norwegian smart electricity meters (AMS) with the Procerion runtime. MIT,
STruC++ 0.7.0. Written from the public DLMS/COSEM HDLC description and the meter vendors'
HAN documentation; no vendor library code is used.

The meter pushes a message every few seconds over M-Bus physics. A level converter (for
example Relay PW001G) turns it into an RS-232 line, typically 2400 baud, 8 data bits, even
parity, 1 stop bit (Kamstrup: no parity). Wire it one to one: the PLC's TX to the converter's
TX, RX to RX. Nothing is sent to the meter, and the grid company opens the HAN port on request.
An M-Bus master module (WAGO 753-649) cannot read it: the HAN port is itself the M-Bus master.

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
| 3 | Kaifa (also sold as Nuri) | values by position (1, 9, 13, 14 or 18 elements) | current 0.001 A, voltage 0.1 V, energy 1 Wh |

Outputs:
- Power in W or var: `ActivePowerImport`, `ActivePowerExport`, `ReactivePowerImport`, `ReactivePowerExport`.
- `CurrentL1..L3` in A and `VoltageL1..L3` in V.
- Energy in kWh or kvarh: `EnergyImport`, `EnergyExport`, `ReactiveEnergyImport`, `ReactiveEnergyExport`.
- The meter clock: `ClockYear` .. `ClockSecond` and `ClockValid`.
- The meter's own texts, as ASCII bytes with a length: `ListVersion`, `MeterId` and `MeterType`. `MeterIdNumber` gives the meter ID as a number.
- `ListNumber`: 1 for power only, 2 adds current and voltage, 3 adds energy.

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
