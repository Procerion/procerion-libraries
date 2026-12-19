(* Relative position command for a homed axis. Positive and negative
   distances are supported. The absolute target is latched on acceptance. *)
FUNCTION_BLOCK FB_AXIS_MOVE_RELATIVE
VAR_INPUT
    Enable : BOOL := FALSE;
    Execute : BOOL := FALSE;
    Abort : BOOL := FALSE;
    Reset : BOOL := FALSE;
    Distance : REAL := 0.0;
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
    AbsoluteMove : FB_AXIS_MOVE_ABSOLUTE;
    TargetWide : LREAL;
    Target : REAL;
    RequestedVelocity : REAL;
END_VAR

(* Check the sum before converting to the drive interface's REAL position.
   Use an invalid velocity when the relative request cannot be represented. *)
RequestedVelocity := 0.0;
Target := MinPosition;
TargetWide := REAL_TO_LREAL(ActualPosition) + REAL_TO_LREAL(Distance);
IF FeedbackValid AND (ActualPosition >= MinPosition) AND (ActualPosition <= MaxPosition)
    AND (TargetWide >= REAL_TO_LREAL(MinPosition)) AND (TargetWide <= REAL_TO_LREAL(MaxPosition))
    AND (ABS(TargetWide) <= 3.402823466E+38) THEN
    Target := LREAL_TO_REAL(TargetWide);
    IF Target <> ActualPosition THEN
        RequestedVelocity := Velocity;
    END_IF;
END_IF;

IF NOT FeedbackValid THEN
    RequestedVelocity := Velocity;
END_IF;

AbsoluteMove(Enable := Enable, Execute := Execute, Abort := Abort, Reset := Reset,
     Position := Target, Velocity := RequestedVelocity,
     MinPosition := MinPosition, MaxPosition := MaxPosition, MaxVelocity := MaxVelocity,
     Tolerance := Tolerance, Timeout := Timeout,
     FeedbackValid := FeedbackValid, DriveReady := DriveReady, DriveHomed := DriveHomed,
     DriveBusy := DriveBusy, DriveDone := DriveDone, DriveFault := DriveFault,
     ActualPosition := ActualPosition);

MoveCommand := AbsoluteMove.MoveCommand;
PositionCommand := AbsoluteMove.PositionCommand;
VelocityCommand := AbsoluteMove.VelocityCommand;
Busy := AbsoluteMove.Busy;
Done := AbsoluteMove.Done;
Aborted := AbsoluteMove.Aborted;
Error := AbsoluteMove.Error;
ErrorID := AbsoluteMove.ErrorID;
END_FUNCTION_BLOCK
