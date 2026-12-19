(* Control 0.2.0 / MIT. Weekly schedule with explicit, quality-qualified time.
   Weekday=1 Monday .. 7 Sunday; minute-of-day=0..1439. DaysMask=0..127,
   bit 0 Monday .. bit 6 Sunday. Overnight intervals belong to their start day.
   Start inclusive, end exclusive. Equal times or zero mask mean no interval.
   MinutesToChange is a strictly future nominal week-minute distance, or -1.
   No clock access, timezone/DST conversion, holidays or retained state. *)
FUNCTION_BLOCK FB_SCHEDULE
VAR_INPUT
    Weekday : INT := 1;
    MinuteOfDay : INT := 0;
    DaysMask : INT := 31;
    StartMinute : INT := 480;
    EndMinute : INT := 1020;
    TimeValid : BOOL := FALSE;
    Enable : BOOL := TRUE;
END_VAR
VAR_OUTPUT
    Active : BOOL := FALSE;
    Valid : BOOL := FALSE;
    TimeFault : BOOL := TRUE;
    ConfigurationError : BOOL := FALSE;
    MinutesToChange : INT := -1;
END_VAR
VAR
    ParametersValid : BOOL;
    NowMinute : INT;
    Day : INT;
    DayBit : INT;
    StartIndex : INT;
    EndIndex : INT;
    StartDelta : INT;
    EndDelta : INT;
END_VAR
Active := FALSE;
MinutesToChange := -1;
TimeFault := NOT TimeValid;
ParametersValid := (Weekday >= 1) AND (Weekday <= 7)
    AND (MinuteOfDay >= 0) AND (MinuteOfDay <= 1439)
    AND (DaysMask >= 0) AND (DaysMask <= 127)
    AND (StartMinute >= 0) AND (StartMinute <= 1439)
    AND (EndMinute >= 0) AND (EndMinute <= 1439);
ConfigurationError := NOT ParametersValid;
Valid := TimeValid AND ParametersValid;
IF Enable AND Valid AND (DaysMask > 0) AND (StartMinute <> EndMinute) THEN
    NowMinute := (Weekday - 1) * 1440 + MinuteOfDay;
    MinutesToChange := 10080;
    DayBit := 1;
    FOR Day := 1 TO 7 DO
        IF ((DaysMask / DayBit) MOD 2) = 1 THEN
            StartIndex := (Day - 1) * 1440 + StartMinute;
            EndIndex := (Day - 1) * 1440 + EndMinute;
            IF EndMinute < StartMinute THEN EndIndex := EndIndex + 1440; END_IF;
            IF EndIndex > 10080 THEN
                IF (NowMinute >= StartIndex) OR (NowMinute < EndIndex - 10080) THEN Active := TRUE; END_IF;
            ELSE
                IF (NowMinute >= StartIndex) AND (NowMinute < EndIndex) THEN Active := TRUE; END_IF;
            END_IF;
            StartDelta := (StartIndex - NowMinute + 10080) MOD 10080;
            EndDelta := (EndIndex - NowMinute + 10080) MOD 10080;
            IF StartDelta = 0 THEN StartDelta := 10080; END_IF;
            IF EndDelta = 0 THEN EndDelta := 10080; END_IF;
            MinutesToChange := MIN(MinutesToChange, MIN(StartDelta, EndDelta));
        END_IF;
        DayBit := DayBit * 2;
    END_FOR;
END_IF;
END_FUNCTION_BLOCK
