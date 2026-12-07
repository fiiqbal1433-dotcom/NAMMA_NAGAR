# TASKS.md — NAMMA NAGAR Studio Task Board

## Phase 1: Environment Setup & Verification
- [x] Inspect system hardware and installed software
- [x] Install missing tools (VS Code, Blender 4.5.10 LTS, Godot 4.7.2 + templates, GitHub Desktop, Claude Code, uv)
- [x] Create `C:\NAMMA_NAGAR\.venv` and install AI dependencies
- [x] Generate `SETUP_REPORT.md`

## Phase 2: Autonomous Studio Integration
- [x] Create shared studio folders (`GAME`, `AI`, `ART`, `ASSETS`, `DOCUMENTATION`, `AUTOMATION`, `TESTS`, `BUILDS`)
- [x] Create `README.md`, `AGENTS.md`, `CLAUDE.md`, `TASKS.md`, `.gitignore`, `.claude/settings.json`
- [x] Initialize Git repository with safe exclusions
- [ ] Verify Claude Code authentication & live file read/create/validate test (blocked: requires user `claude auth login`)
- [x] Evaluate Blender MCP (`mcp-for-blender`) & establish reliable Blender 4.5.10 LTS background Python + GLB export pipeline
- [x] Evaluate Godot MCP (`godot-mcp`) & verify Godot 4.7.2 CLI import, scene load, and Windows EXE build
- [x] Research official Meshy MCP (`meshy-dev/meshy-mcp-server`) & define Meshy-to-Blender-to-Godot pipeline
- [x] Investigate OpenVINO device plugins, GPU detection, multi-GPU teardown issue, and CPU ONNX latency benchmark
- [x] Build reusable `AUTOMATION/` scripts and master workflow runner
- [x] Generate `INTEGRATION_REPORT.md`

## Phase 3: Production (Gated)
- [ ] Blocked pending Intel Game for Good 2026 Ryzen-based development eligibility confirmation
