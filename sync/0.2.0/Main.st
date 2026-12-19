(* Guards a recipe that a fast and a slow task both change. Recipe is one global MUTEX (in a
   GVL: VAR_GLOBAL Recipe : MUTEX; END_VAR); every task that uses the recipe takes it. *)
PROGRAM Main
VAR
    Setpoint : REAL;
    Updated : DINT;
END_VAR
VAR_EXTERNAL
    Recipe : MUTEX;
    RecipeSetpoint : REAL;
END_VAR
IF TRYLOCK(Recipe) THEN
    Setpoint := RecipeSetpoint;
    Updated := Updated + 1;
    UNLOCK(Recipe);
END_IF;
END_PROGRAM
