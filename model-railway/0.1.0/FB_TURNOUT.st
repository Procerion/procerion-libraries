(* One turnout (or a signal, a light, an uncoupler: anything on an accessory decoder with two positions).
   With Enable TRUE it goes to Straight or the other way. Turnouts are switched one after the other, also
   when many change at once, so they do not take all the current. Pulse is how long the motor gets current.

   Address is the number on the handset. If another turnout moves, four numbers away, set TurnoutShift
   of FB_Z21 to 4. If it goes the wrong way, set Invert.

   Position tells what the station last ordered: 0 not known, 1 or 2. InPlace is TRUE when it is the one
   wanted and Settle has passed. A decoder with two wires cannot tell whether the blades really moved: with
   a contact on the turnout, give it to Contact (TRUE in the straight position) and set UseContact. *)
FUNCTION_BLOCK FB_TURNOUT
VAR_IN_OUT
    Station : FB_Z21;
END_VAR
VAR_INPUT
    Enable : BOOL := TRUE;
    Address : INT := 1;
    Straight : BOOL := TRUE;
    Invert : BOOL;
    Pulse : TIME := T#200ms;
    Settle : TIME := T#1s;
    UseContact : BOOL;
    Contact : BOOL;
END_VAR
VAR_OUTPUT
    Position : INT;
    IsStraight : BOOL;
    InPlace : BOOL;
    Failed : BOOL;                  (* not in place after three tries *)
END_VAR
VAR
    Now : TIME;
    AskAt : TIME;
    PulseEnd : TIME;
    PlaceAt : TIME;
    TryAt : TIME;
    Pulsing : INT;                  (* the output that is on, or 0 *)
    Want : INT;
    WantBefore : INT;
    Tries : INT;
    Number : INT;
    There : BOOL;
    I : INT;
END_VAR

Now := TIME();
Number := Address - 1 + Station.TurnoutShift;
FOR I := 1 TO Station.PointCount DO
    IF Station.PointAddress[I] = Number THEN
        Position := SEL(Station.PointState[I] = 3, Station.PointState[I], 0);
    END_IF;
END_FOR;
Want := SEL(Straight XOR Invert, 1, 2);
IF Want <> WantBefore THEN
    WantBefore := Want;
    Tries := 0;
    TryAt := Now;
    PlaceAt := Now + Settle;
    InPlace := FALSE;
END_IF;
IF NOT Station.Online THEN
    Position := 0;
    InPlace := FALSE;
    Pulsing := 0;
    AskAt := Now;
    RETURN;
END_IF;
IF Position = 0 AND Now >= AskAt THEN
    Station.Put(16#40, 3, 16#43, INT_TO_BYTE(Number / 256), INT_TO_BYTE(Number MOD 256), 0, 0);
    AskAt := Now + T#5s;
END_IF;

There := Position = Want;
IF UseContact THEN
    There := There AND Contact = Straight;
END_IF;
IsStraight := Position <> 0 AND (Position = 2) <> Invert;
IF Pulsing <> 0 THEN
    (* The current off again, before anything else. *)
    IF Now >= PulseEnd THEN
        IF Station.Put(16#40, 4, 16#53, INT_TO_BYTE(Number / 256), INT_TO_BYTE(Number MOD 256), INT_TO_BYTE(159 + Pulsing), 0) THEN
            Pulsing := 0;
        END_IF;
    END_IF;
ELSIF Enable AND Station.TrackPower AND NOT There AND Now >= TryAt AND Now >= Station.NextPoint THEN
    IF Station.Put(16#40, 4, 16#53, INT_TO_BYTE(Number / 256), INT_TO_BYTE(Number MOD 256), INT_TO_BYTE(167 + Want), 0) THEN
        Station.NextPoint := Now + T#100ms;
        Pulsing := Want;
        PulseEnd := Now + Pulse;
        TryAt := Now + T#3s;
        PlaceAt := Now + Settle;
        Tries := MIN(Tries + 1, 100);
    END_IF;
END_IF;
IF There THEN
    Failed := FALSE;
    InPlace := Pulsing = 0 AND Now >= PlaceAt;
ELSE
    InPlace := FALSE;
    Failed := Tries >= 3;
    PlaceAt := MAX(PlaceAt, Now + T#200ms);
END_IF;
END_FUNCTION_BLOCK
