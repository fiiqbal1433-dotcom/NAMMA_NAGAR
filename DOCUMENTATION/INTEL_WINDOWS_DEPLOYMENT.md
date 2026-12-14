# Intel-Powered Windows PC Deployment Guide (OpenVINO + Godot)

> **Current validation status:** The installed V2 Windows game passed its automated chapter and retry tests on Intel Core i5-10210U on December 15, 2026. Historical tests are separately identified below.

## Final Intel validation — December 15, 2026

The team successfully installed the standalone V2 game on the Intel laptop. The installed executable completed the automated Balanced-plan chapter and second-storm retry with exit code 0. OpenVINO CPU inference measured 0.2107 ms, synthetic held-out prediction MAE was 0.865 cm, and simulated mean peak flood depth decreased from 108.42 cm to 25.94 cm (76.07%). A separate Intel UHD startup test verified automatic Low graphics selection.

These results supersede earlier measurements for the current release. The final chapter test was headless; manual visual validation and Intel GPU/NPU inference benchmarks remain separate checks. This is an educational simulation, not a validated real-world flood forecast.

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

