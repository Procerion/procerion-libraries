(* Maintained controlled-stop request for an axis drive adapter.
   Keep the command asserted while standstill is unconfirmed, including
   after a timeout. FeedbackValid must represent fresh drive feedback. *)
FUNCTION_BLOCK FB_AXIS_STOP_COMMAND
VAR_INPUT
    StopRequest : BOOL := FALSE;
    Reset : BOOL := FALSE;
    FeedbackValid : BOOL := FALSE;
    DriveStopped : BOOL := FALSE;
    DriveFault : BOOL := FALSE;
    Timeout : TIME := T#5s;
END_VAR
VAR_OUTPUT
    StopCommand : BOOL := FALSE;
    MotionInhibit : BOOL := FALSE;
    Stopping : BOOL := FALSE;
    Stopped : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorID : UINT := 0;
END_VAR
VAR
    Standstill : BOOL;
    RequestTimeout : TIME;
    Timer : TON;
END_VAR

Standstill := FeedbackValid AND DriveStopped;
Timer(IN := StopCommand AND NOT Standstill AND (RequestTimeout > T#0s),
      PT := RequestTimeout);

IF StopRequest AND NOT StopCommand THEN
    StopCommand := TRUE;
    RequestTimeout := Timeout;
END_IF;

IF StopCommand THEN
    IF ErrorID = 0 THEN
        IF RequestTimeout <= T#0s THEN
            ErrorID := 1;
        ELSIF DriveFault THEN
            ErrorID := 2;
        ELSIF Timer.Q THEN
            ErrorID := 3;
        END_IF;
    END_IF;

    IF NOT StopRequest AND Standstill AND NOT DriveFault THEN
        IF Reset THEN
            ErrorID := 0;
        END_IF;
        IF ErrorID = 0 THEN
            StopCommand := FALSE;
        END_IF;
    END_IF;
END_IF;

MotionInhibit := StopCommand OR NOT FeedbackValid OR DriveFault;
Stopping := StopCommand AND NOT Standstill;
Stopped := StopCommand AND Standstill;
Error := ErrorID <> 0;
END_FUNCTION_BLOCK
