(* Offline 4-20 mA sample validation. CurrentMA is already in mA,
   not an unscaled module register. No physical I/O. *)
PROGRAM Main
VAR
    SensorCheck : FB_SENSOR_VALIDATION;
    CurrentMA : REAL := 12.0;
    ModuleFault : BOOL := FALSE;
    ValidatedCurrentMA : REAL;
    MeasurementValid : BOOL;
    SensorError : BOOL;
END_VAR
SensorCheck(Input := CurrentMA, MinValid := 4.0, MaxValid := 20.0,
    SensorFault := ModuleFault, Enable := TRUE);
ValidatedCurrentMA := SensorCheck.Value;
MeasurementValid := SensorCheck.Valid;
SensorError := SensorCheck.Fault;
END_PROGRAM
