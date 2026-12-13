# Switch 2 homebrew prototype

Extract `out/tftf-switch2.zip` at the SD card root and launch **TFTF - Act 1**
from a Switch 2 homebrew menu with libounce support. Hardware testing is pending.

The ten encounters follow the linear Arrival path in the server's Act 1
fixture. Labels, opponents and levels come from that snapshot. Combat rules,
timing and 2D graphics are original to this prototype. It runs offline with
no APK or server. Progress lasts until exit. The Unity client, original
assets, account, roster and other modes are outside this build.

Press A to start or retry. Tap A for a quick hit or X for a slower heavy hit.
Hold B when GUARD appears. Attacks lock out guarding during recovery.
Hits and successful blocks fill the three segments. Press Y when full for
a special. Plus exits.

## Build

Run `./switch2/build.sh` from the repository root on Linux with Docker,
a C11 compiler, Python 3 with Pillow, and Debian's fonts-dejavu-core.
The default Docker image is `ns2-ounce-devkit:local`. To use another
[ounce-devkit](https://github.com/ouncebrew/ounce-devkit) image set
`OUNCE_IMAGE` to its tag. The script generates the fixture and font tables,
runs a host simulation with framebuffer bounds checks, cross-compiles with
libounce and packages the NRO and licenses under `switch2/out/`.

## Full port work

The separate native engine path starts with `scene.sh`. It does not use the
Act 1 prototype. Place the Rivet engine repository (github.com/Gummygamer/rivet, private) next to this checkout
or set UNITY_BRIDGE to its absolute path. Install .NET 10, Rust with
`rustup target add aarch64-unknown-none`, and UnityPy 1.25.3. Use the same
Docker image as above. Pass absolute paths from the repository root.

```sh
TFTF_310_APK=/path/to/original.apk \
TFTF_MANAGED=/path/to/ShellProject/win/TFTF_Data/Managed \
PYTHON=/path/to/venv/bin/python ./switch2/scene.sh
```

The build extracts level0 and two title textures from the original APK. It
audits the rebuilt Windows assemblies, runs the Rust host tests, then links
the ARM64 library into a libounce application. Extract `out/scene-local.zip`
to the SD card root. Launch `switch/tftf/scene.nro` for boot diagnostics.
A runs the separate title texture test. B exits that test. Plus exits.
Keep this package private because it includes content from your APK.

### Current execution boundary

On the tested 3.1.0 input the host reads 215 GameObjects and 413 scripts.
Six translated callback methods run across 193 instances, including empty
methods. The audio catalogue registers 21 cues. No audio plays yet.
`Setup.Awake` stores the instance, sets the local endpoint and writes a
device log. The log uses simulated device information. Timer bindings record
labels without measuring time. The project bindings use country BR, English,
no saved language, and Android API level zero.

The isolated first step of `Setup.Start` enters `SetupSparx`, constructs
the client configuration and registers 11 game component types. It loads
six certificate assets, creates the sparxhub GameObject and invokes its
inherited Awake method. The host test checks the instance, endpoint, locale,
keepalive interval and component list. The filesystem manager registers HTTP, file,
ZIP, pack and ODR drivers. Driver registration alone does not mount the
content. Bug reporting records the loopback URL locally. The HTTP endpoint
constructor creates signing state and subscribes to updates. No request
has been sent. The iterator stops in Hub.Initialize at the call to
InitializeComponents (IL_00b8). The probe discards this partial state. The local Legible server is not running
on Switch 2. The title test draws APK textures directly without invoking the
login window. There is no 3D renderer or playable fight on this path.
Console execution has not been verified.

Use `BRIDGE_TRACE=Setup` during the build to inspect IL locally. Generated
sources, logs, call inventory and the private SD package stay under `out/`.
The host test in `boot_test.rs` pins the observed iterator stop for this
assembly. Update the expectation when adding support for the next call.

### Lichii test

After building, run `python3 switch2/lichii.py /path/to/lichii-oot.sh`.
It runs the packaged NRO with fresh XDG directories and a test marker on
its isolated SD card. The guest writes startup.log and the RGBA image.
The runner compares both with the host build and closes its own process.
Add `--require-display` to also require framebuffer submission. The script
retains private output under out/lichii-* for diagnosis.

Lichii nx2 build 93 ran the NRO and matched the host log and all
3,686,400 frame bytes. Its Switch 2 GSV service logged stub calls and
libounce framebuffer creation returned 0x2559 (BadGfxInit). The pixel
test covers the software renderer before presentation. It does not
verify display, input, or gameplay on console hardware.

Run `../rivet/laws/check.sh` from this repository root with Bend 2
and Node installed to verify the callback eligibility proofs and confirm
the compiled policy matches the table linked into the runtime.
