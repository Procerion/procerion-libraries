(* Procerion Energy Prices 0.1.0 example.
   A data source fills Prices.StartTime, Prices.EndTime and Prices.Price (count 192, first 1,
   LINT/LINT/REAL) and Prices.Count (the data source's length) from the answer of a spot price
   service. Call the series first, then the optimizer, with the same Now.
   The car needs 20 kWh by 07:00 UTC (example time), charging at 11 kW, never above 3.00
   per kWh, and always when the price is negative. *)
PROGRAM Main
VAR
    Now : LINT;
    Prices : FB_PRICE_SERIES;
    Charging : FB_PRICE_OPTIMIZER;
    EnergyNeeded : REAL := 20.0;
    Deadline : LINT := 0;
    ChargerOn : BOOL;
END_VAR
Now := UTC_SECONDS();
Prices(Now := Now);
Charging(Series := Prices, Now := Now, Deadline := Deadline, EnergyNeeded := EnergyNeeded,
    Power := 11.0, MaxPrice := 3.0, ChargeBelow := 0.0);
ChargerOn := Charging.Charge;
END_PROGRAM
