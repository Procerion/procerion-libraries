(* Reads the meters at primary addresses Addresses[1..Count] (or by secondary address where
   Ids[i] is not 0) every minute on the PLC's own serial port through an M-Bus level converter
   (for example Relay PW20 or AnDi 4; 2400 baud, 8 data bits, even parity, 1 stop bit).

   Watch: Port.Ready, Meters.Error, Meters.Ok, Meters.ErrorId, Meters.Failures, Meters.Energy,
   Meters.Volume, Meters.Power, Meters.VolumeFlow, Meters.FlowTemperature, Meters.ReturnTemperature,
   and Last (FB_MBUS_DECODE) for the whole answer of the meter read last: Last.Id,
   Last.Manufacturer, Last.Count, Last.Quantity[i], Last.Value[i].
   To find the meters, read with Addresses[1] := 254 when one meter alone is on the line, or ping
   the addresses with FB_MBUS_MASTER and Mode := 1. *)
PROGRAM Main
VAR
    Port : FB_SERIAL_PORT;
    Meters : FB_MBUS_METERS;
    Last : FB_MBUS_DECODE;
    Addresses : ARRAY[1..16] OF INT := [1, 2, 3];
    Ids : ARRAY[1..16] OF DWORD;
    Count : INT := 3;
END_VAR

Port(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2,
     Send := Meters.Send, TxData := Meters.TxData, TxCount := Meters.TxCount);
Meters(Enable := Port.Ready, Count := Count, Addresses := Addresses, SecondaryIds := Ids, Interval := T#60s,
       RxData := Port.RxData, RxCount := Port.RxCount);
Last(Execute := Meters.TelegramReady, First := Meters.First, CI := Meters.CI, Data := Meters.Data,
     Length := Meters.Length);
END_PROGRAM
