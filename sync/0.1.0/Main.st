(* Guards a recipe that a fast and a slow task both change. Give the other task an instance with
   the same NAME; every MUTEX named 'Recipe' is one lock. *)
PROGRAM Main
VAR
    Guard : MUTEX := (NAME := 'Recipe');
    Setpoint : REAL;
    Updated : DINT;
END_VAR
VAR_EXTERNAL
    RecipeSetpoint : REAL;
END_VAR
IF Guard.TRYLOCK() THEN
    Setpoint := RecipeSetpoint;
    Updated := Updated + 1;
    Guard.UNLOCK();
END_IF;
END_PROGRAM
