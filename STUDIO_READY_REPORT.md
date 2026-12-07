# NAMMA NAGAR — Studio Readiness Report

- **Project:** NAMMA NAGAR
- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Workspace:** `C:\NAMMA_NAGAR`
- **Private Repository:** `https://github.com/fiiqbal1433-dotcom/NAMMA_NAGAR`
- **Overall Status:** **PHASE 2 COMPLETE — READY FOR PHASE 3 UPON ELIGIBILITY CONFIRMATION**

---

## 1. Studio Role Architecture

| Component / Role | Assigned Responsibility |
| --- | --- |
| **ChatGPT** | Lead programmer, game architect, AI engineer, procedural 3D modelling scripts, and quality reviewer |
| **Antigravity** | Local execution, software access, asset integration, automation, testing, and debugging |
| **Blender (`4.5.10 LTS`)** | Procedural 3D geometry, buildings, vehicles, roads, PBR materials, textures, rendering, and GLB export |
| **Godot (`4.7.2.stable`)** | Actual playable 3D game engine and Windows executable builds |
| **OpenVINO (`2026.5.0`)** | Local gameplay AI (`CPU` baseline verified; Intel PC deployment guide ready) |
| **GitHub** | Private source code repository (`fiiqbal1433-dotcom/NAMMA_NAGAR`) and version control |
| **Meshy** | Optional fallback for complex assets (`meshy_ingest_and_prepare.py` verified; auth/credits skipped) |
| **Claude Code / Higgsfield** | Skipped for now |

---

## 2. Verified Capabilities & Reusable Automation (`AUTOMATION/`)

| Workflow | Script | Verified Capability |
| --- | --- | --- |
| **ChatGPT Code/ZIP Import** | `import_chatgpt_package.ps1` | Security-scans ZIPs (blocks `.env`, keys, traversal), stages to `IMPORTS/chatgpt/staging/`, applies to allowed folders, runs `pytest` |
| **ChatGPT Blender Execution** | `run_chatgpt_blender_script.ps1` | Runs ChatGPT Python scripts in headless Blender `4.5.10 LTS`, verifies `.glb` binary structure, optionally renders PNG preview |
| **Procedural Blender Scene + GLB** | `blender_generate.py`, `blender_export_glb.py` | Generates `.blend`, exports `.glb`, validates glTF 2.0 header/JSON chunks |
| **Optional Meshy Asset Prep** | `meshy_connect_check.py`, `meshy_ingest_and_prepare.py` | Checks Meshy reachability/balance (0 credits), normalizes scale/origin to meters/`+Y` up, exports Godot `.glb` |
| **Godot Asset Import & Validation** | `godot_import_and_validate.ps1` | Copies `.glb`, runs `godot --headless --import`, validates `SceneTree` mesh & light instantiation |
| **Godot Windows Builds** | `godot_build_windows.ps1` | Exports Windows Desktop x64 `.exe` using `4.7.2.stable` templates |
| **OpenVINO CPU Inference** | `ai_inference_test.py` | Validates `.onnx` via `onnx.checker` and benchmarks `CPU` inference (`0.034–0.062 ms` mean) |
| **Git Checkpoints & Master Runner** | `git_checkpoint.ps1`, `run_studio_pipeline.ps1` | Lock-protected checkpoints (`AUTOMATION/locks/`) and end-to-end connected execution |

---

## 3. How to Integrate Future ChatGPT Code & Assets

1. **Code / GDScript / AI Modules (`.zip` or source files):**
   - Place ChatGPT output in `C:\NAMMA_NAGAR\IMPORTS\chatgpt\inbox\`.
   - Run `AUTOMATION\import_chatgpt_package.ps1` to scan and stage, inspect `IMPORT_MANIFEST.json`, then run with `-ApplyToWorkspace -RunTests`.
2. **Procedural 3D Models (`.py` Blender scripts):**
   - Place ChatGPT Blender script in `C:\NAMMA_NAGAR\ART\scripts\<asset>.py` (use `SUN`/`POINT`/`SPOT` lights for glTF export; avoid `AREA` lights if lighting is exported to Godot).
   - Run `AUTOMATION\run_chatgpt_blender_script.ps1` to generate `ART\<asset>.blend`, `ASSETS\<asset>.glb`, and an optional preview PNG.
   - Run `AUTOMATION\godot_import_and_validate.ps1` to import into `GAME/` and verify rendering/nodes.
3. **Version Control:**
   - Run `AUTOMATION\git_checkpoint.ps1 -Message "..."` and `git push origin main` to sync safely with `fiiqbal1433-dotcom/NAMMA_NAGAR`.

---

## 4. Hardware, Compliance & Pending Gates

- **Current Laptop (Unspoofed):** AMD Ryzen 7 7445HS (6C/12T), NVIDIA GeForce RTX 4050 Laptop GPU (`6141 MiB`), AMD Radeon 740M (`gfx1103`), 16 GB DDR5, Windows 11 Home Single Language (`10.0.26300`).
- **Pending Gates Before Phase 3 Production:**
  1. Confirm **Intel Game for Good 2026** eligibility for Ryzen-based development.
  2. Validate OpenVINO inference (`CPU` / Intel `GPU` / `NPU`) and exported Windows builds on an **actual Intel-powered Windows PC** (see [DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md](DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md)).
- **Game Production Status:** **Not started** (Phase 2 integration stage complete).
