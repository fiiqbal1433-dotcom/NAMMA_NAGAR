extends Node3D
## World expansion: collision-aware vehicles, seating, flood zones, and a live command panel.
## District depths are game simulation estimates, not a calibrated hydraulic model.
const Ward := preload("res://scripts/ward.gd")
const JobsScript := preload("res://scripts/street_jobs.gd")
var street: Node3D
var zones: Array[Dictionary] = []
var vehicles: Array[Dictionary] = []
var active: Dictionary = {}
var traffic: Dictionary = {}
var seated := false
var _seat_exit := Vector3.ZERO
var _hint: Label
var _panel: PanelContainer
var _panel_text: Label
var _risks := PackedFloat32Array()
var _preview_lines: Array[String] = []
var _preview_key := ""
var _clock := 0.0
var _splash: GPUParticles3D

func setup(s: Node3D) -> void:
	street = s
	# Main flood mesh stays in charge of the existing scoring and jobs.
	_zone("West Kere Road", Rect2(-64, -6.6, 42, 13.2), 0.76, 0, 8)
	_zone("East Kere Road", Rect2(-2, -6.6, 66, 13.2), 0.84, 14, 21)
	_zone("East junction", Rect2(64, -5.8, 42, 11.6), 0.68, -1, -1)
	_zone("Hospital road", Rect2(82.5, -45.5, 11, 39.7), 0.85, -1, -1)
	_zone("Narrow lane", Rect2(85.4, -75.5, 5.2, 30), 1.0, -1, -1)
	_add_narrow_lane()
	for n in street.get_children():
		if n is Node3D and n.has_meta("nn_vehicle"):
			_register_vehicle(n)
	for c in street.evacuation.citizens:
		var model: Node3D = c.npc.node
		var b := AnimatableBody3D.new()
		b.name = "CitizenBody"
		b.collision_layer = 2
		b.collision_mask = 0
		b.sync_to_physics = false
		var sh := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.23 if c.npc.prefix == "kavya" else 0.28
		cap.height = 1.25 if c.npc.prefix == "kavya" else 1.65
		sh.shape = cap
		sh.position.y = cap.height / 2.0
		b.add_child(sh)
		model.add_child(b)
	street.player.collision_mask = 3
	# Spring arm ignores pedestrian bodies to avoid snapping in a crowd.
	street.player.arm.collision_mask = 1
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	street._hud_missions.add_child(_hint)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", street._hud_panel_style())
	street._hud_root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -260
	_panel.offset_right = 260
	_panel.offset_top = -165
	_panel.offset_bottom = 165
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_panel_text = Label.new()
	_panel_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_text.add_theme_font_size_override("font_size", 18)
	scroll.add_child(_panel_text)
	_panel.hide()
	_make_splash()
	print("WORLD_UPGRADE_READY zones=", zones.size(), " vehicles=", vehicles.size())

