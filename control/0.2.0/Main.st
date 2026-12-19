(* Offline Monday-Friday 08:00-17:00 schedule. Set time inputs from a
   qualified time source; this example does not read a runtime clock. *)
PROGRAM Main
VAR
    WeekProgram : FB_SCHEDULE;
    CurrentWeekday : INT := 1;
    CurrentMinute : INT := 510;
    ClockValid : BOOL := FALSE;
    Scheduled : BOOL;
    ScheduleValid : BOOL;
    NextChangeMinutes : INT;
END_VAR
WeekProgram(Weekday := CurrentWeekday, MinuteOfDay := CurrentMinute,
    DaysMask := 31, StartMinute := 480, EndMinute := 1020,
    TimeValid := ClockValid, Enable := TRUE);
Scheduled := WeekProgram.Active;
ScheduleValid := WeekProgram.Valid;
NextChangeMinutes := WeekProgram.MinutesToChange;
END_PROGRAM
