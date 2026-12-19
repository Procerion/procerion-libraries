(* Procerion AMS HAN 0.2.0 / MIT
   Decodes the push messages of a smart electricity meter (AMS) from the information field of
   an HDLC frame (FB_HAN_FRAME.Info), written from the public DLMS/COSEM description and the
   Norwegian HAN documentation of the meter vendors. No vendor library code is used.

   A message is LLC (E6 E7 00), data-notification (0F), invoke id (4 bytes), an optional
   date-time and the body: DLMS data (arrays, structures and values). The block reads three
   body layouts:
     Format 1, OBIS code + value + scaler/unit (Aidon): the scaler of each value is given.
     Format 2, OBIS code + value (Kamstrup): fixed resolution, current 0.01 A, voltage 1 V,
       energy 0.01 kWh, power 1 W.
     Format 3, values without OBIS codes (Kaifa): position in the list gives the meaning;
       current 0.001 A, voltage 0.1 V, energy 1 Wh. Lists with 1, 9, 13, 14 or 18 elements.
   The format is found from the message itself, so the same block reads every meter without
   being told which. Vendor says which meter it is: 1 Aidon, 2 Kamstrup, 3 Kaifa (the meters
   Nuri installed are Kaifa meters with Kaifa's list), from the list version text (AIDON_...,
   Kamstrup_..., KFM_...) or, before a message with that text has come, from the format.
   ExpectedVendor (0 = any) is a check: a message from another kind of meter gives ErrorId 5 and
   no values.
   OBIS codes are matched on C.D (A, B and E are not checked), so 1.0.1.7.0 and 1.1.1.7.0
   both give the active power import.

   Execute = TRUE decodes Info[0..InfoLength-1] in that call (connect FB_HAN_FRAME.FrameReady).
   Done is TRUE for one call after a good message. Values not in a message keep their last
   value (list 1 only carries the active power import). Power in W or var, current in A,
   voltage in V, energy in kWh or kvarh. ListNumber: 1 power only, 2 power, current and
   voltage, 3 also energy. ListVersion, MeterId and MeterType are the meter's text as bytes
   (ASCII); MeterIdNumber is MeterId as a number when it is all digits (else 0).
   ErrorId: 0 none, 1 not a data-notification, 2 message ends inside a value, 3 unknown DLMS
   type, 4 list without OBIS codes of unknown length, 5 not the ExpectedVendor's meter. *)
FUNCTION_BLOCK FB_HAN_DECODE
VAR_INPUT
    Execute : BOOL := FALSE;
    Info : ARRAY[0..1023] OF BYTE;
    InfoLength : INT := 0;
    ExpectedVendor : INT := 0;
END_VAR
VAR_OUTPUT
    Done : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    Messages : DINT := 0;
    Errors : DINT := 0;
    Format : INT := 0;
    Vendor : INT := 0;
    ListNumber : INT := 0;
    ActivePowerImport : REAL := 0.0;
    ActivePowerExport : REAL := 0.0;
    ReactivePowerImport : REAL := 0.0;
    ReactivePowerExport : REAL := 0.0;
    CurrentL1 : REAL := 0.0;
    CurrentL2 : REAL := 0.0;
    CurrentL3 : REAL := 0.0;
    VoltageL1 : REAL := 0.0;
    VoltageL2 : REAL := 0.0;
    VoltageL3 : REAL := 0.0;
    EnergyImport : LREAL := 0.0;
    EnergyExport : LREAL := 0.0;
    ReactiveEnergyImport : LREAL := 0.0;
    ReactiveEnergyExport : LREAL := 0.0;
    ListVersion : ARRAY[0..31] OF BYTE;
    ListVersionLength : INT := 0;
    MeterId : ARRAY[0..31] OF BYTE;
    MeterIdLength : INT := 0;
    MeterIdNumber : LINT := 0;
    MeterType : ARRAY[0..31] OF BYTE;
    MeterTypeLength : INT := 0;
    ClockValid : BOOL := FALSE;
    ClockYear : INT := 0;
    ClockMonth : INT := 0;
    ClockDay : INT := 0;
    ClockHour : INT := 0;
    ClockMinute : INT := 0;
    ClockSecond : INT := 0;
END_VAR
VAR
    (* Targets 1..14: P+ P- Q+ Q- IL1 IL2 IL3 UL1 UL2 UL3 A+ A- R+ R- *)
    Raw : ARRAY[1..14] OF LREAL;
    Scaler : ARRAY[1..14] OF INT;
    Got : ARRAY[1..14] OF BOOL;
    Pv : ARRAY[0..31] OF LREAL;
    i : INT;
    j : INT;
    p : INT;
    L : INT;
    Hdr : INT;
    t : INT;
    s : INT;
    Ok : BOOL;
    Numeric : BOOL;
    Signed : BOOL;
    Text : BOOL;
    Value : LREAL;
    f : LREAL;
    HaveObis : BOOL;
    ObisSeen : BOOL;
    Explicit : BOOL;
    ObisC : INT;
    ObisD : INT;
    ObisE : INT;
    Target : INT;
    LastTarget : INT;
    Leaves : INT;
    Which : INT;
    ClockAt : INT;
    HeaderClock : INT;
    Count : INT;
    Digits : BOOL;
    Up : ARRAY[0..7] OF BYTE;
    Detected : INT;
END_VAR

Done := FALSE;
IF NOT Execute THEN
    RETURN;
END_IF;
Error := FALSE;
ErrorId := 0;
FOR t := 1 TO 14 DO
    Got[t] := FALSE;
    Scaler[t] := 0;
END_FOR;
HaveObis := FALSE;
ObisSeen := FALSE;
Explicit := FALSE;
LastTarget := 0;
Leaves := 0;
ClockAt := -1;
HeaderClock := -1;
Ok := TRUE;

(* Header: LLC, data-notification, invoke id, date-time *)
i := 0;
IF (InfoLength > 2) AND (Info[0] = 16#E6) AND (Info[1] = 16#E7) THEN
    i := 3;
END_IF;
IF (i + 6 > InfoLength) OR (Info[i] <> 16#0F) THEN
    Ok := FALSE;
    ErrorId := 1;
ELSE
    i := i + 5;
    IF Info[i] = 16#00 THEN
        i := i + 1;
    ELSIF Info[i] = 16#0C THEN
        HeaderClock := i + 1;
        i := i + 13;
    ELSIF (Info[i] = 16#09) AND (Info[i + 1] = 16#0C) THEN
        HeaderClock := i + 2;
        i := i + 14;
    END_IF;
    IF i > InfoLength THEN
        Ok := FALSE;
        ErrorId := 2;
    END_IF;
END_IF;

(* Body: walk the DLMS data in order; containers only matter for the scaler/unit pair. *)
WHILE Ok AND (i < InfoLength) DO
    t := BYTE_TO_INT(Info[i]);
    IF (t = 2) AND (i + 5 < InfoLength) AND (Info[i + 1] = 2) AND (Info[i + 2] = 16#0F)
            AND (Info[i + 4] = 16#16) THEN
        (* structure { scaler : integer, unit : enum } after a value *)
        IF LastTarget > 0 THEN
            s := BYTE_TO_INT(Info[i + 3]);
            IF s > 127 THEN
                s := s - 256;
            END_IF;
            Scaler[LastTarget] := s;
            Explicit := TRUE;
        END_IF;
        LastTarget := 0;
        i := i + 6;
    ELSIF (t = 1) OR (t = 2) THEN
        IF i + 1 >= InfoLength THEN
            Ok := FALSE;
            ErrorId := 2;
        ELSIF Info[i + 1] = 16#81 THEN
            i := i + 3;
        ELSIF Info[i + 1] = 16#82 THEN
            i := i + 4;
        ELSE
            i := i + 2;
        END_IF;
    ELSE
        Numeric := FALSE;
        Signed := FALSE;
        Text := FALSE;
        Hdr := 1;
        L := 0;
        CASE t OF
            16#00: L := 0;
            16#03, 16#0D, 16#16: L := 1;
            16#0F: L := 1; Numeric := TRUE; Signed := TRUE;
            16#11: L := 1; Numeric := TRUE;
            16#10: L := 2; Numeric := TRUE; Signed := TRUE;
            16#12: L := 2; Numeric := TRUE;
            16#05: L := 4; Numeric := TRUE; Signed := TRUE;
            16#06: L := 4; Numeric := TRUE;
            16#14: L := 8; Numeric := TRUE; Signed := TRUE;
            16#15: L := 8; Numeric := TRUE;
            16#17, 16#1B: L := 4;
            16#18: L := 8;
            16#19: L := 12;
            16#1A: L := 5;
            16#09, 16#0A, 16#0C:
                Text := TRUE;
                IF i + 1 < InfoLength THEN
                    IF Info[i + 1] = 16#81 THEN
                        Hdr := 3;
                        IF i + 2 < InfoLength THEN
                            L := BYTE_TO_INT(Info[i + 2]);
                        END_IF;
                    ELSE
                        Hdr := 2;
                        L := BYTE_TO_INT(Info[i + 1]);
                    END_IF;
                ELSE
                    Hdr := 2;
                END_IF;
            16#04:
                Hdr := 2;
                IF i + 1 < InfoLength THEN
                    L := (BYTE_TO_INT(Info[i + 1]) + 7) / 8;
                END_IF;
        ELSE
            Ok := FALSE;
            ErrorId := 3;
        END_CASE;
        IF Ok AND (i + Hdr + L > InfoLength) THEN
            Ok := FALSE;
            ErrorId := 2;
        END_IF;
        IF Ok THEN
            p := i + Hdr;
            IF Numeric THEN
                Value := 0.0;
                f := 1.0;
                FOR j := 0 TO L - 1 DO
                    Value := Value * 256.0 + INT_TO_LREAL(BYTE_TO_INT(Info[p + j]));
                    f := f * 256.0;
                END_FOR;
                IF Signed AND (Info[p] >= 128) THEN
                    Value := Value - f;
                END_IF;
                LastTarget := 0;
                IF HaveObis THEN
                    Target := 0;
                    IF ObisD = 7 THEN
                        CASE ObisC OF
                            1: Target := 1;
                            2: Target := 2;
                            3: Target := 3;
                            4: Target := 4;
                            31: Target := 5;
                            51: Target := 6;
                            71: Target := 7;
                            32: Target := 8;
                            52: Target := 9;
                            72: Target := 10;
                        END_CASE;
                    ELSIF ObisD = 8 THEN
                        CASE ObisC OF
                            1: Target := 11;
                            2: Target := 12;
                            3: Target := 13;
                            4: Target := 14;
                        END_CASE;
                    END_IF;
                    IF Target > 0 THEN
                        Raw[Target] := Value;
                        Got[Target] := TRUE;
                        LastTarget := Target;
                        (* Fixed resolution unless a scaler follows (Kamstrup) *)
                        IF (Target >= 5) AND (Target <= 7) THEN
                            Scaler[Target] := -2;
                        ELSIF Target >= 11 THEN
                            Scaler[Target] := 1;
                        END_IF;
                    END_IF;
                ELSIF Leaves <= 31 THEN
                    Pv[Leaves] := Value;
                END_IF;
                HaveObis := FALSE;
                Leaves := Leaves + 1;
            ELSIF Text AND (t = 16#09) AND (L = 6) AND (Info[p] <= 1) THEN
                (* OBIS code A.B.C.D.E.F *)
                HaveObis := TRUE;
                ObisSeen := TRUE;
                ObisC := BYTE_TO_INT(Info[p + 2]);
                ObisD := BYTE_TO_INT(Info[p + 3]);
                ObisE := BYTE_TO_INT(Info[p + 4]);
                LastTarget := 0;
            ELSIF Text THEN
                Which := 0;
                IF (t = 16#09) AND (L = 12) AND ((HaveObis AND (ObisC = 1) AND (ObisD = 0))
                        OR (NOT HaveObis AND (Info[p] = 16#07))) THEN
                    ClockAt := p;
                ELSIF HaveObis THEN
                    IF (ObisC = 0) AND (ObisD = 2) AND (ObisE = 129) THEN
                        Which := 1;
                    ELSIF ((ObisC = 0) AND (ObisD = 0)) OR ((ObisC = 96) AND (ObisD = 1) AND (ObisE = 0)) THEN
                        Which := 2;
                    ELSIF (ObisC = 96) AND (ObisD = 1) THEN
                        Which := 3;
                    END_IF;
                ELSIF Leaves = 0 THEN
                    Which := 1;
                ELSIF NOT ObisSeen AND (Leaves = 1) THEN
                    Which := 2;
                ELSIF NOT ObisSeen AND (Leaves = 2) THEN
                    Which := 3;
                END_IF;
                Count := MIN(L, 32);
                IF Which = 1 THEN
                    FOR j := 0 TO Count - 1 DO
                        ListVersion[j] := Info[p + j];
                    END_FOR;
                    ListVersionLength := Count;
                ELSIF Which = 2 THEN
                    FOR j := 0 TO Count - 1 DO
                        MeterId[j] := Info[p + j];
                    END_FOR;
                    MeterIdLength := Count;
                ELSIF Which = 3 THEN
                    FOR j := 0 TO Count - 1 DO
                        MeterType[j] := Info[p + j];
                    END_FOR;
                    MeterTypeLength := Count;
                END_IF;
                HaveObis := FALSE;
                LastTarget := 0;
                Leaves := Leaves + 1;
            ELSE
                HaveObis := FALSE;
                LastTarget := 0;
                Leaves := Leaves + 1;
            END_IF;
            i := p + L;
        END_IF;
    END_IF;
END_WHILE;

(* Lists without OBIS codes (Kaifa): the meaning follows from the position. *)
IF Ok AND NOT ObisSeen THEN
    IF Leaves = 1 THEN
        Raw[1] := Pv[0];
        Got[1] := TRUE;
    ELSIF (Leaves = 9) OR (Leaves = 14) THEN
        FOR t := 1 TO 4 DO
            Raw[t] := Pv[t + 2];
            Got[t] := TRUE;
        END_FOR;
        Raw[5] := Pv[7];
        Scaler[5] := -3;
        Got[5] := TRUE;
        Raw[8] := Pv[8];
        Scaler[8] := -1;
        Got[8] := TRUE;
        IF Leaves = 14 THEN
            FOR t := 11 TO 14 DO
                Raw[t] := Pv[t - 1];
                Got[t] := TRUE;
            END_FOR;
        END_IF;
    ELSIF (Leaves = 13) OR (Leaves = 18) THEN
        FOR t := 1 TO 10 DO
            Raw[t] := Pv[t + 2];
            Got[t] := TRUE;
            IF (t >= 5) AND (t <= 7) THEN
                Scaler[t] := -3;
            ELSIF t >= 8 THEN
                Scaler[t] := -1;
            END_IF;
        END_FOR;
        IF Leaves = 18 THEN
            FOR t := 11 TO 14 DO
                Raw[t] := Pv[t + 3];
                Got[t] := TRUE;
            END_FOR;
        END_IF;
    ELSE
        Ok := FALSE;
        ErrorId := 4;
    END_IF;
END_IF;

IF NOT Ok THEN
    Error := TRUE;
    Errors := Errors + 1;
    RETURN;
END_IF;

IF NOT ObisSeen THEN
    Format := 3;
ELSIF Explicit THEN
    Format := 1;
ELSE
    Format := 2;
END_IF;

(* The meter from its list version text, else from the format *)
FOR j := 0 TO 7 DO
    Up[j] := 0;
    IF j < ListVersionLength THEN
        Up[j] := ListVersion[j];
        IF (Up[j] >= 16#61) AND (Up[j] <= 16#7A) THEN
            Up[j] := Up[j] - 16#20;
        END_IF;
    END_IF;
END_FOR;
Detected := Format;
IF (Up[0] = 16#41) AND (Up[1] = 16#49) AND (Up[2] = 16#44) AND (Up[3] = 16#4F) AND (Up[4] = 16#4E) THEN
    Detected := 1; (* AIDON *)
ELSIF (Up[0] = 16#4B) AND (Up[1] = 16#41) AND (Up[2] = 16#4D) AND (Up[3] = 16#53) THEN
    Detected := 2; (* KAMSTRUP *)
ELSIF (Up[0] = 16#4B) AND (Up[1] = 16#46) AND (Up[2] = 16#4D) THEN
    Detected := 3; (* KFM *)
END_IF;
Vendor := Detected;
IF (ExpectedVendor <> 0) AND (Detected <> ExpectedVendor) THEN
    Error := TRUE;
    ErrorId := 5;
    Errors := Errors + 1;
    RETURN;
END_IF;

(* Values: raw * 10^scaler, energy from Wh to kWh *)
FOR t := 1 TO 14 DO
    IF Got[t] THEN
        Value := Raw[t];
        IF Scaler[t] > 0 THEN
            FOR j := 1 TO Scaler[t] DO
                Value := Value * 10.0;
            END_FOR;
        ELSIF Scaler[t] < 0 THEN
            FOR j := 1 TO -Scaler[t] DO
                Value := Value / 10.0;
            END_FOR;
        END_IF;
        CASE t OF
            1: ActivePowerImport := LREAL_TO_REAL(Value);
            2: ActivePowerExport := LREAL_TO_REAL(Value);
            3: ReactivePowerImport := LREAL_TO_REAL(Value);
            4: ReactivePowerExport := LREAL_TO_REAL(Value);
            5: CurrentL1 := LREAL_TO_REAL(Value);
            6: CurrentL2 := LREAL_TO_REAL(Value);
            7: CurrentL3 := LREAL_TO_REAL(Value);
            8: VoltageL1 := LREAL_TO_REAL(Value);
            9: VoltageL2 := LREAL_TO_REAL(Value);
            10: VoltageL3 := LREAL_TO_REAL(Value);
            11: EnergyImport := Value / 1000.0;
            12: EnergyExport := Value / 1000.0;
            13: ReactiveEnergyImport := Value / 1000.0;
            14: ReactiveEnergyExport := Value / 1000.0;
        END_CASE;
    END_IF;
END_FOR;
IF Got[11] OR Got[12] OR Got[13] OR Got[14] THEN
    ListNumber := 3;
ELSIF Got[1] AND NOT (Got[2] OR Got[5] OR Got[8]) THEN
    ListNumber := 1;
ELSE
    ListNumber := 2;
END_IF;

IF ClockAt < 0 THEN
    ClockAt := HeaderClock;
END_IF;
IF ClockAt >= 0 THEN
    ClockYear := BYTE_TO_INT(Info[ClockAt]) * 256 + BYTE_TO_INT(Info[ClockAt + 1]);
    ClockMonth := BYTE_TO_INT(Info[ClockAt + 2]);
    ClockDay := BYTE_TO_INT(Info[ClockAt + 3]);
    ClockHour := BYTE_TO_INT(Info[ClockAt + 5]);
    ClockMinute := BYTE_TO_INT(Info[ClockAt + 6]);
    ClockSecond := BYTE_TO_INT(Info[ClockAt + 7]);
    ClockValid := (ClockMonth >= 1) AND (ClockMonth <= 12) AND (ClockDay >= 1) AND (ClockDay <= 31);
END_IF;

MeterIdNumber := 0;
Digits := (MeterIdLength > 0) AND (MeterIdLength <= 18);
FOR j := 0 TO MeterIdLength - 1 DO
    IF (MeterId[j] < 16#30) OR (MeterId[j] > 16#39) THEN
        Digits := FALSE;
    END_IF;
END_FOR;
IF Digits THEN
    FOR j := 0 TO MeterIdLength - 1 DO
        MeterIdNumber := MeterIdNumber * 10 + INT_TO_LINT(BYTE_TO_INT(MeterId[j]) - 48);
    END_FOR;
END_IF;

Messages := Messages + 1;
Done := TRUE;
END_FUNCTION_BLOCK
