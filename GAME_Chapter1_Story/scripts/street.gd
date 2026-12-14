extends Node3D
## Ground-level third-person slice: one Bengaluru street built from the Blender street kit.
## Street runs along X (-32..32). Road centred on z=0 (7 m), open drains at |z|=3.9,
## footpaths at |z|=5.3, buildings beyond |z|>6.5. Kit fronts face +Z.
##
## Simulation link: the street IS ward road row 18 (ward.gd, 4 m per tile, street x=-32 -> tile 6).
## Tiles 9..13 are the low-lying stretch. Five jobs on the street (street_jobs.gd) each place a real
## ward action on one of those tiles when finished (E); the AI (OpenVINO via flood_ai.gd, or the
## labelled fallback rule) re-scores the ward, and the floodwater height follows the new risk.
##
##   godot --path GAME -- --shot=C:/dir/a.png [--at=x,z,yaw] [--shot-time=s] [--walk=x,y]
##                        [--jobs=desilt@6,waste@10] [--clear-at=s  (= --jobs=desilt@s)]
##                        [--day=N] [--storm-at=s] [--advance-at=s,s] [--storm-len=s]
##   (storm-at / advance-at press Enter at those clock times: start the storm, leave the night report)
##   saves a frame at shot-time seconds (default 1.5) and quits.
## Tab switches to the isometric overview (res://scenes/main.tscn). Enter: start the evening storm,
## then leave the night report for the next morning (street_day.gd).

const PlayerScript := preload("res://scripts/player.gd")
const Ward := preload("res://scripts/ward.gd")
const Days := preload("res://scripts/days.gd")
const FloodAI := preload("res://scripts/flood_ai.gd")
const KIT_PATH := "res://assets/street/street_kit.glb"
const Dressing := preload("res://scripts/street_dressing.gd")
const StreetAudio := preload("res://scripts/street_audio.gd")
const HALF_LEN := 64.0                     # whole street; the ward-mapped core is x in [-32, 32)
const WARD_ORIGIN_X := -32.0
const POLES_X := [-54.0, -38.0, -22.0, -6.0, 10.0, 26.0, 42.0, 58.0]
const LIGHTS_X := [-60.0, -44.0, -28.0, -12.0, 4.0, 20.0, 36.0, 52.0]
const BLOCKED_DRAIN := Vector3(-12, 0, -3.9)
const FLOOD_X := Vector2(-22.0, -2.0)      # floodable low section of road
const WATER_MIN := -0.12
const WATER_MAX := 0.32
const WARD_ROW := 18
const WARD_X0 := 6                         # ward tile at street x = WARD_ORIGIN_X
const TILE_M := 4.0
const FLOOD_TILES := [9, 10, 11, 12, 13]
const DRAIN_TILE := 11
const StreetJobs := preload("res://scripts/street_jobs.gd")
const StreetDay := preload("res://scripts/street_day.gd")
const BellandurArt := preload("res://scripts/bellandur_art_library.gd")
var _bellandur_art: BellandurArt

const VOLUMETRIC_FOG := true              # turn off if an Intel iGPU struggles; first thing to profile
const SUN_ENERGY := 0.85

var chapter_mode := true
var chapter_launch_ms := 0
var chapter_risk_grid := PackedFloat32Array()
var kit: Node3D
var env: Environment
var lamps: Array[OmniLight3D] = []
var sun_base := SUN_ENERGY                 # sun energy between lightning flashes (darkens at night)
var lightning_gap := Vector2(9.0, 22.0)    # seconds between flashes; the storm shortens it
var npc_pace := 1.0                        # people hurry when the storm hits
var day: Node                              # street_day.gd: morning, storm, night report, next day
var _start_day := 0                        # --day=N (1-based) starts later in the week
var _storm_at := ""                        # --storm-at=s[,s]: scripted Enter in the morning
var _advance_at := ""                      # --advance-at=s[,s]: scripted Enter on the night report
var _storm_len := 45.0                     # --storm-len=s
var _status_line := ""
var _sky_mat: ShaderMaterial
var audio: Node
var _sun: DirectionalLight3D
var _next_lightning := 6.0
var _lightning_tween: Tween
var _lightning_flash: float = 0.0
var rain_intensity := 0.0
var ward
var ai: Node
var risk_here := -1.0                      # mean AI risk over the flood tiles
var ai_source := ""
var ai_ms := 0.0
var jobs: Node                             # street_jobs.gd: the interventions
var _jobs_arg := ""                        # --jobs=desilt@6,waste@10 for scripted runs
var _blocked_node: Node3D
var _hud_layer: CanvasLayer
var _hud_root: Control
var _hud_missions: VBoxContainer
var _hud_ai: Label
var _hud_status: Label
var _hud_prompt: Label
var _hud_result: Label
var _shot_time := 1.5
var _walk := Vector2.ZERO               # --walk=x,y: scripted movement for dev/audio runs
var _clock := 0.0
var player: CharacterBody3D
var water: MeshInstance3D
var water_level := 0.22
var rain: GPUParticles3D
var npcs: Array = []                       # {node, prefix, a, b, speed, t}
var evacuation: Node
var auto: Node3D
var chapter_parked: Array[Dictionary] = []
var _chapter_traffic_body: AnimatableBody3D
const TRAFFIC_END := 100.0
const TRAFFIC_LANE := 1.75
const TRAFFIC_STRAIGHT := 200.0
const TRAFFIC_ARC := PI*TRAFFIC_LANE
const TRAFFIC_LENGTH := 2.0*(TRAFFIC_STRAIGHT+TRAFFIC_ARC)
var traffic_distance := 70.0
var traffic_speed := 0.0
var _traffic_test := false
var _traffic_test_elapsed := 0.0
var _traffic_test_distance := 0.0
var _traffic_test_prev := Vector3.INF
var _traffic_test_blocked := 0.0
var _traffic_wheels: Array[Node3D] = []
var _fleet: Array[Dictionary] = []
const FLEET_GAP := 7.0
var _shot := ""
var _at := Vector3.INF
var _frames := 0


func _ready() -> void:
	chapter_launch_ms = Time.get_ticks_msec()
	chapter_mode = not ("--legacy-week" in OS.get_cmdline_user_args())
	_traffic_test = "--traffic-test" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot = arg.get_slice("=", 1)
		elif arg.begins_with("--at="):
			var v := arg.get_slice("=", 1).split_floats(",")
			_at = Vector3(v[0], v[1], v[2])
		elif arg.begins_with("--shot-time="):
			_shot_time = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--walk="):
			var w := arg.get_slice("=", 1).split_floats(",")
			_walk = Vector2(w[0], w[1])
		elif arg.begins_with("--clear-at="):
			_jobs_arg += ",desilt@" + arg.get_slice("=", 1)
		elif arg.begins_with("--jobs="):
			_jobs_arg += "," + arg.get_slice("=", 1)
		elif arg.begins_with("--day="):
			_start_day = clampi(arg.get_slice("=", 1).to_int() - 1, 0, Days.DAYS.size() - 1)
		elif arg.begins_with("--storm-at="):
			_storm_at = arg.get_slice("=", 1)
		elif arg.begins_with("--advance-at="):
			_advance_at = arg.get_slice("=", 1)
		elif arg.begins_with("--storm-len="):
			_storm_len = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--sim=") or arg.begins_with("--shot-dir="):
			# dev/balance flags belong to the isometric overview
			get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
			return
	var kit_scene := load(KIT_PATH) as PackedScene
	if kit_scene == null:
		push_error("Missing required street kit: " + KIT_PATH)
		return
	kit = kit_scene.instantiate()
	Dressing.weather_kit(kit)
	if chapter_mode:
		_bellandur_art = BellandurArt.new()
		if not _bellandur_art.setup():
			return
		_bellandur_art.inherit_surface_materials(kit)
	_environment()
	_street()
	_buildings()
	_props()
	if _bellandur_art != null:
		_urban_extension()
	# NAMMA_EAST_DISTRICT_V1
	var district := preload("res://scripts/city_district.gd").new()
	add_child(district)
	district.setup(lamps)
	if chapter_mode:
		for group in district.get_children():
			if group is Node3D:
				for item in group.get_children():
						if item is Label3D and item.text.contains("EAST DISTRICT") and item.text.contains("HOSPITAL"):
							group.position = Vector3(94.5,0,-22.6)
							group.rotation.y = -PI/2.0
							item.text = "KERE COMMUNITY HOSPITAL\nENTRANCE →"
							print("HOSPITAL_SIGN_RELOCATED hospital_frontage=true")
	if _bellandur_art != null:
		_bellandur_art.style_flat_slabs(district)
		_market_civic_extension()
		_bellandur_art.report()
	_water()
	_people()
	_player()
	_rain()
	_hud()
	_simulation()
	_audio()
	jobs = StreetJobs.new()
	jobs.name = "Jobs"
	add_child(jobs)
	jobs.setup(self, _hud_prompt, _hud_result, _jobs_arg)
	day = preload("res://scripts/chapter_one.gd").new() if chapter_mode else StreetDay.new()
	day.name = "Day"
	add_child(day)
	day.setup(self, _hud_layer, _storm_at, _advance_at, _storm_len)
	if chapter_mode:
		chapter_visual_light(0.0)
	if _bellandur_art != null:
		_bellandur_art.style_flat_slabs(self)
	# NAMMA_NPC_EVACUATION_V1
	evacuation = preload("res://scripts/street_evacuation.gd").new()
	add_child(evacuation)
	evacuation.setup(self)
	if chapter_mode:
		_chapter_collisions()
		if "--chapter-test" in OS.get_cmdline_user_args():
			_verify_environment_art()


func _part(name: String, pos: Vector3, rot_y := 0.0, parent: Node = self) -> Node3D:
	# Replace visual models only; every existing plot, tree blocker and road is retained.
	if _bellandur_art != null:
		var detailed: Node3D
		if name in ["house_a","house_b","house_c","apartment"]:
			detailed = _bellandur_art.backdrop_building(name,rot_y)
		elif name in ["tree_rain","tree_small"]:
			detailed = _bellandur_art.street_tree(name)
		if detailed != null:
			detailed.position += pos
			detailed.rotation.y = rot_y
			parent.add_child(detailed)
			return detailed
	if _bellandur_art != null and name == "chai_stall":
		var art := _bellandur_art.prop("chai_stall")
		if art != null:
			art.position = pos
			art.rotation.y = rot_y
			parent.add_child(art)
			return art
	var n: Node3D = kit.get_node(name).duplicate()
	n.position = pos
	n.rotation.y = rot_y
	parent.add_child(n)
	return n


func _box_collider(size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = center
	body.add_child(shape)
	add_child(body)


# ------------------------------------------------------------------ world

func _environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = preload("res://shaders/storm_sky.gdshader")
	_sky_mat.set_shader_parameter("flash", _lightning_flash)
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Explicit ambient fill keeps shaded geometry visible even under a dark sky.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = Color(0.76, 0.81, 0.88)
	env.ambient_light_energy = 0.64 if chapter_mode else 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08 if chapter_mode else 1.25
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.65 if chapter_mode else 1.35
	env.ssr_enabled = true                 # puddles and wet asphalt reflect the street
	env.ssr_max_steps = 56
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.035
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.76, 0.82)
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.35
	if VOLUMETRIC_FOG:                     # rain haze + halos round the streetlights
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.003
		env.volumetric_fog_albedo = Color(0.78, 0.8, 0.83)
		env.volumetric_fog_length = 56.0
		env.volumetric_fog_anisotropy = 0.45
		env.volumetric_fog_ambient_inject = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(35), 0)
	_sun.light_energy = SUN_ENERGY
	_sun.light_color = Color(1.0, 0.94, 0.84)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.4                 # overcast: soft shadows
	_sun.directional_shadow_max_distance = 70
	add_child(_sun)
	if chapter_mode:
		set_graphics_profile(2)


## Occasional lightning: sky and sunlight flash twice, then settle.
func _lightning() -> void:
	if _lightning_tween and _lightning_tween.is_running():
		_lightning_tween.kill()
	_lightning_tween = create_tween()
	var t := _lightning_tween
	for k in 2:
		t.tween_callback(func(): _flash(1.0))
		t.tween_interval(0.06)
		t.tween_callback(func(): _flash(0.0))
		t.tween_interval(0.09 + 0.08 * k)
	_next_lightning = randf_range(lightning_gap.x, lightning_gap.y)
	if audio:
		audio.thunder(randf_range(0.4, 3.0))     # light first, sound a moment later


func _flash(v: float) -> void:
	_lightning_flash = clampf(v, 0.0, 1.0)
	_sky_mat.set_shader_parameter("flash", _lightning_flash)
	_sun.light_energy = sun_base + 3.0 * _lightning_flash


func _street() -> void:
	if chapter_mode:
		_chapter_ground()
		_chapter_backdrop()
	else:
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(220, 220)
		ground.mesh = pm
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.36, 0.31, 0.25)
		gmat.roughness = 1.0
		ground.material_override = gmat
		ground.position.y = -0.02
		add_child(ground)
		var floor_body := StaticBody3D.new()
		var fs := CollisionShape3D.new()
		fs.shape = WorldBoundaryShape3D.new()
		floor_body.add_child(fs)
		add_child(floor_body)
	var x := -HALF_LEN + 4.0
	while x < HALF_LEN:
		_part("road", Vector3(x, 0, 0))
		_part("sidewalk", Vector3(x, 0, -5.3), 0.0)      # kerb (+Z local) faces the road
		_part("sidewalk", Vector3(x, 0, 5.3), PI)
		if is_equal_approx(x, BLOCKED_DRAIN.x):
			_blocked_node = _part("drain_blocked", Vector3(x, 0, -3.9))
		else:
			_part("drain", Vector3(x, 0, -3.9))
		_part("drain", Vector3(x, 0, 3.9))
		x += 8.0
	for side in [-1.0, 1.0]:
		_box_collider(Vector3(HALF_LEN * 2, 0.25, 2.0), Vector3(0, 0.125, side * 5.3))
		_box_collider(Vector3(HALF_LEN * 2, 0.2, 0.8), Vector3(0, 0.1, side * 3.9))   # drains: walk over for now
	# drain covers outside the blocked span, so the blocked section reads as an open drain
	for cx in [-26.5, -25.5, 3.5, 4.5, 20.5]:
		_part("drain_cover", Vector3(cx, 0, 3.9))



# NAMMA_BUILDING_UPGRADE_V1
## Replace the core buildings only. Preserve the original kit for distant backdrop rows.
func _core_building(name: String, pos: Vector3, rot_y: float) -> Node3D:
	if _bellandur_art != null:
		var art := _bellandur_art.building(name)
		if art != null:
			art.position = pos
			art.rotation.y = rot_y
			add_child(art)
			return art
	var path := "res://assets/street/buildings/namma_%s.glb" % name
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var instance := packed.instantiate() as Node3D
			if instance != null:
				instance.name = name + "_detailed"
				instance.position = pos
				instance.rotation.y = rot_y
				add_child(instance)
				return instance
	# Safe fallback while the new GLB is not imported yet.
	return _part(name, pos, rot_y)


