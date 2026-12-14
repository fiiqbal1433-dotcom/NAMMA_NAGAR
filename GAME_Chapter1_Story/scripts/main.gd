extends Node3D
## Game loop: BRIEFING -> PLANNING (live AI heatmap) -> STORM -> REPORT -> next day ... -> ENDING.
## Dev flags:
##   godot --path GAME -- --shot-dir=C:/some/dir   auto-plays Day 1, saves planning/storm/report.png, quits
##   godot --headless --path GAME -- --sim=none|greedy   plays all 7 days at 8x speed, prints one JSON line
##     per day plus the ending, quits. "greedy" spends the budget on the AI's highest-risk tiles.

const Ward = preload("res://scripts/ward.gd")
const WardView = preload("res://scripts/ward_view.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const FloodAI = preload("res://scripts/flood_ai.gd")
const Hud = preload("res://scripts/hud.gd")
const Storm = preload("res://scripts/storm.gd")
const Days = preload("res://scripts/days.gd")
const Citizens = preload("res://scripts/citizens.gd")

enum Phase { BRIEFING, PLANNING, STORM, REPORT, ENDING }

const CALM := {"sun": 1.0, "ambient": 0.4, "bg": Color("26324a"), "fog": Color("8fa3bf"),
	"fog_density": 0.004, "saturation": 1.1, "storm": 0.0}
const STORMY := {"sun": 0.22, "ambient": 0.2, "bg": Color("0b0f17"), "fog": Color("2c3646"),
	"fog_density": 0.022, "saturation": 0.75, "storm": 1.0}

var ward: Ward
var view: WardView
var rig: CameraRig
var ai: FloodAI
var hud: Hud
var storm: Storm
var citizens: Citizens
var phase := Phase.BRIEFING
var day_index := 0
var scores: Array[float] = []
var tool := ""
var risk := PackedFloat32Array()
var heat_on := true
var _env: Environment
var _sun: DirectionalLight3D
var _rain: GPUParticles3D
var _hover_tile := Vector2i(-1, -1)
var _last_source := ""
var _last_ms := 0.0
var _shot_dir := ""
var _shot_stage := 0
var _storm_level := 0.0
var _sim := ""
var _sim_planned := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			_shot_dir = arg.get_slice("=", 1)
		elif arg.begins_with("--sim="):
			_sim = arg.get_slice("=", 1)
			Engine.time_scale = 8.0

	_build_environment()
	ward = Ward.new(7)
	view = WardView.new()
	add_child(view)
	view.build(ward)
	view.set_heat_visible(heat_on)

	rig = CameraRig.new()
	rig.position = Vector3(Ward.SIZE / 2.0, 0, Ward.SIZE / 2.0)
	add_child(rig)

	storm = Storm.new()
	storm.ward = ward
	add_child(storm)
	storm.progress.connect(_on_storm_progress)
	storm.finished.connect(_on_storm_finished)

	citizens = Citizens.new()
	add_child(citizens)
	citizens.setup(ward, view)

	hud = Hud.new()
	add_child(hud)
	hud.tool_selected.connect(_on_tool_selected)
	hud.device_requested.connect(func(d): ai.set_device(d))
	hud.storm_requested.connect(_start_storm)
	hud.center_confirmed.connect(_on_center_confirmed)

	ai = FloodAI.new()
	add_child(ai)
	ai.risk_ready.connect(_on_risk)
	ai.status_changed.connect(_on_ai_status)

	_begin_day(0)


# ---------------------------------------------------------------- day flow

func _day() -> Dictionary:
	return Days.DAYS[day_index]


func _begin_day(index: int) -> void:
	day_index = index
	ward.begin_day(_day(), index)
	_set_phase(Phase.BRIEFING)
	var d := _day()
	hud.show_center(d.title, "[b]%s:[/b] [i]\"%s\"[/i]\n\n[b]Goal:[/b] %s\n\nRain forecast [b]%d mm/hr[/b] · Budget [b]Rs %.1f lakh[/b]" % [
		d.who, d.line, d.goal, int(d.rain), ward.budget], "Start planning")
	view.set_water(PackedFloat32Array())
	view.show_route(storm.route(false), true)
	citizens.reset_day()
	_sim_planned = false
	_refresh()
	if _shot_dir != "" or _sim != "":
		_on_center_confirmed()


func _on_center_confirmed() -> void:
	match phase:
		Phase.BRIEFING:
			hud.hide_center()
			_set_phase(Phase.PLANNING)
		Phase.REPORT:
			hud.hide_center()
			ward.end_day()
			if day_index + 1 < Days.DAYS.size():
				_begin_day(day_index + 1)
			else:
				_show_ending()
		Phase.ENDING:
			get_tree().reload_current_scene()


func _start_storm() -> void:
	if phase != Phase.PLANNING:
		return
	_set_phase(Phase.STORM)
	view.set_heat_visible(false)
	view.show_route([], true)
	_weather(true)
	storm.start(ward, view, risk, _day())  # the AI's forecast is frozen for scoring
	# Kavya's walk uses the same peak-flood route the report scores; if none, she walks until the water stops her.
	var path := storm.route(true)
	if path.is_empty():
		for p in storm.route(false):
			if storm.peak[ward.idx(p.x, p.y)] > Storm.FLOODED:
				break
			path.append(p)
	citizens.start_kavya(path)


func _on_storm_progress(f: float) -> void:
	hud.set_storm_progress(f)
	citizens.set_flood(storm.depth, Storm.FLOODED)
	if f > 0.62 and _shot_stage == 2:
		_shot_stage = 3
		_shot("storm.png")


func _on_storm_finished(r: Dictionary) -> void:
	_weather(false)
	scores.append(r.score)
	_set_phase(Phase.REPORT)
	view.show_route(r.kavya_path, r.kavya_ok)
	var agreement := "%.0f%% of tiles" % r.agreement if r.agreement >= 0.0 else "n/a"
	var last := day_index + 1 >= Days.DAYS.size()
	hud.show_center("%s: Report" % _day().title, (
		"[b]Kavya:[/b] %s\n[b]Homes and shops flooded:[/b] %d\n[b]Roads under water:[/b] %d  (Raju loses ~%.1f hours of work)\n"
		+ "[b]Citizens stranded by water:[/b] %d of %d\n"
		+ "[b]Spent today:[/b] Rs %.1f lakh · [b]Left:[/b] Rs %.1f lakh\n\n"
		+ "[b]AI forecast matched reality on:[/b] %s\n[b]Day score:[/b] %d / 100") % [
		r.kavya, r.homes, r.roads, r.raju_hours, citizens.stranded_count(), Citizens.WALKERS,
		r.spent, ward.budget, agreement, roundi(r.score)],
		"See the ending" if last else "Next day")
	if _sim != "":
		print(JSON.stringify({"sim": _sim, "day": day_index + 1, "score": roundi(r.score), "homes": r.homes,
			"roads": r.roads, "kavya": r.kavya, "stranded": citizens.stranded_count(),
			"spent": r.spent, "budget_left": snappedf(ward.budget, 0.1), "agreement": roundi(r.agreement),
			"actions": ward.actions.size()}))
		_on_center_confirmed.call_deferred()
	if _shot_stage == 3:
		_shot_stage = 4
		await get_tree().create_timer(0.4).timeout
		await _shot("report.png")
		get_tree().quit()


func _show_ending() -> void:
	var total := 0.0
	for s in scores:
		total += s
	total /= maxf(1.0, scores.size())
	var e := Days.ending_for(total)
	_set_phase(Phase.ENDING)
	hud.show_center(e.title, "%s\n\n[b]Average score:[/b] %d / 100 over %d monsoon days." % [e.text, roundi(total), scores.size()], "Play again")
	if _sim != "":
		print(JSON.stringify({"sim": _sim, "ending": e.title, "average": roundi(total)}))
		get_tree().quit()


func _set_phase(p: int) -> void:
	phase = p
	hud.set_phase(p == Phase.PLANNING, p == Phase.STORM)
	if p == Phase.PLANNING:
		tool = ""
		view.set_heat_visible(heat_on)
	_update_cursor()


# ---------------------------------------------------------------- AI

func _refresh() -> void:
	hud.set_status(_day().title, ward.rain, ward.budget)
	view.refresh_actions()
	ai.request_risk(ward)


func _on_risk(r: PackedFloat32Array, ms: float, source: String) -> void:
	if phase == Phase.STORM:
		return  # forecast is frozen once the storm starts
	risk = r
	citizens.set_risk(r)
	_last_ms = ms
	_last_source = source + (" · confidence LOW" if _day().get("low_confidence", false) else "")
	view.set_heat(risk)
	hud.set_ai(_last_source, ms, ai.info)
	_update_hover()
	if _sim != "" and phase == Phase.PLANNING and source.begins_with("OpenVINO"):
		if not _sim_planned:
			_sim_planned = true
			if _sim == "greedy":
				_sim_plan(r)
				_refresh()  # storm starts on the re-scored forecast
				return
		_start_storm()
		return
	if _shot_dir != "" and _shot_stage == 0 and source.begins_with("OpenVINO") and phase == Phase.PLANNING:
		_shot_stage = 1
		await _shot("planning.png")
		_shot_stage = 2
		_start_storm()


## Sim strategy: spend on "savable" tiles (AI risk nearest 0.6, not the hopeless lake edge),
## spaced apart; long-term fixes while money allows.
func _sim_plan(r: PackedFloat32Array) -> void:
	var order: Array = range(Ward.N).filter(func(i): return ward.kind[i] != Ward.Kind.LAKE and r[i] > 0.4)
	order.sort_custom(func(a, b): return absf(r[a] - 0.6) < absf(r[b] - 0.6))
	# Kavya's route first (the Day 1 goal); a real player protects it before anything else.
	var route: Array = []
	for p in storm.route(false):
		var i: int = ward.idx(p.x, p.y)
		if r[i] > 0.4:
			route.append(i)
	order = route + order
	for i in order:
		if ward.budget < 0.5:
			break
		var x: int = i % Ward.SIZE
		var z: int = i / Ward.SIZE
		var crowded := false
		for a in ward.actions:
			if absi(a.x - x) <= 2 and absi(a.z - z) <= 2:
				crowded = true
				break
		if crowded:
			continue
		var id := "garden" if ward.budget >= 8.0 else ("desilt" if ward.budget >= 2.0 else "sandbag")
		ward.place(id, x, z)


func _on_ai_status(info: Dictionary) -> void:
	hud.set_devices(info)
	hud.set_ai(_last_source, _last_ms, info)
	if phase != Phase.STORM:
		ai.request_risk(ward)


# ---------------------------------------------------------------- input

func _on_tool_selected(id: String) -> void:
	tool = id
	_update_cursor()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB and _sim == "":
		get_tree().change_scene_to_file("res://scenes/street.tscn")   # back to the street
		return
	if event is InputEventMouseMotion:
		var t := _pick_tile(event.position)
		if t != _hover_tile:
			_hover_tile = t
			_update_cursor()
			_update_hover()
	elif event is InputEventMouseButton and event.pressed and phase == Phase.PLANNING:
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
			KEY_SPACE:
				_start_storm()
			KEY_H:
				heat_on = not heat_on
				if phase == Phase.PLANNING or phase == Phase.REPORT:
					view.set_heat_visible(heat_on)
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
				if OS.is_debug_build() and phase == Phase.PLANNING:  # dev-only rain tweak
					ward.rain = clampf(ward.rain + (10.0 if event.keycode == KEY_BRACKETRIGHT else -10.0), 0.0, 120.0)
					_refresh()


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
	if phase == Phase.PLANNING:
		view.show_cursor(_hover_tile.x, _hover_tile.y, radius)
	else:
		view.show_cursor(-1, -1, 0)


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
	hud.set_hover("Tile (%d, %d) · %s\nForecast flood risk: %d%%\nDrain %.0f%% clear · Waste %.0f%% · Paved %.0f%%\nElevation %+.2f · Inflow %.0f%%" % [
		t.x, t.y, Ward.Kind.keys()[ward.kind[i]].capitalize(), roundi(risk[i] * 100),
		e.drain[i] * 100, e.waste[i] * 100, e.paved[i] * 100, ward.elevation[i], ward.inflow[i] * 100])


# ---------------------------------------------------------------- look

func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = CALM.bg
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("9fb3c8")
	_env.ambient_light_energy = CALM.ambient
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.1
	_env.ssao_enabled = true
	_env.glow_enabled = true  # lit windows and Kavya's marker bloom in the storm
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.04
	_env.fog_enabled = true
	_env.fog_light_color = CALM.fog
	_env.fog_density = CALM.fog_density
	# Shader global "storm" (project.godot [shader_globals]): 0 = calm, 1 = full storm.
	RenderingServer.global_shader_parameter_set("storm", 0.0)
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50, -30, 0)
	_sun.light_color = Color("ffe2b8")
	_sun.light_energy = CALM.sun
	_sun.shadow_enabled = true
	add_child(_sun)

	_rain = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(Ward.SIZE * 0.6, 0.5, Ward.SIZE * 0.6)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -10, 0)
	_rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.025, 0.55, 0.025)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.75, 0.85, 1.0, 0.45)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	_rain.draw_pass_1 = drop
	_rain.amount = 4000
	_rain.lifetime = 0.9
	_rain.visibility_aabb = AABB(Vector3(-25, -30, -25), Vector3(50, 40, 50))
	_rain.position = Vector3(Ward.SIZE / 2.0, 18, Ward.SIZE / 2.0)
	_rain.emitting = false
	add_child(_rain)


