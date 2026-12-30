"""Build the score pack that the Android and iOS launchers sample daily routes from."""
import sys
from pathlib import Path

import numpy as np
import onnxruntime as ort


def build(model, output):
    states = np.fromfile(model / "states.bin", dtype="<i8").reshape(12, 1, 43)
    session = ort.InferenceSession(str(model / "daily-int8.onnx"), providers=["CPUExecutionProvider"])
    scores = np.stack([session.run(None, {"ids": ids})[0][0, :3] for ids in states])
    if scores.shape != (12, 3) or not np.isfinite(scores).all():
        raise ValueError("Expected twelve finite left/center/right score triples")
    (output / "laya-scores-v1.bin").write_bytes(scores.astype("<f4").tobytes())


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(__file__).resolve().parents[2] / "mono310/launcher/shell/daily")