func _place_core_lot(kind: String, at: Vector3, yaw: float, lot: Vector3) -> void:
	var model := _core_building(kind,at,yaw)
	var size := lot
	if model.has_meta("visual_size"):
		size = model.get_meta("visual_size")
		# Align the facade to the existing plot front without protruding onto the sidewalk.
		model.position += Vector3(0,0,(lot.z-size.z)*0.5).rotated(Vector3.UP,yaw)
		print("BELLANDUR_ART_LOT ",kind," size=",size," plot=",lot," at=",model.position)
	_box_collider(size,model.position+Vector3.UP*size.y*0.5)


func _buildings() -> void:
	if chapter_mode and _bellandur_art != null:
		_planned_main_street()
		return
	# [kit name, x, width, depth]; north side faces +Z (rot 0), south side faces -Z (rot PI)
	var north := [["house_a", -25.0, 7.0, 8.0], ["kirana_shop", -14.0, 5.0, 6.0], ["house_b", -5.0, 6.5, 8.0],
			["apartment", 8.0, 12.0, 10.0], ["house_c", 23.0, 7.5, 8.0]]
	var south := [["apartment", -21.0, 12.0, 10.0], ["house_c", -5.5, 7.5, 8.0], ["house_a", 5.0, 7.0, 8.0],
			["house_b", 15.0, 6.5, 8.0], ["house_c", 26.0, 7.5, 8.0]]
	for b in north:
		var front := -6.6 if b[0] == "kirana_shop" else -7.6
		var z: float = front - b[3] / 2.0
		_place_core_lot(b[0], Vector3(b[1], 0, z), 0.0, Vector3(b[2],9.0,b[3]))
	for b in south:
		var z2: float = 7.6 + b[3] / 2.0
		_place_core_lot(b[0], Vector3(b[1], 0, z2), PI, Vector3(b[2],9.0,b[3]))
	if chapter_mode and _bellandur_art != null:
		for b in north:
			_urban_frontage(String(b[0]),float(b[1]),float(b[2]),-1.0)
		for b in south:
			_urban_frontage(String(b[0]),float(b[1]),float(b[2]),1.0)
	else:
		# compound walls with gates in front of the houses
		for wx in [-29.0, -20.0, -1.0, 27.0]:
			_part("compound_wall", Vector3(wx, 0, -6.95))
		for wx in [-1.0, 10.0, 19.0, 30.0]:
			_part("compound_wall", Vector3(wx, 0, 6.95), PI)
		_part("gate", Vector3(-26.6, 0, -6.95))
		_part("gate", Vector3(3.6, 0, 6.95), PI)
	# the street carries on past the playable core
	Dressing.backdrop_row(self, -HALF_LEN, -29.5, true, 1)
	Dressing.backdrop_row(self, 28.0, HALF_LEN, true, 2)
	Dressing.backdrop_row(self, -HALF_LEN, -28.0, false, 3)
	Dressing.backdrop_row(self, 30.5, HALF_LEN, false, 4)
	# second row behind, so no empty plots show between the front buildings
	Dressing.backdrop_row(self, -HALF_LEN, HALF_LEN, true, 5, 20.0)
	Dressing.backdrop_row(self, -HALF_LEN, HALF_LEN, false, 6, 20.0)


# NAMMA_VEHICLE_UPGRADE_V1
## Imported vehicle visuals, with a safe fallback to the original animated auto.
func _vehicle_visual(kind: String, pos: Vector3, rot_y: float) -> Node3D:
	var path := "res://assets/street/vehicles/namma_%s.glb" % kind
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			var instance := packed.instantiate() as Node3D
			if instance != null:
				var usable := true
				if kind == "auto_rickshaw":
					for wheel_name in ["wheel_front", "wheel_rear_l", "wheel_rear_r"]:
						if not (instance.find_child(wheel_name, true, false) is Node3D):
							usable = false
							break
				if usable:
					instance.position = pos
					instance.rotation.y = rot_y
					add_child(instance)
					return instance
				instance.free()
	if kind == "auto_rickshaw":
		return _part(kind, pos, rot_y)
	return null


## Parked emergency vehicles: outside the ward-mapped flood stretch, clear of moving auto lane.
func _park_emergency_vehicles() -> void:
	var ambulance := _vehicle_visual("ambulance", Vector3(100.0,0.03,11.5) if chapter_mode else Vector3(43.0,0,-1.85), PI if chapter_mode else PI/2.0)
	var truck := _vehicle_visual("rescue_truck", Vector3(104.5,0.03,11.5) if chapter_mode else Vector3(52.0,0,-1.85), PI if chapter_mode else PI/2.0)
	if chapter_mode:
		if ambulance != null:
			chapter_parked.append({"visual":ambulance,"kind":"Ambulance","size":Vector3(2.14,2.35,4.70),"limit":0.45,"speed":10.0})
		if truck != null:
			chapter_parked.append({"visual":truck,"kind":"Rescue truck","size":Vector3(2.24,2.0,5.08),"limit":0.65,"speed":8.0})
	else:
		if ambulance != null:
			_box_collider(Vector3(4.70, 2.35, 2.14), Vector3(43.0, 1.175, -1.85))
		if truck != null:
			_box_collider(Vector3(5.08, 2.0, 2.24), Vector3(52.0, 1.0, -1.85))

func _street_furniture(kind: String, pos: Vector3, yaw: float) -> Node3D:
	var path := "res://assets/street/furniture/namma_%s.glb" % kind
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var prop := packed.instantiate() as Node3D
	if prop == null:
		return null
	prop.position = pos
	prop.rotation.y = yaw
	add_child(prop)
	return prop


func _furniture_label(prop: Node3D, wording: String, at: Vector3, size_px: int, tint: Color) -> void:
	var label := Label3D.new()
	label.text = wording
	label.font_size = size_px
	label.pixel_size = 0.003
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	prop.add_child(label)


func _place_street_furniture() -> void:
	# Keep the widest props on the outer footpath edges, beyond the mission core.
	for x in [-43.0, 45.0]:
		var shelter := _street_furniture("bus_shelter", Vector3(x, 0.25, 6.0), PI)
		if shelter != null:
			_furniture_label(shelter, "KERE ROAD  |  BUS STOP", Vector3(0, 2.06, 0.49), 34, Color(1, 1, 1))
			# A narrow rear barrier only: the road-facing shelter remains open.
			_box_collider(Vector3(2.85, 1.8, 0.12), Vector3(x, 1.15, 6.36))
	for x in [-35.0, 34.0]:
		if _street_furniture("bench", Vector3(x, 0.25, -6.0), 0.0) != null:
			_box_collider(Vector3(1.65, 0.9, 0.45), Vector3(x, 0.70, -6.0))
	for x in [-40.0, -33.0, 39.0, 48.0]:
		if _street_furniture("litter_bin", Vector3(x, 0.25, 6.05), PI) != null:
			_box_collider(Vector3(0.46, 0.9, 0.46), Vector3(x, 0.70, 6.05))
	for x in [-41.0, -40.2, 46.8, 47.6]:
		if _street_furniture("bollard", Vector3(x, 0.25, -4.45), 0.0) != null:
			_box_collider(Vector3(0.16, 0.84, 0.16), Vector3(x, 0.67, -4.45))
	for x in [-50.0, 56.0]:
		var sign_prop := _street_furniture("monsoon_sign", Vector3(x, 0.25, -6.0), 0.0)
		if sign_prop != null:
			_furniture_label(sign_prop, "MONSOON\nWATCH", Vector3(0, 1.57, 0.06), 24, Color(0.12, 0.12, 0.12))


func _bellandur_detail(key: String, at: Vector3, yaw: float) -> void:
	if _bellandur_art == null:
		return
	var model := _bellandur_art.prop(key)
	if model == null:
		return
	model.position = at
	model.rotation.y = yaw
	add_child(model)
	var size: Vector3 = model.get_meta("visual_size")
	if key=="tree":
		# Only the trunk blocks walking, not the whole canopy.
		_box_collider(Vector3(0.45,1.7,0.45),at+Vector3.UP*0.85)
	else:
		_box_collider(Vector3(size.x,size.y,size.z),at+Vector3.UP*size.y*0.5)

func _bellandur_sign(at: Vector3, yaw: float, font: Font) -> void:
	var model: Node3D
	if _bellandur_art != null:
		model = _bellandur_art.prop("road_sign")
	if model == null:
		Dressing.street_sign(self,at,yaw,font)
		return
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	var post := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.height = 2.6
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.04
	post.mesh = cyl
	post.position.y = 1.3
	root.add_child(post)
	model.position.y = 2.42
	root.add_child(model)


func _props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	if _bellandur_art == null:
		for tx in [-58.0, -46.0, -30.0, -18.0, 2.0, 16.0, 29.0, 40.0, 53.0]:
			_part("tree_rain", Vector3(tx, 0.25, -5.6), rng.randf() * TAU)
		for tx in [-52.0, -38.0, -10.0, 11.0, 22.0, 37.0, 49.0]:
			_part("tree_small", Vector3(tx, 0.25, 5.6), rng.randf() * TAU)
	for px in POLES_X:
		_part("electric_pole", Vector3(px, 0.25, 5.9), PI / 2)   # cross-arm across the street
	Dressing.power_lines(self, POLES_X, 5.9)
	for lx in LIGHTS_X:
		_part("streetlight", Vector3(lx, 0.25, -6.0), 0.0)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(lx, 6.4, -4.7)
		lamp.light_color = Color(1.0, 0.8, 0.5)
		lamp.light_energy = 0.0
		lamp.omni_range = 12.0
		lamp.light_volumetric_fog_energy = 2.0
		add_child(lamp)
		lamps.append(lamp)
	_signs()
	if _bellandur_art == null:
		_place_street_furniture()
	if _bellandur_art == null:
		_part("chai_stall", Vector3(-8.0, 0.25, 5.4), PI)
	auto = _vehicle_visual("auto_rickshaw", Vector3(30, 0, 1.75), -PI / 2)
	_park_emergency_vehicles()
	if not chapter_mode:
		_box_collider(Vector3(1.4, 1.9, 2.4), Vector3(-17, 0.95, -1.9))


func _signs() -> void:
	var f := Dressing.font()
	if _bellandur_art == null or int(_bellandur_art.placed.get("kirana_shop",0))==0:
		Dressing.sign_text(self, "ಶ್ರೀ ಲಕ್ಷ್ಮಿ ಕಿರಾಣಿ ಸ್ಟೋರ್ಸ್", Vector3(-14.0,4.93,-6.38),0.0,52,Color(0.62,0.08,0.06),f)
		Dressing.sign_text(self, "SRI LAKSHMI KIRANA STORES", Vector3(-14.0,4.66,-6.38),0.0,40,Color(0.62,0.08,0.06),f)
	# The imported shop/stall already has its own visual details. Avoid floating old captions.
	if _bellandur_art == null or not _bellandur_art.assets.has("chai_stall"):
		Dressing.sign_text(self, "ಚಹಾ · CHAI ₹12",Vector3(-8.0,1.25,4.79),PI,30,Color(1,0.95,0.85),f)
	if _bellandur_art != null:
		_bellandur_sign(Vector3(-33.55,0.25,-6.75),0.0,f)
		_bellandur_sign(Vector3(33.55,0.25,6.75),PI,f)
	else:
		_bellandur_sign(Vector3(-30.5,0.25,-4.9),0.35,f)
		_bellandur_sign(Vector3(31.0,0.25,4.9),PI+0.35,f)


func _water() -> void:
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(220, 220) if chapter_mode else Vector2(FLOOD_X.y - FLOOD_X.x, 13.2)   # kerb to kerb and over both footpaths (hidden below 0.25)
	if chapter_mode:
		pm.subdivide_width = 219
		pm.subdivide_depth = 219
	water.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/flood_water.gdshader")
	m.set_shader_parameter("ripple_a", _ripples(3))
	m.set_shader_parameter("ripple_b", _ripples(11))
	m.set_shader_parameter("half_size", pm.size / 2.0)
	if chapter_mode:
		m.set_shader_parameter("edge_soft", 3.5)
		m.set_shader_parameter("rain_strength", 0.0)
	water.material_override = m
	water.position = Vector3(0, -0.12, 0) if chapter_mode else Vector3((FLOOD_X.x + FLOOD_X.y) / 2.0, water_level, 0)
	add_child(water)
	if chapter_mode:
		water.extra_cull_margin = 3.0
		water_level = -0.12
		water.hide()


func _ripples(seed_: int) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.seed = seed_
	fn.frequency = 0.06
	tex.noise = fn
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 6.0
	tex.generate_mipmaps = true
	return tex


var _water_tween: Tween

func set_water(level: float, seconds := 4.0) -> void:
	water_level = clampf(level, WATER_MIN, WATER_MAX)
	if _water_tween:
		_water_tween.kill()
	_water_tween = create_tween()
	_water_tween.tween_method(set_water_now, water.position.y, water_level, seconds).set_trans(Tween.TRANS_SINE)


## Storm water can go past WATER_MAX (over the footpaths and plinths); deep water also spreads
## further along the road.
func set_water_now(level: float) -> void:
	water_level = level
	water.position.y = level
	if chapter_mode:
		water.visible = level > 0.0
		if water.visible:
			var pressure := Vector3.ONE*level
			if day != null and day.grid.remaining()>0:
				pressure = day.grid.head
			water.material_override.set_shader_parameter("heads",pressure)
		water.material_override.set_shader_parameter("chapter_depth",maxf(0.0,level))
	else:
		water.scale.x = 1.0 + 0.6 * clampf((level - WATER_MAX) / 0.3, 0.0, 1.0)


## Street x range the water covers right now.
func water_x() -> Vector2:
	if chapter_mode:
		return Vector2(-66,106)
	var c := (FLOOD_X.x + FLOOD_X.y) / 2.0
	var h := (FLOOD_X.y - FLOOD_X.x) / 2.0 * water.scale.x
	return Vector2(c - h, c + h)


