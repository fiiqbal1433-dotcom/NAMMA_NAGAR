# NAMMA NAGAR

- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Workspace:** `C:\NAMMA_NAGAR`
- **Status:** Phase 2 — Autonomous Studio Integration (pre-production; awaiting Ryzen development eligibility confirmation before starting full game production)

## Studio Directory Layout

| Folder | Purpose |
| --- | --- |
| `GAME/` | Godot 4 (`4.7.2.stable`) project source, scenes, and GDScript code |
| `AI/` | OpenVINO / ONNX models, FastAPI inference services, and ML pipelines |
| `ART/` | Source `.blend` files, textures, concept references, and Meshy downloads |
| `ASSETS/` | Exported runtime `.glb` / `.gltf` 3D assets ready for Godot import |
| `DOCUMENTATION/` | Design specs, Intel deployment guides, and pipeline documentation |
| `AUTOMATION/` | Reusable CLI scripts (`blender`, `godot`, `openvino`, `git`, `meshy`), logs, and edit locks |
| `TESTS/` | Automated verification suites and disposable integration test scripts |
| `BUILDS/` | Exported Windows executables and release packages (ignored by Git) |

## Quick Environment Activation

```powershell
C:\NAMMA_NAGAR\.venv\Scripts\Activate.ps1
```

## Key Studio Documents

- [SETUP_REPORT.md](SETUP_REPORT.md) — Phase 1 hardware, software, and `.venv` verification report
- [AGENTS.md](AGENTS.md) — Multi-agent studio roles, edit locking, and compliance rules
- [CLAUDE.md](CLAUDE.md) — Instructions for Claude Code operating as programming specialist
- [TASKS.md](TASKS.md) — Phase tracker and integration task board
- [INTEGRATION_REPORT.md](INTEGRATION_REPORT.md) — Phase 2 tool integrations, test metrics, and readiness
