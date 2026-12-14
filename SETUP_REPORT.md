# NAMMA NAGAR — Historical Development Setup and Final Validation

- **Project:** NAMMA NAGAR
- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Setup Date:** 2026-12-07
- **Workspace:** `C:\NAMMA_NAGAR`
- **Virtual Environment:** `C:\NAMMA_NAGAR\.venv` (Python `3.12.10`)

---

## Final Intel validation — December 15, 2026

The Windows V2 release was built on an Intel Core i5-10210U laptop with Intel UHD Graphics. The team reported successful installation via the standalone setup wizard. The installed executable passed the automated Balanced-plan chapter and second-storm retry with exit code 0. OpenVINO CPU inference measured 0.2107 ms; synthetic held-out prediction MAE was 0.865 cm; simulated mean peak flood depth decreased from 108.42 cm to 25.94 cm (76.07%). A separate Intel UHD startup test verified automatic Low graphics selection.

The final test was headless. Rendered gameplay, additional GPU configurations, clean-machine installation and Intel GPU/NPU inference remain separate validation tasks. These machine-specific simulation results are not real-world flood forecasts. See [README.md](README.md) for the current release results.

Earlier Phase 1–2 development and tests on AMD hardware remain historical records. Eligibility under the competition's Intel-only rule requires organizer clarification.

---

## 1. Historical December 7 Development Laptop Specifications

| Component | Detected Hardware / Specification |
| --- | --- |
| **Operating System** | Microsoft Windows 11 Home Single Language (Build `10.0.26300`, 64-bit) |
| **Processor (CPU)** | AMD Ryzen 7 7445HS w/ Radeon 740M Graphics (6 cores, 12 logical processors, 3201 MHz max clock) |
| **Discrete GPU** | NVIDIA GeForce RTX 4050 Laptop GPU — 6141 MiB VRAM, Driver `621.24` (WDDM `32.0.16.2124`) |
| **Integrated GPU** | AMD Radeon 740M Graphics (`gfx1103`) — Driver `32.0.22042.8003` |
| **Memory (RAM)** | 16 GB DDR5 (`17,179,869,184` bytes, 5600 MT/s Hynix; `15,973,788 KB` / ~15.23 GB OS-visible) |
| **Storage (`C:`)** | 475.86 GB total, 106.51 GB free after setup (112.75 GB free prior to setup) |

> **Target Platform Compatibility Note:** At the time of the December 7 setup, development ran on an AMD Ryzen 7 + NVIDIA RTX 4050 laptop, while the competition target was an Intel-powered Windows PC. Keep AI models in standard ONNX / OpenVINO IR format and benchmark on the target Intel CPU/GPU/NPU hardware prior to submission.

---

## 2. Installed Applications and Versions

| Application | Status | Version | Install Location / Binary | Source |
| --- | --- | --- | --- | --- |
| **Git for Windows** | Pre-installed (`MinGit`) | `2.56.1.windows.1` | `C:\Users\admin\AppData\Local\Programs\MinGit\cmd\git.exe` | Existing local install |
| **Node.js LTS** | Pre-installed | `v20.18.3` (`npm 10.8.2`) | `C:\Users\admin\AppData\Local\Programs\nodejs\node.exe` | Existing local install |
| **Python 3.12 (64-bit)** | Pre-installed | `3.12.10` | `C:\Users\admin\AppData\Local\Programs\Python\Python312\python.exe` | Existing local install |
| **Visual Studio Code** | Installed | `1.149.0` (`fd90a6deb021003d28f232fd2199a70348aa3d28`) | `C:\Users\admin\AppData\Local\Programs\Microsoft VS Code\bin\code.cmd` | Official `winget` (`Microsoft.VisualStudioCode`, user scope) |
| **Blender stable LTS** | Installed | `4.5.10 LTS` (Python `3.11.11`) | `C:\Users\admin\AppData\Local\Programs\Blender\blender-4.5.10-windows-x64\blender.exe` | Official `download.blender.org` ZIP (SHA256 verified) |
| **Godot 4 Standard** | Installed | `4.7.2.stable.official.ed1daf0bf` | `C:\Users\admin\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe` (+ `godot.cmd`) | Official GitHub release ZIP (SHA256 verified) |
| **Godot Export Templates** | Installed | `4.7.2.stable` | `C:\Users\admin\AppData\Roaming\Godot\export_templates\4.7.2.stable` | Official GitHub release `.tpz` |
| **GitHub Desktop** | Installed | `3.7.2` | `C:\Users\admin\AppData\Local\GitHubDesktop\app-3.7.2\GitHubDesktop.exe` | Official `winget` (`GitHub.GitHubDesktop`) |
| **Claude Code** | Installed | `2.1.334 (Claude Code)` | `C:\Users\admin\.local\bin\claude.exe` | Official `downloads.claude.ai` binary (SHA256 verified) |
| **uv package manager** | Installed | `0.13.13` (`f213d1e48 2026-12-04`) | `C:\Users\admin\.local\bin\uv.exe` | Official GitHub release ZIP (SHA256 verified) |
| **OBS Studio** | Pre-installed | `33.0.1` | `C:\Program Files\obs-studio\bin\64bit\obs64.exe` | Existing `winget` install (`OBSProject.OBSStudio`) |

