# Procerion Energy Prices 0.1.0

A price series from the PLC's own data sources, checked before it is used, and a charging
plan made from it. MIT, STruC++ 0.7.0. `Main.st` is an example, not an export.

| Block | What it does |
|---|---|
| `FB_PRICE_SERIES` | Up to 192 periods [StartTime, EndTime) with a price each; checks a new series, keeps the last approved one, and tells the price now, the next price, how far ahead prices are known, min/max/time-weighted mean from now, and holes |
| `FB_PRICE_OPTIMIZER` | Picks the cheapest periods before a deadline that give the energy needed, with a highest price and a price at or below which it always charges; `Charge` while Now is in a planned period |

## Times

Times are seconds since 1970-01-01 00:00:00 UTC in LINT. A data source on the Procerion
runtime (v0.68.0 or newer) turns a time such as `2026-12-09T13:00:00+01:00` into this when
the variable is an integer type, and `UTC_SECONDS()` gives the PLC's clock in the same form.
The blocks themselves take `Now` as an input, so they can be tested with fixed data and run on
OpenPLC with a clock of one's own.

## From a data source

In the Data Sources editor, *Add series … → Price periods* on a web source fills in the four values for
an `FB_PRICE_SERIES` instance: the start, end and price of each element of the answer's array
(count 192, first 1) and `Count` from the number of elements. For a service that answers
`[{"time_start": "...", "time_end": "...", "NOK_per_kWh": 0.71}, ...]` the pointers are the
array (empty) and the fields `/time_start`, `/time_end` and `/NOK_per_kWh`.

## FB_PRICE_SERIES

- A new series must have its periods in time order, each ending after it starts, none
  overlapping. One that does not is refused (`Rejected`, `ErrorId` 1 negative count, 2 a period
  that does not end after it starts, 3 out of order or overlapping, `ErrorIndex` = the period);
  the last approved series stays. `Count` 0 keeps it too. Over 192 periods: the first 192.
- `Revision` counts each newly approved series.
- `Valid` is TRUE only while an approved period holds `Now`; when the prices run out it goes
  FALSE even when the data source still answers. `HoursAhead` tells how far they reach.
- Holes are allowed and counted in `Gaps`; between two periods no price is known.

## FB_PRICE_OPTIMIZER

- Call it after the series, with the same `Now`, and lower `EnergyNeeded` as the charging goes
  on; the plan is made again each second, on a new series and on changed inputs.
- `Plan[i]` follows the series' approved periods; `Threshold` is the highest price planned,
  `PlannedCost` the price of the energy needed (the last period may give more than needed).
- `ErrorId` 1 no approved period after Now, 2 `Power` not above 0, 3 `Deadline` has passed,
  4 `EnergyNeeded` below 0. `Feasible` is FALSE when the periods before the deadline (below
  `MaxPrice`) do not give the energy.
