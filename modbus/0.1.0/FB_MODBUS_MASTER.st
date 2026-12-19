(* Procerion Modbus 0.1.0 / MIT
   A Modbus master run by the program, one request at a time: Modbus RTU on a serial line
   (RS-485 or RS-232), or Modbus TCP. It does not own the line: give it the bytes that arrived
   since the last call (RxData/RxCount) and pass Send, TxData and TxCount on to the port, for
   example FB_SERIAL_PORT from the serial library:
     Port(Enable := TRUE, Port := '/dev/serial', Baud := 19200, Parity := 2,
          Send := Bus.Send, TxData := Bus.TxData, TxCount := Bus.TxCount);
     Bus(Execute := Read, Unit := 1, FunctionCode := 3, Address := 0, Quantity := 10, Baud := 19200,
         RxData := Port.RxData, RxCount := Port.RxCount);
   With Tcp TRUE the request is framed for Modbus TCP (MBAP header, no checksum), for a port
   'tcp://192.0.2.30:502'. With a serial module (FB_SERIAL_4 and others from wago-serial), clear
   its receive buffer the call after the bytes are taken (RxClear := Port.RxCount > 0).

   A rising edge on Execute starts a request; Busy is TRUE until Done or Error.
     FunctionCode 1  read coils         Address, Quantity 1..256   -> Bits[0..Quantity-1]
              2  read inputs        Address, Quantity 1..256   -> Bits[0..Quantity-1]
              3  read holding registers  Quantity 1..125       -> Registers[0..Quantity-1]
              4  read input registers    Quantity 1..125       -> Registers[0..Quantity-1]
              5  write one coil     Coils[0]
              6  write one register Values[0]
             15  write coils        Coils[0..Quantity-1], Quantity 1..256
             16  write registers    Values[0..Quantity-1], Quantity 1..123
   Address is the protocol address 0..65535 (register 40001 in a data sheet is often address 0).
   Unit is the slave address 1..247; Unit 0 sends a write to every slave (RTU) and waits for no
   answer. For Modbus TCP Unit is the unit identifier a gateway uses (often 1 or 255).

   RTU: the silence before a request is at least 3.5 characters at Baud (Pause makes it longer).
   Timeout is the wait for the answer, from the request or from the last byte received; a request
   without an answer, or with a broken one, is sent again Retries times.
   ErrorId: 1 the inputs, 2 no answer, 3 the slave answered with an exception (ExceptionCode:
   1 illegal function, 2 illegal data address, 3 illegal data value, 4 slave device failure,
   6 busy, 11 no answer from the device behind a gateway), 4 broken answers (a wrong checksum,
   another unit, function or length). ChecksumErrors counts the answers with a wrong CRC. *)
FUNCTION_BLOCK FB_MODBUS_MASTER
VAR_INPUT
    Execute : BOOL;
    Tcp : BOOL;
    Unit : INT := 1;
    FunctionCode : INT := 3;
    Address : DINT := 0;
    Quantity : INT := 1;
    Values : ARRAY[0..122] OF WORD;
    Coils : ARRAY[0..255] OF BOOL;
    Baud : DINT := 9600;
    Pause : TIME := T#0ms;
    Timeout : TIME := T#1s;
    Retries : INT := 2;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
END_VAR
VAR_OUTPUT
    Busy : BOOL;
    Done : BOOL;
    Error : BOOL;
    ErrorId : INT;
    ExceptionCode : INT;
    Registers : ARRAY[0..124] OF WORD;
    Bits : ARRAY[0..255] OF BOOL;
    Received : INT;
    ChecksumErrors : UDINT;
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
END_VAR
VAR
    Silence : TON;
    Waiting : TON;
    ExecuteBefore : BOOL;
    Step : INT;
    Tries : INT;
    Broken : BOOL;
    Pdu : ARRAY[0..255] OF BYTE;
    PduLength : INT;
    Buf : ARRAY[0..299] OF BYTE;
    Fill : INT;
    Need : INT;
    Start : INT;
    Transaction : UINT;
    Gap : TIME;
    Crc : WORD;
    Bad : BOOL;
    Answer : BOOL;
    Code : INT;
    Value : UINT;
    Weight : INT;
    Packed : INT;
    Asked : INT;
    Count : INT;
    Station : INT;
    Framed : BOOL;
    i : INT;
    j : INT;
