# Spindle command interface

FB_SPINDLE_COMMAND accepts a maintained Run request, desired direction and a speed in rpm. Observe Run low with Enable active before requesting a start. Wire DriveReady, DriveStopped, DriveAtSpeed and DriveFault to the drive adapter. FeedbackValid must mean fresh, usable feedback. Keep StopTimeout constant during a stop.

RunCommand, ReverseCommand and SpeedCommandRpm are commands for the drive adapter. Direction stays unchanged while stopping. A maintained request in the opposite direction can restart after confirmed standstill. Removing Enable or Run drops the run command and speed reference. Re-enabling requires a fresh Run request. Fault reset requires Run low, valid standstill feedback and no drive fault.

FaultID identifies the first latched fault. 1 means invalid speed or configuration, 2 drive fault, 3 unavailable feedback, 4 stop timeout, and 5 drive readiness lost while running.

Drive-specific braking, polarity, scaling and safety functions belong in the drive integration. Validate feedback and stop behaviour on the target drive before commissioning.
