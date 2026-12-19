# Procerion Sync 0.1.0

Mutexes and semaphores for programs whose tasks run on their own threads (IEC 61131-3:2025,
6.9). Needs the Procerion Runtime v0.32.0 or later; MIT, STruC++ 0.7.0.

| Export | What it is |
|---|---|
| `MUTEX` | A lock one task holds at a time: `LOCK()` waits, `TRYLOCK()` does not, `UNLOCK()` gives it back. Output `HELD`. |
| `SEMA` | A counting semaphore: `ACQUIRE()` waits, `TRY_ACQUIRE()` does not, `RELEASE()` adds one. `INIT` is the starting count. |

Every method gives TRUE when it did what it says.

The standard also has function forms (`LOCK(Guard)` for `Guard.LOCK()` and so on). They come when
libraries can export functions; schema 1 exports function blocks only.

## Shared by name

STruC++ 0.7.0 cannot pass a global function block or variable by reference (`VAR_IN_OUT`,
`REF()` or a method call on a `VAR_GLOBAL` instance does not compile). So the instance is not the
shared object, as the standard has it: **each task declares its own instance, and instances
with the same `NAME` are one lock**, kept by the runtime for as long as the program runs.

```
VAR Guard : MUTEX := (NAME := 'Recipe'); END_VAR   (* in every task that uses the recipe *)
IF Guard.LOCK() THEN
    (* read and write what the tasks share *)
    Guard.UNLOCK();
END_IF;
```

A name is either a mutex or a semaphore; up to 64 names per program, 63 characters each.

## When it waits, and when it does not

- `LOCK` and `ACQUIRE` wait only when the tasks run on their own threads (more than one task,
  in a program built for threads, as Studio builds them). With one thread nothing can wait: the
  holder would be the waiting task itself. They then act as `TRYLOCK` and `TRY_ACQUIRE`.
- A wait counts towards the task's watchdog (ten cycles, at least 100 ms). A task that waits
  longer is stopped like a task that hangs, and its wait ends with FALSE.
- When the runtime stops or a new program is uploaded, every wait ends with FALSE.
- `LOCK` on an instance that holds the lock, and `UNLOCK` on one that does not, give FALSE.
  The lock belongs to the instance: another instance in the same task cannot unlock it.

## Priority

On Linux (the PFC200) a mutex inherits priority: a task holding it runs at the priority of the
most urgent task waiting for it, so a middle task cannot keep an urgent one waiting. A semaphore
has no owner and cannot do that; guard shared data with a `MUTEX`.

Hold a lock for as short a time as you can, and never wait for one lock while holding another
in a different order in another task.
