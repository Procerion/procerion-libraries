(* Up to 32 blocks: pieces of track that only one train may be on. A train reserves the next block before
   it drives into it, so two trains never meet. The points of a station are a block too.

   Occupied[n] comes from the feedback. Held[n] TRUE keeps every train out for now: points that still move, a
   level crossing that is open. When they move because a train is coming, hold the block also while nobody has
   it, so that no train gets a moment of green too early.
   Owner[n] is the number of the train that has the block, 0 for nobody.
   Stray[n]: something stands in a block that nobody has, such as a lost carriage; no train gets it.
   FB_TRAIN uses the methods. *)
FUNCTION_BLOCK FB_BLOCKS
VAR_INPUT
    Occupied : ARRAY[1..32] OF BOOL;
    Held : ARRAY[1..32] OF BOOL;
    Clear : BOOL;                   (* TRUE: forget every train *)
END_VAR
VAR_OUTPUT
    Owner : ARRAY[1..32] OF INT;
    Stray : ARRAY[1..32] OF BOOL;
    AnyStray : BOOL;
END_VAR
VAR
    I : INT;
END_VAR

METHOD PUBLIC Reserve : BOOL
VAR_INPUT
    Train : INT;
    Block : INT;
END_VAR
Reserve := FALSE;
IF Block >= 1 AND Block <= 32 THEN
    IF Owner[Block] = 0 AND NOT Occupied[Block] AND NOT Clear THEN
        Owner[Block] := Train;
    END_IF;
    Reserve := Owner[Block] = Train;
END_IF;
END_METHOD

(* The train stands there already, put on the track by hand. *)
METHOD PUBLIC Place : BOOL
VAR_INPUT
    Train : INT;
    Block : INT;
END_VAR
Place := FALSE;
IF Block >= 1 AND Block <= 32 THEN
    IF Owner[Block] = 0 THEN
        Owner[Block] := Train;
    END_IF;
    Place := Owner[Block] = Train;
END_IF;
END_METHOD

(* Gives back what the train has, except the block it is in, the next one, and those it still stands on. *)
METHOD PUBLIC Leave : BOOL
VAR_INPUT
    Train : INT;
    Keep : INT;
    Next : INT;
END_VAR
VAR
    N : INT;
END_VAR
FOR N := 1 TO 32 DO
    IF Owner[N] = Train AND N <> Keep AND N <> Next AND NOT Occupied[N] THEN
        Owner[N] := 0;
    END_IF;
END_FOR;
Leave := TRUE;
END_METHOD

AnyStray := FALSE;
FOR I := 1 TO 32 DO
    IF Clear THEN
        Owner[I] := 0;
    END_IF;
    Stray[I] := Occupied[I] AND Owner[I] = 0;
    AnyStray := AnyStray OR Stray[I];
END_FOR;
END_FUNCTION_BLOCK
