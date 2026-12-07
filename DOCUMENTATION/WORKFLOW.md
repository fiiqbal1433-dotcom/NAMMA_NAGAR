# NAMMA NAGAR — Connected Studio Automation Workflow

All scripts live in `C:\NAMMA_NAGAR\AUTOMATION\` and share structured logging (`AUTOMATION/logs/`) and edit locks (`AUTOMATION/locks/`) via `logger.ps1`.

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
powershell -ExecutionPolicy Bypass -File C:\NAMMA_NAGAR\AUTOMATION\run_studio_pipeline.ps1 -DisposableTest
```

Add `-CreateGitCheckpoint -CommitMessage "chore: checkpoint"` to automatically commit tracked changes after the lock releases.
