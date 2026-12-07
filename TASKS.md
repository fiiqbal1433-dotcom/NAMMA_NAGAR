# TASKS.md — NAMMA NAGAR Studio Task Board

## Phase 1: Environment Setup & Verification
- [x] Inspect system hardware and installed software
- [x] Install missing tools (VS Code, Blender 4.5.10 LTS, Godot 4.7.2 + templates, GitHub Desktop, Claude Code, uv)
- [x] Create `C:\NAMMA_NAGAR\.venv` and install AI dependencies
- [x] Generate `SETUP_REPORT.md`

## Phase 2: Studio Integration & Tool Connections
- [x] Create shared studio folders (`GAME`, `AI`, `ART`, `ASSETS`, `DOCUMENTATION`, `AUTOMATION`, `IMPORTS`, `TESTS`, `BUILDS`)
- [x] Initialize local Git repository with `.gitignore` excluding secrets, `.venv`, logs, and builds
- [x] Connect approved private GitHub repository (`fiiqbal1433-dotcom/NAMMA_NAGAR`) and verify push/pull
- [x] Establish ChatGPT-to-Blender-to-Godot procedural 3D modelling pipeline (geometry, PBR, textures, lighting, render, GLB, Godot import)
- [x] Maintain ChatGPT ZIP/code security-scanned import workflow (`AUTOMATION/import_chatgpt_package.ps1`)
- [x] Keep Meshy endpoint & asset ingestion pipeline ready as optional fallback (auth/credits skipped per approval policy)
- [x] Verify OpenVINO `CPU` ONNX baseline inference & latency (`AUTOMATION/ai_inference_test.py`)
- [~] Claude Code & Higgsfield — **Skipped for now**
- [x] Generate `INTEGRATION_REPORT.md`, `CONNECTION_REPORT.md`, and `STUDIO_READY_REPORT.md`

## Phase 3: Production (Gated)
- [ ] Blocked pending Intel Game for Good 2026 Ryzen-based development eligibility confirmation and target Intel PC validation
