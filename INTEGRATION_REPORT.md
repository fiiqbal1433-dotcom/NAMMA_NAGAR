# NAMMA NAGAR — Historical Phase 2 Studio Integration Report

> **Current release validation (December 15, 2026):** Windows Chapter 1 V2 was built on an Intel Core i5-10210U / Intel UHD laptop. The team reported successful installation, and the installed executable passed the automated headless Balanced-plan chapter and second-storm retry (exit code 0). OpenVINO CPU inference: 0.2107 ms; synthetic held-out MAE: 0.865 cm; simulated peak-depth reduction: 76.07% (108.42 cm to 25.94 cm). Intel UHD automatic Low graphics startup was separately verified. Rendered playtesting, other plans on the installed build, clean-machine installation and GPU/NPU inference require separate validation. Earlier non-Intel development is historical; competition eligibility remains subject to organizer confirmation. See [README.md](README.md).

- **Project:** NAMMA NAGAR
- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Phase:** Phase 2 — Autonomous Studio Integration
- **Date:** 2026-12-07
- **Workspace:** `C:\NAMMA_NAGAR`
- **Development Hardware:** AMD Ryzen 7 7445HS (6C/12T), NVIDIA GeForce RTX 4050 Laptop GPU (`6141 MiB`), AMD Radeon 740M (`gfx1103`), 16 GB DDR5, Windows 11 Home Single Language (`10.0.26300`)
- **Historical Phase 2 eligibility note (December 7):** Ryzen-based development permission was pending; the phase was described as environment integration and disposable tests. At that time, full game production had not started.

---

## 1. Shared Studio Workspace & Version Control

- **Folders Created:** `GAME`, `AI`, `ART`, `ASSETS`, `DOCUMENTATION`, `AUTOMATION` (`logs/`, `locks/`), `TESTS` (`tmp/`), `BUILDS`
- **Root Documentation:** `README.md`, `AGENTS.md`, `CLAUDE.md`, `TASKS.md`, `INTEGRATION_REPORT.md`
- **Git Repository:** Initialized `main` branch in `C:\NAMMA_NAGAR\.git`.
- **Exclusions Verified (`.gitignore`):** `.venv/`, `.env*`, `*secret*`, `*credential*`, `.claude/settings.local.json`, `__pycache__/`, `.pytest_cache/`, `**/.godot/`, `*.blend1`/`*.blend2`, `BUILDS/*`, `AUTOMATION/logs/*`, `AUTOMATION/locks/*`, `TESTS/tmp/*`.
- **Git Note:** Global Git config includes `filter.lfs.required=true` even though standalone `git-lfs` is not on `PATH` (GitHub Desktop bundles `git-lfs.exe` internally). Avoid adding LFS filters to `.gitattributes` unless `git-lfs` is placed on `PATH`.

---

## 2. Claude Code Connection & Multi-Agent Protocol

- **CLI Version:** `2.1.334 (Claude Code)` (`C:\Users\admin\.local\bin\claude.exe`)
- **Workspace Configuration:** Created `CLAUDE.md` and `.claude/settings.json` (denying reads/edits on `.env*`, `*secret*`, `*credential*`, `.venv/**`, `BUILDS/**`; no unofficial MCP servers configured).
- **Agent Division & Conflict Prevention:**
  - **Antigravity:** Primary orchestration and execution agent (`AUTOMATION/`, Blender/Godot CLI runs, OpenVINO benchmarking, Git checkpoints, reports).
  - **Claude Code:** Programming specialist (`GAME/`, `AI/`, `TESTS/`).
  - **Simultaneous Edit Prevention:** Documented in `AGENTS.md` and `CLAUDE.md` using single-writer task ownership in `TASKS.md` and active `.lock` files in `AUTOMATION/locks/` enforced by `AUTOMATION/logger.ps1` and `AUTOMATION/git_checkpoint.ps1`.
- **Authentication & Live Test Status (`BLOCKED — Manual Auth Required`):**
  - `claude auth status` reported `"loggedIn": false, "authMethod": "none"`.
  - `claude -p "Reply with READY" --output-format text` returned exit code `1`: `Not logged in · Please run /login`.
  - **Impact:** Live Claude Code read/create/validate execution could not run yet without an authenticated session.

---

## 3. Blender Integration (4.5.10 LTS)

