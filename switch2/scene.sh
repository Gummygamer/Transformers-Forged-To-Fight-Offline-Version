#!/bin/sh
set -eu
cd "$(dirname "$0")"
engine=${RIVET:-../../rivet}
: "${TFTF_310_APK:?Set the original APK path}"
: "${TFTF_MANAGED:?Set the rebuilt Managed directory}"
mkdir -p out
: "${ODR_DIR:?Set ODR_DIR to the offline WAD build directory}"
export BRIDGE_WAD="$ODR_DIR/toc.wad" BRIDGE_INDEX="$PWD/out/wad.idx"
python3 index_wad.py "$ODR_DIR" "$BRIDGE_INDEX"
"${PYTHON:-python3}" textures.py "$TFTF_310_APK"
# The scene is the Unity 2020 bundle the launcher converter makes from the user's 3.1.0 player data,
# matching the field layouts of the Unity 2020 assemblies in TFTF_MANAGED.
: "${TFTF_TYPETREES:?Set TFTF_TYPETREES to the Unity 2020 TypeTreeDump bundle}"
work=${RIVET_WORK:-$(dirname "$ODR_DIR")/rivet-input}
mkdir -p "$work/apk310"
if [ ! -f "$work/resources.bundle" ] || [ "$TFTF_310_APK" -nt "$work/resources.bundle" ]; then
  (cd "$work/apk310" && unzip -qo "$TFTF_310_APK" 'assets/bin/Data/*' assets/characters/moves.assetbundle)
  "${PYTHON:-python3}" ../mono310/launcher/convert/convert_player_data.py "$work/apk310/assets/bin/Data" \
    "$TFTF_TYPETREES" "$work/apk310/assets/characters/moves.assetbundle" "$work/resources.bundle" >"$work/convert.log"
fi
"${PYTHON:-python3}" "$engine/export.py" "$work/resources.bundle" out/level0.scene Certs
cargo run -q --bin rivet --manifest-path "$engine/Cargo.toml" -- out/level0.scene >out/scripts.tsv
dotnet run --project "$engine/audit" -- "$TFTF_MANAGED" out/scripts.tsv out/calls.tsv out/callbacks.rs bindings.tsv
export BRIDGE_CALLBACKS="$PWD/out/callbacks.rs"
export BRIDGE_STORE="$PWD/out/store.bin"
echo '#[cfg(test)] mod integration { include!(env!("BRIDGE_TEST")); }' >> "$BRIDGE_CALLBACKS"
export BRIDGE_TEST="$PWD/boot_test.rs"
export CARGO_TARGET_DIR="$PWD/out/cargo"
export RUSTFLAGS="--cfg bridge_callbacks"
cargo test --locked --manifest-path "$engine/Cargo.toml" --lib
BRIDGE_FRAME=out/host.rgba cargo run --quiet --locked --manifest-path "$engine/Cargo.toml" --bin check-scene -- out/level0.scene out/background.rgba out/logo.rgba >out/boot.log
cat out/boot.log
grep -q "^Model: Nintendo Switch 2" out/boot.log
grep -q "^21 registered objects" out/boot.log
RUSTFLAGS="$RUSTFLAGS -C relocation-model=pic" cargo rustc --locked --manifest-path "$engine/Cargo.toml" --release --lib --target aarch64-unknown-none --crate-type staticlib
cp "$CARGO_TARGET_DIR/aarch64-unknown-none/release/librivet.a" out/libbridge.a
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -w /src "${OUNCE_IMAGE:-ns2-ounce-devkit:local}" sh -ec '
sdk=$DEVKITPRO/libounce
$DEVKITPRO/devkitA64/bin/aarch64-none-elf-gcc -O2 -Wall -Wextra -Werror -mcpu=cortex-a78c+crypto -mtp=soft -fPIE -D__SWITCH__ -D__SWITCH2__ -I$sdk/include -specs=$sdk/switch.specs scene.c out/libbridge.a -L$sdk/lib -lnx -lm -o out/scene.elf
cd out
nacptool --create "TFTF - Scene diagnostic" "Offline Revival" 0.1.0 scene.nacp
elf2nro scene.elf scene.nro --nacp=scene.nacp --icon=$sdk/default_icon.jpg
cp -r $sdk/licenses .
'
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED
import os

root = Path("out")
files = [root / name for name in ("scene.nro", "level0.scene", "logo.rgba", "background.rgba")]
if files[0].read_bytes()[16:20] != b"NRO0":
    raise SystemExit("Invalid NRO header")
wad = Path(os.environ["BRIDGE_WAD"])
package = wad.parent / "scene-local.zip"
tmp = package.with_suffix(".zip.tmp")
with ZipFile(tmp, "w", ZIP_DEFLATED) as archive:
    archive.write(wad, "switch/tftf/toc.wad", compress_type=ZIP_STORED)
    for path in [*files, *root.glob("licenses/*.txt")]:
        archive.write(path, "switch/tftf/" + str(path.relative_to(root)))
tmp.replace(package)
(root / "package-path").write_text(str(package.resolve()))
print(package)
PY
