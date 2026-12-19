(* Power measurement test with a 750-495. Put the module's address from the K-bus table the
   runtime prints at start (or the device view's address of the module behind the 750-375) in
   PowerIn/PowerOut. Set Cycle to the MainTask interval.
   Watch Power.Valid, Power.Voltage[1..3], Power.Current[1..3], Power.TotalActivePower,
   Power.Frequency, Power.CosPhi[1..3], Power.ErrorId; Energy.Raw[1] is the total active
   energy word (ID 73) with Energy.Ready. *)
PROGRAM Main
VAR
    PowerIn AT %IB40 : ARRAY[0..23] OF BYTE;
    PowerOut AT %QB16 : ARRAY[0..23] OF BYTE;
    Power : FB_POWER_495;
    Energy : FB_POWER_495_VALUES;
    UseEnergy : BOOL := FALSE;
    Cycle : TIME := T#10ms;
    TotalEnergy : DINT := 0;
END_VAR

(* One block at a time owns the module's output bytes. *)
IF UseEnergy THEN
    Energy(Inputs := PowerIn, Outputs := PowerOut, Collection := 10, Id1 := 73, Id2 := 74,
        Id3 := 75, Id4 := 16, CycleTime := Cycle);
    IF Energy.Ready THEN
        TotalEnergy := DWORD_TO_DINT(Energy.Raw[1]);
    END_IF;
ELSE
    Power(Inputs := PowerIn, Outputs := PowerOut, Variant := 0, CycleTime := Cycle);
END_IF;
END_PROGRAM
