# AGENTS.md — BAD COMPANY Studio Coordination Protocol

## 1. Agent Roles & Responsibilities

| Agent | Role | Scope |
| --- | --- | --- |
| **Antigravity** | Primary Orchestration & Execution Agent | System setup, multi-tool pipelines (`AUTOMATION/`), Blender/Godot CLI runs, OpenVINO benchmarking, Git checkpoints, integration verification, and `TASKS.md` ownership |
| **Claude Code** | Programming Specialist | Focused implementation, code review, refactoring, GDScript/Python module authoring, and `pytest` authoring on explicitly assigned files |

## 2. Preventing Simultaneous Conflicting File Edits

1. **Single-Writer Rule:** Only one agent may hold write responsibility for a target file or subfolder at any time.
2. **Task & Lock Check:** Before editing any tracked file, check `TASKS.md` and `AUTOMATION/locks/` for active `.lock` files (`<scope>.lock`).
3. **Acquire & Release Locks:** Automated workflows and specialist tasks create a short-lived lock file in `AUTOMATION/locks/` naming the agent, timestamp, and file scope, and remove it immediately upon completion.
4. **Git Checkpoints:** Always run `AUTOMATION/git_checkpoint.ps1` (or commit cleanly) before handing a branch or directory between Antigravity and Claude Code.
5. **Protected Paths:** Do not manually edit `.venv/`, `BUILDS/`, `.git/`, or credential files (`.env*`).

## 3. Competition & Safety Rules

- **Hardware Accuracy:** Current development machine is **AMD Ryzen 7 7445HS + NVIDIA GeForce RTX 4050 Laptop GPU** (`16 GB` RAM, Windows 11). Never spoof hardware specs or claim Intel PC validation until actually executed on an Intel-powered Windows PC.
- **Eligibility Gate:** Competition permission for Ryzen-based development is pending. Keep Phase 2 restricted to environment integration and disposable tests; do **not** begin full NAMMA NAGAR game production yet.
- **No Unapproved Paid/Third-Party Actions:** Ask the user before purchasing subscriptions, consuming paid Meshy credits, or installing third-party MCP servers.
- **Security:** Never disable Windows Defender/security or commit API keys/tokens.
