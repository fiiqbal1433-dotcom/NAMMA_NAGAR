param(
    [string]$PythonExe = "$env:LOCALAPPDATA\NAMMA_NAGAR\venv\Scripts\python.exe",
    [string]$GodotExe = "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe",
    [string]$PreviousPackage = 'C:\NAMMA_FINAL_INTEL\Package',
    [string]$OutputRoot = 'C:\NAMMA_FINAL_INTEL'
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
function RequireFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing file: $Path" }
}
function CheckExit([string]$Action) {
    if ($LASTEXITCODE -ne 0) { throw "$Action failed (exit $LASTEXITCODE)." }
}
function GitRun([string[]]$Arguments) {
    & git -C $Root @Arguments
    CheckExit "git $($Arguments -join ' ')"
}
function CopyTree([string]$From,[string]$To) {
    if (-not (Test-Path -LiteralPath $From -PathType Container)) { throw "Missing directory: $From" }
    & robocopy $From $To /E /XJ /R:1 /W:1 /NFL /NDL /NJH /NJS /NP
    if ($LASTEXITCODE -ge 8) { throw "Copy failed: $From (exit $LASTEXITCODE)." }
}
function RunGodot([string[]]$Arguments,[string]$Log) {
    & $GodotExe @Arguments --log-file $Log
    CheckExit 'Godot'
    RequireFile $Log
    if (Select-String -LiteralPath $Log -Pattern 'SCRIPT ERROR|Parse Error' -Quiet) { throw "Godot script errors: $Log" }
}
$cpu = @(Get-CimInstance Win32_Processor)
if (-not $cpu.Count -or @($cpu | Where-Object Manufacturer -ne 'GenuineIntel').Count -gt 0 -or -not [Environment]::Is64BitOperatingSystem) {
    throw 'Run this release workflow on an actual Intel Windows x64 computer.'
}
RequireFile $PythonExe
RequireFile $GodotExe
$branch = (GitRun @('branch','--show-current')).Trim()
if ($branch -ne 'main') { throw 'Use the existing main checkout.' }
$origin = (GitRun @('remote','get-url','origin')).Trim()
if ($origin -notmatch '(?i)github\.com[:/](?:[^/@]+@)?fiiqbal1433-dotcom/NAMMA_NAGAR(?:\.git)?/?$' -and $origin -notmatch '(?i)^https://[^/]+@github\.com/fiiqbal1433-dotcom/NAMMA_NAGAR(?:\.git)?/?$') {
    throw 'Unexpected Git remote; refusing to synchronize another project.'
}
$dirty = @(GitRun @('status','--porcelain'))
if ($dirty.Count) { $dirty | Write-Host; throw 'Local work exists. No files overwritten; review and commit intentional local changes first.' }
GitRun @('fetch','origin','main')
GitRun @('merge','--ff-only','origin/main')
GitRun @('lfs','pull')
$commit = (GitRun @('rev-parse','HEAD')).Trim()
$remote = (GitRun @('rev-parse','origin/main')).Trim()
if ($commit -ne $remote) { throw 'Local commits differ from remote main; review before releasing.' }
if (@(GitRun @('status','--porcelain')).Count) { throw 'Working tree is not clean after synchronization.' }
# The current checkout is authoritative. Older build files are used only for
# the already-tested portable Python runtime and launcher scripts, not game source.
if (-not (Test-Path -LiteralPath (Join-Path $PreviousPackage 'runtime\python.exe') -PathType Leaf)) {
    $PreviousPackage = "$env:LOCALAPPDATA\Programs\NAMMA NAGAR V2"
}
RequireFile (Join-Path $PreviousPackage 'runtime\python.exe')
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Release = Join-Path $OutputRoot ("Release-" + $stamp + "-" + $commit.Substring(0,8))
if (Test-Path -LiteralPath $Release) { throw "Output already exists: $Release" }
$Package = Join-Path $Release 'Package'
$Game = Join-Path $Package 'GAME'
$Project = Join-Path $Root 'GAME_Chapter1_Story'
New-Item -ItemType Directory -Path (Join-Path $Game 'tools') -Force | Out-Null
$Exe = Join-Path $Game 'NAMMA_NAGAR.exe'
Write-Host "Source commit: $commit"
RunGodot @('--headless','--path',$Project,'--import') (Join-Path $Release 'import.log')
RunGodot @('--headless','--path',$Project,'--script','res://tools/check_graphics.gd') (Join-Path $Release 'graphics_presets.log')
RunGodot @('--headless','--path',$Project,'--export-release','NAMMA Windows',$Exe) (Join-Path $Release 'export.log')
RequireFile $Exe
RequireFile ([IO.Path]::ChangeExtension($Exe,'.pck'))
$SourceTool = Join-Path $Project 'tools\chapter_basin_ai.py'
Copy-Item -LiteralPath $SourceTool -Destination (Join-Path $Game 'tools\chapter_basin_ai.py')
$Ai = Join-Path $Package 'AI'
New-Item -ItemType Directory -Path (Join-Path $Ai 'models') -Force | Out-Null
foreach ($name in @('flood_service.py','flood_model.py','requirements.txt','models\flood_risk.xml','models\flood_risk.bin','models\flood_risk.onnx','models\metrics.json')) {
    $src = Join-Path (Join-Path $Root 'AI') $name
    RequireFile $src
    Copy-Item -LiteralPath $src -Destination (Join-Path $Ai $name)
}
CopyTree (Join-Path $PreviousPackage 'runtime') (Join-Path $Package 'runtime')
foreach ($name in @('PLAY-NAMMA-NAGAR.cmd','PLAY-Auto-Graphics.cmd','PLAY-High-Graphics.cmd','PLAY-Performance.cmd')) {
    $src = Join-Path $PreviousPackage $name
    RequireFile $src
    Copy-Item -LiteralPath $src -Destination $Package
}
$PortablePython = Join-Path $Package 'runtime\python.exe'
& $PortablePython -m pip check
CheckExit 'Portable runtime dependency check'
$Benchmark = Join-Path $Package 'Intel_AI_Benchmark.json'
& $PortablePython (Join-Path $Game 'tools\chapter_basin_ai.py') --device CPU --output $Benchmark
CheckExit 'Portable OpenVINO benchmark'
RequireFile $Benchmark
$aiResult = Get-Content -LiteralPath $Benchmark -Raw | ConvertFrom-Json
if ($aiResult.status -ne 'openvino' -or $aiResult.device -ne 'CPU') { throw 'Portable OpenVINO CPU inference failed.' }
$log = Join-Path $Release 'chapter_test.log'


