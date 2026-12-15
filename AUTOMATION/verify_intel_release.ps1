param(
    [string]$PythonExe,
    [string]$InstalledExe,
    [string]$GodotExe,
    [switch]$ImportProject,
    [string]$PackageZip
)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $PythonExe) {
    $PythonExe = Join-Path $Root '.venv\Scripts\python.exe'
}
$Cpu = @(Get-CimInstance Win32_Processor)
if (-not $Cpu.Count -or @($Cpu | Where-Object Manufacturer -ne 'GenuineIntel').Count -gt 0) {
    throw 'Validation requires an actual Intel-powered Windows PC.'
}
if (-not [Environment]::Is64BitOperatingSystem) { throw 'Windows x64 is required.' }
if (-not (Test-Path -LiteralPath $PythonExe -PathType Leaf)) {
    throw 'Python environment missing; use -PythonExe with the current Intel environment.'
}
$PythonExe = (Resolve-Path -LiteralPath $PythonExe).Path
$Evidence = Join-Path $env:LOCALAPPDATA ('NAMMA_NAGAR\validation\' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff'))
New-Item -ItemType Directory -Path $Evidence -Force -ErrorAction Stop | Out-Null
$Project = Join-Path $Root 'GAME_Chapter1_Story'
$Tool = Join-Path $Project 'tools\chapter_basin_ai.py'
$Report = [ordered]@{
    timestamp_utc = [DateTime]::UtcNow.ToString('o')
    processor = @($Cpu | Select-Object Name, Manufacturer, NumberOfCores, NumberOfLogicalProcessors)
    graphics = @(Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion)
    windows = Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber
    source_import = 'not run'
    installed_chapter = 'not run'
    installed_tool_matches_source = 'not checked'
    rendered_gameplay = 'manual check required'
    fps = 'not measured'
    package_inspection = 'not run'
}
try {
    $Report['source_commit'] = (& git -C $Root rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0) { throw 'Cannot identify the source commit.' }
    $Report['working_tree_status'] = @(& git -C $Root status --porcelain)
    if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect Git working tree.' }
    $Report['source_tool_sha256'] = (Get-FileHash -LiteralPath $Tool -Algorithm SHA256).Hash
    $Tracked = @(& git -C $Root -c core.quotepath=false ls-files)
    if ($LASTEXITCODE -ne 0) { throw 'Cannot enumerate tracked files.' }
    $TextExtensions = '\.(md|txt|json|log|cfg|ini|gd|py|ps1|cmd|bat|iss|tscn|tres|godot|xml|csv|ya?ml|toml|html|js|shader|gdshader)$'
    $HardwarePattern = '(?i)\bRyzen\b|7445HS|RTX\s*4050|Radeon\s*740M'
    $ReferencePaths = @()
    $Unread = @()
    $Count = 0
    foreach ($Relative in $Tracked) {
        $File = Join-Path $Root $Relative
        if ($Relative -notmatch $TextExtensions -and $Relative -notmatch '(^|/)\.(gitignore|gitattributes)$') { continue }
        try {
            $Count++
            if (Select-String -LiteralPath $File -Pattern $HardwarePattern -Quiet -ErrorAction Stop) { $ReferencePaths += $Relative }
        } catch { $Unread += $Relative }
    }
    $Report['tracked_file_count'] = $Tracked.Count
    $Report['text_files_scanned'] = $Count
    $Report['historical_or_hardware_reference_paths'] = $ReferencePaths
    $Report['text_scan_unreadable'] = $Unread
    # References are reported, not removed or reclassified as Intel evidence.
    & $PythonExe -m pip check
    if ($LASTEXITCODE -ne 0) { throw 'Dependency check failed.' }
    $Report['dependency_check'] = 'pass'
    $Basin = Join-Path $Evidence 'basin_cpu.json'
    & $PythonExe $Tool --device CPU --output $Basin
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Basin)) { throw 'New AI benchmark did not complete.' }
    $Ai = Get-Content -LiteralPath $Basin -Raw | ConvertFrom-Json
    if ($Ai.status -ne 'openvino' -or $Ai.device -ne 'CPU') { throw 'OpenVINO CPU inference was not verified.' }
    $Report['fresh_basin_cpu_result'] = $Ai
    if ($ImportProject) {
        if (-not $GodotExe -or -not (Test-Path -LiteralPath $GodotExe -PathType Leaf)) {
            throw 'Specify the installed Godot console executable with -GodotExe.'
        }
        $GodotExe = (Resolve-Path -LiteralPath $GodotExe).Path
        $ImportLog = Join-Path $Evidence 'godot_import.log'
        $Import = Start-Process -FilePath $GodotExe -ArgumentList @('--headless','--path',('"{0}"' -f $Project),'--import','--log-file',('"{0}"' -f $ImportLog)) -WorkingDirectory $Project -Wait -PassThru
        if ($Import.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $ImportLog)) { throw 'Source import failed.' }
        if (Select-String -LiteralPath $ImportLog -Pattern 'SCRIPT ERROR|Parse Error' -Quiet) { throw 'Source import logged script errors.' }
        $Report['source_import'] = 'pass'
    }
    if ($InstalledExe) {
        $InstalledExe = (Resolve-Path -LiteralPath $InstalledExe).Path
        $Game = Split-Path -Parent $InstalledExe
        $Package = Split-Path -Parent $Game
        $InstalledTool = Join-Path $Game 'tools\chapter_basin_ai.py'
        foreach ($Required in @([IO.Path]::ChangeExtension($InstalledExe,'.pck'), $InstalledTool, (Join-Path $Package 'runtime\python.exe'), (Join-Path $Package 'AI\flood_service.py'))) {
            if (-not (Test-Path -LiteralPath $Required -PathType Leaf)) { throw "Installed dependency missing: $Required" }
        }
        $Report['installed_exe_sha256'] = (Get-FileHash -LiteralPath $InstalledExe -Algorithm SHA256).Hash
        $Report['installed_pck_sha256'] = (Get-FileHash -LiteralPath ([IO.Path]::ChangeExtension($InstalledExe,'.pck')) -Algorithm SHA256).Hash
        $Report['installed_tool_matches_source'] = ((Get-FileHash -LiteralPath $InstalledTool -Algorithm SHA256).Hash -eq $Report['source_tool_sha256'])
        $Log = Join-Path $Evidence 'installed_balanced.log'
        $Run = Start-Process -FilePath $InstalledExe -ArgumentList @('--headless','--fixed-fps','60','--quit-after','33000','--log-file',('"{0}"' -f $Log),'--','--chapter-test','--chapter-plan=2') -WorkingDirectory $Game -Wait -PassThru
        $Report['installed_exit_code'] = $Run.ExitCode
        if ($Run.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $Log)) { throw 'Installed game test failed.' }
        if (-not (Select-String -LiteralPath $Log -Pattern 'CHAPTER_TEST PASS' -Quiet) -or -not (Select-String -LiteralPath $Log -Pattern 'CHAPTER_TEST_RETRY PASS' -Quiet)) { throw 'Chapter or retry PASS marker missing.' }
        $Report['installed_chapter'] = 'headless Balanced plan and retry pass'
    }
    if ($PackageZip) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $PackageZip = (Resolve-Path -LiteralPath $PackageZip).Path
        $Report['package_sha256'] = (Get-FileHash -LiteralPath $PackageZip -Algorithm SHA256).Hash
        $Zip = [IO.Compression.ZipFile]::OpenRead($PackageZip)
        try {
            $ZipMatches = @()
            $Opaque = @()
            $ZipTextCount = 0
            foreach ($Entry in $Zip.Entries) {
                if ($Entry.FullName -match $HardwarePattern) { $ZipMatches += $Entry.FullName }
                if ($Entry.FullName -notmatch $TextExtensions) {
                    if ($Entry.FullName -match '\.(exe|pck|zip|dll|glb|7z)$') { $Opaque += $Entry.FullName }
                    continue
                }
                $ZipTextCount++
                $Reader = [IO.StreamReader]::new($Entry.Open())
                try {
                    while (-not $Reader.EndOfStream) {
                        if ($Reader.ReadLine() -match $HardwarePattern) { $ZipMatches += $Entry.FullName; break }
                    }
                } finally { $Reader.Dispose() }
            }
            $Report['package_entry_count'] = $Zip.Entries.Count
            $Report['package_text_count'] = $ZipTextCount
            $Report['package_reference_paths'] = @($ZipMatches | Sort-Object -Unique)
            $Report['package_opaque_entries'] = $Opaque
            $Report['package_inspection'] = 'outer ZIP text scanned; nested archives and binaries not decoded'
        } finally { $Zip.Dispose() }
    }
    $Report['status'] = 'requested automated checks completed'
} catch {
    $Report['status'] = 'failed'
    $Report['error'] = $_.Exception.Message
    throw
} finally {
    $Report | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $Evidence 'validation.json') -Encoding UTF8
    Write-Host "Evidence directory: $Evidence"
}
