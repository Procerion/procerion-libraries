(* Mutually exclusive mode permits for one axis and its drive adapter.
   Use separate Execute/Jog signals after a mode permit is granted.
   FeedbackValid and DriveIdle must come from the adapter. *)
FUNCTION_BLOCK FB_AXIS_MODE_ARBITER
VAR_INPUT
    Enable : BOOL := FALSE;
    FeedbackValid : BOOL := FALSE;
    DriveIdle : BOOL := FALSE;
    DriveFault : BOOL := FALSE;
    HomeRequest : BOOL := FALSE;
    MoveRequest : BOOL := FALSE;
    JogRequest : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    HomePermit : BOOL := FALSE;
    MovePermit : BOOL := FALSE;
    JogPermit : BOOL := FALSE;
    Conflict : BOOL := FALSE;
    ActiveMode : UINT := 0;
    Ready : BOOL := FALSE;
END_VAR
VAR
    Armed : BOOL := FALSE;
    AnyRequest : BOOL;
    RequestedMode : UINT;
END_VAR

AnyRequest := HomeRequest OR MoveRequest OR JogRequest;
Conflict := (HomeRequest AND MoveRequest) OR (HomeRequest AND JogRequest)
    OR (MoveRequest AND JogRequest);
RequestedMode := 0;
IF HomeRequest THEN
    RequestedMode := 1;
ELSIF MoveRequest THEN
    RequestedMode := 2;
ELSIF JogRequest THEN
    RequestedMode := 3;
END_IF;

IF NOT Enable OR NOT FeedbackValid OR DriveFault OR Conflict THEN
    ActiveMode := 0;
    Armed := FALSE;
ELSIF ActiveMode <> 0 THEN
    IF RequestedMode <> ActiveMode THEN
        ActiveMode := 0;
        Armed := FALSE;
    END_IF;
ELSIF NOT AnyRequest THEN
    Armed := DriveIdle;
ELSIF Armed THEN
    Armed := FALSE;
    IF DriveIdle THEN
        ActiveMode := RequestedMode;
    END_IF;
END_IF;

HomePermit := ActiveMode = 1;
MovePermit := ActiveMode = 2;
JogPermit := ActiveMode = 3;
Ready := Armed AND DriveIdle;
END_FUNCTION_BLOCK
