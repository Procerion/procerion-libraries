(* Procerion WAGO MP-Bus 0.4.0 / MIT
   Gives an MP-Bus device its address 1..8 through the addressing macros of the 750-643
   (function macro, message code 6), via FB_MPBUS_MASTER. Execute (rising edge) starts:
     Mode 1  learn: the module waits up to LearnTime; press the address button on the device
             (on Belimo devices usually a short press on the adaption/address button while the
             LED flashes) and the device gets Address.
     Mode 2  serial number: the device with SerialNumber[0..6] gets Address.
   Done (one call) gives the device's start byte and its serial number (7 bytes) as the module
   reports them. Busy stays TRUE while the module waits for the button.

   Request: R[0] macro (1 or 2), R[1] Address; mode 1: R[2], R[3] the waiting time in seconds
   (high byte first); mode 2: R[2..8] the serial number. Reply: R[0] macro, R[1] start byte,
   R[2..8] serial number. The waiting time unit and byte order and the length of the serial
   number in the request are not stated in the module description; seconds, high byte first
   and seven bytes are assumptions to be confirmed on a real module.

   Disable the device block that uses Address while addressing: both use the same job slot.
   ErrorId: 2 timeout (no button pressed within LearnTime), 3 module error (number in
   ErrorCode), 4 master off, 10 Address not 1..8, 11 Mode not 1 or 2, or LearnTime not
   1 s..18 h. *)
FUNCTION_BLOCK FB_MPBUS_ADDRESS
VAR_IN_OUT
    Master : FB_MPBUS_MASTER;
END_VAR
VAR_INPUT
    Execute : BOOL := FALSE;
    Mode : INT := 1;
    Address : INT := 1;
    LearnTime : TIME := T#2m;
    SerialNumber : ARRAY[0..6] OF BYTE;
END_VAR
VAR_OUTPUT
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ErrorCode : INT := 0;
    StartByte : BYTE := 0;
    Serial : ARRAY[0..6] OF BYTE;
    Reply : ARRAY[0..9] OF BYTE;
END_VAR
VAR
    ExecuteOld : BOOL := FALSE;
    Waiting : BOOL := FALSE;
    Slot : INT := 1;
    Sent : INT := 0;
    Seconds : DINT := 0;
    i : INT;
END_VAR

Done := FALSE;
IF Execute AND NOT ExecuteOld AND NOT Busy THEN
    Error := FALSE;
    ErrorId := 0;
    ErrorCode := 0;
    Seconds := TIME_TO_DINT(LearnTime) / 1000;
    IF (Address < 1) OR (Address > 8) THEN
        Error := TRUE;
        ErrorId := 10;
    ELSIF ((Mode <> 1) AND (Mode <> 2)) OR ((Mode = 1) AND ((Seconds < 1) OR (Seconds > 65535))) THEN
        Error := TRUE;
        ErrorId := 11;
    ELSE
        Slot := Address;
        Busy := TRUE;
        Waiting := FALSE;
    END_IF;
END_IF;
ExecuteOld := Execute;

IF Busy AND NOT Waiting AND NOT Master.JobPending[Slot] THEN
    FOR i := 0 TO 9 DO
        Master.JobField[Slot, i] := 0;
    END_FOR;
    Master.JobField[Slot, 0] := INT_TO_BYTE(Mode);
    Master.JobField[Slot, 1] := INT_TO_BYTE(Address);
    IF Mode = 1 THEN
        Master.JobField[Slot, 2] := DINT_TO_BYTE(Seconds / 256);
        Master.JobField[Slot, 3] := DINT_TO_BYTE(Seconds MOD 256);
        (* The module waits up to LearnTime; the master waits 10 s longer for its reply. *)
        Master.JobTimeout[Slot] := DINT_TO_TIME(Seconds * 1000 + 10000);
    ELSE
        FOR i := 0 TO 6 DO
            Master.JobField[Slot, 2 + i] := SerialNumber[i];
        END_FOR;
        Master.JobTimeout[Slot] := T#10s;
    END_IF;
    Master.JobCode[Slot] := 6;
    Sent := Master.JobCount[Slot];
    Master.JobPending[Slot] := TRUE;
    Waiting := TRUE;
ELSIF Busy AND Waiting AND (Master.JobCount[Slot] <> Sent) THEN
    Waiting := FALSE;
    Busy := FALSE;
    FOR i := 0 TO 9 DO
        Reply[i] := Master.JobReply[Slot, i];
    END_FOR;
    IF Master.JobError[Slot] <> 0 THEN
        Error := TRUE;
        ErrorId := Master.JobError[Slot];
        ErrorCode := Master.JobErrorCode[Slot];
    ELSE
        StartByte := Reply[1];
        FOR i := 0 TO 6 DO
            Serial[i] := Reply[2 + i];
        END_FOR;
    END_IF;
    Done := TRUE;
END_IF;
END_FUNCTION_BLOCK
