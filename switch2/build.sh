#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p out
python3 generate.py
cc -std=c11 -Wall -Wextra -Werror -DTEST main.c -o out/test
out/test
docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/src" -w /src "${OUNCE_IMAGE:-ns2-ounce-devkit:local}" sh -ec '
sdk=$DEVKITPRO/libounce
$DEVKITPRO/devkitA64/bin/aarch64-none-elf-gcc -O2 -Wall -Wextra -Werror -mcpu=cortex-a78c+crypto -mtp=soft -fPIE -D__SWITCH__ -D__SWITCH2__ -I$sdk/include -specs=$sdk/switch.specs main.c -L$sdk/lib -lnx -lm -o out/tftf.elf
cd out
nacptool --create "TFTF - Act 1" "Offline Revival" 0.1.0 tftf.nacp
elf2nro tftf.elf tftf.nro --nacp=tftf.nacp --icon=$sdk/default_icon.jpg
cp -r $sdk/licenses .
'
cp /usr/share/doc/fonts-dejavu-core/copyright out/licenses/DejaVu.txt
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

app = Path("out/tftf.nro")
if app.read_bytes()[16:20] != b"NRO0":
    raise SystemExit("Invalid NRO header")
with ZipFile("out/tftf-switch2.zip", "w", ZIP_DEFLATED) as package:
    for path in [app, *Path("out/licenses").glob("*.txt")]:
        package.write(path, "switch/tftf/" + str(path.relative_to("out")))
PY
