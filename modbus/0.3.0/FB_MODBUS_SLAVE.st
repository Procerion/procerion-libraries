(* Procerion Modbus 0.3.0 / MIT
   The PLC as a Modbus RTU slave on a serial line (RS-485 or RS-232), for example for a building
   management system that asks the PLC. It answers functions 1-6, 15 and 16 from the program's own
   tables. Like the master it does not own the line: give it the bytes that arrived since the last
   call and pass Send, TxData and TxCount on to the port.
     Port(Enable := TRUE, Port := '/dev/serial', Baud := 19200, Parity := 2,
          Send := Slave.Send, TxData := Slave.TxData, TxCount := Slave.TxCount);
     Slave(Enable := Port.Ready, Unit := 7, Holding := Holding, Coils := Coils,
           InputRegisters := Measured, DiscreteInputs := Alarms, RxData := Port.RxData,
           RxCount := Port.RxCount);
   (For Modbus TCP the runtime has its own server, set up under the PLC services.)

   Tables, addresses 0..255 (a request outside them gets exception 2):
     Holding         holding registers (function 3, written by 6 and 16)   in and out
     Coils           coils (function 1, written by 5 and 15)               in and out
     InputRegisters  input registers (function 4), read only
     DiscreteInputs  discrete inputs (function 2), read only
   With Writable FALSE a write gets exception 1 and changes nothing. A write to Unit 0 (a broadcast)
   is carried out and not answered. Written is TRUE for the call in which the master wrote, with
   WrittenAddress and WrittenQuantity; LastFunction is the last function asked.

   The line is shared: the slave also hears the requests to other units and their answers. It finds
   where each message ends from its length and checks the CRC (a PLC cycle is too coarse to see
   the 3.5 character silence), and drops what is left of a broken message after Silence without
   a new byte. Requests counts the requests to this unit, ChecksumErrors the messages that could
   not be read, Exceptions the exceptions answered. *)
FUNCTION_BLOCK FB_MODBUS_SLAVE
VAR_INPUT
    Enable : BOOL;
    Unit : INT := 1;
    Writable : BOOL := TRUE;
    InputRegisters : ARRAY[0..255] OF WORD;
    DiscreteInputs : ARRAY[0..255] OF BOOL;
    Silence : TIME := T#50ms;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
END_VAR
VAR_IN_OUT
    Holding : ARRAY[0..255] OF WORD;
    Coils : ARRAY[0..255] OF BOOL;
END_VAR
VAR_OUTPUT
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
    Written : BOOL;
    WrittenAddress : INT;
    WrittenQuantity : INT;
    LastFunction : INT;
    Requests : UDINT;
    ChecksumErrors : UDINT;
    Exceptions : UDINT;
END_VAR
VAR
    Quiet : TON;
    Buf : ARRAY[0..299] OF BYTE;
    Fill : INT;
    Code : INT;
    Candidate : ARRAY[1..2] OF INT;
    Length : INT;
    Request : BOOL;
    Longest : INT;
    Crc : WORD;
    Valid : BOOL;
    Station : INT;
    Address : INT;
    Quantity : INT;
    Raw : UINT;
    Reply : ARRAY[0..255] OF BYTE;
    ReplyLength : INT;
    Exception : INT;
    Packed : INT;
    Weight : INT;
    c : INT;
    i : INT;
    j : INT;
    Guard : INT;
END_VAR

Send := FALSE;
Written := FALSE;
IF NOT Enable THEN
    Fill := 0;
    Quiet(IN := FALSE);
    RETURN;
END_IF;

IF RxCount > 0 THEN
    Quiet(IN := FALSE);
    FOR i := 0 TO RxCount - 1 DO
        IF Fill < 300 THEN
            Buf[Fill] := RxData[i];
            Fill := Fill + 1;
        END_IF;
    END_FOR;
END_IF;
Quiet(IN := Fill > 0, PT := Silence);

