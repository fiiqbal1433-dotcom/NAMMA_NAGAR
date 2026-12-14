extends Node3D
## Additive environment: source GLB is copied without edits. Chapter 1 remains separate.
const PlayerScript = preload("res://scripts/player.gd")
const MAP_PATH = "res://assets/bellandur_full/Namma_Nagar_Bellandur_Character.glb"
const ROAD_POINTS = [Vector2(58,-142),Vector2(58,-159),Vector2(58,-154),Vector2(59,-173),Vector2(58,-149),Vector2(57,-136),Vector2(58,-164),Vector2(56,-125),Vector2(53,-107),Vector2(55,-120),Vector2(58,-169),Vector2(57,-131),Vector2(54,-115),Vector2(59,-200),Vector2(58,-177),Vector2(58,-182),Vector2(48,-87),Vector2(58,-187),Vector2(51,-100),Vector2(58,-192),Vector2(50,-95),Vector2(58,-204),Vector2(49,-91),Vector2(57,-225)]
var player: CharacterBody3D
var spawn := Vector3.ZERO
var mesh_count := 0
var collision_count := 0
var testing := false

func _ready() -> void:
	testing = "--bellandur-glb-test" in OS.get_cmdline_user_args()
	var packed := load(MAP_PATH) as PackedScene
	if packed == null:
		_fail("Imported GLB could not be loaded")
		return
	var world := packed.instantiate() as Node3D
	if world == null:
		_fail("Imported GLB root is not Node3D")
		return
	add_child(world)
	_add_collision(world)
	if mesh_count < 1300 or collision_count == 0:
		_fail("Unexpected imported mesh/collider count: %d / %d" % [mesh_count, collision_count])
		return
	var environment := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100.0
	add_child(sun)
	# Physics objects must be registered before ray and capsule queries.
	await get_tree().physics_frame
	await get_tree().physics_frame
	spawn = _find_spawn()
	if not spawn.is_finite():
		_fail("No clear road spawn found")
		return
	var avatar := _load_avatar()
	if avatar == null:
		_fail("Existing Chapter 1 player model missing")
		return
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.name = "Player"
	add_child(player)
	player.setup(avatar)
	player.global_position = spawn
	player.pivot.rotation.y = 0.0
	player.camera.far = 1800.0
	player.camera.make_current()
	player.accept_input = not testing
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "NAMMA NAGAR | BELLANDUR\nWASD Walk   Shift Sprint   Space Jump   Mouse Look\nR Reset   F8 Chapter 1 (restarts chapter)"
	label.position = Vector2(20,16)
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",6)
	layer.add_child(label)
	if not testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("BELLANDUR_GLB_READY meshes=",mesh_count," colliders=",collision_count," spawn=",spawn)
	if testing:
		for i in range(60):
			await get_tree().physics_frame
		if not player.is_on_floor() or player.global_position.distance_to(spawn)>1.0:
			_fail("Player failed grounded spawn test")
			return
		print("BELLANDUR_GLB_TEST grounded")
		get_tree().quit(0)

func _fail(message: String) -> void:
	push_error("BELLANDUR_GLB: " + message)
	if testing:
		get_tree().quit(1)

func _load_avatar() -> Node3D:
	var path := "res://assets/street/namma_field_officer.glb"
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var instance := scene.instantiate()
			var candidate := instance as Node3D
			if candidate == null or not candidate.has_node("player_ArmL"):
				candidate = instance.find_child("player",true,false) as Node3D
			if candidate != null and candidate.has_node("player_ArmL") and candidate.has_node("player_ArmR") and candidate.has_node("player_LegL") and candidate.has_node("player_LegR"):
				if candidate != instance:
					candidate.get_parent().remove_child(candidate)
					instance.free()
				return candidate
			instance.free()
	var kit_scene := load("res://assets/street/street_kit.glb") as PackedScene
	if kit_scene == null:
		return null
	var kit := kit_scene.instantiate()
	var model := kit.get_node_or_null("player") as Node3D
	var result: Node3D = model.duplicate() as Node3D if model != null else null
	kit.free()
	return result

func _add_collision(node: Node) -> void:
	# Visual geometry is never changed. Only physics collision excludes very small details and road paint.
	if node is MeshInstance3D:
		var m := node as MeshInstance3D
		if m.mesh != null:
			mesh_count += 1
			var extent := m.get_aabb().size * m.global_transform.basis.get_scale().abs()
			var title := String(m.name).to_lower()
			if m.is_visible_in_tree() and not "lane and crossing paint" in title and maxf(extent.x,maxf(extent.y,extent.z)) >= 0.5:
				m.create_trimesh_collision()
				collision_count += 1
	for child in node.get_children():
		_add_collision(child)

func _find_spawn() -> Vector3:
	var space := get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.74
	for point in ROAD_POINTS:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x,2.0,point.y),Vector3(point.x,-0.3,point.y))
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var ground: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		if absf(ground.y-0.058)>0.12 or normal.y < 0.8:
			continue
		var shape_query := PhysicsShapeQueryParameters3D.new()
		shape_query.shape = capsule
		shape_query.transform = Transform3D(Basis.IDENTITY,ground+Vector3.UP*0.96)
		if space.intersect_shape(shape_query,1).is_empty():
			return ground+Vector3.UP*0.10
	return Vector3.INF

func _physics_process(_delta: float) -> void:
	if is_instance_valid(player) and (player.global_position.y < spawn.y-12.0 or absf(player.global_position.x)>395.0 or absf(player.global_position.z)>355.0):
		_reset_player()

func _reset_player() -> void:
	if is_instance_valid(player):
		player.global_position = spawn
		player.velocity = Vector3.ZERO

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_R:
		_reset_player()
	elif event.keycode == KEY_F8:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://scenes/street.tscn")
