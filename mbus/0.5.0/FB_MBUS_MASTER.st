(* Procerion M-Bus 0.5.0 / MIT
   An M-Bus master (EN 13757-2/-3) on a serial line through a level converter (for example
   Relay PW20), usually 2400 baud, 8 data bits, even parity, 1 stop bit. It does not own
   the line: give it the bytes that arrived since the last call (RxData/RxCount), and pass Send,
   TxData and TxCount on to the port, for example
     Port(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2,
          Send := Bus.Send, TxData := Bus.TxData, TxCount := Bus.TxCount);
     Bus(Execute := Read, Address := 5, RxData := Port.RxData, RxCount := Port.RxCount);
     Meter(Execute := Bus.TelegramReady, First := Bus.First, CI := Bus.CI, Data := Bus.Data,
           Length := Bus.Length);
   With a serial module (FB_SERIAL_4 and others from wago-serial), clear its receive buffer the
   call after the bytes are taken (RxClear := Port.RxCount > 0), so each call gives new bytes.

   A rising edge on Execute starts a request; Busy is TRUE until Done or Error.
     Mode 0  read the meter: SND_NKE (an answer is not required), then REQ_UD2 until the meter has
             no more telegrams (at most MaxTelegrams); each answer is given as a telegram
             (TelegramReady for one call, First for the first one, CI, Data[0..Length-1]).
     Mode 1  ping: SND_NKE, Done when the meter acknowledges (with Secondary: the selection).
     Mode 2  give the meter at Address the primary address NewAddress.
     Mode 3  send user data (SND_UD) with UserCI and UserData[0..UserLength-1] (at most 245
             bytes), Done when the meter acknowledges; for example a configuration telegram
             from FB_MBUS_ANDI_SETUP. With Secondary the meter is selected first.
   Address: the primary address 0..250, or 254 to reach the only meter on the line whatever its
   address. Secondary TRUE selects the meter by its secondary address instead (address 253):
   SecondaryId is the identification number written as hex, 16#12345678 for 12345678, with F for
   any digit; SecondaryManufacturer, SecondaryVersion and SecondaryMedium are 16#FFFF/16#FF for
   any.

   Timeout is the wait for an answer, from the request or from the last byte received; a request
   without an answer is sent again Retries times. Pause is the silence before each request.
   ErrorId: 1 the inputs, 2 no answer, 4 no meter has the secondary address, 5 bytes came but no
   valid answer: on a line with several meters, two or more answered at once (a collision, as
   when several meters match a secondary address with wildcards), otherwise noise or a meter at
   another speed. Incomplete is TRUE when the meter had more telegrams than MaxTelegrams. *)
FUNCTION_BLOCK FB_MBUS_MASTER
VAR_INPUT
    Execute : BOOL;
    Mode : INT := 0;
    Address : INT := 0;
    NewAddress : INT := 0;
    Secondary : BOOL;
    SecondaryId : DWORD := 16#FFFFFFFF;
    SecondaryManufacturer : WORD := 16#FFFF;
    SecondaryVersion : BYTE := 16#FF;
    SecondaryMedium : BYTE := 16#FF;
    Timeout : TIME := T#1s;
    Pause : TIME := T#50ms;
    Retries : INT := 2;
    MaxTelegrams : INT := 8;
    UserCI : BYTE := 16#51;
    UserData : ARRAY[0..255] OF BYTE;
    UserLength : INT;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
END_VAR
VAR_OUTPUT
    Busy : BOOL;
    Done : BOOL;
    Error : BOOL;
    ErrorId : INT;
    Incomplete : BOOL;
    TelegramReady : BOOL;
    First : BOOL;
    CI : BYTE;
    Data : ARRAY[0..255] OF BYTE;
    Length : INT;
    Answered : INT;
    Telegrams : INT;
    ChecksumErrors : UDINT;
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
END_VAR
VAR
    Link : FB_MBUS_FRAME;
    Check : FB_MBUS_DECODE;
    Waiting : TON;
    Silence : TON;
    ExecuteBefore : BOOL;
    Step : INT;
    Phase : INT;
    Tries : INT;
    Fcb : BOOL;
    Target : BYTE;
    Sum : INT;
    Accepted : BOOL;
    Heard : BOOL;
    i : INT;
