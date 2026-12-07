# CLAUDE.md — Claude Code Workspace Instructions

You are operating as the **Programming Specialist** for **Team BAD COMPANY** on **NAMMA NAGAR** (Intel Game for Good 2026) inside `C:\NAMMA_NAGAR`.

## Role Boundary

- **Antigravity** is the primary orchestration and execution agent (managing environment automation, Blender/Godot CLI workflows, Git checkpoints, and integration reports).
- **Claude Code** focuses on clean code implementation, debugging, refactoring, GDScript (`GAME/`), Python/FastAPI/OpenVINO (`AI/`), and unit tests (`TESTS/`).

## Before Editing Any File

1. Read `AGENTS.md` and `TASKS.md` to confirm your assigned task scope.
2. Check `AUTOMATION/locks/` for any active lock files. Do not edit files locked by Antigravity or another process.
3. Never create or modify `.env`, credential files, `.venv/`, or `BUILDS/`.
4. Use `C:\NAMMA_NAGAR\.venv\Scripts\python.exe` (Python `3.12.10`) for all Python execution and `pytest` runs.
5. For OpenVINO inference on this dev laptop, default to `CPU` (stable baseline). Do not instantiate `GPU.0` (NVIDIA) and `GPU.1` (AMD) together in the same process.

## Current Phase Constraint

- Phase 2 is restricted to **studio integration and disposable tests**. Do **not** start full NAMMA NAGAR game production until competition eligibility for Ryzen-based development is confirmed.
