# Shared logging and edit-lock helpers for NAMMA NAGAR automation.

function New-StudioLog {
    param(
        [string]$WorkflowName = "studio"
    )
    $logDir = "C:\NAMMA_NAGAR\AUTOMATION\logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $logPath = Join-Path $logDir "${WorkflowName}_${stamp}.log"
    "[$((Get-Date).ToString('o'))] LOG_START workflow=$WorkflowName" | Out-File -FilePath $logPath -Encoding UTF8
    return $logPath
}

function Write-StudioLog {
    param(
        [Parameter(Mandatory = $true)][string]$LogPath,
        [Parameter(Mandatory = $true)][string]$Message,
        [ValidateSet("INFO", "WARN", "ERROR")][string]$Level = "INFO"
    )
    $line = "[$((Get-Date).ToString('o'))] [$Level] $Message"
    $line | Out-File -FilePath $LogPath -Append -Encoding UTF8
    Write-Output $line
}

function Enter-StudioLock {
    param(
        [Parameter(Mandatory = $true)][string]$Scope,
        [string]$Owner = "Antigravity"
    )
    $lockDir = "C:\NAMMA_NAGAR\AUTOMATION\locks"
    New-Item -ItemType Directory -Force -Path $lockDir | Out-Null
    $safeScope = ($Scope -replace '[^a-zA-Z0-9_-]', '_')
    $lockFile = Join-Path $lockDir "$safeScope.lock"
    if (Test-Path $lockFile) {
        $existing = Get-Content $lockFile -Raw
        throw "Active edit lock detected at $lockFile : $existing"
    }
    $payload = @{
        scope = $Scope
        owner = $Owner
        pid = $PID
        acquired_at = (Get-Date).ToString("o")
    } | ConvertTo-Json -Compress
    Set-Content -Path $lockFile -Value $payload -Encoding UTF8
    return $lockFile
}

function Exit-StudioLock {
    param(
        [Parameter(Mandatory = $true)][string]$LockFile
    )
    if ($LockFile -and (Test-Path $LockFile)) {
        Remove-Item -Path $LockFile -Force -ErrorAction SilentlyContinue
    }
}