END_VAR

Send := FALSE;
Done := FALSE;
TelegramReady := FALSE;
Link(Data := RxData, Count := RxCount, Reset := FALSE);
ChecksumErrors := Link.ChecksumErrors;

IF Step = 0 THEN
    IF Execute AND NOT ExecuteBefore THEN
        Busy := TRUE;
        Error := FALSE;
        ErrorId := 0;
        Incomplete := FALSE;
        Telegrams := 0;
        Tries := 0;
        Phase := 0;
        Heard := FALSE;
        Fcb := TRUE;
        Silence(IN := FALSE);
        IF Address = 254 THEN
            Target := 16#FE;
        ELSE
            Target := INT_TO_BYTE(Address);
        END_IF;
        IF (Mode < 0) OR (Mode > 3) OR (MaxTelegrams < 1) OR (Retries < 0)
            OR (NOT Secondary AND ((Address < 0) OR (Address > 250) AND (Address <> 254)))
            OR ((Mode = 2) AND (Secondary OR (NewAddress < 0) OR (NewAddress > 250)))
            OR ((Mode = 3) AND ((UserLength < 0) OR (UserLength > 245))) THEN
            Busy := FALSE;
            Error := TRUE;
            ErrorId := 1;
        ELSIF Mode = 2 THEN
            Step := 40;
        ELSIF Secondary THEN
            Target := 16#FD;
            Step := 11;
        ELSIF Mode = 3 THEN
            Step := 50;
        ELSE
            Step := 10;
        END_IF;
    END_IF;
