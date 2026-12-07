extends Node3D
## Planning-phase prototype: ward + live AI heatmap + actions with a budget.
## Dev flag:  godot --path GAME -- --screenshot=C:/path/shot.png   (saves a frame once the heatmap is in, then quits)

const Ward = preload("res://scripts/ward.gd")
const WardView = preload("res://scripts/ward_view.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const FloodAI = preload("res://scripts/flood_ai.gd")
const Hud = preload("res://scripts/hud.gd")

var ward: Ward
var view: WardView
var rig: CameraRig
var ai: FloodAI
var hud: Hud
var tool := ""
var risk := PackedFloat32Array()
var heat_on := true
var _hover_tile := Vector2i(-1, -1)
var _screenshot_path := ""
var _last_source := ""
var _last_ms := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_screenshot_path = arg.get_slice("=", 1)

	_build_environment()
	ward = Ward.new(7)
	view = WardView.new()
	add_child(view)
	view.build(ward)
	view.set_heat_visible(heat_on)

	rig = CameraRig.new()
	rig.position = Vector3(Ward.SIZE / 2.0, 0, Ward.SIZE / 2.0)
	add_child(rig)

	hud = Hud.new()
	add_child(hud)
	hud.tool_selected.connect(_on_tool_selected)
	hud.device_requested.connect(func(d): ai.set_device(d))

	ai = FloodAI.new()
	add_child(ai)
	ai.risk_ready.connect(_on_risk)
	ai.status_changed.connect(_on_ai_status)

	_refresh()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b2433")  # pre-monsoon dusk; storm/sunrise grading comes in the art pass
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9fb3c8")
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)


func _refresh() -> void:
	hud.set_status("Day 1 · First Rain", ward.rain, ward.budget)
	view.refresh_actions()
	ai.request_risk(ward)


func _on_risk(r: PackedFloat32Array, ms: float, source: String) -> void:
	risk = r
	_last_ms = ms
	_last_source = source
	view.set_heat(risk)
	hud.set_ai(source, ms, ai.info)
	_update_hover()
	if _screenshot_path != "" and source.begins_with("OpenVINO"):
		_take_screenshot()


func _on_tool_selected(id: String) -> void:
	tool = id
	_update_cursor()


func _on_ai_status(info: Dictionary) -> void:
	hud.set_devices(info)
	hud.set_ai(_last_source, _last_ms, info)
	ai.request_risk(ward)  # re-run on the new device / after reconnect


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var t := _pick_tile(event.position)
		if t != _hover_tile:
			_hover_tile = t
			_update_cursor()
			_update_hover()
	elif event is InputEventMouseButton and event.pressed:
		var t := _pick_tile(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT and tool != "":
			var err := ward.place(tool, t.x, t.y)
			if err == "":
				_refresh()
			else:
				hud.toast(err, Color("ff8a80"))
		elif event.button_index == MOUSE_BUTTON_RIGHT and ward.remove_at(t.x, t.y):
			_refresh()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_BRACKETLEFT:
				ward.rain = maxf(0.0, ward.rain - 10.0); _refresh()
			KEY_BRACKETRIGHT:
				ward.rain = minf(120.0, ward.rain + 10.0); _refresh()
			KEY_H:
				heat_on = not heat_on; view.set_heat_visible(heat_on)


func _pick_tile(screen_pos: Vector2) -> Vector2i:
	var cam := rig.camera
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var p := from + dir * (-from.y / dir.y)  # ground plane y = 0
	return Vector2i(floori(p.x), floori(p.z))


func _update_cursor() -> void:
	var radius: int = Ward.ACTIONS[tool].radius if tool != "" else 0
	view.show_cursor(_hover_tile.x, _hover_tile.y, radius)


func _update_hover() -> void:
	var t := _hover_tile
	if not ward.in_bounds(t.x, t.y) or risk.size() != Ward.N:
		hud.set_hover("")
		return
	var i := ward.idx(t.x, t.y)
	if ward.kind[i] == Ward.Kind.LAKE:
		hud.set_hover("Lake")
		return
	var e := ward.effective()
	hud.set_hover("Tile (%d, %d) · %s\nFlood risk: %d%%\nDrain %.0f%% clear · Waste %.0f%% · Paved %.0f%%\nElevation %+.2f · Inflow %.0f%%" % [
		t.x, t.y, Ward.Kind.keys()[ward.kind[i]].capitalize(), roundi(risk[i] * 100),
		e.drain[i] * 100, e.waste[i] * 100, e.paved[i] * 100, ward.elevation[i], ward.inflow[i] * 100])


func _take_screenshot() -> void:
	var path := _screenshot_path
	_screenshot_path = ""
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
