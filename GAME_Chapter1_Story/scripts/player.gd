extends CharacterBody3D
## Third-person player: WASD relative to camera, Shift to sprint, mouse look (click to capture, Esc to release).
## The kit model ("player" from street_kit.glb) is added by street.gd as child "Model".

const WALK := 2.4
const SPRINT := 5.6
const GROUND_ACCEL := 9.2
const GROUND_BRAKE := 13.5
const AIR_ACCEL := 2.6
const GRAVITY := 17.6
const JUMP_SPEED := 4.28
var _jump_buffer := 0.0
var _warning_delay := 0.0
var _ledge_grace := 0.0
var _recovery_requested := false
const STEP := 0.35
const MOUSE_SENS := 0.0028

signal stepped                 # a foot hit the ground (for footstep sounds)
signal work_stroke             # one pull of the shovel while busy

var model: Node3D
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var _phase := 0.0
var _prefix := "player"
const PlayerPose := preload("res://scripts/player_pose.gd")
var _pose: PlayerPose
var _wade := 0.0
var busy := false          # true while doing a task (e.g. clearing a drain): no walking, work animation
var face_target := Vector3.INF
var accept_input := true   # false for scripted screenshot runs
var auto_move := Vector2.ZERO   # scripted runs: held "input" direction (x = strafe, y = -forward)


func setup(kit_model: Node3D) -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.59
	shape.shape = cap
	shape.position.y = cap.height * 0.5
	add_child(shape)
	model = kit_model
	model.scale *= 0.87
	model.name = "Model"
	add_child(model)
	_pose = PlayerPose.new()
	if not _pose.setup(model):
		_pose = null
		push_warning("PLAYER_POSE: model mismatch; using original animation.")
	pivot = Node3D.new()
	pivot.name = "CamPivot"
	pivot.position.y = 1.40
	pivot.rotation = Vector3(-0.092, PI / 2, 0)
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.spring_length = 3.78
	arm.margin = 0.2
	arm.position.x = 0.0           # centered collision sweep
	var probe := SphereShape3D.new()
	probe.radius = 0.2
	arm.shape = probe
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.fov = 58
	camera.far = 400
	camera.current = true
	camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_IDLE_STEP
	arm.add_child(camera)
	floor_constant_speed = true
	floor_stop_on_slope = true
	floor_snap_length = 0.22
	floor_max_angle = deg_to_rad(50)


func _unhandled_input(event: InputEvent) -> void:
	if not accept_input:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_U or event.keycode == KEY_U):
		_recovery_requested = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE):
		request_jump()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		arm.spring_length = clampf(arm.spring_length+(-0.35 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.35),1.7,5.0)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * MOUSE_SENS
		pivot.rotation.x = clampf(pivot.rotation.x - event.relative.y * MOUSE_SENS, -0.65, 0.10)


# During captured walking, Space must reach the controller before HUD focus can consume it.
func _input(event: InputEvent) -> void:
	if not accept_input or not is_physics_processing() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		request_jump()
		get_viewport().set_input_as_handled()

func request_jump() -> void:
	if accept_input and not busy and is_physics_processing():
		_jump_buffer = 0.12


func _input_dir() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	return v.normalized()


func _process(_delta: float) -> void:
	# Avoid the helmet filling the screen when the camera is compressed by a nearby wall.
	if is_instance_valid(model) and is_instance_valid(camera) and is_instance_valid(arm):
		model.visible = not camera.current or arm.get_hit_length()>=0.85

func _physics_process(delta: float) -> void:
	if _recovery_requested:
		_recovery_requested = false
		var street_node := get_parent()
		if accept_input and not busy and street_node.has_method("pedestrian_recovery") and street_node.get("chapter_mode") == true and street_node.day.stage not in ["rescue_house","rescue_arrival"] and not (street_node.day.stage == "first_storm" and street_node.day._disaster_shown):
			var safe: Vector3 = street_node.pedestrian_recovery(global_position)
			if safe.is_finite():
				global_position = safe
				velocity = Vector3.ZERO
				_jump_buffer = 0.0
				street_node.day._set_notice("Returned to a clear nearby path.")
				return
			street_node.day._set_notice("No safe nearby dry path for recovery.")
	var inp := Vector2.ZERO if busy else (_input_dir() if accept_input else auto_move)
	if busy:
		_work(delta)
	var yaw := pivot.rotation.y
	var dir := Vector3(inp.x, 0, inp.y).rotated(Vector3.UP, yaw)
	var sprint := accept_input and Input.is_physical_key_pressed(KEY_SHIFT)
	var target := dir * (SPRINT if sprint else WALK)
	var world := get_parent()
	_wade = 0.0
	var depth := 0.0
	if world.has_method("water_depth_at") and world.get("chapter_mode") == true:
		depth = world.water_depth_at(global_position)
		_wade = smoothstep(0.10,0.85,depth)
		var allowed := lerpf(SPRINT, WALK, smoothstep(0.12,0.45,depth))
		target = target.limit_length(allowed) * lerpf(1.0,0.30,smoothstep(0.08,1.15,depth))
		_warning_delay=maxf(0,_warning_delay-delta)
		if depth>.62 and _warning_delay<=0.0 and accept_input:
			world.day._set_notice("Deep water • turn back toward higher ground.")
			_warning_delay=5
		if depth>.85 and world.water_depth_at(global_position+dir*.6)>depth+.002:
			target=Vector3.ZERO
		var mud:float=world.get_meta("street_silt",0.0)
		if absf(global_position.z)<6.0 or (global_position.z>30 and global_position.x>0):
			target*=1.0-.18*mud
	var grounded := is_on_floor()
	if grounded and velocity.y<=0.0:
		_ledge_grace = 0.09
	else:
		_ledge_grace = maxf(0.0,_ledge_grace-delta)
	var accel := AIR_ACCEL
	if grounded:
		accel = GROUND_BRAKE if dir.is_zero_approx() else GROUND_ACCEL
	var horizontal := Vector2(velocity.x,velocity.z)
	if grounded and horizontal.length_squared() > 0.25 and not dir.is_zero_approx():
		# Shed lateral speed before reversing, with less grip on soaked pavement.
		var grip := 1.0 - 0.21 * clampf(float(world.get_meta("street_silt",0.0)) + _wade,0.0,1.0)
		var alignment := horizontal.normalized().dot(Vector2(dir.x,dir.z).normalized())
		accel *= grip * lerpf(.71,1.0,smoothstep(-1.0,.6,alignment))
	if grounded or not dir.is_zero_approx():
		horizontal = horizontal.move_toward(Vector2(target.x,target.z),accel*delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	var jumping := _jump_buffer > 0.0 and _ledge_grace > 0.0 and not busy and accept_input and depth < 0.40
	_jump_buffer = maxf(0.0,_jump_buffer-delta)
	if jumping:
		_ledge_grace = 0.0
		_jump_buffer = 0.0
	velocity.y = JUMP_SPEED * lerpf(1.0,0.72,smoothstep(0.0,0.40,depth)) if jumping else (0.0 if is_on_floor() else velocity.y - GRAVITY * delta)
	if not jumping and grounded and not busy:
		_step_up(delta)
	var drop := -velocity.y
	move_and_slide()
	if not grounded and is_on_floor() and _pose!=null:
		_pose.human.shock=clampf((drop-1.3)*.27,0,1)
		if drop>2.6: stepped.emit()
	var flat := Vector2(velocity.x, velocity.z)
	if not busy and flat.length() > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(flat.x, flat.y), 1.0-exp(-10.5 * delta))
	if not busy:
		_animate(flat.length(), delta)