### User `PATH` Additions
Configured in the Windows User `PATH` environment variable:
- `C:\Users\admin\.local\bin` (`uv`, `uvx`, `claude`)
- `C:\Users\admin\AppData\Local\Programs\Blender\blender-4.5.10-windows-x64` (`blender`)
- `C:\Users\admin\AppData\Local\Programs\Godot` (`godot.cmd`, Godot executables)
- `C:\Users\admin\AppData\Local\Programs\Microsoft VS Code\bin` (`code`)
- `C:\Users\admin\AppData\Local\GitHubDesktop\bin` (added by GitHub Desktop installer)

Start Menu shortcuts were also created for **Blender 4.5 LTS** and **Godot 4.7.2**.

---

## 3. Python Dependencies (`C:\NAMMA_NAGAR\.venv`)

Virtual environment created with `uv venv` using Python `3.12.10`. Dependency check (`python -m pip check`) passed with **no broken requirements** (exit code `0`).

### Requested AI / Backend / Test Packages

| Package | Installed Version |
| --- | --- |
| `openvino` | `2026.5.0` |
| `numpy` | `2.5.5` |
| `pandas` | `3.1.2` |
| `scikit-learn` | `1.9.1` |
| `fastapi` | `0.165.2` |
| `uvicorn` | `0.55.0` |
| `onnx` | `1.23.2` |
| `skl2onnx` | `1.20.0` |
| `pytest` | `9.2.0` |
| `httpx` | `0.29.0` |
| `joblib` | `1.6.0` |

<details>
<summary>Full transitive package list (40 packages installed in .venv)</summary>

`annotated-doc==0.0.7`, `annotated-types==0.8.0`, `anyio==4.16.0`, `certifi==2026.11.20`, `click==8.5.1`, `cloudpickle==3.1.3`, `colorama==0.4.6`, `fastapi==0.165.2`, `h11==0.16.0`, `httpcore==1.0.9`, `httpx==0.29.0`, `idna==3.21`, `iniconfig==2.3.1`, `joblib==1.6.0`, `ml-dtypes==0.7.0`, `narwhals==2.30.0`, `numpy==2.5.5`, `onnx==1.23.2`, `openvino==2026.5.0`, `openvino-telemetry==2026.5.1`, `opentelemetry-api==1.46.1`, `packaging==26.4`, `pandas==3.1.2`, `pip==26.3`, `pluggy==1.7.0`, `protobuf==7.36.2`, `pydantic==2.14.4`, `pydantic-core==2.50.5`, `pygments==2.21.0`, `pytest==9.2.0`, `python-dateutil==4.0.0`, `scikit-learn==1.9.1`, `scipy==1.18.1`, `skl2onnx==1.20.0`, `starlette==1.10.0`, `threadpoolctl==3.8.0`, `typing-extensions==4.16.0`, `typing-inspection==0.4.5`, `tzdata==2026.6`, `uvicorn==0.55.0`.

</details>

---

## 4. Verification Tests

### Successful Verification Tests

