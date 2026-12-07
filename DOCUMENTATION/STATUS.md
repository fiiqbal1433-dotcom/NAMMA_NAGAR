# NAMMA NAGAR: Monsoon Week — Status (2026-12-07)

Read this first in any new session. Design: `DOCUMENTATION/GAME_DESIGN.md`. Plan: `TASKS.md`.

## Hard facts
- **Deadline: 15 Dec 2026, 12:00 PM.** Finale 17 Dec at the Intel office.
- **Rule (d):** all development, testing and the demo must be on an Intel Windows PC. Work so far was done on the team's Ryzen laptop (the user's informed choice); the final build, benchmarks and demo **must** be done on the borrowed Intel Core Ultra. Never present Ryzen numbers as Intel numbers (Ryzen benchmark JSONs are gitignored).
- The data is **synthetic**. Say so in the game and the pitch.

## Working now (verified on the Ryzen dev laptop)
| Area | Files | State |
|---|---|---|
| Flood AI | `AI/flood_model.py` | 8-feature MLP on synthetic physics-rule data (risk offset 0.45). MAE 0.023, high-risk accuracy 98.8%. Exported to ONNX (standard ops only) and OpenVINO FP16 IR in `AI/models/` |
| AI service | `AI/flood_service.py` | FastAPI on 127.0.0.1:8765: `/predict`, `/health`, `/device`. The game starts it automatically from `.venv` |
| Benchmark | `AI/benchmark.py` | One device per process, 1,024-tile batch, JSON to `AI/benchmarks/` |
| Game | `GAME/` (Godot 4.7.2, open `GAME/project.godot`, F5) | 32×32 isometric ward; live OpenVINO heatmap; 5 budgeted actions; 7 story days (`days.gd`); storm with rising water and rain (`storm.gd`); report (Kavya's route, homes/roads flooded, Raju's lost hours, stranded citizens, forecast-vs-reality agreement); 3 endings; 40 citizens and Raju's auto with AI-risk-weighted routing (`citizens.gd`) |
| Tests | `TESTS/test_flood_model.py`, `TESTS/test_flood_service.py` | 9 pass |
| Dev check | `godot --path GAME -- --shot-dir=DIR` | Auto-plays Day 1, saves planning/storm/report screenshots |

**Keep in sync:** `ward.gd fallback_risk()` must match `flood_model.py ground_truth_risk()`. If the rule changes, retrain and update both.

## Not done yet
1. **Intel laptop setup:** run `AUTOMATION/intel_pc_setup.ps1` there (check it's a Core Ultra, install the tools, clone the repo, create the venv, list the OpenVINO devices).
2. **NPU:** INT8 model (NNCF post-training quantisation), `benchmark.py --device NPU/GPU/CPU` on Intel, choose NPU in the game's device menu. Commit the Intel benchmark JSONs.
3. **Balance pass** for days 2–7: only Day 1 has been auto-played (untouched it scores ~67, Kavya late).
4. **Art pass (12 Dec):** water shader, CC0 assets (Kenney / Quaternius), storm/sunrise grading, UI polish.
5. **Windows export** on the Intel PC: the exported build must find `.venv` and `AI/`, or ship the service alongside.
6. **15 Dec morning:** demo video and pitch deck, then submit before 12:00.

## Parked (don't spend time here)
GitHub↔Antigravity bridge, the Antigravity Tripo permission fix (root cause: `mcp(mcp(...))` double-wrapped grants in `~/.gemini/config/config.json`), Tripo/Meshy asset generation.
