(* Procerion Energy - EV charging 0.1.0 / MIT
   Example: a 63 A main fuse (about 40 kW on 3 x 230 V) with a margin, two 3-phase chargers of
   up to 16 A and one 1-phase charger of up to 32 A. GridPowerKW comes from the electricity
   meter (for example Han.ActivePowerImport - Han.ActivePowerExport in kW from the energy
   metering template, with HanOk as GridValid); each charger's own power and the car's state
   come from the chargers (Modbus or OCPP), and CurrentA goes back to them. *)
PROGRAM Main
VAR
    Chargers : FB_EV_POWER_ALLOCATION;
    GridPowerKW : REAL;
    GridOk : BOOL := TRUE;
    Connected : ARRAY[1..8] OF BOOL;
    ChargerKW : ARRAY[1..8] OF REAL;
    Phases : ARRAY[1..8] OF INT := [3, 3, 1];
    MinCurrentA : ARRAY[1..8] OF REAL;
    MaxCurrentA : ARRAY[1..8] OF REAL := [16.0, 16.0, 32.0];
    Priority : ARRAY[1..8] OF INT;
    Setpoint : ARRAY[1..8] OF REAL;
END_VAR
Chargers(GridLimitKW := 40.0, GridPowerKW := GridPowerKW, GridValid := GridOk, FallbackKW := 11.0,
         Count := 3, Connected := Connected, ChargerKW := ChargerKW, Phases := Phases,
         MinCurrentA := MinCurrentA, MaxCurrentA := MaxCurrentA, Priority := Priority,
         RestartDelay := T#60s, CycleTime := T#100ms);
Setpoint := Chargers.CurrentA;
END_PROGRAM
