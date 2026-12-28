# iOS shell

## Table of contents

- [What this is](#what-this-is)
- [For players](#for-players)
- [For builders](#for-builders)
- [Differences from Android](#differences-from-android)
- [Status](#status)

## What this is

The assetless launcher (see [`../../README.md`](../../README.md)) built for iPhone and iPad (arm64, IL2CPP, Metal,
iOS 12 or later; iOS 14 or later for a full-screen launch screen). It takes the same Android game files as the Android
launcher: your own 3.1.0 and 9.2.0 APKs and the Netflix 3.0.1 split package.

## For players

1. Install the `.ipa` with a sideloading tool (AltStore, SideStore, Sideloadly or TrollStore). It is signed ad hoc; the
   tool signs it again with your own Apple ID or certificate.
2. Put the three Android files on the device (the Files app, iCloud Drive or a computer).
3. Open the app, pick each file and tap "Install and play". The picker copies each file into the app.
4. When the install is done the app asks you to open it again (iOS apps cannot restart themselves).

The app's folder is visible in the Files app ("On My iPhone"), which also holds `tftf/install.log` and `tftf/server.log`.

## For builders

Everything runs on Linux; no Mac is needed. Extra requirements on top of the Android shell build:

| What | Where |
|---|---|
| Unity iOS Build Support for 2020.3.31f1 (Linux) | extract `UnitySetup-iOS-Support-for-Editor-2020.3.31f1.tar.xz` into the editor folder (`UNITY_2020_ROOT`) |
| an iPhoneOS SDK (`TFTF_IOS_SDK`) | for example `iPhoneOS16.5.sdk` from the theos SDK collection |
| LLVM with `clang`, `ld64.lld`, `llvm-ar` (15 or later) | the system packages |
| Rust target `aarch64-apple-ios` | `rustup target add aarch64-apple-ios` |
| `rcodesign` (optional, ad hoc signing) | `cargo install apple-codesign` |

```bash
export TFTF_SHELL=1 TFTF_TARGET=ios TFTF_IOS_SDK=/path/to/iPhoneOS16.5.sdk TFTF_LEGIBLE_SRC=/path/to/legible
mono310/launcher/shell/ios/build_legible.sh "$TFTF_WORK/inputs/liblegible_ios.a"
export TFTF_LEGIBLE_IOS="$TFTF_WORK/inputs/liblegible_ios.a"
mono310/launcher/shell/ios/build_jnistub.sh "$TFTF_WORK/inputs/jnistub"      # needs the .NET SDK
export TFTF_IOS_JNISTUB="$TFTF_WORK/inputs/jnistub"
mono310/run.sh assemble && mono310/run.sh assets && mono310/run.sh iosbuild && mono310/run.sh ipa
```

The result is `$TFTF_WORK/tftf-launcher-ios.ipa`. `iosbuild` exports the Xcode project (`$PROJECT/ios-xcode`, which also
builds in Xcode on a Mac); `ipa` compiles it with `xcbuild_lite.py`, a small builder that reads the project file, compiles
with clang and links with lld. Asset catalogs and storyboards need Xcode's tools, so the builder copies the icons as PNG
files and uses the `UILaunchScreen` Info.plist key. Objects are cached, so a second `ipa` run only relinks.

| File | What |
|---|---|
| `legible_ios/` | the Legible interpreter as a static library with one entry point, `tftf_legible_run` |
| `TftfIos.mm` | document picker, free space, the end-of-install prompt, `tftf/crash.log` |
| `build_jnistub.sh` | builds `../../tools/jnistub.cs` for the editor's Mono; the iOS build runs it on the game assemblies before IL2CPP |
| `build_legible.sh`, `xcbuild_lite.py`, `build_ipa.sh`, `clang_rt_shim.m` | the Linux toolchain steps |

## Differences from Android

- **Server:** iOS cannot start processes, so the game server runs on a thread inside the app.
- **Shaders:** the 2020.3 iOS player only has Metal. The game bundles carry GLES3 programs only, so fighters and boards draw
  with the authored stand-in shaders (TFTF/PbrLite and friends), as the Windows Direct3D build does. The native 9.2.0
  shader extraction of 1.1 is Android only.
- **Bundles** are stamped for iPhone during install (as on Windows); ETC textures stay as they are (iOS GPUs sample them).
- **SP3 actor hook:** the ARM64 run-time code patch in `android/native/stubs.c` cannot run on iOS (no writable code), so it is
  left out there.
- **Android Java calls:** the game code calls Android's Java layer unconditionally; those methods get default bodies (jnistub),
  as on Windows.
- **No shell:** the server scripts skip their shell commands (`TFTF_NO_SHELL=1`).
- **Restart after install:** the app closes after the install and the player opens it again.

## Status

Built and statically checked on Linux (Mach-O layout, linked libraries, signature, Info.plist). The in-app server entry point
was run on the build host. Not yet run on an iPhone or iPad: no iOS simulator exists for Linux.

### Rendering checks

Run the assets step with `TFTF_TARGET=ios` before exporting. The generator gates bloom by peak RGB
before applying the alpha mask. It also emits both lookup names for legacy NGUI soft clipping.
Run `python3 mono310/scripts/test_ios_shaders.py` to check generation and switching targets.

On device, compare the same arena just before and after READY. Check that midtones stay stable
and saturated sparks still glow. Scroll portraits, labels and frames past the team list header
and check both edges of the panel. These variants expect `_MainTex_ST` and `_ClipSharpness`.
If content still spills over, log the selected shader and check for multi-panel clipping parameters.

### Daily missions (launcher 1.3)

Daily Patrol and Daily Expedition are enabled automatically. The IPA includes the 36 Laya
scores for all 12 fixed scenarios in `Data/Raw/daily` alongside the license and attribution.
The launcher generates today's and tomorrow's routes on device before the server starts
and checks for UTC rollover every minute. No separate download or Settings action is needed.

To regenerate the scores from the [export environment](../../../../tools/daily_android/README.md),
run `python tools/daily_android/build_ios_scores.py MODEL_DIR` before assembly.
Run `python tools/daily_android/test_ios_routes.py` with .NET 8 and JDK 17+ to compare
366 days of routes against the Android sampler.
