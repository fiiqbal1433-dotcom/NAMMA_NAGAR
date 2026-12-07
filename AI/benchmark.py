"""Benchmark the flood-risk model on ONE OpenVINO device per process.

Run:  .venv\\Scripts\\python.exe AI\\benchmark.py --device CPU
      (repeat with --device GPU / NPU on the Intel Core Ultra PC)

One device per process on purpose: on the Ryzen dev laptop, opening GPU.0 and GPU.1
in the same process crashed at teardown (0xC0000409).

Results go to AI/benchmarks/<device>_<cpu>.json. Only numbers measured on the Intel
PC may be quoted in the pitch; Ryzen numbers are for development only.
"""
from __future__ import annotations

import argparse
import json
import platform
import re
import statistics
import time
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import openvino as ov

AI_DIR = Path(__file__).resolve().parent
GRID_TILES = 32 * 32  # whole ward per inference call
N_FEATURES = 8


def cpu_name() -> str:
    core = ov.Core()
    try:
        return core.get_property("CPU", "FULL_DEVICE_NAME").strip()
    except Exception:
        return platform.processor()


def run(device: str, iterations: int, warmup: int) -> dict:
    core = ov.Core()
    if device not in core.available_devices:
        raise SystemExit(f"Device {device} not available. Found: {core.available_devices}")

    model = core.read_model(AI_DIR / "models" / "flood_risk.xml")
    model.reshape({0: [GRID_TILES, N_FEATURES]})  # static shape: required for NPU, faster elsewhere

    t0 = time.perf_counter()
    compiled = core.compile_model(model, device, {"PERFORMANCE_HINT": "LATENCY"})
    compile_ms = (time.perf_counter() - t0) * 1000

    request = compiled.create_infer_request()
    x = np.random.default_rng(0).random((GRID_TILES, N_FEATURES), dtype=np.float32)
    for _ in range(warmup):
        request.infer({0: x})

    times = []
    for _ in range(iterations):
        t = time.perf_counter()
        request.infer({0: x})
        times.append((time.perf_counter() - t) * 1000)
    times.sort()

    mean_ms = statistics.fmean(times)
    return {
        "device": device,
        "device_name": core.get_property(device, "FULL_DEVICE_NAME").strip(),
        "cpu": cpu_name(),
        "tiles_per_call": GRID_TILES,
        "iterations": iterations,
        "compile_ms": round(compile_ms, 2),
        "mean_ms": round(mean_ms, 4),
        "p50_ms": round(times[len(times) // 2], 4),
        "p95_ms": round(times[int(len(times) * 0.95) - 1], 4),
        "tiles_per_second": round(GRID_TILES / (mean_ms / 1000)),
        "measured_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "openvino": ov.__version__.split("-")[0],
    }


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--device", default="CPU", help="CPU, GPU, GPU.0, NPU ... (one per run)")
    p.add_argument("--iterations", type=int, default=500)
    p.add_argument("--warmup", type=int, default=20)
    a = p.parse_args()

    result = run(a.device, a.iterations, a.warmup)
    out_dir = AI_DIR / "benchmarks"
    out_dir.mkdir(exist_ok=True)
    slug = re.sub(r"[^A-Za-z0-9]+", "_", result["cpu"]).strip("_")[:40]
    (out_dir / f"{a.device.replace('.', '_')}_{slug}.json").write_text(json.dumps(result, indent=2))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
