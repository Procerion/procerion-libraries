(* Procerion Energy - Solar & PV 0.6.0 / MIT
   Integrates positive grid import over an explicit monitored period.
   ForecastPowerKW is expected signed power for the remaining period.
   Reset starts a new period without also counting that call.
   Disable pauses monitored time. Completion freezes until reset.
   No wall clock, billing-period alignment, persistence or meter-quality input.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_DEMAND_TRACKER
VAR_INPUT
    Enable : BOOL := TRUE;
    GridPowerKW : REAL := 0.0;
    ForecastPowerKW : REAL := 0.0;
    Period : TIME := T#1h;
    CycleTime : TIME := T#1s;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    ImportEnergyKWh : REAL := 0.0;
    Elapsed : TIME := T#0s;
    AverageDemandKW : REAL := 0.0;
    ProjectedDemandKW : REAL := 0.0;
    PeriodComplete : BOOL := FALSE;
    Valid : BOOL := FALSE;
END_VAR
VAR
    PeriodS : REAL;
    CycleTimeS : REAL;
    ElapsedS : REAL := 0.0;
    TrackedPeriodS : REAL := 0.0;
    TimeS : LREAL := 0.0;
    ImportKWS : LREAL := 0.0;
    StepS : LREAL;
    RemainingS : LREAL;
    NextTimeS : LREAL;
    NextImportKWS : LREAL;
    NextEnergy : LREAL;
    NextAverage : LREAL;
    NextProjected : LREAL;
    ToleranceS : REAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
PeriodS := TIME_TO_REAL(Period) / 1000.0;
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
Valid := (PeriodS >= 1.0) AND (PeriodS <= 86400.0)
    AND (CycleTimeS > 0.0) AND (CycleTimeS <= RealLimit)
    AND (ABS(GridPowerKW) <= RealLimit) AND (ABS(ForecastPowerKW) <= RealLimit);
IF Valid THEN
    IF Reset THEN
        TrackedPeriodS := PeriodS;
        TimeS := 0.0;
        ImportKWS := 0.0;
        ImportEnergyKWh := 0.0;
        ElapsedS := 0.0;
        AverageDemandKW := 0.0;
        ProjectedDemandKW := 0.0;
        PeriodComplete := FALSE;
    ELSIF (TimeS > 0.0) AND (PeriodS <> TrackedPeriodS) THEN
        Valid := FALSE;
    ELSIF Enable AND NOT PeriodComplete THEN
        RemainingS := PeriodS - TimeS;
        StepS := MIN(CycleTimeS, RemainingS);
        ToleranceS := MIN(PeriodS * 0.000001, CycleTimeS * 0.0001);
        IF TimeS + StepS >= PeriodS - ToleranceS THEN
            StepS := RemainingS;
        END_IF;
        NextTimeS := TimeS + StepS;
        NextImportKWS := ImportKWS + MAX(GridPowerKW, 0.0) * StepS;
        NextEnergy := NextImportKWS / 3600.0;
        NextAverage := NextImportKWS / NextTimeS;
        NextProjected := (NextImportKWS + MAX(ForecastPowerKW, 0.0) * (PeriodS - NextTimeS)) / PeriodS;
        IF (NextTimeS <= TimeS) OR (NextEnergy > RealLimit)
            OR (NextAverage > RealLimit) OR (NextProjected > RealLimit) THEN
            Valid := FALSE;
        ELSE
            TrackedPeriodS := PeriodS;
            TimeS := NextTimeS;
            ImportKWS := NextImportKWS;
            ImportEnergyKWh := LREAL_TO_REAL(NextEnergy);
            ElapsedS := LREAL_TO_REAL(TimeS);
            AverageDemandKW := LREAL_TO_REAL(NextAverage);
            ProjectedDemandKW := LREAL_TO_REAL(NextProjected);
            PeriodComplete := TimeS >= PeriodS;
        END_IF;
    END_IF;
END_IF;
(* REAL seconds out as TIME. *)
Elapsed := REAL_TO_TIME(ElapsedS * 1000.0);
END_FUNCTION_BLOCK