## Shovelling/raking motion while busy: lean in, arms reach down and pull back.
func _work(delta: float) -> void:
	if _pose != null:
		_pose.prepare_work(delta)
	var before := sin(_phase)
	_phase += delta * 5.0
	if before > 0.0 and sin(_phase) <= 0.0:
		work_stroke.emit()
	if face_target != Vector3.INF:
		var to := face_target - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 10.0 * delta)
	var pull := (sin(_phase) + 1.0) * 0.5
	model.get_node(_prefix + "_ArmL").rotation.x = -0.6 - pull * 0.8
	model.get_node(_prefix + "_ArmR").rotation.x = -0.6 - pull * 0.8
	model.get_node(_prefix + "_LegL").rotation.x = -0.35
	model.get_node(_prefix + "_LegR").rotation.x = 0.25


func _step_up(delta: float) -> void:
	# Climb kerbs: if blocked horizontally but free one step higher, lift the body.
	var motion := Vector3(velocity.x, 0, velocity.z) * delta
	if motion.length() < 0.001 or not is_on_floor():
		return
	if test_move(global_transform, motion):
		var raised := global_transform.translated(Vector3.UP * STEP)
		# Probe to the front of the 30 cm capsule. With only a single
		# frame of travel the downward sweep can catch the kerb's vertical face.
		var probe := motion.normalized()*maxf(.34,motion.length())
		if not test_move(global_transform, Vector3.UP * STEP) and not test_move(raised, probe):
			var down:=KinematicCollision3D.new()
			if test_move(raised.translated(probe),Vector3.DOWN*(STEP+.02),down) and down.get_normal().y>cos(floor_max_angle):
				global_position.y+=clampf(STEP+down.get_travel().y+.003,0,STEP)


func _animate(speed: float, delta: float) -> void:
	if _pose != null:
		var actual := get_real_velocity()
		if _pose.animate(Vector2(actual.x, actual.z).length(), delta, is_on_floor(), _wade):
			stepped.emit()
		return
	if not is_on_floor():
		swing(model,_prefix,0.6,0.45)
		return
	var before := sin(_phase)
	_phase += delta * (2.0 + speed * 2.6)
	if speed > 0.5 and signf(before) != signf(sin(_phase)):
		stepped.emit()               # legs pass each other twice per stride: one footfall each
	var amp := clampf(speed / SPRINT, 0.0, 1.0) * 0.9
	swing(model, _prefix, _phase, amp)


static func swing(m: Node3D, prefix: String, phase: float, amp: float) -> void:
	var s := sin(phase) * amp
	m.get_node(prefix + "_LegL").rotation.x = s
	m.get_node(prefix + "_LegR").rotation.x = -s
	m.get_node(prefix + "_ArmL").rotation.x = -s * 0.8
	m.get_node(prefix + "_ArmR").rotation.x = s * 0.8

## Visual seat pose; controller is suspended by Chapter One while mounted.
func chapter_seat_pose() -> void:
	_recovery_requested = false
	model.show()
	_jump_buffer = 0.0
	_ledge_grace = 0.0
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	if _pose != null:
		_pose.seated()
	else:
		for limb in ["player_ArmL","player_ArmR"]:
			var node := model.get_node_or_null(limb) as Node3D
			if node != null:
				node.rotation.x = -0.85
		for limb in ["player_LegL","player_LegR"]:
			var node := model.get_node_or_null(limb) as Node3D
			if node != null:
				node.rotation.x = -1.35

func chapter_unseat_pose() -> void:
	_recovery_requested = false
	model.show()
	_jump_buffer = 0.0
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	if _pose != null:
		_pose.prepare_work(1.0)
	for limb in ["player_ArmL","player_ArmR","player_LegL","player_LegR"]:
		var node := model.get_node_or_null(limb) as Node3D
		if node != null:
			node.rotation.x = 0.0
