(* DALI test for the lab node at 192.168.10.90: the 753-647 at position 22
   (in %IW44 = %IB88, out %QW16 = %QB32; check against the K-bus table of your node).
   Every PeriodS the block alternates broadcast ON and OFF, so all lamps on the line switch.
   Watch Dali.TwoButtonMode, Dali.BroadcastOn, Dali.On[0..] and Dali.Failure[0..].
   Set CycleTimeS to the MainTask interval. The line must be addressed (factory Easy mode). *)
PROGRAM Main
VAR
    DaliIn AT %IB88 : ARRAY[0..23] OF BYTE;
    DaliOut AT %QB32 : ARRAY[0..23] OF BYTE;
    Dali : FB_DALI_EASY;
    CycleTimeS : REAL := 0.01;
    PeriodS : REAL := 5.0;
    ElapsedS : REAL := 0.0;
    Go : BOOL := FALSE;
    LampsOn : BOOL := FALSE;
    Switches : DINT := 0;
END_VAR

ElapsedS := ElapsedS + CycleTimeS;
Go := FALSE;
IF (ElapsedS >= PeriodS) AND NOT Dali.Busy THEN
    ElapsedS := 0.0;
    LampsOn := NOT LampsOn;
    Switches := Switches + 1;
    Go := TRUE;
END_IF;
IF LampsOn THEN
    Dali(Inputs := DaliIn, Outputs := DaliOut, Execute := Go, Command := 1, Target := 80,
        CycleTimeS := CycleTimeS);
ELSE
    Dali(Inputs := DaliIn, Outputs := DaliOut, Execute := Go, Command := 2, Target := 80,
        CycleTimeS := CycleTimeS);
END_IF;
END_PROGRAM
