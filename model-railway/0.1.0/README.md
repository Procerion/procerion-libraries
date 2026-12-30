# Procerion Model railway 0.1.0

Runs a digital model railway (DCC) from the PLC: trains, turnouts, signals, block sections and a level
crossing. The PLC talks to a **command station** over the network with the Z21 LAN protocol; the station
makes the signal in the rails.

It is written from Roco's published *Z21 LAN protocol specification* 1.13 and tested against a simulated
station (`crates/procerion-runtime/tests/model_railway.rs`). **It has not been tried on a real railway yet.**
Try it first with one train, a hand on the stop button, and the power limited to what the track can take.

## What you need

- A command station with a network port that speaks the Z21 LAN protocol: Roco/Fleischmann **Z21** (black), or
  **z21** (white). A *z21 start* must be unlocked with its code before it listens to the network. Stations
  by others that offer the protocol, such as the **YaMoRC YD7001**, should work the same way; how much of the
  protocol each of them answers is not known, so tell us what you find.
- The Procerion Runtime v0.98.0 or later on a PLC, or **Simulate** in Logic Studio on a PC: the PC then runs
  the program, and no PLC is needed.
- To let trains follow each other: feedback from the track, on the R-Bus (Roco 10808 and others), or on
  the LocoNet through the station.

## Use

Put the blocks in one task of 20 ms, the station first:

```iecst
Line(Enable := TRUE, Port := 'udp://192.168.0.111:21105',
     Send := Station.Send, TxData := Station.TxData, TxCount := Station.TxCount);
Station(Ready := Line.Ready, RxData := Line.RxData, RxCount := Line.RxCount, PowerOn := PowerOn);
Loco(Station := Station, Enable := TRUE, Address := 3, Speed := 40.0);
Points(Station := Station, Address := 1, Straight := TRUE);
Track(Station := Station, Module := 1, Input := 1);
```

192.168.0.111 is the address a Z21 has from the factory; the PLC must be in the same network. `Main.st` is
a whole small program.

| Block | |
|---|---|
| `FB_Z21` | The command station: power, stop, current, temperature, feedback, and the messages for the others |
| `FB_LOCO` | One locomotive: speed 0–100 % with a ramp, direction, F0–F28, emergency stop; shows what a handset does |
| `FB_TURNOUT` | One turnout, or anything with two positions: one at a time, with a pulse, a new try and an optional contact |
| `FB_DCC_SIGNAL` | A signal on a decoder that takes a number for the picture (extended accessory) |
| `FB_FEEDBACK` | Whether a piece of track is occupied, without flicker |
| `FB_BLOCKS` | Up to 32 blocks, and which train has each of them |
| `FB_TRAIN` | Drives a train round a route of blocks, with stops at stations; never into a block another has |
| `FB_CROSSING` | A level crossing: lamps, bell and barriers, and when the train may pass |

What each input and output does stands in the blocks themselves.

## Good to know

- **Who drives:** with `Enable` FALSE on `FB_LOCO`, a handset or an app drives, and the program sees it. With
  `Enable` TRUE, the program sets the speed again a second after someone else changed it.
- **Another turnout moves**, four numbers away: makers count differently. Set `TurnoutShift` of `FB_Z21` to 4.
- **Without power** every train's speed is taken to zero, so none rushes off when the power comes back.
- **The last carriage must be seen** by the feedback: it needs a lamp, or an axle with a resistor. A block is free when
  nothing in it takes current.
- A station tells of at most 16 locomotives to each client.
- **Not a safety system.** The emergency stop of the railway is the button on the station or its handset.

Not here yet: programming of decoders (CV), RailCom, and LocoNet or XpressNet without a command station with a
network port.

Z21 is a trademark of Modelleisenbahn GmbH, YaMoRC of its owner, and LocoNet of Digitrax, Inc.
