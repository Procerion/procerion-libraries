(* Signal Processing 0.4.0 / MIT. Arithmetic mean of the latest 1..64
   observed finite REAL samples. Warm-up uses the actual Samples count.
   Window changes restart before accepting the current sample.
   Disable/reset/invalid input or window clears history and outputs.
   Fixed memory, at most 64 additions per invocation, no clock or I/O.
   Non-retentive. Samples are weighted equally, not by elapsed time. *)
FUNCTION_BLOCK FB_MOVING_AVERAGE
VAR_INPUT
    Input : REAL := 0.0;
    WindowSize : INT := 8;
    Enable : BOOL := TRUE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Value : REAL := 0.0;
    Valid : BOOL := FALSE;
    Full : BOOL := FALSE;
    Samples : INT := 0;
END_VAR
VAR
    Buffer : ARRAY[0..63] OF REAL;
    Cursor : INT := 0;
    PreviousWindow : INT := 0;
    Index : INT;
    Total : LREAL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR
Valid := FALSE;
IF NOT Enable OR Reset OR (WindowSize < 1) OR (WindowSize > 64)
    OR NOT (ABS(Input) <= RealLimit) THEN
    Value := 0.0;
    Full := FALSE;
    Samples := 0;
    Cursor := 0;
    PreviousWindow := 0;
ELSE
    IF WindowSize <> PreviousWindow THEN
        Samples := 0;
        Cursor := 0;
        PreviousWindow := WindowSize;
    END_IF;
    Buffer[Cursor] := Input;
    IF Samples < WindowSize THEN Samples := Samples + 1; END_IF;
    Cursor := Cursor + 1;
    IF Cursor >= WindowSize THEN Cursor := 0; END_IF;
    Total := 0.0;
    FOR Index := 0 TO Samples - 1 DO
        Total := Total + Buffer[Index];
    END_FOR;
    Value := LREAL_TO_REAL(Total / INT_TO_LREAL(Samples));
    Full := Samples = WindowSize;
    Valid := TRUE;
END_IF;
END_FUNCTION_BLOCK