func _box(at: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var n := MeshInstance3D.new()
	n.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.86
	n.material_override = mat
	n.position = at
	add_child(n)
	if solid:
		street._box_collider(size, at)

func _add_narrow_lane() -> void:
	# Connected northbound residential lane, 3.4m carriageway with walkable edges.
	_box(Vector3(88, 0.008, -60.5), Vector3(3.4, 0.035, 30), Color(0.19, 0.20, 0.21))
	for x in [85.85, 90.15]:
		_box(Vector3(x, 0.09, -60.5), Vector3(0.9, 0.18, 30), Color(0.54, 0.51, 0.47), true)
	for z in [-53.5, -66.5]:
		for x in [81.0, 95.0]:
			street._core_building("house_b" if x < 88 else "house_c", Vector3(x, 0, z), PI / 2.0 if x < 88 else -PI / 2.0)
			street._box_collider(Vector3(8.0, 8.0, 7.5), Vector3(x, 4.0, z))
	# Keep the world floor within the visible ground plane.
	street._box_collider(Vector3(0.4, 4, 216), Vector3(-108, 2, 0))
	street._box_collider(Vector3(0.4, 4, 216), Vector3(108, 2, 0))
	street._box_collider(Vector3(216, 4, 0.4), Vector3(0, 2, -108))
	street._box_collider(Vector3(216, 4, 0.4), Vector3(0, 2, 108))

func _zone(title: String, area: Rect2, factor: float, tile_a: int, tile_b: int) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = area.size
	mesh.subdivide_width = maxi(2, int(area.size.x))
	mesh.subdivide_depth = maxi(2, int(area.size.y))
	var n := MeshInstance3D.new()
	n.mesh = mesh
	var mat := street.water.material_override.duplicate() as ShaderMaterial
	mat.set_shader_parameter("half_size", area.size / 2.0)
	mat.set_shader_parameter("flow_direction", Vector2(0.1, -1.0) if area.size.y > area.size.x else Vector2(1.0, 0.12))
	n.material_override = mat
	n.position = Vector3(area.get_center().x, -0.12, area.get_center().y)
	n.visible = false
	add_child(n)
	zones.append({"name": title, "rect": area, "mesh": n, "factor": factor, "a": tile_a, "b": tile_b, "peak": 0.0, "height": -0.12})

func set_forecast(risk: PackedFloat32Array) -> void:
	_risks = risk.duplicate()

func start_storm(truth: PackedFloat32Array) -> void:
	for z in zones:
		var r := 0.0
		if z.a >= 0:
			for x in range(int(z.a), int(z.b) + 1):
				r += truth[street.ward.idx(x, 18)]
			r /= float(z.b - z.a + 1)
		else:
			# Unmapped district: scenario-driven runoff from local storm severity.
			r = clampf(0.55 * street.day._truth + 0.45 * clampf(street.ward.rain / 150.0, 0.0, 1.0), 0.0, 1.0)
		z.peak = clampf(lerpf(-0.02, 0.70, smoothstep(0.28, 0.92, r)) * float(z.factor), 0.0, 0.72)

func _update_water(delta: float) -> void:
	for z in zones:
		var target := -0.12
		if street.day.phase == "storm":
			var f := clampf(street.day._t / maxf(0.1, street.day.storm_len), 0.0, 1.0)
			target = lerpf(-0.12, float(z.peak), street.day._intensity(f))
		var rate := 0.18 if target > float(z.height) else 0.018
		if street.day.phase == "dawn" or street.day.phase == "morning":
			rate = 0.15
		z.height = move_toward(float(z.height), target, rate * delta)
		var n: MeshInstance3D = z.mesh
		n.position.y = z.height
		n.visible = z.height > 0.035
		n.material_override.set_shader_parameter("night", street.water.material_override.get_shader_parameter("night"))
		n.material_override.set_shader_parameter("rain_amount", street.rain_intensity)
		n.material_override.set_shader_parameter("flow_strength", clampf(float(z.height) * 2.0, 0.0, 1.0))

func surface_at(p: Vector3) -> float:
	var h := -0.12
	var bounds: Vector2 = street.water_x()
	if p.x >= bounds.x and p.x <= bounds.y and absf(p.z) <= 6.6:
		h = street.water_level
	for z in zones:
		var area: Rect2 = z.rect
		if area.has_point(Vector2(p.x, p.z)):
			h = maxf(h, z.height)
	return h

func depth_at(p: Vector3) -> float:
	return maxf(0.0, surface_at(p) - p.y)

func _register_vehicle(visual: Node3D) -> void:
	var kind: String = visual.get_meta("nn_vehicle")
	var size := Vector3(1.5, 1.95, 2.65)
	if kind == "ambulance":
		size = Vector3(2.14, 2.60, 4.70)
	elif kind == "rescue_truck":
		size = Vector3(2.24, 2.25, 5.08)
	elif kind == "compact_car":
		size = Vector3(2.18, 1.76, 4.19)
	var body := CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.collision_layer = 1
	body.collision_mask = 3
	body.position = visual.position
	body.rotation = visual.rotation
	street.add_child(body)
	visual.reparent(body, false)
	visual.transform = Transform3D.IDENTITY
	var sh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	sh.shape = box
	sh.position.y = size.y * 0.5 + 0.03
	body.add_child(sh)
	var v := {"body": body, "visual": visual, "size": size, "kind": kind, "speed": 0.0, "home": body.global_transform}
	vehicles.append(v)
	if visual == street.auto:
		traffic = v

func _nearest_vehicle() -> Dictionary:
	var best: Dictionary = {}
	var distance := 3.6
	for v in vehicles:
		if v.body == traffic.get("body"):
			continue # autonomous Raju stays a citizen, not a stealable vehicle
		var b: CharacterBody3D = v.body
		var d: float = street.player.global_position.distance_to(b.global_position)
		if d < distance:
			var ex: Array[RID] = [street.player.get_rid(), b.get_rid()]
			var q := PhysicsRayQueryParameters3D.create(street.player.global_position + Vector3.UP, b.global_position + Vector3.UP, 1, ex)
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
			best = v
			distance = d
	return best

func _free_position(p: Vector3, exclude: Array[RID]) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.72
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.88)
	q.collision_mask = 3
	q.exclude = exclude
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _ground(p: Vector3, exclude: Array[RID]) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.0, p.z), Vector3(p.x, -0.4, p.z), 1, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var point: Vector3 = hit.position
		if point.y <= 0.4:
			return point + Vector3.UP * 0.025
	return Vector3.INF

