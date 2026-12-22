(* Procerion Data Series 0.1.0 / MIT: an example, not an export.
   A weather forecast from MET Norway (api.met.no) in a data source of the PLC: the times into
   Temperature.Times and Precipitation.Times, the values into .Values, the number of points into
   .Count (Data Sources → Add series … → Time series, or From an example … → MET Norway). *)
PROGRAM Main
VAR
    Latitude : REAL := 59.91;      (* in the data source's address, at most 4 decimals *)
    Longitude : REAL := 10.75;
    Now : LINT;
    Temperature : FB_TIME_SERIES;
    Precipitation : FB_TIME_SERIES;
    Frost : BOOL;
    RainNext6h : REAL;
END_VAR
Now := UTC_SECONDS();
Temperature(Now := Now, Interpolate := TRUE, Window := T#12h);
Precipitation(Now := Now, Window := T#6h);
(* Frost within 12 hours. *)
Frost := Temperature.Valid AND Temperature.Samples > 0 AND Temperature.Minimum < 0.0;
(* Millimetres in the next 6 hours: the points without next_1_hours are NaN and left out. *)
RainNext6h := Precipitation.Sum;
END_PROGRAM
