# Procerion M-Bus 0.5.0

An M-Bus master (EN 13757-2 link layer, EN 13757-3 application layer) in ST, for water, heat,
gas and electricity meters on a wired M-Bus. MIT, STruC++ 0.8.1. Written from the standards'
public descriptions; no vendor library code is used.

The PLC is the master. A level converter (for example Relay PW20) gives the bus as a serial
line, usually 2400 baud, 8 data bits, even parity, 1 stop bit. The blocks do not own the
line: they take the bytes received and give the bytes to send, so they work with the PLC's own
port (`FB_SERIAL_PORT` from `libraries/serial`) and with a serial module on the K-bus
(`libraries/wago-serial`). A smart electricity meter's HAN port is not M-Bus in this sense (the
meter is the master there); read it with `libraries/ams-han`.

With Relay's PW20 (MR006, M-Bus master level converter, from its data sheet, version 1.1):
- Up to 20 unit loads (an AnDi 4 is one), 300–9600 baud, permanently short-circuit proof.
- RS-232 one to one: its RX (DB9 pin 2) is the line the PLC receives on, TX (pin 3) the one it
  sends on. It sets DSR high and links RTS/CTS and DTR/DCD itself, so no handshake is needed.
- Echoes are suppressed: the PLC does not receive its own requests.
- The RS-232 side is not isolated from the M-Bus and the supply (10–27 V AC or 10.5–28 V DC);
  use the variant with the optical interface (MR006 IR) where isolation is needed.

## Blocks

