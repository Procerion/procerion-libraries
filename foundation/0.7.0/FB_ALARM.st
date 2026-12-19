(* Procerion Foundation 0.7.0 / MIT
   Delayed condition -> Active, latched history and unacknowledged status.
   Acknowledge is rising-edge triggered; a new activation wins over acknowledge.
   Reset clears latched history only when inactive and acknowledged.
   Disable clears active/pending but preserves history. Invalid timing holds
   active/history, cancels pending timing and consumes acknowledge edges.
   TIME inputs (REAL seconds inside), LREAL timing, independent non-retentive instances.
   Times are TIME (for example T#500ms); the block computes in REAL seconds inside. *)
FUNCTION_BLOCK FB_ALARM
VAR_INPUT
    Enable : BOOL := TRUE;
    Condition : BOOL := FALSE;
    Delay : TIME := T#0s;
    CycleTime : TIME := T#10ms;
    Acknowledge : BOOL := FALSE;
    Reset : BOOL := FALSE;
END_VAR
VAR_OUTPUT
    Active : BOOL := FALSE;
    Latched : BOOL := FALSE;
    Unacknowledged : BOOL := FALSE;
    Pending : BOOL := FALSE;
    Valid : BOOL := FALSE;
END_VAR
VAR
    DelayS : REAL;
    CycleTimeS : REAL;
    ElapsedS : LREAL := 0.0;
    NextElapsedS : LREAL;
    ToleranceS : REAL;
    PreviousAck : BOOL := FALSE;
    AckEdge : BOOL;
    WasActive : BOOL;
    RealLimit : REAL := 3.402823466E+38;
END_VAR

(* TIME inputs as REAL seconds. *)
DelayS := TIME_TO_REAL(Delay) / 1000.0;
CycleTimeS := TIME_TO_REAL(CycleTime) / 1000.0;
AckEdge := Acknowledge AND NOT PreviousAck;
PreviousAck := Acknowledge;
WasActive := Active;
Pending := FALSE;
Valid := (DelayS >= 0.0) AND (CycleTimeS > 0.0)
    AND (ABS(DelayS) <= RealLimit) AND (ABS(CycleTimeS) <= RealLimit);
IF NOT Valid THEN
    ElapsedS := 0.0;
ELSE
    IF NOT Enable OR NOT Condition THEN
        Active := FALSE;
        ElapsedS := 0.0;
    ELSIF NOT Active THEN
        ToleranceS := MIN(DelayS * 0.000001, CycleTimeS * 0.0001);
        NextElapsedS := ElapsedS + CycleTimeS;
        IF NextElapsedS >= DelayS - ToleranceS THEN
            Active := TRUE;
            ElapsedS := 0.0;
        ELSIF NextElapsedS <= ElapsedS THEN
            Valid := FALSE;
            ElapsedS := 0.0;
        ELSE
            ElapsedS := NextElapsedS;
            Pending := TRUE;
        END_IF;
    END_IF;
    IF Valid THEN
        IF AckEdge THEN
            Unacknowledged := FALSE;
        END_IF;
        IF Active AND NOT WasActive THEN
            Latched := TRUE;
            Unacknowledged := TRUE;
        END_IF;
        IF Reset AND NOT Active AND NOT Unacknowledged THEN
            Latched := FALSE;
        END_IF;
    END_IF;
END_IF;
END_FUNCTION_BLOCK
