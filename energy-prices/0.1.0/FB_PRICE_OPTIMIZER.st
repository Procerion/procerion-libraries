(* Procerion Energy Prices 0.1.0 / MIT
   Plans charging (a battery, a car, a water heater) in the cheapest periods of an approved price
   series (FB_PRICE_SERIES) before a deadline. Charge is TRUE while Now is in a planned period.

   The plan takes the periods between Now and Deadline (0: the end of the series), the period
   Now is in only from Now: first every period at or below ChargeBelow (for example 0.0 to take
   all negative prices), then the cheapest of the rest until Power x time gives EnergyNeeded; an
   equal price goes to the earlier period. No period above MaxPrice is taken. Feasible is FALSE
   when the periods do not give the energy. Lower EnergyNeeded as the charging goes on (from the
   state of charge or a meter): the plan is made again each second, each time a new series is
   approved and each time an input changes, so it always covers what is still missing.

   Times are seconds since 1970-01-01 UTC (LINT), as in FB_PRICE_SERIES; energy in kWh, power
   in kW, prices per kWh. PlannedCost counts only the energy that is needed (the last period may
   give more). ErrorId: 0 none, 1 no approved period after Now, 2 Power not above 0,
   3 Deadline has passed, 4 EnergyNeeded below 0. *)
FUNCTION_BLOCK FB_PRICE_OPTIMIZER
VAR_IN_OUT
    Series : FB_PRICE_SERIES;
END_VAR
VAR_INPUT
    Enable : BOOL := TRUE;
    Now : LINT;
    Deadline : LINT := 0;
    EnergyNeeded : REAL;
    Power : REAL;
    MaxPrice : REAL := 3.0E38;
    ChargeBelow : REAL := -3.0E38;
END_VAR
VAR_OUTPUT
    Charge : BOOL;
    Plan : ARRAY[1..192] OF BOOL;
    PlannedPeriods : DINT;
    PlannedEnergy : REAL;
    PlannedCost : REAL;
    Threshold : REAL;
    Feasible : BOOL;
    NextStart : LINT;
    ErrorId : INT;
END_VAR
VAR
    Planned : BOOL;
    LastNow : LINT;
    LastRevision : DINT;
    LastDeadline : LINT;
    LastEnergy : REAL;
    LastPower : REAL;
    LastMaxPrice : REAL;
    LastBelow : REAL;
    LastEnable : BOOL;
    Hours : ARRAY[1..192] OF LREAL;
    Horizon : LINT;
    PeriodFrom : LINT;
    PeriodTo : LINT;
    Remaining : LREAL;
    Energy : LREAL;
    Cost : LREAL;
    Given : LREAL;
    I : DINT;
    K : DINT;
    Best : DINT;
END_VAR

