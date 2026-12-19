(* Procerion Modbus 0.1.0 / MIT
   Example: an energy meter on the PLC's own RS-485 port (19200 baud, 8E1, unit 1) gives its
   power as a REAL in two input registers from address 12, read every second, and a heater
   gets its setpoint as a REAL in two holding registers from address 100 when it changes.
   Check the addresses and the word order in the meter's data sheet. *)
PROGRAM Main
VAR
    Port : FB_SERIAL_PORT;
    Bus : FB_MODBUS_MASTER;
    Every : TON;
    Setpoint : REAL := 21.0;
    Sent : REAL := -1.0;
    Writing : BOOL;
    Go : BOOL;
    Power : REAL;
    Ok : BOOL;
    ErrorId : INT;
    Values : ARRAY[0..122] OF WORD;
END_VAR
Port(Enable := TRUE, Port := '/dev/serial', Baud := 19200, Parity := 2,
     Send := Bus.Send, TxData := Bus.TxData, TxCount := Bus.TxCount);
Values[0] := MB_REAL_WORD(Setpoint, 0, FALSE);
Values[1] := MB_REAL_WORD(Setpoint, 1, FALSE);
IF Writing THEN
    Bus(Execute := Go, Unit := 1, FunctionCode := 16, Address := 100, Quantity := 2, Values := Values,
        Baud := 19200, RxData := Port.RxData, RxCount := Port.RxCount);
ELSE
    Bus(Execute := Go, Unit := 1, FunctionCode := 4, Address := 12, Quantity := 2,
        Baud := 19200, RxData := Port.RxData, RxCount := Port.RxCount);
END_IF;
Every(IN := NOT Every.Q, PT := T#1s);
IF Go AND (Bus.Done OR Bus.Error) THEN
    Ok := Bus.Done;
    ErrorId := Bus.ErrorId;
    IF Bus.Done AND NOT Writing THEN
        Power := MB_TO_REAL(Bus.Registers[0], Bus.Registers[1], FALSE);
    ELSIF Bus.Done THEN
        Sent := Setpoint;
    END_IF;
    Go := FALSE;
ELSIF NOT Go AND NOT Bus.Busy AND Port.Ready THEN
    Writing := Setpoint <> Sent;
    Go := Writing OR Every.Q;
END_IF;
END_PROGRAM