var _vehicle_requested := false
var _seat_requested := false
var _rescue_requested := false
func request_vehicle() -> void:
	_vehicle_requested = true
func request_seat() -> void:
	_seat_requested = true
func request_rescue() -> void:
	_rescue_requested = true

func _toggle_vehicle() -> void:
	if street.player.busy or seated:
		return
	var p: CharacterBody3D = street.player
	if active.is_empty():
		var v := _nearest_vehicle()
		if v.is_empty():
			return
		active = v
		var b: CharacterBody3D = v.body
		p.external_control = true
		p.velocity = Vector3.ZERO
		p.collision_layer = 0
		p.collision_mask = 0
		p.model.hide()
		p.arm.add_excluded_object(b.get_rid())
		p.arm.spring_length = 5.4
		p.pivot.rotation.y = b.rotation.y + PI
	else:
		if absf(float(active.speed)) > 0.5:
			return
		var b: CharacterBody3D = active.body
		var size: Vector3 = active.size
		var ex: Array[RID] = [p.get_rid()]
		for side in [1.0, -1.0]:
			var at := _ground(b.to_global(Vector3(side * (size.x * 0.5 + 0.75), 0, 0)), ex)
			if at != Vector3.INF and _free_position(at, ex) and depth_at(at) < 0.5:
				p.global_position = at
				p.arm.remove_excluded_object(b.get_rid())
				p.arm.spring_length = 3.8
				p.collision_layer = 1
				p.collision_mask = 3
				p.external_control = false
				p.model.show()
				active = {}
				return

func _toggle_seat() -> void:
	var p: CharacterBody3D = street.player
	if p.busy or not active.is_empty():
		return
	if seated:
		var ex: Array[RID] = [p.get_rid()]
		for candidate in [_seat_exit, p.global_position + Vector3(0, 0, 0.65), p.global_position + Vector3(0.9, 0, 0.4)]:
			var at := _ground(candidate, ex)
			if at != Vector3.INF and _free_position(at, ex):
				p.set_sitting(false)
				p.global_position = at
				seated = false
				return
		return
	for x in [-35.0, 34.0]:
		var seat := Vector3(x, 0.25, -6.0)
		if p.global_position.distance_to(seat) < 1.8 and depth_at(seat) < 0.03:
			# Only use a real, imported bench.
			if not ResourceLoader.exists("res://assets/street/furniture/namma_bench.glb"):
				return
			var ex: Array[RID] = [p.get_rid()]
			if not _free_position(Vector3(x, 0.275, -5.39), ex):
				return
			_seat_exit = p.global_position
			p.set_sitting(true)
			p.model.rotation.y = 0.0
			p.global_position = Vector3(x, 0.25, -5.39)
			seated = true
			return

