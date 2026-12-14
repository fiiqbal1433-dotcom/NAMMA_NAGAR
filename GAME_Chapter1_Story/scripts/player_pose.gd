extends RefCounted
## NAMMA NAGAR - visual-only procedural animation for namma_field_officer.glb.
## Four two-bone skins retain the original shoulder/hip nodes used by the jobs system.
## No movement, camera, collision, AI or NPC animation is changed.

const LIMBS := ["player_ArmL", "player_ArmR", "player_LegL", "player_LegR"]
const REQUIRED := ["_skin_mesh", "_skin_mesh", "_pants_mesh", "_pants_mesh"]
const JOINTS := [Vector3(-0.069, -0.263, 0.007), Vector3(0.069, -0.263, 0.007),
		Vector3(-0.018, -0.400, 0.010), Vector3(0.018, -0.400, 0.010)]
const HIP_KEYS := [-0.34, -0.12, 0.15, 0.36, 0.10, -0.30, -0.34]
const KNEE_KEYS := [0.10, 0.24, 0.10, 0.20, 1.00, 0.42, 0.10]

var human
var _model: Node3D
var _limbs: Array[Node3D] = []
var _skeletons: Array[Skeleton3D] = []
var _angles := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _rest_position: Vector3
var _rest_pitch: float
var _phase := 0.0
var _idle_time := 0.0
var _motion := 0.0
var _run := 0.0
var _moving := false


func setup(m: Node3D) -> bool:
	_model = m
	_rest_position = m.position
	_rest_pitch = m.rotation.x
	# Prepare all meshes before altering any live nodes. Only the new asset qualifies.
	var prepared: Array = []
	for i in range(LIMBS.size()):
		var limb := m.get_node_or_null(NodePath(LIMBS[i])) as Node3D
		if limb == null or not limb.has_node(NodePath(LIMBS[i] + REQUIRED[i])):
			return false
		_limbs.append(limb)
		var entries: Array = []
		for child in limb.get_children():
			var part := child as MeshInstance3D
			if part == null:
				continue
			if part.mesh == null or part.skin != null or not part.transform.is_equal_approx(Transform3D.IDENTITY):
				return false
			var replacement := _weighted_mesh(part.mesh, JOINTS[i], 0.055 if i < 2 else 0.10)
			if replacement == null:
				return false
			entries.append([part, replacement])
		if entries.is_empty():
			return false
		prepared.append(entries)
	for i in range(LIMBS.size()):
		var sk := Skeleton3D.new()
		sk.name = "JointRig"
		sk.add_bone("Upper")
		sk.add_bone("Lower")
		sk.set_bone_parent(1, 0)
		var lower_rest := Transform3D(Basis.IDENTITY, JOINTS[i])
		sk.set_bone_rest(0, Transform3D.IDENTITY)
		sk.set_bone_rest(1, lower_rest)
		sk.reset_bone_poses()
		_limbs[i].add_child(sk)
		_skeletons.append(sk)
		var skin := Skin.new()
		skin.add_bind(0, Transform3D.IDENTITY)
		skin.add_bind(1, lower_rest.affine_inverse())
		for entry in prepared[i]:
			var part: MeshInstance3D = entry[0]
			var replacement: ArrayMesh = entry[1]
			var overrides: Array[Material] = []
			for surface in range(part.mesh.get_surface_count()):
				overrides.append(part.get_surface_override_material(surface))
			part.mesh = replacement
			part.skin = skin
			part.skeleton = part.get_path_to(sk)
			part.custom_aabb = AABB(Vector3(-1.0, -1.2, -1.0), Vector3(2.0, 2.0, 2.0))
			for surface in range(overrides.size()):
				part.set_surface_override_material(surface, overrides[surface])
	human=preload("res://kere/performance.gd").new()
	human.bind(m,self,m.get_meta("cast_id","officer"))
	print("KERE RIG ",human.role," bones=",human.get_bone_count())
	return true


func _weighted_mesh(original: Mesh, joint: Vector3, blend: float) -> ArrayMesh:
	var result := ArrayMesh.new()
	var source := original as ArrayMesh
	if source == null or source.get_surface_count() == 0:
		return null
	for s in range(source.get_surface_count()):
		var arrays: Array = original.surface_get_arrays(s)
		if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null:
			return null
		if arrays[Mesh.ARRAY_BONES] != null or arrays[Mesh.ARRAY_WEIGHTS] != null:
			return null
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(vertices.size() * 4)
		weights.resize(vertices.size() * 4)
		for v in range(vertices.size()):
			var w := 1.0 - smoothstep(joint.y - blend, joint.y + blend, vertices[v].y)
			var base := v * 4
			bones[base] = 0
			bones[base + 1] = 1
			weights[base] = 1.0 - w
			weights[base + 1] = w
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		result.add_surface_from_arrays(source.surface_get_primitive_type(s), arrays)
		if result.get_surface_count() != s + 1:
			return null
		result.surface_set_material(s, original.surface_get_material(s))
	return result


