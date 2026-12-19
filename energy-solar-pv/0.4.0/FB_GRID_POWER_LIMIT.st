(* Procerion Energy - Solar & PV 0.1.0 / MIT
   Stateless incremental reduction calculation, all power values in kW.
   Positive GridPowerKW = import, negative = export.
   Request is additional reduction relative to the supplied measurement,
   not an absolute battery/load setpoint or a closed-loop controller.
   Invalid inputs clear requests/status and set Valid FALSE. *)
FUNCTION_BLOCK FB_GRID_POWER_LIMIT
VAR_INPUT
    Enable : BOOL := TRUE;
    GridPowerKW : REAL := 0.0;
    ImportLimitKW : REAL := 0.0;
    AvailableReductionKW : REAL := 0.0;
END_VAR
VAR_OUTPUT
    RequiredReductionKW : REAL := 0.0;
    ReductionRequestKW : REAL := 0.0;
    UnservedReductionKW : REAL := 0.0;
    PredictedGridPowerKW : REAL := 0.0;
    OverLimit : BOOL := FALSE;
    CapacityLimited : BOOL := FALSE;
    Valid : BOOL := FALSE;
END_VAR
VAR
    RealLimit : REAL := 3.402823466E+38;
END_VAR

RequiredReductionKW := 0.0;
ReductionRequestKW := 0.0;
UnservedReductionKW := 0.0;
PredictedGridPowerKW := 0.0;
OverLimit := FALSE;
CapacityLimited := FALSE;
Valid := (ABS(GridPowerKW) <= RealLimit)
    AND (ImportLimitKW >= 0.0) AND (ImportLimitKW <= RealLimit)
    AND (AvailableReductionKW >= 0.0) AND (AvailableReductionKW <= RealLimit);
IF Valid THEN
    OverLimit := GridPowerKW > ImportLimitKW;
    IF OverLimit THEN
        RequiredReductionKW := GridPowerKW - ImportLimitKW;
    END_IF;
    IF Enable THEN
        ReductionRequestKW := MIN(RequiredReductionKW, AvailableReductionKW);
        CapacityLimited := RequiredReductionKW > AvailableReductionKW;
    END_IF;
    UnservedReductionKW := RequiredReductionKW - ReductionRequestKW;
    PredictedGridPowerKW := GridPowerKW - ReductionRequestKW;
END_IF;
END_FUNCTION_BLOCK
