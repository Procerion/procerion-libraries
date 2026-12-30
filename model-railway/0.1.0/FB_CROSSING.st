(* A level crossing: lamps, a bell and barriers. Approach turns TRUE when a train is on its way, and stays
   TRUE until it has passed. The lamps flash for Warn before the barriers go down, and until they are up again.
   Safe is TRUE when the barriers are down: hold the train back until then (Held of FB_BLOCKS).

   Down moves the barriers: an output to a relay or a slow motor. With a sensor that sees them down, set
   UseSensor; without one, Travel is how long they take. *)
FUNCTION_BLOCK FB_CROSSING
VAR_INPUT
    Approach : BOOL;
    Warn : TIME := T#3s;
    Travel : TIME := T#3s;
    UseSensor : BOOL;
    IsDown : BOOL;
END_VAR
VAR_OUTPUT
    LampA : BOOL;
    LampB : BOOL;
    Bell : BOOL;
    Down : BOOL;
    Safe : BOOL;
    Failed : BOOL;                  (* the barriers did not come down in three times Travel *)
END_VAR
VAR
    State : INT;                    (* 0 open, 1 warns, 2 closes, 3 closed, 4 opens *)
    Now : TIME;
    Since : TIME;
    Before : INT;
END_VAR

Now := TIME();
CASE State OF
    0: IF Approach THEN
           State := 1;
       END_IF;
    1: IF Now - Since >= Warn THEN
           State := 2;
       END_IF;
    2: IF UseSensor AND IsDown OR NOT UseSensor AND Now - Since >= Travel THEN
           State := 3;
       ELSIF Now - Since >= Travel * 3 THEN
           Failed := TRUE;
       END_IF;
    3: IF NOT Approach THEN
           State := 4;
       END_IF;
    4: IF Approach THEN
           State := 2;
       ELSIF Now - Since >= Travel THEN
           State := 0;
       END_IF;
END_CASE;
IF State <> Before THEN
    Before := State;
    Since := Now;
    Failed := FALSE;
END_IF;
Down := State = 2 OR State = 3;
Bell := State = 1 OR State = 2;
Safe := State = 3 AND (IsDown OR NOT UseSensor);
LampA := State <> 0 AND TIME_TO_DINT(Now) MOD 1000 < 500;
LampB := State <> 0 AND NOT LampA;
END_FUNCTION_BLOCK
