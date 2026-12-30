(* A command station for a model railway (DCC) that speaks the Z21 LAN protocol: Roco/Fleischmann Z21
   and z21, and stations by others that offer it, such as the YaMoRC YD7001. It makes the signal in the
   rails; the PLC tells it what the trains and the turnouts should do.

   This block only makes and reads the messages. FB_SERIAL_PORT (library Serial 0.1.1) sends them:

     Line(Enable := TRUE, Port := 'udp://192.168.0.111:21105',
          Send := Station.Send, TxData := Station.TxData, TxCount := Station.TxCount);
     Station(Ready := Line.Ready, RxData := Line.RxData, RxCount := Line.RxCount);

   Call both every cycle, and the blocks that use the station (FB_LOCO, FB_TURNOUT, FB_FEEDBACK ...)
   after it in the same task: what the station told is there for one cycle. 20 ms is a good task.

   PowerOn, PowerOff and StopAll act when they turn TRUE. StopAll stops every train and keeps the power
   in the rails; PowerOn starts again after it.

   Online: the station answers. TrackPower: there is power in the rails. Feedback[0..19] are the
   feedback modules 1 to 20 on the R-Bus, one bit for each input.
   ErrorId: 1 no answer, 2 a z21 start that is locked for the network (it needs its code), 3 more to
   send than the network takes. *)
FUNCTION_BLOCK FB_Z21
VAR_INPUT
    Ready : BOOL;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
    PowerOn : BOOL;
    PowerOff : BOOL;
    StopAll : BOOL;
    TurnoutShift : INT := 0;        (* 0: numbers as in the Z21 app; 4: numbers from ESU, Uhlenbrock and others *)
END_VAR
VAR_OUTPUT
    Online : BOOL;
    TrackPower : BOOL;
    Stopped : BOOL;                 (* StopAll, or the stop button of a handset *)
    ShortCircuit : BOOL;
    Programming : BOOL;             (* someone programs a decoder *)
    TooHot : BOOL;
    Current : INT;                  (* to the rails [mA] *)
    Temperature : INT;              (* in the station [degrees C] *)
    TrackVoltage : REAL;            (* [V] *)
    Feedback : ARRAY[0..19] OF BYTE;
    Error : BOOL;
    ErrorId : INT;
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
    Received : UDINT;               (* messages *)
    Refused : UDINT;                (* commands the station did not know *)
END_VAR
VAR
    (* What the station told in this call, for the blocks that use it. *)
    LocoCount : INT;
    LocoAddress : ARRAY[1..18] OF INT;
    LocoSteps : ARRAY[1..18] OF INT;
    LocoSpeed : ARRAY[1..18] OF INT;        (* as sent: 128 is forward, the rest the speed *)
    LocoFunctions : ARRAY[1..18] OF DWORD;
    LocoBusy : ARRAY[1..18] OF BOOL;
    PointCount : INT;
    PointAddress : ARRAY[1..28] OF INT;     (* from 0 *)
    PointState : ARRAY[1..28] OF INT;
    ZoneCount : INT;
    ZoneAddress : ARRAY[1..32] OF INT;      (* occupancy detectors on the LocoNet *)
    ZoneTaken : ARRAY[1..32] OF BOOL;
    NextPoint : TIME;                       (* one turnout at a time *)

    Queue : ARRAY[0..1023] OF BYTE;
    QueueLength : INT;
    Overflow : BOOL;
    Locked : BOOL;
    OnBefore : BOOL;
    OffBefore : BOOL;
    StopBefore : BOOL;
    Now : TIME;
    Heard : TIME;
    AskAt : TIME;
    LoginAt : TIME;
    Started : BOOL;
    AskNow : BOOL;
    P : INT;
    L : INT;
    I : INT;
    X : INT;
    Sum : BYTE;
    Bits : DWORD;
END_VAR

(* One message into the queue: Count bytes of data after the header. Commands of the X-Bus (header 64)
   get their checksum. FALSE when there is no room now. *)
METHOD PUBLIC Put : BOOL
VAR_INPUT
    Header : BYTE;
    Count : INT;
    B0 : BYTE;
    B1 : BYTE;
    B2 : BYTE;
    B3 : BYTE;
    B4 : BYTE;
END_VAR
VAR
    Data : ARRAY[0..5] OF BYTE;
    Check : BYTE;
    K : INT;
    N : INT;
END_VAR
Put := FALSE;
IF NOT Ready THEN
    RETURN;
END_IF;
IF QueueLength + Count + 5 > 1024 THEN
    Overflow := TRUE;
    RETURN;
END_IF;
Data[0] := B0;
Data[1] := B1;
Data[2] := B2;
Data[3] := B3;
Data[4] := B4;
N := Count;
IF Header = 16#40 THEN
    Check := 0;
    FOR K := 0 TO Count - 1 DO
        Check := Check XOR Data[K];
    END_FOR;
    Data[Count] := Check;
    N := Count + 1;
