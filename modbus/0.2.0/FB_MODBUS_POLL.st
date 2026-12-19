(* Procerion Modbus 0.2.0 / MIT
   Asks a list of up to 16 Modbus requests (jobs) by itself: the reads every Interval, the writes
   when the values to write have changed. It uses FB_MODBUS_MASTER inside; like it, it does not own
   the line: give it the bytes received and pass Send, TxData and TxCount on to the port.
     Port(Enable := TRUE, Port := '/dev/serial', Baud := 19200, Parity := 2,
          Send := Poll.Send, TxData := Poll.TxData, TxCount := Poll.TxCount);
     Poll(Enable := TRUE, Count := 2, Units := Units, Functions := Functions,
          Addresses := Addresses, Quantities := Quantities, Offsets := Offsets, Baud := 19200,
          Out := Out, RxData := Port.RxData, RxCount := Port.RxCount);
     Power := MB_TO_REAL(Poll.In[0], Poll.In[1], FALSE);

   Job i asks unit Units[i] with function Functions[i] (as FB_MODBUS_MASTER) at Addresses[i],
   Quantities[i] registers or bits:
     a read (1-4) puts the answer in a table at Offsets[i]: registers (3, 4) in In[Offsets[i]..],
       bits (1, 2) in InBits[Offsets[i]..]; In and InBits have 512 places each.
     a write (5, 6, 15, 16) takes its values from Out[Offsets[i]..] (6, 16) or
       OutBits[Offsets[i]..] (5, 15), 256 places each. It is sent in the first round after Enable
       becomes TRUE, and then in each round where the values differ from those last written well
       (a failed write is tried again in the next round), so a change goes out within Interval.
   A round starts when Enable becomes TRUE and then every Interval; a round that takes longer than
   Interval is followed by the next at once. A job's place in the tables is kept when it fails.

   Per job: Ok (the last request succeeded), ErrorId (as FB_MODBUS_MASTER's: 1 the job, 2 no
   answer, 3 an exception, 4 broken answers), ExceptionCode and Failures (requests in a row that
   failed). Error is TRUE while the last request of a job failed. Asking is the job being asked
   (0 between requests); NewData is TRUE for one call at the end of each round; Rounds counts
   them. *)
FUNCTION_BLOCK FB_MODBUS_POLL
VAR_INPUT
    Enable : BOOL;
    Tcp : BOOL;
    Count : INT;
    Units : ARRAY[1..16] OF INT;
    Functions : ARRAY[1..16] OF INT;
    Addresses : ARRAY[1..16] OF DINT;
    Quantities : ARRAY[1..16] OF INT;
    Offsets : ARRAY[1..16] OF INT;
    Out : ARRAY[0..255] OF WORD;
    OutBits : ARRAY[0..255] OF BOOL;
    Interval : TIME := T#1s;
    Baud : DINT := 9600;
    Pause : TIME := T#0ms;
    Timeout : TIME := T#1s;
    Retries : INT := 2;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
END_VAR
VAR_OUTPUT
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
    In : ARRAY[0..511] OF WORD;
    InBits : ARRAY[0..511] OF BOOL;
    Error : BOOL;
    Asking : INT;
    NewData : BOOL;
    Rounds : UDINT;
    Ok : ARRAY[1..16] OF BOOL;
    ErrorId : ARRAY[1..16] OF INT;
    ExceptionCode : ARRAY[1..16] OF INT;
    Failures : ARRAY[1..16] OF UDINT;
END_VAR
VAR
    Bus : FB_MODBUS_MASTER;
    Wait : TON;
    EnableBefore : BOOL;
    Go : BOOL;
    Next : INT := 17;
    Current : INT;
    Total : INT;
    Fn : INT;
    Place : INT;
    Size : INT;
    Fits : BOOL;
    Due : BOOL;
    Written : ARRAY[0..255] OF WORD;
    WrittenBits : ARRAY[0..255] OF BOOL;
    WrittenOk : ARRAY[1..16] OF BOOL;
    Values : ARRAY[0..122] OF WORD;
    Coils : ARRAY[0..255] OF BOOL;
    i : INT;
    k : INT;
END_VAR

NewData := FALSE;
Total := LIMIT(0, Count, 16);
IF Enable AND NOT EnableBefore THEN
    (* a new start: every write is sent again, and a round begins *)
    FOR i := 1 TO 16 DO
        WrittenOk[i] := FALSE;
    END_FOR;
    Next := 1;
    Wait(IN := FALSE);
END_IF;
EnableBefore := Enable;

