(* Offline import-limit/absolute-dispatch example, all power in kW.
   Meter includes battery action; ActualBatteryKW is signed +discharge/-charge.
   Reconstruct pre-battery grid power before calculating the absolute request.
   Default: 120 import, 100 limit, 15 discharge capacity -> 105 predicted import.
   No battery connection or physical control. *)
PROGRAM Main
VAR
    GridLimit : FB_GRID_POWER_LIMIT;
    Battery : FB_BATTERY_DISPATCH;
    MeasuredGridKW : REAL := 120.0;
    ActualBatteryKW : REAL := 0.0;
    ImportLimitKW : REAL := 100.0;
    SOCPercent : REAL := 50.0;
    BatterySetpointKW : REAL;
    PredictedGridKW : REAL;
    RemainingOverloadKW : REAL;
    CalculationValid : BOOL;
END_VAR
GridLimit(Enable := TRUE, GridPowerKW := MeasuredGridKW + ActualBatteryKW,
    ImportLimitKW := ImportLimitKW, AvailableReductionKW := 15.0);
Battery(Enable := GridLimit.Valid, RequestKW := GridLimit.ReductionRequestKW,
    SOCPercent := SOCPercent, MinSOCPercent := 20.0, MaxSOCPercent := 90.0,
    MaxChargeKW := 10.0, MaxDischargeKW := 15.0);
CalculationValid := GridLimit.Valid AND Battery.Valid;
BatterySetpointKW := 0.0;
PredictedGridKW := 0.0;
RemainingOverloadKW := 0.0;
IF CalculationValid THEN
    BatterySetpointKW := Battery.SetpointKW;
    PredictedGridKW := MeasuredGridKW + ActualBatteryKW - Battery.SetpointKW;
    RemainingOverloadKW := MAX(PredictedGridKW - ImportLimitKW, 0.0);
END_IF;
END_PROGRAM