func _weather(stormy: bool) -> void:
	var to: Dictionary = STORMY if stormy else CALM
	_rain.emitting = stormy
	var tw := create_tween().set_parallel()
	tw.tween_property(_sun, "light_energy", to.sun, 1.5)
	tw.tween_property(_env, "ambient_light_energy", to.ambient, 1.5)
	tw.tween_property(_env, "background_color", to.bg, 1.5)
	tw.tween_property(_env, "fog_light_color", to.fog, 1.5)
	tw.tween_property(_env, "fog_density", to.fog_density, 1.5)
	# track the value ourselves: global_shader_parameter_get() returns null under --headless
	tw.tween_method(func(v): _storm_level = v; RenderingServer.global_shader_parameter_set("storm", v),
			_storm_level, to.storm, 1.5)
	if stormy:
		_lightning()


## Random lightning while the storm runs: a hard white flash, then back to storm light.
func _lightning() -> void:
	while phase == Phase.STORM:
		await get_tree().create_timer(randf_range(1.5, 4.0)).timeout
		if phase != Phase.STORM:
			return
		var flash := create_tween()
		flash.tween_property(_sun, "light_energy", 3.5, 0.04)
		flash.tween_property(_sun, "light_energy", STORMY.sun, 0.12)
		flash.tween_property(_sun, "light_energy", 2.2, 0.05)
		flash.tween_property(_sun, "light_energy", STORMY.sun, 0.3)


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot_dir.path_join(file))
