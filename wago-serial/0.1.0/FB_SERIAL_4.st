(* Procerion WAGO Serial 0.1.0 / MIT
   FB_SERIAL for a serial module with a 4-byte process image: 750-650 variants with 3 data bytes (alternative format, for example /003-000 in 4-byte mode).
   Inputs and Outputs are the module's bytes in the process image, for example
     SerIn AT %IB136 : ARRAY[0..3] OF BYTE;  SerOut AT %QB80 : ARRAY[0..3] OF BYTE;
   (addresses from the K-bus table the runtime prints at start). Layout: 0 for the 750-650
   status byte, 1 for the 750-652 one (default 0). See FB_SERIAL for the rest. *)
FUNCTION_BLOCK FB_SERIAL_4
VAR_IN_OUT
    Inputs : ARRAY[0..3] OF BYTE;
    Outputs : ARRAY[0..3] OF BYTE;
END_VAR
VAR_INPUT
    Layout : USINT := 0;
    Enable : BOOL := FALSE;
    Send : BOOL := FALSE;
    TxLength : INT := 0;
    TxData : ARRAY[0..255] OF BYTE;
    RxClear : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Ready : BOOL := FALSE;
    State : INT := 0;
    TxBusy : BOOL := FALSE;
    TxDone : BOOL := FALSE;
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT := 0;
    RxOverflow : BOOL := FALSE;
    BufferFull : BOOL := FALSE;
    LineError : BOOL := FALSE;
    Error : BOOL := FALSE;
    ErrorId : INT := 0;
END_VAR
VAR
    Port : FB_SERIAL;
    ImageIn : ARRAY[0..47] OF BYTE;
    ImageOut : ARRAY[0..47] OF BYTE;
    i : INT;
END_VAR

FOR i := 0 TO 3 DO
    ImageIn[i] := Inputs[i];
END_FOR;
Port(ImageIn := ImageIn, ImageOut := ImageOut, Size := 4, Layout := Layout, Enable := Enable,
    Send := Send, TxLength := TxLength, TxData := TxData, RxClear := RxClear);
FOR i := 0 TO 3 DO
    Outputs[i] := ImageOut[i];
END_FOR;
Ready := Port.Ready;
State := Port.State;
TxBusy := Port.TxBusy;
TxDone := Port.TxDone;
RxData := Port.RxData;
RxCount := Port.RxCount;
RxOverflow := Port.RxOverflow;
BufferFull := Port.BufferFull;
LineError := Port.LineError;
Error := Port.Error;
ErrorId := Port.ErrorId;
END_FUNCTION_BLOCK
