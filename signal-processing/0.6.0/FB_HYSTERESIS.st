(* Procerion Signal Processing 0.1.0 / MIT
   Q turns on at Upper and off at Lower. Inside the band Q keeps its state.
   Lower must be strictly below Upper. Invalid bounds/NaN or Reset force Q off.
   State starts FALSE and is not retained across runtime restart. *)
FUNCTION_BLOCK FB_HYSTERESIS
VAR_INPUT
    Value : REAL := 0.0;
    Lower : REAL := 20.0;
    Upper : REAL := 30.0;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Q : BOOL := FALSE;
    Valid : BOOL := FALSE;
END_VAR

Valid := (Lower < Upper) AND (Value = Value) AND (Lower = Lower) AND (Upper = Upper);
IF Reset OR NOT Valid THEN
    Q := FALSE;
ELSIF Value >= Upper THEN
    Q := TRUE;
ELSIF Value <= Lower THEN
    Q := FALSE;
END_IF;
END_FUNCTION_BLOCK
