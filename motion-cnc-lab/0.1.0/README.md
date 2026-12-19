# Procerion Motion / CNC Lab 0.1.0

In Logic Studio, search for **Motion / CNC Lab** under **Libraries** and choose **Add**. The project stores a versioned snapshot of the Structured Text sources. Use the block details for help and the FBD interface preview.

- `FB_LAB_STEPPER_PULSES` generates 1–32 slow bench pulses. Set `Run` low before starting. The sequence latches direction and step count and aborts when `Run` drops.
- `FB_LAB_STEP_READBACK` counts sampled rising edges. It compares the count after completion and checks that STEP has returned low. Use `Checked` together with `Mismatch` to read the result.

`Main.st` demonstrates both blocks with offline loopback. The Blink lab uses WAGO output readback instead. The blocks provide bench logic and process-image diagnostics. Drive timing, homing, coordinated motion and mechanical feedback require a separate runtime integration.