func _people() -> void:
	# a = start, b = end; they walk back and forth on the footpaths
	var specs := [["npc_man", Vector3(-28, 0.25, 4.9), Vector3(-6, 0.25, 4.9), 1.3],
			["npc_woman", Vector3(20, 0.25, -5.0), Vector3(-4, 0.25, -5.0), 1.1],
			["npc_elder", Vector3(-9.0, 0.25, 4.6), Vector3(-9.0, 0.25, 4.6), 0.0],
			["kavya", Vector3(24, 0.25, 5.0), Vector3(2, 0.25, 5.0), 1.4]]
	for s in specs:
		var n := _part(s[0], s[1])
		var npc := {"node": n, "prefix": s[0], "a": s[1], "b": s[2], "speed": s[3], "t": 0.0, "patrol_direction": 1.0, "patrol_pause": 0.0}
		if chapter_mode:
			var civilian = _civilian_visual(n, str(s[0]))
			if civilian != null:
				npc["civilian_pose"] = civilian
		npcs.append(npc)
	if chapter_mode:
		var rigged := 0
		for npc in npcs:
			if npc.has("civilian_pose"):
				rigged += 1
		print("CIVILIAN_VISUALS_READY rigs=",rigged," citizens=",npcs.size())
	var parked := _vehicle_visual("auto_rickshaw", Vector3(95.5,0.03,11.5) if chapter_mode else Vector3(-17,0,-1.9), PI)
	parked.name = "auto_parked"
	if chapter_mode:
		chapter_parked.append({"visual":parked,"kind":"Auto-rickshaw","size":Vector3(1.45,1.85,2.65),"limit":0.30,"speed":9.0})


# Civilian visuals reuse the already installed, detailed field-officer mesh.
# The original NPC root, patrol positions and collision proxy remain in place.
func _civilian_visual(root: Node3D, identity: String):
	var scene := load("res://assets/street/namma_field_officer.glb") as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate()
	var model := instance as Node3D
	if model == null or not model.has_node("player_ArmL"):
		model = instance.find_child("player",true,false) as Node3D
	if model == null:
		instance.free()
		return null
	if model != instance:
		model.get_parent().remove_child(model)
		instance.free()
	var shirt := Color("477d8b")
	var trousers := Color("51483e")
	var hair := Color("30251f")
	var skin := Color("b7835c")
	var size := 0.93
	match identity:
		"npc_woman":
			shirt = Color("a44c69")
			trousers = Color("453e58")
			skin = Color("bd8965")
			size = 0.89
		"npc_elder":
			shirt = Color("d6c6a6")
			trousers = Color("80796b")
			hair = Color("898580")
			skin = Color("a67450")
			size = 0.91
		"kavya":
			shirt = Color("d3a64e")
			trousers = Color("435d83")
			skin = Color("c48d65")
			size = 0.76
	# Use per-instance overrides: never recolor the player or another citizen.
	for child in model.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		var part := str(mesh.name)
		if part in ["player_vest_mesh","player_reflective_mesh","player_vest_seam_mesh","player_badge_mesh","player_badge_mark_mesh","player_helmet_mesh","player_helmet_trim_mesh"]:
			mesh.hide()
			continue
		var tint := Color.WHITE
		var recolor := true
		if "shirt" in part:
			tint = shirt.darkened(0.22) if "edge" in part else shirt
		elif "pants" in part:
			tint = trousers.darkened(0.20) if "dark" in part else trousers
		elif "skin" in part:
			tint = skin.darkened(0.16) if "shadow" in part else skin
		elif "hair" in part:
			tint = hair
		else:
			recolor = false
		if recolor and mesh.mesh != null:
			for surface in range(mesh.mesh.get_surface_count()):
				var material := StandardMaterial3D.new()
				material.albedo_color = tint
				material.roughness = 0.84
				mesh.set_surface_override_material(surface,material)
	# Small back-of-head hair volume distinguishes two silhouettes without a new rig.
	if identity in ["npc_woman","kavya"]:
		var bun := MeshInstance3D.new()
		var hair_mesh := SphereMesh.new()
		hair_mesh.radius = 0.052
		hair_mesh.height = 0.104
		hair_mesh.radial_segments = 12
		hair_mesh.rings = 6
		bun.mesh = hair_mesh
		var hair_material := StandardMaterial3D.new()
		hair_material.albedo_color = hair
		hair_material.roughness = 0.9
		bun.material_override = hair_material
		bun.position = Vector3(0,1.65,-0.092)
		model.add_child(bun)
	model.set_meta("cast_id",root.get_meta("cast_id",{"npc_man":"raju","npc_woman":"woman","npc_elder":"elder","kavya":"kavya","crew":"crew"}.get(identity,"man")))
	model.name = "CivilianVisual"
	model.scale = Vector3(size,size,size)
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	root.add_child(model)
	var pose = preload("res://scripts/player_pose.gd").new()
	if not pose.setup(model):
		root.remove_child(model)
		model.free()
		return null
	# Hide only the legacy visual nodes, never the parent or future collision proxy.
	for child in root.get_children():
		if child == model:
			continue
		if child is MeshInstance3D:
			child.hide()
		for mesh in child.find_children("*","MeshInstance3D",true,false):
			mesh.hide()
	return pose


# NAMMA CHARACTER UPGRADE: retains the original kit as a safe fallback.
func _load_field_officer() -> Node3D:
	var path := "res://assets/street/namma_field_officer.glb"
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var instance := scene.instantiate()
			var candidate := instance as Node3D
			if candidate == null or not candidate.has_node("player_ArmL"):
				candidate = instance.find_child("player", true, false) as Node3D
			if candidate != null and candidate.has_node("player_ArmL") and candidate.has_node("player_ArmR") and candidate.has_node("player_LegL") and candidate.has_node("player_LegR"):
				if candidate != instance:
					candidate.get_parent().remove_child(candidate)
					instance.free()
				print("CHARACTER_MODEL: namma_field_officer")
				return candidate
			instance.free()
	push_warning("New character not imported or limb nodes missing; using original kit model.")
	return kit.get_node("player").duplicate() as Node3D


func _player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.name = "Player"
	add_child(player)
	player.setup(_load_field_officer())
	player.global_position = Vector3(7.0, 0.3, 4.8)
	if chapter_mode:
		player.global_position = Vector3(-42.0,.30,0.)
		player.pivot.rotation.y=-PI*.5
		player.model.rotation.y=PI*.5
	if _at != Vector3.INF:
		player.global_position = Vector3(_at.x, 0.3, _at.y)
		player.pivot.rotation.y = _at.z


func _rain() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 9000                     # amount_ratio: 0 = dry, 1 = cloudburst
	rain.emitting = false
	rain.amount_ratio = 0.0
	rain.lifetime = 0.9
	rain.visibility_aabb = AABB(Vector3(-25, -16, -25), Vector3(50, 32, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 0.5, 22)
	pm.direction = Vector3(0.24, -1, 0.12) if chapter_mode else Vector3(0.12, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -9.8, 0)
	pm.particle_flag_align_y = true
	# drops stop on roofs, awnings and the ground (height field below) and splash there
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	pm.sub_emitter_amount_at_collision = 2
	rain.process_material = pm
	rain.collision_base_size = 0.02
	var splash := _splashes()
	rain.add_child(splash)
	rain.sub_emitter = rain.get_path_to(splash)
	var field := GPUParticlesCollisionHeightField3D.new()
	field.size = Vector3(46, 40, 46)
	field.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_1024
	field.follow_camera_enabled = true
	field.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(field)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.009, 0.48, 0.009) if chapter_mode else Vector3(0.008, 0.4, 0.008)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.8, 0.84, 0.88, 0.18)
	drop.material = dm
	rain.draw_pass_1 = drop
	rain.position.y = 13.0
	player.add_child(rain)
	rain.top_level = true


## Rainfall is separate from the accumulated floodwater and its recession curve.
func set_rain_intensity(value: float) -> void:
	var previous := rain_intensity
	rain_intensity = clampf(value, 0.0, 1.0)
	if rain_intensity <= 0.001:
		rain_intensity = 0.0
	rain.amount_ratio = rain_intensity
	rain.emitting = rain_intensity > 0.0
	if chapter_mode and is_instance_valid(water):
		water.material_override.set_shader_parameter("rain_strength", rain_intensity)
	if audio:
		audio.set_intensity(rain_intensity)
	# Cancel any active flash as the storm dies down. Existing raindrops and
	# collision-driven splashes expire naturally; do not remove floodwater here.
	if previous >= 0.5 and rain_intensity < 0.5:
		if _lightning_tween and _lightning_tween.is_running():
			_lightning_tween.kill()
		_flash(0.0)
		_next_lightning = 6.0


## Tiny upward spray where each raindrop lands.
func _splashes() -> GPUParticles3D:
	var s := GPUParticles3D.new()
	s.amount = 13500
	s.lifetime = 0.28
	s.emitting = false                     # driven by the rain's collisions
	s.top_level = true
	s.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 55.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	s.process_material = pm
	var q := SphereMesh.new()                # round droplets; quads read as white squares up close
	q.radius = 0.008
	q.height = 0.016
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.85, 0.88, 0.92, 0.35)
	q.material = m
	s.draw_pass_1 = q
	return s


func _process(delta: float) -> void:
	if player == null:
		return
	rain.global_position = player.global_position + Vector3(0, 13.0, 0)
	if _bellandur_art != null:
		_bellandur_art.update_wetness(delta,rain_intensity)
	if chapter_mode and get_viewport().get_camera_3d() != player.camera:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			rain.global_position = Vector3(cam.global_position.x, maxf(13.0, cam.global_position.y+8.0), cam.global_position.z)
	# Pedestrians now update in street_evacuation.gd physics ticks.
	if not chapter_mode:
		_tick_traffic(delta)
	if not chapter_mode:
		jobs.tick(delta)
	_clock += delta
	if day != null and day.phase == "storm" and rain_intensity >= 0.5:
		_next_lightning -= delta
		if _next_lightning <= 0.0:
			_lightning()
	if _shot != "" and _clock >= _shot_time:
		_shot = _save_shot(_shot)


func _physics_process(delta: float) -> void:
	if _traffic_test and not _walkway_verified:
		_walkway_ticks += 1
		var gate_ok: bool = true
		if _walkway_ticks == 8:
			gate_ok = _verify_walkways() and bool(day.verify_detention_garden()) and bool(day.verify_site_perimeter()) and bool(day.verify_site_gate(false))
			if gate_ok:
				day._set_site_gate(true)
				day._set_site_gate(true,true)
		elif _walkway_ticks == 12:
			gate_ok = bool(day.verify_site_gate(true))
			if gate_ok:
				day._set_site_gate(false)
				day._set_site_gate(false,true)
		elif _walkway_ticks == 16:
			gate_ok = bool(day.verify_site_gate(false))
			if gate_ok:
				_walkway_verified = true
				print("SITE_GATE_TEST closed_open_closed collision_verified")
		if not gate_ok:
			_traffic_test = false
			finish_chapter_test(38)
			return
	if chapter_mode and is_instance_valid(_chapter_traffic_body) and is_instance_valid(day):
		if day.has_method("_story_pull_over") and day.call("_story_pull_over",delta):
			return
		_tick_persistent_traffic(delta)
		_tick_fleet(delta)

func _tick_traffic(delta: float) -> void:
	# auto drives the westbound lane and loops; deep water ahead floods its engine and it waits
	var edge := water_x().y
	var stalled := water_level > StreetDay.AUTO_STALL and auto.position.x > edge and auto.position.x < edge + 3.0
	if stalled and day.phase == "storm":
		day.auto_stalled = true
	if chapter_mode:
		stalled = water_depth_at(auto.global_position) >= StreetDay.AUTO_STALL
		if stalled and day.phase == "storm":
			day.auto_stalled = true
		var ahead := auto.position + Vector3(-2.4,0,0)
		if Vector2(ahead.x-player.position.x,ahead.z-player.position.z).length() < 2.8:
			stalled = true
		if day.has_method("traffic_blocked") and day.traffic_blocked(ahead):
			stalled = true
	var speed := 0.0 if stalled else 7.0
	if chapter_mode and not stalled:
		speed *= lerpf(1.0,0.25,smoothstep(0.05,StreetDay.AUTO_STALL,water_depth_at(auto.global_position)))
	var motion := Vector3(-delta*speed,0,0)
	if chapter_mode and is_instance_valid(_chapter_traffic_body) and speed > 0.0:
		var contact := KinematicCollision3D.new()
		if _chapter_traffic_body.test_move(_chapter_traffic_body.global_transform,motion,contact):
			motion.x = clampf(contact.get_travel().x,motion.x,0.0)
			speed = 0.0
	auto.position += motion
	if auto.position.x < -HALF_LEN - 6:
		if not chapter_mode or (absf(player.position.x-(HALF_LEN+6)) > 5.0 and not day.traffic_blocked(Vector3(HALF_LEN+6,0,auto.position.z))):
			auto.position.x = HALF_LEN + 6
		else:
			auto.position.x = -HALF_LEN - 6
	for w in ["wheel_front", "wheel_rear_l", "wheel_rear_r"]:
		var wheel := auto.find_child(w, true, false) as Node3D
		if wheel != null:
			wheel.rotation.x += delta * speed / 0.28


## Dev screenshot runs ignore keyboard/mouse: the window can grab focus and catch stray keys.
func _scripted() -> bool:
	return _shot != "" or _jobs_arg != ""


func _save_shot(path: String) -> String:
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT_SAVED ", path, " fps=", Engine.get_frames_per_second(), " player=", player.global_position, " day=%d phase=%s risk=%.2f source=%s done=%s budget=%.1f water=%.2f" % [ward.day + 1, day.phase, risk_here, ai_source, ",".join(jobs.done.keys()), ward.budget, water_level])
	get_tree().quit()
	return ""


func finish_chapter_test(code: int) -> void:
	# A root-owned coordinator survives unloading this scene, drains deferred frees,
	# and only then exits. Do not hide any engine errors or change the test result.
	var cleanup := preload("res://scripts/chapter_test_shutdown.gd").new()
	get_tree().root.add_child.call_deferred(cleanup)
	cleanup.call_deferred("finish",code)

func _exit_tree() -> void:
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	if _water_tween != null and _water_tween.is_valid():
		_water_tween.kill()
	_lightning_tween = null
	_water_tween = null
	if is_instance_valid(kit):
		kit.free()
	kit = null
	if _bellandur_art != null:
		_bellandur_art.assets.clear()
		_bellandur_art.facade_parts.clear()
		_bellandur_art.urban_materials.clear()
		_bellandur_art = null
	_urban_mats.clear()
	_apartment_shape = null
	_traffic_cabins.clear()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or _scripted():
		return
	if chapter_mode:
		if day == null:
			return
		day.key(event.keycode)
		return
	if event.keycode == KEY_TAB:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://scenes/main.tscn")
	elif event.keycode == KEY_E:
		jobs.try_interact()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		day.advance()


# ------------------------------------------------------------------ sound

func _audio() -> void:
	audio = StreetAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.setup(self, auto)
	audio.log_events = _scripted()
	player.stepped.connect(func(): audio.footstep(_in_water(player.global_position)))
	player.work_stroke.connect(audio.scrape)


