# Procerion Control 0.1.0

First Control package, MIT, STruC++ 0.7.0. Namespace is descriptive metadata;
use `FB_LEAD_LAG` as the actual ST type. Preview/install with Libraries > Control
example. Existing Foundation, Signal and Energy package locks are unchanged.

## Two-unit lead/lag contract

Demand is INT 0, 1 or 2. Zero requests no commands; one selects the preferred
leader with fallback to an available unit; two requests both available units.
AvailableA/B must be supplied by application permissives/quality/interlocks.
RunA/RunB are commands, not measured running feedback. CommandedCount counts
commands. UnmetDemand means fewer available commands than a valid enabled
request. Valid describes only the Demand range, even while reset/disabled.

InitialLeadA is applied on the first call and Reset; later changes require Reset.
LeadA reports preference, not the currently selected fallback. A selected single
unit remains selected for that single-demand stage while available. If it fails,
the other available unit is selected immediately. Recovery of the preferred
unit does not cause a return changeover mid-stage. A new single-demand stage,
including a 2-to-1 change, starts with the preferred leader again.

With AutoAlternate TRUE, a positive-to-zero Demand transition rotates preference
once. This is a demand-cycle rule, not confirmation that a motor actually ran.
A rising Rotate requests a rotation; while demand is positive it is queued until
idle. Multiple manual edges and automatic rotation coalesce into one pending
rotation. A held Rotate never repeats; TRUE on the first enabled call counts
as an edge. An idle manual edge rotates immediately. RotationPending reports the
queue. No preference rotation occurs under active demand.

Disable, Reset or invalid Demand forces commands/count/UnmetDemand/pending FALSE
or zero, and clears cycle tracking. Disable/invalid Demand preserve preference;
Reset restores InitialLeadA. Rotate edges are consumed on every call, so holding
a button through reset/disable/invalid input does not queue a later surprise.
After recovery, demand starts a new selection stage. No edge history is retained
after runtime restart; all instances have independent non-retentive state.

There are no minimum-run/stop timers, start staggering, contactor feedback,
physical break-before-make delay, hour balancing or automatic runtime discovery.
Add application-specific interlocks/timers and actual feedback where needed.
Availability changes can switch commands within one invocation; no physical
transition timing is verified. Main.st and native tests are offline examples
with no I/O mapping or PLC deployment.
