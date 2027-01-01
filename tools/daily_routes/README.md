# Daily missions

The Mono 3.1.0 catalog serves Patrol (six fights) and Expedition (ten) with separate UTC-day saves.
Both use existing enemies and first-clear rewards.

## Where the routes come from

- **Android and iOS:** `mono310/launcher/shell/Tftf/TftfDailyRoutes.cs` generates both routes for today and tomorrow
  before the server starts, then checks for the UTC rollover every minute. It samples from the scores that
  [Laya](https://huggingface.co/Infin8-AI/laya/tree/main/typed-decisions) gives each of its 12 fixed terrain scenarios
  (`mono310/launcher/shell/daily/laya-scores-v1.bin`, 36 numbers), with the day as the seed, so both platforms get the
  same scenario and seed on a given day. A route that repeats yesterday's is mirrored.
- **PC, and the fallback:** 64 routes in `Server/data/daily_routes.json`, one after another. Rebuild them from the
  repository root with `python tools/generate_daily_routes.py /path/to/typed-decisions`.

The server validates each step of a generated route. When a mission is opened before its route exists, the server pins
the bundled route for that mission. Launchers 1.2 and 1.3 for Android ran the model from a 600 MB add-on instead; newer
ones delete it at start-up.

## Rebuilding the scores

Use the Laya typed-decisions checkpoint including its encoder config, tokenizer and agent config. The tested CPU
environment used Python 3.12, laya 0.6.0, torch 2.16.0, transformers 5.27.1, onnx 1.23.2 and onnxruntime 1.32.0.
From the checkpoint directory run `python /path/to/tools/daily_routes/export.py`: it fixes the decision question and
mask and writes `daily-int8.onnx` and `states.bin` (12 pretokenized scenarios). Then run
`python tools/daily_routes/build_scores.py MODEL_DIR`. Keep the weights and generated binaries outside Git.

## Test

`python tools/daily_routes/test_routes.py` (.NET 8 or newer) generates 366 days of routes and compares them with the recorded
output of the add-on's Java sampler. New scores change the routes, so update the recorded hash with them.
