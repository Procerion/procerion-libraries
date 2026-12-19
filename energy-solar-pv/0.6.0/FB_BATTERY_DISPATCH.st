(* Procerion Energy - Solar & PV 0.3.0 / MIT
   Stateless absolute battery power setpoint in kW: positive discharge,
   negative charge. Limits are nonnegative kW, SOC is percent in [0,100].
   Discharge blocked at/below MinSOC; charge blocked at/above MaxSOC.
   No BMS/driver, ramp, hysteresis, reserve-energy calculation or I/O. *)
FUNCTION_BLOCK FB_BATTERY_DISPATCH
VAR_INPUT
    Enable : BOOL := TRUE;
    RequestKW : REAL := 0.0;
    SOCPercent : REAL := 50.0;
    MinSOCPercent : REAL := 20.0;
    MaxSOCPercent : REAL := 90.0;
    MaxChargeKW : REAL := 0.0;
    MaxDischargeKW : REAL := 0.0;
END_VAR
VAR_OUTPUT
    SetpointKW : REAL := 0.0;
    UnservedKW : REAL := 0.0;
    AvailableChargeKW : REAL := 0.0;
    AvailableDischargeKW : REAL := 0.0;
    Limited : BOOL := FALSE;
    SOCBlocked : BOOL := FALSE;
    Valid : BOOL := FALSE;
END_VAR
VAR
    RealLimit : REAL := 3.402823466E+38;
END_VAR

SetpointKW := 0.0;
UnservedKW := 0.0;
AvailableChargeKW := 0.0;
AvailableDischargeKW := 0.0;
Limited := FALSE;
SOCBlocked := FALSE;
Valid := (ABS(RequestKW) <= RealLimit)
    AND (SOCPercent >= 0.0) AND (SOCPercent <= 100.0)
    AND (MinSOCPercent >= 0.0) AND (MinSOCPercent < MaxSOCPercent)
    AND (MaxSOCPercent <= 100.0)
    AND (MaxChargeKW >= 0.0) AND (MaxChargeKW <= RealLimit)
    AND (MaxDischargeKW >= 0.0) AND (MaxDischargeKW <= RealLimit);
IF Valid THEN
    IF Enable THEN
        IF SOCPercent < MaxSOCPercent THEN
            AvailableChargeKW := MaxChargeKW;
        END_IF;
        IF SOCPercent > MinSOCPercent THEN
            AvailableDischargeKW := MaxDischargeKW;
        END_IF;
        SetpointKW := MIN(MAX(RequestKW, -AvailableChargeKW), AvailableDischargeKW);
        SOCBlocked := ((RequestKW > 0.0) AND (SOCPercent <= MinSOCPercent))
            OR ((RequestKW < 0.0) AND (SOCPercent >= MaxSOCPercent));
    END_IF;
    UnservedKW := RequestKW - SetpointKW;
    Limited := RequestKW <> SetpointKW;
END_IF;
END_FUNCTION_BLOCK