ELSIF Phase = 0 THEN
    (* the silence before a request, then the request *)
    Silence(IN := TRUE, PT := Pause);
    IF Silence.Q THEN
        Silence(IN := FALSE);
        IF (Step = 10) OR (Step = 11) THEN
            (* SND_NKE *)
            TxData[0] := 16#10;
            TxData[1] := 16#40;
            TxData[2] := Target;
            TxData[3] := INT_TO_BYTE((16#40 + BYTE_TO_INT(Target)) MOD 256);
            TxData[4] := 16#16;
            TxCount := 5;
        ELSIF Step = 20 THEN
            (* REQ_UD2 with the frame count bit *)
            TxData[0] := 16#10;
            IF Fcb THEN
                TxData[1] := 16#7B;
            ELSE
                TxData[1] := 16#5B;
            END_IF;
            TxData[2] := Target;
            TxData[3] := INT_TO_BYTE((BYTE_TO_INT(TxData[1]) + BYTE_TO_INT(Target)) MOD 256);
            TxData[4] := 16#16;
            TxCount := 5;
        ELSIF Step = 12 THEN
            (* SND_UD with CI 52: select by secondary address *)
            TxData[0] := 16#68;
            TxData[1] := 16#0B;
            TxData[2] := 16#0B;
            TxData[3] := 16#68;
            TxData[4] := 16#53;
            TxData[5] := 16#FD;
            TxData[6] := 16#52;
            TxData[7] := DWORD_TO_BYTE(SecondaryId AND 16#FF);
            TxData[8] := DWORD_TO_BYTE(SHR(SecondaryId, 8) AND 16#FF);
            TxData[9] := DWORD_TO_BYTE(SHR(SecondaryId, 16) AND 16#FF);
            TxData[10] := DWORD_TO_BYTE(SHR(SecondaryId, 24) AND 16#FF);
            TxData[11] := WORD_TO_BYTE(SecondaryManufacturer AND 16#FF);
            TxData[12] := WORD_TO_BYTE(SHR(SecondaryManufacturer, 8) AND 16#FF);
            TxData[13] := SecondaryVersion;
            TxData[14] := SecondaryMedium;
            TxCount := 17;
        ELSIF Step = 50 THEN
            (* SND_UD with the caller's CI and data *)
            TxData[0] := 16#68;
            TxData[1] := INT_TO_BYTE(UserLength + 3);
            TxData[2] := TxData[1];
            TxData[3] := 16#68;
            TxData[4] := 16#53;
            TxData[5] := Target;
            TxData[6] := UserCI;
            FOR i := 0 TO UserLength - 1 DO
                TxData[7 + i] := UserData[i];
            END_FOR;
            TxCount := UserLength + 9;
        ELSE
            (* Step 40, SND_UD with CI 51: write the primary address (DIF 01, VIF 7A) *)
            TxData[0] := 16#68;
            TxData[1] := 16#06;
            TxData[2] := 16#06;
            TxData[3] := 16#68;
            TxData[4] := 16#53;
            TxData[5] := Target;
            TxData[6] := 16#51;
            TxData[7] := 16#01;
            TxData[8] := 16#7A;
            TxData[9] := INT_TO_BYTE(NewAddress);
            TxCount := 12;
        END_IF;
        IF TxData[0] = 16#68 THEN
            Sum := 0;
            FOR i := 4 TO TxCount - 3 DO
                Sum := (Sum + BYTE_TO_INT(TxData[i])) MOD 256;
            END_FOR;
            TxData[TxCount - 2] := INT_TO_BYTE(Sum);
            TxData[TxCount - 1] := 16#16;
        END_IF;
        Send := TRUE;
        Link(Count := 0, Reset := TRUE);
        Waiting(IN := FALSE);
        Phase := 1;
    END_IF;
ELSE
    (* waiting for the answer; each byte received starts the wait again *)
    IF RxCount > 0 THEN
        Waiting(IN := FALSE);
        Heard := TRUE;
    END_IF;
    Waiting(IN := TRUE, PT := Timeout);
    Accepted := FALSE;
    IF Link.FrameReady THEN
        IF Step = 20 THEN
            Accepted := (Link.Kind = 3) AND ((Link.C AND 16#CF) = 16#08)
                AND ((Target = 16#FD) OR (Target = 16#FE) OR (Link.A = Target));
        ELSE
            Accepted := Link.Kind = 1;
        END_IF;
    END_IF;
    IF Accepted THEN
        Tries := 0;
        Phase := 0;
        Heard := FALSE;
        Silence(IN := FALSE);
        IF Step = 20 THEN
            CI := Link.CI;
            Length := Link.DataLength;
            Data := Link.FrameData;
            Answered := BYTE_TO_INT(Link.A);
            Check(Execute := TRUE, First := Telegrams = 0, CI := Link.CI, Data := Link.FrameData,
                  Length := Link.DataLength);
            First := Telegrams = 0;
            Telegrams := Telegrams + 1;
            TelegramReady := TRUE;
            IF Check.More AND (Telegrams < MaxTelegrams) THEN
                Fcb := NOT Fcb;
            ELSE
                Incomplete := Check.More;
                Step := 0;
                Busy := FALSE;
                Done := TRUE;
            END_IF;
        ELSIF Step = 10 THEN
            IF Mode = 1 THEN
                Step := 0;
                Busy := FALSE;
                Done := TRUE;
            ELSE
                Step := 20;
            END_IF;
        ELSIF Step = 11 THEN
            Step := 12;
        ELSIF Step = 12 THEN
            IF Mode = 1 THEN
                Step := 0;
                Busy := FALSE;
                Done := TRUE;
            ELSIF Mode = 3 THEN
                Step := 50;
            ELSE
                Step := 20;
            END_IF;
        ELSE
            Step := 0;
            Busy := FALSE;
            Done := TRUE;
        END_IF;
    ELSIF Waiting.Q THEN
        Waiting(IN := FALSE);
        Phase := 0;
        IF ((Step = 10) AND (Mode = 0)) OR (Step = 11) THEN
            (* a meter need not acknowledge SND_NKE *)
            Tries := 0;
            Heard := FALSE;
            IF Step = 10 THEN
                Step := 20;
            ELSE
                Step := 12;
            END_IF;
        ELSIF Tries < Retries THEN
            Tries := Tries + 1;
        ELSE
            IF Heard THEN
                ErrorId := 5;
            ELSIF Step = 12 THEN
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
