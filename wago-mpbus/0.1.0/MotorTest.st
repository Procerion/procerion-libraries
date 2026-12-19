(* MP-Bus motor test for the lab node at 192.168.10.90: a Belimo MP actuator on the 750-643 at
   position 13 (in %IB32, out %QB0). Needs FB_MPBUS in the same build.

   The telegram format is a HYPOTHESIS to be verified with a real actuator:
     start byte = length (bytes after the start byte) in the upper four bits, address - 1 in
     the lower four; SET_RELATIVE 37 (16#25) with the position in hundredths of a percent, high
     byte first; GET_RELATIVE 41 (16#29) without data. Example: address 1 to 50 % is
     30 25 13 88. The module adds length and cross parity itself.

   Mode 1 (default): every PeriodS, SET when SetpointPct has changed since the last SET,
   otherwise GET. The raw replies are kept in SetReply/GetReply; PositionPct is the GET reply
   read with the same hypothesis (bytes 1..2 after the command byte, hundredths of a percent).
   Mode 2: raw telegram. Fill RawTx (and RawCode: 4 = COM_T1, 5 = COM_T2), then set Trigger
   TRUE; the reply goes to RawReply. Mode 0: idle.
   UseT1 = TRUE sends SET/GET as COM_T1 (reply including length and cross parity) instead of
   COM_T2 (reply with the command byte first). Write down SetReply, GetReply, LastErrorId and
   LastModuleError for each try. *)
PROGRAM Main
VAR
    MpIn AT %IB32 : ARRAY[0..7] OF BYTE;
    MpOut AT %QB0 : ARRAY[0..7] OF BYTE;
    Mp : FB_MPBUS;
    Mode : INT := 1;
    Address : INT := 1;
    SetpointPct : REAL := 50.0;
    UseT1 : BOOL := FALSE;
    CycleTimeS : REAL := 0.01;
    PeriodS : REAL := 2.0;
    RawCode : INT := 5;
    RawTx : ARRAY[0..9] OF BYTE;
    Trigger : BOOL := FALSE;
    Request : ARRAY[0..9] OF BYTE;
    SetReply : ARRAY[0..9] OF BYTE;
    GetReply : ARRAY[0..9] OF BYTE;
    RawReply : ARRAY[0..9] OF BYTE;
    PositionRaw : DINT := 0;
    PositionPct : REAL := 0.0;
    SentSetpointPct : REAL := -1.0;
    SetDone : DINT := 0;
    GetDone : DINT := 0;
    RawDone : DINT := 0;
    Errors : DINT := 0;
    LastErrorId : INT := 0;
    LastModuleError : INT := 0;
    LastModuleStatus : INT := 0;
    ElapsedS : REAL := 0.0;
    Go : BOOL := FALSE;
    Code : INT := 5;
    Kind : INT := 0;
    Value : INT := 0;
    i : INT;
END_VAR

Go := FALSE;
ElapsedS := ElapsedS + CycleTimeS;
IF Mp.Ready AND NOT Mp.Busy THEN
    IF (Mode = 1) AND (ElapsedS >= PeriodS) AND (Address >= 1) AND (Address <= 16) THEN
        ElapsedS := 0.0;
        FOR i := 0 TO 9 DO
            Request[i] := 0;
        END_FOR;
        IF UseT1 THEN
            Code := 4;
        ELSE
            Code := 5;
        END_IF;
        IF SetpointPct <> SentSetpointPct THEN
            (* SET_RELATIVE: start byte (length 3), command, hundredths high byte first. *)
            Value := REAL_TO_INT(LIMIT(0.0, SetpointPct, 100.0) * 100.0);
            Request[0] := INT_TO_BYTE(3 * 16 + Address - 1);
            Request[1] := 16#25;
            Request[2] := INT_TO_BYTE(Value / 256);
            Request[3] := INT_TO_BYTE(Value MOD 256);
            SentSetpointPct := SetpointPct;
            Kind := 1;
        ELSE
            (* GET_RELATIVE: start byte (length 1), command. *)
            Request[0] := INT_TO_BYTE(1 * 16 + Address - 1);
            Request[1] := 16#29;
            Kind := 2;
        END_IF;
        Go := TRUE;
    ELSIF (Mode = 2) AND Trigger THEN
        Trigger := FALSE;
        FOR i := 0 TO 9 DO
            Request[i] := RawTx[i];
        END_FOR;
        Code := RawCode;
        Kind := 3;
        Go := TRUE;
    END_IF;
END_IF;

Mp(Inputs := MpIn, Outputs := MpOut, Enable := TRUE, Execute := Go, MsgCode := Code,
    TxData := Request, TimeoutS := 5.0, CycleTimeS := CycleTimeS);

IF Mp.Done OR (Mp.Error AND (Mp.ErrorId = 2) AND NOT Mp.Busy AND (Kind <> 0)) THEN
    IF Mp.Error THEN
        Errors := Errors + 1;
        LastErrorId := Mp.ErrorId;
        IF Mp.ErrorId = 3 THEN
            LastModuleError := BYTE_TO_INT(Mp.RxData[0]);
            LastModuleStatus := BYTE_TO_INT(Mp.RxData[1]);
        END_IF;
    END_IF;
    IF Kind = 1 THEN
        SetReply := Mp.RxData;
        IF Mp.Done THEN
            SetDone := SetDone + 1;
        END_IF;
    ELSIF Kind = 2 THEN
        GetReply := Mp.RxData;
        IF Mp.Done AND NOT Mp.Error THEN
            GetDone := GetDone + 1;
            PositionRaw := BYTE_TO_DINT(Mp.RxData[1]) * 256 + BYTE_TO_DINT(Mp.RxData[2]);
            PositionPct := DINT_TO_REAL(PositionRaw) / 100.0;
        END_IF;
    ELSIF Kind = 3 THEN
        RawReply := Mp.RxData;
        IF Mp.Done THEN
            RawDone := RawDone + 1;
        END_IF;
    END_IF;
    Kind := 0;
END_IF;
END_PROGRAM