## True where the floodwater surface is above the ground at this spot (road and drains only).
func _in_water(p: Vector3) -> bool:
	if chapter_mode:
		return water_depth_at(p) > 0.03
	var wx := water_x()
	return p.x > wx.x and p.x < wx.y and absf(p.z) < 6.6 and water_level > p.y + 0.03


# ------------------------------------------------------------------ simulation link

func _simulation() -> void:
	ward = Ward.new(7)
	ward.begin_day(Days.DAYS[_start_day], _start_day)
	# what you see is what the model gets: the drain on this tile is choked with silt and plastic
	var i: int = ward.idx(DRAIN_TILE, WARD_ROW)
	ward.drain[i] = 0.2
	ward.waste[i] = 0.9
	ai = FloodAI.new()
	add_child(ai)
	ai.risk_ready.connect(_on_risk)
	ai.status_changed.connect(_on_ai_status)
	ai.request_risk(ward)
	player.accept_input = not _scripted()
	player.auto_move = _walk


func _on_ai_status(_info: Dictionary) -> void:
	print("AI_STATUS online=%s t=%.1fs" % [ai.online, _clock])
	if ai.online:
		ai.request_risk(ward)          # the real model is up: replace the fallback estimate
	_refresh_hud()


## Mean of a ward-wide risk array over the street's low stretch.
func mean_here(risk: PackedFloat32Array) -> float:
	var total := 0.0
	for x in FLOOD_TILES:
		total += risk[ward.idx(x, WARD_ROW)]
	return total / FLOOD_TILES.size()


func _on_risk(risk: PackedFloat32Array, ms: float, source: String) -> void:
	if risk.size() != 1024:
		return
	chapter_risk_grid = risk.duplicate()
	var first := risk_here < 0.0
	risk_here = mean_here(risk)
	ai_source = source
	ai_ms = ms
	if not chapter_mode and (day == null or day.phase != "storm"):      # during the storm the water follows what really happens
		set_water(_level_for(risk_here), 0.01 if first else 4.0)
	_refresh_hud()
	if jobs:
		jobs.on_risk(risk_here)


## Flood depth on the road from the AI's risk: below ~0.65 the surface sits under the road (puddles only),
## ~0.9+ is shin-deep. The road surface is y=0.
func _level_for(r: float) -> float:
	return lerpf(WATER_MIN, WATER_MAX, smoothstep(0.5, 0.9, r))


func street_to_tile(x: float) -> int:
	return WARD_X0 + int(floor((x - WARD_ORIGIN_X) / TILE_M))


# ------------------------------------------------------------------ HUD

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud_layer = layer
	_hud_root = Control.new()
	_hud_root.name = "StreetHUD"
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud_root)
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# A shared container prevents the mission and status panels overlapping.
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 24)
	_hud_root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20.0
	top.offset_right = -20.0
	top.offset_top = 20.0
	top.offset_bottom = 20.0
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	top.add_child(left)
	_hud_missions = VBoxContainer.new()
	_hud_missions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_missions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_hud_missions)

	var status_panel := PanelContainer.new()
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if chapter_mode else _hud_panel_style())
	left.add_child(status_panel)
	_hud_status = _label(status_panel, 16 if chapter_mode else 19, Vector2.ZERO)
	_hud_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_status.text = "NAMMA NAGAR  |  KERE ROAD\nLoading forecast..."
	_hud_result = _label(left, 18, Vector2.ZERO)
	_hud_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_hud_prompt = _label(_hud_root, 23, Vector2.ZERO)
	_hud_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hud_prompt.offset_left = 24.0
	_hud_prompt.offset_right = -24.0
	_hud_prompt.offset_top = -126.0
	_hud_prompt.offset_bottom = -60.0
	_hud_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_prompt.visible = false

	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 16)
	_hud_root.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 20.0
	footer.offset_right = -20.0
	footer.offset_top = -54.0
	footer.offset_bottom = -12.0
	_hud_ai = _label(footer, 16, Vector2.ZERO)
	_hud_ai.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_ai.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_ai.text = "AI: waiting for forecast"
	var controls := _label(footer, 15, Vector2.ZERO)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.text = "M Navigation  •  H Flood map  •  P Pause  •  F3 FPS  •  F4 AI info" if chapter_mode else "WASD Move  |  Shift Sprint  |  E Interact  |  Tab Ward overview"


func _hud_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.065, 0.93)
	sb.border_color = Color(0.28, 0.50, 0.46, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.set_content_margin_all(14)
	return sb


func _label(parent: Node, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.94, 0.97, 0.96))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.88))
	l.add_theme_constant_override("outline_size", 4)
	parent.add_child(l)
	return l


func _refresh_hud() -> void:
	if _hud_status == null or ward == null:
		return
	var risk_text := "Waiting for forecast" if risk_here < 0.0 else "%d%%" % int(risk_here * 100.0)
	_hud_status.text = "NAMMA NAGAR  |  KERE ROAD\nDay %02d · Budget ₹%.1fL\nRain forecast: %d mm/hr\nFlood risk forecast: %s" % [
			ward.day + 1, ward.budget, int(ward.rain), risk_text]
	if chapter_mode:
		_hud_status.text = "NAMMA NAGAR  |  KERE VILLAGE\nWard AI forecast: %s (separate model)" % risk_text
	if _status_line != "" and not chapter_mode:
		_hud_status.text += "\n" + _status_line
	if risk_here < 0.0:
		_hud_ai.text = "AI: waiting for forecast"
	elif ai_source.to_lower().contains("openvino") and not ai_source.to_lower().contains("fallback"):
		_hud_ai.text = "%s · %.1f ms" % [ai_source, ai_ms]
	else:
		_hud_ai.text = ai_source


func set_status_line(text: String) -> void:
	_status_line = text
	_refresh_hud()


func water_depth_at(p: Vector3) -> float:
	if chapter_mode:
		if p.x>=2 and p.x<=62 and p.z>=35 and p.z<=85 and day!=null and day.has_method("basin_depth_at"):
			return day.basin_depth_at(p)
		var surface := chapter_surface_at(p)
		return maxf(0.0,surface-p.y) if surface>=0.004 else 0.0
	var wx := water_x()
	return maxf(0.0,water_level-p.y) if p.x > wx.x and p.x < wx.y and absf(p.z)<6.6 else 0.0

# The water material samples the same 2 m basis maps, with texel-centre alignment.
func chapter_surface_at(p: Vector3) -> float:
	if water_level<=0 or day==null or day.grid.field.is_empty():
		return 0.0
	if day.grid.remaining()<=0:
		return day.grid.weights(p).dot(Vector3.ONE*water_level)
	return day.grid.surface(p)

func _chapter_ground() -> void:
	# Four ground slabs leave an actual excavatable opening, not a decal over flat terrain.
	# Full map x,z -110..110; future basin x 2..62, z 35..85.
	for rect in [Rect2(-110,-110,220,145), Rect2(-110,85,220,25), Rect2(-110,35,112,50), Rect2(62,35,48,50)]:
		var slab := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = rect.size
		slab.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95,0.96,0.93) if _bellandur_art != null else Color(0.34,0.36,0.30)
		mat.roughness = 1.0
		if _bellandur_art != null:
			mat.albedo_texture = preload("res://assets/bellandur_full/urban_verge.png")
			mat.normal_enabled = true
			mat.normal_texture = preload("res://assets/bellandur_full/earth_normal.png")
			mat.normal_scale = 0.25
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE*0.28
		slab.material_override = mat
		var center: Vector2 = rect.get_center()
		slab.position = Vector3(center.x,-0.02,center.y)
		add_child(slab)
		_box_collider(Vector3(rect.size.x,0.3,rect.size.y),Vector3(center.x,-0.15,center.y))
	# Low landscaped map perimeter is a visible barrier, rather than an invisible cliff.
	for v in [Vector3(-109,1,0),Vector3(109,1,0),Vector3(0,1,-109),Vector3(0,1,109)]:
		var size := Vector3(1.0,2.0,218.0) if absf(v.x)>100 else Vector3(218.0,2.0,1.0)
		_box_collider(size,v)
		var hedge := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		hedge.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.19,0.32,0.16)
		hedge.material_override = mat
		hedge.position = v
		if _bellandur_art != null and absf(v.x)>100:
			# Keep the existing perimeter collider; show a closed access gate instead of a hedge across the road.
			hedge.free()
			for side in [-1.0,1.0]:
				_urban_box(Vector3(v.x,1,side*56.25),Vector3(1,2,105.5),mat)
			var metal := _urban_mat(Color(0.25,0.27,0.28))
			for z in [-3.5,3.5]:
				_urban_box(Vector3(v.x,0.9,z),Vector3(0.24,1.8,0.24),metal)
			for y in [0.45,1.2]:
				_urban_box(Vector3(v.x,y,0),Vector3(0.12,0.10,7.0),metal)
			for z in range(-3,4):
				_urban_box(Vector3(v.x,0.85,float(z)),Vector3(0.09,1.4,0.09),metal)
		else:
			add_child(hedge)

func _chapter_proxy(parent: Node3D, size: Vector3, at: Vector3) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 2
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	c.shape = shape
	c.position = at
	body.add_child(c)
	parent.add_child(body)
	return body

func _chapter_collisions() -> void:
	player.collision_mask = 3
	player.arm.collision_mask = 3
	# The original kit trees are visuals. Add trunk blockers at their documented placements.
	if _bellandur_art == null:
		for x in [-58.0,-46.0,-30.0,-18.0,2.0,16.0,29.0,40.0,53.0]:
			_box_collider(Vector3(0.55,3.0,0.55),Vector3(x,1.75,-5.6))
		for x in [-52.0,-38.0,-10.0,11.0,22.0,37.0,49.0]:
			_box_collider(Vector3(0.4,2.5,0.4),Vector3(x,1.5,5.6))
	for x in POLES_X:
		_box_collider(Vector3(0.24,4.0,0.24),Vector3(x,2.25,5.9))
	for x in LIGHTS_X:
		_box_collider(Vector3(0.24,4.0,0.24),Vector3(x,2.25,-6.0))
	var traffic := _chapter_proxy(auto,Vector3(1.45,1.65,2.65),Vector3(0,1.00,0))
	traffic.add_to_group("chapter_vehicle")
	traffic.collision_mask = 3
	_chapter_traffic_body = traffic
	for wheel_name in ["wheel_front","wheel_rear_l","wheel_rear_r"]:
		var wheel := auto.find_child(wheel_name,true,false) as Node3D
		if wheel != null:
			_traffic_wheels.append(wheel)
	traffic_distance = 70.0
	auto.global_transform = _traffic_pose(traffic_distance)
	_traffic_cabin(auto,false,true)
	_spawn_fleet()
	_verify_traffic_realism()
	print("BELLANDUR_TRAFFIC_READY continuous=true parking=4")
	for npc in npcs:
		var proxy := _chapter_proxy(npc.node,Vector3(0.46,1.55,0.46),Vector3(0,0.775,0))
		proxy.add_to_group("chapter_citizen")


# Decorative distant district. Outside the existing solid 110 m perimeter;
# no roads, missions, collisions, navigation or catchment area are extended.
func _chapter_backdrop() -> void:
	var root := Node3D.new()
	root.name = "ChapterHorizon"
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40921
	var ground := _horizon_material(Color(0.30,0.37,0.26))
	var roof := _horizon_material(Color(0.38,0.40,0.38))
	var glass := _horizon_material(Color(0.22,0.29,0.31))
	var foliage := _horizon_material(Color(0.23,0.36,0.25))
	var palette: Array[StandardMaterial3D] = []
	for tint in [Color(0.66,0.64,0.55),Color(0.55,0.64,0.61),Color(0.65,0.55,0.45),Color(0.52,0.57,0.60),Color(0.71,0.69,0.62)]:
		palette.append(_horizon_material(tint))
	# Four slabs cover the horizon without filling the excavatable hole.
	for s in [-1.0,1.0]:
		_horizon_box(root,Vector3(s*196,-0.30,0),Vector3(172,0.20,560),ground)
		_horizon_box(root,Vector3(0,-0.30,s*196),Vector3(220,0.20,172),ground)
	# A sparse green belt and a skyline on each side of the neighborhood.
	# MultiMesh keeps draw calls small; all props are non-interactive scenery.
	var groups: Array = [[],[],[],[],[],[],[],[],[]]
	var materials: Array[StandardMaterial3D] = palette.duplicate()
	materials.append(roof)
	materials.append(glass)
	materials.append(foliage)
	materials.append(_horizon_material(Color(0.35,0.29,0.22)))
	for side in range(4):
		var yaw := float(side)*PI*0.5
		for i in range(17):
			var along := -102.0+float(i)*12.8
			if _bellandur_art != null and side%2==1 and absf(along)<25.0:
				continue
			var at := Vector3(along,0,122.0+rng.randf_range(0,6)).rotated(Vector3.UP,yaw)
			var h := rng.randf_range(5.5,14.0)
			var w := rng.randf_range(7.0,10.5)
			var d := rng.randf_range(7.5,11.0)
			var color_index := rng.randi_range(0,4)
			_horizon_instance(groups[color_index],at+Vector3.UP*h*0.5,Vector3(w,h,d),yaw)
			_horizon_instance(groups[5],at+Vector3.UP*(h+0.20),Vector3(w+0.5,0.4,d+0.5),yaw)
			# Parapet/service block and simplified recessed window bands.
			_horizon_instance(groups[5],at+Vector3.UP*(h+0.8),Vector3(w*0.38,1.2,d*0.40),yaw)
			for floor_ in range(1,int(h/3.0)+1):
				var y := float(floor_)*2.65-0.6
				if y>h-0.7:
					continue
				var front := Vector3(0,y,-d*0.5-0.04).rotated(Vector3.UP,yaw)
				_horizon_instance(groups[6],at+front,Vector3(w*0.74,0.68,0.12),yaw)
			if i%2==0:
				var tree_at := Vector3(along+5.0,0,114.5).rotated(Vector3.UP,yaw)
				_horizon_instance(groups[8],tree_at+Vector3.UP*2.0,Vector3(0.6,4.0,0.6),0.0)
				_horizon_instance(groups[7],tree_at+Vector3.UP*4.8,Vector3(5.5,4.8,5.0),0.0)
		for i in range(12):
			var at := Vector3(-132.0+i*24.0,0,164.0+rng.randf_range(0,14)).rotated(Vector3.UP,yaw)
			var h := rng.randf_range(11.0,23.0)
			_horizon_instance(groups[rng.randi_range(0,4)],at+Vector3.UP*h*0.5,Vector3(14,h,13),yaw)
			_horizon_instance(groups[5],at+Vector3.UP*(h+0.25),Vector3(14.5,0.5,13.5),yaw)
	for i in range(groups.size()):
		var shapes: Array = groups[i]
		if shapes.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if i==7:
			var crown := SphereMesh.new()
			crown.radius = 0.5
			crown.height = 1.0
			crown.radial_segments = 8
			crown.rings = 4
			mm.mesh = crown
		else:
			var box := BoxMesh.new()
			box.size = Vector3.ONE
			mm.mesh = box
		mm.instance_count = shapes.size()
		for j in range(shapes.size()):
			mm.set_instance_transform(j,shapes[j])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = mm
		instance.material_override = materials[i]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	print("CHAPTER_HORIZON_READY multimesh_groups=",groups.size())

