# CLAUDE.md — Claude Code Workspace Instructions

You are operating as the **Programming Specialist** for **Team BAD COMPANY** on **NAMMA NAGAR** (Intel Game for Good 2026) inside the current existing Git checkout on Intel-powered Windows x64.

## Role Boundary

- **Antigravity** is the primary orchestration and execution agent (managing environment automation, Blender/Godot CLI workflows, Git checkpoints, and integration reports).
- **Claude Code** focuses on clean code implementation, debugging, refactoring, GDScript (`GAME_Chapter1_Story/`; `GAME/` is the earlier prototype), Python/FastAPI/OpenVINO (`AI/`), and unit tests (`TESTS/`).

## Before Editing Any File

1. Read `AGENTS.md` and `TASKS.md` to confirm your assigned task scope.
2. Check `AUTOMATION/locks/` for any active lock files. Do not edit files locked by Antigravity or another process.
3. Never create or modify `.env`, credential files, `.venv/`, or `BUILDS/`.
4. Use the checkout's `.venv\Scripts\python.exe` (Python `3.12.10`), or the verified Intel environment explicitly supplied to the validation script, for Python and `pytest` runs.
5. Perform future game development and testing on Intel-powered Windows hardware in accordance with Rule (d). Default OpenVINO inference to `CPU` (the verified Intel baseline); test additional devices separately.

## Current Phase Constraint

- Chapter 1 V2 is the current Windows release. Preserve the source and test records. Do not claim results that have not been measured or change historical hardware attribution.

> **Current release validation:** December 15, 2026 installed V2 headless Balanced-plan chapter and retry passed on Intel Core i5-10210U / Intel UHD Windows. Measured OpenVINO CPU latency: 0.2107 ms; synthetic MAE: 0.865 cm; simulated peak-depth reduction: 76.07%. These are results from the tested V2 package, not a fresh test of subsequent source edits. Use the Intel verification procedure in README.md for subsequent checks; retain dated development evidence.
