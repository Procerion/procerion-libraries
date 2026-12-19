# Procerion Modbus 0.3.0

A Modbus master run by the PLC program, and the PLC as a Modbus RTU slave. The master asks one request at a time: Modbus RTU on a serial line
(RS-485 or RS-232) or Modbus TCP. Use it when the program itself decides what to ask and when,
for example an energy meter read every second, a heat pump's setpoint written when it changes,
or a device behind a serial module. For a fixed list of points read every cycle, the runtime's
own Modbus (the device view and the PLC services) needs no program code.

Like the M-Bus master it does not own the line. Call it every cycle with the bytes the port
gave (`RxData`/`RxCount`) and pass `Send`, `TxData` and `TxCount` to the port:
- `FB_SERIAL_PORT` (library `serial`): the PFC200's own `/dev/serial`, a USB adapter, a COM port,
  or `tcp://address:port` for a serial-to-Ethernet converter (RTU framing) or a Modbus TCP device
  (with `Tcp := TRUE`, usually port 502).
- A serial module from `wago-serial` (`FB_SERIAL_4` …): clear its receive buffer the call after the
  bytes are taken (`RxClear := Port.RxCount > 0`).

## FB_MODBUS_MASTER

A rising edge on `Execute` starts a request; `Busy` is TRUE until `Done` or `Error`. The block
keeps the function, address, quantity and unit it started with, so the inputs may change while
it is busy.

| FunctionCode | | |
|---|---|---|
| 1 | read coils | `Quantity` 1–256 → `Bits[0..Quantity-1]` |
| 2 | read discrete inputs | `Quantity` 1–256 → `Bits[0..Quantity-1]` |
| 3 | read holding registers | `Quantity` 1–125 → `Registers[0..Quantity-1]` |
| 4 | read input registers | `Quantity` 1–125 → `Registers[0..Quantity-1]` |
| 5 | write one coil | `Coils[0]` |
| 6 | write one register | `Values[0]` |
| 15 | write coils | `Coils[0..Quantity-1]`, `Quantity` 1–256 |
| 16 | write registers | `Values[0..Quantity-1]`, `Quantity` 1–123 |

- `Address` is the protocol address 0–65535. A data sheet that numbers registers from 40001 or
  30001 usually means address 0 for its first one.
- `Unit` 1–247 is the slave. Unit 0 sends a write to every slave on an RTU line and waits for no
  answer. With Modbus TCP, `Unit` is the unit identifier a gateway uses (often 1 or 255).
- RTU: the silence before each request is at least 3.5 characters at `Baud`; `Pause` makes it
  longer for a slow device. The rest of a broken answer is waited out before a new request.
- `Timeout` (T#1s) runs from the request and again from each byte received. A request without an
  answer, or with a broken one, is sent again `Retries` (2) times.
- ErrorId: 1 the inputs, 2 no answer, 3 an exception from the slave (`ExceptionCode`: 1 illegal
  function, 2 illegal data address, 3 illegal data value, 4 device failure, 6 busy, 11 no answer
  from the device behind a gateway), 4 broken answers (a wrong checksum, another unit, function
  or length). `ChecksumErrors` counts answers with a wrong CRC.

## FB_MODBUS_POLL (new in 0.2.0)

A list of up to 16 jobs asked by the block itself, so the program needs no steps of its own. Job i
is `Units[i]`, `Functions[i]`, `Addresses[i]`, `Quantities[i]` and `Offsets[i]`:
- A read (1–4) puts its answer at `Offsets[i]` in `In` (registers) or `InBits` (bits), 512
  places each, every `Interval` (T#1s).
- A write (5, 6, 15, 16) takes its values from `Out` or `OutBits` at `Offsets[i]` (256 places each)
  and is sent in the first round after `Enable`, then in each round where the values differ from
  those last written well, so a change goes out within `Interval` and nothing is written again
  while it stays the same.

Per job: `Ok`, `ErrorId` (as the master's; 1 also when the job does not fit in its table),
`ExceptionCode` and `Failures` in a row. A job that fails keeps its last values in the table.
`NewData` is TRUE for one call at the end of each round, `Rounds` counts them and `Asking` is
the job being asked.

```
Poll(Enable := TRUE, Count := 2, Units := Units, Functions := Functions, Addresses := Addresses,
     Quantities := Quantities, Offsets := Offsets, Out := Out, Baud := 19200,
     RxData := Port.RxData, RxCount := Port.RxCount);
Power := MB_TO_REAL(Poll.In[0], Poll.In[1], FALSE);
```

## FB_MODBUS_SLAVE (new in 0.3.0)

The PLC as a Modbus RTU slave, for example for a building management system that asks it over
RS-485. It answers functions 1–6, 15 and 16 from the program's own tables, addresses 0–255:
- `Holding` (functions 3, 6, 16) and `Coils` (1, 5, 15) are VAR_IN_OUT, so a write from the
  master lands in the program's arrays; `Written` is TRUE for that call with `WrittenAddress` and
  `WrittenQuantity`.
- `InputRegisters` (4) and `DiscreteInputs` (2) are read only.
- With `Writable := FALSE` a write gets exception 1. A request outside the tables gets exception
  2, a bad quantity exception 3. A write to unit 0 (a broadcast) is carried out and not answered.

The line is shared: the slave hears the requests to other units and their answers too. A PLC
cycle is too coarse to see the 3.5 character silence that ends a message, so the slave finds the
end from the possible lengths of a request and of an answer, and takes the one whose CRC is right.
What is left of a broken message is dropped after `Silence` (T#50ms) without a new byte.
`Requests`, `ChecksumErrors` and `Exceptions` count. For Modbus TCP the runtime has its own
server, set up under the PLC services.

```
Slave(Enable := Port.Ready, Unit := 7, Holding := Holding, Coils := Coils,
      InputRegisters := Measured, DiscreteInputs := Alarms,
      RxData := Port.RxData, RxCount := Port.RxCount);
```

## 32-bit values

Many devices hold a REAL or a DINT in two registers. Most put the high word first, in the register
with the lower address; a data sheet that calls the order CDAB, "word swapped" or "little-endian
words" needs `Swap := TRUE`.

- `MB_TO_REAL(First, Second, Swap)`, `MB_TO_DINT(…)`, `MB_TO_UDINT(…)`: the value from two
  registers, `First` at the lower address.
- `MB_REAL_WORD(Value, Index, Swap)`, `MB_DINT_WORD(…)`: register `Index` (0 or 1) of a value, for
  a write with function 16.

## Example

`Main.st` reads a meter's power every second on `/dev/serial` and writes a setpoint when it
changes.

## Status

Tested in `crates/procerion-runtime/tests/modbus.rs` against a simulated slave over TCP on
127.0.0.1, through `FB_SERIAL_PORT`, with RTU framing and with Modbus TCP framing:
- every function
- the frames byte for byte (CRC, MBAP header)
- answers that come in parts
- an exception
- a unit that does not answer
- a spoilt checksum asked for again
- a broadcast
- the conversions
- a list of six jobs with `FB_MODBUS_POLL`: reads every interval, a write sent again only after a
  change, a unit that does not answer and a job that does not fit
- `FB_MODBUS_SLAVE` asked by a simulated master: every function, the answers byte for byte,
  exceptions, requests to other units, a broadcast, a broken request, and another slave's answer
  just before a request

The program builds for linux-arm. It has not run against a real device yet.
