(* One locomotive, one turnout and one piece of track through a command station. Put in the station's
   address, press PowerOn in Watch, and set Speed. *)
PROGRAM Main
VAR
    Line : FB_SERIAL_PORT;
    Station : FB_Z21;
    Loco : FB_LOCO;
    Points : FB_TURNOUT;
    Track : FB_FEEDBACK;
    PowerOn : BOOL;
    PowerOff : BOOL;
    Drive : BOOL;
    Speed : REAL;                   (* [%] *)
    Backwards : BOOL;
    Light : BOOL;
    Branch : BOOL;
END_VAR

Line(Enable := TRUE, Port := 'udp://192.168.0.111:21105', Send := Station.Send, TxData := Station.TxData, TxCount := Station.TxCount);
Station(Ready := Line.Ready, RxData := Line.RxData, RxCount := Line.RxCount, PowerOn := PowerOn, PowerOff := PowerOff);
Loco(Station := Station, Enable := Drive, Address := 3, Speed := Speed, Forward := NOT Backwards, Functions := BOOL_TO_DWORD(Light));
Points(Station := Station, Address := 1, Straight := NOT Branch);
Track(Station := Station, Module := 1, Input := 1);
END_PROGRAM
