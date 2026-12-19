(* Procerion Energy Prices 0.1.0 / MIT
   A price series of up to 192 periods [StartTime, EndTime) with one price each, for example
   spot prices for two days in quarter hours, filled by a data source of the PLC (HTTP or MQTT).
   Times are seconds since 1970-01-01 UTC (LINT): a data source turns a time such as
   2026-12-09T13:00:00+01:00 into this for a LINT variable, and UTC_SECONDS() gives Now on the
   Procerion runtime. Prices may be negative; one currency and energy unit for the whole series.

   A new series is checked before it is used: periods in time order, each with EndTime after
   StartTime, none overlapping. A series that passes becomes the approved one (PeriodStart,
   PeriodEnd, PeriodPrice, Periods) and Revision counts up; one that fails is refused
   (Rejected, ErrorId, ErrorIndex) and the last approved series stays. Count 0 (no answer yet)
   keeps it too. Holes between periods are allowed and counted in Gaps.

   Valid is TRUE while an approved period holds Now. Old prices never pass for new ones: when
   the series runs out, Valid goes FALSE, whatever the connection says. *)
FUNCTION_BLOCK FB_PRICE_SERIES
VAR_INPUT
    Now : LINT;
    Count : DINT;
    StartTime : ARRAY[1..192] OF LINT;
    EndTime : ARRAY[1..192] OF LINT;
    Price : ARRAY[1..192] OF REAL;
END_VAR
VAR_OUTPUT
    Valid : BOOL;
    Periods : DINT;
    Revision : DINT;
    Current : DINT;
    CurrentPrice : REAL;
    NextPrice : REAL;
    CoveredUntil : LINT;
    HoursAhead : REAL;
    MinPrice : REAL;
    MaxPrice : REAL;
    MeanPrice : REAL;
    Gaps : DINT;
    Rejected : BOOL;
    ErrorId : INT;
    ErrorIndex : DINT;
    PeriodStart : ARRAY[1..192] OF LINT;
    PeriodEnd : ARRAY[1..192] OF LINT;
    PeriodPrice : ARRAY[1..192] OF REAL;
END_VAR
VAR
    Taken : DINT;
    I : DINT;
    Upcoming : DINT;
    Changed : BOOL;
    First : BOOL;
    PeriodFrom : LINT;
    Seconds : LREAL;
    Weighted : LREAL;
    Total : LREAL;
END_VAR

(* 1. Check the series that came in. More than 192 periods: the first 192 are taken. *)
ErrorId := 0;
ErrorIndex := 0;
Taken := Count;
IF Taken > 192 THEN
    Taken := 192;
END_IF;
IF Count < 0 THEN
    ErrorId := 1;
ELSE
    FOR I := 1 TO Taken DO
        IF EndTime[I] <= StartTime[I] THEN
            ErrorId := 2;
            ErrorIndex := I;
            EXIT;
        END_IF;
        IF I > 1 THEN
            IF StartTime[I] < EndTime[I - 1] THEN
                ErrorId := 3;
                ErrorIndex := I;
                EXIT;
            END_IF;
        END_IF;
    END_FOR;
END_IF;
Rejected := ErrorId <> 0;

(* 2. Approve it when it passed and differs from the approved one. *)
IF NOT Rejected AND Taken > 0 THEN
    Changed := Taken <> Periods;
    IF NOT Changed THEN
        FOR I := 1 TO Taken DO
            IF StartTime[I] <> PeriodStart[I] OR EndTime[I] <> PeriodEnd[I]
                OR Price[I] <> PeriodPrice[I] THEN
                Changed := TRUE;
                EXIT;
            END_IF;
        END_FOR;
    END_IF;
    IF Changed THEN
        FOR I := 1 TO 192 DO
            IF I <= Taken THEN
                PeriodStart[I] := StartTime[I];
                PeriodEnd[I] := EndTime[I];
                PeriodPrice[I] := Price[I];
            ELSE
                PeriodStart[I] := 0;
                PeriodEnd[I] := 0;
                PeriodPrice[I] := 0.0;
            END_IF;
        END_FOR;
        Periods := Taken;
        Revision := Revision + 1;
    END_IF;
END_IF;

(* 3. Where Now is in the approved series, and the prices from Now on. *)
Current := 0;
Upcoming := 0;
Gaps := 0;
First := TRUE;
Weighted := 0.0;
Total := 0.0;
MinPrice := 0.0;
MaxPrice := 0.0;
FOR I := 1 TO Periods DO
    IF I > 1 THEN
        IF PeriodStart[I] > PeriodEnd[I - 1] THEN
            Gaps := Gaps + 1;
        END_IF;
    END_IF;
    IF PeriodEnd[I] > Now THEN
        IF Upcoming = 0 THEN
            Upcoming := I;
        END_IF;
        IF PeriodStart[I] <= Now THEN
            Current := I;
        END_IF;
        PeriodFrom := PeriodStart[I];
        IF PeriodFrom < Now THEN
            PeriodFrom := Now;
        END_IF;
        Seconds := LINT_TO_LREAL(PeriodEnd[I] - PeriodFrom);
        Weighted := Weighted + REAL_TO_LREAL(PeriodPrice[I]) * Seconds;
        Total := Total + Seconds;
        IF First OR PeriodPrice[I] < MinPrice THEN
            MinPrice := PeriodPrice[I];
        END_IF;
        IF First OR PeriodPrice[I] > MaxPrice THEN
            MaxPrice := PeriodPrice[I];
        END_IF;
        First := FALSE;
    END_IF;
END_FOR;
MeanPrice := 0.0;
IF Total > 0.0 THEN
    MeanPrice := LREAL_TO_REAL(Weighted / Total);
END_IF;
Valid := Current > 0;
CurrentPrice := 0.0;
NextPrice := 0.0;
IF Current > 0 THEN
    CurrentPrice := PeriodPrice[Current];
    IF Current < Periods THEN
        NextPrice := PeriodPrice[Current + 1];
    END_IF;
ELSIF Upcoming > 0 THEN
    NextPrice := PeriodPrice[Upcoming];
END_IF;
CoveredUntil := 0;
HoursAhead := 0.0;
IF Periods > 0 THEN
    CoveredUntil := PeriodEnd[Periods];
    IF CoveredUntil > Now THEN
        HoursAhead := LREAL_TO_REAL(LINT_TO_LREAL(CoveredUntil - Now) / 3600.0);
    END_IF;
END_IF;
END_FUNCTION_BLOCK
