# Procerion Sync 0.2.0

Mutexes and semaphores for programs whose tasks run on their own threads (IEC 61131-3:2025,
6.9). Needs the Procerion Runtime v0.32.0 or later, built with STruC++ 0.8.1 (Studio 0.999.176 or
later); MIT. OpenPLC builds with STruC++ 0.7.0 and cannot use this version; use 0.1.0 there.

| Export | What it is |
|---|---|
| `MUTEX` | A lock one task holds at a time: `LOCK()` waits, `TRYLOCK()` does not, `UNLOCK()` gives it back. Output `HELD`. |
| `SEMA` | A counting semaphore: `ACQUIRE()` waits, `TRY_ACQUIRE()` does not, `RELEASE()` adds one. `INIT` is the starting count. |
| `LOCK`, `TRYLOCK`, `UNLOCK` | The function forms: `LOCK(Recipe)` is `Recipe.LOCK()`. |
| `ACQUIRE`, `TRY_ACQUIRE`, `RELEASE` | The same for a `SEMA`. |

Every method and function gives TRUE when it did what it says.

## One global instance

As the standard has it, the instance is the shared object: declare it once in a GVL and use it
from every task.

```
VAR_GLOBAL Recipe : MUTEX; END_VAR        (* in a GVL *)

IF LOCK(Recipe) THEN                       (* in every task that uses the recipe *)
    (* read and write what the tasks share *)
    UNLOCK(Recipe);
END_IF;
```

Without `NAME` an instance is its own lock. Instances with the same `NAME` share one lock, so
programs written for 0.1.0 (an instance per task, the same `NAME` in each) work unchanged. A name
is either a mutex or a semaphore; up to 64 locks per program, names of 63 characters.

## Changes from 0.1.0

- A global instance works (STruC++ 0.8.1 compiles method calls on it and passes it by reference),
  and `NAME` may be left out.
- The functions `LOCK`, `TRYLOCK`, `UNLOCK`, `ACQUIRE`, `TRY_ACQUIRE` and `RELEASE`.
- The lock belongs to the task that took it, not to the instance: `LOCK` in the task that holds it
  and `UNLOCK` in a task that does not, give FALSE. `HELD` is TRUE while a task holds the lock
  through this instance.

## When it waits, and when it does not

- `LOCK` and `ACQUIRE` wait only when the tasks run on their own threads (more than one task,
  in a program built for threads, as Studio builds them). With one thread nothing can wait: the
  holder would be the waiting task itself. They then act as `TRYLOCK` and `TRY_ACQUIRE`. All tasks
  are then one thread to the lock as well, so give the lock back in the cycle you take it.
- A wait counts towards the task's watchdog (ten cycles, at least 100 ms). A task that waits
  longer is stopped like a task that hangs, and its wait ends with FALSE.
- When the runtime stops or a new program is uploaded, every wait ends with FALSE.

## Priority

On Linux (the PFC200) a mutex inherits priority: a task holding it runs at the priority of the
most urgent task waiting for it, so a middle task cannot keep an urgent one waiting. A semaphore
has no owner and cannot do that; guard shared data with a `MUTEX`.

Hold a lock for as short a time as you can, and never wait for one lock while holding another
in a different order in another task.
