# NAMMA NAGAR

- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Workspace:** `C:\NAMMA_NAGAR`
- **Repository:** Private GitHub (`fiiqbal1433-dotcom/NAMMA_NAGAR`)
- **Status:** Phase 2 Integrated (awaiting Tripo OAuth consent, automation enablement choice, Ryzen eligibility confirmation, and target Intel PC validation before full game production)

## Official Technology Stack

| Component | Role |
| --- | --- |
| **ChatGPT** | Lead programmer, architect, creative designer, and AI engineer |
| **Antigravity** | Local execution and automation agent |
| **Tripo AI** | Complex 3D asset generation (official MCP plugin installed; awaiting browser OAuth sign-in) |
| **Blender (`4.5.10 LTS`)** | Procedural modelling and asset optimization (GLB export & verification) |
| **Mixamo** | Character animations (imported via Blender into Godot FBX/GLB pipeline) |
| **Godot (`4.7.2.stable`)** | Playable 3D game engine and Windows executable target |
| **OpenVINO (`2026.5.0`)** | Local AI inference (`CPU` baseline verified; Intel PC validation pending) |
| **GitHub** | Source control and automated agent communication (`github_bridge.py`) |

*(Claude Code, Higgsfield, third-party Blender MCP, and third-party Godot MCP are skipped.)*

## Key Studio Documents

- [SETUP_REPORT.md](SETUP_REPORT.md) — Phase 1 hardware, software, and `.venv` report
- [INTEGRATION_REPORT.md](INTEGRATION_REPORT.md) — Initial Phase 2 integration logs
- [CONNECTION_REPORT.md](CONNECTION_REPORT.md) — Tool connections, Tripo MCP status, and GitHub bridge verification
- [STUDIO_READY_REPORT.md](STUDIO_READY_REPORT.md) — Updated studio workflow and readiness summary
- [DOCUMENTATION/GITHUB_BRIDGE_WORKFLOW.md](DOCUMENTATION/GITHUB_BRIDGE_WORKFLOW.md) — Automated ChatGPT ↔ GitHub ↔ Antigravity bridge & safeguards
- [DOCUMENTATION/CHATGPT_COLLABORATION_WORKFLOW.md](DOCUMENTATION/CHATGPT_COLLABORATION_WORKFLOW.md) — ChatGPT code/ZIP & Blender script integration
- [DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md](DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md) — Reproducible Intel Windows OpenVINO deployment guide
- [TASKS.md](TASKS.md) — Studio task board
