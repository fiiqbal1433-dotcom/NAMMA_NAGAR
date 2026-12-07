# NAMMA NAGAR

- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Workspace:** `C:\NAMMA_NAGAR`
- **Repository:** Private GitHub (`fiiqbal1433-dotcom/NAMMA_NAGAR`)
- **Status:** Phase 2 Connected & Verified (awaiting Ryzen competition eligibility confirmation and Intel PC validation before starting full game production)

## Studio Roles

- **ChatGPT:** Lead programmer, game architect, AI engineer, procedural 3D modelling scripts, and quality reviewer
- **Antigravity:** Local execution, software access, asset integration, automation, testing, and debugging
- **Blender (`4.5.10 LTS`):** Procedural 3D geometry, buildings, vehicles, roads, PBR materials, textures, and GLB export
- **Godot (`4.7.2.stable`):** Playable 3D game engine and Windows builds
- **OpenVINO (`2026.5.0`):** Local gameplay AI (`CPU` baseline; Intel PC validation pending)
- **Meshy:** Optional fallback for complex assets (no credits spent without approval)
- **Claude Code & Higgsfield:** Skipped for now

## Studio Directory Layout

| Folder | Purpose |
| --- | --- |
| `GAME/` | Godot 4 (`4.7.2.stable`) project source, scenes, and GDScript code |
| `AI/` | OpenVINO / ONNX models, FastAPI inference services, and ML pipelines |
| `ART/` | Source `.blend` files, ChatGPT Blender scripts (`scripts/`), and optional Meshy staging (`meshy_raw/`, `meshy_processed/`) |
| `ASSETS/` | Exported, normalized runtime `.glb` 3D assets ready for Godot import |
| `DOCUMENTATION/` | Design specs, Intel deployment guides, and collaboration workflows |
| `AUTOMATION/` | Reusable CLI scripts (`blender`, `godot`, `chatgpt`, `openvino`, `git`, `meshy`), logs, and edit locks |
| `IMPORTS/` | Staged ChatGPT code/ZIP packages (`chatgpt/inbox/`, `chatgpt/staging/`) |
| `TESTS/` | Automated verification suites and disposable integration test scripts |
| `BUILDS/` | Exported Windows executables and release packages (ignored by Git) |

## Key Studio Documents

- [SETUP_REPORT.md](SETUP_REPORT.md) — Phase 1 hardware, software, and `.venv` report
- [INTEGRATION_REPORT.md](INTEGRATION_REPORT.md) — Initial Phase 2 integration logs
- [CONNECTION_REPORT.md](CONNECTION_REPORT.md) — Complete tool connection & authentication status report
- [STUDIO_READY_REPORT.md](STUDIO_READY_REPORT.md) — Final Phase 2 studio readiness & workflow summary
- [DOCUMENTATION/CHATGPT_COLLABORATION_WORKFLOW.md](DOCUMENTATION/CHATGPT_COLLABORATION_WORKFLOW.md) — ChatGPT code & Blender 3D integration guide
- [TASKS.md](TASKS.md) — Studio phase tracker