func _horizon_material(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 1.0
	return mat

func _horizon_box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _horizon_instance(group: Array, at: Vector3, size: Vector3, yaw: float) -> void:
	group.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),at))

func decorate_chapter_car(car: Node3D, wheels: Array[Node3D]) -> void:
	if _bellandur_art != null:
		_bellandur_art.decorate_car(car,wheels)

# Urban frontage additions. Original flood catchment, plot coordinates and mission roads stay intact.
var _urban_mats: Dictionary = {}
var _graphics_profile := 1
const GRAPHICS_NAMES := ["Low", "Medium", "High", "Ultra", "Cinematic"]

func set_graphics_profile(index: int) -> void:
	_graphics_profile = clampi(index,0,GRAPHICS_NAMES.size()-1)
	var cinematic := _graphics_profile >= 3
	var high_detail := _graphics_profile >= 2
	env.ssao_enabled = _graphics_profile > 0
	env.ssr_enabled = _graphics_profile > 0
	env.ssr_max_steps = 96 if cinematic else (64 if high_detail else 32)
	env.ssr_fade_in = 0.06 if cinematic else 0.1
	env.ssr_fade_out = 3.5 if cinematic else 2.5
	env.volumetric_fog_enabled = high_detail
	env.glow_enabled = _graphics_profile > 0
	# Four shadow cascades keep nearby detail crisp; split blending softens transitions in Cinematic.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high_detail else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_blend_splits = cinematic
	_sun.directional_shadow_max_distance = 128.0 if cinematic else (100.0 if high_detail else (76.0 if _graphics_profile == 1 else 48.0))
	_sun.directional_shadow_fade_start = 0.9 if cinematic else 0.8
	_sun.shadow_blur = 1.8 if cinematic else 1.4
	# Screen-space bounce lighting plus temporal AA on High and Cinematic. Avoid stacking TAA/MSAA.
	env.ssil_enabled = high_detail
	get_viewport().use_taa = high_detail
	get_viewport().msaa_3d = Viewport.MSAA_2X if _graphics_profile == 1 else Viewport.MSAA_DISABLED
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06 if not cinematic else 1.08
	env.adjustment_saturation = 0.92
	env.ssao_radius = 1.18 if cinematic else 1.10
	env.ssao_intensity = 1.26 if cinematic else (1.18 if high_detail else 1.0)

func cycle_graphics_profile() -> String:
	if get("menu")!=null:
		get("menu").shortcut()
		return GRAPHICS_NAMES[_graphics_profile]
	set_graphics_profile((_graphics_profile+1)%GRAPHICS_NAMES.size())
	return GRAPHICS_NAMES[_graphics_profile]

func chapter_visual_light(k: float) -> void:
	# The chapter's original weather state drives all visual transitions.
	# Never change the simulation, weather timing, camera or collision geometry.
	var storm := clampf(k,0.0,1.0)
	sun_base = lerpf(1.15,0.20,storm)
	# Preserve the lightning flash while the storm controller updates lighting.
	# Shader readback may be null before the first rendered frame (including headless).
	# Use the initialized game-owned state instead of casting a Variant.
	_sun.light_energy = sun_base + 3.0 * _lightning_flash
	_sun.light_color = Color(1.0,0.889,0.766).lerp(Color(0.72,0.80,0.93),storm)
	_sun.rotation_degrees = Vector3(-42.5, -19.0, 0.0)
	env.ambient_light_color = Color(0.79,0.85,0.94).lerp(Color(0.48,0.56,0.68),storm)
	env.ambient_light_energy = lerpf(0.60,0.59,storm)
	env.tonemap_exposure = lerpf(0.98,1.08,storm)
	env.adjustment_saturation = lerpf(0.94,0.80,storm)
	env.adjustment_contrast = lerpf(1.01,1.07,storm)
	env.fog_density = lerpf(0.0018,0.009,storm)
	env.fog_light_color = Color(0.73,0.79,0.86).lerp(Color(0.27,0.32,0.40),storm)
	env.volumetric_fog_density = lerpf(0.0025,0.013,storm)

func _verify_environment_art() -> void:
	# Regression: dry initialization, flash during a lighting update, then reset.
	_flash(0.0)
	chapter_visual_light(0.0)
	var dry_light_ok := is_equal_approx(_sun.light_energy, 1.15)
	_flash(1.0)
	chapter_visual_light(1.0)
	var storm_light_ok := is_equal_approx(_sun.light_energy, 3.20)
	_flash(0.0)
	var reset_light_ok := is_equal_approx(_sun.light_energy, 0.20)
	chapter_visual_light(0.0)
	if not (dry_light_ok and storm_light_ok and reset_light_ok):
		push_error("ENVIRONMENT_ART_TEST lightning state regression failed")
		return
	print("ENVIRONMENT_LIGHT_TEST initialized, flashed, reset")
	# Local smoke assertions test actual material state, not screenshot quality.
	var asphalt := _bellandur_art.urban_surface("asphalt_source")
	var concrete := _bellandur_art.urban_surface("concrete_source")
	_bellandur_art.update_wetness(1.0,0.0)
	var dry := asphalt.roughness
	_bellandur_art.update_wetness(2.0,1.0)
	var wet := asphalt.roughness
	_bellandur_art.update_wetness(30.0,0.0)
	var restored := asphalt.roughness
	set_graphics_profile(0)
	var low_ok := not env.ssr_enabled and not env.ssao_enabled and not env.volumetric_fog_enabled and not env.ssil_enabled and not get_viewport().use_taa
	set_graphics_profile(2)
	var high_ok := env.ssr_enabled and env.ssao_enabled and env.volumetric_fog_enabled and env.ssil_enabled and get_viewport().use_taa
	if asphalt.normal_texture == null or concrete.normal_texture == null or not asphalt.normal_enabled or wet>=dry or not is_equal_approx(dry,restored) or not low_ok or not high_ok:
		push_error("ENVIRONMENT_ART_TEST material/profile check failed")
		return
	print("ENVIRONMENT_ART_TEST material/profile state verified; rendering not tested")

var _urban_vendors := 0
var _urban_lots := 0

func _urban_mat(c: Color) -> StandardMaterial3D:
	if not _urban_mats.has(c):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 0.91
		# Weather only the existing compound walls; preserve paint, road markings and signs.
		if c.is_equal_approx(Color(0.70,0.67,0.60)) or c.is_equal_approx(Color(0.69,0.66,0.60)):
			mat.albedo_texture = preload("res://assets/bellandur_full/plaster_weathering.png")
			mat.normal_enabled = true
			mat.normal_texture = preload("res://assets/bellandur_full/concrete_micro_normal.png")
			mat.normal_scale = 0.25
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE*0.65
		_urban_mats[c] = mat
	return _urban_mats[c] as StandardMaterial3D

func _urban_box(at: Vector3, size: Vector3, mat: Material, solid := false) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	if solid:
		_box_collider(size,at)

func _urban_frontage(kind: String, x: float, width: float, side: float) -> void:
	# Public walk remains |z|=4.3..6.3. The private frontage starts beyond it.
	var concrete := _bellandur_art.urban_surface("concrete_source")
	var wall := _urban_mat(Color(0.76,0.72,0.63))
	var trim := _urban_mat(Color(0.40,0.39,0.34))
	_urban_box(Vector3(x,-0.002,side*7.0),Vector3(width,0.024,1.4),concrete)
	if kind=="kirana_shop":
		return # no boundary wall in front of a commercial entrance
	var gap := 3.2 if kind=="apartment" else 1.8
	var segment := (width-gap)*0.5
	for s in [-1.0,1.0]:
		var cx: float = x+s*(gap*0.5+segment*0.5)
		_urban_box(Vector3(cx,0.49,side*7.02),Vector3(segment,0.98,0.20),wall,true)
		_urban_box(Vector3(cx,1.01,side*7.02),Vector3(segment,0.08,0.26),trim)
		_urban_box(Vector3(x+s*(gap*0.5+0.1),0.60,side*7.02),Vector3(0.22,1.20,0.30),wall,true)
	# A shallow entrance pad, no new floor collision.
	_urban_box(Vector3(x,0.008,side*7.0),Vector3(gap,0.024,1.4),concrete)

func _urban_vendor(key: String,x: float,side: float,depth: float) -> void:
	var model := _bellandur_art.prop(key)
	if model == null:
		return
	var size: Vector3 = model.get_meta("visual_size")
	var at := Vector3(x,0.015,side*depth)
	# No vendor may intrude into the existing 2 m pedestrian through-zone.
	if absf(at.z)-size.z*0.5<6.32:
		model.free()
		return
	var concrete := _bellandur_art.urban_surface("concrete_source")
	_urban_box(Vector3(x,-0.002,side*depth),Vector3(maxf(2.1,size.x+0.5),0.026,maxf(1.55,size.z+0.25)),concrete)
	model.position = at
	model.rotation.y = 0.0 if side<0.0 else PI
	add_child(model)
	_box_collider(Vector3(size.x,size.y,size.z),at+Vector3.UP*size.y*0.5)
	_urban_vendors += 1

func _urban_lot(kind: String, at: Vector3, yaw: float, envelope: Vector3) -> void:
	var model := _bellandur_art.building(kind)
	if model == null:
		return
	var size: Vector3 = model.get_meta("visual_size")
	# Fit frontage facing local +Z. On the cross street, rotate the collision dimensions too.
	model.position = at
	model.rotation.y = yaw
	model.position += Vector3(0,0,(envelope.z-size.z)*0.5).rotated(Vector3.UP,yaw)
	add_child(model)
	var turned := absf(sin(yaw))>0.5
	_building_collision(kind,model,size)
	var pad := Vector3(envelope.z,0.025,envelope.x) if turned else Vector3(envelope.x,0.025,envelope.z)
	_urban_box(at+Vector3(0,-0.008,0),pad,_bellandur_art.urban_surface("concrete_source"))
	_urban_lots += 1

func _urban_extension() -> void:
	var asphalt := _bellandur_art.urban_surface("asphalt_source")
	var concrete := _bellandur_art.urban_surface("concrete_source")
	var paint := _urban_mat(Color(0.87,0.87,0.82))
	# Continue Kere Road west from x=-64 to x=-104. No change to the original 128 m core.
	# The x=-84 cross street replaces only the NEW intersection tile.
	for x in [-100.0,-92.0,-84.0,-76.0,-68.0]:
		if x == -84.0:
			_urban_box(Vector3(x,0.012,0),Vector3(8,0.024,7),asphalt)
			continue
		_part("road",Vector3(x,0,0))
		for s in [-1.0,1.0]:
			_part("sidewalk",Vector3(x,0,s*5.3),0.0 if s<0 else PI)
			_part("drain",Vector3(x,0,s*3.9))
			_box_collider(Vector3(8,0.25,2),Vector3(x,0.125,s*5.3))
			_box_collider(Vector3(8,0.20,0.8),Vector3(x,0.10,s*3.9))
	# Same texture and lane scale on the two new side streets.
	for s in [-1.0,1.0]:
		_urban_box(Vector3(-84,0.012,s*35.75),Vector3(7,0.024,64.5),asphalt)
		for q in [-1.0,1.0]:
			_urban_box(Vector3(-84+q*5.3,0.125,s*37.15),Vector3(2,0.25,61.7),concrete,true)
			_urban_box(Vector3(-84+q*3.9,0.10,s*37.15),Vector3(0.8,0.20,61.7),concrete,true)
		# Dash starts beyond the crossing, leaving the junction clear.
		for z in range(9,66,6):
			_urban_box(Vector3(-84,0.028,s*float(z)),Vector3(0.11,0.008,2.7),paint)
		for j in range(7):
			_urban_box(Vector3(-84-2.7+float(j)*0.9,0.028,s*5.2),Vector3(0.40,0.008,1.5),paint)
	# Fixed frontage bands, not scattered standalone buildings. Leave corner shop footprint clear.
	for s in [-1.0,1.0]:
		for x in [-99.0,-70.0]:
			_urban_lot("kirana_shop",Vector3(x,0,s*11.8),0.0 if s<0 else PI,Vector3(5,4.3,6))
		for q in [-1.0,1.0]:
			var yaw: float = PI/2.0 if q<0 else -PI/2.0
			var front_x: float = -84.0+q*6.65
			var max_depth := 15.5 if q<0 else 12.5
			var bands := [16.0,24.0,32.0,40.0,49.0,58.0,67.0]
			for i in range(bands.size()-1):
				var lo: float = bands[i]
				var hi: float = bands[i+1]
				var kind := "kirana_shop" if i<2 else ("apartment" if i in [3,5] else "house_a")
				_market_plot(kind,Vector3(front_x,0,s*(lo+hi)*0.5),yaw,hi-lo,max_depth)
				_urban_lots += 1
	# Sidewalk-adjacent bays on the commercial corners. Vendor footprint stays out of the public path.
	_urban_vendor("food_cart",-99.0,-1.0,7.45)
	_urban_vendor("chai_stall",-70.0,1.0,7.45)
	# Match the playable ends to the perimeter access gates without changing collision floor.
	_urban_box(Vector3(-107,0.012,0),Vector3(6,0.024,7),asphalt)
	_urban_box(Vector3(108,0.012,0),Vector3(4,0.024,7),asphalt)
	# Distant continuation beyond the original playable perimeter; no colliders or navigation changes there.
	for s in [-1.0,1.0]:
		_urban_box(Vector3(s*134.0,-0.005,0),Vector3(48,0.024,7),asphalt)
		for z in [-13.0,13.0]:
			for x in [118.0,131.0,144.0]:
				var model := _bellandur_art.building("kirana_shop" if x==118.0 else "apartment")
				if model == null:
					continue
				model.position = Vector3(s*x,0,z)
				model.rotation.y = 0.0 if z<0 else PI
				add_child(model)
	# Landscaped setback on west of existing residential rows; no new obstacles in the mission district.
	var green := _urban_mat(Color(0.31,0.42,0.27))
	for z in [-86.0,-74.0,74.0,86.0,98.0]:
		_urban_box(Vector3(-84,0.003,z),Vector3(35,0.025,8),green)
		for x in [-99.0,-89.0,-79.0,-69.0]:
			_bellandur_detail("tree",Vector3(x,0.015,z),0.0)
	print("BELLANDUR_URBAN_READY vendors=",_urban_vendors," new_lots=",_urban_lots," western_road=true")


