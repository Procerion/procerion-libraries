# Procerion libraries

The IEC 61131-3 Structured Text libraries of [Procerion](https://github.com/Procerion/procerion):
function blocks and functions for control, signal processing, energy prices and
EV charging, serial ports, Modbus RTU/TCP, M-Bus, AMS HAN meters, model railways
(DCC, Z21 LAN protocol), mutexes, and
WAGO special modules (DALI, MP-Bus, serial, power measurement).

Every library is a folder `<name>/<version>/` with its ST sources, a
`library.toml` manifest (exports, SHA-256 of each file, the compiler it is
tested with, the libraries it needs) and a `README.md`. A version is never
changed once it is released: a change is a new version beside it, and Procerion
Logic Studio upgrades a project in place.

Logic Studio brings these libraries along (the installer lets you choose them),
and the main repository has this repository as the submodule `libraries/`, where
the runtime's tests compile the libraries and run them against simulated devices.

## Using them without Procerion

The sources are plain ST. Most libraries compile with STruC++; some use
`{external}` calls into the Procerion Runtime's C++ glue (the serial port, the
mutex) and only run there. The manifest's `compiler` says which STruC++ version
a library is tested with.

## Checking

```sh
node check-libraries.mjs
```

checks that every exported file is there and has the SHA-256 its manifest
gives. CI runs it on every push.

## Licence

MIT ([LICENSE](LICENSE)). Contributions are welcome under the same licence; see the
main repository's
[CONTRIBUTING.md](https://github.com/Procerion/procerion/blob/main/CONTRIBUTING.md).

Vendor and product names (WAGO, Belimo, Vestel, Kamstrup, Aidon, Kaifa, Z21, YaMoRC and
others) are trademarks of their owners. The libraries are written from public
documentation; no vendor code is copied.
