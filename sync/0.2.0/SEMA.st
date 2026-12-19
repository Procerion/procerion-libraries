(* A counting semaphore (IEC 61131-3:2025, 6.9.4-6.9.5). INIT is the count it starts at (1: a
   binary semaphore). Declare one global instance and use it from every task:

     VAR_GLOBAL Printer : SEMA := (INIT := 2); END_VAR

     IF TRY_ACQUIRE(Printer) THEN  (* or Printer.TRY_ACQUIRE() *)
         (* ... *)
         RELEASE(Printer);
     END_IF;

   Without NAME the instance itself is the semaphore; instances with the same NAME share one, and
   the first to use the name sets the count from its INIT.

   ACQUIRE waits while the count is 0; TRY_ACQUIRE does not. Both take one from the count and give
   TRUE, or give FALSE: the name is taken by a MUTEX, the runtime is stopping, or every task runs
   on one thread and the count is 0. RELEASE adds one; any task may release. A semaphore has no
   owner, so it cannot pass on priority as a MUTEX does: prefer a MUTEX to guard shared data. *)
FUNCTION_BLOCK SEMA
VAR_INPUT
    NAME : STRING(63);
    INIT : DINT := 1;
END_VAR
VAR
    Slot : DINT := -1;
END_VAR

METHOD PUBLIC ACQUIRE : BOOL
VAR Result : DINT; END_VAR
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_sema_acquire(int32_t slot, int32_t wait);
    if (SLOT < 0) {
        const std::string id = NAME.get().c_str()[0]
            ? std::string(NAME.get().c_str())
            : "@" + std::to_string(reinterpret_cast<std::uintptr_t>(this));
        SLOT = procerion_sync_slot(id.c_str(), 2, INIT);
    }
    RESULT = procerion_sema_acquire(SLOT, 1);
}
ACQUIRE := Result = 1;
END_METHOD

METHOD PUBLIC TRY_ACQUIRE : BOOL
VAR Result : DINT; END_VAR
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_sema_acquire(int32_t slot, int32_t wait);
    if (SLOT < 0) {
        const std::string id = NAME.get().c_str()[0]
            ? std::string(NAME.get().c_str())
            : "@" + std::to_string(reinterpret_cast<std::uintptr_t>(this));
        SLOT = procerion_sync_slot(id.c_str(), 2, INIT);
    }
    RESULT = procerion_sema_acquire(SLOT, 0);
}
TRY_ACQUIRE := Result = 1;
END_METHOD

METHOD PUBLIC RELEASE : BOOL
VAR Result : DINT; END_VAR
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_sema_release(int32_t slot);
    if (SLOT < 0) {
        const std::string id = NAME.get().c_str()[0]
            ? std::string(NAME.get().c_str())
            : "@" + std::to_string(reinterpret_cast<std::uintptr_t>(this));
        SLOT = procerion_sync_slot(id.c_str(), 2, INIT);
    }
    RESULT = procerion_sema_release(SLOT);
}
RELEASE := Result = 1;
END_METHOD

END_FUNCTION_BLOCK
