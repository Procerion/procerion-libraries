(* Signal Processing 0.6.0 / MIT. Stateless measurement validation.
   Inclusive valid range, with strictly ordered finite bounds.
   Disabled: clears Value and all status flags, including Valid.
   Invalid sample: Value=0, Valid=FALSE, Fault=TRUE, individual reason flags.
   No last-good fallback, clamping, latching, delay, clock or physical I/O.
   Wire-break knowledge must come from configured range or SensorFault. *)
FUNCTION_BLOCK FB_SENSOR_VALIDATION
VAR_INPUT
    Input : REAL := 0.0;
    MinValid : REAL := 4.0;
    MaxValid : REAL := 20.0;
    SensorFault : BOOL := FALSE;
    Enable : BOOL := TRUE;
END_VAR
VAR_OUTPUT
    Value : REAL := 0.0;
    Valid : BOOL := FALSE;
    Fault : BOOL := FALSE;
    BelowMin : BOOL := FALSE;
    AboveMax : BOOL := FALSE;
    NonFinite : BOOL := FALSE;
    ExternalFault : BOOL := FALSE;
    ConfigurationError : BOOL := FALSE;
END_VAR
VAR
    BoundsValid : BOOL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR
Value := 0.0;
Valid := FALSE;
Fault := FALSE;
BelowMin := FALSE;
AboveMax := FALSE;
NonFinite := FALSE;
ExternalFault := FALSE;
ConfigurationError := FALSE;
IF Enable THEN
    BoundsValid := (MinValid < MaxValid)
        AND (ABS(MinValid) <= RealLimit) AND (ABS(MaxValid) <= RealLimit);
    ConfigurationError := NOT BoundsValid;
    NonFinite := NOT (ABS(Input) <= RealLimit);
    ExternalFault := SensorFault;
    IF NOT ConfigurationError AND NOT NonFinite THEN
        BelowMin := Input < MinValid;
        AboveMax := Input > MaxValid;
    END_IF;
    Fault := ConfigurationError OR NonFinite OR ExternalFault OR BelowMin OR AboveMax;
    Valid := NOT Fault;
    IF Valid THEN Value := Input; END_IF;
END_IF;
END_FUNCTION_BLOCK