$p = Start-Process -FilePath $Exe -WorkingDirectory $Game -ArgumentList @('--headless','--fixed-fps','60','--quit-after','33000','--log-file',('"{0}"' -f $log),'--','--chapter-test','--chapter-plan=2') -Wait -PassThru
if ($p.ExitCode -ne 0) { throw "Chapter test exited $($p.ExitCode)." }
RequireFile $log
if (-not (Select-String -LiteralPath $log -Pattern 'CHAPTER_TEST PASS' -Quiet) -or -not (Select-String -LiteralPath $log -Pattern 'CHAPTER_TEST_RETRY PASS' -Quiet) -or (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error' -Quiet)) {
    throw "Chapter test did not pass: $log"
}
if (@(GitRun @('status','--porcelain')).Count) { throw 'Source changed during build. Review before publishing.' }
if ((Get-FileHash -LiteralPath $SourceTool).Hash -ne (Get-FileHash -LiteralPath (Join-Path $Game 'tools\chapter_basin_ai.py')).Hash) { throw 'Packaged AI source differs from checkout.' }
$meta = [ordered]@{
    source_commit = $commit
    built_utc = [DateTime]::UtcNow.ToString('o')
    development_target = 'Intel-powered Windows x64'
    cpu = @($cpu | Select-Object Name,Manufacturer,NumberOfCores,NumberOfLogicalProcessors)
    graphics = @(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion)
    ai_benchmark = $aiResult
    chapter_test = 'headless Balanced plan and retry passed'
    visual_and_installer_validation = 'manual installation and rendered gameplay still required'
    provenance = 'Current build information only. Earlier development records remain in the source repository; this report does not certify past platform eligibility.'
    exe_sha256 = (Get-FileHash -LiteralPath $Exe -Algorithm SHA256).Hash
    pck_sha256 = (Get-FileHash -LiteralPath ([IO.Path]::ChangeExtension($Exe,'.pck')) -Algorithm SHA256).Hash
}
$meta | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $Package 'RELEASE_BUILD.json') -Encoding UTF8
@"
NAMMA NAGAR — current Windows release
Source commit: $commit
Run PLAY-NAMMA-NAGAR.cmd from this folder. Keep GAME, AI and runtime together.
Automatic, High and Performance launchers are also available.
The current development and test target is Intel Windows x64; game playback is not processor-brand locked.
See RELEASE_BUILD.json and Intel_AI_Benchmark.json for this build's measured results.
"@ | Set-Content -LiteralPath (Join-Path $Package 'README.txt') -Encoding UTF8
$Zip = Join-Path $Release 'NAMMA_NAGAR_FINAL_V2.zip'
# Use Python ZIP streaming with long Windows paths instead of Compress-Archive.
$zipScript = @'
import os, sys, zipfile
src, out = sys.argv[1:]
src = "\\\\?\\" + os.path.abspath(src)
with zipfile.ZipFile(out, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=4, allowZip64=True) as z:
    for root, dirs, files in os.walk(src):
        for name in files:
            path = os.path.join(root, name)
            z.write(path, "Package/" + os.path.relpath(path, src).replace("\\", "/"))