func _drive(v: Dictionary, delta: float, controlled: bool) -> void:
	var b: CharacterBody3D = v.body
	var depth := depth_at(b.global_position + Vector3(0, 0.03, 0))
	var goal := 0.0
	if controlled:
		var throttle := (1.0 if Input.is_physical_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_S) else 0.0)
		var turn := (1.0 if Input.is_physical_key_pressed(KEY_A) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_D) else 0.0)
		goal = throttle * (9.0 if throttle >= 0.0 else 3.0) * (1.0 - 0.70 * smoothstep(0.03, 0.32, depth))
		if depth > 0.43 or Input.is_physical_key_pressed(KEY_SPACE):
			goal = 0.0
		if absf(float(v.speed)) > 0.2:
			var old_y := b.rotation.y
			b.rotation.y += turn * signf(float(v.speed)) * delta * 1.25 * clampf(absf(float(v.speed)) / 2.0, 0.25, 1.0)
			if b.test_move(b.global_transform, Vector3.ZERO, null, 0.001, true):
				b.rotation.y = old_y
	else:
		var ahead := b.global_position + Vector3(-2.3, 0, 0)
		var stopped := depth_at(ahead) > 0.30
		goal = 0.0 if stopped else 7.0
		if stopped and street.day.phase == "storm":
			street.day.auto_stalled = true
	v.speed = move_toward(float(v.speed), goal, delta * (12.0 if goal == 0.0 else 5.0))
	var forward := b.global_transform.basis.z.normalized() if controlled else Vector3.LEFT
	b.velocity = forward * float(v.speed)
	if b.move_and_slide():
		v.speed = 0.0
	if not controlled and b.global_position.x < -69.5:
		var at := Vector3(69.0, 0, 1.75)
		var ex: Array[RID] = [b.get_rid()]
		var box := BoxShape3D.new()
		box.size = v.size
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(b.global_transform.basis, at + Vector3.UP * (box.size.y / 2.0 + 0.03))
		q.collision_mask = 3
		q.exclude = ex
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			b.global_position = at
	for name_ in ["wheel_front", "wheel_rear_l", "wheel_rear_r", "wheel_l_front", "wheel_r_front", "wheel_l_rear", "wheel_r_rear"]:
		var wheel := (v.visual as Node3D).find_child(name_, true, false) as Node3D
		if wheel != null:
			wheel.rotation.x += delta * float(v.speed) / 0.28

func _make_splash() -> void:
	_splash = GPUParticles3D.new()
	_splash.amount = 100
	_splash.lifetime = 0.55
	_splash.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 65.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0, -9.8, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.30, 0.025, 0.30)
	_splash.process_material = pm
	var mesh := SphereMesh.new()
	mesh.radius = 0.023
	mesh.height = 0.046
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.47, 0.34, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	_splash.draw_pass_1 = mesh
	add_child(_splash)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(street):
		return
	_update_water(delta)
	if _vehicle_requested:
		_vehicle_requested = false
		_toggle_vehicle()
	if _seat_requested:
		_seat_requested = false
		_toggle_seat()
	if _rescue_requested:
		_rescue_requested = false
		if active.is_empty() and not seated:
			street.evacuation.interact_rescue()
		elif not active.is_empty():
			street.evacuation.interact_vehicle_rescue(active)
	if not traffic.is_empty():
		_drive(traffic, delta, false)
	if not active.is_empty():
		_drive(active, delta, true)
		var b: CharacterBody3D = active.body
		street.player.global_position = b.global_position + Vector3.UP * 0.7
	var p: CharacterBody3D = street.player
	p.wade_depth = depth_at(p.global_position)
	var moving: bool = p.get_real_velocity().length() > 0.45 if active.is_empty() else absf(float(active.speed)) > 0.5
	var splash_depth: float = p.wade_depth if active.is_empty() else depth_at(p.global_position - Vector3.UP * 0.7)
	_splash.emitting = moving and splash_depth > 0.045 and not seated
	_splash.global_position = Vector3(p.global_position.x, maxf(0.03, surface_at(p.global_position)), p.global_position.z)
	_clock += delta
	if _clock >= 0.2:
		_clock = 0.0
		_update_ui()

