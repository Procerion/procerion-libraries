(* Procerion WAGO MP-Bus 0.4.0 / MIT
   One MP-Bus command to one device through FB_MPBUS_MASTER, for commissioning and for commands
   the device blocks do not cover. Execute (rising edge) sends Command with Length parameter
   bytes from Data[0..5] to Address 1..8 and ends with Done (one call) or Error.

   The block builds the start byte: bits 6..4 hold the length L (the command byte plus the
   parameter bytes), bits 3..2 bits 1..0 of Address - 1 and bit 7 bit 2 of Address - 1.
   Examples for address 1: read position 10 29, set 50 % 30 25 13 88.

   Reply holds the whole reply R[0..9]; Value is the first word R[2], R[3] (high byte first),
   0..65535. ErrorId: 2 timeout, 3 module error, 4 master off, 7 device error (number in
   ErrorCode), 10 Address not 1..8, 11 Command not 0..255 or Length not 0..6. *)
FUNCTION_BLOCK FB_MPBUS_COMMAND
VAR_IN_OUT
    Master : FB_MPBUS_MASTER;
END_VAR
VAR_INPUT
    Execute : BOOL := FALSE;
    Address : INT := 1;
    Command : INT := 0;
    Length : INT := 0;
    Data : ARRAY[0..5] OF BYTE;
END_VAR
VAR_OUTPUT
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
    ErrorCode : INT := 0;
    Value : DINT := 0;
    Reply : ARRAY[0..9] OF BYTE;
END_VAR
VAR
    ExecuteOld : BOOL := FALSE;
    Waiting : BOOL := FALSE;
    Sent : INT := 0;
    Slot : INT := 1; (* always a valid slot: ST evaluates both sides of AND *)
    a : INT;
    i : INT;
END_VAR

Done := FALSE;
IF Execute AND NOT ExecuteOld AND NOT Busy THEN
    Error := FALSE;
    ErrorId := 0;
    ErrorCode := 0;
    IF (Address < 1) OR (Address > 8) THEN
        Error := TRUE;
        ErrorId := 10;
    ELSIF (Command < 0) OR (Command > 255) OR (Length < 0) OR (Length > 6) THEN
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
    a := Slot - 1;
    Master.JobField[Slot, 0] := INT_TO_BYTE((a MOD 4) * 4 + (a / 4) * 128 + (Length + 1) * 16);
    Master.JobField[Slot, 1] := INT_TO_BYTE(Command);
    FOR i := 0 TO 5 DO
        IF i < Length THEN
            Master.JobField[Slot, 2 + i] := Data[i];
        ELSE
            Master.JobField[Slot, 2 + i] := 0;
        END_IF;
    END_FOR;
    Sent := Master.JobCount[Slot];
    Master.JobPending[Slot] := TRUE;
    Waiting := TRUE;
ELSIF Busy AND Waiting AND (Master.JobCount[Slot] <> Sent) THEN
    Waiting := FALSE;
    Busy := FALSE;
    FOR i := 0 TO 9 DO
        Reply[i] := Master.JobReply[Slot, i];
    END_FOR;
    Value := BYTE_TO_DINT(Reply[2]) * 256 + BYTE_TO_DINT(Reply[3]);
    IF Master.JobError[Slot] <> 0 THEN
        Error := TRUE;
        ErrorId := Master.JobError[Slot];
        ErrorCode := Master.JobErrorCode[Slot];
    END_IF;
    Done := TRUE;
END_IF;
END_FUNCTION_BLOCK
