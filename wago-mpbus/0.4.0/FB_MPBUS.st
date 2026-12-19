(* Procerion WAGO MP-Bus 0.4.0 / MIT
   MP-Bus master module 750-643 (Belimo MP-Bus) on the WAGO K-bus, written from the process
   image and message code description in the public module manual. No WAGO library code is used.

   Inputs/Outputs are the module's 8 bytes in the process image, for example
     MpIn AT %IB32 : ARRAY[0..7] OF BYTE;  MpOut AT %QB0 : ARRAY[0..7] OF BYTE;
   (addresses from the K-bus table the runtime prints at start).

   Process image: outputs C0, C1, D0..D5; inputs S0, S1, D0..D5.
     C0: bit 4 DPID (partial packet 0/1), bit 7 REG (0 = process data).
     C1: bit 0 DR (new output data, toggled), bit 1 DA (input data taken, toggled),
         bits 4..7 message code.
     S0: bit 0 RXD and bit 1 TXD (receive/transmit within the last 30 s), bit 2 X24V
         (1 = MP-Bus supply missing), bit 3 XMASTER (external MP-Bus master), bit 4 DPID,
         bit 6 GENERR (module error).
     S1: bit 0 DA (output data taken), bit 1 DR (new input data), bit 2 FMA (function macro
         active), bit 3 ERR (reply carries an error), bits 4..7 message code.
   Every message is two packets (DPID 0 and 1) of five data bytes D0..D4 with the same
   transaction number TNO in D5 (1..255, then 1 again). TxData[0..4] go in packet 0 and
   TxData[5..9] in packet 1; RxData is filled the same way from the reply.

   On Enable the block synchronizes the toggle bits, sends INIT (message code 1) and is Ready
   when the module confirms it. Execute (rising edge, Ready) sends MsgCode with TxData and waits
   for the reply with the same message code (Timeout):
     2 TEST    module test, transparent: TxData[0] = number of bytes (1..8),
               TxData[1..4] and TxData[5..8] the bytes; the reply has the count in RxData[0]
               and the bytes received back in RxData[1..4], RxData[5..8].
     3 COM_T0  broadcast telegram (no reply from devices; the module confirms the send).
     4 COM_T1  request-response; reply telegram including length and cross parity.
     5 COM_T2  request-response; RxData[0] = the command byte sent, then the reply telegram.
     6 FM      function macro: TxData[0] = macro ID, then its parameters (MP-Bus addressing
               macros 1 and 2, see the README).
   Telegrams are given without length and cross parity (the module adds and checks them).
   Done pulses for one call; RxData, ResponseCode and ResponseError hold the reply. A reply
   with ERR set gives ErrorId 3 with the module's error number in RxData[0] and its extended
   error status in RxData[1]. Error and ErrorId stay until the next Execute or Enable.
   ErrorId: 1 MsgCode, 2 timeout, 3 module reported an error, 4 not Ready, 5 Execute while
   Busy, 6 Timeout, CycleTime or TEST length invalid.
   State: 0 off, 1 initializing, 2 ready, 3 busy. *)
FUNCTION_BLOCK FB_MPBUS
VAR_IN_OUT
    Inputs : ARRAY[0..7] OF BYTE;
    Outputs : ARRAY[0..7] OF BYTE;
END_VAR
VAR_INPUT
    Enable : BOOL := FALSE;
    Execute : BOOL := FALSE;
    MsgCode : INT := 0;
    TxData : ARRAY[0..9] OF BYTE;
    Timeout : TIME := T#5s;
    CycleTime : TIME := T#10ms;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    State : INT := 0;
    ResponseCode : INT := 0;
    ResponseError : BOOL := FALSE;
    RxData : ARRAY[0..9] OF BYTE;
    SupplyMissing : BOOL := FALSE;
    ExternalMaster : BOOL := FALSE;
    ModuleError : BOOL := FALSE;
    MacroActive : BOOL := FALSE;
    Unsolicited : DINT := 0;
END_VAR
VAR
    S0 : BYTE;
    S1 : BYTE;
    EnableOld : BOOL := FALSE;
    ExecuteOld : BOOL := FALSE;
    Dr : BOOL := FALSE;
    Da : BOOL := FALSE;
    TxActive : BOOL := FALSE;
    TxHalf : INT := 0;
    TxCode : INT := 0;
    TxBuf : ARRAY[0..9] OF BYTE;
    Tno : INT := 0;
    OutDpid : BOOL := FALSE;
    OutCode : INT := 0;
    OutData : ARRAY[0..4] OF BYTE;
    OutTno : BYTE := 0;
    Rx0 : BOOL := FALSE;
    RxCode : INT := 0;
    RxErr : BOOL := FALSE;
    RxTno : BYTE := 0;
    RxBuf : ARRAY[0..9] OF BYTE;
    Complete : BOOL;
    InDpid : BOOL;
    InCode : INT;
    InErr : BOOL;
    Request : INT := 0;
    WaitMs : DINT := 0;
    i : INT;
END_VAR

Done := FALSE;
S0 := Inputs[0];
S1 := Inputs[1];
SupplyMissing := (S0 AND 4) <> 0;
ExternalMaster := (S0 AND 8) <> 0;
ModuleError := (S0 AND 64) <> 0;
MacroActive := (S1 AND 4) <> 0;

IF NOT Enable THEN
    State := 0;
    Ready := FALSE;
    Busy := FALSE;
    TxActive := FALSE;
    Rx0 := FALSE;