# MAIN STREET: compact, explicitly reserved lots. No changes to road or chapter coordinates.
const MAIN_FRONTAGES := [[-1,-64.0,-56.5,"kirana_shop"],[-1,-56.5,-49.0,"kirana_shop"],[-1,-49.0,-41.5,"kirana_shop"],[-1,-41.5,-34.0,"kirana_shop"],[-1,-34,-30.8,"alley"],[-1,-30.8,-20.5,"kirana_shop"],[-1,-20.5,-16.5,"food_cart"],[-1,-16.5,-9.55,"kirana_shop"],[-1,-9.55,-2.6,"house_a"],[-1,-2.6,1.0,"garden"],[-1,1.0,8.45,"apartment"],[-1,8.45,15.9,"house_c"],[-1,15.9,23.35,"house_a"],[-1,23.35,30.8,"apartment"],[-1,30.8,34,"alley"],[-1,34.0,40.5,"kirana_shop"],[-1,40.5,47.0,"kirana_shop"],[-1,47,50.8,"garden"],[-1,50.8,57.4,"kirana_shop"],[-1,57.4,64.0,"kirana_shop"],[1,-64.0,-55.0,"kirana_shop"],[1,-55.0,-46.0,"kirana_shop"],[1,-46,-41.5,"bus"],[1,-41.5,-34.0,"house_c"],[1,-34,-30.8,"alley"],[1,-30.8,-24.4,"house_a"],[1,-24.4,-20.5,"garden"],[1,-20.5,-13.5,"kirana_shop"],[1,-13.5,-9.5,"chai_stall"],[1,-9.5,-1.8,"house_c"],[1,-1.8,2,"garden"],[1,2.0,9.2,"house_a"],[1,9.2,16.4,"apartment"],[1,16.4,23.6,"house_c"],[1,23.6,30.8,"house_a"],[1,30.8,34,"alley"],[1,34.0,43.0,"kirana_shop"],[1,43,47.5,"bus"],[1,47.5,55.75,"kirana_shop"],[1,55.75,64.0,"kirana_shop"]]
const MAIN_REAR_FRONTAGES := [[-1,-64.0,-54.0,"house_a"],[-1,-54.0,-44.0,"apartment"],[-1,-44.0,-34.0,"house_c"],[-1,-30.8,-22.0,"house_a"],[-1,-22.0,-13.2,"apartment"],[-1,-13.2,-4.4,"house_c"],[-1,-4.4,4.4,"house_a"],[-1,4.4,13.2,"apartment"],[-1,13.2,22.0,"house_c"],[-1,22.0,30.8,"house_a"],[-1,34.0,44.0,"house_a"],[-1,44.0,54.0,"apartment"],[-1,54.0,64.0,"house_c"],[1,-64.0,-54.0,"house_a"],[1,-54.0,-44.0,"apartment"],[1,-44.0,-34.0,"house_c"],[1,-30.8,-22.0,"house_a"],[1,-22.0,-13.2,"apartment"],[1,-13.2,-4.4,"house_c"],[1,-4.4,4.4,"house_a"],[1,4.4,13.2,"apartment"],[1,13.2,22.0,"house_c"],[1,22.0,30.8,"house_a"],[1,34.0,44.0,"house_a"],[1,44.0,54.0,"apartment"],[1,54.0,64.0,"house_c"]]

const MAIN_SHOP_NAMES := ["SRI LAKSHMI STORES","DARSHINI CAFE","BELLANDUR BAKERY","NANDINI MILK POINT","MOBILE REPAIRS","KIRANA & GENERAL","FRESH FRUITS","PHARMACY","TAILOR & ALTERATIONS","UDUPI TIFFIN","STATIONERY","VEGETABLE MARKET"]
var _main_buildings := 0
var _main_shops := 0
var _main_bays := 0

func _planned_main_street() -> void:
	_build_connected_lanes()
	for row in MAIN_FRONTAGES:
		_planned_plot(row,false)
	for row in MAIN_REAR_FRONTAGES:
		_planned_plot(row,true)
	print("BELLANDUR_MAIN_FRONTAGE_READY buildings=",_main_buildings," shops=",_main_shops," bays=",_main_bays," road_unchanged=true")

func _planned_plot(row: Array, rear: bool) -> void:
	var side := float(row[0])
	var left := float(row[1])
	var right := float(row[2])
	var kind := String(row[3])
	var w := right-left
	var x := (left+right)*0.5
	var yaw := 0.0 if side<0.0 else PI
	var wall := _urban_mat(Color(0.70,0.67,0.60))
	var coping := _urban_mat(Color(0.41,0.40,0.36))
	var soil := _urban_mat(Color(0.31,0.32,0.24))
	if kind in ["alley","garden","food_cart","chai_stall","bus"]:
		_main_bays += 1
		# These bays begin OUTSIDE the original 2 m public sidewalk, and are allocated before buildings.
		if kind=="alley":
			return
		if kind=="garden":
			var tree := _bellandur_art.planned_tree()
			if tree != null:
				_urban_box(Vector3(x,0.30,side*8.45),Vector3(minf(w-0.25,2.85),0.10,2.85),soil)
				tree.position = Vector3(x,0.35,side*8.45)
				add_child(tree)
				_box_collider(Vector3(0.45,2.1,0.45),tree.position+Vector3.UP*1.05)
			return
		if kind=="bus":
			var shelter := _street_furniture("bus_shelter",Vector3(x,0.25,side*8.05),yaw)
			if shelter != null:
				_furniture_label(shelter,"KERE ROAD | BUS STOP",Vector3(0,2.06,0.49),34,Color.WHITE)
				_box_collider(Vector3(2.85,1.8,0.12),Vector3(x,1.15,side*8.41))
			return
		var vendor := _bellandur_art.prop(kind)
		if vendor != null:
			var dims: Vector3 = vendor.get_meta("visual_size")
			vendor.position = Vector3(x,0.25,side*8.30)
			vendor.rotation.y = yaw
			add_child(vendor)
			_box_collider(dims,vendor.position+Vector3.UP*dims.y*0.5)
			_urban_vendors += 1
		return
	var commercial := kind=="kirana_shop"
	var front := 21.20 if rear else (6.65 if commercial else 8.0)
	var back := 30.90 if rear else 16.40
	var h := 14.5 if kind=="apartment" else (7.0 if commercial else 9.0)
	var model := _bellandur_art.planned_building(kind,Vector3(w-1.20,h,back-front))
	if model == null:
		push_error("BELLANDUR planned plot cannot fit: "+kind)
		return
	var size: Vector3 = model.get_meta("visual_size")
	model.position = Vector3(x,0.25,side*(front+size.z*0.5))
	model.rotation.y = yaw
	add_child(model)
	_building_collision(kind,model,size)
	_main_buildings += 1
	# Continuous plinths are created once per block in _build_connected_lanes.
	if rear:
		return
	if commercial:
		# Narrow continuous shop lots, no compound wall. Sign panel has its own posts;
		# do not paste a floating sign onto a recess or awning of the source mesh.
		var palette := [Color(0.12,0.29,0.35),Color(0.38,0.17,0.12),Color(0.18,0.34,0.23),Color(0.28,0.24,0.39)]
		var board_mat := _urban_mat(palette[_main_shops%palette.size()])
		var metal := _urban_mat(Color(0.21,0.23,0.23))
		var board_w := minf(w-0.72,size.x*0.94)
		var board_y := clampf(size.y*0.68,2.35,3.35)+0.25
		var board_z := side*6.54
		for post_side in [-1.0,1.0]:
			_urban_box(Vector3(x+post_side*(board_w*0.5-0.06),0.25+(board_y-0.25)*0.5,board_z),Vector3(0.09,board_y-0.25,0.09),metal,true)
		_urban_box(Vector3(x,board_y,board_z),Vector3(board_w,0.38,0.13),board_mat)
		Dressing.sign_text(self,MAIN_SHOP_NAMES[_main_shops%MAIN_SHOP_NAMES.size()],Vector3(x,board_y,side*6.46),yaw,42,Color.WHITE,Dressing.font())
		_main_shops += 1
		return
	# Private residential plot edge: low wall, wide permanently open entrance, short side returns.
	var gate := minf(w-1.0,3.0 if kind=="apartment" else 2.1)
	var segment := (w-0.30-gate)*0.5
	if segment>0.25:
		for q in [-1.0,1.0]:
			var cx: float = x+q*(gate*0.5+segment*0.5)
			_urban_box(Vector3(cx,0.64,side*6.56),Vector3(segment,0.78,0.18),wall,true)
			_urban_box(Vector3(cx,1.05,side*6.56),Vector3(segment,0.06,0.23),coping)
			_urban_box(Vector3(x+q*(gate*0.5+0.09),0.74,side*6.56),Vector3(0.18,0.98,0.23),wall,true)
	# Leave the gate and the entire path between it and the facade free of props.

# Continuous two-lane left-hand traffic. No wrap teleport, hide, delete or respawn.
# Arc-length parameterization keeps position and heading continuous across both U-turns.
func _traffic_pose(distance: float) -> Transform3D:
	var d := fposmod(distance,TRAFFIC_LENGTH)
	var p := Vector3.ZERO
	var forward := Vector3.ZERO
	if d < TRAFFIC_STRAIGHT:
		p = Vector3(TRAFFIC_END-d,0,TRAFFIC_LANE)
		forward = Vector3.LEFT
	elif d < TRAFFIC_STRAIGHT+TRAFFIC_ARC:
		var t := (d-TRAFFIC_STRAIGHT)/TRAFFIC_LANE
		p = Vector3(-TRAFFIC_END-TRAFFIC_LANE*sin(t),0,TRAFFIC_LANE*cos(t))
		forward = Vector3(-cos(t),0,-sin(t))
	elif d < 2.0*TRAFFIC_STRAIGHT+TRAFFIC_ARC:
		p = Vector3(-TRAFFIC_END+d-TRAFFIC_STRAIGHT-TRAFFIC_ARC,0,-TRAFFIC_LANE)
		forward = Vector3.RIGHT
	else:
		var t := (d-2.0*TRAFFIC_STRAIGHT-TRAFFIC_ARC)/TRAFFIC_LANE
		p = Vector3(TRAFFIC_END+TRAFFIC_LANE*sin(t),0,-TRAFFIC_LANE*cos(t))
		forward = Vector3(cos(t),0,sin(t))
	return Transform3D(Basis(Vector3.UP,atan2(forward.x,forward.z)),p)

func _traffic_near_turn(distance: float) -> bool:
	var d := fposmod(distance,TRAFFIC_LENGTH)
	return d < 4.0 or (d > TRAFFIC_STRAIGHT-4.0 and d < TRAFFIC_STRAIGHT+TRAFFIC_ARC+4.0) or d > 2.0*TRAFFIC_STRAIGHT+TRAFFIC_ARC-4.0

func _crossing_ahead(p: Vector3) -> bool:
	# On straight sections the lanes pass either side of the centre line.
	# Anticipate crossings while retaining the separate collision sweep below.
	var gap := player.global_position-p
	if absf(p.x)>TRAFFIC_END-3.0:
		return Vector2(gap.x,gap.z).length()<2.35
	if absf(gap.x)>2.52:return false
	var predicted:=gap.z+player.velocity.z*.46
	return minf(absf(gap.z),absf(predicted))<1.48 or gap.z*predicted<0.

func _traffic_clear(ahead: Transform3D) -> bool:
	var p := ahead.origin
	if _fleet_headway(traffic_distance,auto)<FLEET_GAP:
		return false
	if water_depth_at(p) >= StreetDay.AUTO_STALL:
		return false
	if _crossing_ahead(p):
		return false
	if day.has_method("traffic_blocked") and day.traffic_blocked(p):
		return false
	# Conservative swept shape check, including the prospective orientation at a turn.
	var origin_pose := _chapter_traffic_body.global_transform
	var motion := p-origin_pose.origin
	origin_pose.basis = ahead.basis
	return not _chapter_traffic_body.test_move(origin_pose,motion,null,0.001,false)

func _tick_persistent_traffic(delta: float) -> void:
	var depth := water_depth_at(auto.global_position)
	var allowed := 3.0 if _traffic_near_turn(traffic_distance) else 7.0
	allowed *= lerpf(1.0,0.25,smoothstep(0.05,StreetDay.AUTO_STALL,depth))
	var gap := _fleet_headway(traffic_distance,auto)
	allowed = _traffic_target_speed(allowed,gap)
	var advance := 0.0
	var old_speed := traffic_speed
	var look := _traffic_look(traffic_distance,traffic_speed,gap)
	var blocked := not _traffic_clear(_traffic_pose(traffic_distance+look))
	if depth>=StreetDay.AUTO_STALL:
		allowed = 0.0
		traffic_speed = 0.0
		if day.phase == "storm":
			day.auto_stalled = true
	elif blocked:
		allowed = 0.0
	traffic_speed = move_toward(traffic_speed,allowed,delta*(TRAFFIC_BRAKE if allowed<traffic_speed else 2.8))
	advance = minf(traffic_speed*delta,maxf(0.0,gap-FLEET_GAP))
	var candidate := _traffic_pose(traffic_distance+advance)
	if advance>0.0 and _traffic_clear(candidate):
		traffic_distance = fposmod(traffic_distance+advance,TRAFFIC_LENGTH)
		auto.global_transform = candidate
		for wheel in _traffic_wheels:
			wheel.rotation.x += advance/0.28
	else:
		advance = 0.0
		traffic_speed = 0.0
	_traffic_cabin_tick(auto,traffic_distance,traffic_speed,old_speed,blocked,depth,delta)
	if _traffic_test:
		_traffic_test_elapsed += delta
		_traffic_test_distance += advance
		if _traffic_test_prev.is_finite() and _traffic_test_prev.distance_to(auto.global_position)>0.25:
			push_error("TRAFFIC_TEST discontinuous motion")
			finish_chapter_test(31)
			_traffic_test = false
			return
		_traffic_test_prev = auto.global_position
		if advance <= 0.0:
			_traffic_test_blocked += delta
		else:
			_traffic_test_blocked = 0.0
		if _traffic_test_distance >= TRAFFIC_LENGTH and _fleet_laps_ready():
			print("TRAFFIC_TEST completed continuous lap distance=",_traffic_test_distance," elapsed=",_traffic_test_elapsed)
			print("FLEET_TEST three persistent full laps verified")
			_traffic_test = false
			finish_chapter_test(0)
		elif _traffic_test_elapsed>120.0 or _traffic_test_blocked>15.0:
			push_error("TRAFFIC_TEST route blocked pos="+str(auto.global_position)+" phase="+str(traffic_distance)+" depth="+str(depth))
			_traffic_test = false
			finish_chapter_test(32)

