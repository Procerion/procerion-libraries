(* MP-Bus test for the lab node at 192.168.10.90: the 750-643 at position 13
   (in %IW16 = %IB32, out %QW0 = %QB0; check against the K-bus table of your node).
   The block initializes the module, then runs the module test (message code 2, transparent
   communication) with four bytes every PeriodS. Watch Mp.Ready, Mp.State, Mp.SupplyMissing,
   Tests, Passed, Failed, Mp.ErrorId and Mp.RxData. Set CycleTimeS to the MainTask interval. *)
PROGRAM Main
VAR
    MpIn AT %IB32 : ARRAY[0..7] OF BYTE;
    MpOut AT %QB0 : ARRAY[0..7] OF BYTE;
    Mp : FB_MPBUS;
    Request : ARRAY[0..9] OF BYTE;
    CycleTimeS : REAL := 0.01;
    PeriodS : REAL := 2.0;
    ElapsedS : REAL := 0.0;
    Go : BOOL := FALSE;
    Tests : DINT := 0;
    Passed : DINT := 0;
    Failed : DINT := 0;
    ErrorOld : BOOL := FALSE;
END_VAR

Request[0] := 4;
Request[1] := 16#12;
Request[2] := 16#34;
Request[3] := 16#56;
Request[4] := 16#78;
ElapsedS := ElapsedS + CycleTimeS;
Go := FALSE;
IF Mp.Ready AND NOT Mp.Busy AND (ElapsedS >= PeriodS) THEN
    ElapsedS := 0.0;
    Tests := Tests + 1;
    Go := TRUE;
END_IF;
Mp(Inputs := MpIn, Outputs := MpOut, Enable := TRUE, Execute := Go, MsgCode := 2,
    TxData := Request, CycleTimeS := CycleTimeS);
IF Mp.Done AND NOT Mp.Error AND (Mp.RxData[0] = 4) AND (Mp.RxData[1] = 16#12)
    AND (Mp.RxData[4] = 16#78) THEN
    Passed := Passed + 1;
ELSIF (Mp.Done AND NOT Mp.Error) OR (Mp.Error AND NOT ErrorOld AND (Mp.State = 2)) THEN
    Failed := Failed + 1;
END_IF;
ErrorOld := Mp.Error;
END_PROGRAM
