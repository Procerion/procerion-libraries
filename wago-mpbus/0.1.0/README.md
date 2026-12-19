# Procerion WAGO MP-Bus 0.1.0

MP-Bus master module 750-643 (Belimo MP-Bus) on the WAGO K-bus with the Procerion runtime
(`"io": {"kind": "kbus"}`). MIT, STruC++ 0.7.0. Written from the process image and message
code description in the public module manual; no WAGO library code is used.

## FB_MPBUS

The module protocol: toggle handshake (DR/DA in C1/S1), every message split into two packets
(DPID 0 and 1) of five data bytes with a shared transaction number, and the message codes.
The block initializes the module on `Enable` and then sends one request at a time.

```
MpIn AT %IB32 : ARRAY[0..7] OF BYTE;
MpOut AT %QB0 : ARRAY[0..7] OF BYTE;
Mp : FB_MPBUS;

Mp(Inputs := MpIn, Outputs := MpOut, Enable := TRUE, Execute := Go, MsgCode := 2,
    TxData := Request, CycleTimeS := 0.01);
```

| MsgCode | Request (`TxData[0..9]`) | Reply (`RxData[0..9]`) |
|---|---|---|
| 2 TEST | `[0]` count 1..8, `[1..4]`, `[5..8]` bytes | `[0]` count, the bytes back in `[1..4]`, `[5..8]` |
| 3 COM_T0 | broadcast telegram | confirmation only |
| 4 COM_T1 | telegram | reply telegram including length and cross parity |
| 5 COM_T2 | telegram | `[0]` command byte sent, then the reply telegram |
| 6 FM | `[0]` macro ID, then parameters | `[0]` macro ID, then results |

Telegrams are given without length and cross parity; the module adds and checks them.
`TxData[0..4]` travel in the first packet and `TxData[5..9]` in the second. A reply with the
module's ERR bit gives `ErrorId` 3, the error number in `RxData[0]` and the extended error
status in `RxData[1]`.

Function macros for addressing (from the manual; the unit of the waiting time is not stated):

| Macro | Request | Reply |
|---|---|---|
| 1 addressing by service pin | `[1]` address 1..8, `[2..3]` max. waiting time | `[1]` start byte of the device, `[2..4]`, `[5..8]` serial number |
| 2 addressing by serial number | `[1]` address 1..8, `[2..4]`, `[5..6]` serial number | as macro 1 |

Status outputs: `SupplyMissing` (no 24 V on the MP-Bus), `ExternalMaster` (a hand-held
MFT-H or PC tool is connected), `ModuleError`, `MacroActive`. `Unsolicited` counts replies
that did not belong to a request.

## What is missing

The content of MP-Bus telegrams (start byte, Belimo command numbers, parameters and scaling for
dampers, valves, VAV and sensors) is not in the module manual. Device blocks (setpoint, actual
position, sensor values) come when we have a public description of the MP protocol or traffic
captured from a real actuator.

## Lab

`MotorTest.st` (with `FB_MPBUS.st`) is for a Belimo MP actuator at position 13: SET_RELATIVE and
GET_RELATIVE with a telegram format that is still a hypothesis (start byte = length in the upper
four bits, address - 1 in the lower; position in hundredths of a percent, high byte first), and
a raw mode for other telegrams. Without an actuator the module answers every telegram with
error number 254 (observed 19.11.2026).


`Main.st` initializes the 750-643 at position 13 of the lab node and runs the module test with
four bytes every 2 seconds. Verified on 19.11.2026 on the 750-8212: Ready, 4 of 4 tests echoed
correctly, MP-Bus supply present, 0 I/O errors.
