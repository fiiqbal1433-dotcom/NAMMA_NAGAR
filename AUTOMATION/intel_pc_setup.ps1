# NAMMA NAGAR - setup for the Intel-powered Windows Chapter 1 development PC.
# Run in a normal PowerShell window:
#   powershell -ExecutionPolicy Bypass -File .\intel_pc_setup.ps1
# You will be asked to: accept winget/installer prompts (UAC) and sign in to GitHub in the browser when cloning.
# Safe to re-run: each step skips what is already installed.

$ErrorActionPreference = 'Stop'
$Root      = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$RepoUrl   = 'https://github.com/fiiqbal1433-dotcom/NAMMA_NAGAR.git'
$GodotVer  = '4.7.2-stable'
$GodotDir  = "$env:LOCALAPPDATA\Programs\Godot"
$GodotExe  = "$GodotDir\Godot_v$($GodotVer)_win64.exe"

function Step($m) { Write-Host "`n=== $m" -ForegroundColor Cyan }
function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
}
function Have($cmd) { [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }

# 0. Hardware check (competition rule d: Intel-only). Never spoof this.
Step 'Hardware check'
$cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
Write-Host "CPU: $cpu"
if ($cpu -notmatch 'Intel') { throw 'This is not an Intel CPU. Competition rule (d) requires an Intel PC. Stopping.' }
if ($cpu -notmatch 'Ultra') { Write-Warning 'Non-Core Ultra CPU: CPU validation is supported; NPU availability must be checked separately.' }
Get-CimInstance Win32_VideoController | ForEach-Object { Write-Host "GPU: $($_.Name)" }

# 1. Git + Python 3.12 via winget
Step 'Git + Python 3.12'
if (-not (Have git))     { winget install -e --id Git.Git --accept-package-agreements --accept-source-agreements }
if (-not (Test-Path "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe")) {
    winget install -e --id Python.Python.3.12 --scope user --accept-package-agreements --accept-source-agreements
}
Refresh-Path
$Py = "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
& git --version; & $Py --version

# 2. Godot (exact version used by the project)
Step "Godot $GodotVer"
if (-not (Test-Path $GodotExe)) {
    New-Item -ItemType Directory -Force $GodotDir | Out-Null
    $zip = "$env:TEMP\godot_$GodotVer.zip"
    Invoke-WebRequest "https://github.com/godotengine/godot/releases/download/$GodotVer/Godot_v$($GodotVer)_win64.exe.zip" -OutFile $zip
    Expand-Archive $zip -DestinationPath $GodotDir -Force
    Remove-Item $zip
}
& $GodotExe --version --headless

# 3. Optional developer tools are not required for the current game.

# 4. Retrieve the current project assets without changing tracked source files.
Step 'Git LFS assets'
if (-not (Test-Path "$Root\.git")) { throw 'Run this script from the existing Git checkout.' }
& git -C $Root lfs install --local
if ($LASTEXITCODE -ne 0) { throw 'Git LFS is required.' }
& git -C $Root lfs pull
if ($LASTEXITCODE -ne 0) { throw 'Git LFS pull failed.' }

# 5. Python venv + pinned packages
Step 'Python venv + OpenVINO'
if (-not (Test-Path "$Root\.venv\Scripts\python.exe")) { & $Py -m venv "$Root\.venv" }
$VPy = "$Root\.venv\Scripts\python.exe"
& $VPy -m pip install --upgrade pip --quiet
& $VPy -m pip install -r "$Root\requirements.txt" --quiet
if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed.' }
& $VPy -m pip check
if ($LASTEXITCODE -ne 0) { throw 'Dependency consistency check failed.' }

# 6. OpenVINO device check - one process per run, report what is really there
Step 'OpenVINO devices'
& $VPy -c "import openvino as ov; c=ov.Core(); [print(d, '->', c.get_property(d,'FULL_DEVICE_NAME')) for d in c.available_devices]"
Write-Host "`nIf NPU is missing on a Core Ultra: install/update the Intel NPU driver from intel.com, reboot, re-run this script." -ForegroundColor Yellow

Step 'DONE'
Write-Host "Open $Root\GAME_Chapter1_Story\project.godot in Godot. Run the Intel verification procedure in README.md."
