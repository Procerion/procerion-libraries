# Procerion Energy - Solar & PV 0.4.0

Adds FB_PEAK_SHAVING and preserves all three previous exports unchanged.
MIT, STruC++ 0.7.0. Energy.SolarPV is descriptive metadata; use unprefixed
ST type names. Libraries > Energy Solar/PV example previews this release.
Existing package versions and embedded project locks remain unchanged.

## FB_PEAK_SHAVING contract

This stateless discharge-only calculation combines an instantaneous import limit
with a target full-period average import. Power is REAL kW, energy REAL kWh,
time REAL seconds, SOC percent. BaseGridPowerKW is signed PRE-BATTERY power:
positive import, negative export. If a meter includes battery action, reconstruct
it as measured grid + actual signed battery power (+discharge/-charge), using
synchronized measurements. Passing the reduced meter value directly is incorrect.

For an incomplete period:

- Remaining energy budget (kW-seconds) = TargetDemandKW * PeriodS
  - ImportEnergyKWh * 3600, floored at zero.
- AllowedImportKW = min(ImportLimitKW, remaining energy budget / remaining time).
- RequiredDischargeKW = max(BaseGridPowerKW - AllowedImportKW, 0).
- FB_BATTERY_DISPATCH gates that absolute request by Enable, minimum SOC and
  MaxDischargeKW. SetpointKW is nonnegative; the block never requests charging.
- PredictedGridPowerKW = BaseGridPowerKW - accepted SetpointKW.
- RemainingInstantOverloadKW = max(predicted grid - ImportLimitKW, 0).
- ProjectedDemandKW combines energy already imported with positive predicted
  grid import assumed constant for the entire remaining period.

Limited means dispatch could not meet RequiredDischargeKW (also while disabled).
DemandUnreachable means the period target has already been exceeded by recorded
import energy, or the constant-response projection exceeds it. The projection
comparison uses max(1e-6 kW, target * 1e-6) tolerance for REAL rounding. It is a
scenario result, not proof about all future loads, SOC or available battery energy.

PeriodS is [1,86400], 0 <= ElapsedS <= PeriodS. Energy, target, import limit and
discharge capability must be finite and nonnegative; energy must be zero when
elapsed time is zero. SOC is [0,100], with 0 <= MinSOCPercent < 100. A depleted
battery may be valid but has zero discharge capability. Inputs are checked even
while disabled or period-complete. Invalid data or projected-output overflow
clears every output and sets Valid FALSE; always check Valid. Recovery recalculates.

Disable suppresses SetpointKW but still reports allowed import, required reduction,
remaining overload and projected demand with no new battery action. At period
completion, PeriodComplete is TRUE, AllowedImportKW/RequiredDischargeKW and
SetpointKW are zero; projected demand is final recorded energy / full duration.
Instantaneous overload is still reported. The caller must advance/reset the
period; this block does not continue an expired period's dispatch automatically.

Example: half of a 3600-second period has imported 60 kWh. A 100 kW period target
leaves 40 kWh over the remaining half hour, or 80 kW allowed import. With a
110 kW instantaneous limit and 120 kW base power, 40 kW discharge is required.
A 30 kW capability yields 90 kW predicted import and 105 kW projected demand:
Limited/DemandUnreachable are TRUE, despite no instantaneous-limit violation.
A 50 kW capability accepts 40 kW and projects 100 kW. A stricter instantaneous
limit takes precedence. Export never offsets already-recorded positive import.

Main.st composes demand tracking and peak shaving with explicit 1800-second
samples and explicit new-period reset. The large sample is for an inspectable
offline example, not a recommended controller cycle. No wall-clock period
alignment, device driver, stale-data detection, BMS/interlock, reserve energy,
efficiency, forecast optimization or ramp/hysteresis is provided. Sustaining the
predicted dispatch may exhaust a battery; instantaneous SOC gating alone cannot
prove feasibility over the remaining period. State inside the nested dispatch
block is non-retentive. Native tests/ST/FBD builds contact no physical equipment.
