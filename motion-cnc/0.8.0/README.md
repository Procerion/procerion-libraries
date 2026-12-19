# Procerion Motion / CNC 0.8.0

**FB_STEP_DIR_SEQUENCE** consumes a pulse source and produces a finite STEP/DIR sequence. Add **Procerion Motion / CNC** in Libraries. Add **Procerion Foundation** as well when using its FB_PULSE_GENERATOR as in Main.st.

Call the pulse source first, using PulseEnable from the previous scan. Call the sequence second with PulseIn and PulseValid. The pulse source must present LOW while disabled and indicate invalid timing via PulseValid. Execute must be observed LOW before a request. Its rising edge with Enable active starts the move. Execute may go LOW during a move. Use Abort or remove Enable to interrupt it. Requests during a move are consumed rather than queued.

Steps and Reverse are latched when a request starts. A complete scan separates the direction update from enabling the pulse source. The last high phase finishes before Done. Abort, loss of Enable, or invalid pulse input during a move disables pulse generation and clears STEP on that scan. Direction is held until the next accepted request. Done, Aborted and Error are cleared by a new request. ErrorID 1 is an invalid step count. ErrorID 2 is an invalid pulse source or a high level while starting or arming. CommandedSteps counts STEP rising edges.

The block interface separates sequence logic from timing. Configure the pulse source, output path and drive to meet the drive's electrical and timing requirements. Commission those limits on the target runtime and hardware. The software example is cyclic and intended for low rates. The block reports commanded steps. Use a separate feedback path for position or movement confirmation.

See [Spindle command interface](SPINDLE.md) for FB_SPINDLE_COMMAND.

## Axis homing

FB_AXIS_HOME_COMMAND hands homing over to a drive adapter. Observe Execute low with Enable active before requesting homing. At start the drive must report fresh feedback, ready, idle and DriveDone low. It must then report DriveBusy with DriveDone low before completing with DriveDone high and DriveBusy low. An adapter for a drive with different native signals must normalize them to this handshake.

The block latches Timeout at start. Abort or loss of Enable drops HomeCommand. The adapter must implement cancellation when HomeCommand drops before completion. ErrorID 1 means invalid timeout, 2 unavailable feedback or drive not ready for the handshake, 3 drive fault, and 4 timeout. Reset clears the latched result with Execute low and fresh feedback. Done reports the last request result. The axis adapter remains responsible for current homed status, limit switches and machine-specific motion.

## Absolute positioning

FB_AXIS_MOVE_ABSOLUTE takes an Execute rising edge with Enable active and fresh, ready, homed and idle drive feedback. The block validates the target against MinPosition and MaxPosition and requires positive Velocity within MaxVelocity. It latches the target, speed, tolerance and timeout at start. Command parameters stay available after the move. The adapter must act on them only with MoveCommand asserted.

The drive adapter must acknowledge with DriveBusy high and DriveDone low, then report DriveDone high and DriveBusy low. The block also checks the actual position against the latched tolerance before returning Done. Drop Enable or assert Abort to withdraw the request. The adapter must implement cancellation if MoveCommand drops before completion. ErrorID 1 means invalid settings, 2 unavailable or incompatible feedback, 3 drive fault, 4 timeout, and 5 completed outside tolerance. Reset requires Execute low, fresh feedback and no drive fault.

Position limits here validate requested targets. Drive-side limits, trajectory generation, units and safety functions belong in the drive integration.

## Relative positioning

FB_AXIS_MOVE_RELATIVE uses the same drive handshake and result codes as absolute positioning. Distance is signed and uses the same units as ActualPosition. On acceptance, the block calculates and latches the absolute target from the current position and the requested distance. Changing either input during the move does not change the latched target. ErrorID 1 also covers a start or target outside the limits and a distance that results in no representable change.

## Manual jog

FB_AXIS_JOG_COMMAND uses maintained JogForward and JogReverse requests. Start with both inputs low, Enable active, and fresh, ready, homed and stationary drive feedback. Releasing the input, reversing directly, reaching the requested direction's limit, or losing readiness or feedback drops JogCommand and sets VelocityCommand to zero. Afterward, both jog inputs must be low together with confirmed standstill to rearm. At a limit a later request in the opposite direction is permitted.

ErrorID 1 means invalid numeric settings, 2 unavailable axis feedback and 3 conflicting jog requests. AtLimit identifies a blocked direction. The drive adapter implements stopping and must enforce machine-specific travel limits and deceleration. A cyclic position comparison cannot account for braking distance by itself.

## Axis mode arbitration

FB_AXIS_MODE_ARBITER allocates one axis to homing, positioning or manual jog. Call it before the command blocks. Use HomePermit, MovePermit and JogPermit as mode enables. Use separate operation requests for Execute or the jog buttons. If both absolute and relative positioning blocks are present, select only one of them in Move mode.

The block becomes Ready when all mode requests are low, feedback is fresh and the drive reports idle. Keep the selected mode request high to retain its permit. Releasing it, switching directly to another mode, requesting multiple modes, losing feedback or detecting a drive fault withdraws all permits. Re-arm with all requests low and confirmed idle. ActiveMode is 0 for none, 1 for homing, 2 for positioning and 3 for jog.

The drive adapter must report DriveIdle only when the axis is stationary and has no active or pending command. It remains responsible for carrying out stops when a permit is withdrawn.

## Controlled stop

Call FB_AXIS_STOP_COMMAND before the mode arbiter and use MotionInhibit to remove its Enable. Forward StopCommand to the drive adapter with priority over home, move and jog. Keep requests low until the arbiter can rearm.

StopCommand stays asserted until StopRequest is low and fresh drive feedback confirms standstill. A timeout or drive fault keeps it asserted until the operator resets after standstill and the fault is cleared. Stopped indicates confirmed standstill while StopCommand is held. ErrorID 1 means invalid timeout, 2 drive fault, and 3 standstill not confirmed before timeout. Timeout is latched when stopping starts.

The drive adapter performs the controlled deceleration. Emergency stop and safe torque off require the machine's safety system.
