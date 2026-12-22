(* Procerion Data Series 0.1.0 / MIT
   A time series of up to 192 points (Times, Values), for example a weather forecast, a pollen
   forecast, a tide or any measured or forecast quantity, filled by a data source of the PLC
   (HTTP or MQTT). Times are seconds since 1970-01-01 UTC (LINT): a data source turns a time such
   as 2026-12-22T11:00:00Z, or a Unix time, into this for a LINT variable, and UTC_SECONDS() gives
   Now on the Procerion runtime. One unit for the whole series.

   A point holds from its time until the next point; the last point holds for Hold (T#0s: as
   long as the spacing of the last two points). With Interpolate the value goes in a straight
   line from one point to the next instead. A point without a value (NaN, which a data source
   writes for null or a missing field in a REAL array) is skipped in the figures.

   A new series is checked before it is used: times strictly increasing. A series that passes
   becomes the approved one (PointTime, PointValue, Points) and Revision counts up; one that fails
   is refused (Rejected, ErrorId, ErrorIndex) and the last approved series stays. Count 0 (no
   answer yet) keeps it too.

   Valid is TRUE while the approved series holds Now. Old forecasts never pass for new ones: when
   the series runs out, Valid goes FALSE.

   Value is the value now, ValueAhead the value at Now + Ahead. Minimum, Maximum, Mean and Sum
   are over the points that hold some part of [Now, Now + Window): Mean weighted by time, Sum the
   plain sum of the points (a precipitation per hour gives the millimetres in the window).
   Samples is the number of points with a value in the window; 0 means the figures are 0.0 and
   not to be used. *)
FUNCTION_BLOCK FB_TIME_SERIES
VAR_INPUT
    Now : LINT;
    Count : DINT;
    Times : ARRAY[1..192] OF LINT;
    Values : ARRAY[1..192] OF REAL;
    Interpolate : BOOL;
    Hold : TIME;
    Ahead : TIME;
    Window : TIME := T#24h;
END_VAR
VAR_OUTPUT
    Valid : BOOL;
    Points : DINT;
    Revision : DINT;
    Current : DINT;
    Value : REAL;
    HasValue : BOOL;
    ValueAhead : REAL;
    HasAhead : BOOL;
    NextValue : REAL;
    Minimum : REAL;
    Maximum : REAL;
    Mean : REAL;
    Sum : REAL;
    Samples : DINT;
    CoveredUntil : LINT;
    HoursAhead : REAL;
    Rejected : BOOL;
    ErrorId : INT;
    ErrorIndex : DINT;
    PointTime : ARRAY[1..192] OF LINT;
    PointValue : ARRAY[1..192] OF REAL;
END_VAR
VAR
    Taken : DINT;
    I : DINT;
    Changed : BOOL;
    Same : BOOL;
    HoldSeconds : LINT;
    WindowEnd : LINT;
    PointEnd : LINT;
    Begin : LINT;
    Finish : LINT;
    Seconds : LREAL;
    Weighted : LREAL;
    Total : LREAL;
    Added : LREAL;
    Found : BOOL;
    Result : REAL;
    Moment : LINT;
    Index : DINT;
END_VAR

(* 1. Check the series that came in. More than 192 points: the first 192 are taken. *)
ErrorId := 0;
ErrorIndex := 0;
Taken := Count;
IF Taken > 192 THEN
    Taken := 192;
END_IF;
IF Count < 0 THEN
    ErrorId := 1;
ELSE
    FOR I := 2 TO Taken DO
        IF Times[I] <= Times[I - 1] THEN
            ErrorId := 2;
            ErrorIndex := I;
            EXIT;
        END_IF;
    END_FOR;
END_IF;
Rejected := ErrorId <> 0;

(* 2. Approve it when it passed and differs from the approved one (NaN equals NaN here). *)
IF NOT Rejected AND Taken > 0 THEN
    Changed := Taken <> Points;
    IF NOT Changed THEN
        FOR I := 1 TO Taken DO
            Same := Values[I] = PointValue[I];
            IF NOT Same THEN
                Same := Values[I] <> Values[I] AND PointValue[I] <> PointValue[I];
            END_IF;
            IF Times[I] <> PointTime[I] OR NOT Same THEN
                Changed := TRUE;
                EXIT;
            END_IF;
        END_FOR;
    END_IF;
    IF Changed THEN
        FOR I := 1 TO 192 DO
            IF I <= Taken THEN
                PointTime[I] := Times[I];
                PointValue[I] := Values[I];
            ELSE
                PointTime[I] := 0;
                PointValue[I] := 0.0;
            END_IF;
        END_FOR;
        Points := Taken;
        Revision := Revision + 1;
    END_IF;
