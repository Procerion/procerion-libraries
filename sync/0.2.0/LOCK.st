(* LOCK(M) is M.LOCK() (IEC 61131-3:2025, 6.9): waits while another task holds it. See MUTEX. *)
FUNCTION LOCK : BOOL
VAR_IN_OUT
    M : MUTEX;
END_VAR
LOCK := M.LOCK();
END_FUNCTION
