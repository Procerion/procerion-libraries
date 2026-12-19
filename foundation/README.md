# Procerion Foundation 0.1.0

First Foundation package: FB_DEBOUNCE, with separate rising/falling delays.
License: MIT. Compiler: STruC++ 0.7.0. Namespace Foundation is descriptive;
the current ST type name is FB_DEBOUNCE, without a namespace prefix.
This is one P0 block, not the complete Foundation library.

In Libraries, use Foundation example to preview/install the bundled package,
or browse this directory's library.toml, then Add to target. Foundation and
Signal Processing have different package IDs and can be referenced together.
Installed/project sources are version/hash locked; schema 6 embeds snapshots.
General namespaces, dependency solving, updates and uninstall remain future work.

Q starts FALSE. A sample differing from Q starts or continues a pending change;
the first differing call already credits CycleTimeS. Q changes after the pending
duration reaches OnDelayS (TRUE input) or OffDelayS (FALSE input). Busy indicates
a pending change. A matching sample cancels the pending interval completely.
Changing a delay re-evaluates the new threshold against the recorded interval
on the next call; changing CycleTimeS changes that call's time contribution.

Rising/Falling pulse for exactly the call that changes Q; they clear on the next
call. Reset forces Q FALSE, clears timing and suppresses both pulses, even if
Q was TRUE. Holding Reset keeps Q FALSE. A released reset requires the full
configured delay again. Zero delay changes Q on the first differing valid call.

OnDelayS/OffDelayS must be finite and nonnegative; CycleTimeS must be finite and
positive, even for zero delays. Invalid configuration holds Q, clears pending
timing, and sets Valid/Busy/Rising/Falling FALSE. Recovery starts a new full
interval, never accumulating time through invalid calls. Each instance has
independent, non-retentive state.

Interface times are REAL seconds so they work in ST/FBD; internal accumulation
uses LREAL to reduce drift over many calls. At a threshold, rounding tolerance
is min(delay * 1e-6, cycle * 1e-4) seconds: at most one ppm of the delay and
0.01% of one supplied call interval. This avoids an extra call for decimal
settings such as 5 * 0.01 s = 0.05 s. Below LREAL accumulation resolution,
the block reports invalid and clears pending timing instead of silently stalling.

The caller supplies elapsed time. The block reads no clock, does not measure
task jitter, and cannot observe transitions/glitches between calls. Main.st is
an offline example, not physical input verification or runtime timing proof.
