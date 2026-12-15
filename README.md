# NAMMA NAGAR — The City Needs You

Chapter 1: Before the Next Rain | Team BAD COMPANY

A Godot 3D civic flood-resilience game, with an illustrative linked-catchment simulation and OpenVINO-powered basin-plan prediction. This is an educational simulation, not a validated flood forecasting system.

## Windows release

When release assets are published, download them from the [Releases page](https://github.com/fiiqbal1433-dotcom/NAMMA_NAGAR/releases).

- **Direct setup:** Open `NAMMA_NAGAR_Setup.exe`, follow the installation wizard and launch the game. Python and OpenVINO are bundled.
- **Manual setup:** Extract `NAMMA_NAGAR_FINAL_SUBMISSION.zip` to a short path, open `Manual Install`, and follow its `Explain` guide. Keep `GAME`, `AI` and `runtime` together. Use `PLAY-Auto-Graphics.cmd` to select a hardware-based preset.

Requires Windows 10/11 x64, a compatible Vulkan GPU and current graphics drivers. See the [Intel deployment guide](DOCUMENTATION/INTEL_WINDOWS_DEPLOYMENT.md) for technical setup.

The automatic graphics launcher selects a preset using a GPU heuristic; the game remembers settings. The automatic reset, High and Performance launchers allow overrides. Forward+ compatibility and smooth performance depend on the actual GPU and drivers. The release is not a native browser, mobile, macOS or Linux build.

## Source setup (Intel-powered Windows x64)

Current development and competition validation target Intel-powered Windows x64. Install Python 3.12.10, Godot 4.7.2 (editor executable), and Git LFS. Run `git lfs install` and `git lfs pull` in the cloned repository to retrieve the 3D models. In the repository root, run these PowerShell commands:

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

## Final V2 validation — Intel Windows PC

On December 15, 2026, the installed Windows V2 executable was tested on an Intel Core i5-10210U laptop. The automated Balanced-plan chapter, including the second-storm retry, passed with exit code 0. The team also reported successful installation through the standalone setup wizard.

| Final installed V2 automated test | Result |
| --- | --- |
| Processor | Intel Core i5-10210U |
| AI backend / device | OpenVINO / CPU |
| Measured basin AI inference latency | 0.2107 ms |
| Synthetic held-out prediction MAE | 0.865 cm |
| First storm mean peak flood depth | 108.42 cm |
| Balanced plan mean peak flood depth | 25.94 cm |
| Simulated peak-depth reduction | 76.07% |
| Named residents delivered / additional workers received | 3 / 2 |
| Exposed home approaches | 12 to 0 |
| Residual average flood depth | 0 cm |
| Chapter and retry | PASS; exit code 0 |



The measurements above describe the previously tested installed V2 executable, not a fresh run of later source revisions. The test was headless, and synthetic MAE and simulated flood reduction are not real-world forecasts. Other GPU/NPU devices and rendered performance are not verified. Historical development evidence is retained in the dated reports; final Intel testing does not itself establish compliance with the competition's development-platform rule.

## Verify on Intel without rebuilding

From the current checkout, use PowerShell with the existing Python environment:

```powershell
powershell -NoProfile -File .\AUTOMATION\verify_intel_release.ps1 -PythonExe "$env:LOCALAPPDATA\NAMMA_NAGAR\venv\Scripts\python.exe"
```

The script checks the real CPU, dependencies, current source commit and tracked text files; runs a fresh OpenVINO CPU benchmark; and stores its report under the local validation directory. Optional parameters `-InstalledExe`, `-GodotExe` with `-ImportProject`, and `-PackageZip` enable existing-installation testing, source import and outer ZIP inspection. No export or rebuild is performed. Binary and nested archive contents and rendered gameplay require separate checks. A difference between the installed AI script and current source is reported, not silently treated as a passing source-to-package comparison.

## Synchronize and rebuild on Intel Windows

To synchronize the existing `main` checkout and create a new installer from that exact source revision, run the following on the Intel development PC:

```powershell
git pull --ff-only origin main
powershell -NoProfile -ExecutionPolicy Bypass -File .\AUTOMATION\sync_and_rebuild_intel.ps1
```

The workflow stops on uncommitted or divergent local work rather than overwriting it. It uses the existing portable runtime, exports the current Chapter 1 project, checks the graphics preset logic, runs a fresh OpenVINO CPU benchmark and a headless chapter/retry test, creates a new ZIP and installer, and verifies the embedded payload and source commit. It stages outputs in a new timestamped folder under `C:\NAMMA_FINAL_INTEL`; the previous installer and installed game are not replaced. The setup wizard remains compatible with Windows x64 on Intel or AMD processors; the development/export checks require Intel. Installation on a clean PC, rendered performance, and release uploads require separate verification. The workflow itself has not yet been executed on the physical Intel laptop.

## Asset and dependency notices

Preserve original asset attribution and third-party licenses. Confirm permission to redistribute all assets and dependency files before publishing.
