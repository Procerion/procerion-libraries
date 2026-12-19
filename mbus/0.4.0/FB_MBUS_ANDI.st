(* Procerion M-Bus 0.4.0 / MIT
   One input of a Relay AnDi 1-4 (an A/D converter for M-Bus: 0/4-20 mA or 0-10 V sensors) from
   the answer FB_MBUS_DECODE has decoded. Each input of the AnDi is a meter of its own on the bus,
   with its own primary and secondary address, so read each input as a meter and give its
   decoder to this block:
     Meter(Execute := Bus.TelegramReady, First := Bus.First, CI := Bus.CI, Data := Bus.Data,
           Length := Bus.Length);
     Input(Meter := Meter);

   The AnDi answers with three records in the unit configured for the input (MBCONF): the lower
   limit of the range (VIFE 16#40), the upper limit (VIFE 16#48) and the measured value, then
   DIF 0F and an info byte.
     Valid          the answer is from an AnDi (manufacturer REL) and has the measured value
     Value          the measured value in the unit of Quantity (see FB_MBUS_DECODE), for example
                    12 external temperature C or 13 pressure bar; Vif is the VIF as configured
     Lower, Upper   the values at 0/4 mA or 0 V and at 20 mA or 10 V
     RangeOverflow  the last measurement was above the range (status bit 5)
     NotCalibrated  the input's calibration is lost (status bit 4; the supplier recalibrates)
     EepromError    the configuration memory has a checksum error (status bit 3; configure again)
     Input          1..4, the input of the AnDi that answered (info bits 1-2)
     CurrentMode    TRUE for a current input, FALSE for a voltage input (info bit 0)
     WriteProtected the AnDi refuses new settings (info bit 3)
     Modules        the info byte's bits 4-7 as the AnDi gives them (which inputs it has)
   Source: Relay's manual «AnDi 1 to AnDi 4», version 1.2, section 4 (M-Bus generation 30-3F). *)
FUNCTION_BLOCK FB_MBUS_ANDI
VAR_IN_OUT
    Meter : FB_MBUS_DECODE;
END_VAR
VAR_OUTPUT
    Valid : BOOL;
    Value : LREAL;
    Quantity : INT;
    Vif : WORD;
    Lower : LREAL;
    Upper : LREAL;
    RangeOverflow : BOOL;
    NotCalibrated : BOOL;
    EepromError : BOOL;
    Input : INT;
    CurrentMode : BOOL;
    WriteProtected : BOOL;
    Modules : BYTE;
END_VAR
VAR
    i : INT;
    Found : BOOL;
    Info : BYTE;
END_VAR

Found := FALSE;
FOR i := 1 TO MIN(Meter.Count, 32) DO
    IF Meter.Vife[i] = 16#40 THEN
        Lower := Meter.Value[i];
    ELSIF Meter.Vife[i] = 16#48 THEN
        Upper := Meter.Value[i];
    ELSIF (Meter.Vife[i] < 0) AND NOT Found THEN
        Found := TRUE;
        Value := Meter.Value[i];
        Quantity := Meter.Quantity[i];
        Vif := Meter.Vif[i];
    END_IF;
END_FOR;
Valid := Found AND NOT Meter.Error AND (Meter.Manufacturer = 'REL');
RangeOverflow := (Meter.Status AND 16#20) <> 0;
NotCalibrated := (Meter.Status AND 16#10) <> 0;
EepromError := (Meter.Status AND 16#08) <> 0;
IF Meter.ManufacturerLength > 0 THEN
    Info := Meter.ManufacturerData[0];
    Input := BYTE_TO_INT(Info AND 16#06) / 2 + 1;
    CurrentMode := (Info AND 16#01) <> 0;
    WriteProtected := (Info AND 16#08) <> 0;
    Modules := Info / 16;
ELSE
    Input := 0;
END_IF;
END_FUNCTION_BLOCK
