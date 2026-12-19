# Procerion Signal Processing 0.1.0

First local ST library package: `FB_HYSTERESIS`. License: MIT (repository license).
Compiler target: STruC++ 0.7.0; REAL/BOOL interfaces usable in ST and FBD.
This is a first package, not the complete P0 Signal Processing library.

The GUI example button previews the latest bundled release. To install this original 0.1.0 release, choose **Browse library.toml…**
and select the manifest in this directory, then **Install verified package**
and **Add to target**. Installation alone
does not change the project. The target must support ST function blocks.
Project blocks are analyzed when the package is added. Select FB_HYSTERESIS in
the FBD Project blocks palette; each placed block has independent state.

For ST, declare `Controller : FB_HYSTERESIS;` and call it as in Main.st.
Main.st is an example and is not itself an exported package member.
No physical I/O or runtime connection is required by these examples.

The manifest namespace `Signal` is descriptive in schema 1. The ST type name
remains `FB_HYSTERESIS`, without a `Signal.` prefix. Name collisions are rejected;
general namespace resolution and package dependency solving are later work.

Value, Lower and Upper use the same caller-selected unit. Q turns TRUE when
Value >= Upper, FALSE when Value <= Lower, and holds its previous value between
the limits. Startup Q is FALSE. Reset forces Q FALSE while asserted; Valid still
reports validity of the bounds/value. Lower must be strictly below Upper.
Invalid bounds or NaN force Q/Valid FALSE. Infinity is not classified as a sensor
fault by this block; signal plausibility/finite-range checks belong upstream.
There is no retentive persistence or time dependency.

The package manifest lists SHA-256 for every exported source. Installation uses
`.studio/library-repository/ID/version/package-hash/`. Project schema 6 embeds
the source with version/package/source hashes, checked on open/save/build.
Sources are read-only; automatic update, dependency resolution, detaching a
source, uninstall and switching project library versions are not implemented.
Hashes establish content identity/integrity, not publisher authenticity.

Regenerate the source hash in library.toml whenever changing package content,
and publish intentional changes under a new version. Existing projects continue
to use their embedded snapshot even if the repository is absent or changed.
