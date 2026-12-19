(* Procerion M-Bus 0.1.0 / MIT
   The link layer of M-Bus (EN 13757-2) on the receiving side: finds the meter's answers in the
   bytes from a serial port. Give it the bytes that arrived since the last call (Data[0..Count-1],
   as FB_SERIAL_PORT gives them); a frame may come in parts over several calls.

   Kind: 1 the single character E5 (an acknowledgement), 2 a short frame (10 C A CS 16),
   3 a long frame (68 L L 68 C A CI data CS 16). FrameReady is TRUE for the call in which a frame
   is complete; C, A and for a long frame CI and Data[0..DataLength-1] (the bytes after CI) hold
   it. Bytes after a complete frame wait for the next call. Reset empties what is waiting.
   Frames, ChecksumErrors (a frame with its stop byte and a wrong checksum) and Dropped (bytes that
   start no frame) count from the start. *)
FUNCTION_BLOCK FB_MBUS_FRAME
VAR_INPUT
    Data : ARRAY[0..255] OF BYTE;
    Count : INT;
    Reset : BOOL;
END_VAR
VAR_OUTPUT
    FrameReady : BOOL;
    Kind : INT;
    C : BYTE;
    A : BYTE;
    CI : BYTE;
    FrameData : ARRAY[0..255] OF BYTE;
    DataLength : INT;
    Frames : UDINT;
    ChecksumErrors : UDINT;
    Dropped : UDINT;
END_VAR
VAR
    Fifo : ARRAY[0..767] OF BYTE;
    Fill : INT;
    Take : INT;
    L : INT;
    Sum : INT;
    Waiting : BOOL;
    i : INT;
    n : INT;
END_VAR

FrameReady := FALSE;
IF Reset THEN
    Fill := 0;
END_IF;
n := Count;
IF n > 256 THEN
    n := 256;
END_IF;
FOR i := 0 TO n - 1 DO
    IF Fill < 768 THEN
        Fifo[Fill] := Data[i];
        Fill := Fill + 1;
    ELSE
        Dropped := Dropped + 1;
    END_IF;
END_FOR;

Waiting := FALSE;
WHILE (Fill > 0) AND NOT FrameReady AND NOT Waiting DO
    Take := 0;
    IF Fifo[0] = 16#E5 THEN
        Kind := 1;
        C := 0;
        A := 0;
        CI := 0;
        DataLength := 0;
        FrameReady := TRUE;
        Take := 1;
    ELSIF Fifo[0] = 16#10 THEN
        IF Fill < 5 THEN
            Waiting := TRUE;
        ELSIF Fifo[4] <> 16#16 THEN
            Dropped := Dropped + 1;
            Take := 1;
        ELSIF Fifo[3] = INT_TO_BYTE((BYTE_TO_INT(Fifo[1]) + BYTE_TO_INT(Fifo[2])) MOD 256) THEN
            Kind := 2;
            C := Fifo[1];
            A := Fifo[2];
            CI := 0;
            DataLength := 0;
            FrameReady := TRUE;
            Take := 5;
        ELSE
            ChecksumErrors := ChecksumErrors + 1;
            Take := 1;
        END_IF;
    ELSIF Fifo[0] = 16#68 THEN
        IF Fill < 4 THEN
            Waiting := TRUE;
        ELSE
            L := BYTE_TO_INT(Fifo[1]);
            IF (Fifo[2] <> Fifo[1]) OR (Fifo[3] <> 16#68) OR (L < 3) THEN
                Dropped := Dropped + 1;
                Take := 1;
            ELSIF Fill < L + 6 THEN
                Waiting := TRUE;
            ELSIF Fifo[L + 5] <> 16#16 THEN
                Dropped := Dropped + 1;
                Take := 1;
            ELSE
                Sum := 0;
                FOR i := 4 TO L + 3 DO
                    Sum := (Sum + BYTE_TO_INT(Fifo[i])) MOD 256;
                END_FOR;
                IF Fifo[L + 4] = INT_TO_BYTE(Sum) THEN
                    Kind := 3;
                    C := Fifo[4];
                    A := Fifo[5];
                    CI := Fifo[6];
                    DataLength := L - 3;
                    FOR i := 0 TO L - 4 DO
                        FrameData[i] := Fifo[i + 7];
                    END_FOR;
                    FrameReady := TRUE;
                    Take := L + 6;
                ELSE
                    ChecksumErrors := ChecksumErrors + 1;
                    Take := 1;
                END_IF;
            END_IF;
        END_IF;
    ELSE
        Dropped := Dropped + 1;
        Take := 1;
    END_IF;
    IF Take > 0 THEN
        FOR i := 0 TO Fill - Take - 1 DO
            Fifo[i] := Fifo[i + Take];
        END_FOR;
        Fill := Fill - Take;
    END_IF;
END_WHILE;
IF FrameReady THEN
    Frames := Frames + 1;
END_IF;
END_FUNCTION_BLOCK
