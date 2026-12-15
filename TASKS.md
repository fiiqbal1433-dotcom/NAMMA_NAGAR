# TASKS.md — NAMMA NAGAR Studio Task Board

> **Current release validation (December 15, 2026):** Windows Chapter 1 V2 was built on an Intel Core i5-10210U / Intel UHD laptop. The team reported successful installation, and the installed executable passed the automated headless Balanced-plan chapter and second-storm retry (exit code 0). OpenVINO CPU inference: 0.2107 ms; synthetic held-out MAE: 0.865 cm; simulated peak-depth reduction: 76.07% (108.42 cm to 25.94 cm). Intel UHD automatic Low graphics startup was separately verified. Rendered playtesting, other plans on the installed build, clean-machine installation and GPU/NPU inference require separate validation. Earlier non-Intel development is historical; competition eligibility remains subject to organizer confirmation. See [README.md](README.md).

## Current V2 submission status
- [x] Intel Windows export and CPU inference verification
- [x] V2 Intel UHD graphics startup and AI startup
- [x] Standalone installer created; operation reported by team
- [x] Source and LFS assets pushed to GitHub
- [x] Installed V2 automated headless Balanced-plan chapter and retry (exit code 0)
- [ ] Run current-source Intel verification using `AUTOMATION/verify_intel_release.ps1`; confirm fresh evidence and source/package consistency
- [ ] Additional installed-build plan coverage and rendered gameplay checks
- [ ] Gameplay demonstration video
- [ ] Upload installer and submission ZIP to v2.0.0 release; confirm judge download access
- [ ] Organizer clarification of earlier AMD development

## Phase 1: Environment Setup & Verification
- [x] Inspect system hardware and installed software
- [x] Install missing tools (VS Code, Blender 4.5.10 LTS, Godot 4.7.2 + templates, GitHub Desktop, Claude Code, uv)
- [x] Create `C:\NAMMA_NAGAR\.venv` and install AI dependencies
- [x] Generate `SETUP_REPORT.md`

## Phase 2: Studio Integration, Tripo & Automated Bridge
- [x] Create shared studio folders (`GAME`, `AI`, `ART`, `ASSETS`, `DOCUMENTATION`, `AUTOMATION`, `IMPORTS`, `TESTS`, `BUILDS`)
- [x] Connect private GitHub repository (`fiiqbal1433-dotcom/NAMMA_NAGAR`) and verify push/pull
- [x] Install VS Code extensions (`ms-python.python`, `ms-python.vscode-pylance`, `geequlim.godot-tools`) and `.vscode/` settings
- [x] Establish ChatGPT-to-Blender-to-Godot procedural modelling & ZIP import pipelines
- [x] Install official Tripo Studio MCP plugin (`Tripo-Developer/Tripo-Studio-MCP`) & configure `https://msapi.tripo3d.ai/mcp` in `mcp_config.json` (with backup)
- [x] Complete Tripo Studio MCP browser OAuth sign-in & non-billable tool discovery (39 tools live; `tripo_list_model_assets` & `tripo_list_model_tasks` verified, 0 credits spent)
- [x] Build & verify safeguarded ChatGPT ↔ GitHub ↔ Antigravity communication bridge (`AUTOMATION/github_bridge.py` + native Scheduled Automation created disabled by default)
- [x] Verify OpenVINO `CPU` ONNX baseline inference & latency (`AUTOMATION/ai_inference_test.py`)
- [~] Claude Code & Higgsfield — **Skipped for now**
- [x] Update `CONNECTION_REPORT.md`, `STUDIO_READY_REPORT.md`, and report results on GitHub Issue #1

## Historical Phase 3 plan: Production — "Monsoon Week" (see `DOCUMENTATION/GAME_DESIGN.md`)
Original plan dated 2026-12-07: Rule (d) requires Intel-powered Windows development, testing and demonstration. The actual final validation laptop was Intel Core i5-10210U; the earlier AMD development remains subject to organizer clarification.
Deadline: **15 Dec 2026, 12:00 PM**. Phase 2 bridge / Tripo / Antigravity permission work is parked.

- [ ] 7–8 Dec: Intel PC setup (Git, Godot 4.7.2, Python 3.12 + OpenVINO, Claude Code, clone repo); synthetic data; train model; ONNX → OpenVINO IR (FP16 + INT8)
- [ ] 9–10 Dec: Godot core — isometric 32×32 ward grid, water sim, risk heatmap, 6 interventions + budget
- [ ] 11 Dec: Citizen routing using predicted risk; 7-day story beats; character dialogue
- [ ] 12 Dec: Art pass — CC0 assets, lighting, rain, water shader, UI
- [ ] 13 Dec: `AI/flood_service.py` (FastAPI) ↔ Godot; CPU/GPU/NPU benchmark panel + cached fallback
- [ ] 14 Dec: Polish, playtest, Windows build on Intel PC
- [ ] 15 Dec AM: Demo video, pitch deck, submit before 12:00
