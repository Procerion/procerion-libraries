# Procerion Foundation 0.6.0

Adds FB_STATE_MACHINE; all five previous exports are byte-for-byte unchanged.
MIT, STruC++ 0.7.0. Foundation is metadata; use FB_STATE_MACHINE as the ST name.
Preview/install with Libraries > Foundation example. Previous locks are retained;
updates remain explicit.

## State helper contract

State IDs are INT 0..MaxState (MaxState itself must be nonnegative). InitialState
must be in that range. The application owns state names, transition graph and
Allowed guard; this block does not infer legal transitions from code.

The first enabled valid call enters InitialState, pulses Entered, clears elapsed
time and TimedOut, and does not process a request or credit time. A rising Request
on a later enabled valid call transitions if Allowed and RequestedState is in
range. A different state pulses Entered and restarts timing. A same-state accepted
request is a no-op: it does not pulse Entered or reset timing. A denied or
out-of-range request pulses Rejected, preserves State and still credits time.
Holding Request cannot repeat or revive a rejected request; release and reassert.

Reset has priority, enters InitialState with Entered TRUE and clears timing even
while disabled. A held Reset re-enters on every valid call and prevents timing.
Without Reset, disabled calls freeze state/elapsed/TimedOut and
clear Entered/Rejected. They consume Request edges, as do invalid calls, reset and
initialization. A held request across these conditions cannot unexpectedly run
later. Enable=FALSE before initialization leaves State at its default zero until
an enabled valid call or Reset initializes it.

CycleTimeS is finite positive elapsed seconds supplied per call; TimeoutS is
finite and nonnegative. Later enabled valid calls credit CycleTimeS unless a
transition entered a new state. TimedOut reports elapsed >= TimeoutS, with a
bounded floating-point threshold tolerance; zero TimeoutS disables it. Timeout
never changes State automatically. The application can use it in its guard logic.
Changing TimeoutS re-evaluates against elapsed time on the next enabled timing
call. It can clear a previous timeout. Pause stops credited time; this is not a
wall-clock timeout across disabled periods or missing invocations.

Elapsed time accumulates in LREAL and saturates at the maximum finite REAL for
the public ElapsedS output. An unrepresentable positive accumulation step below
that cap invalidates and holds timing. Invalid configuration freezes state,
elapsed and timeout, with Valid FALSE. Reducing MaxState below current State is
invalid until the bound is restored or Reset enters a valid InitialState.
RequestedState is range-checked only on request edges; rejection does not make
an otherwise valid configuration invalid. Valid describes configuration even
while disabled. All state is non-retentive and independent per instance.

Main.st is an offline transition/timeout example. No automatic actuator control,
clock access, persisted state, PLC upload or physical I/O is performed.
