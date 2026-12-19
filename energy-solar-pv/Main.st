(* Offline kW scenario: 120 kW import, 100 kW limit, 15 kW available.
   Expected: request 15 kW, unserved 5 kW, predicted import 105 kW.
   This program does not control a battery or physical load. *)
PROGRAM Main
VAR
    GridLimit : FB_GRID_POWER_LIMIT;
    GridPowerKW : REAL := 120.0;
    ImportLimitKW : REAL := 100.0;
    AvailableReductionKW : REAL := 15.0;
    ReductionRequestKW : REAL;
    RemainingOverloadKW : REAL;
    PredictedGridPowerKW : REAL;
    CalculationValid : BOOL;
END_VAR
GridLimit(Enable := TRUE, GridPowerKW := GridPowerKW,
    ImportLimitKW := ImportLimitKW, AvailableReductionKW := AvailableReductionKW);
ReductionRequestKW := GridLimit.ReductionRequestKW;
RemainingOverloadKW := GridLimit.UnservedReductionKW;
PredictedGridPowerKW := GridLimit.PredictedGridPowerKW;
CalculationValid := GridLimit.Valid;
END_PROGRAM
