(* The PLC's own serial port in a program: what arrives is kept in Log (LogPos is the next write
   position), and a rising edge on SendHello sends 'Hello' with CR LF. Set the port's mode
   (RS-232 or RS-485) in the WBM, and the line here to what the other end uses.

   Watch: Line.Ready, Line.Error, Line.ErrorId, Line.ErrorText, Line.RxTotal, Line.TxTotal, Log. *)
PROGRAM Main
VAR
    Line : FB_SERIAL_PORT;
    SendHello : BOOL;
    Hello : ARRAY[0..255] OF BYTE := [72, 101, 108, 108, 111, 13, 10];
    Log : ARRAY[0..511] OF BYTE;
    LogPos : INT := 0;
    i : INT;
END_VAR

Line(Enable := TRUE, Port := '/dev/serial', Baud := 9600, Parity := 0, DataBits := 8, StopBits := 1,
     Send := SendHello, TxData := Hello, TxCount := 7);
FOR i := 0 TO Line.RxCount - 1 DO
    Log[LogPos] := Line.RxData[i];
    LogPos := (LogPos + 1) MOD 512;
END_FOR;
END_PROGRAM
