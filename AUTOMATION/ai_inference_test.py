"""Reusable OpenVINO CPU baseline inference & ONNX verification script."""

import argparse
import json
import statistics
import time
from pathlib import Path

import numpy as np
import onnx
import openvino as ov


def main():
    parser = argparse.ArgumentParser(description="Verify ONNX model and benchmark OpenVINO CPU inference.")
    parser.add_argument("--model", required=True, help="Path to ONNX model")
    parser.add_argument("--runs", type=int, default=100, help="Number of timed inference runs")
    args = parser.parse_args()

    model_path = Path(args.model)
    onnx_model = onnx.load(str(model_path))
    onnx.checker.check_model(onnx_model)

    core = ov.Core()
    ov_model = core.read_model(str(model_path))
    compiled = core.compile_model(ov_model, "CPU")

    input_port = compiled.input(0)
    shape = [dim if isinstance(dim, int) and dim > 0 else 1 for dim in input_port.partial_shape.to_shape()] if input_port.partial_shape.is_static else [1, 6]
    sample = np.ones(shape, dtype=np.float32)

    for _ in range(5):
        compiled({0: sample})

    lat_ms = []
    out = None
    for _ in range(args.runs):
        t0 = time.perf_counter_ns()
        res = compiled({0: sample})
        t1 = time.perf_counter_ns()
        lat_ms.append((t1 - t0) / 1_000_000.0)
        out = next(iter(res.values()))

    result = {
        "device": "CPU",
        "device_name": core.get_property("CPU", "FULL_DEVICE_NAME").strip(),
        "model": str(model_path),
        "runs": args.runs,
        "mean_ms": round(statistics.mean(lat_ms), 4),
        "median_ms": round(statistics.median(lat_ms), 4),
        "output_shape": list(out.shape),
    }
    print("OPENVINO_TEST_OK:", json.dumps(result))


if __name__ == "__main__":
    main()
