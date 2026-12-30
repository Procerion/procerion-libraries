(* Tells whether a train stands on a piece of track. R-Bus: Module 1 to 20 and Input 1 to 8 as on the
   module; stations by others give S88 and other modules the same way. LocoNet: Module 0, and Address the
   number the detector has for that input.

   Dirt and gaps between the wheels make the signal flicker: Occupied turns TRUE at once, and FALSE when the
   track has been free for OffDelay. *)
FUNCTION_BLOCK FB_FEEDBACK
VAR_IN_OUT
    Station : FB_Z21;
END_VAR
VAR_INPUT
    Module : INT := 1;
    Input : INT := 1;
    Address : INT;
    OffDelay : TIME := T#1s;
END_VAR
VAR_OUTPUT
    Occupied : BOOL;
    Raw : BOOL;
END_VAR
VAR
    FreeAt : TIME;
    Weight : INT;
    I : INT;
END_VAR

IF Module >= 1 AND Module <= 20 AND Input >= 1 AND Input <= 8 THEN
    Weight := 1;
    FOR I := 2 TO Input DO
        Weight := Weight * 2;
    END_FOR;
    IF Module >= 1 AND Module <= 20 THEN
        Raw := (BYTE_TO_INT(Station.Feedback[LIMIT(0, Module - 1, 19)]) / Weight) MOD 2 = 1;
    END_IF;
ELSIF Module = 0 THEN
    FOR I := 1 TO Station.ZoneCount DO
        IF Station.ZoneAddress[I] = Address THEN
            Raw := Station.ZoneTaken[I];
        END_IF;
    END_FOR;
END_IF;
(* Without contact with the station nothing is known: keep the last. *)
IF Raw OR NOT Station.Online THEN
    FreeAt := TIME() + OffDelay;
    Occupied := Occupied OR Raw;
ELSIF TIME() >= FreeAt THEN
    Occupied := FALSE;
END_IF;
END_FUNCTION_BLOCK
