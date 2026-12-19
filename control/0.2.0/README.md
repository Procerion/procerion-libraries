# Procerion Control 0.2.0

Adds FB_SCHEDULE; FB_LEAD_LAG is byte-for-byte unchanged from 0.1.0.
MIT, STruC++ 0.7.0. Control is descriptive metadata; use FB_SCHEDULE as the
actual ST type. Preview/install with Libraries > Control example. Previous
project version locks are preserved; updates remain explicit.

## Weekly schedule contract

Weekday is INT 1=Monday through 7=Sunday. MinuteOfDay is INT 0..1439 in the same
chosen time basis as the schedule. DaysMask is INT 0..127: Monday=1, Tuesday=2,
Wednesday=4, Thursday=8, Friday=16, Saturday=32, Sunday=64; sum desired days.
31 selects weekdays, 127 every day, 0 none. StartMinute/EndMinute are 0..1439.
Start is inclusive, end exclusive. Equal times mean an empty interval, not 24h.

An interval ending before it starts continues into the next day. Its day mask
belongs to the start day: Sunday 22:00-Monday 06:00 uses Sunday bit 64 and wraps
the week. The block recomputes from the supplied time every call, so time jumps
or out-of-order calls do not retain an obsolete Active state.

TimeValid must qualify the supplied time. Valid requires TimeValid plus all
numeric inputs in range. TimeFault reports missing time quality;
ConfigurationError reports numeric-input errors, independently of Enable.
When disabled or invalid, Active=FALSE and MinutesToChange=-1. A valid enabled
empty interval also has Active FALSE and MinutesToChange=-1.

MinutesToChange is the strictly future distance in nominal weekly schedule
minutes to the next start/end boundary. At an exact boundary, Active already
reflects that boundary, and the countdown refers to the following one. This is
not an actual elapsed-time promise across DST jumps or runtime-clock corrections.
The implementation checks seven selected-day slots; there is no unbounded
minute-by-minute search, system clock, network or per-instance retained history.

The caller must provide consistent time basis, timezone/DST conversion and
freshness/quality. Holidays, calendar exceptions, date ranges, multiple daily
intervals and runtime clock integration remain future extensions. A frozen
qualified timestamp remains frozen; this block cannot establish its freshness.
Main.st defaults ClockValid FALSE until an explicit qualified source is supplied.
Tests are offline; no physical I/O or PLC upload is performed.
