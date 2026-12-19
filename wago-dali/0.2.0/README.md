# Procerion WAGO DALI 0.2.0

0.2.0 takes times as TIME, the way TON and TOF do (for example `T#500ms`,
`T#5s`, `T#1h`), instead of REAL seconds. Behaviour is otherwise unchanged from 0.1.0;
the blocks still compute in seconds inside, and the other exports are unchanged.

| Block | 0.1.0 → 0.2.0 |
|---|---|
| `FB_DALI_EASY` | `DimTimeS`, `CycleTimeS`, `WatchdogPeriodS` → `DimTime`, `CycleTime`, `WatchdogPeriod` |

DALI Multi-Master 753-647 on the WAGO K-bus with the Procerion runtime (`"io": {"kind": "kbus"}`).
MIT, STruC++ 0.7.0. Written from the process image description in the public module manual;
no WAGO library code is used.

## FB_DALI_EASY

The module's factory default "Easy mode": the 24-byte process image works like push buttons
for 64 short addresses, 16 groups, broadcast and 16 scenes, and reports ON and error status for
each address and group. The DALI line must already be addressed (for example with the WAGO
DALI Configurator or by the ballasts' installer). One- or two-button mode is set in the module
and shown in `TwoButtonMode`.

```
DaliIn AT %IB88 : ARRAY[0..23] OF BYTE;
DaliOut AT %QB32 : ARRAY[0..23] OF BYTE;
Dali : FB_DALI_EASY;

Dali(Inputs := DaliIn, Outputs := DaliOut, Execute := Go, Command := 1, Target := 5,
    CycleTime := T#10ms);
```

| Command | Meaning | Two-button mode | One-button mode |
|---|---|---|---|
| 1 ON | switch on | short press A | short press A if the status is OFF |
| 2 OFF | switch off | short press B | address: short A if ON; group: short B |
| 3 TOGGLE | ON or OFF from the status | | |
| 4 BRIGHTER | dim up for `DimTime` | long press A | long press A (module picks direction) |
| 5 DARKER | dim down for `DimTime` | long press B | long press A (module picks direction) |
| 6 SCENE | recall `Scene` 0..15 | pulse | pulse |

`Target`: 0..63 short address, 64..79 group 0..15, 80 broadcast (broadcast ON and OFF have
their own bits). A short press is 0.1 s, a long press `DimTime` (at least 0.6 s), followed by a
0.2 s pause. One command at a time: `Busy`, then `Done` for one call. Outputs `On[0..63]`,
`Failure[0..63]`, `GroupOn[0..15]`, `GroupFailure[0..15]`, `BroadcastOn`.

Easy mode cannot set an arc level directly; that needs the module's "Full mode" (mailbox),
which is not described in the public manual.

`Main.st` switches all lamps on the lab node every 5 seconds.
