# NAMMA NAGAR — Connected Studio Automation Workflow

The current development and release target is Intel-powered Windows x64. Use the existing Git checkout as the project root; the active game is `GAME_Chapter1_Story/`. See the [current release workflow](../README.md#synchronize-and-rebuild-on-intel-windows) and [validation instructions](../README.md#verify-on-intel-without-rebuilding). The original development evidence remains in the dated setup and integration reports, not as current operating instructions.

Automation scripts live in `AUTOMATION/` and share structured logging and edit locks via `logger.ps1`.

## Current release workflow

From the existing checkout on the Intel development PC, with a clean working tree:

```powershell
git pull --ff-only origin main
powershell -NoProfile -ExecutionPolicy Bypass -File .\AUTOMATION\sync_and_rebuild_intel.ps1
```

This stages a new Windows export and installer and checks the actual source revision, hardware and automated tests. Do not distribute the staged output until the run succeeds and installation and rendered gameplay have been checked. Runtime playback remains Windows x64 compatible without a CPU-vendor lock.

The disposable pipeline below is a separate studio integration fixture, not the Chapter 1 release process.

## Individual Automation Scripts

| Script | Responsibility |
| --- | --- |
| `AUTOMATION/logger.ps1` | Creates timestamped logs in `AUTOMATION/logs/` and manages `AUTOMATION/locks/*.lock` to prevent concurrent conflicting edits |
| `AUTOMATION/blender_generate.py` | Runs headless Blender `4.5.10 LTS` to generate procedural `.blend` scenes with PBR materials, lights, and camera |
| `AUTOMATION/blender_export_glb.py` | Exports `.blend` files to `.glb` and validates the binary glTF 2.0 header, JSON chunk, and mesh count |
| `AUTOMATION/godot_import_and_validate.ps1` | Copies a `.glb` asset into a Godot 4 project, runs `godot --headless --import`, and executes a `SceneTree` validation check (`MeshInstance3D` & `Light3D` counts) |
| `AUTOMATION/godot_build_windows.ps1` | Runs `godot --headless --export-release "Windows Desktop"` using `4.7.2.stable` export templates |
| `AUTOMATION/ai_inference_test.py` | Validates an ONNX model (`onnx.checker`) and benchmarks OpenVINO `CPU` inference latency |
| `AUTOMATION/git_checkpoint.ps1` | Checks for active locks, stages tracked files (respecting `.gitignore`), and creates a Git checkpoint commit |

## Single Connected End-to-End Pipeline

```text
Enter-StudioLock
  ├─► 1. blender --background --python AUTOMATION/blender_generate.py
  ├─► 2. blender --background --python AUTOMATION/blender_export_glb.py  (binary GLB validation)
  ├─► 3. AUTOMATION/godot_import_and_validate.ps1                         (Godot headless import + SceneTree check)
  ├─► 4. AUTOMATION/godot_build_windows.ps1                               (Windows Desktop .exe export)
  ├─► 5. <exported>.exe --headless --quit                                 (Executable smoke run)
  ├─► 6. .venv/Scripts/python.exe AUTOMATION/ai_inference_test.py         (OpenVINO CPU ONNX benchmark)
  └─► 7. AUTOMATION/git_checkpoint.ps1 (optional)
Exit-StudioLock
```

### Run Disposable Integration Pipeline

```powershell
powershell -ExecutionPolicy Bypass -File .\AUTOMATION\run_studio_pipeline.ps1 -DisposableTest
```

Add `-CreateGitCheckpoint -CommitMessage "chore: checkpoint"` to automatically commit tracked changes after the lock releases.
