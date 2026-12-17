# Daily missions on Android

The Mono 3.1.0 catalog serves Patrol (six fights) and Expedition (ten) with separate UTC-day saves.
Both use existing enemies and first-clear rewards. The server ships 64 routes sampled from Laya
choice probabilities. Rebuild these from the repository root with
`python tools/generate_daily_routes.py /path/to/typed-decisions`.

## Optional live generation

Use the [Laya typed-decisions checkpoint](https://huggingface.co/Infin8-AI/laya/tree/main/typed-decisions)
including its encoder config, tokenizer and agent config. The tested CPU environment used Python 3.12,
laya 0.6.0, torch 2.16.0, transformers 5.27.1, onnx 1.23.2 and onnxruntime 1.32.0.
From the checkpoint directory run `python /path/to/tools/daily_android/export.py`.
The export fixes the decision question and mask and produces 12 pretokenized terrain scenarios.
Only the 43 input tokens change. Keep the weights and generated binaries outside Git.

The model and its runtime ship as a separate add-on, so the game APKs keep their size.
Build it with `python3 tools/daily_android/build_addon.py MODEL_DIR onnxruntime-android-1.32.0.aar OUT.zip`
([AAR](https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/1.32.0/onnxruntime-android-1.32.0.aar)).
MODEL_DIR holds `daily-int8.onnx`, `states.bin` and the licence texts. The zip carries the dex code and
the native libraries for arm64-v8a and armeabi-v7a (about 595 MiB).

Players load it in the game: **Settings → DAILY MISSIONS** (the SUPPORT button, which has nothing to open offline)
opens the system file picker. The game unpacks the model and this phone's libraries into `tftf/daily` and restarts.
The same button removes it. At start-up `TftfProcess.java` copies the dex and libraries into the code cache
(external storage is noexec) and loads them with a `DexClassLoader`. Without the add-on it passes
`TFTF_DAILY_MISSIONS=0` and the server leaves both daily missions out of the catalog.
The optional worker runs at server startup, samples one path per mode from the model scores
and releases the session. The server validates each step. A preview or begin before the worker
finishes pins the bundled route for that mission. An open session prepares tomorrow’s maps during the last UTC minute.
If the app is closed, the next launch generates the current day. A cached pair skips inference. The model does not run on every frame or use player telemetry.

## Device measurement

Unpack `classes.jar` and `jni/arm64-v8a/*.so` from the AAR in the export directory.
With JDK 17, Android SDK 35 and an authorized phone, run
`bash /path/to/tools/daily_android/bench.sh` there while playing.
It pushes files to `/data/local/tmp/tftf-daily-bench` and runs a separate Android process
with 1, 2 and 4 threads. It reports session load, first inference, 20 warm samples and process RSS.
This isolates model cost. Use the TftfDaily log in an enabled build for actual two-route startup time.
Warm latency excludes tokenization. Compare game frame timing separately with and without inference.
