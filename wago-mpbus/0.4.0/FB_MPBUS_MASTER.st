(* Procerion WAGO MP-Bus 0.4.0 / MIT
   Master for one MP-Bus module 750-643: owns the module (Inputs/Outputs, or the module as port
   in FBD) and runs the jobs of the device blocks one at a time through FB_MPBUS. Use exactly one
   master per module; device blocks (FB_MPBUS_VAV, FB_MPBUS_CAV, FB_MPBUS_DAMPER,
   FB_MPBUS_COMMAND) take the master on their Master port.

   Every MP address 1..8 has one job slot, so one device block per address. A device block puts
   a command field in its slot (start byte, command, up to six parameter bytes) and sets the
   slot pending; the master sends it as a request/response telegram (message code 5, COM_T2) and
   gives back the reply R[0..9] with a result. The first value word of a reply is R[2], R[3]
   (high byte first). Pending slots are served in turn, starting after the last one served.
   A job can instead carry another message code (JobCode, 0 = 5) with up to ten bytes and its
   own timeout (JobTimeout, 0 = Timeout): FB_MPBUS_ADDRESS sends function macros (code 6) this
   way. Both are reset to 0 when the job ends.

   Result per job: 0 ok, 2 timeout (Timeout), 3 the module reported an error (number in the
   error code), 4 the master is off, 7 the MP device reported an error (number in the error
   code: reply byte R[1] bit 7 set, number in R[2]; checked for COM_T2 replies only).

   The job slots are internal variables that the device blocks read and write through their
   Master port; they are not inputs or outputs of the master. Written from the module's process
   image description and an MP-Bus command field reference; statically checked, not
   yet verified with a real actuator. *)
FUNCTION_BLOCK FB_MPBUS_MASTER
VAR_IN_OUT
    Inputs : ARRAY[0..7] OF BYTE;
    Outputs : ARRAY[0..7] OF BYTE;
END_VAR
VAR_INPUT
    Enable : BOOL := FALSE;
    Timeout : TIME := T#4s;
    CycleTime : TIME := T#10ms;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    Busy : BOOL := FALSE;
    ActiveAddress : INT := 0;
    Jobs : DINT := 0;
    JobErrors : DINT := 0;
    LastError : INT := 0;
    SupplyMissing : BOOL := FALSE;
    ExternalMaster : BOOL := FALSE;
    ModuleError : BOOL := FALSE;
END_VAR
VAR
    JobPending : ARRAY[1..8] OF BOOL;
    JobField : ARRAY[1..8, 0..9] OF BYTE;
    JobCode : ARRAY[1..8] OF INT;
    JobTimeout : ARRAY[1..8] OF TIME;
    JobCount : ARRAY[1..8] OF INT;
    JobError : ARRAY[1..8] OF INT;
    JobErrorCode : ARRAY[1..8] OF INT;
    JobReply : ARRAY[1..8, 0..9] OF BYTE;
    Mp : FB_MPBUS;
    Request : ARRAY[0..9] OF BYTE;
    Go : BOOL := FALSE;
    Waiting : BOOL := FALSE;
    Current : INT := 0;
    ActiveCode : INT := 5;
    ActiveTimeout : TIME := T#4s;
    Last : INT := 0;
    Finish : BOOL;
    Result : INT;
    Code : INT;
    i : INT;
    k : INT;
END_VAR

(* Between jobs (INIT included) the master's own Timeout applies. *)
IF Current = 0 THEN
    ActiveCode := 5;
    ActiveTimeout := Timeout;
END_IF;
Mp(Inputs := Inputs, Outputs := Outputs, Enable := Enable, Execute := Go, MsgCode := ActiveCode,
    TxData := Request, Timeout := ActiveTimeout, CycleTime := CycleTime);
Ready := Mp.Ready;
SupplyMissing := Mp.SupplyMissing;
ExternalMaster := Mp.ExternalMaster;
ModuleError := Mp.ModuleError;

(* The outcome of the job in progress. *)
Finish := FALSE;
IF Go THEN
    (* The request was handed over in this scan; FB_MPBUS is busy unless it refused it. *)
    Go := FALSE;
    IF Mp.Busy THEN
        Waiting := TRUE;
    ELSE
        Finish := TRUE;
        Result := 4;
        Code := Mp.ErrorId;
    END_IF;
ELSIF Waiting AND NOT Mp.Busy THEN
    Waiting := FALSE;
    Finish := TRUE;
    Code := 0;
    IF Mp.Error THEN
        Result := Mp.ErrorId;
        IF Mp.ErrorId = 3 THEN
            Code := BYTE_TO_INT(Mp.RxData[0]);
        END_IF;
    ELSIF (ActiveCode = 5) AND ((Mp.RxData[1] AND 128) <> 0) THEN
        Result := 7;
        Code := BYTE_TO_INT(Mp.RxData[2]);
    ELSE
        Result := 0;
    END_IF;
END_IF;
IF Finish AND (Current >= 1) AND (Current <= 8) THEN
    FOR i := 0 TO 9 DO
        JobReply[Current, i] := Mp.RxData[i];
    END_FOR;
    JobError[Current] := Result;
    JobCode[Current] := 0;
    JobTimeout[Current] := T#0s;
    JobErrorCode[Current] := Code;
    JobPending[Current] := FALSE;
    JobCount[Current] := (JobCount[Current] + 1) MOD 10000;
    Jobs := Jobs + 1;
    IF Result <> 0 THEN
        JobErrors := JobErrors + 1;
        LastError := Result;
    END_IF;
    Current := 0;
END_IF;

IF NOT Enable THEN
    (* Off: every waiting job ends with result 4. *)
    Go := FALSE;
    Waiting := FALSE;
    Current := 0;
    FOR k := 1 TO 8 DO
        IF JobPending[k] THEN
            JobError[k] := 4;
            JobCode[k] := 0;
            JobTimeout[k] := T#0s;
            JobErrorCode[k] := 0;
            JobPending[k] := FALSE;
            JobCount[k] := (JobCount[k] + 1) MOD 10000;
        END_IF;
    END_FOR;
ELSIF Mp.Ready AND NOT Mp.Busy AND NOT Waiting AND (Current = 0) THEN
    (* The next pending slot after the last one served. *)
    FOR i := 1 TO 8 DO
        IF Current = 0 THEN
            k := ((Last + i - 1) MOD 8) + 1;
            IF JobPending[k] THEN
                Current := k;
            END_IF;
        END_IF;
    END_FOR;
    IF Current <> 0 THEN
        FOR i := 0 TO 9 DO
            Request[i] := JobField[Current, i];
        END_FOR;
        IF JobCode[Current] = 0 THEN
            (* COM_T2: start byte, command and six parameters. *)
            ActiveCode := 5;
            Request[8] := 0;
            Request[9] := 0;
        ELSE
            ActiveCode := JobCode[Current];
        END_IF;
        IF TIME_TO_DINT(JobTimeout[Current]) > 0 THEN
            ActiveTimeout := JobTimeout[Current];
        ELSE
            ActiveTimeout := Timeout;
        END_IF;
        Last := Current;
        Go := TRUE;
    END_IF;
END_IF;
Busy := Current <> 0;
ActiveAddress := Current;
END_FUNCTION_BLOCK
