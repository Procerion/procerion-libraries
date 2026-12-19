(* Reads the meters at primary addresses Addresses[1..Meters] one after the other, every
   Interval, on the PLC's own serial port through an M-Bus level converter (for example Relay PW20
   or AnDi 4; 2400 baud, 8 data bits, even parity, 1 stop bit). Each meter's current energy,
   volume, power and flow are kept, with Ok and the error of its last reading.

   Watch: Port.Ready, Bus.ErrorId, Bus.ChecksumErrors, Ok, Energy, Volume, Power, Flow,
   and Meter (FB_MBUS_DECODE) for the whole last answer: Meter.Id, Meter.Manufacturer,
   Meter.Medium, Meter.Count, Meter.Quantity[i], Meter.Value[i].
   To find the meters, ping the addresses with Mode := 1, or read with Address := 254 when one
   meter alone is on the line. *)
PROGRAM Main
VAR
    Port : FB_SERIAL_PORT;
    Bus : FB_MBUS_MASTER;
    Meter : FB_MBUS_DECODE;
    Addresses : ARRAY[1..8] OF INT := [1, 2, 3];
    Meters : INT := 3;
    Interval : TIME := T#60s;
    Ok : ARRAY[1..8] OF BOOL;
    Errors : ARRAY[1..8] OF INT;
    Energy : ARRAY[1..8] OF LREAL; (* kWh *)
    Volume : ARRAY[1..8] OF LREAL; (* m3 *)
    Power : ARRAY[1..8] OF LREAL; (* kW *)
    Flow : ARRAY[1..8] OF LREAL; (* m3/h *)
    Next : INT := 1;
    Current : INT;
    Go : BOOL;
    Cycle : TON;
END_VAR

IF Meters > 8 THEN
    Meters := 8;
END_IF;
Current := LIMIT(1, Next, 8);
Port(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2,
     Send := Bus.Send, TxData := Bus.TxData, TxCount := Bus.TxCount);
Bus(Execute := Go, Mode := 0, Address := Addresses[Current], RxData := Port.RxData, RxCount := Port.RxCount);
Meter(Execute := Bus.TelegramReady, First := Bus.First, CI := Bus.CI, Data := Bus.Data, Length := Bus.Length);

(* a round over the meters, then a pause until Interval has passed since the round started;
   Go is FALSE for one call between two meters, so the master sees a new rising edge *)
Cycle(IN := TRUE, PT := Interval);
IF Go AND (Bus.Done OR Bus.Error) THEN
    Ok[Current] := Bus.Done AND NOT Meter.Error;
    Errors[Current] := Bus.ErrorId;
    IF Bus.Done THEN
        Energy[Current] := Meter.Energy;
        Volume[Current] := Meter.Volume;
        Power[Current] := Meter.Power;
        Flow[Current] := Meter.VolumeFlow;
    END_IF;
    Go := FALSE;
    Next := Next + 1;
ELSIF Next > Meters THEN
    IF Cycle.Q THEN
        Next := 1;
        Cycle(IN := FALSE);
    END_IF;
ELSIF NOT Go AND NOT Bus.Busy AND Port.Ready THEN
    Go := TRUE;
END_IF;
END_PROGRAM
