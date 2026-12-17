#!/usr/bin/env python3
"""Packs the optional daily missions add-on that the Android launcher loads.

usage: build_addon.py MODEL_DIR ORT_AAR OUT.zip

MODEL_DIR holds daily-int8.onnx and states.bin from export.py plus the licence texts.
ORT_AAR is onnxruntime-android-1.32.0.aar. Needs javac (JDK 17) and d8 from the Android SDK.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ADDON_VERSION = 1
REPO = Path(__file__).resolve().parents[2]
ABIS = ("arm64-v8a", "armeabi-v7a")


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    model, aar, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    sdk = Path(os.environ.get("ANDROID_HOME", Path.home() / "Android/Sdk"))
    android_jar = sdk / "platforms/android-35/android.jar"
    d8 = shutil.which("d8") or str(sdk / "build-tools/35.0.0/d8")
    with tempfile.TemporaryDirectory() as tmp, zipfile.ZipFile(aar) as ort:
        tmp = Path(tmp)
        (tmp / "ort.jar").write_bytes(ort.read("classes.jar"))
        # UnityPlayer is resolved from the game at run time; compile against a stub.
        stub = tmp / "stub/com/unity3d/player/UnityPlayer.java"
        stub.parent.mkdir(parents=True)
        stub.write_text("package com.unity3d.player;\n"
                        "public class UnityPlayer { public static android.app.Activity currentActivity; }\n")
        subprocess.run(["javac", "--release", "11", "-nowarn", "-cp", f"{tmp / 'ort.jar'}:{android_jar}",
                        "-d", str(tmp / "stubclasses"), str(stub)], check=True)
        subprocess.run(["javac", "--release", "11", "-cp",
                        f"{tmp / 'ort.jar'}:{android_jar}:{tmp / 'stubclasses'}", "-d", str(tmp / "classes"),
                        str(REPO / "tools/daily_android/DailyRoutes.java")], check=True)
        classes = sorted(str(p) for p in (tmp / "classes").rglob("*.class"))
        (tmp / "dex").mkdir()
        subprocess.run([d8, "--release", "--min-api", "26", "--lib", str(android_jar),
                        "--output", str(tmp / "dex"), str(tmp / "ort.jar"), *classes], check=True)
        out.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, allowZip64=True) as z:
            z.writestr("tftf-daily-addon.txt", f"Transformers Forged to Fight revival daily missions add-on {ADDON_VERSION}\n")
            z.write(tmp / "dex/classes.dex", "classes.dex")
            for abi in ABIS:
                for lib in ("libonnxruntime.so", "libonnxruntime4j_jni.so"):
                    z.writestr(f"lib/{abi}/{lib}", ort.read(f"jni/{abi}/{lib}"))
            z.write(model / "states.bin", "states.bin")
            # Stored: the launcher can unpack the 570 MiB model at copy speed.
            z.write(model / "daily-int8.onnx", "daily-int8.onnx", compress_type=zipfile.ZIP_STORED)
            for name in ("LAYA-LICENSE.txt", "ORT-LICENSE.txt", "ORT-NOTICES.txt"):
                z.write(model / name, "licenses/" + name)
            z.writestr("licenses/NOTICE.txt",
                       "Laya typed-decisions by Infin8-AI (Apache-2.0)\n"
                       "https://huggingface.co/Infin8-AI/laya/tree/main/typed-decisions\n"
                       "Modified for fixed-input ONNX inference and per-channel quantization.\n"
                       "ONNX Runtime Android 1.32.0 by Microsoft (MIT).\n")
    print(out, out.stat().st_size >> 20, "MiB")


if __name__ == "__main__":
    main()
