# Procerion WAGO Serial 0.1.0

Serial interface modules on the WAGO K-bus with the Procerion runtime (`"io": {"kind": "kbus"}`).
MIT, STruC++ 0.7.0. Written from the process image description in the public module manuals
(750-650, 750-652); no WAGO library code is used.

## Which block

Pick the block that matches the module's process image size, shown in the K-bus table the
runtime prints at start (for example `750-650 in %IW70 (3 words)` = 6 bytes):

| Block | Image | Module | Data bytes per chunk | Layout |
|---|---|---|---|---|
| FB_SERIAL_4 | 4 bytes | 750-650 alternative format (3 data bytes) | 3 | 0 |
| FB_SERIAL_6 | 6 bytes | 750-650 standard format (5 data bytes) | 5 | 0 |
| FB_SERIAL_8 | 8 bytes | 750-652 | 6 | 1 |
| FB_SERIAL_24 | 24 bytes | 750-652 | 22 | 1 |
| FB_SERIAL_48 | 48 bytes | 750-652 | 46 | 1 |

`Layout` selects the status byte: 0 for the 750-650 (input length in bits 4..6, buffer full in
bit 3), 1 for the 750-652 (input length in bits 3..5 plus bits 0..2 of S1, buffer full in bit 6).
Variants not in the manuals here (for example 750-650/003-000) may use either; try 0 first.
`FB_SERIAL` is the core, working on a 48-byte copy of the image with `Size`.

## Use

```
SerIn AT %IB140 : ARRAY[0..5] OF BYTE;
SerOut AT %QB84 : ARRAY[0..5] OF BYTE;
Port : FB_SERIAL_6;

Port(Inputs := SerIn, Outputs := SerOut, Enable := TRUE, Send := Go, TxLength := 12,
    TxData := Message, RxClear := Clear);
```

- `Enable` FALSE holds the module in initialization; TRUE initializes it, then `Ready`.
- `Send` rising edge sends `TxData[0..TxLength-1]` (1..256 bytes) in chunks; `TxBusy` while
  sending, `TxDone` for one call at the end.
- Received bytes are appended to `RxData`, `RxCount` of them; `RxClear` empties the buffer at
  the start of the call. More than 256 bytes set `RxOverflow`.
- `BufferFull`: the module's receive buffer is (almost) full; read faster.
  `LineError` (750-652): parity, framing or overrun error.
- `State`: 0 disabled, 1 waiting for the init acknowledge, 2 waiting for it to drop, 3 ready.
- `ErrorId`: 1 size or layout invalid, 2 `TxLength` outside 1..256.

Throughput: one chunk per one or two bus cycles, depending on how fast the module
acknowledges, so a 6-byte module at a 10 ms cycle moves 250 to 500 bytes/s each way. Use a larger process image (750-652) or a faster cycle for more.

`Main.st` is an echo test for the lab node.
