(* Procerion WAGO MP-Bus 0.2.0 / MIT
   Belimo VAV controller run as constant volume (CAV) with fixed steps, through
   FB_MPBUS_MASTER. One block per MP address 1..8; built on FB_MPBUS_VAV.

   Step: 0 closed, 1 minimum, 2 middle, 3 maximum, 4 open. Closed and open use the override
   (command 14, codes 2 and 1). Minimum, middle and maximum are the setpoints 0, 50 and 100 %,
   which ASSUMES the device maps its setpoint 0..100 % onto Vmin..Vmax (Vmid lies halfway, as
   SetLimits writes it). This is how Belimo VAV-Compact controllers are usually configured, but
   check it with the device before relying on it; direct min/mid/max override codes are not
   known. Write the volumes with MinAirVolume / MaxAirVolume (percent of Vnom) and a rising
   edge on SetLimits.

   Outputs as FB_MPBUS_VAV. Statically checked, not yet verified with a real controller. *)
FUNCTION_BLOCK FB_MPBUS_CAV
VAR_IN_OUT
    Master : FB_MPBUS_MASTER;
END_VAR
VAR_INPUT
    Enable : BOOL := FALSE;
    Address : INT := 1;
    PollTime : TIME := T#5s;
    Step : INT := 1;
    MinAirVolume : REAL := 0.0;
    MaxAirVolume : REAL := 100.0;
    SetLimits : BOOL := FALSE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Position : REAL := 0.0;
    AirVolumePct : REAL := 0.0;
    AirVolumeM3h : REAL := 0.0;
    Vnom : REAL := 0.0;
    Vmin : REAL := 0.0;
    Vmax : REAL := 0.0;
    Hunting : BOOL := FALSE;
    ControlRangeIncreased : BOOL := FALSE;
    MechanicalOverload : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ErrorCode : INT := 0;
END_VAR
VAR
    Vav : FB_MPBUS_VAV;
    Setpoint : REAL := 0.0;
END_VAR

IF Step = 2 THEN
    Setpoint := 50.0;
ELSIF Step >= 3 THEN
    Setpoint := 100.0;
ELSE
    Setpoint := 0.0;
END_IF;
Vav(Master := Master, Enable := Enable AND (Step >= 0) AND (Step <= 4), Address := Address,
    PollTime := PollTime, AirVolume := Setpoint, MinAirVolume := MinAirVolume,
    MaxAirVolume := MaxAirVolume, SetLimits := SetLimits, ReadLimits := FALSE,
    ManualOpen := Step = 4, ManualClose := Step = 0, Reset := Reset);
Ready := Vav.Ready;
Busy := Vav.Busy;
Position := Vav.Position;
AirVolumePct := Vav.AirVolumePct;
AirVolumeM3h := Vav.AirVolumeM3h;
Vnom := Vav.Vnom;
Vmin := Vav.Vmin;
Vmax := Vav.Vmax;
Hunting := Vav.Hunting;
ControlRangeIncreased := Vav.ControlRangeIncreased;
MechanicalOverload := Vav.MechanicalOverload;
Error := Vav.Error;
ErrorId := Vav.ErrorId;
ErrorCode := Vav.ErrorCode;
IF Enable AND ((Step < 0) OR (Step > 4)) THEN
    Error := TRUE;
    ErrorId := 11;
END_IF;
END_FUNCTION_BLOCK