IF NOT Planned OR Now <> LastNow OR Series.Revision <> LastRevision OR Deadline <> LastDeadline
    OR EnergyNeeded <> LastEnergy OR Power <> LastPower OR MaxPrice <> LastMaxPrice
    OR ChargeBelow <> LastBelow OR Enable <> LastEnable THEN
    Planned := TRUE;
    LastNow := Now;
    LastRevision := Series.Revision;
    LastDeadline := Deadline;
    LastEnergy := EnergyNeeded;
    LastPower := Power;
    LastMaxPrice := MaxPrice;
    LastBelow := ChargeBelow;
    LastEnable := Enable;

    FOR I := 1 TO 192 DO
        Plan[I] := FALSE;
        Hours[I] := 0.0;
    END_FOR;
    PlannedPeriods := 0;
    PlannedEnergy := 0.0;
    PlannedCost := 0.0;
    Threshold := 0.0;
    Feasible := FALSE;
    NextStart := 0;
    ErrorId := 0;
    Energy := 0.0;
    Cost := 0.0;

    Horizon := Series.CoveredUntil;
    IF Deadline <> 0 AND Deadline < Horizon THEN
        Horizon := Deadline;
    END_IF;
    IF Series.Periods = 0 OR Series.CoveredUntil <= Now THEN
        ErrorId := 1;
    ELSIF Power <= 0.0 THEN
        ErrorId := 2;
    ELSIF Deadline <> 0 AND Deadline <= Now THEN
        ErrorId := 3;
    ELSIF EnergyNeeded < 0.0 THEN
        ErrorId := 4;
    END_IF;

    IF Enable AND ErrorId = 0 THEN
        (* The hours each period has between Now and the horizon. *)
        FOR I := 1 TO Series.Periods DO
            PeriodFrom := Series.PeriodStart[I];
            IF PeriodFrom < Now THEN
                PeriodFrom := Now;
            END_IF;
            PeriodTo := Series.PeriodEnd[I];
            IF PeriodTo > Horizon THEN
                PeriodTo := Horizon;
            END_IF;
            IF PeriodTo > PeriodFrom AND Series.PeriodPrice[I] <= MaxPrice THEN
                Hours[I] := LINT_TO_LREAL(PeriodTo - PeriodFrom) / 3600.0;
            END_IF;
        END_FOR;

        (* Every period at or below ChargeBelow. *)
        Remaining := REAL_TO_LREAL(EnergyNeeded);
        FOR I := 1 TO Series.Periods DO
            IF Hours[I] > 0.0 AND Series.PeriodPrice[I] <= ChargeBelow THEN
                Plan[I] := TRUE;
                Given := REAL_TO_LREAL(Power) * Hours[I];
                Energy := Energy + Given;
                IF Remaining > 0.0 THEN
                    IF Given > Remaining THEN
                        Cost := Cost + REAL_TO_LREAL(Series.PeriodPrice[I]) * Remaining;
                    ELSE
                        Cost := Cost + REAL_TO_LREAL(Series.PeriodPrice[I]) * Given;
                    END_IF;
                END_IF;
                Remaining := Remaining - Given;
            END_IF;
        END_FOR;

        (* Then the cheapest of the rest until the energy is there. *)
        FOR K := 1 TO Series.Periods DO
            IF Remaining <= 0.000001 THEN
                EXIT;
            END_IF;
            Best := 0;
            FOR I := 1 TO Series.Periods DO
                IF Hours[I] > 0.0 AND NOT Plan[I] THEN
                    IF Best = 0 THEN
                        Best := I;
                    ELSIF Series.PeriodPrice[I] < Series.PeriodPrice[Best] THEN
                        Best := I;
                    END_IF;
                END_IF;
            END_FOR;
            IF Best = 0 THEN
                EXIT;
            END_IF;
            Plan[Best] := TRUE;
            Given := REAL_TO_LREAL(Power) * Hours[Best];
            Energy := Energy + Given;
            IF Given > Remaining THEN
                Cost := Cost + REAL_TO_LREAL(Series.PeriodPrice[Best]) * Remaining;
            ELSE
                Cost := Cost + REAL_TO_LREAL(Series.PeriodPrice[Best]) * Given;
            END_IF;
            Remaining := Remaining - Given;
        END_FOR;

        Feasible := Remaining <= 0.000001;
        PlannedEnergy := LREAL_TO_REAL(Energy);
        PlannedCost := LREAL_TO_REAL(Cost);
        FOR I := 1 TO Series.Periods DO
            IF Plan[I] THEN
                IF PlannedPeriods = 0 OR Series.PeriodPrice[I] > Threshold THEN
                    Threshold := Series.PeriodPrice[I];
                END_IF;
                PlannedPeriods := PlannedPeriods + 1;
                IF NextStart = 0 THEN
                    NextStart := Series.PeriodStart[I];
                    IF NextStart < Now THEN
                        NextStart := Now;
                    END_IF;
                END_IF;
            END_IF;
        END_FOR;
    END_IF;
END_IF;

Charge := FALSE;
IF Enable AND ErrorId = 0 AND Series.Current > 0 THEN
    Charge := Plan[Series.Current];
END_IF;
END_FUNCTION_BLOCK
