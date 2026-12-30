(* Drives one train round a route of blocks. Give Speed to its FB_LOCO.

   Route has the numbers of the blocks in the order the train comes to them, at least three, and then zeros;
   after the last it begins again with the first, which is where the train stands when Place turns TRUE.
   StopFor[n] is how long it waits in the n-th block of the route: a station.
   AtEnd[block] is a sensor (or a short piece of track with its own feedback) near the end of each block. In a
   block where the train must stop, it goes on with Creep and stops there. Without one, it stops as soon as
   it has come into the block.

   Run FALSE: the train goes on to the first block of its route, and stays there. *)
FUNCTION_BLOCK FB_TRAIN
VAR_IN_OUT
    Blocks : FB_BLOCKS;
END_VAR
VAR_INPUT
    Number : INT := 1;              (* another for each train *)
    Place : BOOL;
    Run : BOOL;
    Halt : BOOL;                    (* no power, or every train is stopped: the train stands, and so do its clocks *)
    Route : ARRAY[1..16] OF INT;
    StopFor : ARRAY[1..16] OF TIME;
    HasEnd : ARRAY[1..32] OF BOOL;  (* the block has a sensor near its end *)
    AtEnd : ARRAY[1..32] OF BOOL;
    Cruise : REAL := 50.0;          (* [%] *)
    Creep : REAL := 20.0;           (* [%] *)
    Patience : TIME := T#60s;       (* longest drive to the next block *)
END_VAR
VAR_OUTPUT
    Speed : REAL;                   (* [%] *)
    Placed : BOOL;
    Block : INT;                    (* where the front is *)
    NextBlock : INT;
    Waiting : BOOL;                 (* for the next block *)
    InStation : BOOL;               (* stands and waits as long as StopFor says *)
    Home : BOOL;                    (* stands in the first block, and does not Run *)
    Late : BOOL;                    (* did not come to the next block: lost, stuck, or dirt on a sensor *)
    Obstacle : BOOL;                (* it had left the next block, and something stands there still: a lost carriage *)
    Rounds : UDINT;
END_VAR
VAR
    Now : TIME;
    Clock : TIME;
    Length : INT;
    Index : INT := 1;
    Following : INT;
    PlaceBefore : BOOL;
    SeenEnd : BOOL;
    NextFree : BOOL;                (* the next block has been empty since the train came to this one *)
    Rested : BOOL;
    MayGo : BOOL;
    MustStop : BOOL;
    Stay : TIME;
    Driving : TIME;
    I : INT;
END_VAR

Now := TIME();
Length := 0;
FOR I := 1 TO 16 DO
    IF Length = I - 1 THEN
        IF Route[I] >= 1 AND Route[I] <= 32 THEN
            Length := I;
        END_IF;
    END_IF;
END_FOR;
IF Place AND NOT PlaceBefore OR Blocks.Clear THEN
    Placed := FALSE;
    Index := 1;
    SeenEnd := TRUE;
    Rested := TRUE;
    Stay := T#0s;
    Driving := T#0s;
    Late := FALSE;
    NextFree := FALSE;
    IF Length >= 3 AND NOT Blocks.Clear THEN
        Placed := Blocks.Place(Number, Route[1]);
    END_IF;
END_IF;
PlaceBefore := Place;
IF NOT Placed OR Length < 3 THEN
    Speed := 0.0;
    Waiting := FALSE;
    InStation := FALSE;
    Home := FALSE;
    Obstacle := FALSE;
    Block := 0;
    NextBlock := 0;
    Clock := Now;
    RETURN;
END_IF;

Index := LIMIT(1, Index, Length);
Following := SEL(Index >= Length, Index + 1, 1);
Block := Route[Index];
NextBlock := Route[Following];
IF NextFree AND Blocks.Occupied[NextBlock] AND Blocks.Owner[NextBlock] = Number AND (Speed > 0.0 OR Halt) THEN
    (* The front is in the next block. *)
    IF Following = 1 THEN
        Rounds := Rounds + 1;
    END_IF;
    Index := Following;
    Following := SEL(Index >= Length, Index + 1, 1);
    Block := Route[Index];
    NextBlock := Route[Following];
    SeenEnd := FALSE;
    NextFree := FALSE;
    Rested := FALSE;
    Stay := T#0s;
    Driving := T#0s;
    Late := FALSE;
END_IF;
NextFree := NextFree OR NOT Blocks.Occupied[NextBlock];
Obstacle := NOT NextFree AND Blocks.Owner[NextBlock] = Number;
IF AtEnd[Block] OR NOT HasEnd[Block] THEN
    SeenEnd := TRUE;
END_IF;
IF StopFor[Index] <= T#0s THEN
    Rested := TRUE;
ELSIF SeenEnd AND NOT Rested AND NOT Halt THEN
    Stay := Stay + (Now - Clock);
    Rested := Stay >= StopFor[Index];
END_IF;
InStation := SeenEnd AND NOT Rested;

(* The next block, when this one is done with. *)
MayGo := FALSE;
IF Rested AND (Run OR Index <> 1) THEN
    IF Blocks.Reserve(Number, NextBlock) THEN
        MayGo := NextFree AND NOT Blocks.Held[NextBlock];
    END_IF;
    Blocks.Leave(Number, Block, NextBlock);
ELSE
    Blocks.Leave(Number, Block, Block);
END_IF;
MustStop := NOT MayGo;
Home := MustStop AND SeenEnd AND NOT Run AND Index = 1;
Waiting := MustStop AND Rested AND NOT Home AND (Run OR Index <> 1);
IF Halt THEN
    Speed := 0.0;
ELSIF NOT MustStop THEN
    Speed := Cruise;
ELSIF SeenEnd THEN
    Speed := 0.0;
ELSE
    Speed := MIN(Creep, Cruise);
END_IF;
IF Speed > 0.0 THEN
    Driving := Driving + (Now - Clock);
    Late := Driving > Patience;
END_IF;
Clock := Now;
END_FUNCTION_BLOCK
