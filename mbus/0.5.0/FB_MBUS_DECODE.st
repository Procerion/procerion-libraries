(* Procerion M-Bus 0.5.0 / MIT
   The application layer of a meter's answer (EN 13757-3): the fixed header and the variable data
   records. Call it with Execute TRUE for each telegram of an answer (as FB_MBUS_MASTER gives them:
   TelegramReady, First, CI, Data, Length); First TRUE starts a new reading, FALSE adds the next
   telegram's records to it. Done is TRUE for that call; More says the meter has more records in a
   next telegram (DIF 1F). CI 72 (long header), 7A (short header) and 78 (no header) are read.

   Header (CI 72): Id (the identification number, 8 digits, as a number), Manufacturer (three
   letters) and ManufacturerCode, Version, Medium (2 electricity, 3 gas, 4 heat, 6 hot water,
   7 water, 8 heat cost allocator, 10/11 cooling, 13 heat and cooling, 22 cold water), Access and
   Status (bits 0-1 application busy/error, 2 power low, 3 permanent error, 4 temporary error).

   Records 1..Count (at most 32; Overflow when the meter had more):
     Quantity  1 energy kWh, 2 volume m3, 3 mass kg, 4 on time h, 5 operating time h, 6 power kW,
               7 volume flow m3/h, 8 mass flow kg/h, 9 flow temperature C, 10 return temperature C,
               11 temperature difference K, 12 external temperature C, 13 pressure bar,
               14 date (YYYYMMDD), 15 date and time (YYYYMMDDhhmm, with seconds YYYYMMDDhhmmss),
               16 heat cost allocator units, 17 fabrication number, 18 enhanced identification,
               19 bus address, 20 voltage V, 21 current A, 0 something else (see Vif)
     Value     in the unit above, whatever unit the meter used (Wh, MJ, l ... are converted)
     Func      0 instantaneous, 1 maximum, 2 minimum, 3 value during an error
     Storage, Tariff, SubUnit  as the record's DIF and DIFEs give them (0 = the current value)
     Vif       the VIF, with FB or FD in the high byte for the extension tables
     Vife      the first VIF extension without its extension bit, -1 when there is none
               (16#40 lower and 16#48 upper limit value, 16#41-16#5F limit exceeds)
   A text value (a fabrication number) of digits only becomes a number; other text gives 0.
   VIF extensions (VIFE) that change a value's meaning (for example a correction factor) are not
   applied.

   Energy, Volume, Power, VolumeFlow, FlowTemperature, ReturnTemperature, TemperatureDifference,
   Mass, ExternalTemperature and Pressure hold the first such current value (storage 0, tariff 0,
   sub-unit 0, instantaneous, not a limit value: Vife not 16#40-16#5F).

   ManufacturerData[0..ManufacturerLength-1] are the bytes after DIF 0F or 1F in the last
   telegram that had them (at most 32), for example the info byte of a Relay AnDi.

   ErrorId: 1 not variable data (another CI), 2 the telegram ends inside a record,
   3 a data field this block does not know. Records before the fault are kept. *)
FUNCTION_BLOCK FB_MBUS_DECODE
VAR_INPUT
    Execute : BOOL;
    First : BOOL := TRUE;
    CI : BYTE;
    Data : ARRAY[0..255] OF BYTE;
    Length : INT;
END_VAR
VAR_OUTPUT
    Done : BOOL;
    Error : BOOL;
    ErrorId : INT;
    More : BOOL;
    Telegrams : INT;
    Id : UDINT;
    Manufacturer : STRING(3);
    ManufacturerCode : WORD;
    Version : BYTE;
    Medium : BYTE;
    Access : BYTE;
    Status : BYTE;
    Count : INT;
    Overflow : BOOL;
    Quantity : ARRAY[1..32] OF INT;
    Value : ARRAY[1..32] OF LREAL;
    Func : ARRAY[1..32] OF INT;
    Storage : ARRAY[1..32] OF UDINT;
    Tariff : ARRAY[1..32] OF INT;
    SubUnit : ARRAY[1..32] OF INT;
    Vif : ARRAY[1..32] OF WORD;
    Vife : ARRAY[1..32] OF INT;
    Energy : LREAL;
    Volume : LREAL;
    Power : LREAL;
    VolumeFlow : LREAL;
    FlowTemperature : LREAL;
    ReturnTemperature : LREAL;
    TemperatureDifference : LREAL;
    Mass : LREAL;
    ExternalTemperature : LREAL;
    Pressure : LREAL;
    ManufacturerData : ARRAY[0..31] OF BYTE;
    ManufacturerLength : INT;
END_VAR
VAR
    Letters : STRING(26) := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    Seen : ARRAY[1..13] OF BOOL;
    Pos : INT;
    Dif : INT;
    Dife : INT;
    Field : INT;
    Extended : BOOL;
    K : INT;
    St : UDINT;
    Ta : INT;
    Su : INT;
    Fn : INT;
    VifByte : INT;
    Table : INT;
    Code : INT;
    Size : INT;
    Lvar : INT;
    Start : INT;
    Q : INT;
    Factor : LREAL;
    Exponent : INT;
    Number : LREAL;
    Scale : LREAL;
    Ok : BOOL;
    Stop : BOOL;
    Digit : INT;
    Nibble : INT;
    Negative : BOOL;
    Bits : INT;
    Mantissa : LREAL;
    Year : INT;
    Month : INT;
    Day : INT;
    Hour : INT;
    Minute : INT;
    Second : INT;
    j : INT;
    Letter : INT;
    Last : INT;
    Digits : BOOL;
    FirstVife : INT;
    Limit : BOOL;
END_VAR

Done := FALSE;
IF Execute THEN
    Done := TRUE;
    Error := FALSE;
    ErrorId := 0;
    More := FALSE;
    IF First THEN
        Telegrams := 0;
        Count := 0;
        Overflow := FALSE;
        FOR j := 1 TO 13 DO
            Seen[j] := FALSE;
        END_FOR;
        Energy := 0.0;
        Volume := 0.0;
        Power := 0.0;
        VolumeFlow := 0.0;
        FlowTemperature := 0.0;
        ReturnTemperature := 0.0;
        TemperatureDifference := 0.0;
        Mass := 0.0;
        ExternalTemperature := 0.0;
        Pressure := 0.0;
        ManufacturerLength := 0;
    END_IF;
    Telegrams := Telegrams + 1;
    Stop := FALSE;
    Pos := 0;
    Last := Length;
    IF Last > 252 THEN
        Last := 252;
    END_IF;
    IF Last < 0 THEN
        Last := 0;
    END_IF;
    IF CI = 16#72 THEN
        IF Last < 12 THEN
            Error := TRUE;
            ErrorId := 2;
            Stop := TRUE;
        ELSE
            IF First THEN
                Id := 0;
                Ok := TRUE;
                FOR j := 3 TO 0 BY -1 DO
                    Id := Id * 100 + BYTE_TO_UDINT(SHR(Data[j], 4)) * 10 + BYTE_TO_UDINT(Data[j] AND 16#0F);
                    IF (SHR(Data[j], 4) > 9) OR ((Data[j] AND 16#0F) > 9) THEN
                        Ok := FALSE;
                    END_IF;
                END_FOR;
                IF NOT Ok THEN
                    Id := 0;
                    FOR j := 3 TO 0 BY -1 DO
                        Id := Id * 256 + BYTE_TO_UDINT(Data[j]);
                    END_FOR;
                END_IF;
                ManufacturerCode := BYTE_TO_WORD(Data[4]) OR SHL(BYTE_TO_WORD(Data[5]), 8);
                Manufacturer := '';
                FOR j := 2 TO 0 BY -1 DO
                    Letter := WORD_TO_INT(SHR(ManufacturerCode, 5 * j) AND 16#1F);
                    IF (Letter >= 1) AND (Letter <= 26) THEN
                        Manufacturer := CONCAT(Manufacturer, MID(Letters, 1, Letter));
                    ELSE
                        Manufacturer := CONCAT(Manufacturer, '?');
                    END_IF;
                END_FOR;
                Version := Data[6];
                Medium := Data[7];
            END_IF;
            Access := Data[8];
            Status := Data[9];
            Pos := 12;
        END_IF;
    ELSIF CI = 16#7A THEN
        IF Last < 4 THEN
            Error := TRUE;
            ErrorId := 2;
            Stop := TRUE;
        ELSE
            Access := Data[0];
            Status := Data[1];
            Pos := 4;
        END_IF;
    ELSIF CI <> 16#78 THEN
        Error := TRUE;
        ErrorId := 1;
        Stop := TRUE;
    END_IF;

    WHILE NOT Stop AND (Pos < Last) DO
        Dif := BYTE_TO_INT(Data[Pos]);
        Pos := Pos + 1;
        IF (Dif = 16#0F) OR (Dif = 16#1F) THEN
            (* manufacturer data follows; 1F: more records in the next telegram *)
            More := Dif = 16#1F;
            Stop := TRUE;
            ManufacturerLength := 0;
            WHILE (Pos < Last) AND (ManufacturerLength < 32) DO
                ManufacturerData[ManufacturerLength] := Data[Pos];
                ManufacturerLength := ManufacturerLength + 1;
                Pos := Pos + 1;
            END_WHILE;
        ELSIF Dif <> 16#2F THEN (* 2F is a filler byte *)
            Field := Dif MOD 16;
            Fn := (Dif / 16) MOD 4;
            St := INT_TO_UDINT((Dif / 64) MOD 2);
            Ta := 0;
            Su := 0;
            Extended := Dif >= 128;
            K := 0;
            WHILE Extended AND NOT Stop DO
                IF Pos >= Last THEN
                    Error := TRUE;
                    ErrorId := 2;
                    Stop := TRUE;
                ELSE
                    Dife := BYTE_TO_INT(Data[Pos]);
                    Pos := Pos + 1;
                    IF K < 7 THEN
                        St := St + SHL(INT_TO_UDINT(Dife MOD 16), 1 + 4 * K);
                        Ta := Ta + WORD_TO_INT(SHL(INT_TO_WORD((Dife / 16) MOD 4), 2 * K));
                        Su := Su + WORD_TO_INT(SHL(INT_TO_WORD((Dife / 64) MOD 2), K));
                    END_IF;
                    K := K + 1;
                    Extended := Dife >= 128;
                END_IF;
            END_WHILE;
            (* VIF, an extension table (FB, FD), a plain text unit (7C), then the VIFEs *)
            Table := 0;
            Code := 0;
            FirstVife := -1;
            IF NOT Stop THEN
                IF Pos >= Last THEN
                    Error := TRUE;
                    ErrorId := 2;
                    Stop := TRUE;
                ELSE
                    VifByte := BYTE_TO_INT(Data[Pos]);
                    Pos := Pos + 1;
                    IF (VifByte = 16#FB) OR (VifByte = 16#FD) THEN
                        Table := VifByte;
                        IF Pos >= Last THEN
                            Error := TRUE;
                            ErrorId := 2;
                            Stop := TRUE;
                        ELSE
                            VifByte := BYTE_TO_INT(Data[Pos]);
                            Pos := Pos + 1;
                        END_IF;
                    END_IF;
                END_IF;
            END_IF;
            IF NOT Stop THEN
                Code := VifByte MOD 128;
                Extended := VifByte >= 128;
                IF (Table = 0) AND (Code = 16#7C) THEN
                    IF Pos >= Last THEN
                        Error := TRUE;
                        ErrorId := 2;
                        Stop := TRUE;
                    ELSE
                        Pos := Pos + 1 + BYTE_TO_INT(Data[Pos]);
                    END_IF;
                END_IF;
                WHILE Extended AND NOT Stop DO
                    IF Pos >= Last THEN
                        Error := TRUE;
                        ErrorId := 2;
                        Stop := TRUE;
                    ELSE
                        IF FirstVife < 0 THEN
                            FirstVife := BYTE_TO_INT(Data[Pos]) MOD 128;
                        END_IF;
                        Extended := Data[Pos] >= 128;
                        Pos := Pos + 1;
                    END_IF;
                END_WHILE;
            END_IF;
            (* the data field's size *)
            Size := 0;
            Lvar := -1;
            IF NOT Stop THEN
                CASE Field OF
                    0, 8: Size := 0;
                    1, 9: Size := 1;
                    2, 10: Size := 2;
                    3, 11: Size := 3;
                    4, 5, 12: Size := 4;
                    6, 14: Size := 6;
                    7: Size := 8;
                    13:
                        IF Pos >= Last THEN
                            Error := TRUE;
                            ErrorId := 2;
                            Stop := TRUE;
                        ELSE
                            Lvar := BYTE_TO_INT(Data[Pos]);
                            Pos := Pos + 1;
                            IF Lvar < 16#C0 THEN
                                Size := Lvar;
                            ELSIF Lvar <= 16#C9 THEN
                                Size := Lvar - 16#C0;
                            ELSIF (Lvar >= 16#D0) AND (Lvar <= 16#D9) THEN
                                Size := Lvar - 16#D0;
                            ELSIF (Lvar >= 16#E0) AND (Lvar <= 16#EF) THEN
                                Size := Lvar - 16#E0;
                            ELSIF (Lvar >= 16#F0) AND (Lvar <= 16#F4) THEN
                                Size := 4 * (Lvar - 16#EC);
                            ELSE
                                Error := TRUE;
                                ErrorId := 3;
                                Stop := TRUE;
                            END_IF;
                        END_IF;
                ELSE
                    Error := TRUE;
                    ErrorId := 3;
                    Stop := TRUE;
                END_CASE;
            END_IF;
            IF NOT Stop AND (Pos + Size > Last) THEN
                Error := TRUE;
                ErrorId := 2;
                Stop := TRUE;
            END_IF;
            IF NOT Stop THEN
                Start := Pos;
                Pos := Pos + Size;
                (* what the VIF means, and the factor to the block's unit *)
                Q := 0;
                Exponent := 0;
                Scale := 1.0;
                IF Table = 0 THEN
                    IF Code <= 16#07 THEN
                        Q := 1; Exponent := Code - 6;
                    ELSIF Code <= 16#0F THEN
                        Q := 1; Exponent := Code - 16#08; Scale := 1.0 / 3600000.0;
                    ELSIF Code <= 16#17 THEN
                        Q := 2; Exponent := Code - 16#10 - 6;
                    ELSIF Code <= 16#1F THEN
                        Q := 3; Exponent := Code - 16#18 - 3;
                    ELSIF Code <= 16#27 THEN
                        IF Code <= 16#23 THEN Q := 4; ELSE Q := 5; END_IF;
                        CASE Code MOD 4 OF
                            0: Scale := 1.0 / 3600.0;
                            1: Scale := 1.0 / 60.0;
                            2: Scale := 1.0;
                            3: Scale := 24.0;
                        END_CASE;
                    ELSIF Code <= 16#2F THEN
                        Q := 6; Exponent := Code - 16#28 - 6;
                    ELSIF Code <= 16#37 THEN
                        Q := 6; Exponent := Code - 16#30; Scale := 1.0 / 3600000.0;
                    ELSIF Code <= 16#3F THEN
                        Q := 7; Exponent := Code - 16#38 - 6;
                    ELSIF Code <= 16#47 THEN
                        Q := 7; Exponent := Code - 16#40 - 7; Scale := 60.0;
                    ELSIF Code <= 16#4F THEN
                        Q := 7; Exponent := Code - 16#48 - 9; Scale := 3600.0;
                    ELSIF Code <= 16#57 THEN
                        Q := 8; Exponent := Code - 16#50 - 3;
                    ELSIF Code <= 16#6B THEN
                        Q := 9 + (Code - 16#58) / 4; Exponent := (Code MOD 4) - 3;
                    ELSIF Code = 16#6C THEN
                        Q := 14;
                    ELSIF Code = 16#6D THEN
                        Q := 15;
                    ELSIF Code = 16#6E THEN
                        Q := 16;
                    ELSIF Code = 16#78 THEN
                        Q := 17;
                    ELSIF Code = 16#79 THEN
                        Q := 18;
                    ELSIF Code = 16#7A THEN
                        Q := 19;
                    END_IF;
                ELSIF Table = 16#FB THEN
                    IF Code <= 16#01 THEN
                        Q := 1; Exponent := Code + 2;
                    ELSIF (Code >= 16#08) AND (Code <= 16#09) THEN
                        Q := 1; Exponent := Code - 16#08 - 1; Scale := 1000000000.0 / 3600000.0;
                    ELSIF (Code >= 16#10) AND (Code <= 16#11) THEN
                        Q := 2; Exponent := Code - 16#10 + 2;
                    ELSIF (Code >= 16#18) AND (Code <= 16#19) THEN
                        Q := 3; Exponent := Code - 16#18 + 5;
                    ELSIF (Code >= 16#28) AND (Code <= 16#29) THEN
                        Q := 6; Exponent := Code - 16#28 + 2;
                    ELSIF (Code >= 16#30) AND (Code <= 16#31) THEN
                        Q := 6; Exponent := Code - 16#30 - 1; Scale := 1000000000.0 / 3600000.0;
                    END_IF;
                ELSE
                    IF (Code >= 16#40) AND (Code <= 16#4F) THEN
                        Q := 20; Exponent := Code - 16#40 - 9;
                    ELSIF (Code >= 16#50) AND (Code <= 16#5F) THEN
                        Q := 21; Exponent := Code - 16#50 - 12;
                    END_IF;
                END_IF;
                Factor := Scale;
                FOR j := 1 TO ABS(Exponent) DO
                    IF Exponent > 0 THEN
                        Factor := Factor * 10.0;
                    ELSE
                        Factor := Factor / 10.0;
                    END_IF;
                END_FOR;

                (* the value *)
                Ok := Size > 0;
                Number := 0.0;
                IF Ok AND (Lvar >= 0) AND (Lvar < 16#C0) THEN
                    (* text, last character first: a number when it is digits only *)
                    Digits := TRUE;
                    FOR j := Start + Size - 1 TO Start BY -1 DO
                        Digit := BYTE_TO_INT(Data[j]) - 48;
                        IF (Digit >= 0) AND (Digit <= 9) THEN
                            Number := Number * 10.0 + INT_TO_LREAL(Digit);
                        ELSE
                            Digits := FALSE;
                        END_IF;
                    END_FOR;
                    IF NOT Digits THEN
                        Number := 0.0;
                    END_IF;
                ELSIF Ok AND (((Field >= 9) AND (Field <= 14) AND (Field <> 13)) OR ((Lvar >= 16#C0) AND (Lvar <= 16#D9))) THEN
                    (* BCD, F in the top nibble = negative *)
                    Negative := (Lvar >= 16#D0) AND (Lvar <= 16#D9);
                    FOR j := Start + Size - 1 TO Start BY -1 DO
                        FOR K := 1 TO 2 DO
                            IF K = 1 THEN
                                Nibble := BYTE_TO_INT(Data[j]) / 16;
                            ELSE
                                Nibble := BYTE_TO_INT(Data[j]) MOD 16;
                            END_IF;
                            IF (j = Start + Size - 1) AND (K = 1) AND (Nibble = 15) THEN
                                Negative := TRUE;
                            ELSIF Nibble > 9 THEN
                                Ok := FALSE;
                            ELSE
                                Number := Number * 10.0 + INT_TO_LREAL(Nibble);
                            END_IF;
                        END_FOR;
                    END_FOR;
                    IF Negative THEN
                        Number := -Number;
                    END_IF;
                    Number := Number * Factor;
                ELSIF Ok AND (Field = 5) THEN
                    (* a 32-bit real *)
                    Bits := BYTE_TO_INT(Data[Start + 3] AND 16#7F) * 2 + BYTE_TO_INT(Data[Start + 2]) / 128;
                    Mantissa := INT_TO_LREAL(BYTE_TO_INT(Data[Start + 2] AND 16#7F)) * 65536.0
                        + INT_TO_LREAL(BYTE_TO_INT(Data[Start + 1])) * 256.0 + INT_TO_LREAL(BYTE_TO_INT(Data[Start]));
                    IF Bits = 255 THEN
                        Ok := FALSE;
                    ELSE
                        IF Bits = 0 THEN
                            Number := Mantissa / 8388608.0;
                            Bits := -126;
                        ELSE
                            Number := 1.0 + Mantissa / 8388608.0;
                            Bits := Bits - 127;
                        END_IF;
                        FOR j := 1 TO ABS(Bits) DO
                            IF Bits > 0 THEN
                                Number := Number * 2.0;
                            ELSE
                                Number := Number / 2.0;
                            END_IF;
                        END_FOR;
                        IF Data[Start + 3] >= 128 THEN
                            Number := -Number;
                        END_IF;
                        Number := Number * Factor;
                    END_IF;
                ELSIF Ok AND (Q = 14) AND (Size = 2) THEN
                    (* a date of type G *)
                    Day := BYTE_TO_INT(Data[Start] AND 16#1F);
                    Month := BYTE_TO_INT(Data[Start + 1] AND 16#0F);
                    Year := (BYTE_TO_INT(Data[Start]) / 32) MOD 8 + (BYTE_TO_INT(Data[Start + 1]) / 16) * 8;
                    Ok := (Day >= 1) AND (Day <= 31) AND (Month >= 1) AND (Month <= 12);
                    Number := INT_TO_LREAL(2000 + Year) * 10000.0 + INT_TO_LREAL(Month * 100 + Day);
                ELSIF Ok AND (Q = 15) AND ((Size = 4) OR (Size = 6)) THEN
                    (* a date and time of type F (4 bytes) or I (6 bytes, seconds first) *)
                    Second := -1;
                    IF Size = 6 THEN
                        Second := BYTE_TO_INT(Data[Start] AND 16#3F);
                        Start := Start + 1;
                    END_IF;
                    Minute := BYTE_TO_INT(Data[Start] AND 16#3F);
                    Hour := BYTE_TO_INT(Data[Start + 1] AND 16#1F);
                    Day := BYTE_TO_INT(Data[Start + 2] AND 16#1F);
                    Month := BYTE_TO_INT(Data[Start + 3] AND 16#0F);
                    Year := (BYTE_TO_INT(Data[Start + 2]) / 32) MOD 8 + (BYTE_TO_INT(Data[Start + 3]) / 16) * 8;
                    Ok := (Data[Start] < 128) AND (Day >= 1) AND (Day <= 31) AND (Month >= 1) AND (Month <= 12);
                    Number := (INT_TO_LREAL(2000 + Year) * 10000.0 + INT_TO_LREAL(Month * 100 + Day)) * 10000.0
                        + INT_TO_LREAL(Hour * 100 + Minute);
                    IF Second >= 0 THEN
                        Number := Number * 100.0 + INT_TO_LREAL(Second);
                    END_IF;
                ELSIF Ok THEN
                    (* a signed integer, low byte first *)
                    Mantissa := 1.0;
                    FOR j := Start TO Start + Size - 1 DO
                        Number := Number + INT_TO_LREAL(BYTE_TO_INT(Data[j])) * Mantissa;
                        Mantissa := Mantissa * 256.0;
                    END_FOR;
                    IF (Size < 8) AND (Data[Start + Size - 1] >= 128) THEN
                        Number := Number - Mantissa;
                    END_IF;
                    IF (Size = 8) AND (Data[Start + 7] >= 128) THEN
                        Number := Number - 18446744073709551616.0;
                    END_IF;
                    Number := Number * Factor;
                END_IF;

                IF Ok THEN
                    IF Count < 32 THEN
                        Count := Count + 1;
                        Quantity[Count] := Q;
                        Value[Count] := Number;
                        Func[Count] := Fn;
                        Storage[Count] := St;
                        Tariff[Count] := Ta;
                        SubUnit[Count] := Su;
                        Vife[Count] := FirstVife;
                        IF Table = 0 THEN
                            Vif[Count] := INT_TO_WORD(VifByte);
                        ELSE
                            Vif[Count] := INT_TO_WORD(Table * 256 + VifByte);
                        END_IF;
                    ELSE
                        Overflow := TRUE;
                    END_IF;
                    Limit := (FirstVife >= 16#40) AND (FirstVife <= 16#5F);
                    IF (Q >= 1) AND (Q <= 13) AND (St = 0) AND (Ta = 0) AND (Su = 0) AND (Fn = 0) AND NOT Limit THEN
                        IF NOT Seen[Q] THEN
                            Seen[Q] := TRUE;
                            CASE Q OF
                                1: Energy := Number;
                                2: Volume := Number;
                                3: Mass := Number;
                                6: Power := Number;
                                7: VolumeFlow := Number;
                                9: FlowTemperature := Number;
                                10: ReturnTemperature := Number;
                                11: TemperatureDifference := Number;
                                12: ExternalTemperature := Number;
                                13: Pressure := Number;
                            END_CASE;
                        END_IF;
                    END_IF;
                END_IF;
            END_IF;
        END_IF;
    END_WHILE;
END_IF;
END_FUNCTION_BLOCK
