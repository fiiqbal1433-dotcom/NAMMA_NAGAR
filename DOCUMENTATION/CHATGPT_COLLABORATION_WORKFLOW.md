# ChatGPT Collaboration Workflow

The current game project is `GAME_Chapter1_Story/`. The older `GAME/` examples below describe the original studio/prototype workflow, not the Chapter 1 release path.

## Updated Studio Responsibilities

| Contributor / Tool | Role |
| --- | --- |
| **ChatGPT** | Lead programmer, game architect, AI engineer, procedural 3D modelling script author, and quality reviewer |
| **Antigravity** | Local execution agent, software integration, asset pipeline runner, automation, testing, and debugging |
| **Blender (`4.5.10 LTS`)** | Procedural 3D geometry, buildings, vehicles, roads, PBR materials, textures, rendering, and GLB export |
| **Godot (`4.7.2.stable`)** | Playable 3D game engine and Windows executable target |
| **OpenVINO (`2026.5.0`)** | Local gameplay AI (OpenVINO CPU baseline verified on the installed Intel V2 build; fresh validation required after relevant changes) |
| **GitHub** | Private repository (`fiiqbal1433-dotcom/NAMMA_NAGAR`) and version control |
| **Meshy** | Optional fallback for complex organic assets (no credits spent without approval) |
| **Claude Code / Higgsfield** | Skipped for now |

## Policy
- ChatGPT works through web/desktop chat outputs (source files, Blender Python scripts, or `.zip` packages).
- **Never** attempt to extract or use a ChatGPT subscription session as an OpenAI API key.

---

## 1. Integrating ChatGPT Source Code & ZIP Packages

1. **Drop Package:** Save ChatGPT's `.zip` or source file into `C:\NAMMA_NAGAR\IMPORTS\chatgpt\inbox\`.
2. **Stage & Security-Scan:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\NAMMA_NAGAR\AUTOMATION\import_chatgpt_package.ps1 `
     -PackagePath C:\NAMMA_NAGAR\IMPORTS\chatgpt\inbox\feature_patch.zip
   ```
   - Rejects path traversal (`..`), `.env*`, `*secret*`, `*credential*`, `.key`/`.pem`, `.git/`, and `.venv/`.
   - Extracts into `IMPORTS\chatgpt\staging\<name>_<timestamp>\` with `IMPORT_MANIFEST.json`.
3. **Apply to Allowed Workspace Folders (`GAME/`, `AI/`, `ART/`, `ASSETS/`, `DOCUMENTATION/`, `AUTOMATION/`, `TESTS/`) & Run Tests:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\NAMMA_NAGAR\AUTOMATION\import_chatgpt_package.ps1 `
     -PackagePath C:\NAMMA_NAGAR\IMPORTS\chatgpt\inbox\feature_patch.zip `
     -ApplyToWorkspace -RunTests
   ```

---

## 2. Integrating ChatGPT Procedural Blender 3D Modelling Scripts

1. **Save Script:** Place the ChatGPT-generated Blender Python script in `C:\NAMMA_NAGAR\ART\scripts\<asset_name>.py` (accepting `--blend-out`, `--glb-out`, and optional `--render-out` after `--`).
2. **Run Blender Generation, Render Preview & GLB Verification:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\NAMMA_NAGAR\AUTOMATION\run_chatgpt_blender_script.ps1 `
     -ScriptPath C:\NAMMA_NAGAR\ART\scripts\<asset_name>.py `
     -BlendOut C:\NAMMA_NAGAR\ART\<asset_name>.blend `
     -GlbOut C:\NAMMA_NAGAR\ASSETS\<asset_name>.glb `
     -RenderPreviewOut C:\NAMMA_NAGAR\TESTS\tmp\<asset_name>_preview.png
   ```
3. **Import & Validate in Godot:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\NAMMA_NAGAR\AUTOMATION\godot_import_and_validate.ps1 `
     -ProjectDir C:\NAMMA_NAGAR\GAME `
     -AssetGlbPath C:\NAMMA_NAGAR\ASSETS\<asset_name>.glb `
     -TargetAssetRelPath assets/<asset_name>.glb
   ```
4. **Commit Clean Checkpoint:** Run `C:\NAMMA_NAGAR\AUTOMATION\git_checkpoint.ps1 -Message "..."` and push to private GitHub `origin/main`.