func toggle_panel() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_preview_key = ""
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Read-only scenario previews. These use the ward rule, not extra model calls.
func _update_previews() -> void:
	var key := "%d:%s:%s:%f" % [street.ward.day, street.day.phase, str(street.ward.actions), street.ward.budget]
	if key == _preview_key:
		return
	_preview_key = key
	_preview_lines.clear()
	if street.day.phase != "morning":
		return
	var baseline: float = street.mean_here(street.ward.fallback_risk())
	var options: Array[Dictionary] = []
	for site in JobsScript.SITES:
		if street.jobs.done.has(site.id):
			continue
		var cost: float = Ward.ACTIONS[site.id].cost
		if cost > street.ward.budget:
			continue
		var predicted: float = street.mean_here(street.ward.fallback_risk({"id": site.id, "x": site.tile, "z": 18}))
		options.append({"id": site.id, "cost": cost, "risk": predicted, "gain": (baseline - predicted) / maxf(cost, 0.01)})
	options.sort_custom(func(a, b): return a.gain > b.gain)
	_preview_lines.append("Rule-based planning previews (not model inference):")
	for i in range(mini(3, options.size())):
		var o: Dictionary = options[i]
		_preview_lines.append("  %s • ₹%.1fL • %.0f%% → %.0f%%" % [Ward.ACTIONS[o.id].name, o.cost, baseline * 100.0, float(o.risk) * 100.0])
	if options.is_empty():
		_preview_lines.append("  No affordable remaining interventions.")

func _update_ui() -> void:
	var t := "[H] Command panel  •  [R] Escort citizen  •  [F] Vehicle  •  [C] Sit"
	if not active.is_empty():
		t = "%s | %.0f km/h\nW/S drive • A/D steer • Space brake • F exit • R rescue passenger" % [str(active.kind).capitalize(), absf(float(active.speed)) * 3.6]
	elif seated:
		t = "Seated • [C] Stand up"
	elif not _nearest_vehicle().is_empty():
		t += "\n[F] Enter nearby vehicle"
	_hint.text = t
	if not _panel.visible:
		return
	var totals: Dictionary = street.evacuation.counts()
	var lines := ["MONSOON COMMAND  |  [H] Close", "Day %d • ₹%.1fL remaining" % [street.ward.day + 1, street.ward.budget], "Forecast: %s" % street.ai_source, "Kere Road risk: %.0f%%" % (street.risk_here * 100.0)]
	if street.ai_source.begins_with("OpenVINO"):
		lines.append("Measured inference: %.2f ms" % street.ai_ms)
	else:
		lines.append("Rule fallback; no model inference measurement")
	if _risks.size() >= Ward.N:
		var top := []
		for x in range(6, 22):
			top.append({"tile": x, "risk": _risks[street.ward.idx(x, 18)]})
		top.sort_custom(func(a, b): return a.risk > b.risk)
		for i in range(3):
			lines.append("  Tile %d: %.0f%%" % [top[i].tile, top[i].risk * 100.0])
	lines.append("Citizens: %d safe | %d waiting | %d assisted" % [totals.safe, totals.waiting, street.evacuation.rescued_today])
	lines.append("Current water surfaces (simulation):")
	for z in zones:
		lines.append("  %s: %.0f cm" % [z.name, maxf(0.0, z.height) * 100.0])
	lines.append("District runoff is scenario-based; not an independent AI forecast.")
	_update_previews()
	for line in _preview_lines:
		if street.day.phase == "morning":
			lines.append(line)
	if street.campaign != null and street.day.phase in ["storm", "recovery"]:
		var maximum := 0.0
		for z in range(-34, -17, 2):
			maximum = maxf(maximum, depth_at(Vector3(90, 0.05, z)))
		lines.append("Hospital supply corridor: %.0f cm maximum sampled depth" % (maximum * 100.0))
		lines.append("Delivery: wait for water to recede" if maximum > 0.20 else "Delivery: corridor water is within the game limit")
	_panel_text.text = "\n".join(lines)
