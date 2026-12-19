(* Procerion Energy - Solar & PV 0.6.0 / MIT
   Remaining import-energy budget -> permitted import -> absolute discharge.
   BaseGridPowerKW is signed pre-battery power, NOT a meter including discharge.
   Uses FB_BATTERY_DISPATCH for instantaneous SOC/capability gating.
   Prediction assumes constant base power and accepted dispatch for the remainder.
   Period completion stops requests; caller must advance/reset period tracking.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_PEAK_SHAVING
VAR_INPUT
    Enable : BOOL := TRUE;
    BaseGridPowerKW : REAL := 0.0;
    ImportLimitKW : REAL := 0.0;
    TargetDemandKW : REAL := 0.0;
    ImportEnergyKWh : REAL := 0.0;
    Elapsed : TIME := T#0s;
    Period : TIME := T#1h;
    SOCPercent : REAL := 50.0;
    MinSOCPercent : REAL := 20.0;
    MaxDischargeKW : REAL := 0.0;
END_VAR
VAR_OUTPUT
    SetpointKW : REAL := 0.0;
    AllowedImportKW : REAL := 0.0;
    RequiredDischargeKW : REAL := 0.0;
    PredictedGridPowerKW : REAL := 0.0;
    RemainingInstantOverloadKW : REAL := 0.0;
    ProjectedDemandKW : REAL := 0.0;
    Limited : BOOL := FALSE;
    DemandUnreachable : BOOL := FALSE;
    PeriodComplete : BOOL := FALSE;
    Valid : BOOL := FALSE;
END_VAR
VAR
    ElapsedS : REAL;
    PeriodS : REAL;
    Battery : FB_BATTERY_DISPATCH;
    EnergyKWS : LREAL;
    BudgetKWS : LREAL;
    RemainingS : LREAL;
    NextAllowed : REAL;
    NextRequired : REAL;
    NextGrid : REAL;
    NextProjected : LREAL;
    DemandTolerance : LREAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
ElapsedS := TIME_TO_REAL(Elapsed) / 1000.0;
PeriodS := TIME_TO_REAL(Period) / 1000.0;
SetpointKW := 0.0;
AllowedImportKW := 0.0;
RequiredDischargeKW := 0.0;
PredictedGridPowerKW := 0.0;
RemainingInstantOverloadKW := 0.0;
ProjectedDemandKW := 0.0;
Limited := FALSE;
DemandUnreachable := FALSE;
PeriodComplete := FALSE;
Valid := (ABS(BaseGridPowerKW) <= RealLimit)
    AND (ImportLimitKW >= 0.0) AND (ImportLimitKW <= RealLimit)
    AND (TargetDemandKW >= 0.0) AND (TargetDemandKW <= RealLimit)
    AND (ImportEnergyKWh >= 0.0) AND (ImportEnergyKWh <= RealLimit)
    AND (PeriodS >= 1.0) AND (PeriodS <= 86400.0)
    AND (ElapsedS >= 0.0) AND (ElapsedS <= PeriodS)
    AND ((ElapsedS > 0.0) OR (ImportEnergyKWh = 0.0))
    AND (SOCPercent >= 0.0) AND (SOCPercent <= 100.0)
    AND (MinSOCPercent >= 0.0) AND (MinSOCPercent < 100.0)
    AND (MaxDischargeKW >= 0.0) AND (MaxDischargeKW <= RealLimit);
IF Valid THEN
    EnergyKWS := REAL_TO_LREAL(ImportEnergyKWh) * 3600.0;
    BudgetKWS := REAL_TO_LREAL(TargetDemandKW) * PeriodS;
    RemainingS := REAL_TO_LREAL(PeriodS) - ElapsedS;
    NextAllowed := 0.0;
    NextRequired := 0.0;
    IF RemainingS > 0.0 THEN
        NextAllowed := LREAL_TO_REAL(MIN(REAL_TO_LREAL(ImportLimitKW), MAX((BudgetKWS - EnergyKWS) / RemainingS, 0.0)));
        NextRequired := MAX(BaseGridPowerKW - NextAllowed, 0.0);
    END_IF;
    Battery(Enable := Enable AND (RemainingS > 0.0), RequestKW := NextRequired,
        SOCPercent := SOCPercent, MinSOCPercent := MinSOCPercent, MaxSOCPercent := 100.0,
        MaxChargeKW := 0.0, MaxDischargeKW := MaxDischargeKW);
    NextGrid := BaseGridPowerKW - Battery.SetpointKW;
    NextProjected := (EnergyKWS + REAL_TO_LREAL(MAX(NextGrid, 0.0)) * RemainingS) / PeriodS;
    IF NOT Battery.Valid OR (NextProjected > RealLimit) THEN
        Valid := FALSE;
    ELSE
        SetpointKW := Battery.SetpointKW;
        AllowedImportKW := NextAllowed;
        RequiredDischargeKW := NextRequired;
        PredictedGridPowerKW := NextGrid;
        RemainingInstantOverloadKW := MAX(NextGrid - ImportLimitKW, 0.0);
        ProjectedDemandKW := LREAL_TO_REAL(NextProjected);
        Limited := Battery.Limited;
        DemandTolerance := MAX(0.000001, REAL_TO_LREAL(TargetDemandKW) * 0.000001);
        DemandUnreachable := (EnergyKWS > BudgetKWS) OR (NextProjected > REAL_TO_LREAL(TargetDemandKW) + DemandTolerance);
        PeriodComplete := RemainingS <= 0.0;
    END_IF;
END_IF;
END_FUNCTION_BLOCK
