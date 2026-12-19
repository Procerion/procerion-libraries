# Procerion Energy - Solar & PV 0.3.0

Adds FB_BATTERY_DISPATCH; grid-limit and demand-tracker exports are unchanged.
MIT, STruC++ 0.7.0. Energy.SolarPV is descriptive metadata; ST types use no
namespace prefix. Libraries > Energy Solar/PV example previews this release.
Older installed versions and embedded project snapshots stay locked.

## FB_BATTERY_DISPATCH contract

RequestKW is an ABSOLUTE signed battery-power request: positive discharge reduces
grid import; negative charge increases grid import. MaxChargeKW/MaxDischargeKW
are finite nonnegative kW capabilities supplied by the caller. Zero is valid.
SOCPercent must be finite and within [0,100]. MinSOCPercent/MaxSOCPercent define
an ordered window: 0 <= MinSOCPercent < MaxSOCPercent <= 100.

While enabled, available discharge is MaxDischargeKW only if SOC > MinSOCPercent;
at/below the minimum it is zero. Available charge is MaxChargeKW only if
SOC < MaxSOCPercent; at/above the maximum it is zero. A depleted battery can
still charge and a full battery can still discharge. Values outside the operating
window but inside [0,100] are valid and gate the appropriate direction.

SetpointKW clamps RequestKW to [-AvailableChargeKW, AvailableDischargeKW].
UnservedKW = RequestKW - SetpointKW, preserving request direction. Limited means
the request was changed by a capability, SOC or disable limit. SOCBlocked means
an enabled nonzero request is in a direction blocked by its SOC threshold;
zero capacity alone does not set SOCBlocked. A zero request has neither flag.

Disable clears both available capacities and SetpointKW; UnservedKW still shows
the valid requested power and Limited indicates a nonzero suppressed request.
SOCBlocked is FALSE while disabled. All numeric inputs are validated even while
disabled. Invalid inputs clear every output, with Valid FALSE. The caller must
check Valid rather than interpreting a zero setpoint as a successful calculation.
Recovery recalculates immediately; instances have no accumulated control state.

## Import-limit example and existing battery action

Main.st combines grid-limit and dispatch calculations. The meter is assumed to
include battery action, with simultaneous ActualBatteryKW using the same sign.
Pre-battery grid power = MeasuredGridKW + ActualBatteryKW. Grid-limit reduction
against that reconstructed baseline becomes the absolute battery request.
PredictedGridKW = reconstructed baseline - accepted SetpointKW; any remaining
overload is calculated after SOC/capability limits, rather than assumed resolved.

With no existing action, 120 kW import / 100 kW limit / 15 kW capacity request
15 kW discharge and predict 105 kW import. If the battery is already discharging
15 kW and the meter reads 105 kW, the reconstructed baseline is still 120 kW:
the absolute request remains 15 kW. At the minimum SOC it becomes zero and
predicted import returns to 120 kW. Native tests include a repeated synthetic
meter/actuator loop to catch alternating zero/full requests in this simple model.

The example assumes additive, immediate, lossless response and synchronized valid
measurements. It is not a verified physical feedback controller. Drivers, BMS
faults/interlocks, stale-data detection, SOC quality, efficiency, reserve-energy
planning, ramp/hysteresis, min on/off times and real actuator feedback remain
integration work. Instantaneous SOC gating does not predict whether sustained
dispatch will cross a boundary. No battery driver, I/O, PLC upload or physical
grid-limit verification is performed by this source library.
