(* Procerion M-Bus 0.5.0 / MIT
   Builds the configuration telegrams of a Relay AnDi 1-4 input, from Relay's manual «AnDi 1 to
   AnDi 4», version 1.2, section 4 (M-Bus generation 30-3F). It sends nothing itself: give Data
   and Length to FB_MBUS_MASTER with Mode 3 and UserCI 16#51:
     Setup(Command := 0, NewAddress := 21, Id := 21212121, Version := Meter.Version, Vif := 16#68,
           Lower := 2000, Upper := 20000);
     Bus(Execute := Write, Mode := 3, Address := 14, UserCI := 16#51, UserData := Setup.Data,
         UserLength := Setup.Length, ...);
   The AnDi stores the settings in its EEPROM and acknowledges with E5; it refuses them when it
   is write protected. Read it again afterwards to check (FB_MBUS_ANDI).

   Command 0  configure the input at the address: NewAddress (1..250), Id (the secondary address,
              0..99999999), Manufacturer (16#48AC = REL), Version (the generation the AnDi
              reports, 16#30..16#3F: Meter.Version), Medium (16#19 = A/D converter, as the AnDi
              reports it), Vif (the unit, 16#00..16#7A without the extension bit, for example
              16#65 external temperature 0.01 C, 16#68 pressure 1 mbar) and Lower/Upper, the
              values at 0/4 mA or 0 V and at 20 mA or 10 V in that unit. Input (1..4) is the
              input that answers on address 254.
   Command 1  choose the input (1..4) that answers on address 254.
   Command 2  write protect the AnDi; only the button inside the housing removes it.
   Current or voltage mode is set by jumpers inside the AnDi; 4-20 mA or 0-20 mA is not part of
   this telegram (MBCONF).

   Error is TRUE while an input is out of range (ErrorId 1 command, 2 NewAddress, 3 Id,
   4 Version, 5 Vif, 6 Input); Length is then 0. *)
FUNCTION_BLOCK FB_MBUS_ANDI_SETUP
VAR_INPUT
    Command : INT := 0;
    NewAddress : INT := 1;
    Id : UDINT := 0;
    Manufacturer : WORD := 16#48AC;
    Version : BYTE := 0;
    Medium : BYTE := 16#19;
    Vif : BYTE := 16#65;
    Lower : INT := 0;
    Upper : INT := 10000;
    Input : INT := 1;
END_VAR
VAR_OUTPUT
    Error : BOOL;
    ErrorId : INT;
    Data : ARRAY[0..255] OF BYTE;
    Length : INT;
END_VAR
VAR
    Rest : UDINT;
    k : INT;
    Low : INT;
    High : INT;
END_VAR

ErrorId := 0;
IF (Command < 0) OR (Command > 2) THEN
    ErrorId := 1;
ELSIF (Input < 1) OR (Input > 4) THEN
    ErrorId := 6;
ELSIF Command = 0 THEN
    IF (NewAddress < 1) OR (NewAddress > 250) THEN
        ErrorId := 2;
    ELSIF Id > 99999999 THEN
        ErrorId := 3;
    ELSIF (Version < 16#30) OR (Version > 16#3F) THEN
        ErrorId := 4;
    ELSIF Vif > 16#7A THEN
        ErrorId := 5;
    END_IF;
END_IF;
Error := ErrorId <> 0;
Length := 0;
IF NOT Error THEN
    IF Command = 0 THEN
        Data[0] := 16#01; (* DIF: 8-bit integer *)
        Data[1] := 16#7A; (* VIF: bus address *)
        Data[2] := INT_TO_BYTE(NewAddress);
        Data[3] := 16#07; (* DIF: 64-bit integer *)
        Data[4] := 16#79; (* VIF: enhanced identification *)
        Rest := Id;
        FOR k := 0 TO 3 DO
            Low := UDINT_TO_INT(Rest MOD 10);
            Rest := Rest / 10;
            High := UDINT_TO_INT(Rest MOD 10);
            Rest := Rest / 10;
            Data[5 + k] := INT_TO_BYTE(High * 16 + Low);
        END_FOR;
        Data[9] := WORD_TO_BYTE(Manufacturer AND 16#FF);
        Data[10] := WORD_TO_BYTE(Manufacturer / 256);
        Data[11] := Version;
        Data[12] := Medium;
        Data[13] := 16#02; (* DIF: 16-bit integer *)
        Data[14] := Vif OR 16#80;
        Data[15] := 16#40; (* VIFE: lower limit value *)
        Data[16] := WORD_TO_BYTE(INT_TO_WORD(Lower) AND 16#FF);
        Data[17] := WORD_TO_BYTE(INT_TO_WORD(Lower) / 256);
        Data[18] := 16#02;
        Data[19] := Vif OR 16#80;
        Data[20] := 16#48; (* VIFE: upper limit value *)
        Data[21] := WORD_TO_BYTE(INT_TO_WORD(Upper) AND 16#FF);
        Data[22] := WORD_TO_BYTE(INT_TO_WORD(Upper) / 256);
        Data[23] := 16#0F; (* manufacturer data: the input for address 254 *)
        Data[24] := INT_TO_BYTE(Input - 1);
        Length := 25;
    ELSIF Command = 1 THEN
        Data[0] := 16#0F;
        Data[1] := INT_TO_BYTE(Input - 1);
        Length := 2;
    ELSE
        Data[0] := 16#0F;
        Data[1] := 16#55;
        Length := 2;
    END_IF;
END_IF;
END_FUNCTION_BLOCK
