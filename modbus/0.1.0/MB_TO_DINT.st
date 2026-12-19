(* Procerion Modbus 0.1.0 / MIT
   The DINT held in two registers, First at the lower address. Swap FALSE: the
   high word first, in the register with the lower address (Modbus' own byte order carried over to
   words, as most devices do); Swap TRUE: the low word first. A data sheet that calls the order
   CDAB, "word swapped" or "little-endian words" needs Swap TRUE. *)
FUNCTION MB_TO_DINT : DINT
VAR_INPUT
    First : WORD;
    Second : WORD;
    Swap : BOOL;
END_VAR
VAR
    Bits : UDINT;
END_VAR
IF Swap THEN
    Bits := WORD_TO_UDINT(Second) * 65536 + WORD_TO_UDINT(First);
ELSE
    Bits := WORD_TO_UDINT(First) * 65536 + WORD_TO_UDINT(Second);
END_IF;
MB_TO_DINT := UDINT_TO_DINT(Bits);
END_FUNCTION
