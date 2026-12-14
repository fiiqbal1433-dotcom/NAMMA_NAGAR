# NAMMA NAGAR — Current V2 Status and Historical Prototype Record

## Current V2 release — December 15, 2026

The active project is `GAME_Chapter1_Story/project.godot` (entry scene `res://scenes/street.tscn`), not the earlier `GAME/` prototype. The Intel Core i5-10210U Windows export was installed and passed the automated headless Balanced-plan chapter and retry (exit code 0). OpenVINO CPU latency: 0.2107 ms; synthetic MAE: 0.865 cm; simulated flood peak reduction: 76.07%. Intel UHD automatic Low startup was verified separately. See [current release and setup instructions](../README.md) and [submission checklist](../TASKS.md). Earlier non-Intel development remains subject to competition eligibility clarification.

## Historical prototype record — December 7, 2026

The following is a dated snapshot, not current setup or release instructions. Design: `DOCUMENTATION/GAME_DESIGN.md`. Plan: `TASKS.md`.

## Hard facts
- **Deadline: 15 Dec 2026, 12:00 PM.** Finale 17 Dec at the Intel office.
- **Rule (d):** all development, testing and the demo must be on an Intel Windows PC. Never present Ryzen numbers as Intel numbers (Ryzen benchmark JSONs are gitignored).
- **Plan (user's decision, 2026-12-07):** build the whole game on the Ryzen + RTX 4050 dev laptop first; don't wait for Intel hardware. Once the game is complete, on a borrowed Intel laptop: pull the repo → set up with `AUTOMATION/intel_pc_setup.ps1` → run the same Godot project unchanged → OpenVINO on the Intel CPU → check GPU/NPU → INT8/NPU build if supported → real benchmarks → Intel-only optimisation → final Windows release → record the demo.
- The data is **synthetic**. Say so in the game and the pitch.

## Working at the time (verified on the Ryzen dev laptop)
| Area | Files | State |
|---|---|---|
| Flood AI | `AI/flood_model.py` | 8-feature MLP on synthetic physics-rule data (risk offset 0.45). MAE 0.023, high-risk accuracy 98.8%. Exported to ONNX (standard ops only) and OpenVINO FP16 IR in `AI/models/` |
| AI service | `AI/flood_service.py` | FastAPI on 127.0.0.1:8765: `/predict`, `/health`, `/device`. The game starts it automatically from `.venv` |
| Benchmark | `AI/benchmark.py` | One device per process, 1,024-tile batch, JSON to `AI/benchmarks/` |
| Game | `GAME/` (Godot 4.7.2, open `GAME/project.godot`, F5) | 32×32 isometric ward; live OpenVINO heatmap; 5 budgeted actions; 7 story days (`days.gd`); storm with rising water and rain (`storm.gd`); report (Kavya's route, homes/roads flooded, Raju's lost hours, stranded citizens, forecast-vs-reality agreement); 3 endings; 40 citizens and Raju's auto with AI-risk-weighted routing (`citizens.gd`) |
| Tests | `TESTS/test_flood_model.py`, `TESTS/test_flood_service.py` | 9 pass |
| Dev check | `godot --path GAME -- --shot-dir=DIR` | Auto-plays Day 1, saves planning/storm/report screenshots |
| Balance check | `Godot_..._console.exe --headless --path GAME -- --sim=none\|greedy` | Plays all 7 days at 8× speed, prints a JSON line per day. Baseline (2026-12-07): none averages 29 (Drowned Ward), greedy 52 (Holding On). Use the **console** exe, or stdout is lost |

**Keep in sync:** `ward.gd fallback_risk()` must match `flood_model.py ground_truth_risk()`. If the rule changes, retrain and update both.

## Outstanding at the time (historical plan)
1. **Intel laptop setup:** run `AUTOMATION/intel_pc_setup.ps1` there (check it's a Core Ultra, install the tools, clone the repo, create the venv, list the OpenVINO devices).
2. **NPU:** INT8 model (NNCF post-training quantisation), `benchmark.py --device NPU/GPU/CPU` on Intel, choose NPU in the game's device menu. Commit the Intel benchmark JSONs.
3. **Human playtest** of all 7 days. The automated balance pass is done (actions radius 2, budgets 10/day, rain 45→80, one-day lake surge); real players may still find a day too easy or too hard.
4. **Art pass (12 Dec):** water shader, CC0 assets (Kenney / Quaternius), storm/sunrise grading, UI polish.
5. **Windows export** on the Intel PC: the exported build must find `.venv` and `AI/`, or ship the service alongside.
6. **15 Dec morning:** demo video and pitch deck, then submit before 12:00.

## Parked (don't spend time here)
GitHub↔Antigravity bridge, the Antigravity Tripo permission fix (root cause: `mcp(mcp(...))` double-wrapped grants in `~/.gemini/config/config.json`), Tripo/Meshy asset generation.
