(* Spindle command and feedback handshake for a drive adapter.
   Drops RunCommand before reversing and waits for confirmed standstill.
   Call once per cyclic task. FeedbackValid must come from the adapter. *)
FUNCTION_BLOCK FB_SPINDLE_COMMAND
VAR_INPUT
    Enable : BOOL := FALSE;
    Run : BOOL := FALSE;
    Reverse : BOOL := FALSE;
    SpeedRpm : REAL := 0.0;
    MinRpm : REAL := 0.0;
    MaxRpm : REAL := 0.0;
    StopTimeout : TIME := T#5s;
    Reset : BOOL := FALSE;
    FeedbackValid : BOOL := FALSE;
    DriveReady : BOOL := FALSE;
    DriveStopped : BOOL := FALSE;
    DriveAtSpeed : BOOL := FALSE;
    DriveFault : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    RunCommand : BOOL := FALSE;
    ReverseCommand : BOOL := FALSE;
    SpeedCommandRpm : REAL := 0.0;
    Stopping : BOOL := FALSE;
    AtSpeed : BOOL := FALSE;
    Fault : BOOL := FALSE;
    FaultID : UINT := 0;
END_VAR
VAR
    Armed : BOOL := FALSE;
    RequestAccepted : BOOL := FALSE;
    MayRun : BOOL;
    Standstill : BOOL;
    SettingsValid : BOOL;
    StopTimer : TON;
END_VAR

Standstill := FeedbackValid AND DriveStopped;
SettingsValid := (MinRpm >= 0.0) AND (MaxRpm >= MinRpm) AND (MaxRpm <= 3.402823466E+38)
    AND (SpeedRpm > 0.0) AND (SpeedRpm >= MinRpm) AND (SpeedRpm <= MaxRpm)
    AND (StopTimeout > T#0s);
StopTimer(IN := Stopping AND NOT Standstill, PT := StopTimeout);

IF Reset AND NOT Run AND Standstill AND NOT DriveFault THEN
    FaultID := 0;
END_IF;

IF NOT Enable THEN
    Armed := FALSE;
    RequestAccepted := FALSE;
ELSIF NOT Run THEN
    Armed := TRUE;
    RequestAccepted := FALSE;
ELSIF Armed THEN
    RequestAccepted := FaultID = 0;
    Armed := FALSE;
END_IF;

IF FaultID = 0 THEN
    IF DriveFault THEN
        FaultID := 2;
    ELSIF (RequestAccepted OR RunCommand) AND NOT FeedbackValid THEN
        FaultID := 3;
    ELSIF StopTimer.Q THEN
        FaultID := 4;
    ELSIF RunCommand AND NOT DriveReady AND Enable AND Run THEN
        FaultID := 5;
    ELSIF RequestAccepted AND NOT SettingsValid THEN
        FaultID := 1;
    END_IF;
END_IF;

Fault := FaultID <> 0;
IF Fault THEN
    RequestAccepted := FALSE;
    Armed := FALSE;
END_IF;

MayRun := RequestAccepted AND Enable AND Run AND DriveReady;
IF RunCommand THEN
    IF NOT MayRun OR (Reverse <> ReverseCommand) THEN
        RunCommand := FALSE;
        Stopping := TRUE;
    END_IF;
ELSIF Stopping THEN
    IF Standstill THEN
        Stopping := FALSE;
    END_IF;
ELSIF MayRun AND Standstill THEN
    ReverseCommand := Reverse;
    RunCommand := TRUE;
END_IF;

SpeedCommandRpm := 0.0;
IF RunCommand THEN
    SpeedCommandRpm := SpeedRpm;
END_IF;
AtSpeed := RunCommand AND FeedbackValid AND DriveAtSpeed AND NOT DriveStopped;
END_FUNCTION_BLOCK
