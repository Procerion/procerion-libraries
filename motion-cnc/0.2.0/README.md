# Procerion Motion / CNC 0.2.0

**FB_STEP_DIR_SEQUENCE** consumes a pulse source and produces a finite STEP/DIR sequence. Add **Procerion Motion / CNC** in Libraries. Add **Procerion Foundation** as well when using its FB_PULSE_GENERATOR as in Main.st.

Call the pulse source first, using PulseEnable from the previous scan. Call the sequence second with PulseIn and PulseValid. The pulse source must present LOW while disabled and indicate invalid timing via PulseValid. Execute must be observed LOW before a request. Its rising edge with Enable active starts the move. Execute may go LOW during a move. Use Abort or remove Enable to interrupt it. Requests during a move are consumed rather than queued.

Steps and Reverse are latched when a request starts. A complete scan separates the direction update from enabling the pulse source. The last high phase finishes before Done. Abort, loss of Enable, or invalid pulse input during a move disables pulse generation and clears STEP on that scan. Direction is held until the next accepted request. Done, Aborted and Error are cleared by a new request. ErrorID 1 is an invalid step count. ErrorID 2 is an invalid pulse source or a high level while starting or arming. CommandedSteps counts STEP rising edges.

The block interface separates sequence logic from timing. Configure the pulse source, output path and drive to meet the drive's electrical and timing requirements. Commission those limits on the target runtime and hardware. The software example is cyclic and intended for low rates. The block reports commanded steps. Use a separate feedback path for position or movement confirmation.

See [Spindle command interface](SPINDLE.md) for FB_SPINDLE_COMMAND.
