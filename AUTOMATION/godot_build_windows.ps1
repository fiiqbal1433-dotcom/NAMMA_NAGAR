param(
    [Parameter(Mandatory = $true)][string]$ProjectDir,
    [Parameter(Mandatory = $true)][string]$OutputExePath,
    [string]$PresetName = "Windows Desktop",
    [string]$LogPath
)

$ErrorActionPreference = "Stop"
. "C:\NAMMA_NAGAR\AUTOMATION\logger.ps1"
if (-not $LogPath) { $LogPath = New-StudioLog -WorkflowName "godot_build" }

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
$outDir = Split-Path $OutputExePath -Parent
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

Write-StudioLog -LogPath $LogPath -Message "Exporting Godot Windows build ($PresetName) -> $OutputExePath"
$ErrorActionPreference = "Continue"
& godot --headless --path $ProjectDir --export-release $PresetName $OutputExePath 2>&1 | ForEach-Object { Write-StudioLog -LogPath $LogPath -Message "  [godot-export] $_" }
$expExit = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($expExit -ne 0) {
    throw "Godot export failed with exit code $expExit"
}
if (-not (Test-Path $OutputExePath)) {
    throw "Exported executable missing: $OutputExePath"
}
$size = (Get-Item $OutputExePath).Length
Write-StudioLog -LogPath $LogPath -Message "GODOT_BUILD_OK: $OutputExePath ($size bytes)"