`FB_MBUS_METERS` reads a list of up to 16 meters, one after the other, every
`Interval` (T#60s). Meter i is read at `Addresses[i]`, or by its secondary address when
`SecondaryIds[i]` is not 0. It keeps, per meter:
- `Ok`, `ErrorId` (as the master's, or 10 + the decoder's) and `Failures` (failed readings in a row)
- `Id`, `Medium` and `Status`
- `Energy`, `Volume`, `Power`, `VolumeFlow`, `FlowTemperature`, `ReturnTemperature`,
  `ExternalTemperature` and `Pressure` (new in 0.3.0)

A meter that fails keeps its last values. `NewReading`/`Last` say which meter was just read, and
the telegrams pass through, so another `FB_MBUS_DECODE` can take more from them.

`FB_MBUS_MASTER` sends the requests and waits for the answers. A rising edge on `Execute`
starts one; `Busy` is TRUE until `Done` or `Error`.

| Mode | |
|---|---|
| 0 | read: SND_NKE (an answer is not required), then REQ_UD2 until the meter has no more telegrams (DIF 1F), at most `MaxTelegrams` |
| 1 | ping: SND_NKE, `Done` when the meter acknowledges (with `Secondary`: when one is selected) |
| 2 | give the meter at `Address` the primary address `NewAddress` (SND_UD, CI 51) |
| 3 | send user data: SND_UD with `UserCI` (16#51) and `UserData[0..UserLength-1]` (at most 245 bytes), `Done` when the meter acknowledges with E5 (new in 0.4.0) |

- `Address`: a primary address 0..250, or 254 for the only meter on the line.
- `Secondary` TRUE selects by secondary address (CI 52, then address 253):
  - `SecondaryId` is the meter's identification number written as hex, for example 16#12345678, with F for any digit.
  - `SecondaryManufacturer`, `SecondaryVersion` and `SecondaryMedium` are 16#FFFF/16#FF for any.
- The frame count bit is set in the first REQ_UD2 after SND_NKE and toggled for each next
  telegram. A request without an answer is sent again with the same bit, so the meter repeats its
  telegram.
- `Timeout` (T#1s) runs from the request and again from each byte received. `Retries` (2) and `Pause` (T#50ms, the silence before a request) are inputs.
- ErrorId: 1 the inputs, 2 no answer, 4 no meter has the secondary address, 5 bytes came but no
  valid answer (new in 0.5.0): two or more meters answered at once, or noise. `Incomplete`: more
  telegrams than `MaxTelegrams`. `ChecksumErrors` counts the answers that came with a wrong checksum.

Each answer is given as a telegram: `TelegramReady` for one call, `First` for the first one of a
reading, `CI`, `Data[0..Length-1]`, and `Answered` (the address in the answer).

`FB_MBUS_DECODE` reads the telegrams of one reading. It takes:
- CI 72 with the fixed header: `Id`, `Manufacturer` (three letters), `Version`, `Medium`, `Access`, `Status`.
- CI 7A with the short header.
- CI 78 without a header.

The records, at most 32, end up in parallel arrays:

| Output | |
|---|---|
| `Quantity[i]` | 1 energy kWh, 2 volume m³, 3 mass kg, 4 on time h, 5 operating time h, 6 power kW, 7 volume flow m³/h, 8 mass flow kg/h, 9 flow temperature °C, 10 return temperature °C, 11 temperature difference K, 12 external temperature °C, 13 pressure bar, 14 date YYYYMMDD, 15 date and time YYYYMMDDhhmm[ss], 16 heat cost allocator units, 17 fabrication number, 18 enhanced identification, 19 bus address, 20 voltage V, 21 current A, 0 other (see `Vif`) |
| `Value[i]` | in that unit, whatever unit the meter sent (Wh, MWh, MJ, GJ, l, m³/min … are converted) |
| `Func[i]` | 0 current, 1 maximum, 2 minimum, 3 during an error |
| `Storage[i]`, `Tariff[i]`, `SubUnit[i]` | from the DIF and DIFEs; 0 is the current value |
| `Vif[i]` | the VIF, with FB/FD in the high byte for the extension tables |
| `Vife[i]` | the first VIF extension without its extension bit, -1 for none (16#40 lower limit, 16#48 upper limit; new in 0.3.0) |

The data fields it reads:
- integers of 8–64 bits
- BCD with 2–12 digits, negative with F in the top nibble
- 32-bit REAL
- dates of type G, F and I
- variable length: text, BCD and binary

A text of digits only (a fabrication number) becomes a number.

VIF extensions (VIFE) that change a value's meaning, for example a correction factor, are not
applied.

`Energy`, `Volume`, `Mass`, `Power`, `VolumeFlow`, `FlowTemperature`, `ReturnTemperature`,
`TemperatureDifference`, `ExternalTemperature` and `Pressure` give the first current value of
each, for the usual case. A limit value (`Vife` 16#40–16#5F) is never taken as one.

`ManufacturerData[0..ManufacturerLength-1]` are the bytes after DIF 0F or 1F (at most 32).

ErrorId: 1 another CI, 2 the telegram ends inside a record, 3 an unknown data field. The records
before the fault are kept.

`FB_MBUS_ANDI` (new in 0.3.0) reads one input of a Relay AnDi 1–4 from its decoder:
`Input(Meter := Meter);`. The AnDi is an A/D converter for M-Bus (0/4–20 mA or 0–10 V sensors),
a slave on the bus, not a level converter: the chain is sensor → AnDi → M-Bus → level converter
(PW20) → PLC. Each input is a meter of its own with its own primary and secondary address,
set with Relay's MBCONF. The AnDi answers with the lower limit (VIFE 16#40), the upper limit
(VIFE 16#48) and the measured value, in the unit configured for the input, then an info byte.
The block gives `Value`/`Quantity`, `Lower`, `Upper`, `RangeOverflow`, `NotCalibrated`,
`EepromError` (the AnDi's own status bits 5, 4 and 3), `Input` (1–4), `CurrentMode`,
`WriteProtected` and `Modules`. Use one primary address per input: with address 254 the AnDi
answers for the input chosen by its own selection telegram, which this library does not send.
The AnDi runs at 300 or 2400 baud.

`FB_MBUS_ANDI_SETUP` (new in 0.4.0) builds the AnDi's configuration telegrams from Relay's
manual (section 4), for `FB_MBUS_MASTER` with Mode 3 and `UserCI := 16#51`, so an input can be
set up from the PLC instead of with MBCONF:
- `Command 0`: the input at `Address` gets `NewAddress`, the secondary address `Id`, `Vif` (the
  unit, for example 16#68 pressure in mbar) and `Lower`/`Upper` (the values at 0/4 mA or 0 V and
  at 20 mA or 10 V); `Version` must be the generation the AnDi reports (`Meter.Version`).
- `Command 1`: the input that answers on address 254.
- `Command 2`: write protect the AnDi (only its button removes it); a protected AnDi
  acknowledges new settings but keeps the old ones, so read it again with `FB_MBUS_ANDI`.

```
Setup(Command := 0, NewAddress := 21, Id := 21212121, Version := Meter.Version, Vif := 16#68,
      Lower := 2000, Upper := 20000, Input := 2);
Bus(Execute := Write, Mode := 3, Address := 14, UserCI := 16#51, UserData := Setup.Data,
    UserLength := Setup.Length, RxData := Port.RxData, RxCount := Port.RxCount);
```

Current or voltage mode and 0–20 or 4–20 mA are set inside the AnDi, not by these telegrams.

`FB_MBUS_SCAN` (new in 0.5.0) finds the meters on a line, to fill in the list for
`FB_MBUS_METERS`:
- `Secondary := FALSE` pings the primary addresses `FirstAddress..LastAddress` and reads each one
  that answers once.
- `Secondary := TRUE` searches by secondary address as libmbus does: first with every digit of the
  identification number as a wildcard, then, where several meters answer at once, one digit fixed
  to 0..9 at a time, one level deeper under each value that collides. It finds meters that share a
  primary address or have none, but it is slow: every unused value costs one or two `Timeout`s, so
  keep `Timeout` short (T#300ms at 2400 baud) and `Retries` at 0.

For each meter found (at most 32): `Address`, `Id`, `SecondaryId` (the number written as hex, for
`SecondaryIds`), `Manufacturer`, `Version` and `Medium`. `Collisions` counts the places where meters
could not be told apart, `Probes` the requests, and `Progress` is the address or pattern being
tried. Only meters that answer with the fixed header (CI 72) are listed.

`FB_MBUS_FRAME` is the receiving link layer the master uses. It finds E5, short and long frames
in the byte stream and checks their checksum and stop byte.

## Example

```
Port(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2,
     Send := Bus.Send, TxData := Bus.TxData, TxCount := Bus.TxCount);
Bus(Execute := Read, Address := 5, RxData := Port.RxData, RxCount := Port.RxCount);
Meter(Execute := Bus.TelegramReady, First := Bus.First, CI := Bus.CI, Data := Bus.Data,
      Length := Bus.Length);
(* when Bus.Done: Meter.Energy, Meter.Volume, Meter.Value[i] ... *)
```

With a serial module (`FB_SERIAL_4` …), clear its receive buffer the call after the bytes are
taken (`RxClear := Port.RxCount > 0`), so each call gives new bytes, and use its `TxLength`.

`Main.st` reads a list of meters every minute on `/dev/serial` with `FB_MBUS_METERS`.

## Status

Tested in `crates/procerion-runtime/tests/mbus.rs` against a simulated meter over TCP on
127.0.0.1, through `FB_SERIAL_PORT`. The tests cover:
- two telegrams with the frame count bit
- selection with wildcards, and a secondary address no meter has
- ping without an answer
- a new primary address, then an answer with a wrong checksum that is asked for again
- every kind of data field
- two answers of a Relay AnDi 4 from its manual (`FB_MBUS_ANDI`)
- an AnDi input configured from the PLC, byte for byte, then write protected (`FB_MBUS_ANDI_SETUP`)
- the faults
- a search on a simulated line of four meters, two of them at the same primary address, by primary
  address and by secondary address (`FB_MBUS_SCAN`)
- the list of meters with `FB_MBUS_METERS`, with a meter that does not answer
- `Main.st` itself

The program builds for linux-arm. It has not run against a real meter yet. Try it in the lab,
and add a captured answer from the meter to the test.
