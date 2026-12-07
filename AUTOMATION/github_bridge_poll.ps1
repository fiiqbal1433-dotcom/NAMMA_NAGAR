param(
    [int]$IssueNumber = 0,
    [int]$MaxTasks = 2,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
. "C:\NAMMA_NAGAR\AUTOMATION\logger.ps1"

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
$logPath = New-StudioLog -WorkflowName "github_bridge"

$pyArgs = @("C:\NAMMA_NAGAR\AUTOMATION\github_bridge.py", "--max-tasks", "$MaxTasks")
if ($IssueNumber -gt 0) { $pyArgs += @("--issue", "$IssueNumber") }
if ($DryRun) { $pyArgs += "--dry-run" }

Write-StudioLog -LogPath $logPath -Message "Running GitHub bridge poll ($($pyArgs -join ' '))"
$prev = $ErrorActionPreference
$ErrorActionPreference = "Continue"
try {
    & "C:\NAMMA_NAGAR\.venv\Scripts\python.exe" @pyArgs 2>&1 | ForEach-Object { Write-StudioLog -LogPath $logPath -Message "  [bridge] $_" }
    $exitCode = $LASTEXITCODE
} finally {
    $ErrorActionPreference = $prev
}
if ($exitCode -ne 0) {
    throw "GitHub bridge poll failed with exit code $exitCode"
}
Write-StudioLog -LogPath $logPath -Message "GITHUB_BRIDGE_POLL_COMPLETE"