1. **Application Version Checks:** Verified `git`, `node`, `npm`, `python`, `uv`, `claude`, `code`, `godot`, `blender`, `obs64.exe`, and `GitHubDesktop.exe` binaries and versions.
2. **Blender Python Execution:** `blender --background --python-expr "import sys, bpy; ..."` exited with code `0`, confirming embedded Python `3.11.11` and `bpy` `4.5.10 LTS`.
3. **Godot CLI Execution:** `godot --headless --version` exited with code `0`, returning `4.7.2.stable.official.ed1daf0bf`.
4. **Godot Windows Export Templates:** Verified 35 template files in `%APPDATA%\Godot\export_templates\4.7.2.stable` and ran a full headless `--export-release "Windows Desktop"` test project that produced a `109,127,680`-byte Windows `.exe` with exit code `0`.
5. **Claude Code Availability:** `claude --version` returned `2.1.334 (Claude Code)`.
6. **Python Package Imports & Dependency Check:** All 11 requested packages imported cleanly in `C:\NAMMA_NAGAR\.venv`, `pytest --version` returned `pytest 9.2.0`, and `python -m pip check` reported `No broken requirements found.`
7. **OpenVINO Device Discovery & Inference:**
   - Detected devices: `['CPU', 'GPU.0', 'GPU.1']`
     - `CPU`: `AMD Ryzen 7 7445HS w/ Radeon 740M Graphics`
     - `GPU.0`: `NVIDIA GeForce RTX 4050 Laptop GPU (dGPU)`
     - `GPU.1`: `gfx1103 (iGPU)`
   - Single-device OpenVINO inference (`ov.opset13` model) succeeded with exit code `0` on `CPU`, `GPU.0`, and `GPU.1`.
   - End-to-end `scikit-learn` (`MLPRegressor`) -> `skl2onnx` -> ONNX -> OpenVINO inference succeeded on `CPU`, `GPU.0`, and `GPU.1`.

### Failed or Caveated Checks

No core installation or tool verification failed. Three compatibility nuances were observed and should be kept in mind during development:

1. **OpenVINO `ai.onnx.ml` / `ZipMap` Operator Support:** Converting a `scikit-learn` `LogisticRegression` classifier with default `skl2onnx` options emits `ai.onnx.ml.LinearClassifier` and `ZipMap` (`output_probability`), which OpenVINO `2026.5.0`'s ONNX frontend rejects (`Unsupported value_info type: output_probability` / `No conversion rule found for operations: ai.onnx.ml.LinearClassifier`). Use standard tensor ONNX ops (e.g., neural networks / `MLPRegressor` / PyTorch ONNX exports) or OpenVINO IR when targeting OpenVINO.
2. **Multi-Vendor OpenCL Teardown in One Process:** Compiling models on both `GPU.0` (NVIDIA OpenCL) and `GPU.1` (AMD OpenCL) inside the **same** Python process produced exit code `-1073740791` (`0xC0000409`) during process teardown after inference completed. Running inference on a single selected device (`CPU`, `GPU.0`, or `GPU.1`) per process exited cleanly with code `0`.
3. **Git `MinGit` vs Full Git for Windows:** Pre-installed `MinGit` (`2.56.1.windows.1`) satisfies `git` CLI usage without duplicate installation, but does not include the standalone `git-lfs` CLI binary or Git Bash GUI (`GitHub Desktop` bundles Git/LFS internally).

---

## 5. Historical setup checklist (December 7; superseded for players)

1. **Open a fresh terminal session** so applications pick up the updated Windows User `PATH` (`uv`, `claude`, `blender`, `godot`, `code`).
2. **Sign in / Authenticate tools:**
   - Run `claude` in a terminal to sign in to Anthropic / Claude Code.
   - Launch **GitHub Desktop** to sign in to your GitHub account.
   - Launch **VS Code** and install preferred extensions (e.g., `godot-tools`, `Python`, `Pylance`).
3. **Optional Git Enhancements:** Configure `git config --global user.name` and `user.email`, and install `GitHub.GitLFS` (or full `Git.Git`) if you need `git lfs` from the command line for large 3D/ONNX assets.
4. **Target Hardware Validation:** Subsequently completed on Intel for the export, CPU inference and installed V2 automated Balanced-plan chapter and retry, as described above.

---

## 6. Historical setup readiness (December 7)

**READY** — All 11 required tools, Godot `4.7.2.stable` Windows export templates, the `C:\NAMMA_NAGAR` workspace, the Python `3.12.10` `.venv`, and all 11 AI/backend/testing packages (with zero dependency conflicts) are installed and verified.