END_IF;
Queue[QueueLength] := INT_TO_BYTE(N + 4);
Queue[QueueLength + 1] := 0;
Queue[QueueLength + 2] := Header;
Queue[QueueLength + 3] := 0;
FOR K := 0 TO N - 1 DO
    Queue[QueueLength + 4 + K] := Data[K];
END_FOR;
QueueLength := QueueLength + 4 + N;
Put := TRUE;
END_METHOD

(* A command for one locomotive: addresses from 128 have the two highest bits set. *)
METHOD PUBLIC PutLoco : BOOL
VAR_INPUT
    X0 : BYTE;
    X1 : BYTE;
    Address : INT;
    Last : BYTE;
    Count : INT;
END_VAR
VAR
    High : INT;
END_VAR
High := Address / 256;
IF Address >= 128 THEN
    High := High + 192;
END_IF;
PutLoco := Put(16#40, Count, X0, X1, INT_TO_BYTE(High), INT_TO_BYTE(Address MOD 256), Last);
END_METHOD

Now := TIME();
IF NOT Started THEN
    Started := TRUE;
    Heard := Now;
    LoginAt := Now;
    AskAt := Now;
END_IF;
LocoCount := 0;
PointCount := 0;
ZoneCount := 0;

(* What came: one or more messages in a datagram. *)
P := 0;
WHILE P + 4 <= RxCount DO
    L := BYTE_TO_INT(RxData[P]) + 256 * BYTE_TO_INT(RxData[P + 1]);
    IF L < 4 OR L > 256 OR P + L > RxCount THEN
        EXIT;
    END_IF;
    Heard := Now;
    Received := Received + 1;
    IF NOT Online THEN
        Online := TRUE;
        AskNow := TRUE;
    END_IF;
    X := BYTE_TO_INT(RxData[P + 2]);
    IF X = 16#40 AND L >= 7 THEN
        Sum := 0;
        FOR I := P + 4 TO P + L - 1 DO
            Sum := Sum XOR RxData[I];
        END_FOR;
        IF Sum = 0 THEN
            X := BYTE_TO_INT(RxData[P + 4]);
            IF X = 16#EF AND L >= 14 THEN
                IF LocoCount < 18 THEN
                    LocoCount := LocoCount + 1;
                    LocoAddress[LocoCount] := (BYTE_TO_INT(RxData[P + 5]) MOD 64) * 256 + BYTE_TO_INT(RxData[P + 6]);
                    I := BYTE_TO_INT(RxData[P + 7]);
                    LocoBusy[LocoCount] := (I / 8) MOD 2 = 1;
                    LocoSteps[LocoCount] := SEL(I MOD 8 = 4, SEL(I MOD 8 = 2, 14, 28), 128);
                    LocoSpeed[LocoCount] := BYTE_TO_INT(RxData[P + 8]);
                    (* F1 to F4 are bits 0 to 3 and F0 bit 4; then eight functions in each byte. *)
                    I := BYTE_TO_INT(RxData[P + 9]);
                    Bits := INT_TO_DWORD((I MOD 16) * 2 + (I / 16) MOD 2);
                    Bits := Bits OR SHL(BYTE_TO_DWORD(RxData[P + 10]), 5);
                    Bits := Bits OR SHL(BYTE_TO_DWORD(RxData[P + 11]), 13);
                    Bits := Bits OR SHL(BYTE_TO_DWORD(RxData[P + 12]), 21);
                    LocoFunctions[LocoCount] := Bits;
                END_IF;
            ELSIF X = 16#43 AND L >= 9 THEN
                IF PointCount < 28 THEN
                    PointCount := PointCount + 1;
                    PointAddress[PointCount] := BYTE_TO_INT(RxData[P + 5]) * 256 + BYTE_TO_INT(RxData[P + 6]);
                    PointState[PointCount] := BYTE_TO_INT(RxData[P + 7]) MOD 4;
                END_IF;
            ELSIF X = 16#61 THEN
                CASE BYTE_TO_INT(RxData[P + 5]) OF
                    0: TrackPower := FALSE;
                    1: TrackPower := TRUE;
                       Stopped := FALSE;
                       ShortCircuit := FALSE;
                       Programming := FALSE;
                    2: Programming := TRUE;
                    8: ShortCircuit := TRUE;
                       TrackPower := FALSE;
                    130: Refused := Refused + 1;
                END_CASE;
            ELSIF X = 16#81 THEN
                Stopped := TRUE;
            END_IF;
        END_IF;
    ELSIF X = 16#84 AND L >= 20 THEN
        Current := BYTE_TO_INT(RxData[P + 4]) + 256 * BYTE_TO_INT(RxData[P + 5]);
        Temperature := BYTE_TO_INT(RxData[P + 10]) + 256 * BYTE_TO_INT(RxData[P + 11]);
        TrackVoltage := INT_TO_REAL(BYTE_TO_INT(RxData[P + 14]) + 256 * BYTE_TO_INT(RxData[P + 15])) / 1000.0;
        I := BYTE_TO_INT(RxData[P + 16]);
        Stopped := I MOD 2 = 1;
        ShortCircuit := (I / 4) MOD 2 = 1;
        TrackPower := (I / 2) MOD 2 = 0 AND NOT ShortCircuit;
        Programming := (I / 32) MOD 2 = 1;
        TooHot := BYTE_TO_INT(RxData[P + 17]) MOD 2 = 1;
    ELSIF X = 16#80 AND L >= 15 THEN
        X := BYTE_TO_INT(RxData[P + 4]);
        IF X <= 1 THEN
            FOR I := 0 TO 9 DO
                Feedback[X * 10 + I] := RxData[P + 5 + I];
            END_FOR;
        END_IF;
    ELSIF X = 16#A4 AND L >= 8 THEN
        X := BYTE_TO_INT(RxData[P + 4]);
        IF ZoneCount < 32 AND (X <= 3 OR X = 17) THEN
            ZoneCount := ZoneCount + 1;
            ZoneAddress[ZoneCount] := BYTE_TO_INT(RxData[P + 5]) + 256 * BYTE_TO_INT(RxData[P + 6]);
            ZoneTaken[ZoneCount] := X = 2 OR X <> 3 AND RxData[P + 7] <> 0;
        END_IF;
    ELSIF X = 16#18 AND L >= 5 THEN
        Locked := RxData[P + 4] = 1;
    END_IF;
    P := P + L;
END_WHILE;

IF NOT Ready THEN
    Online := FALSE;
    QueueLength := 0;
    Heard := Now;
    LoginAt := Now;
    Send := FALSE;
ELSE
    IF Online AND Now - Heard > T#7s THEN
        Online := FALSE;
        LoginAt := Now;
    END_IF;
    (* Tell the station what we want to hear, again now and then: it may have been restarted. The numbers
       are the flags 1 (driving and switching), 2 (R-Bus) and 16#08000000 (detectors on the LocoNet). *)
    IF Now >= LoginAt THEN
        Put(16#50, 4, 3, 0, 0, 8, 0);
        LoginAt := Now + SEL(Online, T#2s, T#30s);
    END_IF;
    IF AskNow THEN
        AskNow := FALSE;
        Put(16#81, 1, 0, 0, 0, 0, 0);
        Put(16#81, 1, 1, 0, 0, 0, 0);
        Put(16#A4, 3, 16#80, 0, 0, 0, 0);
        Put(16#18, 0, 0, 0, 0, 0, 0);
    END_IF;
    (* A question every two seconds keeps the connection, and shows that the station is there. *)
    IF Now >= AskAt THEN
        Put(16#85, 0, 0, 0, 0, 0, 0);
        AskAt := Now + T#2s;
    END_IF;
    IF PowerOff AND NOT OffBefore THEN
        Put(16#40, 2, 16#21, 16#80, 0, 0, 0);
    ELSIF PowerOn AND NOT OnBefore THEN
        Put(16#40, 2, 16#21, 16#81, 0, 0, 0);
    END_IF;
    IF StopAll AND NOT StopBefore THEN
        Put(16#40, 1, 16#80, 0, 0, 0, 0);
    END_IF;
    (* Whole messages, up to 200 bytes in a datagram. Send needs one call between two of them. *)
    IF Send THEN
        Send := FALSE;
    ELSIF QueueLength > 0 THEN
        P := 0;
        WHILE P < QueueLength DO
            L := BYTE_TO_INT(Queue[P]);
            IF P + L > 200 THEN
                EXIT;
            END_IF;
            P := P + L;
        END_WHILE;
        FOR I := 0 TO P - 1 DO
            TxData[I] := Queue[I];
        END_FOR;
        FOR I := P TO QueueLength - 1 DO
            Queue[I - P] := Queue[I];
        END_FOR;
        QueueLength := QueueLength - P;
        TxCount := P;
        Send := TRUE;
    END_IF;
END_IF;
IF NOT Online THEN
    TrackPower := FALSE;
    ErrorId := SEL(Ready AND Now - Heard > T#7s, 0, 1);
ELSIF Locked THEN
    ErrorId := 2;
ELSIF Overflow THEN
    ErrorId := 3;
ELSE
    ErrorId := 0;
END_IF;
Overflow := FALSE;
Error := ErrorId <> 0;
OnBefore := PowerOn;
OffBefore := PowerOff;
StopBefore := StopAll;
END_FUNCTION_BLOCK
