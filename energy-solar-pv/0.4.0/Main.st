(* Offline demand tracking and peak shaving, no physical battery control.
   First call represents 1800 seconds at 120 kW: 60 kWh imported.
   A 100 kW hour target allows 80 kW for the remaining half hour.
   With 30 kW discharge capacity, predicted grid = 90 kW and demand = 105 kW. *)
PROGRAM Main
VAR
    Demand : FB_DEMAND_TRACKER;
    Peak : FB_PEAK_SHAVING;
    MeasuredGridKW : REAL := 120.0;
    ActualBatteryKW : REAL := 0.0;
    SOCPercent : REAL := 50.0;
    NewPeriod : BOOL := FALSE;
    BatterySetpointKW : REAL;
    AllowedImportKW : REAL;
    ProjectedDemandKW : REAL;
    DemandUnreachable : BOOL;
    CalculationValid : BOOL;
END_VAR
Demand(Enable := TRUE, GridPowerKW := MeasuredGridKW, ForecastPowerKW := 0.0,
    PeriodS := 3600.0, CycleTimeS := 1800.0, Reset := NewPeriod);
Peak(Enable := Demand.Valid, BaseGridPowerKW := MeasuredGridKW + ActualBatteryKW,
    ImportLimitKW := 110.0, TargetDemandKW := 100.0,
    ImportEnergyKWh := Demand.ImportEnergyKWh, ElapsedS := Demand.ElapsedS, PeriodS := 3600.0,
    SOCPercent := SOCPercent, MinSOCPercent := 20.0, MaxDischargeKW := 30.0);
CalculationValid := Demand.Valid AND Peak.Valid;
BatterySetpointKW := 0.0;
AllowedImportKW := 0.0;
ProjectedDemandKW := 0.0;
DemandUnreachable := FALSE;
IF CalculationValid THEN
    BatterySetpointKW := Peak.SetpointKW;
    AllowedImportKW := Peak.AllowedImportKW;
    ProjectedDemandKW := Peak.ProjectedDemandKW;
    DemandUnreachable := Peak.DemandUnreachable;
END_IF;
END_PROGRAM
