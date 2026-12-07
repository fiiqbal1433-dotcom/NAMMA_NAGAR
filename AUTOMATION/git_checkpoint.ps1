param(
    [Parameter(Mandatory = $true)][string]$Message,
    [string]$RepoDir = "C:\NAMMA_NAGAR",
    [string]$LogPath
)

$ErrorActionPreference = "Stop"
. "C:\NAMMA_NAGAR\AUTOMATION\logger.ps1"
if (-not $LogPath) { $LogPath = New-StudioLog -WorkflowName "git_checkpoint" }

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
Set-Location $RepoDir

$locks = Get-ChildItem "C:\NAMMA_NAGAR\AUTOMATION\locks" -Filter "*.lock" -ErrorAction SilentlyContinue
if ($locks) {
    throw "Cannot create Git checkpoint while edit locks are active: $($locks.Name -join ', ')"
}

$status = git status --porcelain
if (-not $status) {
    Write-StudioLog -LogPath $LogPath -Message "Working tree clean; no checkpoint commit needed."
    exit 0
}

git add -A
if ($LASTEXITCODE -ne 0) { throw "git add failed" }

git commit -m $Message
if ($LASTEXITCODE -ne 0) { throw "git commit failed" }

$rev = git rev-parse --short HEAD
Write-StudioLog -LogPath $LogPath -Message "GIT_CHECKPOINT_OK: commit=$rev message='$Message'"
