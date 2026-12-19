(* Procerion AMS HAN 0.2.0 / MIT
   HDLC frames from the HAN port of a smart electricity meter (AMS), written from the public
   DLMS/COSEM HDLC description (IEC 62056-46) and the Norwegian HAN documentation. No vendor
   library code is used.

   Feed the bytes received since the last call: Data[0..Count-1], for example straight from
   FB_SERIAL (RxData/RxCount, then RxClear on the next call). The block finds frames between
   0x7E flags (a flag may close one frame and open the next), reads the length from the frame
   format field (type 0xA, 11-bit length), checks the header checksum (HCS) and the frame
   checksum (FCS, CRC-16/X.25) and puts the information field in Info[0..InfoLength-1].
   FrameReady is TRUE for one call when a new frame has arrived.

   Frames: frames with correct checksums. CrcErrors: HCS or FCS wrong. Dropped: other bad
   frames. ErrorId (last error, kept until the next good frame): 0 none, 1 HCS, 2 FCS,
   3 closing flag missing, 4 longer than 1040 bytes, 5 segmented (not supported), 6 no
   information field. *)
FUNCTION_BLOCK FB_HAN_FRAME
VAR_INPUT
    Data : ARRAY[0..255] OF BYTE;
    Count : INT := 0;
END_VAR
VAR_OUTPUT
    FrameReady : BOOL := FALSE;
    Info : ARRAY[0..1023] OF BYTE;
    InfoLength : INT := 0;
    Frames : DINT := 0;
    CrcErrors : DINT := 0;
    Dropped : DINT := 0;
    ErrorId : INT := 0;
END_VAR
VAR
    Buf : ARRAY[0..1039] OF BYTE;
    Pos : INT := 0;
    Length : INT := 0;
    (* 0 looking for a flag, 1 after a flag, 2 in a frame, 3 expecting the closing flag *)
    Phase : INT := 0;
    b : BYTE;
    n : INT;
    i : INT;
    j : INT;
    k : INT;
    Header : INT;
    Last : INT;
    Crc : WORD;
    Good : BOOL;
END_VAR

FrameReady := FALSE;
FOR n := 0 TO MIN(Count, 256) - 1 DO
    b := Data[n];
    IF Phase = 0 THEN
        IF b = 16#7E THEN
            Phase := 1;
        END_IF;
    ELSIF Phase = 1 THEN
        IF (b AND 16#F0) = 16#A0 THEN
            Buf[0] := b;
            Pos := 1;
            Phase := 2;
        ELSIF b <> 16#7E THEN
            Phase := 0;
        END_IF;
    ELSIF Phase = 2 THEN
        Buf[Pos] := b;
        Pos := Pos + 1;
        IF Pos = 2 THEN
            Length := BYTE_TO_INT(Buf[0] AND 7) * 256 + BYTE_TO_INT(Buf[1]);
            IF Length > 1040 THEN
                Dropped := Dropped + 1;
                ErrorId := 4;
                Phase := 0;
            ELSIF Length < 7 THEN
                Dropped := Dropped + 1;
                ErrorId := 3;
                Phase := 0;
            END_IF;
        ELSIF Pos >= Length THEN
            Phase := 3;
        END_IF;
    ELSIF Phase = 3 THEN
        IF b <> 16#7E THEN
            Dropped := Dropped + 1;
            ErrorId := 3;
            Phase := 0;
        ELSE
            Phase := 1;
            (* Header: format (2), destination and source address (each ends with a byte
               whose lowest bit is set, at most 4 bytes), control (1). *)
            k := 2;
            j := 0;
            WHILE (k < Length) AND ((Buf[k] AND 1) = 0) AND (j < 3) DO
                k := k + 1;
                j := j + 1;
            END_WHILE;
            k := k + 1;
            j := 0;
            WHILE (k < Length) AND ((Buf[k] AND 1) = 0) AND (j < 3) DO
                k := k + 1;
                j := j + 1;
            END_WHILE;
            k := k + 2;
            Header := k;
            Last := Length - 2;
            Good := TRUE;
            IF (Buf[0] AND 8) <> 0 THEN
                Dropped := Dropped + 1;
                ErrorId := 5;
                Good := FALSE;
            ELSIF Header + 2 >= Last THEN
                Dropped := Dropped + 1;
                ErrorId := 6;
                Good := FALSE;
            END_IF;
            IF Good THEN
                (* HCS over the header *)
                Crc := 16#FFFF;
                FOR i := 0 TO Header - 1 DO
                    Crc := Crc XOR BYTE_TO_WORD(Buf[i]);
                    FOR j := 1 TO 8 DO
                        IF (Crc AND 1) <> 0 THEN
                            Crc := SHR(Crc, 1) XOR 16#8408;
                        ELSE
                            Crc := SHR(Crc, 1);
                        END_IF;
                    END_FOR;
                END_FOR;
                Crc := Crc XOR 16#FFFF;
                IF (Buf[Header] <> WORD_TO_BYTE(Crc AND 16#FF))
                        OR (Buf[Header + 1] <> WORD_TO_BYTE(SHR(Crc, 8))) THEN
                    CrcErrors := CrcErrors + 1;
                    ErrorId := 1;
                    Good := FALSE;
                END_IF;
            END_IF;
            IF Good THEN
                (* FCS over everything before it *)
                Crc := 16#FFFF;
                FOR i := 0 TO Last - 1 DO
                    Crc := Crc XOR BYTE_TO_WORD(Buf[i]);
                    FOR j := 1 TO 8 DO
                        IF (Crc AND 1) <> 0 THEN
                            Crc := SHR(Crc, 1) XOR 16#8408;
                        ELSE
                            Crc := SHR(Crc, 1);
                        END_IF;
                    END_FOR;
                END_FOR;
                Crc := Crc XOR 16#FFFF;
                IF (Buf[Last] <> WORD_TO_BYTE(Crc AND 16#FF))
                        OR (Buf[Last + 1] <> WORD_TO_BYTE(SHR(Crc, 8))) THEN
                    CrcErrors := CrcErrors + 1;
                    ErrorId := 2;
                    Good := FALSE;
                END_IF;
            END_IF;
            IF Good THEN
                InfoLength := Last - Header - 2;
                FOR i := 0 TO InfoLength - 1 DO
                    Info[i] := Buf[Header + 2 + i];
                END_FOR;
                Frames := Frames + 1;
                ErrorId := 0;
                FrameReady := TRUE;
                (* More than one frame in one call: the last one wins. *)
            END_IF;
        END_IF;
    END_IF;
END_FOR;
END_FUNCTION_BLOCK