END_VAR

Send := FALSE;
Done := FALSE;

IF Step = 0 THEN
    IF Execute AND NOT ExecuteBefore THEN
        Busy := TRUE;
        Error := FALSE;
        ErrorId := 0;
        ExceptionCode := 0;
        Received := 0;
        Tries := 0;
        Broken := FALSE;
        IF (Unit < 0) OR (Unit > 255) OR (NOT Tcp AND (Unit > 247))
            OR ((Unit = 0) AND NOT Tcp AND (FunctionCode <> 5) AND (FunctionCode <> 6) AND (FunctionCode <> 15) AND (FunctionCode <> 16))
            OR (Address < 0) OR (Address > 65535) OR (Retries < 0) OR (NOT Tcp AND (Baud < 300))
            OR (((FunctionCode = 1) OR (FunctionCode = 2) OR (FunctionCode = 15)) AND ((Quantity < 1) OR (Quantity > 256)))
            OR (((FunctionCode = 3) OR (FunctionCode = 4)) AND ((Quantity < 1) OR (Quantity > 125)))
            OR ((FunctionCode = 16) AND ((Quantity < 1) OR (Quantity > 123)))
            OR ((FunctionCode <> 1) AND (FunctionCode <> 2) AND (FunctionCode <> 3) AND (FunctionCode <> 4)
                AND (FunctionCode <> 5) AND (FunctionCode <> 6) AND (FunctionCode <> 15) AND (FunctionCode <> 16)) THEN
            Busy := FALSE;
            Error := TRUE;
            ErrorId := 1;
        ELSE
            Asked := FunctionCode;
            Count := Quantity;
            Station := Unit;
            Framed := Tcp;
            (* the request PDU *)
            Pdu[0] := INT_TO_BYTE(FunctionCode);
            Pdu[1] := DINT_TO_BYTE(Address / 256);
            Pdu[2] := DINT_TO_BYTE(Address MOD 256);
            IF FunctionCode <= 4 THEN
                Pdu[3] := INT_TO_BYTE(Quantity / 256);
                Pdu[4] := INT_TO_BYTE(Quantity MOD 256);
                PduLength := 5;
            ELSIF FunctionCode = 5 THEN
                IF Coils[0] THEN
                    Pdu[3] := 16#FF;
                ELSE
                    Pdu[3] := 16#00;
                END_IF;
                Pdu[4] := 16#00;
                PduLength := 5;
            ELSIF FunctionCode = 6 THEN
                Pdu[3] := UINT_TO_BYTE(WORD_TO_UINT(Values[0]) / 256);
                Pdu[4] := UINT_TO_BYTE(WORD_TO_UINT(Values[0]) MOD 256);
                PduLength := 5;
            ELSIF FunctionCode = 15 THEN
                Pdu[3] := INT_TO_BYTE(Quantity / 256);
                Pdu[4] := INT_TO_BYTE(Quantity MOD 256);
                Pdu[5] := INT_TO_BYTE((Quantity + 7) / 8);
                FOR i := 0 TO (Quantity + 7) / 8 - 1 DO
                    Packed := 0;
                    Weight := 1;
                    FOR j := 0 TO 7 DO
                        IF (i * 8 + j < Quantity) THEN
                            IF Coils[i * 8 + j] THEN
                                Packed := Packed + Weight;
                            END_IF;
                        END_IF;
                        Weight := Weight * 2;
                    END_FOR;
                    Pdu[6 + i] := INT_TO_BYTE(Packed);
                END_FOR;
                PduLength := 6 + (Quantity + 7) / 8;
            ELSE
                Pdu[3] := INT_TO_BYTE(Quantity / 256);
                Pdu[4] := INT_TO_BYTE(Quantity MOD 256);
                Pdu[5] := INT_TO_BYTE(Quantity * 2);
                FOR i := 0 TO Quantity - 1 DO
                    Pdu[6 + 2 * i] := UINT_TO_BYTE(WORD_TO_UINT(Values[i]) / 256);
                    Pdu[7 + 2 * i] := UINT_TO_BYTE(WORD_TO_UINT(Values[i]) MOD 256);
                END_FOR;
                PduLength := 6 + Quantity * 2;
            END_IF;
            (* 3.5 characters of 11 bits; 1.75 ms above 19200 baud *)
            IF Tcp OR (Baud > 19200) THEN
                Gap := T#2ms;
            ELSE
                Gap := DINT_TO_TIME(38500 / Baud + 1);
            END_IF;
            IF Pause > Gap THEN
                Gap := Pause;
            END_IF;
            Silence(IN := FALSE);
            Step := 1;
        END_IF;
    END_IF;
