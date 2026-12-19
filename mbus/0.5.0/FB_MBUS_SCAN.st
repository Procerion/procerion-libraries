(* Procerion M-Bus 0.5.0 / MIT
   Finds the meters on an M-Bus line, to fill in the list for FB_MBUS_METERS. It uses
   FB_MBUS_MASTER and FB_MBUS_DECODE inside; like them it does not own the line: give it the
   bytes received and pass Send, TxData and TxCount on to the port.
     Port(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2,
          Send := Scan.Send, TxData := Scan.TxData, TxCount := Scan.TxCount);
     Scan(Execute := Search, Secondary := TRUE, RxData := Port.RxData, RxCount := Port.RxCount);

   A rising edge on Execute starts a search; Busy is TRUE until Done or Error.
   Secondary FALSE: the primary addresses FirstAddress..LastAddress (0..250) are pinged (SND_NKE) one after the
     other, and each one that answers is read once (REQ_UD2) for its identification.
   Secondary TRUE: the meters are found by their secondary address, as libmbus does: a selection
     with every digit of the identification number as a wildcard (F), then, when several meters
     answer at once (a collision), the first digit fixed to 0..9 with the rest as wildcards, and
     so on, one digit deeper under each value where meters collide. A selected meter that answers
     alone is read once. Primary addresses do not matter, so this finds meters that share an
     address or have none (0). It takes a while: an unused value costs a Timeout or two, so keep
     Timeout short (T#300ms is plenty at 2400 baud) and Retries at 0.

   Per meter found (at most 32, in the order found): Address (the primary address it answered
   with), Id (the identification number as a number), SecondaryId (the same written as hex, for
   FB_MBUS_METERS' SecondaryIds), Manufacturer (three letters), Version and Medium.
   Found is the number of meters; Collisions counts the places where meters could not be told
   apart (two meters answering at one primary address, or two with the same identification
   number); Probes counts the requests and Progress is the address or the identification
   pattern being tried. More is TRUE when there were more than 32 meters.
   ErrorId: 1 the inputs (FirstAddress/LastAddress outside 0..250, or FirstAddress > LastAddress). *)
FUNCTION_BLOCK FB_MBUS_SCAN
VAR_INPUT
    Execute : BOOL;
    Secondary : BOOL;
    FirstAddress : INT := 0;
    LastAddress : INT := 250;
    Timeout : TIME := T#300ms;
    Pause : TIME := T#50ms;
    Retries : INT := 0;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
END_VAR
VAR_OUTPUT
    Busy : BOOL;
    Done : BOOL;
    Error : BOOL;
    ErrorId : INT;
    Found : INT;
    More : BOOL;
    Collisions : INT;
    Probes : UDINT;
    Progress : DWORD;
    Address : ARRAY[1..32] OF INT;
    Id : ARRAY[1..32] OF UDINT;
    SecondaryId : ARRAY[1..32] OF DWORD;
    Manufacturer : ARRAY[1..32] OF STRING(3);
    Version : ARRAY[1..32] OF BYTE;
    Medium : ARRAY[1..32] OF BYTE;
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
END_VAR
VAR
    Bus : FB_MBUS_MASTER;
    Meter : FB_MBUS_DECODE;
    ExecuteBefore : BOOL;
    Go : BOOL;
    Running : BOOL;
    Reading : BOOL;
    Current : INT;
    Level : INT;
    Digit : ARRAY[0..7] OF INT;
    Pattern : DWORD;
    Value : UDINT;
    Keep : BOOL;
    Advance : BOOL;
    Backing : BOOL;
    Mode : INT;
    k : INT;
END_VAR

Done := FALSE;
IF Execute AND NOT ExecuteBefore AND NOT Busy THEN
    Error := FALSE;
    ErrorId := 0;
    Found := 0;
    More := FALSE;
    Collisions := 0;
    Probes := 0;
    Go := FALSE;
    Reading := FALSE;
    IF NOT Secondary AND ((FirstAddress < 0) OR (LastAddress > 250) OR (FirstAddress > LastAddress)) THEN
        Error := TRUE;
        ErrorId := 1;
    ELSE
        Busy := TRUE;
        Running := TRUE;
        Current := FirstAddress;
        Level := -1;
    END_IF;
END_IF;
ExecuteBefore := Execute;

(* the pattern for the secondary search: Digit[0..Level] fixed from the left, the rest F *)
Value := 0;
FOR k := 0 TO 7 DO
    IF k <= Level THEN
        Value := Value * 16 + INT_TO_UDINT(Digit[k]);
    ELSE
        Value := Value * 16 + 15;
    END_IF;
END_FOR;
Pattern := UDINT_TO_DWORD(Value);

IF Secondary THEN
    Mode := 0;
    Progress := Pattern;
ELSE
    Progress := INT_TO_DWORD(Current);
    IF Reading THEN
        Mode := 0;
    ELSE
        Mode := 1;
    END_IF;
END_IF;
Bus(Execute := Go, Mode := Mode, Address := Current, Secondary := Secondary, SecondaryId := Pattern,
    Timeout := Timeout, Pause := Pause, Retries := Retries, MaxTelegrams := 1,
    RxData := RxData, RxCount := RxCount);
Send := Bus.Send;
TxData := Bus.TxData;
TxCount := Bus.TxCount;
Meter(Execute := Bus.TelegramReady, First := Bus.First, CI := Bus.CI, Data := Bus.Data, Length := Bus.Length);

IF Running AND Go AND (Bus.Done OR Bus.Error) THEN
    Go := FALSE;
    Probes := Probes + 1;
    Keep := FALSE;
    IF NOT Secondary THEN
        IF NOT Reading THEN
            IF Bus.Done THEN
                Reading := TRUE;
            ELSIF Bus.ErrorId = 5 THEN
                Collisions := Collisions + 1;
            END_IF;
        ELSE
            Reading := FALSE;
            IF Bus.Done THEN
                Keep := TRUE;
            ELSIF Bus.ErrorId = 5 THEN
                Collisions := Collisions + 1;
            END_IF;
        END_IF;
        IF NOT Reading THEN
            IF Current >= LastAddress THEN
                Running := FALSE;
            ELSE
                Current := Current + 1;
            END_IF;
        END_IF;
    ELSE
        Advance := TRUE;
        IF Bus.Done THEN
            (* one meter answered alone *)
            Keep := TRUE;
        ELSIF Bus.ErrorId = 5 THEN
            (* several meters answered: one digit deeper, or two meters with the same number *)
            IF Level < 7 THEN
                Level := Level + 1;
                Digit[Level] := 0;
                Advance := FALSE;
            ELSE
                Collisions := Collisions + 1;
            END_IF;
        END_IF;
        IF Advance THEN
            (* the next value at this level, or back up when all ten are done;
            (STruC++ evaluates both sides of AND, so Digit is never indexed with -1 *)
            Backing := TRUE;
            WHILE Backing DO
                IF Level < 0 THEN
                    Running := FALSE;
                    Backing := FALSE;
                ELSE
                    Digit[Level] := Digit[Level] + 1;
                    IF Digit[Level] > 9 THEN
                        Level := Level - 1;
                    ELSE
                        Backing := FALSE;
                    END_IF;
                END_IF;
            END_WHILE;
        END_IF;
    END_IF;
    IF Keep AND (Bus.CI = 16#72) THEN
        IF Found < 32 THEN
            Found := Found + 1;
            Value := 0;
            FOR k := 3 TO 0 BY -1 DO
                Value := Value * 256 + BYTE_TO_UDINT(Bus.Data[k]);
            END_FOR;
            Address[Found] := Bus.Answered;
            Id[Found] := Meter.Id;
            SecondaryId[Found] := UDINT_TO_DWORD(Value);
            Manufacturer[Found] := Meter.Manufacturer;
            Version[Found] := Meter.Version;
            Medium[Found] := Meter.Medium;
        ELSE
            More := TRUE;
        END_IF;
    END_IF;
    IF NOT Running THEN
        Busy := FALSE;
        Done := TRUE;
    END_IF;
ELSIF Running AND NOT Go AND NOT Bus.Busy THEN
    Go := TRUE;
END_IF;
END_FUNCTION_BLOCK
