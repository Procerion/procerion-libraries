(* Absolute position command for a homed axis via a drive adapter.
   Position and velocity units must match the axis configuration.
   Done requires acknowledgement followed by completion within tolerance. *)
FUNCTION_BLOCK FB_AXIS_MOVE_ABSOLUTE
VAR_INPUT
    Enable : BOOL := FALSE;
    Execute : BOOL := FALSE;
    Abort : BOOL := FALSE;
    Reset : BOOL := FALSE;
    Position : REAL := 0.0;
    Velocity : REAL := 0.0;
    MinPosition : REAL := 0.0;
    MaxPosition : REAL := 0.0;
    MaxVelocity : REAL := 0.0;
    Tolerance : REAL := 0.0;
    Timeout : TIME := T#30s;
    FeedbackValid : BOOL := FALSE;
    DriveReady : BOOL := FALSE;
    DriveHomed : BOOL := FALSE;
    DriveBusy : BOOL := FALSE;
    DriveDone : BOOL := FALSE;
    DriveFault : BOOL := FALSE;
    ActualPosition : REAL := 0.0;
END_VAR
VAR_OUTPUT
    MoveCommand : BOOL := FALSE;
    PositionCommand : REAL := 0.0;
    VelocityCommand : REAL := 0.0;
    Busy : BOOL := FALSE;
    Done : BOOL := FALSE;
    Aborted : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorID : UINT := 0;
END_VAR
VAR
    Armed : BOOL := FALSE;
    Acknowledged : BOOL := FALSE;
    DriveAvailable : BOOL;
    SettingsValid : BOOL;
    PositionReached : BOOL;
    RequestTolerance : REAL;
    RequestTimeout : TIME;
    Timer : TON;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

DriveAvailable := FeedbackValid AND DriveReady AND DriveHomed;
SettingsValid := (MinPosition >= -RealLimit) AND (MaxPosition <= RealLimit)
    AND (MinPosition < MaxPosition) AND (Position >= MinPosition)
    AND (Position <= MaxPosition) AND (Velocity > 0.0)
    AND (Velocity <= MaxVelocity) AND (MaxVelocity <= RealLimit)
    AND (Tolerance >= 0.0) AND (Tolerance <= RealLimit) AND (Timeout > T#0s);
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
    ELSIF NOT DriveAvailable THEN
        ErrorID := 2;
        Busy := FALSE;
    ELSIF Timer.Q THEN
        ErrorID := 4;
        Busy := FALSE;
    ELSE
        Acknowledged := Acknowledged OR (DriveBusy AND NOT DriveDone);
        IF Acknowledged AND DriveDone AND NOT DriveBusy THEN
            PositionReached := ABS(ActualPosition - PositionCommand) <= RequestTolerance;
            Done := PositionReached;
            IF NOT PositionReached THEN
                ErrorID := 5;
            END_IF;
            Busy := FALSE;
        END_IF;
    END_IF;
ELSIF Armed AND Execute AND Enable AND NOT Abort AND (ErrorID = 0) THEN
    Done := FALSE;
    Aborted := FALSE;
    Acknowledged := FALSE;
    IF NOT SettingsValid THEN
        ErrorID := 1;
    ELSIF DriveFault THEN
        ErrorID := 3;
    ELSIF NOT DriveAvailable OR DriveBusy OR DriveDone THEN
        ErrorID := 2;
    ELSE
        PositionCommand := Position;
        VelocityCommand := Velocity;
        RequestTolerance := Tolerance;
        RequestTimeout := Timeout;
        Busy := TRUE;
    END_IF;
END_IF;

IF Execute THEN
    Armed := FALSE;
END_IF;
MoveCommand := Busy;
Error := ErrorID <> 0;
END_FUNCTION_BLOCK