ELSIF Step = 1 THEN
    (* the silence before the request, then the request; the line must be quiet, so the rest of a
       broken answer is not taken for the next one *)
    IF RxCount > 0 THEN
        Silence(IN := FALSE);
    END_IF;
    Silence(IN := TRUE, PT := Gap);
    IF Silence.Q THEN
        Silence(IN := FALSE);
        IF Framed THEN
            Transaction := Transaction + 1;
            TxData[0] := UINT_TO_BYTE(Transaction / 256);
            TxData[1] := UINT_TO_BYTE(Transaction MOD 256);
            TxData[2] := 0;
            TxData[3] := 0;
            TxData[4] := INT_TO_BYTE((PduLength + 1) / 256);
            TxData[5] := INT_TO_BYTE((PduLength + 1) MOD 256);
            TxData[6] := INT_TO_BYTE(Station);
            FOR i := 0 TO PduLength - 1 DO
                TxData[7 + i] := Pdu[i];
            END_FOR;
            TxCount := PduLength + 7;
        ELSE
            TxData[0] := INT_TO_BYTE(Station);
            FOR i := 0 TO PduLength - 1 DO
                TxData[1 + i] := Pdu[i];
            END_FOR;
            Crc := 16#FFFF;
            FOR i := 0 TO PduLength DO
                Crc := Crc XOR BYTE_TO_WORD(TxData[i]);
                FOR j := 1 TO 8 DO
                    IF (Crc AND 1) <> 0 THEN
                        Crc := SHR(Crc, 1) XOR 16#A001;
                    ELSE
                        Crc := SHR(Crc, 1);
                    END_IF;
                END_FOR;
            END_FOR;
            TxData[PduLength + 1] := WORD_TO_BYTE(Crc AND 16#FF);
            TxData[PduLength + 2] := WORD_TO_BYTE(SHR(Crc, 8));
            TxCount := PduLength + 3;
        END_IF;
        Send := TRUE;
        Fill := 0;
        Waiting(IN := FALSE);
        IF (Station = 0) AND NOT Framed THEN
            (* a broadcast has no answer *)
            Step := 0;
            Busy := FALSE;
            Done := TRUE;
        ELSE
            Step := 2;
        END_IF;
    END_IF;
ELSE
    (* collect the answer; each byte received starts the wait again *)
    IF RxCount > 0 THEN
        Waiting(IN := FALSE);
        FOR i := 0 TO RxCount - 1 DO
            IF Fill < 300 THEN
                Buf[Fill] := RxData[i];
                Fill := Fill + 1;
            END_IF;
        END_FOR;
    END_IF;
    Waiting(IN := TRUE, PT := Timeout);

    (* how long the answer is, once enough of it is here *)
    Need := 0;
    Bad := FALSE;
    IF Framed THEN
        Start := 7;
        IF Fill >= 6 THEN
            Need := 6 + BYTE_TO_INT(Buf[4]) * 256 + BYTE_TO_INT(Buf[5]);
            IF (Need < 9) OR (Need > 300) THEN
                Bad := TRUE;
            END_IF;
        END_IF;
    ELSE
        Start := 1;
        IF Fill >= 2 THEN
            Code := BYTE_TO_INT(Buf[1]);
            IF Code = Asked + 128 THEN
                Need := 5;
            ELSIF Code <> Asked THEN
                Bad := TRUE;
            ELSIF Asked <= 4 THEN
                IF Fill >= 3 THEN
                    Need := 5 + BYTE_TO_INT(Buf[2]);
                END_IF;
            ELSE
                Need := 8;
            END_IF;
        END_IF;
    END_IF;

    Answer := FALSE;
    IF NOT Bad AND (Need > 0) AND (Fill >= Need) THEN
        IF Framed THEN
            IF (BYTE_TO_UINT(Buf[0]) * 256 + BYTE_TO_UINT(Buf[1]) <> Transaction) THEN
                (* an answer to an earlier request: drop it and wait on *)
                FOR i := Need TO Fill - 1 DO
                    Buf[i - Need] := Buf[i];
                END_FOR;
                Fill := Fill - Need;
            ELSIF (Buf[2] <> 0) OR (Buf[3] <> 0) OR (BYTE_TO_INT(Buf[6]) <> Station) THEN
                Bad := TRUE;
            ELSE
                Answer := TRUE;
            END_IF;
        ELSE
            Crc := 16#FFFF;
            FOR i := 0 TO Need - 3 DO
                Crc := Crc XOR BYTE_TO_WORD(Buf[i]);
                FOR j := 1 TO 8 DO
                    IF (Crc AND 1) <> 0 THEN
                        Crc := SHR(Crc, 1) XOR 16#A001;
                    ELSE
                        Crc := SHR(Crc, 1);
                    END_IF;
                END_FOR;
            END_FOR;
            IF (Buf[Need - 2] <> WORD_TO_BYTE(Crc AND 16#FF)) OR (Buf[Need - 1] <> WORD_TO_BYTE(SHR(Crc, 8))) THEN
                ChecksumErrors := ChecksumErrors + 1;
                Bad := TRUE;
            ELSIF BYTE_TO_INT(Buf[0]) <> Station THEN
                Bad := TRUE;
            ELSE
                Answer := TRUE;
            END_IF;
        END_IF;
    END_IF;

    IF Answer THEN
        (* the PDU of the answer starts at Buf[Start] *)
        Code := BYTE_TO_INT(Buf[Start]);
        IF Code = Asked + 128 THEN
            ExceptionCode := BYTE_TO_INT(Buf[Start + 1]);
            ErrorId := 3;
            Step := 0;
            Busy := FALSE;
            Error := TRUE;
        ELSIF Code <> Asked THEN
            Bad := TRUE;
        ELSIF (Asked = 1) OR (Asked = 2) THEN
            IF BYTE_TO_INT(Buf[Start + 1]) <> (Count + 7) / 8 THEN
                Bad := TRUE;
            ELSE
                FOR i := 0 TO Count - 1 DO
                    Packed := BYTE_TO_INT(Buf[Start + 2 + i / 8]);
                    FOR j := 1 TO i MOD 8 DO
                        Packed := Packed / 2;
                    END_FOR;
                    Bits[i] := (Packed MOD 2) = 1;
                END_FOR;
            END_IF;
        ELSIF (Asked = 3) OR (Asked = 4) THEN
            IF BYTE_TO_INT(Buf[Start + 1]) <> Count * 2 THEN
                Bad := TRUE;
            ELSE
                FOR i := 0 TO Count - 1 DO
                    Value := BYTE_TO_UINT(Buf[Start + 2 + 2 * i]) * 256 + BYTE_TO_UINT(Buf[Start + 3 + 2 * i]);
                    Registers[i] := UINT_TO_WORD(Value);
                END_FOR;
            END_IF;
        ELSE
            (* a write is answered with its address (and for 5 and 6 its value) *)
            IF (Buf[Start + 1] <> Pdu[1]) OR (Buf[Start + 2] <> Pdu[2])
                OR (((Asked = 5) OR (Asked = 6)) AND ((Buf[Start + 3] <> Pdu[3]) OR (Buf[Start + 4] <> Pdu[4]))) THEN
                Bad := TRUE;
            END_IF;
        END_IF;
        IF NOT Bad AND NOT Error THEN
            IF Asked <= 4 THEN
                Received := Count;
            END_IF;
            Step := 0;
            Busy := FALSE;
            Done := TRUE;
        END_IF;
    END_IF;

    IF Bad OR Waiting.Q THEN
        IF Bad THEN
            Broken := TRUE;
        END_IF;
        Waiting(IN := FALSE);
        IF Tries < Retries THEN
            Tries := Tries + 1;
            Step := 1;
        ELSE
            IF Broken THEN
                ErrorId := 4;
            ELSE
                ErrorId := 2;
            END_IF;
            Step := 0;
            Busy := FALSE;
            Error := TRUE;
        END_IF;
    END_IF;
END_IF;
ExecuteBefore := Execute;
END_FUNCTION_BLOCK
