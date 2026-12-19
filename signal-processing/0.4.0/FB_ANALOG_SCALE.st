(* Procerion Signal Processing 0.2.0 / MIT
   Linear REAL scaling; e.g. 4..20 mA to 0..100 percent.
   RawMin must be below RawMax. Output range may ascend, descend or be constant.
   UnderRange/OverRange report the original raw value. Clamp limits the result
   to the configured endpoints. Valid remains TRUE for a finite range excursion.
   Invalid parameters, non-finite values or arithmetic overflow: Scaled=0,
   Valid=FALSE and all other status outputs FALSE. No retained state. *)
FUNCTION_BLOCK FB_ANALOG_SCALE
VAR_INPUT
    Raw : REAL := 4.0;
    RawMin : REAL := 4.0;
    RawMax : REAL := 20.0;
    OutMin : REAL := 0.0;
    OutMax : REAL := 100.0;
    Clamp : BOOL := TRUE;
END_VAR
VAR_OUTPUT
    Scaled : REAL := 0.0;
    Valid : BOOL := FALSE;
    UnderRange : BOOL := FALSE;
    OverRange : BOOL := FALSE;
    Clamped : BOOL := FALSE;
END_VAR
VAR
    RealLimit : REAL := 3.402823466E+38;
    InputSpan : REAL;
    OutputSpan : REAL;
END_VAR

Scaled := 0.0;
UnderRange := FALSE;
OverRange := FALSE;
Clamped := FALSE;
Valid := (RawMin < RawMax)
    AND (ABS(Raw) <= RealLimit)
    AND (ABS(RawMin) <= RealLimit) AND (ABS(RawMax) <= RealLimit)
    AND (ABS(OutMin) <= RealLimit) AND (ABS(OutMax) <= RealLimit);
IF Valid THEN
    InputSpan := RawMax - RawMin;
    OutputSpan := OutMax - OutMin;
    Valid := (InputSpan > 0.0) AND (ABS(InputSpan) <= RealLimit)
        AND (ABS(OutputSpan) <= RealLimit);
    IF Valid THEN
        UnderRange := Raw < RawMin;
        OverRange := Raw > RawMax;
        IF Clamp AND UnderRange THEN
            Scaled := OutMin;
            Clamped := TRUE;
        ELSIF Clamp AND OverRange THEN
            Scaled := OutMax;
            Clamped := TRUE;
        ELSE
            Scaled := OutMin + ((Raw - RawMin) / InputSpan) * OutputSpan;
        END_IF;
        Valid := ABS(Scaled) <= RealLimit;
    END_IF;
END_IF;
IF NOT Valid THEN
    Scaled := 0.0;
    UnderRange := FALSE;
    OverRange := FALSE;
    Clamped := FALSE;
END_IF;
END_FUNCTION_BLOCK
