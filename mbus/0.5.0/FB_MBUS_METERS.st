(* Procerion M-Bus 0.5.0 / MIT
   Reads a list of up to 16 meters one after the other, every Interval, and keeps each meter's
   usual values. It uses FB_MBUS_MASTER and FB_MBUS_DECODE inside; like them it does not own the
   line: give it the bytes received and pass Send, TxData and TxCount on to the port.
     Port(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2,
          Send := Meters.Send, TxData := Meters.TxData, TxCount := Meters.TxCount);
     Meters(Enable := TRUE, Count := 2, Addresses := Addresses, SecondaryIds := Ids,
            RxData := Port.RxData, RxCount := Port.RxCount);

   Meter i is read at the primary address Addresses[i] (0..250, or 254 for the only meter on the
   line), or by its secondary address when SecondaryIds[i] is not 0 (the identification number
   written as hex, 16#12345678 for 12345678). A round starts when Enable becomes TRUE and then
   every Interval; a round that takes longer than Interval is followed by the next at once.

   Per meter: Ok (the last reading succeeded), ErrorId (1 the inputs, 2 no answer, 4 no meter
   with the secondary address, 5 a garbled answer (two meters at one address?), 11-13 the answer could not be decoded: 10 + FB_MBUS_DECODE's
   ErrorId), Failures (readings in a row that failed), Id, Medium and Status from the answer, and
   Energy (kWh), Volume (m3), Power (kW), VolumeFlow (m3/h), FlowTemperature, ReturnTemperature
   and ExternalTemperature (C) and Pressure (bar), 0 when the meter does not give them. An input
   of a Relay AnDi is a meter of its own; its measured value is here as ExternalTemperature or
   Pressure when it is configured as one of them (its limits are left out).
   A meter that fails keeps its last values. Error is TRUE while the last reading of one of the
   meters failed.

   Reading is the meter being read (0 between rounds). NewReading is TRUE for one call when
   meter Last has been read, well or not; Rounds counts the rounds done. The telegrams pass
   through (TelegramReady, First, CI, Data, Length, for meter Reading), so another FB_MBUS_DECODE
   can take more from them than the values above. *)
FUNCTION_BLOCK FB_MBUS_METERS
VAR_INPUT
    Enable : BOOL;
    Count : INT;
    Addresses : ARRAY[1..16] OF INT;
    SecondaryIds : ARRAY[1..16] OF DWORD;
    Interval : TIME := T#60s;
    Timeout : TIME := T#1s;
    Pause : TIME := T#50ms;
    Retries : INT := 2;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
END_VAR
VAR_OUTPUT
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
    Error : BOOL;
    Reading : INT;
    NewReading : BOOL;
    Last : INT;
    Rounds : UDINT;
    Ok : ARRAY[1..16] OF BOOL;
    ErrorId : ARRAY[1..16] OF INT;
    Failures : ARRAY[1..16] OF UDINT;
    Id : ARRAY[1..16] OF UDINT;
    Medium : ARRAY[1..16] OF BYTE;
    Status : ARRAY[1..16] OF BYTE;
    Energy : ARRAY[1..16] OF LREAL;
    Volume : ARRAY[1..16] OF LREAL;
    Power : ARRAY[1..16] OF LREAL;
    VolumeFlow : ARRAY[1..16] OF LREAL;
    FlowTemperature : ARRAY[1..16] OF LREAL;
    ReturnTemperature : ARRAY[1..16] OF LREAL;
    ExternalTemperature : ARRAY[1..16] OF LREAL;
    Pressure : ARRAY[1..16] OF LREAL;
    TelegramReady : BOOL;
    First : BOOL;
    CI : BYTE;
    Data : ARRAY[0..255] OF BYTE;
    Length : INT;
END_VAR
VAR
    Bus : FB_MBUS_MASTER;
    Meter : FB_MBUS_DECODE;
    Wait : TON;
    Go : BOOL;
    Next : INT := 1;
    Current : INT;
    Total : INT;
    i : INT;
END_VAR

NewReading := FALSE;
Total := LIMIT(0, Count, 16);
Current := LIMIT(1, Next, 16);
Bus(Execute := Go, Mode := 0, Address := Addresses[Current], Secondary := SecondaryIds[Current] <> 0,
    SecondaryId := SecondaryIds[Current], Timeout := Timeout, Pause := Pause, Retries := Retries,
    RxData := RxData, RxCount := RxCount);
Send := Bus.Send;
TxData := Bus.TxData;
TxCount := Bus.TxCount;
Meter(Execute := Bus.TelegramReady, First := Bus.First, CI := Bus.CI, Data := Bus.Data, Length := Bus.Length);
TelegramReady := Bus.TelegramReady;
First := Bus.First;
CI := Bus.CI;
Data := Bus.Data;
Length := Bus.Length;

(* the time since the round started; Go is FALSE for one call between two meters, so the
   master sees a new rising edge *)
Wait(IN := Enable, PT := Interval);
IF Go AND (Bus.Done OR Bus.Error) THEN
    IF Bus.Done THEN
        Id[Current] := Meter.Id;
        Medium[Current] := Meter.Medium;
        Energy[Current] := Meter.Energy;
        Volume[Current] := Meter.Volume;
        Power[Current] := Meter.Power;
        VolumeFlow[Current] := Meter.VolumeFlow;
        FlowTemperature[Current] := Meter.FlowTemperature;
        ReturnTemperature[Current] := Meter.ReturnTemperature;
        ExternalTemperature[Current] := Meter.ExternalTemperature;
        Pressure[Current] := Meter.Pressure;
        Status[Current] := Meter.Status;
        IF Meter.Error THEN
            ErrorId[Current] := 10 + Meter.ErrorId;
        ELSE
            ErrorId[Current] := 0;
        END_IF;
    ELSE
        ErrorId[Current] := Bus.ErrorId;
    END_IF;
    Ok[Current] := ErrorId[Current] = 0;
    IF Ok[Current] THEN
        Failures[Current] := 0;
    ELSE
        Failures[Current] := Failures[Current] + 1;
    END_IF;
    NewReading := TRUE;
    Last := Current;
    Go := FALSE;
    Next := Next + 1;
    IF Next > Total THEN
        Rounds := Rounds + 1;
        Reading := 0;
    END_IF;
ELSIF NOT Enable THEN
    Next := 1;
    Reading := 0;
ELSIF Next > Total THEN
    Reading := 0;
    IF Wait.Q AND (Total > 0) THEN
        Next := 1;
        Wait(IN := FALSE);
    END_IF;
ELSIF NOT Go AND NOT Bus.Busy THEN
    Go := TRUE;
    Reading := Current;
END_IF;

Error := FALSE;
FOR i := 1 TO Total DO
    IF ErrorId[i] <> 0 THEN
        Error := TRUE;
    END_IF;
END_FOR;
END_FUNCTION_BLOCK