# Side street plots: actual source mesh dimensions, uniform scale and deliberate road-facing orientation.
var _market_plots := 0
var _market_shops := 0
const MARKET_LABELS := ["DARSHINI • TIFFIN","MEDICAL & GENERAL","BELLANDUR BAKERY","TAILORING","MILK & CURD","FRESH VEGETABLES","MOBILE SERVICE","KIRANA STORES"]
func _market_plot(kind: String,front: Vector3,yaw: float,width: float,depth: float) -> void:
	var commercial := kind=="kirana_shop"
	var setback := 0.35 if commercial else 1.35
	var model := _bellandur_art.planned_building(kind,Vector3(width-0.60,13.0 if kind=="apartment" else (8.5 if commercial else 10.0),depth-setback-0.45))
	if model == null:
		push_error("BELLANDUR market asset does not fit: "+kind)
		return
	var dims: Vector3 = model.get_meta("visual_size")
	var facing := Vector3(0,0,1).rotated(Vector3.UP,yaw)
	var lateral := Vector3(1,0,0).rotated(Vector3.UP,yaw)
	var center := front-facing*(setback+dims.z*0.5)
	model.position = center
	model.rotation.y = yaw
	add_child(model)
	_building_collision(kind,model,dims)
	# Ground-level private paving, not another physical layer. Existing terrain remains authoritative.
	var concrete := _bellandur_art.urban_surface("concrete_source")
	_urban_box(front-facing*depth*0.5+Vector3(0,-0.005,0),Vector3(depth,0.025,width-0.08),concrete)
	var wall := _urban_mat(Color(0.69,0.66,0.60))
	if commercial:
		var trim := _urban_mat([Color(0.13,0.29,0.32),Color(0.40,0.18,0.12),Color(0.24,0.35,0.20)][_market_shops%3])
		var sign_w := minf(dims.x*0.94,width-0.8)
		var sign_y := clampf(dims.y*0.66,2.15,3.2)
		var sign_at := front-facing*0.15+Vector3.UP*sign_y
		# Supported freestanding sign avoids altering or floating above source facades.
		for q in [-1.0,1.0]:
			_urban_box(sign_at+lateral*q*(sign_w*0.5-0.05)-Vector3.UP*sign_y*0.5,Vector3(0.09,sign_y,0.09),wall,true)
		_urban_box(sign_at,Vector3(0.13,0.38,sign_w),trim)
		Dressing.sign_text(self,MARKET_LABELS[_market_shops%MARKET_LABELS.size()],sign_at+facing*0.075,yaw,36,Color.WHITE,Dressing.font())
		_market_shops += 1
	else:
		var gate := minf(3.0,width-1.0)
		var length := (width-gate-0.35)*0.5
		for q in [-1.0,1.0]:
			var at: Vector3 = front+lateral*float(q)*(gate*0.5+length*0.5)-facing*0.08+Vector3.UP*0.45
			_urban_box(at,Vector3(0.20,0.90,length),wall,true)
			_urban_box(at+Vector3.UP*0.48,Vector3(0.26,0.06,length),_urban_mat(Color(0.39,0.38,0.34)))
	_market_plots += 1

func _market_civic_extension() -> void:
	var asphalt := _bellandur_art.urban_surface("asphalt_source")
	var concrete := _bellandur_art.urban_surface("concrete_source")
	var paint := _urban_mat(Color(0.87,0.86,0.79))
	# Fill the existing north civic-road termination, wholly within the 220 m playable perimeter.
	# No construction or stormwater-site coordinates change.
	_urban_box(Vector3(88,0.011,-65.75),Vector3(7,0.024,40.5),asphalt)
	for side in [-1.0,1.0]:
		_urban_box(Vector3(88+side*5.3,0.125,-65.75),Vector3(2,0.25,40.5),concrete,true)
		_urban_box(Vector3(88+side*3.9,0.10,-65.75),Vector3(0.8,0.20,40.5),concrete,true)
		var front_x: float = 88.0+float(side)*6.65
		var yaw := PI/2.0 if side<0 else -PI/2.0
		var bands := [-85.0,-76.0,-66.0,-56.0,-46.0]
		for i in range(bands.size()-1):
			var lo: float = bands[i]
			var hi: float = bands[i+1]
			var kind := "kirana_shop" if i>=2 else ("apartment" if i==0 else "house_c")
			_market_plot(kind,Vector3(front_x,0,(lo+hi)*0.5),yaw,hi-lo,12.0)
	for z in range(-82,-47,6):
		_urban_box(Vector3(88,0.028,float(z)),Vector3(0.12,0.008,2.7),paint)
	# A visible turning court instead of an abrupt road ending. All inside perimeter, no new catchment.
	_urban_box(Vector3(88,0.012,-90),Vector3(13,0.024,8),asphalt)
	# Off-street fleet parking on the south-east side, beyond the treatment access road.
	_urban_box(Vector3(97.75,0.007,11.6),Vector3(18.5,0.028,10.52),concrete)
	for x in [88.75,93.25,97.75,102.25,106.75]:
		_urban_box(Vector3(x,0.026,11.5),Vector3(0.10,0.008,6.0),paint)
	_urban_box(Vector3(97.75,0.026,14.5),Vector3(18,0.008,0.10),paint)
	# Two driveway crossings over the old curb, sloping up and down rather than teleporting cars.
	for x in [93.5,102.5]:
		_market_driveway_ramp(x,3.50,4.30,0.0,0.25,concrete)
		_market_driveway_ramp(x,6.30,7.50,0.25,0.0,concrete)
	var post_mat := _urban_mat(Color(0.20,0.25,0.27))
	for x in [96.1,99.4]:
		_urban_box(Vector3(x,1.1,16.4),Vector3(0.10,2.2,0.10),post_mat,true)
	_urban_box(Vector3(97.75,1.95,16.4),Vector3(3.6,0.50,0.13),post_mat)
	Dressing.sign_text(self,"RESPONSE FLEET | PARKING",Vector3(97.75,1.95,16.32),PI,34,Color.WHITE,Dressing.font())
	print("BELLANDUR_MARKET_READY plots=",_market_plots," shops=",_market_shops," parking=4")

func _market_driveway_ramp(x: float,z0: float,z1: float,y0: float,y1: float,mat: Material,width: float = 5.4) -> void:
	var angle := -atan2(y1-y0,z1-z0)
	var basis_ := Basis(Vector3.RIGHT,angle)
	var top := Vector3(x,(y0+y1)*0.5,(z0+z1)*0.5)
	var size_ := Vector3(width,0.10,Vector2(z1-z0,y1-y0).length())
	var body := StaticBody3D.new()
	body.name = "FleetDrivewayRamp"
	body.transform = Transform3D(basis_,top-basis_.y*0.05)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size_
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size_
	visual.mesh = mesh
	visual.material_override = mat
	body.add_child(visual)
	add_child(body)


# Persistent ambient vehicles share the proven road circuit; no visible respawn.
# Arc-length separation avoids sudden overlapping at the seam and on U-turns.
func _spawn_fleet() -> void:
	for i in range(2):
		var phase_distance: float = 180.0 if i==0 else 320.0
		var pose := _traffic_pose(phase_distance)
		var taxi := i==1
		var vehicle: Node3D
		var wheels: Array[Node3D] = []
		if taxi:
			var built := _make_ambient_taxi()
			if built.is_empty():
				push_error("REALISM compact taxi visual unavailable")
				continue
			vehicle = built.node
			wheels.assign(built.wheels)
		else:
			vehicle = _vehicle_visual("auto_rickshaw",pose.origin,0.0)
			if vehicle == null:
				push_error("FLEET vehicle asset unavailable")
				continue
			vehicle.name = "AmbientAuto_2"
			for wheel_name in ["wheel_front","wheel_rear_l","wheel_rear_r"]:
				var wheel := vehicle.find_child(wheel_name,true,false) as Node3D
				if wheel != null:
					wheels.append(wheel)
		vehicle.global_transform = pose
		var dimensions := Vector3(1.60,1.65,3.35) if taxi else Vector3(1.45,1.65,2.65)
		var proxy := _chapter_proxy(vehicle,dimensions,Vector3(0,1.0,0))
		proxy.collision_mask = 3
		proxy.add_to_group("chapter_vehicle")
		_traffic_cabin(vehicle,taxi,taxi)
		_fleet.append({"node":vehicle,"proxy":proxy,"wheels":wheels,"distance":phase_distance,"speed":0.0,"travel":0.0,"blocked":0.0,"cruise":6.8 if i==0 else 7.1,"wheel_radius":0.256 if taxi else 0.28})
	print("FLEET_READY persistent=",_fleet.size()+1)

func _fleet_headway(distance: float, vehicle: Node3D) -> float:
	var gap := TRAFFIC_LENGTH
	if vehicle != auto:
		gap = fposmod(traffic_distance-distance,TRAFFIC_LENGTH)
	for item in _fleet:
		if item.node != vehicle:
			gap = minf(gap,fposmod(float(item.distance)-distance,TRAFFIC_LENGTH))
	return gap

func _fleet_clear(vehicle: Node3D, proxy: AnimatableBody3D, target: Transform3D) -> bool:
	var p := target.origin
	if water_depth_at(p)>=StreetDay.AUTO_STALL:
		return false
	if _crossing_ahead(p):
		return false
	if day.has_method("traffic_blocked") and day.traffic_blocked(p):
		return false
	var from_pose := proxy.global_transform
	var motion := p-from_pose.origin
	from_pose.basis = target.basis
	return not proxy.test_move(from_pose,motion,null,0.001,false)

func _tick_fleet(delta: float) -> void:
	for item in _fleet:
		var vehicle: Node3D = item.node
		var proxy: AnimatableBody3D = item.proxy
		var distance: float = item.distance
		var speed: float = item.speed
		var depth := water_depth_at(vehicle.global_position)
		var allowed: float = 3.0 if _traffic_near_turn(distance) else float(item.cruise)
		allowed *= lerpf(1.0,0.25,smoothstep(0.05,StreetDay.AUTO_STALL,depth))
		var gap := _fleet_headway(distance,vehicle)
		allowed = _traffic_target_speed(allowed,gap)
		var old_speed := speed
		var look := _traffic_look(distance,speed,gap)
		var blocked := not _fleet_clear(vehicle,proxy,_traffic_pose(distance+look))
		if depth>=StreetDay.AUTO_STALL:
			allowed = 0.0
			speed = 0.0
		elif blocked:
			allowed = 0.0
		speed = move_toward(speed,allowed,delta*(TRAFFIC_BRAKE if allowed<speed else 2.8))
		var advance := minf(speed*delta,maxf(0.0,gap-FLEET_GAP))
		var candidate := _traffic_pose(distance+advance)
		if advance>0.0 and _fleet_clear(vehicle,proxy,candidate):
			if _traffic_test and vehicle.global_position.distance_to(candidate.origin)>0.25:
				push_error("FLEET_TEST discontinuous motion")
				_traffic_test = false
				finish_chapter_test(35)
				return
			vehicle.global_transform = candidate
			item.distance = fposmod(distance+advance,TRAFFIC_LENGTH)
			item.travel = float(item.travel)+advance
			item.blocked = 0.0
			for wheel in item.wheels:
				wheel.rotation.x += advance/float(item.wheel_radius)
		else:
			speed = 0.0
			item.blocked = float(item.blocked)+delta
			if _traffic_test and float(item.blocked)>15.0:
				push_error("FLEET_TEST route blocked: "+str(vehicle.name)+" "+str(vehicle.global_position))
				_traffic_test = false
				finish_chapter_test(36)
				return
		item.speed = speed
		_traffic_cabin_tick(vehicle,float(item.distance),speed,old_speed,blocked,depth,delta)

func _fleet_laps_ready() -> bool:
	if _fleet.size()!=2:
		return false
	for item in _fleet:
		if float(item.travel)<TRAFFIC_LENGTH:
			return false
	return true

# Occupants and vehicle lights are visual children only. They never enter mission NPC lists.
var _traffic_cabins: Dictionary = {}
const OCCUPANT_DRIVER := preload("res://assets/bellandur_full/seated_driver.glb")
const OCCUPANT_PASSENGER := preload("res://assets/bellandur_full/seated_passenger.glb")
const TRAFFIC_BRAKE := 5.0

func _copy_traffic_visual(source: Node3D, parent: Node3D, mapping: Dictionary) -> void:
	# Copy only the known visual tree, not the player's physics, scripts or lights.
	var copy: Node3D
	if source is MeshInstance3D:
		var original := source as MeshInstance3D
		var mesh := MeshInstance3D.new()
		mesh.mesh = original.mesh
		mesh.cast_shadow = original.cast_shadow
		if original.material_override != null:
			mesh.material_override = original.material_override.duplicate() as Material
		if mesh.mesh != null:
			for index in range(mesh.mesh.get_surface_count()):
				var surface_mat := original.get_surface_override_material(index)
				if surface_mat != null:
					mesh.set_surface_override_material(index,surface_mat.duplicate() as Material)
		copy = mesh
	elif source.get_class() == "Node3D":
		copy = Node3D.new()
	else:
		return
	copy.transform = source.transform
	copy.visible = source.visible
	parent.add_child(copy)
	mapping[source.get_instance_id()] = copy
	for child in source.get_children():
		if child is Node3D:
			_copy_traffic_visual(child as Node3D,copy,mapping)

func _make_ambient_taxi() -> Dictionary:
	# Use the same shaped compact-car shell already built by Chapter 1.
	# The independent root stays unscaled so its collision and route remain in world meters.
	var template := find_child("ChapterCompactCar",true,false) as Node3D
	if template == null:
		return {}
	var car := Node3D.new()
	car.name = "AmbientCompactTaxi"
	add_child(car)
	var visual := Node3D.new()
	visual.scale = Vector3.ONE*0.80
	car.add_child(visual)
	var mapping: Dictionary = {}
	for child in template.get_children():
		if child is Node3D:
			_copy_traffic_visual(child as Node3D,visual,mapping)
	var wheels: Array[Node3D] = []
	for record in day._vehicles:
		if record.body == template:
			for old_wheel in record.wheels:
				var wheel := mapping.get(old_wheel.get_instance_id(),null) as Node3D
				if wheel != null:
					wheels.append(wheel)
	if wheels.size()!=4:
		car.queue_free()
		return {}
	# Recolor the independent body panels, not the controllable car's materials.
	for child in visual.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		var material := mesh.material_override as StandardMaterial3D
		if material != null and material.albedo_color.is_equal_approx(Color(0.15,0.36,0.56)):
			material.albedo_color = Color(0.80,0.76,0.64)
	# Taxi roof marker and two small dark cabin sun visors.
	_traffic_fixture(car,Vector3(0,1.65,-0.12),Vector3(0.43,0.10,0.20),Color(0.92,0.74,0.26))
	return {"node":car,"wheels":wheels}