Guard := 0;
WHILE (Fill >= 4) AND (Guard < 300) DO
    Guard := Guard + 1;
    (* the lengths the message may have: as a request, or as another slave's answer *)
    Code := BYTE_TO_INT(Buf[1]);
    Candidate[1] := 0;
    Candidate[2] := 0;
    IF (Code >= 1) AND (Code <= 4) THEN
        Candidate[1] := 8;
        Candidate[2] := 5 + BYTE_TO_INT(Buf[2]);
    ELSIF (Code = 5) OR (Code = 6) THEN
        Candidate[1] := 8;
    ELSIF (Code = 15) OR (Code = 16) THEN
        IF Fill >= 7 THEN
            Candidate[1] := 9 + BYTE_TO_INT(Buf[6]);
        ELSE
            Candidate[1] := 300;
        END_IF;
        Candidate[2] := 8;
    ELSIF Code >= 128 THEN
        Candidate[2] := 5;
    ELSE
        (* another function: a request of 8 bytes is the usual guess (8 diagnostics, 43 ...) *)
        Candidate[1] := 8;
    END_IF;

    Length := 0;
    Longest := 0;
    FOR c := 1 TO 2 DO
        IF (Candidate[c] >= 4) AND (Candidate[c] <= 300) THEN
            IF Candidate[c] > Longest THEN
                Longest := Candidate[c];
            END_IF;
            IF (Length = 0) AND (Candidate[c] <= Fill) THEN
                Crc := 16#FFFF;
                FOR i := 0 TO Candidate[c] - 3 DO
                    Crc := Crc XOR BYTE_TO_WORD(Buf[i]);
                    FOR j := 1 TO 8 DO
                        IF (Crc AND 1) <> 0 THEN
                            Crc := SHR(Crc, 1) XOR 16#A001;
                        ELSE
                            Crc := SHR(Crc, 1);
                        END_IF;
                    END_FOR;
                END_FOR;
                IF (Buf[Candidate[c] - 2] = WORD_TO_BYTE(Crc AND 16#FF))
                        AND (Buf[Candidate[c] - 1] = WORD_TO_BYTE(SHR(Crc, 8))) THEN
                    Length := Candidate[c];
                    Request := c = 1;
                END_IF;
            END_IF;
        END_IF;
    END_FOR;

    IF Length = 0 THEN
        IF (Fill >= Longest) OR (Longest = 0) THEN
            (* no message fits: drop a byte and look again *)
            ChecksumErrors := ChecksumErrors + 1;
            FOR i := 1 TO Fill - 1 DO
                Buf[i - 1] := Buf[i];
            END_FOR;
            Fill := Fill - 1;
        ELSE
            EXIT;
        END_IF;
    ELSE
        Station := BYTE_TO_INT(Buf[0]);
        IF Request AND ((Station = Unit) OR (Station = 0)) THEN
            Requests := Requests + 1;
            LastFunction := Code;
            Address := BYTE_TO_INT(Buf[2]) * 256 + BYTE_TO_INT(Buf[3]);
            Raw := BYTE_TO_UINT(Buf[4]) * 256 + BYTE_TO_UINT(Buf[5]);
            Quantity := UINT_TO_INT(Raw);
            IF (Code = 5) OR (Code = 6) THEN
                Quantity := 1;
            END_IF;
            Exception := 0;
            Reply[0] := INT_TO_BYTE(Unit);
            Reply[1] := INT_TO_BYTE(Code);
            IF (Code < 1) OR ((Code > 6) AND (Code <> 15) AND (Code <> 16)) THEN
                Exception := 1;
            ELSIF (Code >= 5) AND NOT Writable THEN
                Exception := 1;
            ELSIF ((Code <> 5) AND (Code <> 6) AND ((Raw < 1) OR (Raw > 2000)))
                    OR (((Code = 3) OR (Code = 4)) AND (Raw > 125)) OR ((Code = 16) AND (Raw > 123))
                    OR ((Code = 5) AND (Raw <> 16#FF00) AND (Raw <> 0)) THEN
                Exception := 3;
            ELSIF Address + Quantity > 256 THEN
                Exception := 2;
            ELSIF (Code = 1) OR (Code = 2) THEN
                Reply[2] := INT_TO_BYTE((Quantity + 7) / 8);
                FOR i := 0 TO (Quantity + 7) / 8 - 1 DO
                    Packed := 0;
                    Weight := 1;
                    FOR j := 0 TO 7 DO
                        IF i * 8 + j < Quantity THEN
                            IF Code = 1 THEN
                                IF Coils[Address + i * 8 + j] THEN
                                    Packed := Packed + Weight;
                                END_IF;
                            ELSIF DiscreteInputs[Address + i * 8 + j] THEN
                                Packed := Packed + Weight;
                            END_IF;
                        END_IF;
                        Weight := Weight * 2;
                    END_FOR;
                    Reply[3 + i] := INT_TO_BYTE(Packed);
                END_FOR;
                ReplyLength := 3 + (Quantity + 7) / 8;
            ELSIF (Code = 3) OR (Code = 4) THEN
                Reply[2] := INT_TO_BYTE(Quantity * 2);
                FOR i := 0 TO Quantity - 1 DO
                    IF Code = 3 THEN
                        Raw := WORD_TO_UINT(Holding[Address + i]);
                    ELSE
                        Raw := WORD_TO_UINT(InputRegisters[Address + i]);
                    END_IF;
                    Reply[3 + 2 * i] := UINT_TO_BYTE(Raw / 256);
                    Reply[4 + 2 * i] := UINT_TO_BYTE(Raw MOD 256);
                END_FOR;
                ReplyLength := 3 + Quantity * 2;
            ELSE
                (* a write: carried out, answered with the first six bytes of the request *)
                IF Code = 5 THEN
                    Coils[Address] := Raw = 16#FF00;
                ELSIF Code = 6 THEN
                    Holding[Address] := UINT_TO_WORD(Raw);
                ELSIF Code = 15 THEN
                    IF BYTE_TO_INT(Buf[6]) <> (Quantity + 7) / 8 THEN
                        Exception := 3;
                    ELSE
                        FOR i := 0 TO Quantity - 1 DO
                            Packed := BYTE_TO_INT(Buf[7 + i / 8]);
                            FOR j := 1 TO i MOD 8 DO
                                Packed := Packed / 2;
                            END_FOR;
                            Coils[Address + i] := (Packed MOD 2) = 1;
                        END_FOR;
                    END_IF;
                ELSIF BYTE_TO_INT(Buf[6]) <> Quantity * 2 THEN
                    Exception := 3;
                ELSE
                    FOR i := 0 TO Quantity - 1 DO
                        Raw := BYTE_TO_UINT(Buf[7 + 2 * i]) * 256 + BYTE_TO_UINT(Buf[8 + 2 * i]);
                        Holding[Address + i] := UINT_TO_WORD(Raw);
                    END_FOR;
                END_IF;
                IF Exception = 0 THEN
                    FOR i := 2 TO 5 DO
                        Reply[i] := Buf[i];
                    END_FOR;
                    ReplyLength := 6;
                    Written := TRUE;
                    WrittenAddress := Address;
                    WrittenQuantity := Quantity;
                END_IF;
            END_IF;
            IF Exception <> 0 THEN
                Exceptions := Exceptions + 1;
                Reply[1] := INT_TO_BYTE(Code + 128);
                Reply[2] := INT_TO_BYTE(Exception);
                ReplyLength := 3;
            END_IF;
            IF Station <> 0 THEN
                Crc := 16#FFFF;
                FOR i := 0 TO ReplyLength - 1 DO
                    TxData[i] := Reply[i];
                    Crc := Crc XOR BYTE_TO_WORD(Reply[i]);
                    FOR j := 1 TO 8 DO
                        IF (Crc AND 1) <> 0 THEN
                            Crc := SHR(Crc, 1) XOR 16#A001;
                        ELSE
                            Crc := SHR(Crc, 1);
                        END_IF;
                    END_FOR;
                END_FOR;
                TxData[ReplyLength] := WORD_TO_BYTE(Crc AND 16#FF);
                TxData[ReplyLength + 1] := WORD_TO_BYTE(SHR(Crc, 8));
                TxCount := ReplyLength + 2;
                Send := TRUE;
            END_IF;
        END_IF;
        FOR i := Length TO Fill - 1 DO
            Buf[i - Length] := Buf[i];
        END_FOR;
        Fill := Fill - Length;
        IF Send THEN
            (* one answer per call; the rest waits for the next *)
            EXIT;
        END_IF;
    END_IF;
END_WHILE;

IF Quiet.Q AND (Fill > 0) THEN
    (* the rest of a broken message *)
    ChecksumErrors := ChecksumErrors + 1;
    Fill := 0;
END_IF;
END_FUNCTION_BLOCK