ELSE
    IF NOT EnableOld THEN
        (* Nothing outstanding in either direction, then INIT. *)
        Dr := (S1 AND 1) <> 0;
        Da := (S1 AND 2) <> 0;
        Error := FALSE;
        ErrorId := 0;
        Rx0 := FALSE;
        State := 1;
        Ready := FALSE;
        Busy := FALSE;
        Request := 1;
        FOR i := 0 TO 9 DO
            TxBuf[i] := 0;
        END_FOR;
        TxCode := 1;
        TxHalf := 0;
        TxActive := TRUE;
        WaitMs := 0;
    END_IF;

    (* Receive: a new packet when S1.DR differs from our DA. *)
    Complete := FALSE;
    IF ((S1 AND 2) <> 0) <> Da THEN
        InDpid := (S0 AND 16) <> 0;
        InCode := BYTE_TO_INT(SHR(S1, 4));
        InErr := (S1 AND 8) <> 0;
        IF NOT InDpid THEN
            Rx0 := TRUE;
            RxCode := InCode;
            RxErr := InErr;
            RxTno := Inputs[7];
            FOR i := 0 TO 4 DO
                RxBuf[i] := Inputs[2 + i];
            END_FOR;
        ELSIF Rx0 AND (InCode = RxCode) AND (Inputs[7] = RxTno) THEN
            FOR i := 0 TO 4 DO
                RxBuf[5 + i] := Inputs[2 + i];
            END_FOR;
            Rx0 := FALSE;
            Complete := TRUE;
        ELSE
            Rx0 := FALSE;
        END_IF;
        Da := NOT Da;
    END_IF;

    (* Transmit: the next packet once the module has taken the previous one. *)
    IF TxActive AND (((S1 AND 1) <> 0) = Dr) THEN
        IF TxHalf = 2 THEN
            TxActive := FALSE;
        ELSE
            IF TxHalf = 0 THEN
                Tno := Tno + 1;
                IF Tno > 255 THEN
                    Tno := 1;
                END_IF;
            END_IF;
            OutDpid := TxHalf = 1;
            OutCode := TxCode;
            FOR i := 0 TO 4 DO
                OutData[i] := TxBuf[TxHalf * 5 + i];
            END_FOR;
            OutTno := INT_TO_BYTE(Tno);
            Dr := NOT Dr;
            TxHalf := TxHalf + 1;
        END_IF;
    END_IF;

    IF Complete THEN
        IF (State = 1) AND (RxCode = 1) THEN
            State := 2;
            Ready := TRUE;
        ELSIF (State = 3) AND (RxCode = Request) THEN
            FOR i := 0 TO 9 DO
                RxData[i] := RxBuf[i];
            END_FOR;
            ResponseCode := RxCode;
            ResponseError := RxErr;
            IF RxErr THEN
                Error := TRUE;
                ErrorId := 3;
            END_IF;
            State := 2;
            Busy := FALSE;
            Done := TRUE;
        ELSE
            Unsolicited := Unsolicited + 1;
        END_IF;
    END_IF;

    (* New request. *)
    IF Execute AND NOT ExecuteOld THEN
        IF Busy THEN
            Error := TRUE;
            ErrorId := 5;
        ELSE
            Error := FALSE;
            ErrorId := 0;
            IF NOT Ready THEN
                Error := TRUE;
                ErrorId := 4;
            ELSIF (MsgCode < 2) OR (MsgCode > 6) THEN
                Error := TRUE;
                ErrorId := 1;
            ELSIF (TIME_TO_DINT(Timeout) <= 0) OR (TIME_TO_DINT(CycleTime) <= 0)
                OR ((MsgCode = 2) AND ((TxData[0] < 1) OR (TxData[0] > 8))) THEN
                Error := TRUE;
                ErrorId := 6;
            ELSE
                Request := MsgCode;
                FOR i := 0 TO 9 DO
                    TxBuf[i] := TxData[i];
                END_FOR;
                TxCode := MsgCode;
                TxHalf := 0;
                TxActive := TRUE;
                Rx0 := FALSE;
                State := 3;
                Busy := TRUE;
                WaitMs := 0;
            END_IF;
        END_IF;
    END_IF;

    (* Timeout: INIT is sent again; a request ends with ErrorId 2. *)
    IF (State = 1) OR (State = 3) THEN
        WaitMs := WaitMs + TIME_TO_DINT(CycleTime);
        IF (TIME_TO_DINT(Timeout) > 0) AND (WaitMs >= TIME_TO_DINT(Timeout)) THEN
            WaitMs := 0;
            Rx0 := FALSE;
            IF State = 3 THEN
                State := 2;
                Busy := FALSE;
                Error := TRUE;
                ErrorId := 2;
            ELSIF NOT TxActive THEN
                Error := TRUE;
                ErrorId := 2;
                TxCode := 1;
                FOR i := 0 TO 9 DO
                    TxBuf[i] := 0;
                END_FOR;
                TxHalf := 0;
                TxActive := TRUE;
            END_IF;
        END_IF;
    END_IF;
END_IF;
EnableOld := Enable;
ExecuteOld := Execute;

IF Enable THEN
    IF OutDpid THEN
        Outputs[0] := 16;
    ELSE
        Outputs[0] := 0;
    END_IF;
    Outputs[1] := SHL(INT_TO_BYTE(OutCode), 4);
    IF Dr THEN
        Outputs[1] := Outputs[1] OR 1;
    END_IF;
    IF Da THEN
        Outputs[1] := Outputs[1] OR 2;
    END_IF;
    FOR i := 0 TO 4 DO
        Outputs[2 + i] := OutData[i];
    END_FOR;
    Outputs[7] := OutTno;
ELSE
    FOR i := 0 TO 7 DO
        Outputs[i] := 0;
    END_FOR;
END_IF;
END_FUNCTION_BLOCK
