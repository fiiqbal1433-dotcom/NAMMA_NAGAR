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
5. Perform future game development and testing on Intel-powered Windows hardware in accordance with Rule (d). Default OpenVINO inference to `CPU` (the verified Intel baseline); test additional devices separately.

## Current Phase Constraint

- Chapter 1 V2 is the current Windows release. Preserve the source and test records. Do not claim results that have not been measured or change historical hardware attribution.

> **Current release validation (December 15, 2026):** NAMMA NAGAR Chapter 1 V2 was exported on an Intel Core i5-10210U / Intel UHD Windows laptop. The preceding export passed the automated Balanced-plan chapter and retry; integrated OpenVINO CPU latency was 0.0827 ms. The standalone Intel CPU benchmark measured 0.0773 ms (see `evidence/Intel_AI_Benchmark.json`). V2 automatic graphics startup and AI service startup were verified on Intel UHD, and the team reported successful installer operation. Full installed-V2 regression and GPU/NPU inference validation remain unverified. Earlier AMD development and test records are historical; organizer eligibility clarification remains outstanding.
