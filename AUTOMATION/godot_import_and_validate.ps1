param(
    [Parameter(Mandatory = $true)][string]$ProjectDir,
    [string]$AssetGlbPath,
    [string]$TargetAssetRelPath = "assets/imported_asset.glb",
    [string]$LogPath
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "logger.ps1")
$cpus = @(Get-CimInstance Win32_Processor)
if (-not $cpus.Count -or @($cpus | Where-Object Manufacturer -ne 'GenuineIntel').Count -gt 0 -or -not [Environment]::Is64BitOperatingSystem) {
    throw 'Current project import validation requires Intel-powered Windows x64.'
}
if (-not $LogPath) { $LogPath = New-StudioLog -WorkflowName "godot_validate" }

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

New-Item -ItemType Directory -Force -Path $ProjectDir | Out-Null

if ($AssetGlbPath) {
    if (-not (Test-Path $AssetGlbPath)) {
        throw "Source GLB asset not found: $AssetGlbPath"
    }
    $destAsset = Join-Path $ProjectDir $TargetAssetRelPath
    New-Item -ItemType Directory -Force -Path (Split-Path $destAsset -Parent) | Out-Null
    Copy-Item -Path $AssetGlbPath -Destination $destAsset -Force
    Write-StudioLog -LogPath $LogPath -Message "Copied GLB asset to $destAsset"
}

$projFile = Join-Path $ProjectDir "project.godot"
if (-not (Test-Path $projFile)) {
    throw "Missing project.godot in $ProjectDir"
}

Write-StudioLog -LogPath $LogPath -Message "Running Godot headless import for $ProjectDir"
$ErrorActionPreference = "Continue"
& godot --headless --path $ProjectDir --import 2>&1 | ForEach-Object { Write-StudioLog -LogPath $LogPath -Message "  [godot-import] $_" }
$importExit = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($importExit -ne 0) {
    throw "Godot headless import failed with exit code $importExit"
}

$validateScript = Join-Path $ProjectDir "_validate_scene.gd"
$gd = @"
extends SceneTree

func _init() -> void:
	var main_path: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_path == "":
		push_error("No main_scene configured")
		quit(2)
		return
	var packed: PackedScene = ResourceLoader.load(main_path) as PackedScene
	if packed == null:
		push_error("Failed to load main_scene: " + main_path)
		quit(3)
		return
	var root: Node = packed.instantiate()
	if root == null:
		push_error("Failed to instantiate main_scene")
		quit(4)
		return
	var mesh_count: int = 0
	var light_count: int = 0
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			mesh_count += 1
		if node is Light3D:
			light_count += 1
		for child in node.get_children():
			stack.append(child)
	print("GODOT_SCENE_VALIDATED: scene=", main_path, " meshes=", mesh_count, " lights=", light_count)
	root.queue_free()
	if mesh_count < 1:
		push_error("Expected at least 1 MeshInstance3D in scene")
		quit(5)
		return
	quit(0)
"@
[System.IO.File]::WriteAllText($validateScript, $gd, $utf8NoBom)

try {
    Write-StudioLog -LogPath $LogPath -Message "Validating Godot scene instantiation & asset nodes"
    $ErrorActionPreference = "Continue"
    & godot --headless --path $ProjectDir --script "res://_validate_scene.gd" 2>&1 | ForEach-Object { Write-StudioLog -LogPath $LogPath -Message "  [godot-validate] $_" }
    $valExit = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    if ($valExit -ne 0) {
        throw "Godot scene validation failed with exit code $valExit"
    }
} finally {
    Remove-Item -Path $validateScript -Force -ErrorAction SilentlyContinue
}
