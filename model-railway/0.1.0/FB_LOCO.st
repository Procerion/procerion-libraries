(* One locomotive, by the address its decoder has (3 is usual for a new one).

   With Enable TRUE the program drives: Speed is 0 to 100 % of what the decoder allows, and Ramp how fast
   it may change (0 = at once). To turn round, it slows down to zero first. Functions has one bit for each
   function: bit 0 is F0, usually the light, bit 1 is F1 and so on to F28; what they do is up to the
   decoder. EmergencyStop stops this one without a ramp.
   With Enable FALSE a handset or an app drives, and the outputs show what it does. When Enable turns TRUE
   again, the program goes on from the speed the train has.

   Steps is 128 for a decoder of today, 28 or 14 for an old one. *)
FUNCTION_BLOCK FB_LOCO
VAR_IN_OUT
    Station : FB_Z21;
END_VAR
VAR_INPUT
    Enable : BOOL;
    Address : INT := 3;
    Speed : REAL;                   (* [%] *)
    Forward : BOOL := TRUE;
    Functions : DWORD;
    EmergencyStop : BOOL;
    Ramp : REAL := 20.0;            (* [% each second] *)
    Steps : INT := 128;
END_VAR
VAR_OUTPUT
    Known : BOOL;                   (* the station has told about it *)
    ActualSpeed : REAL;             (* what the station sends to it [%] *)
    ActualForward : BOOL;
    ActualFunctions : DWORD;
    Moving : BOOL;
    Busy : BOOL;                    (* another handset has it *)
END_VAR
VAR
    Now : TIME;
    Last : TIME;
    AskAt : TIME;
    SentAt : TIME;
    FunctionAt : TIME;
    Out : REAL;
    Ahead : BOOL := TRUE;
    Target : REAL;
    Change : REAL;
    Most : INT;
    Raw : INT;
    SentRaw : INT := -1;
    ActualRaw : INT;
    Before : DWORD;
    Pending : DWORD;
    Tried : DWORD;
    One : DWORD;
    Took : BOOL;
    Slot : INT;
    I : INT;
END_VAR

Now := TIME();
Change := MIN(1.0, LINT_TO_REAL(TIME_TO_LINT(Now - Last)) / 1000.0) * Ramp;
Last := Now;
IF Steps = 14 THEN
    Most := 14;
ELSIF Steps = 28 THEN
    Most := 28;
ELSE
    Most := 126;
END_IF;

FOR I := 1 TO Station.LocoCount DO
    IF Station.LocoAddress[I] = Address THEN
        Known := TRUE;
        Busy := Station.LocoBusy[I];
        ActualRaw := Station.LocoSpeed[I];
        ActualForward := ActualRaw >= 128;
        ActualFunctions := Station.LocoFunctions[I];
        Raw := ActualRaw MOD 128;
        IF Station.LocoSteps[I] = 28 THEN
            (* The fifth bit is the lowest: 2, 18, 3, 19 ... are the steps 1, 2, 3, 4 ... *)
            Raw := (Raw MOD 16) * 2 + Raw / 16 - 3;
            ActualSpeed := LIMIT(0.0, INT_TO_REAL(Raw) / 0.28, 100.0);
        ELSIF Station.LocoSteps[I] = 14 THEN
            ActualSpeed := LIMIT(0.0, INT_TO_REAL(Raw - 1) / 0.14, 100.0);
        ELSE
            ActualSpeed := LIMIT(0.0, INT_TO_REAL(Raw - 1) / 1.26, 100.0);
        END_IF;
        Moving := ActualSpeed > 0.0;
    END_IF;
END_FOR;
IF NOT Station.Online THEN
    Known := FALSE;
    Took := FALSE;
    SentRaw := -1;
    AskAt := Now;
    RETURN;
END_IF;
(* Asking also makes the station tell of every change; it remembers the last 16 that were asked for. *)
IF Now >= AskAt THEN
    IF Station.PutLoco(16#E3, 16#F0, Address, 0, 4) THEN
        AskAt := Now + SEL(Known, T#1s, T#10s);
    END_IF;
END_IF;

IF NOT Enable OR NOT Known THEN
    Out := ActualSpeed;
    Ahead := ActualForward;
    Took := FALSE;
    SentRaw := -1;
    RETURN;
END_IF;
IF NOT Took THEN
    Took := TRUE;
    Before := Functions;
    Pending := (Functions XOR ActualFunctions) AND DWORD#16#1FFFFFFF;
    Tried := 0;
END_IF;

(* The speed. Without power in the rails it goes to zero, so no train rushes off when it comes back. *)
Target := LIMIT(0.0, Speed, 100.0);
IF Forward <> Ahead THEN
    (* Only when the station has been told of the stop. *)
    IF Out <= 0.0 AND SentRaw MOD 128 <= 1 THEN
        Ahead := Forward;
    ELSE
        Target := 0.0;
    END_IF;
END_IF;
IF EmergencyStop OR NOT Station.TrackPower OR Station.Stopped THEN
    Out := 0.0;
ELSIF Ramp <= 0.0 THEN
    Out := Target;
ELSE
    Out := LIMIT(Out - Change, Target, Out + Change);
END_IF;
I := REAL_TO_INT(Out * INT_TO_REAL(Most) / 100.0);
IF I <= 0 THEN
    Raw := SEL(EmergencyStop, 0, 1);
ELSIF Most = 28 THEN
    Raw := (I + 3) / 2 + 16 * ((I + 3) MOD 2);
ELSE
    Raw := I + 1;
END_IF;
IF Ahead THEN
    Raw := Raw + 128;
END_IF;
(* When it is new, and again when the station says something else a second later. *)
IF Raw <> SentRaw AND Now - SentAt >= T#100ms OR Raw <> ActualRaw AND Now - SentAt >= T#1s THEN
    Slot := SEL(Most = 14, SEL(Most = 28, 19, 18), 16);
    IF Station.PutLoco(16#E4, INT_TO_BYTE(Slot), Address, INT_TO_BYTE(Raw), 5) THEN
        SentRaw := Raw;
        SentAt := Now;
    END_IF;
END_IF;

(* The functions: those that changed, one at a time, until the station says they are so. *)
Pending := (Pending OR (Functions XOR Before)) AND DWORD#16#1FFFFFFF;
Before := Functions;
Pending := Pending AND (Functions XOR ActualFunctions);
IF Pending = 0 THEN
    Tried := 0;
ELSIF (Pending AND NOT Tried) = 0 THEN
    IF Now - FunctionAt >= T#500ms THEN
        Tried := 0;
    END_IF;
ELSIF Now - FunctionAt >= T#40ms THEN
    One := 1;
    FOR I := 0 TO 28 DO
        IF (Pending AND NOT Tried AND One) <> 0 THEN
            IF Station.PutLoco(16#E4, 16#F8, Address, INT_TO_BYTE(I + SEL((Functions AND One) <> 0, 0, 64)), 5) THEN
                Tried := Tried OR One;
                FunctionAt := Now;
            END_IF;
            EXIT;
        END_IF;
        One := SHL(One, 1);
    END_FOR;
END_IF;
END_FUNCTION_BLOCK