- **Blender MCP Evaluation (`ahujasid/mcp-for-blender`, formerly `blender-mcp`):**
  - *Architecture & Compatibility:* Uses a Blender addon running a local TCP socket (`9876` / `9001`) plus arbitrary Python execution (`execute_blender_code`). Community reports show occasional API shifts in Blender 4.4/4.5 (`fcurves` / slotted actions) and Windows socket `WinError 10054` issues on default port `9876`.
  - *Security Review:* Exposes unauthenticated arbitrary local Python code execution inside Blender.
  - *Decision:* **Not installed** (third-party MCP approval required; reliable background Python CLI chosen as primary integration).
- **Automated Background Python & GLB Pipeline:**
  - `AUTOMATION/blender_generate.py` created a disposable 3D scene (`test_scene.blend`: `7` objects including ground, kiosk pedestal, beacon pillar, AI node orb, `3` PBR `Principled BSDF` materials, `2` lights [`SUN` + `POINT`], `1` camera).
  - `AUTOMATION/blender_export_glb.py` exported `test_scene.glb` (`63,488` bytes) and validated binary glTF 2.0 header/chunks (`meshes: 4`, `materials: 3`, `nodes: 7`, `cameras: 1`, `extensions_used: ["KHR_materials_emissive_strength", "KHR_lights_punctual"]`).

---

## 4. Godot Integration (4.7.2.stable)

- **Godot MCP Evaluation (`Coding-Solo/godot-mcp` & forks):**
  - *Architecture:* External Node.js/CLI wrapper dispatching JSON commands to a GDScript helper, or in-editor WebSocket plugins.
  - *Decision:* **Not installed** — direct Godot `4.7.2.stable` CLI automation (`--headless --import`, `--script`, `--export-release`) is faster, deterministic, version-exact, and avoids third-party npm supply-chain risk.
- **Disposable Asset Import, Render, Scene & Export Verification:**
  - `AUTOMATION/godot_import_and_validate.ps1` copied `test_scene.glb` into `TESTS/tmp/pipeline_disposable/godot_project/assets/test_scene.glb`, ran `godot --headless --import` (exit `0`), and verified `SceneTree` instantiation via GDScript (`GODOT_SCENE_VALIDATED: scene=res://main.tscn meshes=4 lights=2`, exit `0`).
  - `AUTOMATION/godot_build_windows.ps1` exported `NammaNagarIntegrationTest.exe` (`109,127,680` bytes, exit `0`) using `%APPDATA%\Godot\export_templates\4.7.2.stable`.
  - Exported `.exe` smoke run (`--headless --quit`) exited `0`.
  - Renderer verification (`godot --quit-after 3`) initialized `Vulkan 1.4.357 - Forward+ - Using Device #0: NVIDIA - NVIDIA GeForce RTX 4050 Laptop GPU` and exited `0`.

---

## 5. Meshy Integration Research & Pipeline

- **Official Meshy MCP (`meshy-dev/meshy-mcp-server`, MIT License):**
  - *Connection Options:* Hosted Streamable HTTP (`https://mcp.meshy.ai/mcp`) using OAuth browser sign-in, or local server using `MESHY_API_KEY`.
  - *Cost & Licensing:* Generation/rigging/texturing actions consume Meshy platform credits billed to the user's Meshy account; includes a `get_balance` tool.
  - *Current Access:* `MESHY_API_KEY` is not set; no MCP server installed, no subscription purchased, and no paid credits spent.
- **Established Pipeline:** Documented in `DOCUMENTATION/MESHY_TO_GODOT_PIPELINE.md` (`Meshy export -> ART/meshy_raw/ -> Blender 4.5.10 LTS cleanup & scale -> ASSETS/*.glb -> Godot import -> BUILDS/*.exe`).

---

## 6. Intel OpenVINO Verification & Investigation

- **Installed Runtime & Plugins (`openvino==2026.5.0`):**
  - `openvino_intel_cpu_plugin.dll` (`CPU`)
  - `openvino_intel_gpu_plugin.dll` (`GPU`)
  - `openvino_intel_npu_plugin.dll` (`NPU` — inactive on this AMD laptop)
  - `openvino_auto_plugin.dll`, `openvino_auto_batch_plugin.dll`, `openvino_hetero_plugin.dll`
- **Root Cause of Unexpected NVIDIA & AMD GPU Detection:**
  - Enumerating Windows `OpenCL.dll` platforms confirmed two Khronos OpenCL ICDs:
    - Platform 0: `NVIDIA CUDA` (`OpenCL 3.0 CUDA 13.5.49`) -> OpenVINO `GPU.0` (`NVIDIA GeForce RTX 4050 Laptop GPU`)
    - Platform 1: `AMD Accelerated Parallel Processing` (`OpenCL 2.1 AMD-APP (3661.0)`) -> OpenVINO `GPU.1` (`gfx1103`)
  - `openvino_intel_gpu_plugin.dll` enumerates all OpenCL GPU devices via `OpenCL.dll`, even on non-Intel GPUs.