with zipfile.ZipFile(out) as z:
    assert z.testzip() is None, "ZIP CRC check failed"
'@
$ZipHelper = Join-Path $Release 'zip_release.py'
[IO.File]::WriteAllText($ZipHelper, $zipScript, (New-Object Text.UTF8Encoding($false)))
& $PythonExe $ZipHelper $Package $Zip
CheckExit 'ZIP creation and CRC check'
$Setup = Join-Path $Release 'NAMMA_NAGAR_Setup.exe'
& (Join-Path $PSScriptRoot 'build_release_installer.ps1') -Zip $Zip -OutputExe $Setup
RequireFile $Setup
$checkInstaller = @'
import hashlib, os, struct, sys
exe, zipname = sys.argv[1:]
with open(exe, "rb") as f:
    f.seek(-24, 2)
    n, vc, magic = struct.unpack("<qq8s", f.read(24))
    assert magic == b"NNSETUP2" and n == os.path.getsize(zipname) and vc > 0
    f.seek(-24 - vc - n, 2)
    h = hashlib.sha256()
    while n:
        b = f.read(min(n, 1024 * 1024))
        assert b
        h.update(b)
        n -= len(b)
with open(zipname, "rb") as f:
    expected = hashlib.file_digest(f, "sha256").hexdigest()
assert h.hexdigest() == expected, "Installer payload does not match ZIP"
print("Installer payload SHA256 verified:", expected)
'@
$InstallerHelper = Join-Path $Release 'check_installer.py'
[IO.File]::WriteAllText($InstallerHelper, $checkInstaller, (New-Object Text.UTF8Encoding($false)))
& $PythonExe $InstallerHelper $Setup $Zip
CheckExit 'Installer embedded ZIP verification'
$live = (GitRun @('ls-remote','origin','refs/heads/main'))
if (($live -split '\s+')[0] -ne $commit) { throw 'Remote main advanced during build; do not label this package as latest.' }
$meta['zip_sha256'] = (Get-FileHash -LiteralPath $Zip -Algorithm SHA256).Hash
$meta['installer_sha256'] = (Get-FileHash -LiteralPath $Setup -Algorithm SHA256).Hash
$meta['installer_payload_matches_zip'] = $true
$meta['remote_main_matches_source'] = $true
$meta | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $Release 'BUILD_VERIFICATION.json') -Encoding UTF8
Write-Host "BUILD OUTPUT: $Release" -ForegroundColor Green
Write-Host 'Existing installation and previous release were not overwritten. Test the new installer and rendered gameplay before uploading.'
