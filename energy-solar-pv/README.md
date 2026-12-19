# Procerion Energy - Solar & PV 0.1.0

First Energy package: FB_GRID_POWER_LIMIT, a stateless calculation of incremental
power reduction. MIT, STruC++ 0.7.0. Energy.SolarPV is descriptive metadata;
the current ST type name is FB_GRID_POWER_LIMIT without a namespace prefix.
This release is one calculation block, not the complete ACDC Energy demo.

Use Libraries > Energy Solar/PV example to preview/install, then Add to target.
Foundation, Signal Processing and Energy have different package IDs and can
coexist in a target. Source snapshots are version/hash locked in project schema 6.
General dependencies, automatic upgrades and uninstall remain future work.

## FB_GRID_POWER_LIMIT contract

All power values are REAL kW. GridPowerKW is signed: positive means grid import,
negative means export. ImportLimitKW and AvailableReductionKW must be finite
and nonnegative. GridPowerKW must be finite. A zero import limit means no import
is allowed; it is a valid limit. Zero available capacity is valid.

For valid inputs:

- RequiredReductionKW = max(GridPowerKW - ImportLimitKW, 0).
- OverLimit compares the supplied measurement to the limit, before any request.
- ReductionRequestKW = min(RequiredReductionKW, AvailableReductionKW) if enabled;
  it is zero when disabled. It cannot be negative or request extra import/export.
- UnservedReductionKW is required reduction minus the issued request.
- PredictedGridPowerKW is the supplied measurement minus the request.
- CapacityLimited means an enabled request is capped below the required amount.
  It is FALSE when disabled; UnservedReductionKW still exposes the full shortfall.

Below/at the limit, no reduction is requested. Export stays signed and unchanged.
Disable stops requests while retaining valid measurement/shortfall information.
Invalid inputs clear every numeric/Boolean output except Valid, which is FALSE;
this is an invalid calculation, not evidence that the grid is below its limit.
Recovery recalculates immediately; instances have no accumulated control state.

Example: 120 kW import, 100 kW limit and 15 kW capacity give a 20 kW requirement,
15 kW request, 5 kW unserved and 105 kW predicted import. OverLimit and
CapacityLimited are TRUE. With 25 kW capacity, request is 20 kW and unserved zero.

The request is ADDITIONAL reduction relative to the supplied measurement.
It is not an absolute battery discharge/load setpoint. Feeding it directly to
an absolute actuator in a feedback loop can oscillate as measured import changes.
A future dispatch/controller must track existing actions, capacity, ramp limits,
measurement quality and feedback. Predicted power assumes the requested reduction
is achieved one-for-one; it is neither an observation nor a verified grid limit.

This block has no device driver, connection, SOC policy, export limitation,
period-demand calculation, PI controller, alarm journal or persistent storage.
It cannot detect stale but finite meter readings; validate measurement quality
externally. Native/ST/FBD tests are offline and perform no PLC upload or I/O.
