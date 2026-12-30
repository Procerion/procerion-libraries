(* A serial port of the PLC, or a TCP connection to a serial-to-Ethernet converter, read and
   written by the program. Needs a program built by the Procerion Runtime adapter 0.11.2 or later
   (runtime v0.82.0); the runtime on the PLC may be older.

     Port  '/dev/serial'          the PFC200's own RS-232/RS-485 port (the mode is set in the WBM)
           '/dev/ttyUSB0'         a USB adapter
           'COM3'                 a port on a Windows PC (the simulation in Studio)
           'tcp://192.0.2.20:4001'  a converter or gateway on the network (an IPv4 address)
           'udp://192.0.2.20:21105' a device that takes datagrams; needs the adapter 0.11.15 or later

   Call it every cycle. With Enable TRUE the port is opened (again 5 s after an error), and each
   call gives what has arrived since the last one in RxData[0..RxCount-1] (at most 256 bytes; a
   byte stream, so a message may come in parts). A rising edge on Send sends TxData[0..TxCount-1];
   Done is TRUE for that cycle when the line took the bytes. Nothing waits: the scan goes on.

   Over udp:// each call gives one whole datagram (the first 256 bytes of it), and each Send makes one.
   Ready then only says that the port is open: UDP does not tell whether anyone answers.

   Parity: 0 none, 1 odd, 2 even. Ready is TRUE while the port is open (a TCP connection made).
   ErrorId: -1 settings, -2 more than 16 ports open, -3 the port cannot be opened, -4 the port or
   the connection was lost, -5 another block has the port, -6 not open, -7 the line's send buffer was full, so
   only the first bytes went (they are counted in TxTotal). ErrorText says more.

   Example, a smart meter's HAN port with the ams-han library (2400 baud, 8E1):
     Han(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2);
     Frame(Data := Han.RxData, Count := Han.RxCount);
     Meter(Execute := Frame.FrameReady, Info := Frame.Info, InfoLength := Frame.InfoLength); *)
FUNCTION_BLOCK FB_SERIAL_PORT
VAR_INPUT
    Enable : BOOL;
    Port : STRING(63) := '/dev/serial';
    Baud : DINT := 9600;
    Parity : INT := 0;
    DataBits : INT := 8;
    StopBits : INT := 1;
    Send : BOOL;
    TxData : ARRAY[0..255] OF BYTE;
    TxCount : INT;
END_VAR
VAR_OUTPUT
    Ready : BOOL;
    Done : BOOL;
    Error : BOOL;
    ErrorId : DINT;
    ErrorText : STRING(127);
    RxData : ARRAY[0..255] OF BYTE;
    RxCount : INT;
    RxTotal : UDINT;
    TxTotal : UDINT;
END_VAR
VAR
    Handle : DINT := -1;
    Result : DINT;
    Sent : DINT;
    SendBefore : BOOL;
    Retry : TON;
END_VAR

Done := FALSE;
RxCount := 0;
IF NOT Enable THEN
    IF Handle >= 0 THEN
        {external
            int32_t procerion_serial_close(int32_t handle);
            procerion_serial_close(HANDLE);
        }
        Handle := -1;
    END_IF;
    Ready := FALSE;
    Error := FALSE;
    ErrorId := 0;
    ErrorText := '';
    Retry(IN := FALSE);
ELSE
    Retry(IN := Error AND (Handle < 0), PT := T#5s);
    IF (Handle < 0) AND (NOT Error OR Retry.Q) THEN
        {external
            int32_t procerion_serial_open(const char *name, int32_t baud, int32_t parity, int32_t data_bits, int32_t stop_bits);
            void procerion_serial_error(char *out, int32_t size);
            RESULT = procerion_serial_open(PORT.get().c_str(), BAUD, PARITY, DATABITS, STOPBITS);
            if (RESULT < 0) {
                char text[128];
                procerion_serial_error(text, sizeof text);
                ERRORTEXT = text;
            }
        }
        Retry(IN := FALSE);
        IF Result >= 0 THEN
            Handle := Result;
            Error := FALSE;
            ErrorId := 0;
            ErrorText := '';
        ELSE
            Error := TRUE;
            ErrorId := Result;
        END_IF;
    END_IF;
    IF Handle >= 0 THEN
        {external
            int32_t procerion_serial_read(int32_t handle, uint8_t *buffer, int32_t size);
            int32_t procerion_serial_close(int32_t handle);
            void procerion_serial_error(char *out, int32_t size);
            uint8_t buffer[256];
            RESULT = procerion_serial_read(HANDLE, buffer, 256);
            for (int32_t i = 0; i < RESULT; ++i) {
                RXDATA[i] = buffer[i];
            }
            if (RESULT < 0) {
                char text[128];
                procerion_serial_error(text, sizeof text);
                ERRORTEXT = text;
                procerion_serial_close(HANDLE);
            }
        }
        IF Result < 0 THEN
            Handle := -1;
            Ready := FALSE;
            Error := TRUE;
            ErrorId := Result;
        ELSE
            RxCount := DINT_TO_INT(Result);
            RxTotal := RxTotal + DINT_TO_UDINT(Result);
            {external
                int32_t procerion_serial_state(int32_t handle);
                RESULT = procerion_serial_state(HANDLE);
            }
            Ready := Result = 1;
        END_IF;
    END_IF;
    IF Send AND NOT SendBefore AND (Handle >= 0) AND Ready THEN
        {external
            int32_t procerion_serial_write(int32_t handle, const uint8_t *buffer, int32_t size);
            int32_t procerion_serial_close(int32_t handle);
            void procerion_serial_error(char *out, int32_t size);
            uint8_t buffer[256];
            int32_t count = TXCOUNT;
            if (count < 0) count = 0;
            if (count > 256) count = 256;
            for (int32_t i = 0; i < count; ++i) {
                buffer[i] = static_cast<uint8_t>(iec_unwrap(TXDATA[i]));
            }
            int32_t written = procerion_serial_write(HANDLE, buffer, count);
            RESULT = written;
            SENT = written > 0 ? written : 0;
            if (written >= 0 && written < count) {
                RESULT = -7;
                ERRORTEXT = "the line's send buffer was full; only the first bytes went";
            } else if (written < 0) {
                char text[128];
                procerion_serial_error(text, sizeof text);
                ERRORTEXT = text;
                procerion_serial_close(HANDLE);
            }
        }
        IF Result >= 0 THEN
            Done := TRUE;
            Error := FALSE;
            ErrorId := 0;
            ErrorText := '';
            TxTotal := TxTotal + DINT_TO_UDINT(Result);
        ELSIF Result = -7 THEN
            TxTotal := TxTotal + DINT_TO_UDINT(Sent);
            Error := TRUE;
            ErrorId := Result;
        ELSE
            Handle := -1;
            Ready := FALSE;
            Error := TRUE;
            ErrorId := Result;
        END_IF;
    END_IF;
END_IF;
SendBefore := Send;
END_FUNCTION_BLOCK
