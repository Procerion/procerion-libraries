# Procerion EV chargers 0.1.1

MIT. Needs STruC++ 0.8.1 (the Procerion runtime) and the libraries **serial** (FB_SERIAL_PORT) and
**modbus** (FB_MODBUS_MASTER); the manifest names them under `[[requires]]`, and Studio (0.999.316
or newer) adds them with this library. 0.1.1 is 0.1.0 with that requirement; the blocks are the
same.

## FB_VESTEL_EVC04

A Vestel EVC04 charger, also sold as Malmbergs EVC04 and under other names, over Modbus TCP. It
follows Vestel's *EVC04 Modbus TCP/IP Specification* v1.5: port 502, unit 255, and at most one
Modbus master at a time, so it cannot run together with another energy manager. Turn on Modbus TCP
in the charger's installer settings (local load management).

The block keeps its own connection (`Address := 'tcp://<ip>:502'`). Every `Interval` (1 s) it:

- writes the charging current to register 5004 in whole amperes; below 6 A it writes 0, which
  pauses the charging;
- writes the alive register (6000 := 1);
- reads the state (1000–1002), the cable (1004), the fault code, the current on L1 and the power.

Every tenth round it also reads the voltages, the meter (0.1 kWh), the session's energy and length,
and the current limits of the session, the charger and the cable.

After each connection, and when they change, it writes the failsafe current (2000) and the failsafe
timeout (2002, 20 s by default). The charger falls back to the failsafe current when the PLC stops
writing alive. 0 A stops the charging when the PLC is gone.

Vestel's read-only registers are read as input registers (function 4). A charger that refuses
that is read with function 3 instead, shown in `ReadFunctionUsed`.

Outputs:

- `Online`, `CarConnected`, `Charging`.
- `State` (OCPP: 0 Available … 2 Charging, 3 SuspendedEVSE, 4 SuspendedEV … 8 Faulted).
- `EquipmentState`, `CableState`, `FaultCode`.
- `CurrentL1..L3` (A), `VoltageL1..L3` (V), `PowerKW`, `MeterKWh`, `SessionKWh`, `SessionDuration`.
- `SessionMaxA`, `EvseMinA`, `EvseMaxA`, `CableMaxA`.
- `WrittenA`, `Rounds`.
- `Error`, `ErrorId`, `ExceptionCode`, `Failures`. `ErrorId` is the Modbus master's (2 no answer,
  3 exception, 4 broken answers), or 10 + the port's error when the connection is down (14 lost).

See `Main.st`: the charger together with FB_EV_POWER_ALLOCATION (energy-ev) and the electricity
meter's HAN port (ams-han).
