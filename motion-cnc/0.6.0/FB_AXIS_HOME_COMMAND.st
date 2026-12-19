(* Homing handshake for an axis drive adapter. Hold HomeCommand until the
   drive reports completion or the request is cancelled. FeedbackValid must
   represent fresh feedback. DriveDone belongs to the accepted request. *)
FUNCTION_BLOCK FB_AXIS_HOME_COMMAND
VAR_INPUT
    Enable : BOOL := FALSE;
    Execute : BOOL := FALSE;
    Abort : BOOL := FALSE;
    Reset : BOOL := FALSE;
    FeedbackValid : BOOL := FALSE;
    DriveReady : BOOL := FALSE;
    DriveBusy : BOOL := FALSE;
    DriveDone : BOOL := FALSE;
    DriveFault : BOOL := FALSE;
    Timeout : TIME := T#30s;
END_VAR
VAR_OUTPUT
    HomeCommand : BOOL := FALSE;
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Aborted : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorID : UINT := 0;
END_VAR
VAR
    Armed : BOOL := FALSE;
    Acknowledged : BOOL := FALSE;
    RequestTimeout : TIME;
    Timer : TON;
END_VAR

Timer(IN := Busy, PT := RequestTimeout);

IF NOT Enable THEN
    Armed := FALSE;
ELSIF NOT Execute THEN
    Armed := TRUE;
END_IF;

IF Reset AND NOT Execute AND NOT Busy AND FeedbackValid AND NOT DriveFault THEN
    ErrorID := 0;
    Done := FALSE;
    Aborted := FALSE;
END_IF;

IF Busy THEN
    IF Abort OR NOT Enable THEN
        Aborted := TRUE;
        Busy := FALSE;
    ELSIF DriveFault THEN
        ErrorID := 3;
        Busy := FALSE;
    ELSIF NOT FeedbackValid OR NOT DriveReady THEN
        ErrorID := 2;
        Busy := FALSE;
    ELSIF Timer.Q THEN
        ErrorID := 4;
        Busy := FALSE;
    ELSE
        Acknowledged := Acknowledged OR (DriveBusy AND NOT DriveDone);
        IF Acknowledged AND DriveDone AND NOT DriveBusy THEN
            Done := TRUE;
            Busy := FALSE;
        END_IF;
    END_IF;
ELSIF Armed AND Execute AND Enable AND NOT Abort AND (ErrorID = 0) THEN
    Done := FALSE;
    Aborted := FALSE;
    Acknowledged := FALSE;
    IF Timeout <= T#0s THEN
        ErrorID := 1;
    ELSIF DriveFault THEN
        ErrorID := 3;
    ELSIF NOT FeedbackValid OR NOT DriveReady OR DriveBusy OR DriveDone THEN
        ErrorID := 2;
    ELSE
        RequestTimeout := Timeout;
        Busy := TRUE;
    END_IF;
END_IF;

IF Execute THEN
    Armed := FALSE;
END_IF;
HomeCommand := Busy;
Error := ErrorID <> 0;
END_FUNCTION_BLOCK
