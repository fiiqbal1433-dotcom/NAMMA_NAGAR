# NAMMA NAGAR — Studio Readiness Report

- **Project:** NAMMA NAGAR
- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Workspace:** `C:\NAMMA_NAGAR`
- **Private Repository:** `https://github.com/fiiqbal1433-dotcom/NAMMA_NAGAR`
- **Overall Status:** **PHASE 2 INTEGRATED — AWAITING TRIPO OAUTH SIGN-IN, ELIGIBILITY CONFIRMATION & INTEL PC VALIDATION**

---

## 1. Official Studio Technology Stack

| Component | Role | Current State |
| --- | --- | --- |
| **ChatGPT** | Lead programmer, architect, creative designer, AI engineer | Connected via GitHub issues/PRs/commits + `IMPORTS/chatgpt/` + `ART/scripts/` |
| **Antigravity** | Local execution & automation agent | Active; orchestrates Blender, Godot, OpenVINO, Git, and GitHub bridge |
| **Tripo AI** | Complex 3D asset generation | Plugin + `https://msapi.tripo3d.ai/mcp` configured; awaiting user OAuth sign-in |
| **Blender (`4.5.10 LTS`)** | Procedural modelling & asset optimization | Verified headless `.blend`, PBR/UV texture, EEVEE Next render, and `.glb` export |
| **Mixamo** | Character animations | Integrated via Blender FBX/GLB cleanup -> Godot `ASSETS/` |
| **Godot (`4.7.2.stable`)** | Game engine | Verified headless import, `SceneTree` check, Vulkan `1.4.357`, Windows `.exe` export |
| **OpenVINO (`2026.5.0`)** | Local AI inference | Verified `CPU` ONNX baseline (`0.034–0.062 ms` mean) |
| **GitHub** | Source control & agent communication | Private repo live (`push`/`pull` verified) + safeguarded GitHub bridge verified |

---

## 2. Automated Studio Workflows (`AUTOMATION/`)

- `github_bridge.py` & `github_bridge_poll.ps1` — Polls owner-authored `ANTIGRAVITY_TASK:` directives on GitHub, runs allowlisted local checks/builds, prevents duplicates/loops (`bridge_state.json`), enforces `github_bridge.lock`, redacts secrets, and posts reports back to GitHub.
- `run_chatgpt_blender_script.ps1` — Runs ChatGPT procedural Blender Python scripts and verifies `.glb` outputs.
- `import_chatgpt_package.ps1` — Security-scans and stages ChatGPT `.zip` packages, applies to allowed folders, and runs `pytest`.
- `blender_generate.py` & `blender_export_glb.py` — Reusable Blender scene generation and binary glTF 2.0 validation.
- `godot_import_and_validate.ps1` & `godot_build_windows.ps1` — Automated Godot asset import, validation, and Windows x64 `.exe` export.
- `ai_inference_test.py` — ONNX validation and OpenVINO `CPU` latency benchmark.
- `git_checkpoint.ps1` & `run_studio_pipeline.ps1` — Lock-guarded Git commits and connected studio runner.

---

## 3. Remaining Nondelegable Steps Before Phase 3 Production

1. **Authorize Tripo MCP OAuth** in Antigravity (**Customizations → Installed → MCP Servers → `tripo` → Authenticate**), then let Antigravity verify non-billable Tripo tool discovery.
2. **Optionally enable** the **`NAMMA NAGAR GitHub Bridge`** scheduled automation in the **Automations** dashboard (`sidecar://dashboard`).
3. **Confirm Intel Game for Good 2026 eligibility** for Ryzen-based development and validate final runtime builds on an **actual Intel-powered Windows PC** ([DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md](DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md)).
