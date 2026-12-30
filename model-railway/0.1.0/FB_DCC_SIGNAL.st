(* A signal on a decoder that takes one number for the whole picture (DCC extended accessory, for example
   the Z21 signal decoder 10837). What each number shows is in the decoder's manual; 0 is stop. Needs a
   station that knows the command (Z21 firmware 1.40). A signal with two pictures on an ordinary decoder is
   an FB_TURNOUT, and a signal with lamps on the PLC's own outputs needs no block at all. *)
FUNCTION_BLOCK FB_DCC_SIGNAL
VAR_IN_OUT
    Station : FB_Z21;
END_VAR
VAR_INPUT
    Enable : BOOL := TRUE;
    Address : INT := 1;
    Aspect : BYTE;
END_VAR
VAR_OUTPUT
    Sent : BOOL;                    (* the station has been told of this picture *)
END_VAR
VAR
    Now : TIME;
    SendAt : TIME;
    Times : INT;
    Before : BYTE;
    Raw : INT;
END_VAR

Now := TIME();
IF NOT Station.Online OR NOT Enable OR Aspect <> Before THEN
    Before := Aspect;
    Times := 0;
    Sent := FALSE;
    SendAt := Now;
END_IF;
(* Twice, in case one is lost on the way, and then once a minute. *)
IF Station.Online AND Enable AND Station.TrackPower AND Now >= SendAt THEN
    Raw := Address + 3;
    IF Station.Put(16#40, 5, 16#54, INT_TO_BYTE(Raw / 256), INT_TO_BYTE(Raw MOD 256), Aspect, 0) THEN
        Sent := TRUE;
        Times := MIN(Times + 1, 2);
        SendAt := Now + SEL(Times >= 2, T#500ms, T#60s);
    END_IF;
END_IF;
END_FUNCTION_BLOCK
