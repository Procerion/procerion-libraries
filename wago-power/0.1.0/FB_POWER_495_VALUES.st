(* Procerion WAGO power measurement 0.1.0 / MIT
   Any four measured values of the 750-495, chosen by collection and measured value ID, as raw
   32-bit words (least significant byte first in the process image). Use it for what
   FB_POWER_495 does not read: energy, maximum and minimum values, phase angle, harmonics.

   Collection: 10 AC measured values, 20/21/22 harmonic analysis L1/L2/L3.
   Id1..Id4: measured value IDs from the module manual, for example 73 total active energy,
   74/75 active energy import/export total, 19..21 phase angle, 43..48 max/min voltage.
   Raw[n] holds the word as DWORD; convert with DWORD_TO_DINT for signed values or
   DWORD_TO_UDINT for unsigned, and scale with the factor in the manual.

   Ready: the module confirms the collection and the four IDs; the words belong to them.
   Changing an ID clears Ready until the module confirms the new ones. Error: the module's
   ERROR bit, or no confirmation within Timeout (ErrorId 1 and 2 as in FB_POWER_495).
   OutOfRange[n]: the module limited value n (OVER bit). *)
FUNCTION_BLOCK FB_POWER_495_VALUES
VAR_IN_OUT
    Inputs : ARRAY[0..23] OF BYTE;
    Outputs : ARRAY[0..23] OF BYTE;
END_VAR
VAR_INPUT
    Enable : BOOL := TRUE;
    Collection : BYTE := 10;
    Id1 : BYTE := 73;
    Id2 : BYTE := 74;
    Id3 : BYTE := 75;
    Id4 : BYTE := 16;
    Timeout : TIME := T#2s;
    CycleTime : TIME := T#10ms;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    Raw : ARRAY[1..4] OF DWORD;
    OutOfRange : ARRAY[1..4] OF BOOL;
    Warning : BOOL := FALSE;
END_VAR
VAR
    Wanted : ARRAY[0..3] OF BYTE;
    WaitMs : DINT := 0;
    Late : BOOL := FALSE;
    i : INT;
    k : INT;
END_VAR

Wanted[0] := Id1;
Wanted[1] := Id2;
Wanted[2] := Id3;
Wanted[3] := Id4;

IF NOT Enable THEN
    FOR i := 0 TO 7 DO
        Outputs[i] := 0;
    END_FOR;
    Ready := FALSE;
    Error := FALSE;
    ErrorId := 0;
    WaitMs := 0;
    Late := FALSE;
    RETURN;
END_IF;

Ready := Inputs[3] = Collection;
FOR i := 0 TO 3 DO
    IF Inputs[4 + i] <> Wanted[i] THEN
        Ready := FALSE;
    END_IF;
END_FOR;
Warning := (Inputs[1] AND 16#80) <> 0;

IF Ready THEN
    FOR i := 0 TO 3 DO
        k := 8 + i * 4;
        Raw[i + 1] := BYTE_TO_DWORD(Inputs[k]) OR SHL(BYTE_TO_DWORD(Inputs[k + 1]), 8)
            OR SHL(BYTE_TO_DWORD(Inputs[k + 2]), 16) OR SHL(BYTE_TO_DWORD(Inputs[k + 3]), 24);
    END_FOR;
    OutOfRange[1] := (Inputs[1] AND 16#20) <> 0;
    OutOfRange[2] := (Inputs[1] AND 16#10) <> 0;
    OutOfRange[3] := (Inputs[1] AND 16#08) <> 0;
    OutOfRange[4] := (Inputs[1] AND 16#04) <> 0;
    WaitMs := 0;
    Late := FALSE;
ELSE
    WaitMs := WaitMs + TIME_TO_DINT(CycleTime);
    IF WaitMs >= TIME_TO_DINT(Timeout) THEN
        Late := TRUE;
    END_IF;
END_IF;

Outputs[0] := 0;
Outputs[1] := 0;
Outputs[2] := 0;
Outputs[3] := Collection;
FOR i := 0 TO 3 DO
    Outputs[4 + i] := Wanted[i];
END_FOR;

IF (Inputs[0] AND 16#40) <> 0 THEN
    ErrorId := 1;
ELSIF Late THEN
    ErrorId := 2;
ELSE
    ErrorId := 0;
END_IF;
Error := ErrorId <> 0;
END_FUNCTION_BLOCK
