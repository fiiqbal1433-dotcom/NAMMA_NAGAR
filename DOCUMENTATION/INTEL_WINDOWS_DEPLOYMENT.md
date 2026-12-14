# Intel-Powered Windows PC Deployment Guide (OpenVINO + Godot)

> **Current validation status:** Intel Windows export, CPU inference and V2 graphics startup verified; installer operation reported by the team. Earlier Phase 1–2 tests below were performed on AMD/NVIDIA hardware and are not Intel validation results.

## Final Intel validation — December 2026

The final Windows release was built on an Intel Core i5-10210U laptop with Intel UHD Graphics. The preceding exported build passed the automated Balanced-plan chapter and retry with OpenVINO CPU inference (0.0827 ms measured latency). The standalone Intel benchmark recorded 0.0773 ms mean inference latency and 0.865 cm MAE on synthetic holdout data; see `evidence/Intel_AI_Benchmark.json`. The V2 automatic graphics launch selected Low on Intel UHD and the AI service came online. The team subsequently reported that the standalone V2 installer worked on the Intel laptop. A complete installed-V2 regression and Intel GPU/NPU inference benchmarks have not been independently verified. These are simulation and machine-specific results, not real-world flood predictions.

Earlier Phase 1–2 development and tests on AMD hardware remain historical records. Eligibility under the competition's Intel-only rule requires organizer clarification.

## 1. Why Non-Intel GPUs Appeared During Development

During Phase 1–2 testing on the AMD/NVIDIA laptop, `openvino.Core().available_devices` reported:
- `CPU` (`AMD Ryzen 7 7445HS`) — `openvino_intel_cpu_plugin.dll`
- `GPU.0` (`NVIDIA GeForce RTX 4050 Laptop GPU`) — `openvino_intel_gpu_plugin.dll` via Khronos OpenCL ICD (`NVIDIA CUDA`, OpenCL 3.0)
- `GPU.1` (`gfx1103` AMD Radeon 740M) — `openvino_intel_gpu_plugin.dll` via Khronos OpenCL ICD (`AMD Accelerated Parallel Processing`, OpenCL 2.1)

Because `openvino_intel_gpu_plugin.dll` discovers Windows GPUs through `OpenCL.dll`, it enumerated both non-Intel OpenCL platforms. Compiling models on **both** vendor OpenCL platforms inside the same Python process caused a teardown crash (`0xC0000409` / `-1073740791`). Consequently:
- **Development baseline:** Always pin inference to `"CPU"` (`core.compile_model(model, "CPU")`).
- **Never** enumerate and compile across multiple vendor OpenCL GPUs in one process.

## 2. Reproducible Setup on Target Intel Windows 11 PC

1. **Install Prerequisites on Target Intel PC:**
   - Windows 11 64-bit with latest **Intel Graphics Driver** (for Intel Arc / Intel Iris Xe / Core Ultra iGPU) and **Intel NPU Driver** (if equipped with Intel Core Ultra NPU).
   - Python `3.12.x` (64-bit) and `uv` (or `pip`).
   - Godot `4.7.2.stable` runtime / exported Windows `.exe` from `BUILDS/`.
2. **Recreate Python Environment:**
   ```powershell
   uv venv C:\NAMMA_NAGAR\.venv --python 3.12 --seed
   uv pip install --python C:\NAMMA_NAGAR\.venv\Scripts\python.exe openvino==2026.5.0 numpy==2.5.5 pandas==3.1.2 scikit-learn==1.9.1 fastapi==0.165.2 uvicorn==0.55.0 onnx==1.23.2 skl2onnx==1.20.0 pytest==9.2.0 httpx==0.29.0 joblib==1.6.0
   ```
3. **Export Models Using OpenVINO-Compatible Operators:**
   - Keep models in standard ONNX tensor ops (`ai.onnx` opset >= 13 / 17) or OpenVINO IR (`.xml` + `.bin`).
   - Avoid `ai.onnx.ml.LinearClassifier` / `ZipMap` outputs from `skl2onnx` classical classifiers, which OpenVINO `2026.5.0` rejects.
4. **Verify Target Intel Devices Before Submission:**
   ```powershell
   C:\NAMMA_NAGAR\.venv\Scripts\python.exe -c "import openvino as ov; c=ov.Core(); print([(d, c.get_property(d, 'FULL_DEVICE_NAME')) for d in c.available_devices])"
   ```
   - Test `CPU` baseline first via `AUTOMATION\ai_inference_test.py`.
   - Then benchmark `GPU` (Intel integrated/Arc) and `NPU` (if present) individually in separate processes and verify accuracy + latency + clean exit code `0`.
