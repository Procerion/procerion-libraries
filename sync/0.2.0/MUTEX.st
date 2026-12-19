(* A mutex (IEC 61131-3:2025, 6.9.2-6.9.3). Declare one global instance and use it from every
   task, with the functions or the methods:

     VAR_GLOBAL Recipe : MUTEX; END_VAR

     IF LOCK(Recipe) THEN          (* or Recipe.LOCK() *)
         (* ... work on what the tasks share ... *)
         UNLOCK(Recipe);
     END_IF;

   Without NAME the instance itself is the lock. Instances with the same NAME share one lock, so
   tasks may also keep their own instance, as with version 0.1.0. Needs the Procerion Runtime
   v0.32.0 or later, and STruC++ 0.8.1 for a global instance and the functions.

   LOCK waits while another task holds the lock; TRYLOCK does not. Both give TRUE when the calling
   task got the lock and FALSE otherwise: the task holds it already, the name is taken by a SEMA,
   the runtime is stopping, or every task runs on one thread and the lock is taken (then nothing
   can wait). UNLOCK gives FALSE when the calling task does not hold the lock. HELD is TRUE while
   a task holds the lock through this instance. On Linux the lock inherits priority: a task
   holding it runs at the priority of the most urgent task waiting. *)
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
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_mutex_lock(int32_t slot, int32_t wait);
    if (SLOT < 0) {
        const std::string id = NAME.get().c_str()[0]
            ? std::string(NAME.get().c_str())
            : "@" + std::to_string(reinterpret_cast<std::uintptr_t>(this));
        SLOT = procerion_sync_slot(id.c_str(), 1, 0);
    }
    RESULT = procerion_mutex_lock(SLOT, 1);
}
IF Result = 1 THEN
    HELD := TRUE;
END_IF;
LOCK := Result = 1;
END_METHOD

METHOD PUBLIC TRYLOCK : BOOL
VAR Result : DINT; END_VAR
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_mutex_lock(int32_t slot, int32_t wait);
    if (SLOT < 0) {
        const std::string id = NAME.get().c_str()[0]
            ? std::string(NAME.get().c_str())
            : "@" + std::to_string(reinterpret_cast<std::uintptr_t>(this));
        SLOT = procerion_sync_slot(id.c_str(), 1, 0);
    }
    RESULT = procerion_mutex_lock(SLOT, 0);
}
IF Result = 1 THEN
    HELD := TRUE;
END_IF;
TRYLOCK := Result = 1;
END_METHOD

METHOD PUBLIC UNLOCK : BOOL
VAR Result : DINT; END_VAR
(* HELD goes before the lock does, so the next holder's TRUE is not overwritten; it comes back
   when the calling task did not hold the lock. *)
{external
    int32_t procerion_mutex_unlock(int32_t slot);
    const bool was = HELD.get();
    HELD = false;
    RESULT = SLOT < 0 ? -1 : procerion_mutex_unlock(SLOT);
    if (RESULT != 1 && was) HELD = true;
}
UNLOCK := Result = 1;
END_METHOD

END_FUNCTION_BLOCK
