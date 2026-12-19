(* Procerion WAGO power measurement 0.1.0 / MIT
   3-phase power measurement module 750-495 (also 753-495, 750-495/040-00x XTR), written from
   the process image description in the public module manual. No WAGO library code is used.

   Inputs/Outputs are the module's 24 bytes in the process image, on the K-bus for example
     PowerIn AT %IB40 : ARRAY[0..23] OF BYTE;  PowerOut AT %QB16 : ARRAY[0..23] OF BYTE;
   or a PROFINET coupler's module (the module as port in FBD).

   Process image (process data communication, COM = 0):
     out byte 0 bit 7 COM, byte 1 bits 0..1 STAT (status of L1, L2, L3, module),
         byte 3 COL_ID (10 = AC measured values), bytes 4..7 MET_ID 1..4;
     in  byte 0 status (bit 6 ERROR, bit 3 module, bits 0..2 L1..L3),
         byte 1 (bit 7 WARN, bit 6 CAL, bits 5..2 OVER 1..4, bits 0..1 STAT_SEL),
         byte 2 the status chosen with STAT, byte 3 COL_ID_SEL, bytes 4..7 MET_ID 1..4 sent,
         bytes 8..23 four 32-bit values, least significant byte first.
   The module sends four values at a time. The block asks for them in rounds of four (voltages
   and frequency; currents; active power and cos phi; reactive power; apparent power; line
   voltages) and takes a value when the module confirms the collection and the four IDs.
   Each step also asks for the next status (L1, L2, L3, module).

   Variant: 0 = 1 A current inputs (750-495, 750-495/040-000), 1 = 5 A (750-495/000-001,
   750-495/040-001). Scaling: voltage 0.01 V, current 0.1 mA (1 A) or 0.5 mA (5 A),
   power 0.01 W/var/VA (1 A) or 0.05 (5 A), frequency 0.001 Hz, cos phi 0.01.
   A value the module marks invalid (16#FFFFFFFF unsigned, 16#7FFFFFFF signed) gives 0.0.

   Valid: every round read at least once since Enable, and no error.
   ErrorId: 1 module error (ErrorL1..3, ErrorModule), 2 the module did not confirm the IDs
   within Timeout, 3 Variant. CycleTime is the task's cycle time (T#10ms for a 10 ms task). *)
FUNCTION_BLOCK FB_POWER_495
VAR_IN_OUT
    Inputs : ARRAY[0..23] OF BYTE;
    Outputs : ARRAY[0..23] OF BYTE;
END_VAR
VAR_INPUT
    Enable : BOOL := TRUE;
    Variant : INT := 0;
    Timeout : TIME := T#2s;
    CycleTime : TIME := T#10ms;
END_VAR
VAR_OUTPUT
    Valid : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ErrorL1 : BOOL := FALSE;
    ErrorL2 : BOOL := FALSE;
    ErrorL3 : BOOL := FALSE;
    ErrorModule : BOOL := FALSE;
    Warning : BOOL := FALSE;
    Calibration : BOOL := FALSE;
    OutOfRange : BOOL := FALSE;
    Voltage : ARRAY[1..3] OF REAL;
    LineVoltage : ARRAY[1..3] OF REAL;
    Current : ARRAY[1..3] OF REAL;
    CurrentN : REAL := 0.0;
    ActivePower : ARRAY[1..3] OF REAL;
    ReactivePower : ARRAY[1..3] OF REAL;
    ApparentPower : ARRAY[1..3] OF REAL;
    TotalActivePower : REAL := 0.0;
    TotalReactivePower : REAL := 0.0;
    TotalApparentPower : REAL := 0.0;
    Frequency : REAL := 0.0;
    CosPhi : ARRAY[1..3] OF REAL;
    Undervoltage : ARRAY[1..3] OF BOOL;
    Overvoltage : ARRAY[1..3] OF BOOL;
    Overcurrent : ARRAY[1..3] OF BOOL;
    CounterClockwise : BOOL := FALSE;
    Rounds : DINT := 0;
END_VAR
VAR
    Ids : ARRAY[0..23] OF BYTE := [4, 5, 6, 16, 1, 2, 3, 97, 7, 8, 9, 22, 10, 11, 12, 23,
        13, 14, 15, 24, 31, 32, 33, 18];
    Group : INT := 0;
    Stat : INT := 0;
    Seen : ARRAY[0..5] OF BOOL;
    WaitMs : DINT := 0;
    Late : BOOL := FALSE;
    Confirmed : BOOL;
    CurrentScale : REAL;
    PowerScale : REAL;
    Raw : DWORD;
    Value : REAL;
    Id : BYTE;
    StatusByte : BYTE;
    Phase : INT;
    i : INT;
    k : INT;
END_VAR

IF Variant = 1 THEN
    CurrentScale := 0.0005;
    PowerScale := 0.05;
ELSE
    CurrentScale := 0.0001;
    PowerScale := 0.01;
END_IF;

IF NOT Enable THEN
    FOR i := 0 TO 7 DO
        Outputs[i] := 0;
    END_FOR;
    FOR i := 0 TO 5 DO
        Seen[i] := FALSE;
    END_FOR;
    Group := 0;
    Stat := 0;
    WaitMs := 0;
    Late := FALSE;
    Valid := FALSE;
    Error := FALSE;
    ErrorId := 0;
    RETURN;
END_IF;

(* Status of the module and the phases, every call. *)
ErrorL1 := (Inputs[0] AND 16#01) <> 0;
ErrorL2 := (Inputs[0] AND 16#02) <> 0;
ErrorL3 := (Inputs[0] AND 16#04) <> 0;
ErrorModule := (Inputs[0] AND 16#08) <> 0;
Warning := (Inputs[1] AND 16#80) <> 0;
Calibration := (Inputs[1] AND 16#40) <> 0;
StatusByte := Inputs[2];
Phase := BYTE_TO_INT(Inputs[1] AND 16#03);
IF Phase = 3 THEN
    CounterClockwise := (StatusByte AND 16#40) <> 0;
ELSE
    Undervoltage[Phase + 1] := (StatusByte AND 16#80) <> 0;
    Overvoltage[Phase + 1] := (StatusByte AND 16#40) <> 0;
    Overcurrent[Phase + 1] := (StatusByte AND 16#20) <> 0;
END_IF;

(* The values of the round asked for, when the module confirms it. *)
Confirmed := Inputs[3] = 10;
FOR i := 0 TO 3 DO
    IF Inputs[4 + i] <> Ids[Group * 4 + i] THEN
        Confirmed := FALSE;
    END_IF;
END_FOR;

IF Confirmed THEN
    IF (Inputs[1] AND 16#3C) <> 0 THEN
        OutOfRange := TRUE;
    END_IF;
    FOR i := 0 TO 3 DO
        k := 8 + i * 4;
        Raw := BYTE_TO_DWORD(Inputs[k]) OR SHL(BYTE_TO_DWORD(Inputs[k + 1]), 8)
            OR SHL(BYTE_TO_DWORD(Inputs[k + 2]), 16) OR SHL(BYTE_TO_DWORD(Inputs[k + 3]), 24);
        Id := Ids[Group * 4 + i];
        (* Signed: active and reactive power, cos phi. *)
        IF ((Id >= 7) AND (Id <= 12)) OR ((Id >= 22) AND (Id <= 24)) THEN
            IF Raw = 16#7FFFFFFF THEN
                Value := 0.0;
            ELSE
                Value := DINT_TO_REAL(DWORD_TO_DINT(Raw));
            END_IF;
        ELSIF Raw = 16#FFFFFFFF THEN
            Value := 0.0;
        ELSE
            Value := UDINT_TO_REAL(DWORD_TO_UDINT(Raw));
        END_IF;
        CASE BYTE_TO_INT(Id) OF
            4, 5, 6: Voltage[BYTE_TO_INT(Id) - 3] := Value * 0.01;
            31, 32, 33: LineVoltage[BYTE_TO_INT(Id) - 30] := Value * 0.01;
            1, 2, 3: Current[BYTE_TO_INT(Id)] := Value * CurrentScale;
            97: CurrentN := Value * CurrentScale;
            7, 8, 9: ActivePower[BYTE_TO_INT(Id) - 6] := Value * PowerScale;
            10, 11, 12: ReactivePower[BYTE_TO_INT(Id) - 9] := Value * PowerScale;
            13, 14, 15: ApparentPower[BYTE_TO_INT(Id) - 12] := Value * PowerScale;
            16, 18: Frequency := Value * 0.001;
            22, 23, 24: CosPhi[BYTE_TO_INT(Id) - 21] := Value * 0.01;
        END_CASE;
    END_FOR;
    TotalActivePower := ActivePower[1] + ActivePower[2] + ActivePower[3];
    TotalReactivePower := ReactivePower[1] + ReactivePower[2] + ReactivePower[3];
    TotalApparentPower := ApparentPower[1] + ApparentPower[2] + ApparentPower[3];
    Seen[Group] := TRUE;
    Group := Group + 1;
    IF Group > 5 THEN
        Group := 0;
        Rounds := Rounds + 1;
        OutOfRange := FALSE;
    END_IF;
    Stat := Stat + 1;
    IF Stat > 3 THEN
        Stat := 0;
    END_IF;
    WaitMs := 0;
    Late := FALSE;
ELSE
    WaitMs := WaitMs + TIME_TO_DINT(CycleTime);
    IF WaitMs >= TIME_TO_DINT(Timeout) THEN
        Late := TRUE;
    END_IF;
END_IF;

(* Ask for the round and the status. *)
Outputs[0] := 0;
Outputs[1] := INT_TO_BYTE(Stat);
Outputs[2] := 0;
Outputs[3] := 10;
FOR i := 0 TO 3 DO
    Outputs[4 + i] := Ids[Group * 4 + i];
END_FOR;

IF (Variant < 0) OR (Variant > 1) THEN
    ErrorId := 3;
ELSIF (Inputs[0] AND 16#40) <> 0 THEN
    ErrorId := 1;
ELSIF Late THEN
    ErrorId := 2;
ELSE
    ErrorId := 0;
END_IF;
Error := ErrorId <> 0;
Valid := Seen[0] AND Seen[1] AND Seen[2] AND Seen[3] AND Seen[4] AND Seen[5] AND NOT Error;
END_FUNCTION_BLOCK
