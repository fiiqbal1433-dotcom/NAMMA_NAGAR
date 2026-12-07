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

## Phase 3: Production (Gated)
- [ ] Blocked pending Intel Game for Good 2026 Ryzen-based development eligibility confirmation and target Intel PC validation
