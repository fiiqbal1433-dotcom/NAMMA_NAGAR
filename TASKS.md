# TASKS.md — NAMMA NAGAR Studio Task Board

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

## Phase 3: Production — "Monsoon Week" (see `DOCUMENTATION/GAME_DESIGN.md`)
Eligibility resolved 2026-12-07: competition rule (d) says Ryzen is NOT permitted. All dev/test/demo moves to teammate's Intel Core Ultra PC.
Deadline: **15 Dec 2026, 12:00 PM**. Phase 2 bridge / Tripo / Antigravity permission work is parked.

- [ ] 7–8 Dec: Intel PC setup (Git, Godot 4.7.2, Python 3.12 + OpenVINO, Claude Code, clone repo); synthetic data; train model; ONNX → OpenVINO IR (FP16 + INT8)
- [ ] 9–10 Dec: Godot core — isometric 32×32 ward grid, water sim, risk heatmap, 6 interventions + budget
- [ ] 11 Dec: Citizen routing using predicted risk; 7-day story beats; character dialogue
- [ ] 12 Dec: Art pass — CC0 assets, lighting, rain, water shader, UI
- [ ] 13 Dec: `AI/flood_service.py` (FastAPI) ↔ Godot; CPU/GPU/NPU benchmark panel + cached fallback
- [ ] 14 Dec: Polish, playtest, Windows build on Intel PC
- [ ] 15 Dec AM: Demo video, pitch deck, submit before 12:00
