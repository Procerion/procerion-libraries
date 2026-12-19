(* A mutex (IEC 61131-3:2025, 6.9.2-6.9.3) shared by every MUTEX with the same NAME, in any task.

   Each task declares its own instance; instances with the same NAME share one lock, kept by
   the Procerion Runtime (v0.32.0 or later) for as long as the program runs. STruC++ cannot yet
   pass a global instance by reference, so the instance itself is not shared.

     VAR Guard : MUTEX := (NAME := 'Recipe'); END_VAR
     IF Guard.LOCK() THEN
         (* ... work on what the tasks share ... *)
         Guard.UNLOCK();
     END_IF;

   LOCK waits while another task holds the lock; TRYLOCK does not. Both give TRUE when this
   instance got the lock and FALSE otherwise: the name is taken by a SEMA, the instance holds it
   already, the runtime is stopping, or every task runs on one thread (then nothing can wait).
   UNLOCK gives FALSE when this instance does not hold the lock. On Linux the lock inherits
   priority: a task holding it runs at the priority of the most urgent task waiting. *)
FUNCTION_BLOCK MUTEX
VAR_INPUT
    NAME : STRING(63);
END_VAR
VAR_OUTPUT
    HELD : BOOL;
END_VAR
VAR
    Slot : DINT := -1;
END_VAR

METHOD PUBLIC LOCK : BOOL
VAR Result : DINT; END_VAR
IF HELD THEN
    RETURN;
END_IF;
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_mutex_lock(int32_t slot, int32_t wait);
    if (SLOT < 0) SLOT = procerion_sync_slot(NAME.get().c_str(), 1, 0);
    RESULT = procerion_mutex_lock(SLOT, 1);
}
HELD := Result = 1;
LOCK := HELD;
END_METHOD

METHOD PUBLIC TRYLOCK : BOOL
VAR Result : DINT; END_VAR
IF HELD THEN
    RETURN;
END_IF;
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_mutex_lock(int32_t slot, int32_t wait);
    if (SLOT < 0) SLOT = procerion_sync_slot(NAME.get().c_str(), 1, 0);
    RESULT = procerion_mutex_lock(SLOT, 0);
}
HELD := Result = 1;
TRYLOCK := HELD;
END_METHOD

METHOD PUBLIC UNLOCK : BOOL
VAR Result : DINT; END_VAR
IF NOT HELD THEN
    RETURN;
END_IF;
{external
    int32_t procerion_mutex_unlock(int32_t slot);
    RESULT = procerion_mutex_unlock(SLOT);
}
HELD := FALSE;
UNLOCK := Result = 1;
END_METHOD

END_FUNCTION_BLOCK
