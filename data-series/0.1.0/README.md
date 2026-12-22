# Procerion Data Series 0.1.0

A time series from the PLC's own data sources, checked before it is used: a weather forecast,
a pollen forecast, a tide, or any other measured or forecast quantity. MIT, STruC++ 0.7.0.
`Main.st` is an example, not an export.

| Block | What it does |
|---|---|
| `FB_TIME_SERIES` | Up to 192 points (Times, Values); checks a new series, keeps the last approved one, and tells the value now and at Now + Ahead (held or interpolated), the next value, and minimum, maximum, time-weighted mean and sum over a window from now |

## Times

Times are seconds since 1970-01-01 00:00:00 UTC in LINT. A data source on the Procerion
runtime turns a time such as `2026-12-22T11:00:00Z` into this when the variable is an integer
type; a Unix time (Open-Meteo with `timeformat=unixtime`) is already in this form.
`UTC_SECONDS()` gives the PLC's clock. `Now` is an input, so the block can be tested with fixed
data.

## Points without a value

A forecast often lacks a value at some points: MET Norway gives `next_1_hours` only for the
first days, Open-Meteo gives `null` for pollen out of season. From runtime v0.94.0 a data
source writes NaN into a REAL or LREAL array element for `null` or a missing field, and
`FB_TIME_SERIES` leaves such points out: `HasValue`/`HasAhead` are FALSE, and `Samples` counts
only the points with a value.

## From a data source

In the Data Sources editor, *Add series … → Time series* fills in three values for an
`FB_TIME_SERIES` instance: `Times` (LINT, with `Count` from the number of elements) and
`Values` (REAL), from one array of objects (MET: the array `/properties/timeseries` with the
fields `/time` and `/data/instant/details/air_temperature`) or from two parallel arrays
(Open-Meteo: `/hourly/time` and `/hourly/temperature_2m`, fields empty). *From an example …*
makes whole sources for MET Norway, Open-Meteo weather, pollen and sea level.

## FB_TIME_SERIES

- A new series must have strictly increasing times. One that does not is refused
  (`Rejected`, `ErrorId` 1 negative count, 2 a time not after the one before, `ErrorIndex`
  the point), and the last approved series stays. `Count` 0 keeps it too. More than 192
  points: the first 192 are used.
- A point holds from its time until the next one. The last one holds for `Hold`, or with
  `Hold` T#0s for the spacing of the last two points. `Valid` is TRUE while the series holds
  `Now`; it goes FALSE when the forecast runs out.
- `Value` is the value now, `ValueAhead` the value at `Now + Ahead`. With `Interpolate` the
  value goes in a straight line between two points that both have a value.
- `Minimum`, `Maximum`, `Mean` and `Sum` are over the points that hold some part of
  `[Now, Now + Window)` (`Window` T#24h by default): `Mean` weighted by the time each point
  holds in the window, `Sum` the plain sum of the points, so an hourly precipitation gives the
  millimetres in the window. `Samples` 0: no point with a value, the figures are 0.0.
- `PointTime`/`PointValue`/`Points` are the approved series, `Revision` counts new ones.