(* skip the writes that need not be sent; a job that does not fit is still taken, to report it *)
WHILE (Next <= Total) AND NOT Go DO
    Fn := Functions[Next];
    Place := Offsets[Next];
    Size := Quantities[Next];
    IF (Fn = 5) OR (Fn = 6) THEN
        Size := 1;
    END_IF;
    Fits := Place >= 0;
    IF Fits THEN
        IF (Fn >= 1) AND (Fn <= 4) THEN
            Fits := Place + Size <= 512;
        ELSE
            Fits := Place + Size <= 256;
        END_IF;
    END_IF;
    Due := TRUE;
    IF Fits AND WrittenOk[Next] AND ((Fn = 5) OR (Fn = 6) OR (Fn = 15) OR (Fn = 16)) THEN
        Due := FALSE;
        FOR k := 0 TO Size - 1 DO
            IF (Fn = 6) OR (Fn = 16) THEN
                IF Out[Place + k] <> Written[Place + k] THEN
                    Due := TRUE;
                END_IF;
            ELSIF OutBits[Place + k] <> WrittenBits[Place + k] THEN
                Due := TRUE;
            END_IF;
        END_FOR;
    END_IF;
    IF Due THEN
        EXIT;
    END_IF;
    Next := Next + 1;
    IF Next > Total THEN
        Rounds := Rounds + 1;
        NewData := TRUE;
    END_IF;
END_WHILE;

Current := LIMIT(1, Next, 16);
Fn := Functions[Current];
Place := Offsets[Current];
Size := Quantities[Current];
IF (Fn = 5) OR (Fn = 6) THEN
    Size := 1;
END_IF;
Fits := Place >= 0;
IF Fits THEN
    IF (Fn >= 1) AND (Fn <= 4) THEN
        Fits := Place + Size <= 512;
    ELSE
        Fits := Place + Size <= 256;
    END_IF;
END_IF;
IF Fits AND ((Fn = 6) OR (Fn = 16)) THEN
    FOR k := 0 TO MIN(Size, 123) - 1 DO
        Values[k] := Out[Place + k];
    END_FOR;
ELSIF Fits AND ((Fn = 5) OR (Fn = 15)) THEN
    FOR k := 0 TO MIN(Size, 256) - 1 DO
        Coils[k] := OutBits[Place + k];
    END_FOR;
END_IF;
Bus(Execute := Go AND Fits, Tcp := Tcp, Unit := Units[Current], FunctionCode := Fn,
    Address := Addresses[Current], Quantity := Size, Values := Values, Coils := Coils, Baud := Baud,
    Pause := Pause, Timeout := Timeout, Retries := Retries, RxData := RxData, RxCount := RxCount);
Send := Bus.Send;
TxData := Bus.TxData;
TxCount := Bus.TxCount;

(* the time since the round started; Go is FALSE for one call between two jobs, so the master
   sees a new rising edge *)
Wait(IN := Enable, PT := Interval);
IF Go AND (Bus.Done OR Bus.Error OR NOT Fits) THEN
    IF NOT Fits THEN
        ErrorId[Current] := 1;
        ExceptionCode[Current] := 0;
    ELSIF Bus.Done THEN
        ErrorId[Current] := 0;
        ExceptionCode[Current] := 0;
        IF (Fn = 3) OR (Fn = 4) THEN
            FOR k := 0 TO Size - 1 DO
                In[Place + k] := Bus.Registers[k];
            END_FOR;
        ELSIF (Fn = 1) OR (Fn = 2) THEN
            FOR k := 0 TO Size - 1 DO
                InBits[Place + k] := Bus.Bits[k];
            END_FOR;
        ELSIF (Fn = 6) OR (Fn = 16) THEN
            FOR k := 0 TO Size - 1 DO
                Written[Place + k] := Values[k];
            END_FOR;
            WrittenOk[Current] := TRUE;
        ELSE
            FOR k := 0 TO Size - 1 DO
                WrittenBits[Place + k] := Coils[k];
            END_FOR;
            WrittenOk[Current] := TRUE;
        END_IF;
    ELSE
        ErrorId[Current] := Bus.ErrorId;
        ExceptionCode[Current] := Bus.ExceptionCode;
    END_IF;
    Ok[Current] := ErrorId[Current] = 0;
    IF Ok[Current] THEN
        Failures[Current] := 0;
    ELSE
        Failures[Current] := Failures[Current] + 1;
    END_IF;
    Go := FALSE;
    Next := Next + 1;
    IF Next > Total THEN
        Rounds := Rounds + 1;
        NewData := TRUE;
    END_IF;
ELSIF NOT Enable THEN
    Next := 17;
    Asking := 0;
ELSIF Next > Total THEN
    Asking := 0;
    IF Wait.Q AND (Total > 0) THEN
        Next := 1;
        Wait(IN := FALSE);
    END_IF;
ELSIF NOT Go AND NOT Bus.Busy THEN
    Go := TRUE;
    Asking := Current;
END_IF;

Error := FALSE;
FOR i := 1 TO Total DO
    IF ErrorId[i] <> 0 THEN
        Error := TRUE;
    END_IF;
END_FOR;
END_FUNCTION_BLOCK
