param(
    [Parameter(Mandatory = $true)][string]$ScriptPath,
    [string]$BlendOut,
    [string]$GlbOut,
    [string]$RenderPreviewOut,
    [string[]]$ExtraArgs = @()
)

$ErrorActionPreference = "Stop"
. "C:\NAMMA_NAGAR\AUTOMATION\logger.ps1"

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
$logPath = New-StudioLog -WorkflowName "chatgpt_blender"
$lockFile = $null

try {
    $lockFile = Enter-StudioLock -Scope "chatgpt_blender" -Owner "Antigravity"
    if (-not (Test-Path $ScriptPath)) {
        throw "Blender Python script not found: $ScriptPath"
    }

    $argsList = @("--background", "--python-exit-code", "1", "--python", $ScriptPath, "--")
    if ($BlendOut) { $argsList += @("--blend-out", $BlendOut) }
    if ($GlbOut) { $argsList += @("--glb-out", $GlbOut) }
    if ($RenderPreviewOut) { $argsList += @("--render-out", $RenderPreviewOut) }
    if ($ExtraArgs.Count -gt 0) { $argsList += $ExtraArgs }

    Write-StudioLog -LogPath $logPath -Message "Executing ChatGPT Blender script: $ScriptPath"
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & blender @argsList 2>&1 | ForEach-Object { Write-StudioLog -LogPath $logPath -Message "  [blender] $_" }
        $bExit = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prev
    }
    if ($bExit -ne 0) {
        throw "Blender execution failed with exit code $bExit"
    }

    if ($GlbOut) {
        if (-not (Test-Path $GlbOut)) {
            throw "Expected GLB output not created: $GlbOut"
        }
        & "C:\NAMMA_NAGAR\.venv\Scripts\python.exe" -c "import json, struct, sys; d=open(sys.argv[1],'rb').read(); m,v,l=struct.unpack('<4sII', d[:12]); assert m==b'glTF' and v==2 and l==len(d); cl,ct=struct.unpack('<I4s', d[12:20]); assert ct==b'JSON'; j=json.loads(d[20:20+cl]); print('GLB_VERIFIED:', {'bytes':len(d),'meshes':len(j.get('meshes',[])),'materials':len(j.get('materials',[])),'textures':len(j.get('textures',[])),'images':len(j.get('images',[]))})" $GlbOut
        if ($LASTEXITCODE -ne 0) {
            throw "GLB verification failed for $GlbOut"
        }
    }

    Write-StudioLog -LogPath $logPath -Message "CHATGPT_BLENDER_RUN_OK"
} finally {
    if ($lockFile) {
        Exit-StudioLock -LockFile $lockFile
    }
}
