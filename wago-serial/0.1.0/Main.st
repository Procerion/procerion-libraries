(* Echo test for the lab node at 192.168.10.90: whatever a 750-650 receives is sent back.
   Connect a PC terminal (9600 8N1 unless the module is set otherwise) and type.
   Addresses from the K-bus table the runtime prints at start:
     position 25, 750-650 (6 bytes): in %IW70 = %IB140, out %QW42 = %QB84
     position 24, 750-650 (4 bytes): in %IW68 = %IB136, out %QW40 = %QB80
   Check them against the table of your node before running. Watch Echo.Ready, Echo.State,
   Echo.RxCount and Echoed. If Ready stays FALSE with State 1, the module does not answer the
   init request: check the address and the size. If text arrives garbled in length, try
   Layout := 1 (750-652 status byte). *)
PROGRAM Main
VAR
    SerIn AT %IB140 : ARRAY[0..5] OF BYTE;
    SerOut AT %QB84 : ARRAY[0..5] OF BYTE;
    Echo : FB_SERIAL_6;
    Pending : ARRAY[0..255] OF BYTE;
    PendingLength : INT := 0;
    Go : BOOL := FALSE;
    Clear : BOOL := FALSE;
    Echoed : DINT := 0;
    i : INT;
END_VAR

Echo(Inputs := SerIn, Outputs := SerOut, Enable := TRUE, Send := Go, TxLength := PendingLength,
    TxData := Pending, RxClear := Clear);
Clear := FALSE;
IF Echo.TxDone THEN
    Go := FALSE;
END_IF;
IF NOT Go AND NOT Echo.TxBusy AND (Echo.RxCount > 0) THEN
    FOR i := 0 TO Echo.RxCount - 1 DO
        Pending[i] := Echo.RxData[i];
    END_FOR;
    PendingLength := Echo.RxCount;
    Echoed := Echoed + Echo.RxCount;
    Clear := TRUE;
    Go := TRUE;
END_IF;
END_PROGRAM
