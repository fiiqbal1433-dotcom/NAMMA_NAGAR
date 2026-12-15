param(
    [switch]$DisposableTest,
    [switch]$CreateGitCheckpoint,
    [string]$CommitMessage = "chore(studio): automated pipeline checkpoint"
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "logger.ps1")
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$cpus = @(Get-CimInstance Win32_Processor)
if (-not $cpus.Count -or @($cpus | Where-Object Manufacturer -ne 'GenuineIntel').Count -gt 0 -or -not [Environment]::Is64BitOperatingSystem) {
    throw 'Current studio validation requires Intel-powered Windows x64.'
}

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
$logPath = New-StudioLog -WorkflowName "studio_pipeline"
$lockFile = $null

function Invoke-LoggedCommand {
    param(
        [string]$Tag,
        [scriptblock]$Command
    )
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $Command 2>&1 | ForEach-Object { Write-StudioLog -LogPath $logPath -Message "  [$Tag] $_" }
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prev
    }
    if ($code -ne 0) {
        throw "Command [$Tag] failed with exit code $code"
    }
}

try {
    $lockFile = Enter-StudioLock -Scope "studio_pipeline" -Owner "Antigravity"
    Write-StudioLog -LogPath $logPath -Message "Acquired pipeline lock: $lockFile"

    if ($DisposableTest) {
        $workDir = "$Root\TESTS\tmp\pipeline_disposable"
        Remove-Item -Path $workDir -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force -Path $workDir | Out-Null

        $blendFile = Join-Path $workDir "test_scene.blend"
        $glbFile = Join-Path $workDir "test_scene.glb"
        $godotDir = Join-Path $workDir "godot_project"
        $exePath = Join-Path $workDir "build\NammaNagarIntegrationTest.exe"

        # 1. Blender procedural scene generation
        Write-StudioLog -LogPath $logPath -Message "Step 1: Generating disposable Blender scene"
        Invoke-LoggedCommand -Tag "blender-gen" -Command {
            & blender --background --python "$Root\AUTOMATION\blender_generate.py" -- --output $blendFile --name "DisposableTest"
        }

        # 2. Blender GLB export + binary glTF validation
        Write-StudioLog -LogPath $logPath -Message "Step 2: Exporting and validating GLB"
        Invoke-LoggedCommand -Tag "blender-glb" -Command {
            & blender --background $blendFile --python "$Root\AUTOMATION\blender_export_glb.py" -- --output $glbFile
        }

        # 3. Scaffold disposable Godot project referencing the GLB
        Write-StudioLog -LogPath $logPath -Message "Step 3: Importing GLB into disposable Godot project and validating"
        New-Item -ItemType Directory -Force -Path $godotDir | Out-Null
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText((Join-Path $godotDir "project.godot"), "config_version=5`n`n[application]`nconfig/name=`"NammaNagarIntegrationTest`"`nrun/main_scene=`"res://main.tscn`"`n", $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $godotDir "main.tscn"), "[gd_scene load_steps=2 format=3]`n`n[ext_resource type=`"PackedScene`" path=`"res://assets/test_scene.glb`" id=`"1_glb`"]`n`n[node name=`"Main`" type=`"Node3D`"]`n`n[node name=`"TestScene`" parent=`".`" instance=ExtResource(`"1_glb`")]`n", $utf8NoBom)
        $presets = "[preset.0]`n`nname=`"Windows Desktop`"`nplatform=`"Windows Desktop`"`nrunnable=true`ncustom_features=`"`"`nexport_filter=`"all_resources`"`ninclude_filter=`"`"`nexclude_filter=`"`"`nexport_path=`"$($exePath -replace '\\','/')`"`n`n[preset.0.options]`n`nbinary_format/architecture=`"x86_64`"`n"
        [System.IO.File]::WriteAllText((Join-Path $godotDir "export_presets.cfg"), $presets, $utf8NoBom)

        & "$Root\AUTOMATION\godot_import_and_validate.ps1" -ProjectDir $godotDir -AssetGlbPath $glbFile -TargetAssetRelPath "assets/test_scene.glb" -LogPath $logPath

        # 4. Godot Windows executable build
        Write-StudioLog -LogPath $logPath -Message "Step 4: Building disposable Windows executable"
        & "$Root\AUTOMATION\godot_build_windows.ps1" -ProjectDir $godotDir -OutputExePath $exePath -LogPath $logPath

        # 5. Smoke-run exported executable (rendering & headless check)
        Write-StudioLog -LogPath $logPath -Message "Step 5a: Running exported Windows executable (--headless --quit)"
        Invoke-LoggedCommand -Tag "exe-headless" -Command {
            & $exePath --headless --quit
        }

        Write-StudioLog -LogPath $logPath -Message "Step 5b: Verifying Godot renderer startup (--quit-after 3)"
        Invoke-LoggedCommand -Tag "godot-render" -Command {
            & godot --path $godotDir --quit-after 3
        }

        # 6. OpenVINO CPU inference test
        Write-StudioLog -LogPath $logPath -Message "Step 6: Running OpenVINO CPU inference test"
        $onnxPath = "$Root\TESTS\tmp\test_nav_mlp.onnx"
        if (-not (Test-Path $onnxPath)) {
            Invoke-LoggedCommand -Tag "ov-setup" -Command {
                & "$Root\.venv\Scripts\python.exe" "$Root\TESTS\test_openvino_cpu.py"
            }
        }
        Invoke-LoggedCommand -Tag "ov-test" -Command {
            & "$Root\.venv\Scripts\python.exe" "$Root\AUTOMATION\ai_inference_test.py" --model $onnxPath --runs 100
        }
    } else {
        Write-StudioLog -LogPath $logPath -Message "Non-disposable mode is intentionally disabled. Use verify_intel_release.ps1 for current Chapter 1 validation without rebuilding." -Level "WARN"
    }
} finally {
    if ($lockFile) {
        Exit-StudioLock -LockFile $lockFile
        Write-StudioLog -LogPath $logPath -Message "Released pipeline lock: $lockFile"
    }
}

if ($CreateGitCheckpoint) {
    & "$Root\AUTOMATION\git_checkpoint.ps1" -Message $CommitMessage -LogPath $logPath
}

Write-StudioLog -LogPath $logPath -Message "STUDIO_PIPELINE_COMPLETE"
