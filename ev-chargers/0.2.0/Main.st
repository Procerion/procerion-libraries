(* Procerion EV chargers 0.2.0 / MIT
   Example: a Vestel EVC04 (Malmbergs EVC04, 1-phase 32 A) on the network, charged with what the
   main fuse has left. The grid power comes from the electricity meter's HAN port (ams-han) on a
   USB adapter; the allocation (energy-ev) keeps the import under GridLimitKW. When the meter is
   quiet for 30 s the charger gets FallbackKW only.
   Needs the libraries serial, modbus, ams-han, energy-ev and ev-chargers. Set the charger's
   address (fixed IP or a DHCP reservation) and turn on Modbus TCP in the charger.

   With an OCPP central system in charge of the charger (the extension org.procerion.ocpp), call
   the block with ReadOnly := TRUE for the values OCPP does not give (cable, fault code, the
   meter without a car, the session, the current limits) and let OCPP set the current.

   Watch: Charger.Online, Charger.CarConnected, Charger.State, Charger.PowerKW, Charger.WrittenA,
   Allocation.AvailableKW, Allocation.CurrentA[1], GridKW, HanOk. *)
PROGRAM Main
VAR
    HanPort : FB_SERIAL_PORT;
    HanFrame : FB_HAN_FRAME;
    Han : FB_HAN_DECODE;
    HanQuiet : TON;
    HanOk : BOOL;
    GridKW : REAL;
    Allocation : FB_EV_POWER_ALLOCATION;
    Charger : FB_VESTEL_EVC04;
    Connected : ARRAY[1..8] OF BOOL;
    ChargerKW : ARRAY[1..8] OF REAL;
    Phases : ARRAY[1..8] OF INT := [1];
    MinCurrentA : ARRAY[1..8] OF REAL;
    MaxCurrentA : ARRAY[1..8] OF REAL := [32.0];
    Priority : ARRAY[1..8] OF INT;
END_VAR

HanPort(Enable := TRUE, Port := '/dev/ttyUSB0', Baud := 2400, Parity := 2, DataBits := 8, StopBits := 1);
HanFrame(Data := HanPort.RxData, Count := HanPort.RxCount);
Han(Execute := HanFrame.FrameReady, Info := HanFrame.Info, InfoLength := HanFrame.InfoLength);
IF Han.Done THEN
    GridKW := (Han.ActivePowerImport - Han.ActivePowerExport) / 1000.0;
END_IF;
HanQuiet(IN := NOT Han.Done, PT := T#30s);
HanOk := HanPort.Ready AND Han.Messages > 0 AND NOT HanQuiet.Q;

Connected[1] := Charger.CarConnected;
ChargerKW[1] := Charger.PowerKW;
Allocation(GridLimitKW := 13.0, GridPowerKW := GridKW, GridValid := HanOk AND Charger.Online,
           FallbackKW := 3.7, Count := 1, Connected := Connected, ChargerKW := ChargerKW,
           Phases := Phases, MinCurrentA := MinCurrentA, MaxCurrentA := MaxCurrentA,
           Priority := Priority, RestartDelay := T#60s, CycleTime := T#100ms);  (* CycleTime = the task's cycle *)
Charger(Enable := TRUE, Address := 'tcp://192.0.2.50:502', CurrentA := Allocation.CurrentA[1],
        FailsafeCurrentA := 6, FailsafeTimeout := T#20s);
END_PROGRAM
