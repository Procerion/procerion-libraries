(* Procerion Energy - Solar & PV 0.5.0 / MIT
   Stateless linear tariff snapshot in one caller-selected currency.
   Total = import energy cost - export credit + demand cost + fixed charge.
   Energy prices may be negative; quantities/demand rate/fixed charge may not.
   No billing calendar, tax, tier, price feed, rounding rule or cost accumulator. *)
FUNCTION_BLOCK FB_TARIFF_ENGINE
VAR_INPUT
    Enable : BOOL := TRUE;
    ImportEnergyKWh : REAL := 0.0;
    ExportEnergyKWh : REAL := 0.0;
    ImportPricePerKWh : REAL := 0.0;
    ExportPricePerKWh : REAL := 0.0;
    DemandKW : REAL := 0.0;
    DemandPricePerKW : REAL := 0.0;
    FixedCharge : REAL := 0.0;
END_VAR
VAR_OUTPUT
    ImportCost : REAL := 0.0;
    ExportCredit : REAL := 0.0;
    NetEnergyCost : REAL := 0.0;
    DemandCost : REAL := 0.0;
    AppliedFixedCharge : REAL := 0.0;
    TotalCost : REAL := 0.0;
    Valid : BOOL := FALSE;
END_VAR
VAR
    NextImport : LREAL;
    NextExport : LREAL;
    NextEnergy : LREAL;
    NextDemand : LREAL;
    NextTotal : LREAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

ImportCost := 0.0;
ExportCredit := 0.0;
NetEnergyCost := 0.0;
DemandCost := 0.0;
AppliedFixedCharge := 0.0;
TotalCost := 0.0;
Valid := (ImportEnergyKWh >= 0.0) AND (ImportEnergyKWh <= RealLimit)
    AND (ExportEnergyKWh >= 0.0) AND (ExportEnergyKWh <= RealLimit)
    AND (ABS(ImportPricePerKWh) <= RealLimit) AND (ABS(ExportPricePerKWh) <= RealLimit)
    AND (DemandKW >= 0.0) AND (DemandKW <= RealLimit)
    AND (DemandPricePerKW >= 0.0) AND (DemandPricePerKW <= RealLimit)
    AND (FixedCharge >= 0.0) AND (FixedCharge <= RealLimit);
IF Valid AND Enable THEN
    NextImport := REAL_TO_LREAL(ImportEnergyKWh) * ImportPricePerKWh;
    NextExport := REAL_TO_LREAL(ExportEnergyKWh) * ExportPricePerKWh;
    NextEnergy := NextImport - NextExport;
    NextDemand := REAL_TO_LREAL(DemandKW) * DemandPricePerKW;
    NextTotal := NextEnergy + NextDemand + FixedCharge;
    IF (ABS(NextImport) > RealLimit) OR (ABS(NextExport) > RealLimit)
        OR (ABS(NextEnergy) > RealLimit) OR (NextDemand > RealLimit)
        OR (ABS(NextTotal) > RealLimit) THEN
        Valid := FALSE;
    ELSE
        ImportCost := LREAL_TO_REAL(NextImport);
        ExportCredit := LREAL_TO_REAL(NextExport);
        NetEnergyCost := LREAL_TO_REAL(NextEnergy);
        DemandCost := LREAL_TO_REAL(NextDemand);
        AppliedFixedCharge := FixedCharge;
        TotalCost := LREAL_TO_REAL(NextTotal);
    END_IF;
END_IF;
END_FUNCTION_BLOCK
