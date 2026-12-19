(* Procerion Modbus 0.3.0 / MIT
   One of the two registers that hold a REAL, for a write with function 16: Index 0 is
   the register at the lower address, Index 1 the next. Swap FALSE: the
   high word first, in the register with the lower address (Modbus' own byte order carried over to
   words, as most devices do); Swap TRUE: the low word first. A data sheet that calls the order
   CDAB, "word swapped" or "little-endian words" needs Swap TRUE.
     Values[0] := MB_REAL_WORD(Setpoint, 0, FALSE);
     Values[1] := MB_REAL_WORD(Setpoint, 1, FALSE); *)
FUNCTION MB_REAL_WORD : WORD
VAR_INPUT
    Value : REAL;
    Index : INT;
    Swap : BOOL;
END_VAR
VAR
    Bits : UDINT;
END_VAR
{external
    float value = VALUE;
    uint32_t bits;
    std::memcpy(&bits, &value, 4);
    BITS = bits;
}
IF (Index = 0) <> Swap THEN
    MB_REAL_WORD := UDINT_TO_WORD(Bits / 65536);
ELSE
    MB_REAL_WORD := UDINT_TO_WORD(Bits MOD 65536);
END_IF;
END_FUNCTION
