(* HAN from the electricity meter on the lab node at 192.168.10.90, through a Relay PW001G
   (M-Bus/HAN to RS-232) on a serial module. Receive only; nothing is sent to the meter.
   Set the module to the meter's HAN settings, typically 2400 baud, 8 data bits, even parity,
   1 stop bit (check the meter and the PW001G). Positions 25/26 are fixed at 9600 8N1; use
   position 24 (750-650/003-000, set in I/O-Check) or a 750-652:
     position 24, 750-650 (4 bytes): in %IW68 = %IB136, out %QW40 = %QB80
   Check the addresses against the K-bus table the runtime prints at start.

   Watch: Port.Ready, Received (bytes), Frame.Frames, Frame.CrcErrors, Frame.ErrorId,
   Meter.Messages, Meter.ErrorId, Meter.ListNumber and the values (Meter.ActivePowerImport,
   Meter.CurrentL1, Meter.VoltageL1, Meter.EnergyImport ...). Raw[0..511] holds the last bytes
   received (RawPos is the next write position), for capturing frames when decoding fails.
   Meter list: list 1 (power) every 2 s, list 2 every 10 s, list 3 (energy) every hour. *)
PROGRAM Main
VAR
    SerIn AT %IB136 : ARRAY[0..3] OF BYTE;
    SerOut AT %QB80 : ARRAY[0..3] OF BYTE;
    Port : FB_SERIAL_4;
    Frame : FB_HAN_FRAME;
    Meter : FB_HAN_DECODE;
    Clear : BOOL := FALSE;
    Received : DINT := 0;
    Raw : ARRAY[0..511] OF BYTE;
    RawPos : INT := 0;
    i : INT;
END_VAR

Port(Inputs := SerIn, Outputs := SerOut, Enable := TRUE, RxClear := Clear);
Frame(Data := Port.RxData, Count := Port.RxCount);
Meter(Execute := Frame.FrameReady, Info := Frame.Info, InfoLength := Frame.InfoLength);
FOR i := 0 TO Port.RxCount - 1 DO
    Raw[RawPos] := Port.RxData[i];
    RawPos := (RawPos + 1) MOD 512;
END_FOR;
Received := Received + Port.RxCount;
(* The bytes are taken; empty the receive buffer at the start of the next call. *)
Clear := Port.RxCount > 0;
END_PROGRAM
