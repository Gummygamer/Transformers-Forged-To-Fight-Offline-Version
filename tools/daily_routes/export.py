"""Run in the local Laya typed-decisions checkpoint directory. See README.md."""
import sys
from pathlib import Path

import laya
import torch
from onnxruntime.quantization import QuantType, quantize_dynamic

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from generate_daily_routes import QUESTION

TERRAINS = ("ruins", "forest", "desert", "mountains", "city", "river",
            "plains", "fields", "water", "ice", "snow", "rock")


class Route(torch.nn.Module):
    def __init__(self, model, fixed):
        super().__init__()
        self.model = model
        self.fixed = fixed

    def forward(self, ids):
        return self.model(ids, *self.fixed)[0]


def export():
    agent = laya.load(str(Path.cwd()), device="cpu")
    agent.model.float().eval()
    torch.backends.mha.set_fastpath_enabled(False)
    batches = []

    def capture(model, args, kwargs):
        if kwargs or len(args) != 5 or tuple(args[0].shape) != (1, 43):
            raise ValueError("Changed Laya input layout")
        batches.append(args)

    handle = agent.model.register_forward_pre_hook(capture, with_kwargs=True)
    for terrain in TERRAINS:
        agent.predict(f"Crossing {terrain}. Priority: avoid detection.", QUESTION)
    handle.remove()
    ids, *fixed = batches[0]
    if len(batches) != 12 or any(not torch.equal(x, y) for batch in batches
                                 for x, y in zip(fixed, batch[1:])):
        raise ValueError("All states must share the same marker positions and masks")
    torch.cat([b[0] for b in batches]).numpy().astype("<i8").tofile("states.bin")
    ids.numpy().astype("<i8").tofile("ids.bin")
    with torch.no_grad():
        torch.onnx.export(Route(agent.model, fixed).eval(), (ids,), "daily.onnx",
                          dynamo=False, opset_version=18, input_names=["ids"], output_names=["scores"])
    quantize_dynamic("daily.onnx", "daily-int8.onnx", per_channel=True,
                     weight_type=QuantType.QInt8, op_types_to_quantize=["MatMul"])


if __name__ == "__main__":
    export()
