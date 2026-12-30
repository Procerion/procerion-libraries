# Procerion Serial 0.1.1

A serial port of the PLC read and written by the program: the PFC200's own RS-232/RS-485 port
(`/dev/serial`), a USB adapter (`/dev/ttyUSB0`), a COM port on a Windows PC, or a
serial-to-Ethernet converter on the network (`tcp://192.0.2.20:4001`). New in 0.1.1:
`udp://192.0.2.20:21105`, a device that takes datagrams, such as the command station of a model
railway (`libraries/model-railway`). It needs a program built by the adapter 0.11.15 (runtime
v0.98.0). Each call then gives one whole datagram (at most 256 bytes) and each `Send` makes one;
`Ready` does not say whether anyone answers. The block is the same as in 0.1.0. MIT, STruC++ 0.8.1,
needs a program built by the Procerion Runtime adapter 0.11.2 or later (runtime v0.82.0): the
glue it compiles into the program, `abi/procerion_serial.cpp`, opens the port, so the runtime on
the PLC may be older. A serial module on the K-bus (750-650/652) uses `libraries/wago-serial`.

## FB_SERIAL_PORT

Call it every cycle. Nothing waits: each call gives the bytes that arrived since the last one,
and sends what it is given at once.

| Input | |
|---|---|
| `Enable` | opens the port, closes it when FALSE |
| `Port` | the port's name, see above |
| `Baud`, `Parity`, `DataBits`, `StopBits` | the line; parity 0 none, 1 odd, 2 even (no effect over TCP) |
| `Send`, `TxData`, `TxCount` | a rising edge on `Send` sends `TxData[0..TxCount-1]` (at most 256 bytes) |

| Output | |
|---|---|
| `Ready` | the port is open, the TCP connection made |
| `Done` | TRUE for the cycle in which the line took the bytes |
| `RxData`, `RxCount` | what arrived since the last call (at most 256 bytes; a message may come in parts) |
| `RxTotal`, `TxTotal` | bytes received and sent |
| `Error`, `ErrorId`, `ErrorText` | see below |

After an error the block opens the port again every 5 s while `Enable` is TRUE. ErrorId:
−1 the settings, −2 more than 16 ports open, −3 the port cannot be opened, −4 the port or the
connection was lost, −5 another block has the port, −6 not open, −7 the send buffer was full
and only the first bytes went.

## Example

A smart meter's HAN port with `libraries/ams-han` (2400 baud, 8 data bits, even parity):

```
Han(Enable := TRUE, Port := '/dev/serial', Baud := 2400, Parity := 2);
Frame(Data := Han.RxData, Count := Han.RxCount);
Meter(Execute := Frame.FrameReady, Info := Frame.Info, InfoLength := Frame.InfoLength);
```

`Main.st` logs what arrives on `/dev/serial` and sends a line on a button.

## Status

Tested in `crates/procerion-runtime/tests/serial_port.rs` over TCP on 127.0.0.1 (receive, send,
a lost connection, ports that cannot be used, a meter's frame through the HAN blocks). The
serial port itself is tried on the PFC200.
