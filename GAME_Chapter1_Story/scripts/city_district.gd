extends Node3D
## East district: visual and walkable extension only. No ward or AI remapping.
## Existing street ends at x=64; ground already extends to x,z +/-110.

var _materials: Dictionary = {}

func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.84
		_materials[color] = mat
	return _materials[color] as StandardMaterial3D


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color)
	instance.position = at
	parent.add_child(instance)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		parent.add_child(body)
	return instance


func _label(parent: Node3D, wording: String, at: Vector3, font_size_: int, pixel: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = wording
	label.position = at
	label.font_size = font_size_
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = color
	label.no_depth_test = false
	parent.add_child(label)


func _slab(at: Vector3, size: Vector3, color: Color) -> void:
	_box(self, at, size, color, true)


func setup(lights: Array[OmniLight3D]) -> void:
	name = "EastDistrict"
	var asphalt := Color(0.18, 0.19, 0.20)
	var concrete := Color(0.56, 0.53, 0.49)
	var marking := Color(0.88, 0.86, 0.76)
	# T-junction: extend Kere Road east; new northbound street at x=88.
	_box(self, Vector3(85, 0.005, 0), Vector3(42, 0.03, 7), asphalt)
	_box(self, Vector3(88, 0.006, -24.5), Vector3(7, 0.03, 42), asphalt)
	# Walkable footpaths, broken at the junction mouth.
	_slab(Vector3(74, 0.125, -5.3), Vector3(20, 0.25, 2), concrete)
	_slab(Vector3(99, 0.125, -5.3), Vector3(14, 0.25, 2), concrete)
	# Leave a 7 m vehicle entrance to the basin access road at x=67.
	_slab(Vector3(88.5, 0.125, 5.3), Vector3(35, 0.25, 2), concrete)
	_slab(Vector3(82.7, 0.125, -25.5), Vector3(2, 0.25, 40), concrete)
	_slab(Vector3(93.3, 0.125, -25.5), Vector3(2, 0.25, 40), concrete)
	# Dashed centerlines with a gap across the junction.
	for x in [67.0, 73.0, 79.0, 97.0, 103.0]:
		_box(self, Vector3(x, 0.026, 0), Vector3(2.8, 0.008, 0.12), marking)
	for z in [-13.0, -19.0, -25.0, -31.0, -37.0, -43.0]:
		_box(self, Vector3(88, 0.027, z), Vector3(0.12, 0.008, 2.8), marking)
	# Zebra crossings on each arm, outside the center of the junction.
	for i in range(7):
		var p := -2.7 + i * 0.9
		_box(self, Vector3(80.5, 0.027, p), Vector3(1.7, 0.008, 0.42), marking)
		_box(self, Vector3(95.5, 0.027, p), Vector3(1.7, 0.008, 0.42), marking)
		_box(self, Vector3(88 + p, 0.028, -8.0), Vector3(0.42, 0.008, 1.7), marking)
	# Keep all facilities clear of roads and original backdrop geometry.
	_facility("School", "KERE PUBLIC SCHOOL", Vector3(75.5, 0, -29), PI / 2.0, Color(0.86, 0.69, 0.37), Color(0.21, 0.37, 0.52), 2)
	_facility("Hospital", "KERE COMMUNITY HOSPITAL", Vector3(100.5, 0, -18), -PI / 2.0, Color(0.86, 0.89, 0.86), Color(0.13, 0.43, 0.56), 2)
	_facility("ResponseStation", "MONSOON RESPONSE UNIT", Vector3(100.5, 0, -34), -PI / 2.0, Color(0.74, 0.75, 0.72), Color(0.66, 0.23, 0.12), 1)
	_safe_plaza()
	_signpost(Vector3(68.5, 0, 6.45), PI, "EAST DISTRICT\nSCHOOL / HOSPITAL / RESPONSE")
	for p in [Vector3(72, 0, 6.45), Vector3(102, 0, 6.45), Vector3(81.2, 0, -14), Vector3(94.8, 0, -26), Vector3(81.2, 0, -40)]:
		_streetlight(p, lights)
	print("CITY_DISTRICT_READY: school, hospital, response station, assembly plaza")


func _facility(id: String, title: String, at: Vector3, yaw: float, wall: Color, trim: Color, floors: int) -> void:
	var root := Node3D.new()
	root.name = id
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	var height := floors * 3.15
	var pale := Color(0.80, 0.79, 0.73)
	var glass := Color(0.14, 0.24, 0.29)
	var dark := Color(0.20, 0.23, 0.24)
	# Footprint 12 x 10, local front +Z faces the side road.
	_box(root, Vector3(0, 0.12, 0), Vector3(12.4, 0.24, 10.4), pale, true)
	_box(root, Vector3(0, 0.24 + height / 2.0, 0), Vector3(12, height, 10), wall, true)
	_box(root, Vector3(0, height + 0.36, 0), Vector3(12.5, 0.24, 10.5), trim)
	_box(root, Vector3(0, height + 0.65, 5.0), Vector3(12.2, 0.48, 0.20), pale)
	_box(root, Vector3(0, height + 0.65, -5.0), Vector3(12.2, 0.48, 0.20), pale)
	for x in [-5.98, 5.98]:
		_box(root, Vector3(x, height + 0.65, 0), Vector3(0.20, 0.48, 10.1), pale)
		_box(root, Vector3(x, height / 2.0 + 0.24, 5.06), Vector3(0.22, height, 0.20), trim)
	for floor_index in range(floors):
		var y := 1.85 + floor_index * 3.15
		for x in [-4.4, -2.35, 2.35, 4.4]:
			_box(root, Vector3(x, y, 5.035), Vector3(1.5, 1.45, 0.10), trim)
			_box(root, Vector3(x, y, 5.105), Vector3(1.25, 1.20, 0.06), glass)
			_box(root, Vector3(x, y, 5.15), Vector3(0.06, 1.2, 0.04), pale)
			_box(root, Vector3(x, y, 5.15), Vector3(1.25, 0.06, 0.04), pale)
			_box(root, Vector3(x, y + 0.82, 5.25), Vector3(1.75, 0.14, 0.6), pale)
		for side in [-1.0, 1.0]:
			for z in [-3.0, 0.0, 3.0]:
				_box(root, Vector3(side * 6.035, y, z), Vector3(0.10, 1.4, 1.6), trim)
				_box(root, Vector3(side * 6.105, y, z), Vector3(0.06, 1.16, 1.32), glass)
		if floor_index > 0:
			_box(root, Vector3(0, y - 0.1, 5.035), Vector3(1.7, 1.5, 0.10), trim)
			_box(root, Vector3(0, y - 0.1, 5.105), Vector3(1.4, 1.2, 0.06), glass)
	# Covered entrance, closed facade; interior will be a later task.
	_box(root, Vector3(0, 1.46, 5.08), Vector3(2.05, 2.44, 0.12), dark)
	_box(root, Vector3(0, 1.46, 5.16), Vector3(0.08, 2.44, 0.05), pale)
	_box(root, Vector3(0, 0.125, 5.7), Vector3(3.5, 0.25, 1.4), pale, true)
	_box(root, Vector3(0, 2.85, 5.65), Vector3(3.8, 0.22, 1.45), trim)
	_box(root, Vector3(0, height - 0.35, 5.12), Vector3(10.6, 0.78, 0.20), trim)
	_label(root, title, Vector3(0, height - 0.35, 5.24), 44, 0.012, Color.WHITE)
	# Rooftop service block.
	_box(root, Vector3(-3.9, height + 0.94, -2.7), Vector3(2.0, 1.1, 1.8), dark)
	if id == "Hospital":
		var blue := Color(0.13, 0.43, 0.56)
		_box(root, Vector3(0, 4.15, 5.18), Vector3(1.15, 1.15, 0.10), blue)
		_label(root, "H", Vector3(0, 4.15, 5.24), 52, 0.016, Color.WHITE)


func _signpost(at: Vector3, yaw: float, wording: String) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	var blue := Color(0.10, 0.29, 0.38)
	for x in [-0.85, 0.85]:
		_box(root, Vector3(x, 1.25, 0), Vector3(0.09, 2.5, 0.09), Color(0.28, 0.29, 0.30), true)
	_box(root, Vector3(0, 2.0, 0), Vector3(3.2, 0.95, 0.10), blue)
	_label(root, wording, Vector3(0, 2.0, 0.06), 36, 0.0055, Color.WHITE)


func _safe_plaza() -> void:
	var root := Node3D.new()
	root.name = "AssemblyPlaza"
	root.position = Vector3(75.5, 0, -13.0)
	root.rotation.y = PI / 2.0
	add_child(root)
	var green := Color(0.18, 0.40, 0.27)
	_box(root, Vector3(0, 0.1, 0), Vector3(8.4, 0.2, 10.0), Color(0.61, 0.64, 0.57), true)
	_box(root, Vector3(0, 0.205, 0), Vector3(6.8, 0.01, 8.2), green)
	# Marker for future rescue missions; not yet a functioning safe zone.
	_box(root, Vector3(0, 1.6, -3.8), Vector3(4.8, 0.7, 0.16), green, true)
	for x in [-2.1, 2.1]:
		_box(root, Vector3(x, 0.85, -3.8), Vector3(0.12, 1.7, 0.12), green, true)
	_label(root, "ASSEMBLY POINT", Vector3(0, 1.6, -3.70), 40, 0.010, Color.WHITE)
	# Painted white gathering rectangle, keeping the walkable center open.
	for x in [-3.1, 3.1]:
		_box(root, Vector3(x, 0.216, 0), Vector3(0.09, 0.01, 7.4), Color.WHITE)
	for z in [-3.7, 3.7]:
		_box(root, Vector3(0, 0.216, z), Vector3(6.2, 0.01, 0.09), Color.WHITE)


func _streetlight(at: Vector3, lights: Array[OmniLight3D]) -> void:
	var metal := Color(0.29, 0.31, 0.32)
	_box(self, at + Vector3(0, 2.8, 0), Vector3(0.13, 5.6, 0.13), metal)
	var offset := 0.9 if at.x < 88 else -0.9
	_box(self, at + Vector3(offset / 2.0, 5.55, 0), Vector3(absf(offset), 0.12, 0.15), metal)
	_box(self, at + Vector3(offset, 5.52, 0), Vector3(0.45, 0.16, 0.28), metal)
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3(offset, 5.30, 0)
	lamp.light_color = Color(1.0, 0.82, 0.56)
	lamp.light_energy = 0.0
	lamp.omni_range = 11.0
	lamp.shadow_enabled = false
	add_child(lamp)
	lights.append(lamp)
