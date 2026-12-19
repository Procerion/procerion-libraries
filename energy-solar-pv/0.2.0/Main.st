(* Offline hour-demand example: each call represents 900 seconds.
   First quarter: 120 kW import; remaining forecast: 80 kW.
   Expected after one call: 30 kWh, 120 kW average, 90 kW projected. *)
PROGRAM Main
VAR
    Demand : FB_DEMAND_TRACKER;
    GridPowerKW : REAL := 120.0;
    ForecastPowerKW : REAL := 80.0;
    NewPeriod : BOOL := FALSE;
    ImportEnergyKWh : REAL;
    AverageDemandKW : REAL;
    ProjectedDemandKW : REAL;
    PeriodFinished : BOOL;
    CalculationValid : BOOL;
END_VAR
Demand(Enable := TRUE, GridPowerKW := GridPowerKW, ForecastPowerKW := ForecastPowerKW,
    PeriodS := 3600.0, CycleTimeS := 900.0, Reset := NewPeriod);
ImportEnergyKWh := Demand.ImportEnergyKWh;
AverageDemandKW := Demand.AverageDemandKW;
ProjectedDemandKW := Demand.ProjectedDemandKW;
PeriodFinished := Demand.PeriodComplete;
CalculationValid := Demand.Valid;
END_PROGRAM
