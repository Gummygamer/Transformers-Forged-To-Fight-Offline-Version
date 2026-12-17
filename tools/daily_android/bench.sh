#!/usr/bin/env bash
# Run from the directory containing the export and the unpacked ONNX Runtime Android AAR.
set -eu
src=$(dirname "$(realpath "$0")")
sdk=${ANDROID_HOME:-$HOME/Android/Sdk}
adb=$sdk/platform-tools/adb
javac --release 11 -cp classes.jar -d . "$src/DailyBench.java"
"$sdk/build-tools/35.0.0/d8" --min-api 26 --lib "$sdk/platforms/android-35/android.jar" --output bench.jar classes.jar DailyBench.class
remote=/data/local/tmp/tftf-daily-bench
"$adb" shell mkdir -p "$remote"
"$adb" push bench.jar jni/arm64-v8a/*.so ids.bin daily-int8.onnx "$remote/"
for threads in 1 2 4; do
    echo "threads=$threads"
    "$adb" shell "cd $remote && LD_LIBRARY_PATH=$remote CLASSPATH=$remote/bench.jar app_process /system/bin DailyBench $threads"
done
