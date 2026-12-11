#!/usr/bin/env bash
# Newly authored. Compiles the Xcode project of the iOS shell on Linux (xcbuild_lite.py: clang + lld + an iPhoneOS SDK),
# signs the bundle ad hoc (rcodesign, from the apple-codesign crate) and zips it as an .ipa for a sideloading tool
# (AltStore, SideStore, Sideloadly, TrollStore), which re-signs it with the player's own Apple ID or certificate.
# Usage: build_ipa.sh <xcode project dir> <output .ipa>     Needs TFTF_IOS_SDK.
set -euo pipefail
XC=${1:?usage: build_ipa.sh <xcode project dir> <output .ipa>}
OUT=${2:?usage: build_ipa.sh <xcode project dir> <output .ipa>}
: "${TFTF_IOS_SDK:?set TFTF_IOS_SDK to an iPhoneOS.sdk folder}"
HERE=$(cd "$(dirname "$0")" && pwd)
CACHE=${TFTF_IOS_CACHE:-$(dirname "$(readlink -f "$OUT")")/ios-build-cache}   # the Unity export may be read-only (Docker)
STAGE="$CACHE/ipa"
rm -rf "$STAGE"; mkdir -p "$STAGE/Payload"
APP="$STAGE/Payload/TFTFRevival.app"
python3 "$HERE/xcbuild_lite.py" "$XC" "$APP" --sdk "$TFTF_IOS_SDK" --cache "$CACHE" ${TFTF_IOS_JOBS:+--jobs "$TFTF_IOS_JOBS"}
RCS=${RCODESIGN:-$(command -v rcodesign || echo "$HOME/.cargo/bin/rcodesign")}
if [ -x "$RCS" ]; then
  "$RCS" sign "$APP/Frameworks/UnityFramework.framework" >/dev/null
  "$RCS" sign "$APP" >/dev/null
  echo "signed ad hoc with $RCS"
else
  echo "warning: rcodesign not found (cargo install apple-codesign): the .ipa is unsigned" >&2
fi
rm -f "$OUT"
( cd "$STAGE" && python3 -c "
import os, sys, zipfile
with zipfile.ZipFile(sys.argv[1], 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for root, dirs, files in os.walk('Payload'):
        dirs.sort()
        for f in sorted(files):
            p = os.path.join(root, f)
            if os.path.islink(p):
                continue
            info = zipfile.ZipInfo.from_file(p, p)
            info.external_attr = (os.stat(p).st_mode & 0xFFFF) << 16
            with open(p, 'rb') as src:
                z.writestr(info, src.read(), zipfile.ZIP_DEFLATED)
" "$(readlink -f "$(dirname "$OUT")")/$(basename "$OUT")" )
ls -la "$OUT"
