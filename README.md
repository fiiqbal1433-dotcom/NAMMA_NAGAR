# NAMMA NAGAR — The City Needs You

Chapter 1: Before the Next Rain | Team BAD COMPANY

A Godot 3D civic flood-resilience game, with an illustrative linked-catchment simulation and OpenVINO-powered basin-plan prediction. This is an educational simulation, not a validated flood forecasting system.

## Windows release

When release assets are published, download them from the [Releases page](https://github.com/fiiqbal1433-dotcom/NAMMA_NAGAR/releases).

- **Direct setup:** Open `NAMMA_NAGAR_Setup.exe`, follow the installation wizard and launch the game. Python and OpenVINO are bundled.
- **Manual setup:** Extract `NAMMA_NAGAR_FINAL_SUBMISSION.zip` to a short path, open `Manual Install`, and follow its `Explain` guide. Keep `GAME`, `AI` and `runtime` together. Use `PLAY-Auto-Graphics.cmd` to select a hardware-based preset.

Requires Windows 10/11 x64, a compatible Vulkan GPU and current graphics drivers. See the [Intel deployment guide](DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md) for technical setup.

The automatic graphics launcher selects a preset using a GPU heuristic; the game remembers settings. The automatic reset, High and Performance launchers allow overrides. Forward+ compatibility and smooth performance depend on the actual GPU and drivers. The release is not a native browser, mobile, macOS or Linux build.

## Source setup (Windows x64)

Install Python 3.12.10, Godot 4.7.2 (editor executable), and Git LFS. Run `git lfs install` and `git lfs pull` in the cloned repository to retrieve the 3D models. In the repository root, run these PowerShell commands:

```powershell
py -3.12 -m venv .venv
& .\.venv\Scripts\python.exe -m pip install -r requirements.txt
& .\.venv\Scripts\python.exe .\GAME_Chapter1_Story\tools\chapter_basin_ai.py --device CPU --output .\basin_test.json
```

If the Python launcher is unavailable, use the installed Python 3.12 executable in place of `py -3.12`. Open `GAME_Chapter1_Story/project.godot` with Godot 4.7.2. Allow the first asset import to complete, then run the project. The project entry scene is `res://scenes/street.tscn`. The adjacent `.venv` and `AI` directories are needed by the source-mode AI processes.

The Windows export uses executable-relative paths: `GAME/NAMMA_NAGAR.exe` and `.pck`, `GAME/tools/chapter_basin_ai.py`, adjacent `AI/` and `runtime/` (including Python and its packages). Export templates must match the engine version. The standalone V2 Windows installer packages the game and its runtime dependencies; the optional Inno Setup configuration is retained as an alternative packaging reference.

## Intel graphics support

The Windows release includes Intel-aware graphics preset selection through Godot's rendering adapter detection. These presets preserve the same game content and allow manual overrides.

| Intel graphics hardware | Automatic preset | Validation |
| --- | --- | --- |
| Intel UHD / HD Graphics | Low | Intel UHD startup verified |
| Intel Iris Xe | Medium | Preset implemented; hardware test pending |
| Intel integrated Arc graphics | Medium (Arc 140: High) | Preset implemented; hardware test pending |
| Intel discrete Arc graphics | High | Preset implemented; hardware test pending |

These are initial hardware-based quality presets, not measured FPS guarantees or Intel XeSS integration. OpenVINO CPU inference is the verified Intel AI technology in this release.

## Intel verification

The earlier Windows export was tested on Intel Core i5-10210U / Intel UHD Graphics. Its automated Balanced-plan chapter and retry passed, using integrated OpenVINO CPU inference (0.0827 ms measured latency, synthetic regression MAE about 0.865 cm). The standalone portable benchmark measured 0.0773 ms. The simulated Balanced-plan mean peak flood depth reduction was about 76.07%. See the [Intel benchmark evidence](evidence/Intel_AI_Benchmark.json). These are machine-specific tests and simulation results, not real-world performance guarantees.

The V2 update adds automatic initial graphics selection. The Intel UHD runtime test selected Low graphics and the AI service came online. The team subsequently reported that the V2 standalone installer worked on the Intel laptop. Final installed V2 automated chapter and retry tests passed on Intel Core i5-10210U on December 15, 2026, with exit code 0. OpenVINO CPU inference measured 0.2107 ms. High-end GPU and manual visual validation remain separate checks. Earlier development also took place on AMD hardware; final eligibility is subject to organizer clarification.

## Asset and dependency notices

Preserve original asset attribution and third-party licenses. Confirm permission to redistribute all assets and dependency files before publishing.