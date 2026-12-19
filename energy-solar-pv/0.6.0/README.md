# Procerion Energy - Solar & PV 0.6.0

0.6.0 takes times as TIME, the way TON and TOF do (for example `T#500ms`,
`T#5s`, `T#1h`), instead of REAL seconds. Behaviour is otherwise unchanged from 0.5.0;
the blocks still compute in seconds inside, and the other exports are unchanged.

| Block | 0.5.0 → 0.6.0 |
|---|---|
| `FB_DEMAND_TRACKER` | `PeriodS`, `CycleTimeS` → `Period`, `CycleTime`; output `ElapsedS` → `Elapsed` |
| `FB_PEAK_SHAVING` | `ElapsedS`, `PeriodS` → `Elapsed`, `Period` |

0.5.0 added FB_TARIFF_ENGINE.
MIT, STruC++ 0.7.0. Energy.SolarPV is descriptive metadata, not an ST prefix.
Libraries > Energy Solar/PV example previews this release. Older installed
versions and project source locks remain unchanged.

## FB_TARIFF_ENGINE contract

This is a stateless linear cost calculation for ONE caller-selected snapshot
and ONE consistent currency. The block does not know which currency is used.
All rates/quantities and the chosen DemandKW basis must describe the same intended
cost scope. No real provider tariff or current energy price is bundled.

- ImportCost = ImportEnergyKWh * ImportPricePerKWh.
- ExportCredit = ExportEnergyKWh * ExportPricePerKWh.
- NetEnergyCost = ImportCost - ExportCredit.
- DemandCost = DemandKW * DemandPricePerKW.
- TotalCost = NetEnergyCost + DemandCost + AppliedFixedCharge.

Energy and power quantities, demand price and fixed charge must be finite and
nonnegative. Import/export energy prices are finite SIGNED values. A negative
import price makes import a credit; a negative export price makes export a cost.
Zero is valid throughout. A negative TotalCost is a valid net credit.
The caller selects the demand basis (e.g. configured billing demand or a scenario
estimate); instantaneous power, period average and billing peak are not treated
as interchangeable or selected automatically.

Disable returns zero costs and Valid TRUE if all input parameters are valid.
It suppresses the fixed charge too. Invalid parameters return zero costs and
Valid FALSE, even while disabled. Products/sums are calculated internally in
LREAL; if any exposed component or the total cannot fit REAL, the ENTIRE enabled
calculation is rejected with zero outputs. This also rejects overflowing import
and export components that happen to cancel to a finite net cost. Always check
Valid; zero alone does not establish that a calculation succeeded.

Outputs are rounded REAL values, not integer minor currency units or an invoice
rounding policy. Total is calculated from LREAL intermediates, not by summing
individually rounded component outputs. Small display-rounding differences can
therefore occur. Repeated calls with the same snapshot return the same costs;
they do not accumulate costs or charge the fixed fee repeatedly. Conversely,
summing snapshots would duplicate their energy/demand/fixed charges unless the
application explicitly segments and allocates those quantities.

A rate applies to the ENTIRE supplied energy quantity. If prices change, compute
cost per matching energy interval and accumulate it externally; do not apply the
latest rate retroactively to a whole day/month. Time-of-use calendars, tiered
tariffs, tax/VAT, demand-peak selection, billing-period alignment, historical
rates, currency conversion, durable ledgers and invoicing are future integration
work. This block performs no price lookup, network operation or PLC upload.

Example Main.st uses illustrative rates: 60 kWh import at 1.2, 10 kWh export at
0.5, demand basis 110 kW at 2 and fixed charge 10. Results are 72 import cost,
5 export credit, 67 net energy, 220 demand and 297 total currency units. Rates
are deliberately generic and are not a statement about any provider's tariff.
