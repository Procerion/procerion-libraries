(* A counting semaphore (IEC 61131-3:2025, 6.9.4-6.9.5) shared by every SEMA with the same NAME,
   in any task. INIT is the count the first instance to use the name starts it at (1: a binary
   semaphore).

     VAR Slots : SEMA := (NAME := 'Printer', INIT := 2); END_VAR
     IF Slots.TRY_ACQUIRE() THEN
         (* ... *)
         Slots.RELEASE();
     END_IF;

   ACQUIRE waits while the count is 0; TRY_ACQUIRE does not. Both take one from the count and give
   TRUE, or give FALSE: the name is taken by a MUTEX, the runtime is stopping, or every task runs
   on one thread. RELEASE adds one; any instance may release. A semaphore has no owner, so it
   cannot pass on priority as a MUTEX does: prefer a MUTEX to guard shared data. *)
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
    if (SLOT < 0) SLOT = procerion_sync_slot(NAME.get().c_str(), 2, INIT);
    RESULT = procerion_sema_acquire(SLOT, 1);
}
ACQUIRE := Result = 1;
END_METHOD

METHOD PUBLIC TRY_ACQUIRE : BOOL
VAR Result : DINT; END_VAR
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_sema_acquire(int32_t slot, int32_t wait);
    if (SLOT < 0) SLOT = procerion_sync_slot(NAME.get().c_str(), 2, INIT);
    RESULT = procerion_sema_acquire(SLOT, 0);
}
TRY_ACQUIRE := Result = 1;
END_METHOD

METHOD PUBLIC RELEASE : BOOL
VAR Result : DINT; END_VAR
{external
    int32_t procerion_sync_slot(const char *name, int32_t kind, int32_t initial);
    int32_t procerion_sema_release(int32_t slot);
    if (SLOT < 0) SLOT = procerion_sync_slot(NAME.get().c_str(), 2, INIT);
    RESULT = procerion_sema_release(SLOT);
}
RELEASE := Result = 1;
END_METHOD

END_FUNCTION_BLOCK
