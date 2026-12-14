# NAMMA NAGAR — Studio Readiness Report

- **Project:** NAMMA NAGAR
- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Workspace:** `C:\NAMMA_NAGAR`
- **Private Repository:** `https://github.com/fiiqbal1433-dotcom/NAMMA_NAGAR`
- **Overall Status:** **WINDOWS V2 RELEASE PREPARED — INTEL CPU VALIDATION COMPLETED; ELIGIBILITY CLARIFICATION PENDING**

---

## Final Intel validation — December 15, 2026

The Windows V2 release was built on an Intel Core i5-10210U laptop with Intel UHD Graphics. The team reported successful installation via the standalone setup wizard. The installed executable passed the automated Balanced-plan chapter and second-storm retry with exit code 0. OpenVINO CPU inference measured 0.2107 ms; synthetic held-out prediction MAE was 0.865 cm; simulated mean peak flood depth decreased from 108.42 cm to 25.94 cm (76.07%). A separate Intel UHD startup test verified automatic Low graphics selection.

The final test was headless. Rendered gameplay, additional GPU configurations, clean-machine installation and Intel GPU/NPU inference remain separate validation tasks. These machine-specific simulation results are not real-world flood forecasts. See [README.md](README.md) for the current release results.

Earlier Phase 1–2 development and tests on AMD hardware remain historical records. Eligibility under the competition's Intel-only rule requires organizer clarification.

## 1. Historical Phase 2 Studio Technology Stack

| Component | Role | Historical Phase 2 State |
| --- | --- | --- |
| **ChatGPT** | Lead programmer, architect, creative designer, AI engineer | Connected via GitHub issues/PRs/commits + `IMPORTS/chatgpt/` + `ART/scripts/` |
| **Antigravity** | Local execution & automation agent | Active; orchestrates Tripo, Blender, Godot, OpenVINO, Git, and GitHub bridge |
| **Tripo AI** | Complex 3D asset generation | **Connected & verified** via OAuth (`39` MCP tools live; `0` credits spent) |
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

## 3. Historical Phase 2 administration (not needed to play V2)

1. **Optionally enable** the **`NAMMA NAGAR GitHub Bridge`** scheduled automation in the **Automations** dashboard (`sidecar://dashboard`) for unattended 15-minute GitHub polling.
2. **Intel runtime validation:** completed to the extent described above. Organizer clarification of earlier Ryzen-based development remains outstanding ([DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md](DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md)).
