(* Procerion WAGO Serial 0.1.0 / MIT
   Serial interface modules on the WAGO K-bus (750-650, 750-652 and relatives), written from
   the public process image description in the module manuals. No WAGO library code is used.

   FB_SERIAL works on a process image copy of up to 48 bytes; FB_SERIAL_4/6/8/24/48 connect it
   to a module's located bytes. Size is the module's process image in bytes (4, 6, 8, 24, 48).

   Process image: byte 0 is control byte C0 (outputs) / status byte S0 (inputs). With
   Layout = 1 (750-652) and Size >= 8, byte 1 is C1/S1 with the upper length bits and the line
   errors. The rest are data bytes.
     C0: bit 0 TR transmit request, 1 RA receive acknowledge, 2 IR init request, 4..6 OL0..2.
     S0: bit 0 TA transmit ack, 1 RR receive request, 2 IA init ack;
         Layout 0 (750-650): 3 BUF_F, 4..6 IL0..2.
         Layout 1 (750-652): 3..5 IL0..2, 6 BUF_F.
     C1 (Layout 1): bits 0..2 OL3..5.  S1 (Layout 1): 0..2 IL3..5, 3 BUF_E, 5 EPR, 6 EFR, 7 EOV.
   A request is a toggled bit; the module acknowledges by copying it.

   Enable = FALSE holds the module in initialization (no data exchange). On Enable the block
   initializes the module (IR until IA, then clears IR until IA drops) and is Ready.
   Send (rising edge) transmits TxData[0..TxLength-1] in chunks; TxDone pulses for one call when
   the module has taken the last chunk. Received bytes are appended to RxData (RxCount);
   RxClear empties RxData at the start of the call. Bytes that do not fit set RxOverflow and
   are dropped.
   ErrorId: 0 none, 1 Size or Layout invalid, 2 TxLength invalid. *)
FUNCTION_BLOCK FB_SERIAL
VAR_IN_OUT
    ImageIn : ARRAY[0..47] OF BYTE;
    ImageOut : ARRAY[0..47] OF BYTE;
END_VAR
VAR_INPUT
    Size : INT := 6;
    Layout : USINT := 0;
    Enable : BOOL := FALSE;
    Send : BOOL := FALSE;
    TxLength : INT := 0;
    TxData : ARRAY[0..255] OF BYTE;
    RxClear : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    State : INT := 0;
    TxBusy : BOOL := FALSE;
    TxDone : BOOL := FALSE;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT := 0;
    RxOverflow : BOOL := FALSE;
    BufferFull : BOOL := FALSE;
    LineError : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
END_VAR
VAR
    S0 : BYTE;
    S1 : BYTE;
    C0 : BYTE;
    C1 : BYTE;
    Wide : BOOL;
    DataStart : INT;
    Capacity : INT;
    MaxChunk : INT;
    Tr : BOOL := FALSE;
    Ra : BOOL := FALSE;
    Ir : BOOL := TRUE;
    Ta : BOOL;
    Rr : BOOL;
    Ia : BOOL;
    InLength : INT;
    OutLength : INT := 0;
    TxPos : INT := 0;
    SendOld : BOOL := FALSE;
    Chunk : INT;
    i : INT;
END_VAR

TxDone := FALSE;
Error := FALSE;
ErrorId := 0;
IF RxClear THEN
    RxCount := 0;
    RxOverflow := FALSE;
END_IF;

Wide := (Layout = 1) AND (Size >= 8);
IF Wide THEN
    DataStart := 2;
ELSE
    DataStart := 1;
END_IF;
Capacity := Size - DataStart;
IF Wide THEN
    MaxChunk := MIN(Capacity, 63);
ELSE
    MaxChunk := MIN(Capacity, 7);
END_IF;

IF (Size < 4) OR (Size > 48) OR (Layout > 1) OR ((Layout = 1) AND (Size < 8)) THEN
    (* Unknown layout: write nothing but the init request. *)
    Error := TRUE;
    ErrorId := 1;
    Ready := FALSE;
    State := 0;
    TxBusy := FALSE;
    FOR i := 0 TO 47 DO
        ImageOut[i] := 0;
    END_FOR;
    ImageOut[0] := 4;
    SendOld := Send;
    RETURN;
END_IF;

S0 := ImageIn[0];
IF Wide THEN
    S1 := ImageIn[1];
ELSE
    S1 := 0;
END_IF;
Ta := (S0 AND 1) <> 0;
Rr := (S0 AND 2) <> 0;
Ia := (S0 AND 4) <> 0;
IF Layout = 1 THEN
    InLength := BYTE_TO_INT(SHR(S0, 3) AND 7) + BYTE_TO_INT(S1 AND 7) * 8;
    BufferFull := (S0 AND 64) <> 0;
    LineError := (S1 AND 224) <> 0;
ELSE
    InLength := BYTE_TO_INT(SHR(S0, 4) AND 7);
    BufferFull := (S0 AND 8) <> 0;
    LineError := FALSE;
END_IF;

IF NOT Enable THEN
    Ir := TRUE;
    State := 0;
    Ready := FALSE;
    TxBusy := FALSE;
ELSIF State = 0 THEN
    (* Request initialization and wait for the acknowledge. *)
    Ir := TRUE;
    State := 1;
ELSIF State = 1 THEN
    IF Ia THEN
        Ir := FALSE;
        State := 2;
    END_IF;
ELSIF State = 2 THEN
    IF NOT Ia THEN
        (* Start in step with the module: no request is pending. *)
        Tr := Ta;
        Ra := Rr;
        OutLength := 0;
        State := 3;
    END_IF;
END_IF;
Ready := State = 3;

IF Ready THEN
    (* Receive: characters are waiting while RR differs from RA. *)
    IF Rr <> Ra THEN
        InLength := MIN(InLength, Capacity);
        FOR i := 0 TO InLength - 1 DO
            IF RxCount <= 255 THEN
                RxData[RxCount] := ImageIn[DataStart + i];
                RxCount := RxCount + 1;
            ELSE
                RxOverflow := TRUE;
            END_IF;
        END_FOR;
        Ra := NOT Ra;
    END_IF;

    (* Transmit: a new chunk once the module has taken the last one (TR = TA). *)
    IF Send AND NOT SendOld AND NOT TxBusy THEN
        IF (TxLength < 1) OR (TxLength > 256) THEN
            Error := TRUE;
            ErrorId := 2;
        ELSE
            TxBusy := TRUE;
            TxPos := 0;
        END_IF;
    END_IF;
    IF TxBusy AND (Tr = Ta) THEN
        IF TxPos >= TxLength THEN
            TxBusy := FALSE;
            TxDone := TRUE;
            OutLength := 0;
        ELSE
            Chunk := MIN(TxLength - TxPos, MaxChunk);
            FOR i := 0 TO Chunk - 1 DO
                ImageOut[DataStart + i] := TxData[TxPos + i];
            END_FOR;
            OutLength := Chunk;
            TxPos := TxPos + Chunk;
            Tr := NOT Tr;
        END_IF;
    END_IF;
END_IF;
SendOld := Send;

C0 := INT_TO_BYTE(OutLength MOD 8) * 16;
IF Tr THEN
    C0 := C0 OR 1;
END_IF;
IF Ra THEN
    C0 := C0 OR 2;
END_IF;
IF Ir THEN
    C0 := C0 OR 4;
END_IF;
ImageOut[0] := C0;
IF Wide THEN
    C1 := INT_TO_BYTE(OutLength / 8) AND 7;
    ImageOut[1] := C1;
END_IF;
END_FUNCTION_BLOCK
