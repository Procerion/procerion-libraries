(* Offline generic tariff snapshot. Rates are illustrative, not a real tariff.
   60 kWh * 1.2 - 10 kWh * 0.5 + 110 kW * 2 + fixed 10 = 297 currency units.
   One consistent currency and explicitly chosen demand basis are required. *)
PROGRAM Main
VAR
    Tariff : FB_TARIFF_ENGINE;
    ImportEnergyKWh : REAL := 60.0;
    ExportEnergyKWh : REAL := 10.0;
    ImportPricePerKWh : REAL := 1.2;
    ExportPricePerKWh : REAL := 0.5;
    DemandKW : REAL := 110.0;
    EnergyCost : REAL;
    DemandCost : REAL;
    TotalCost : REAL;
    CalculationValid : BOOL;
END_VAR
Tariff(Enable := TRUE, ImportEnergyKWh := ImportEnergyKWh, ExportEnergyKWh := ExportEnergyKWh,
    ImportPricePerKWh := ImportPricePerKWh, ExportPricePerKWh := ExportPricePerKWh,
    DemandKW := DemandKW, DemandPricePerKW := 2.0, FixedCharge := 10.0);
EnergyCost := Tariff.NetEnergyCost;
DemandCost := Tariff.DemandCost;
TotalCost := Tariff.TotalCost;
CalculationValid := Tariff.Valid;
END_PROGRAM
