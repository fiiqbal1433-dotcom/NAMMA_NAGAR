param(
    [Parameter(Mandatory = $true)][string]$PackagePath,
    [string]$TargetDir = "C:\NAMMA_NAGAR\IMPORTS\chatgpt\staging",
    [switch]$ApplyToWorkspace,
    [switch]$RunTests
)

$ErrorActionPreference = "Stop"
. "C:\NAMMA_NAGAR\AUTOMATION\logger.ps1"

$logPath = New-StudioLog -WorkflowName "chatgpt_import"
$lockFile = $null

$blockedPatterns = @(
    '(^|[\\/])\.env($|\.)',
    '(^|[\\/])\.git([\\/]|$)',
    '(^|[\\/])\.venv([\\/]|$)',
    '\.(pem|key|pfx|p12)$',
    '(secret|credential|token|api_key)'
)

$allowedRoots = @("GAME/", "AI/", "ART/", "ASSETS/", "DOCUMENTATION/", "AUTOMATION/", "TESTS/")

try {
    $lockFile = Enter-StudioLock -Scope "chatgpt_import" -Owner "Antigravity"
    Write-StudioLog -LogPath $logPath -Message "Inspecting ChatGPT package: $PackagePath"

    if (-not (Test-Path $PackagePath)) {
        throw "Package not found: $PackagePath"
    }

    $pkgName = [IO.Path]::GetFileNameWithoutExtension($PackagePath)
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $stageDir = Join-Path $TargetDir "${pkgName}_${stamp}"
    New-Item -ItemType Directory -Force -Path $stageDir | Out-Null

    if ($PackagePath.ToLower().EndsWith(".zip")) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [System.IO.Compression.ZipFile]::OpenRead($PackagePath)
        try {
            foreach ($entry in $zip.Entries) {
                $rel = $entry.FullName -replace '\\', '/'
                if ($rel -match '(^|/)\.\.(/|$)' -or $rel.StartsWith('/')) {
                    throw "Unsafe path traversal entry blocked: $rel"
                }
                foreach ($pat in $blockedPatterns) {
                    if ($rel -imatch $pat) {
                        throw "Blocked sensitive/protected entry in ZIP: $rel (matched $pat)"
                    }
                }
            }
            [System.IO.Compression.ZipFile]::ExtractToDirectory($PackagePath, $stageDir)
        } finally {
            $zip.Dispose()
        }
    } else {
        $fname = Split-Path $PackagePath -Leaf
        foreach ($pat in $blockedPatterns) {
            if ($fname -imatch $pat) {
                throw "Blocked sensitive/protected file name: $fname"
            }
        }
        Copy-Item -Path $PackagePath -Destination (Join-Path $stageDir $fname) -Force
    }

    $stagedFiles = Get-ChildItem -Path $stageDir -Recurse -File
    Write-StudioLog -LogPath $logPath -Message "Staged $($stagedFiles.Count) file(s) in $stageDir"

    if ($ApplyToWorkspace) {
        foreach ($f in $stagedFiles) {
            $rel = $f.FullName.Substring($stageDir.Length).TrimStart('\', '/') -replace '\\', '/'
            $allowed = $false
            foreach ($prefix in $allowedRoots) {
                if ($rel.StartsWith($prefix)) { $allowed = $true; break }
            }
            if (-not $allowed) {
                throw "Refusing to apply file outside allowed studio folders ($($allowedRoots -join ', ')): $rel"
            }
            $dest = Join-Path "C:\NAMMA_NAGAR" ($rel -replace '/', '\')
            New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent) | Out-Null
            Copy-Item -Path $f.FullName -Destination $dest -Force
            Write-StudioLog -LogPath $logPath -Message "Applied to workspace: $rel"
        }
    }

    if ($RunTests) {
        $prev = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            & "C:\NAMMA_NAGAR\.venv\Scripts\pytest.exe" "C:\NAMMA_NAGAR\TESTS" -v 2>&1 | ForEach-Object { Write-StudioLog -LogPath $logPath -Message "  [pytest] $_" }
            $ptExit = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prev
        }
        if ($ptExit -ne 0) {
            throw "pytest verification failed after import (exit $ptExit)"
        }
    }

    $manifest = @{
        package = $PackagePath
        staged_dir = $stageDir
        file_count = $stagedFiles.Count
        applied_to_workspace = [bool]$ApplyToWorkspace
        log = $logPath
    }
    $manifestPath = Join-Path $stageDir "IMPORT_MANIFEST.json"
    $manifest | ConvertTo-Json -Depth 4 | Set-Content -Path $manifestPath -Encoding UTF8
    Write-StudioLog -LogPath $logPath -Message "CHATGPT_IMPORT_OK: $manifestPath"
} finally {
    if ($lockFile) {
        Exit-StudioLock -LockFile $lockFile
    }
}
