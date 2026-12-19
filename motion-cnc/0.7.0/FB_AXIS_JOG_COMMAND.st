(* Maintained jog request for a homed axis via a drive adapter.
   Position and velocity units must match the axis configuration.
   Confirm standstill with fresh feedback before rearming. *)
FUNCTION_BLOCK FB_AXIS_JOG_COMMAND
VAR_INPUT
    Enable : BOOL := FALSE;
    JogForward : BOOL := FALSE;
    JogReverse : BOOL := FALSE;
    FeedbackValid : BOOL := FALSE;
    DriveReady : BOOL := FALSE;
    DriveHomed : BOOL := FALSE;
    DriveStopped : BOOL := FALSE;
    DriveFault : BOOL := FALSE;
    ActualPosition : REAL := 0.0;
    MinPosition : REAL := 0.0;
    MaxPosition : REAL := 0.0;
    Velocity : REAL := 0.0;
    MaxVelocity : REAL := 0.0;
END_VAR
VAR_OUTPUT
    JogCommand : BOOL := FALSE;
    ReverseCommand : BOOL := FALSE;
    VelocityCommand : REAL := 0.0;
    AtLimit : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorID : UINT := 0;
END_VAR
VAR
    Armed : BOOL := FALSE;
    Available : BOOL;
    SettingsValid : BOOL;
    Requested : BOOL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

Available := FeedbackValid AND DriveReady AND DriveHomed AND NOT DriveFault;
SettingsValid := (MinPosition >= -RealLimit) AND (MaxPosition <= RealLimit)
    AND (MinPosition < MaxPosition) AND (Velocity > 0.0)
    AND (Velocity <= MaxVelocity) AND (MaxVelocity <= RealLimit)
    AND (ABS(ActualPosition) <= RealLimit);
Requested := JogForward OR JogReverse;
AtLimit := FALSE;
ErrorID := 0;

IF NOT Enable THEN
    Armed := FALSE;
    JogCommand := FALSE;
ELSIF NOT Requested THEN
    JogCommand := FALSE;
    Armed := Available AND SettingsValid AND DriveStopped;
ELSIF JogForward AND JogReverse THEN
    ErrorID := 3;
ELSIF NOT Available THEN
    ErrorID := 2;
ELSIF NOT SettingsValid THEN
    ErrorID := 1;
ELSE
    AtLimit := (JogForward AND (ActualPosition >= MaxPosition))
        OR (JogReverse AND (ActualPosition <= MinPosition));
    IF AtLimit THEN
        JogCommand := FALSE;
        Armed := FALSE;
    ELSIF JogCommand THEN
        IF JogReverse <> ReverseCommand THEN
            JogCommand := FALSE;
            Armed := FALSE;
        END_IF;
    ELSIF Armed THEN
        Armed := FALSE;
        IF DriveStopped THEN
            ReverseCommand := JogReverse;
            JogCommand := TRUE;
        END_IF;
    END_IF;
END_IF;

Error := ErrorID <> 0;
IF Error THEN
    JogCommand := FALSE;
    Armed := FALSE;
END_IF;

VelocityCommand := 0.0;
IF JogCommand THEN
    VelocityCommand := Velocity;
END_IF;
END_FUNCTION_BLOCK
