import ctypes
import statistics
import time
from pathlib import Path

import numpy as np
import onnx
import openvino as ov
from skl2onnx import convert_sklearn
from skl2onnx.common.data_types import FloatTensorType
from sklearn.neural_network import MLPRegressor


def probe_opencl():
    print("=== OpenCL ICD Platforms ===")
    try:
        ocl = ctypes.WinDLL("OpenCL.dll")
        num_platforms = ctypes.c_uint(0)
        ocl.clGetPlatformIDs(0, None, ctypes.byref(num_platforms))
        platforms = (ctypes.c_void_p * num_platforms.value)()
        ocl.clGetPlatformIDs(num_platforms, platforms, None)
        buf = ctypes.create_string_buffer(512)
        size = ctypes.c_size_t(0)
        # CL_PLATFORM_NAME=0x0902, CL_PLATFORM_VENDOR=0x0903, CL_PLATFORM_VERSION=0x0901
        for i, p in enumerate(platforms):
            info = {}
            for key, param in [("name", 0x0902), ("vendor", 0x0903), ("version", 0x0901)]:
                ocl.clGetPlatformInfo(p, param, 512, buf, ctypes.byref(size))
                info[key] = buf.value.decode("utf-8", errors="replace")
            print(f"Platform[{i}]: {info}")
    except Exception as exc:
        print(f"OpenCL probe failed: {type(exc).__name__}: {exc}")


def main():
    probe_opencl()

    out_dir = Path(r"C:\NAMMA_NAGAR\TESTS\tmp")
    out_dir.mkdir(parents=True, exist_ok=True)
    onnx_path = out_dir / "test_nav_mlp.onnx"

    rng = np.random.default_rng(42)
    X_train = rng.normal(size=(128, 6)).astype(np.float32)
    y_train = (X_train[:, 0] * 0.5 - X_train[:, 1] * 0.3 + 0.25).astype(np.float32)

    model = MLPRegressor(hidden_layer_sizes=(16, 8), max_iter=200, random_state=42)
    model.fit(X_train, y_train)

    onnx_model = convert_sklearn(
        model,
        initial_types=[("state_features", FloatTensorType([None, 6]))],
        target_opset=17,
    )
    onnx.checker.check_model(onnx_model)
    onnx_path.write_bytes(onnx_model.SerializeToString())
    print(f"Saved & validated ONNX model: {onnx_path} ({onnx_path.stat().st_size} bytes)")

    core = ov.Core()
    print("OpenVINO Runtime:", ov.__version__)
    print("Available devices:", core.available_devices)
    for d in core.available_devices:
        print(f"  {d}: {core.get_property(d, 'FULL_DEVICE_NAME')} | {core.get_versions(d)}")

    ov_model = core.read_model(str(onnx_path))
    compiled_cpu = core.compile_model(ov_model, "CPU")

    sample = np.array([[1.0, -0.5, 0.2, 0.0, 0.7, -0.3]], dtype=np.float32)
    expected = model.predict(sample)

    # Warm-up
    for _ in range(10):
        compiled_cpu({0: sample})

    latencies_ms = []
    out_val = None
    for _ in range(200):
        t0 = time.perf_counter_ns()
        res = compiled_cpu({0: sample})
        t1 = time.perf_counter_ns()
        latencies_ms.append((t1 - t0) / 1_000_000.0)
        out_val = next(iter(res.values()))

    lat_sorted = sorted(latencies_ms)
    p95 = lat_sorted[int(0.95 * len(lat_sorted)) - 1]
    print(f"sklearn prediction: {expected.tolist()}")
    print(f"OpenVINO CPU output: {out_val.tolist()}")
    print(f"Max abs diff: {float(np.max(np.abs(expected.reshape(-1) - out_val.reshape(-1)))):.8f}")
    print(
        "CPU Latency (200 runs, batch=1): "
        f"mean={statistics.mean(latencies_ms):.4f} ms, "
        f"median={statistics.median(latencies_ms):.4f} ms, "
        f"p95={p95:.4f} ms, "
        f"min={min(latencies_ms):.4f} ms, "
        f"max={max(latencies_ms):.4f} ms"
    )


if __name__ == "__main__":
    main()
