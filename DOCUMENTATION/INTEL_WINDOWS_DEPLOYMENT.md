# Intel-Powered Windows PC Deployment Guide (OpenVINO + Godot)

> **Current validation status:** Intel Windows export, CPU inference and V2 graphics startup verified; installer operation reported by the team. Earlier Phase 1–2 tests below were performed on AMD/NVIDIA hardware and are not Intel validation results.

## Final Intel validation — December 2026

The final Windows release was built on an Intel Core i5-10210U laptop with Intel UHD Graphics. The preceding exported build passed the automated Balanced-plan chapter and retry with OpenVINO CPU inference (0.0827 ms measured latency). The standalone Intel benchmark recorded 0.0773 ms mean inference latency and 0.865 cm MAE on synthetic holdout data; see `evidence/Intel_AI_Benchmark.json`. The V2 automatic graphics launch selected Low on Intel UHD and the AI service came online. The team subsequently reported that the standalone V2 installer worked on the Intel laptop. A complete installed-V2 regression and Intel GPU/NPU inference benchmarks have not been independently verified. These are simulation and machine-specific results, not real-world flood predictions.

Earlier Phase 1–2 development and tests on AMD hardware remain historical records. Eligibility under the competition's Intel-only rule requires organizer clarification.

## Play the Windows release

The standalone installer includes the game, Python and OpenVINO runtime. Once release assets are published, obtain the installer or final submission ZIP from the repository Releases page. No separate Godot or Python installation is needed for playing. For manual installation, follow the Explain folder in the submission ZIP. Keep the GAME, AI and runtime directories together.

## Reproduce source-mode inference on Intel Windows

Install Godot 4.7.2, Python 3.12.10 x64, Git and Git LFS, and current drivers on an Intel-powered Windows PC. Run these commands from the cloned repository:

```powershell
git lfs install
git lfs pull
py -3.12 -m venv .venv
& .\.venv\Scripts\python.exe -m pip install -r requirements.txt
& .\.venv\Scripts\python.exe .\GAME_Chapter1_Story\tools\chapter_basin_ai.py --device CPU --output .\basin_test.json
```

Open GAME_Chapter1_Story/project.godot in Godot and allow asset import. The current release entry scene is res://scenes/street.tscn. Keep the adjacent AI and .venv directories available in source mode.

Use standard ONNX tensor operators or OpenVINO IR. Verify CPU inference first; evaluate GPU and NPU independently on supported Intel hardware. Do not report unmeasured device performance.

## Historical Phase 1–2 hardware investigation (retained for provenance)

During Phase 1–2 testing on the AMD/NVIDIA laptop, `openvino.Core().available_devices` reported:
- `CPU` (`AMD Ryzen 7 7445HS`) — `openvino_intel_cpu_plugin.dll`
- `GPU.0` (`NVIDIA GeForce RTX 4050 Laptop GPU`) — `openvino_intel_gpu_plugin.dll` via Khronos OpenCL ICD (`NVIDIA CUDA`, OpenCL 3.0)
- `GPU.1` (`gfx1103` AMD Radeon 740M) — `openvino_intel_gpu_plugin.dll` via Khronos OpenCL ICD (`AMD Accelerated Parallel Processing`, OpenCL 2.1)

Because `openvino_intel_gpu_plugin.dll` discovers Windows GPUs through `OpenCL.dll`, it enumerated both non-Intel OpenCL platforms. Compiling models on **both** vendor OpenCL platforms inside the same Python process caused a teardown crash (`0xC0000409` / `-1073740791`). Consequently:
- **Development baseline:** Always pin inference to `"CPU"` (`core.compile_model(model, "CPU")`).
- **Never** enumerate and compile across multiple vendor OpenCL GPUs in one process.