func _curve(keys: Array, p: float) -> float:
	var at := fposmod(p, 1.0) * float(keys.size() - 1)
	var i := mini(int(at), keys.size() - 2)
	return lerpf(float(keys[i]), float(keys[i + 1]), smoothstep(0.0, 1.0, at - float(i)))


func _bend(i: int, target: float, weight: float) -> void:
	_angles[i] = lerpf(_angles[i], target, weight)
	_skeletons[i].set_bone_pose_rotation(1, Quaternion(Vector3.RIGHT, _angles[i]))


## Return true once per footfall, for the existing footstep audio signal.
func animate(speed: float, delta: float, grounded: bool, wade := 0.0) -> bool:
	human.seated=false
	_idle_time += delta
	var weight := 1.0 - exp(-12.0 * delta)
	if not grounded:
		for side in range(2):
			_limbs[side].rotation.x = lerpf(_limbs[side].rotation.x,-0.40,weight)
			_limbs[side+2].rotation.x = lerpf(_limbs[side+2].rotation.x,-0.28 if side == 0 else 0.14,weight)
			_bend(side,-0.55,weight)
			_bend(side+2,0.48,weight)
		_model.position.y = lerpf(_model.position.y,_rest_position.y,weight)
		_model.rotation.x = lerpf(_model.rotation.x,_rest_pitch+0.06,weight)
		_moving = false
		return false
	var active := speed > 0.18 and grounded
	_motion = lerpf(_motion, smoothstep(0.18, 1.8, speed) if active else 0.0, weight)
	_run = lerpf(_run, smoothstep(2.5, 5.6, speed), weight)
	var previous_step := int(floor(_phase * 2.0))
	if active:
		# Match the gait to actual speed rather than the Shift key.
		_phase += delta * clampf(speed / lerpf(1.42, 2.65, _run), 0.25, 2.30)
	var contact := active and speed > 0.5 and _moving and int(floor(_phase * 2.0)) != previous_step
	_phase = fposmod(_phase, 1.0)
	_moving = active
	var breath := sin(_idle_time * TAU / 3.6)
	for side in range(2):
		var p := fposmod(_phase + float(side) * 0.5, 1.0)
		var hip := _curve(HIP_KEYS, p) * lerpf(1.0, 1.65, _run) * _motion
		var knee := _curve(KNEE_KEYS, p) * lerpf(1.0, 1.45, _run) * _motion + 0.28*wade*_motion
		var shoulder := -hip * lerpf(0.75, 0.85, _run) - 0.03 - 0.22*wade*_motion
		var elbow := -lerpf(0.10, 0.95, _run) * _motion - (0.055 + 0.025 * breath) * (1.0 - _motion)
		_limbs[side].rotation.x = lerpf(_limbs[side].rotation.x, shoulder, weight)
		_limbs[side + 2].rotation.x = lerpf(_limbs[side + 2].rotation.x, hip, weight)
		_bend(side, elbow, weight)
		_bend(side + 2, knee, weight)
	var bob := (0.5 - 0.5 * cos(_phase * TAU * 2.0)) * lerpf(0.012, 0.032, _run) * _motion
	_model.position.y = lerpf(_model.position.y, _rest_position.y + bob + breath * 0.003 * (1.0 - _motion), weight)
	_model.rotation.x = lerpf(_model.rotation.x, _rest_pitch + (_run * 0.09 + wade*0.12)*_motion, weight)
	return contact


## Existing job animation controls shoulders and hips; restore a neutral lower-joint pose.
func prepare_work(delta: float) -> void:
	human.seated=false
	var weight := 1.0 - exp(-18.0 * delta)
	for i in range(4):
		_bend(i, 0.0, weight)
	_model.position.y = lerpf(_model.position.y, _rest_position.y, weight)
	_model.rotation.x = lerpf(_model.rotation.x, _rest_pitch, weight)
	_motion = 0.0
	_run = 0.0
	_moving = false

func seated() -> void:
	human.seated=true
	_model.position = _rest_position
	_model.rotation.x = 0.0
	for i in range(2):
		_limbs[i].rotation.x = -0.90
		_limbs[i+2].rotation.x = -1.48
		_bend(i,-0.60,1.0)
		_bend(i+2,1.48,1.0)
	_motion = 0.0
	_run = 0.0
	_moving = false