func _traffic_fixture(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> StandardMaterial3D:
	var fixture := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	fixture.mesh = shape
	fixture.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.29
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 0.0
	fixture.material_override = mat
	fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fixture)
	return mat

func _seat_occupant(vehicle: Node3D, seat: Vector3, driver: bool, size: float) -> Node3D:
	var packed: PackedScene = OCCUPANT_DRIVER if driver else OCCUPANT_PASSENGER
	var model := packed.instantiate() as Node3D
	if model == null:
		return null
	model.name = "SeatedDriver" if driver else "SeatedPassenger"
	model.position = seat
	model.scale = Vector3.ONE*size
	vehicle.add_child(model)
	var head:=model.find_child("OccupantHead",true,false) as Node3D
	if chapter_mode and is_instance_valid(head):
		model.set_meta("cast_id","man" if driver else "woman")
		var pose=_civilian_visual(model,"npc_man" if driver else "npc_woman")
		if pose!=null:
			pose.seated()
			pose._model.position.y=-.69
			pose.human.cabin_head=head
			pose.human.lifting=driver
	return head

func _traffic_cabin(vehicle: Node3D, taxi: bool, passenger: bool) -> void:
	# The auto GLB has opaque glass. Make a private material so the driver is visible.
	# Do this before adding the occupants and preserve all other geometry.
	if not taxi:
		for child in vehicle.find_children("*","MeshInstance3D",true,false):
			var mesh := child as MeshInstance3D
			if "glass" in str(mesh.name).to_lower():
				var glass := StandardMaterial3D.new()
				glass.albedo_color = Color(0.60,0.72,0.75,0.19)
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass.cull_mode = BaseMaterial3D.CULL_DISABLED
				glass.roughness = 0.18
				mesh.material_override = glass
	var head := _seat_occupant(vehicle,Vector3(0.32,0.82,-0.20) if taxi else Vector3(0,0.96,0.24),true,0.70)
	if head == null:
		push_error("REALISM driver model missing head")
	var rider: Node3D
	if passenger:
		rider = _seat_occupant(vehicle,Vector3(-0.32,0.82,-0.20) if taxi else Vector3(0.25,0.94,-0.79),false,0.68)
		if rider == null:
			push_error("REALISM passenger model missing head")
	var rear_z := -1.65 if taxi else -1.255
	var side := 0.58
	var lamp_y := 0.68 if taxi else 0.82
	var red := Color(0.86,0.055,0.035)
	var amber := Color(1.0,0.40,0.035)
	var tail_l := _traffic_fixture(vehicle,Vector3(side,lamp_y,rear_z),Vector3(0.13,0.10,0.035),red)
	var tail_r := _traffic_fixture(vehicle,Vector3(-side,lamp_y,rear_z),Vector3(0.13,0.10,0.035),red)
	var turn_l := _traffic_fixture(vehicle,Vector3(side,lamp_y-0.13,rear_z),Vector3(0.13,0.065,0.035),amber)
	var turn_r := _traffic_fixture(vehicle,Vector3(-side,lamp_y-0.13,rear_z),Vector3(0.13,0.065,0.035),amber)
	var front_z := 1.65 if taxi else 1.16
	var headlights: Array[StandardMaterial3D] = []
	for x in ([-0.51,0.51] if taxi else [0.0]):
		headlights.append(_traffic_fixture(vehicle,Vector3(float(x),0.69 if taxi else 0.88,front_z),Vector3(0.18,0.10,0.032),Color(1.0,0.94,0.79)))
	_traffic_cabins[vehicle.get_instance_id()] = {"head":head,"rider":rider,"tail_l":tail_l,"tail_r":tail_r,"turn_l":turn_l,"turn_r":turn_r,"headlights":headlights,"taxi":taxi,"state":"idle","time":0.0}

func _traffic_target_speed(cruise: float, gap: float) -> float:
	# Limit speed by both headway and stopping distance, never by a teleport/reset.
	var space := maxf(0.0,gap-FLEET_GAP)
	return minf(cruise,minf(sqrt(2.0*TRAFFIC_BRAKE*space),space*0.8))

func _traffic_look(distance: float, speed: float, gap: float) -> float:
	var range_m := clampf(1.7+speed*0.40+speed*speed/(2.0*TRAFFIC_BRAKE),2.1,6.5)
	if _traffic_near_turn(distance):
		range_m = minf(range_m,2.1)
	return minf(range_m,maxf(0.1,gap-FLEET_GAP*0.5))

func _traffic_cabin_tick(vehicle: Node3D, distance: float, speed: float, old_speed: float, blocked: bool, depth: float, delta: float) -> void:
	var cabin: Dictionary = _traffic_cabins.get(vehicle.get_instance_id(),{})
	if cabin.is_empty():
		return
	cabin.time = float(cabin.time)+delta
	var hazard := depth>=StreetDay.AUTO_STALL
	var waiting := blocked or speed<0.12
	var braking := waiting or speed<old_speed-0.015
	var turning := _traffic_near_turn(distance)
	cabin.state = "flood_stop" if hazard else ("yielding" if waiting else ("turning" if turning else "cruising"))
	var blink := fposmod(float(cabin.time),0.8)<0.4
	var tail_energy := 2.8 if braking else (0.65 if rain_intensity>0.12 else 0.0)
	var left_lamp: StandardMaterial3D = cabin.tail_l
	var right_lamp: StandardMaterial3D = cabin.tail_r
	left_lamp.emission_energy_multiplier = tail_energy
	right_lamp.emission_energy_multiplier = tail_energy
	var left_signal: StandardMaterial3D = cabin.turn_l
	var right_signal: StandardMaterial3D = cabin.turn_r
	left_signal.emission_energy_multiplier = 3.0 if hazard and blink else 0.0
	right_signal.emission_energy_multiplier = 3.0 if (hazard or turning) and blink else 0.0
	for headlight in cabin.headlights:
		headlight.emission_energy_multiplier = 2.0 if rain_intensity>0.12 else 0.0
	var head: Node3D = cabin.head
	if is_instance_valid(head):
		# Look toward the turning path or an obstruction, with bounded head motion.
		var target := -0.23 if turning else (0.16*sin(float(cabin.time)*1.8) if waiting else 0.025*sin(float(cabin.time)*0.8))
		head.rotation.y = lerpf(head.rotation.y,target,1.0-exp(-5.0*delta))
	var rider: Node3D = cabin.rider
	if is_instance_valid(rider):
		rider.rotation.y = 0.17*sin(float(cabin.time)*0.7)

func _verify_traffic_realism() -> void:
	var drivers := 0
	var passengers := 0
	var taxis := 0
	for record in _traffic_cabins.values():
		if is_instance_valid(record.head):
			drivers += 1
		if is_instance_valid(record.rider):
			passengers += 1
		if bool(record.taxi):
			taxis += 1
	if drivers!=3 or passengers!=2 or taxis!=1:
		push_error("REALISM cabin counts failed: %d %d %d" % [drivers,passengers,taxis])
		return
	if _traffic_target_speed(7.0,7.0)!=0.0 or _traffic_target_speed(7.0,9.0)>=7.0 or not is_equal_approx(_traffic_target_speed(7.0,30.0),7.0):
		push_error("REALISM headway regression")
		return
	# Verify actual lamp state in the live scene before resetting it.
	_traffic_cabin_tick(auto,70.0,0.0,4.0,true,StreetDay.AUTO_STALL,0.01)
	var record: Dictionary = _traffic_cabins[auto.get_instance_id()]
	var tail: StandardMaterial3D = record.tail_r
	var hazard_lamp: StandardMaterial3D = record.turn_r
	if str(record.state)!="flood_stop" or tail.emission_energy_multiplier<=0.0 or hazard_lamp.emission_energy_multiplier<=0.0:
		push_error("REALISM brake/hazard lamp regression")
		return
	_traffic_cabin_tick(auto,70.0,4.0,4.0,false,0.0,0.01)
	print("REALISM_TRAFFIC_READY drivers=3 passengers=2 taxis=1 lamps_and_headway_verified")


# The previous 2.1 m service strip and disconnected alley pads created false dead ends.
# Continuous single collision slabs avoid seams between individual private plots.
var _apartment_shape: ConcavePolygonShape3D
var _apartment_colliders: int = 0
var _walkway_verified: bool = false
var _walkway_ticks: int = 0

func _build_connected_lanes() -> void:
	var asphalt := _bellandur_art.urban_surface("asphalt_source")
	var concrete := _bellandur_art.urban_surface("concrete_source")
	var edge := _urban_mat(Color(0.71,0.70,0.65))
	var joint := _urban_mat(Color(0.43,0.43,0.40))
	for side in [-1.0,1.0]:
		# Entire block surface, including the gaps between buildings, is finished.
		_urban_box(Vector3(0,0.125,side*11.445),Vector3(128,0.25,10.21),concrete,true)
		_urban_box(Vector3(0,0.125,side*27.225),Vector3(128,0.25,12.35),concrete,true)
		# Shared residential lane, 4.4 m clear between the two plinths.
		_urban_box(Vector3(0,0.012,side*18.8),Vector3(128,0.024,4.4),asphalt)
		for z in [16.65,20.95]:
			_urban_box(Vector3(0,0.027,side*float(z)),Vector3(128,0.008,0.10),edge)
		# Scored paving joints; visual only and flush, never extra collision edges.
		for x in range(-60,64,6):
			_urban_box(Vector3(float(x),0.253,side*11.445),Vector3(0.025,0.005,10.18),joint)
			_urban_box(Vector3(float(x),0.253,side*27.225),Vector3(0.025,0.005,12.32),joint)
		# Two signed-through corridors per side; no wall, bollard or prop in their center.
		for x in [-32.4,32.4]:
			# Sloped kerb crossings are actual collision geometry, not decorative ramps.
			if side>0.0:
				_market_driveway_ramp(float(x),16.55,17.35,0.25,0.0,concrete,2.4)
				_market_driveway_ramp(float(x),20.25,21.05,0.0,0.25,concrete,2.4)
			else:
				_market_driveway_ramp(float(x),-17.35,-16.55,0.0,0.25,concrete,2.4)
				_market_driveway_ramp(float(x),-21.05,-20.25,0.25,0.0,concrete,2.4)
			# Mark pedestrian crossing at the lane, not a raised obstruction.
			for j in range(5):
				_urban_box(Vector3(float(x)-1.2+float(j)*0.6,0.029,side*18.8),Vector3(0.28,0.008,3.7),edge)
	print("WALKABLE_DISTRICT_READY lanes=2 width_m=4.4 alleys=4 continuous_plinths=true")

func _building_collision(kind: String, model: Node3D, dimensions: Vector3) -> void:
	# Apartment ground floors have real open stilts. A whole-building box blocks invisible air.
	if kind == "apartment":
		var visual := model.get_child(0) as MeshInstance3D
		if visual != null and visual.mesh != null:
			if _apartment_shape == null:
				_apartment_shape = visual.mesh.create_trimesh_shape()
				if _apartment_shape != null:
					_apartment_shape.backface_collision = true
			if _apartment_shape != null:
				var body := StaticBody3D.new()
				body.name = "ApartmentMeshCollision"
				var col := CollisionShape3D.new()
				col.shape = _apartment_shape
				# Exactly the same uniform scale and translation as the rendered mesh.
				col.transform = visual.transform
				body.add_child(col)
				model.add_child(body)
				_apartment_colliders += 1
				return
		push_error("WALKWAY apartment mesh collision unavailable")
	# Solid houses and shops retain conservative physics, with rotated footprints.
	var turned := absf(sin(model.rotation.y))>0.5
	var box_size := Vector3(dimensions.z,dimensions.y,dimensions.x) if turned else dimensions
	_box_collider(box_size,model.position+Vector3.UP*dimensions.y*0.5)

func _walkable_ground(at: Vector3, mask: int = 3) -> Vector3:
	var state := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.9,at-Vector3.UP*0.65,mask,[player.get_rid()])
	var hit := state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.7 or hit.position.y< -0.06 or hit.position.y>0.36:
		return Vector3.INF
	var feet: Vector3 = hit.position+Vector3.UP*0.07
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = cap
	query.transform = Transform3D(Basis.IDENTITY,feet+Vector3.UP*0.85)
	query.collision_mask = mask
	query.exclude = [player.get_rid()]
	if not state.intersect_shape(query,1).is_empty():
		return Vector3.INF
	return feet

func _verify_walkways() -> bool:
	var samples: int = 0
	for side in [-1.0,1.0]:
		for i in range(253):
			var pos := Vector3(-63.0+float(i)*0.5,0.0,float(side)*18.8)
			if not _walkable_ground(pos,1).is_finite():
				push_error("WALKWAY_TEST blocked lane at "+str(pos))
				return false
			samples += 1
		for x in [-32.4,32.4]:
			for i in range(52):
				var pos := Vector3(float(x),0.0,float(side)*(6.5+float(i)*0.5))
				# The curb transition is expected to be stepable (0.25 m). Test the
				# actual lane and plinth interiors, not the vertical curb face.
				if absf(absf(pos.z)-16.55)<0.40 or absf(absf(pos.z)-21.05)<0.40:
					continue
				if not _walkable_ground(pos,1).is_finite():
					push_error("WALKWAY_TEST blocked alley at "+str(pos))
					return false
				samples += 1
	if _apartment_colliders<20:
		push_error("WALKWAY_TEST apartment mesh collider count too low")
		return false
	print("WALKWAY_TEST clear_ground_samples=",samples," apartment_mesh_colliders=",_apartment_colliders)
	return true

func pedestrian_recovery(at: Vector3) -> Vector3:
	# Explicit user action only. Not a flood escape, mission skip, or arbitrary teleport.
	if water_depth_at(at)>0.12 or absf(at.x)>65.0 or absf(at.z)>34.0:
		return Vector3.INF
	var side := -1.0 if at.z<0.0 else 1.0
	var best := Vector3.INF
	var best_distance := 12.0
	for z in [5.3,18.8,32.0]:
		for offset in [0.0,-1.0,1.0,-2.0,2.0,-4.0,4.0,-6.0,6.0]:
			var point := Vector3(clampf(at.x+float(offset),-62.5,62.5),0,float(z)*side)
			var dist := Vector2(point.x-at.x,point.z-at.z).length()
			if dist>=best_distance or water_depth_at(point)>0.12:
				continue
			var candidate := _walkable_ground(point)
			if candidate.is_finite():
				best = candidate
				best_distance = dist
	return best
