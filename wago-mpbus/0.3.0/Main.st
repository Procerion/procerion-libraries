(* Example for the lab node: a 750-643 at position 13 (in %IB32, out %QB0) with a Belimo VAV
   controller at MP address 1. Needs the 0.3.0 blocks in the same build. Set Setpoint and watch
   Box1.Position, Box1.AirVolumePct and Box1.AirVolumeM3h; Serial reads the serial number of
   address 1 once at start (check Serial.Reply[2..5] and Serial.ErrorId). *)
PROGRAM Main
VAR
    MpIn AT %IB32 : ARRAY[0..7] OF BYTE;
    MpOut AT %QB0 : ARRAY[0..7] OF BYTE;
    Master : FB_MPBUS_MASTER;
    Box1 : FB_MPBUS_VAV;
    Serial : FB_MPBUS_COMMAND;
    Setpoint : REAL := 50.0;
    Ask : BOOL := TRUE;
END_VAR
Master(Inputs := MpIn, Outputs := MpOut, Enable := TRUE, CycleTime := T#10ms);
Serial(Master := Master, Execute := Ask AND Master.Ready, Address := 1, Command := 50);
IF Serial.Done THEN
    Ask := FALSE;
END_IF;
Box1(Master := Master, Enable := NOT Ask, Address := 1, PollTime := T#5s, AirVolume := Setpoint);
END_PROGRAM