- **Multi-GPU Teardown Crash (`0xC0000409` / `-1073740791`):**
  - Compiling models for **both** `GPU.0` (NVIDIA OpenCL) and `GPU.1` (AMD OpenCL) inside one Python process triggers a teardown crash at exit when unloading both non-Intel OpenCL ICDs. Running on `CPU` (or a single isolated device) exits cleanly with code `0`.
- **ONNX Model Validation & CPU Baseline Benchmark:**
  - Exported `scikit-learn` `MLPRegressor` to `TESTS/tmp/test_nav_mlp.onnx` (`1,895` bytes, opset `17`, passed `onnx.checker.check_model`).
  - Verified output parity against `scikit-learn` (`max abs diff = 0.00017411`).
  - **200-run CPU Latency (`AMD Ryzen 7 7445HS`, batch=1):** `mean = 0.0344 ms`, `median = 0.0275 ms`, `p95 = 0.0561 ms`, `min = 0.0252 ms`, `max = 0.1237 ms` (exit `0`).
  - **Pipeline 100-run CPU check (`ai_inference_test.py`):** `mean = 0.0416 ms`, `median = 0.0327 ms` (exit `0`).
- **Intel Target Deployment Guide:** Written to `DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md`. At the time of this Phase 2 report, no Intel hardware validation had been performed. See the current release validation note above for subsequent Intel results.

---

## 7. Reusable Automation Scripts & Connected Workflow

Created in `C:\NAMMA_NAGAR\AUTOMATION\` and documented in `DOCUMENTATION/WORKFLOW.md`:
- `logger.ps1` (structured logging + edit locks)
- `blender_generate.py` (Blender model/scene generation)
- `blender_export_glb.py` (GLB export + binary glTF 2.0 validation)
- `godot_import_and_validate.ps1` (Godot asset import + `SceneTree` validation)
- `godot_build_windows.ps1` (Godot Windows `.exe` export)
- `ai_inference_test.py` (ONNX check + OpenVINO CPU latency test)
- `git_checkpoint.ps1` (lock-checked Git commit checkpoint)
- `run_studio_pipeline.ps1` (connected master workflow; verified end-to-end with `-DisposableTest`, exit `0`)

---

## 8. Test Summary & Remaining Manual Actions

| Check | Result | Notes |
| --- | --- | --- |
| Workspace, docs, `.gitignore`, Git init | **PASS** | Verified via `git status` & `pytest` |
| Blender `4.5.10 LTS` generate + GLB export/verify | **PASS** | `63,488`-byte GLB, 4 meshes, 3 materials, 2 lights |
| Godot `4.7.2` import, `SceneTree`, Vulkan render, EXE build | **PASS** | `109,127,680`-byte EXE, Vulkan `1.4.357` Forward+ |
| OpenVINO `CPU` ONNX validation & latency test | **PASS** | `mean 0.0344–0.0416 ms`, exit `0` |
| End-to-end connected pipeline (`run_studio_pipeline.ps1`) | **PASS** | All 6 stages + lock acquisition/release exited `0` |
| Studio `pytest` integration suite | **PASS** | `TESTS/test_studio_integration.py` |
| Claude Code live read/create/validate test | **BLOCKED** | Requires user sign-in (`claude auth login`) |
| Third-party MCP installs (Blender / Godot / Meshy) | **DEFERRED** | Requires explicit user approval & Meshy auth |
| Intel PC hardware validation | **Pending at Phase 2; subsequently tested** | See current Intel release validation above |

### Historical Phase 2 action checklist (not player installation requirements)
1. **Authenticate Claude Code:** Run `claude auth login` in a terminal to complete Anthropic authentication, then re-run the Phase 2 Claude Code read/create/validate check.
2. **Approve Optional MCP Servers (Optional):** Confirm if you want third-party `mcp-for-blender` installed (knowing it allows local arbitrary Python execution in Blender) or prefer keeping the verified headless Python CLI pipeline.
3. **Authenticate Meshy (When Ready for 3D AI Assets):** Sign in at `meshy.ai` (and optionally add hosted MCP `https://mcp.meshy.ai/mcp` or `MESHY_API_KEY` after reviewing credit balance).
4. **Final Intel verification:** Subsequent Intel export and CPU tests are summarized at the top of this report. The installed V2 automated Balanced-plan chapter and retry passed; broader validation and organizer eligibility clarification remain outstanding.
