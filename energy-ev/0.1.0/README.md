# Procerion Energy - EV charging 0.1.0

MIT. Built with STruC++ 0.7.0, so it runs on the Procerion runtime and on OpenPLC.

## FB_EV_POWER_ALLOCATION

Shares the power the grid connection has left between up to 8 chargers (IEC 61851 mode 3).
Each charger gets a current between its minimum and its maximum, or 0, which pauses it.

- **Power for the chargers:** `GridLimitKW` minus the rest of the building's load. The rest is
  the measured grid import `GridPowerKW` minus what the chargers draw now (`ChargerKW`).
- **Without a fresh meter value:** when `GridValid` is FALSE, `FallbackKW` is used instead.
- **Order:** chargers with a car (`Connected`) are taken by `Priority`, lower first. Among chargers
  with the same priority, the ones already charging come first, then the lowest number.
- **Minimum:** each charger gets its minimum while the power lasts. A charger whose minimum
  does not fit is paused.
- **The rest:** shared equally, each charger up to its maximum.
- **Restart:** a paused charger starts again only after `RestartDelay`. A newly connected car
  starts at once.
- **Defaults:** `Phases` 1 or 3 (0 = 3), `MinCurrentA` 0 = 6 A, `MaxCurrentA` 0 = 16 A, per phase
  at `VoltageV`.
- **Outputs:** `CurrentA` (the setpoint), `Charging`, `PowerKW`, `AvailableKW`, `AllocatedKW`,
  `OtherLoadKW`, `SpareKW`, `Waiting`, `Valid`, `ErrorId`.
  - ErrorId 1: `Count`.
  - ErrorId 2: a charger's phases or currents.
  - ErrorId 3: `GridLimitKW`, `FallbackKW`, `VoltageV` or `CycleTime`.

The block assumes the load is spread evenly over the phases. A 1-phase charger counts with
its own power, not with the load on its phase.

### Not yet

- Limits per phase.
- Ramps.
- Talking to the chargers (Modbus, OCPP).
- Energy each car still needs.
- A price plan (see `FB_PRICE_OPTIMIZER` in energy-prices).

See `Main.st` for an example.