END_IF;

(* 3. How long the last point holds, and where the series ends. *)
HoldSeconds := TIME_TO_LINT(Hold) / 1000;
IF HoldSeconds <= 0 AND Points > 1 THEN
    HoldSeconds := PointTime[Points] - PointTime[Points - 1];
END_IF;
CoveredUntil := 0;
HoursAhead := 0.0;
IF Points > 0 THEN
    CoveredUntil := PointTime[Points] + HoldSeconds;
    IF CoveredUntil > Now THEN
        HoursAhead := LREAL_TO_REAL(LINT_TO_LREAL(CoveredUntil - Now) / 3600.0);
    END_IF;
END_IF;

(* 4. The value now and ahead. *)
Current := 0;
FOR I := 1 TO Points DO
    IF PointTime[I] <= Now THEN
        Current := I;
    END_IF;
END_FOR;
Valid := Current > 0 AND Now < CoveredUntil;

FOR Index := 0 TO 1 DO
    IF Index = 0 THEN
        Moment := Now;
    ELSE
        Moment := Now + TIME_TO_LINT(Ahead) / 1000;
    END_IF;
    Found := FALSE;
    Result := 0.0;
    IF Points > 0 THEN
        IF Moment >= PointTime[1] AND Moment < CoveredUntil THEN
            I := 1;
            WHILE I < Points DO
                IF PointTime[I + 1] > Moment THEN
                    EXIT;
                END_IF;
                I := I + 1;
            END_WHILE;
            IF PointValue[I] = PointValue[I] THEN
                Found := TRUE;
                Result := PointValue[I];
                IF Interpolate AND I < Points THEN
                    IF PointValue[I + 1] = PointValue[I + 1] THEN
                        Result := LREAL_TO_REAL(REAL_TO_LREAL(PointValue[I])
                            + (REAL_TO_LREAL(PointValue[I + 1]) - REAL_TO_LREAL(PointValue[I]))
                            * LINT_TO_LREAL(Moment - PointTime[I])
                            / LINT_TO_LREAL(PointTime[I + 1] - PointTime[I]));
                    END_IF;
                END_IF;
            END_IF;
        END_IF;
    END_IF;
    IF Index = 0 THEN
        Value := Result;
        HasValue := Found;
    ELSE
        ValueAhead := Result;
        HasAhead := Found;
    END_IF;
END_FOR;

NextValue := 0.0;
IF Current < Points THEN
    IF PointValue[Current + 1] = PointValue[Current + 1] THEN
        NextValue := PointValue[Current + 1];
    END_IF;
END_IF;

(* 5. The figures over the window. *)
WindowEnd := Now + TIME_TO_LINT(Window) / 1000;
Samples := 0;
Weighted := 0.0;
Total := 0.0;
Added := 0.0;
Minimum := 0.0;
Maximum := 0.0;
FOR I := 1 TO Points DO
    IF I < Points THEN
        PointEnd := PointTime[I + 1];
    ELSE
        PointEnd := CoveredUntil;
    END_IF;
    IF PointEnd > Now AND PointTime[I] < WindowEnd AND PointValue[I] = PointValue[I] THEN
        Begin := PointTime[I];
        IF Begin < Now THEN
            Begin := Now;
        END_IF;
        Finish := PointEnd;
        IF Finish > WindowEnd THEN
            Finish := WindowEnd;
        END_IF;
        Seconds := LINT_TO_LREAL(Finish - Begin);
        Weighted := Weighted + REAL_TO_LREAL(PointValue[I]) * Seconds;
        Total := Total + Seconds;
        Added := Added + REAL_TO_LREAL(PointValue[I]);
        IF Samples = 0 OR PointValue[I] < Minimum THEN
            Minimum := PointValue[I];
        END_IF;
        IF Samples = 0 OR PointValue[I] > Maximum THEN
            Maximum := PointValue[I];
        END_IF;
        Samples := Samples + 1;
    END_IF;
END_FOR;
Mean := 0.0;
IF Total > 0.0 THEN
    Mean := LREAL_TO_REAL(Weighted / Total);
END_IF;
Sum := LREAL_TO_REAL(Added);
END_FUNCTION_BLOCK
