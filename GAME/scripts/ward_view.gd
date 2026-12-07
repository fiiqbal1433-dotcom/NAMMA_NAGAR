extends Node3D
## Draws the ward: ground tiles, buildings, trees, the AI risk heatmap, action markers, hover cursor.
## Placeholder low-poly look; the art pass (12 Dec) swaps meshes, keeping this layout.

const Ward = preload("res://scripts/ward.gd")

const GROUND_H := 0.5
const ELEV_SCALE := 0.4
# Indexed by Ward.Kind: ROAD, BUILDING, PARK, LAKE, MARKET
const KIND_COLORS := [Color("55565c"), Color("b9a98f"), Color("6aa84f"), Color("3d7fa6"), Color("8c7b64")]
const BUILDING_COLORS := [Color("ead7b2"), Color("d9825b"), Color("f3e8d3"), Color("c96f4a"), Color("a9c6a2"), Color("efc45c")]
const MARKET_COLORS := [Color("e94f37"), Color("f6ae2d"), Color("2e86ab"), Color("a23b72")]

const HEAT_ROOF := Color("d5d8de")  # neutral roofs while the heatmap is on, so risk colours read clearly

var ward
var _heat: MultiMeshInstance3D
var _bmm: MultiMeshInstance3D
var _building_colors := PackedColorArray()
var _actions_root: Node3D
var _cursor: MeshInstance3D
var _gradient := Gradient.new()


func _ready() -> void:
	_gradient.offsets = PackedFloat32Array([0.0, 0.45, 0.7, 1.0])
	_gradient.colors = PackedColorArray([Color("2ecc71"), Color("f1c40f"), Color("e67e22"), Color("e74c3c")])


func ground_y(i: int) -> float:
	return -0.45 if ward.kind[i] == Ward.Kind.LAKE else ward.elevation[i] * ELEV_SCALE


func tile_top(i: int) -> float:
	return ground_y(i) + ward.height[i]


func build(w) -> void:
	ward = w
	for c in get_children():
		c.queue_free()

	var ground := _multimesh(_box(Vector3(1, GROUND_H, 1)), Ward.N, false)
	var buildings := []
	var trees := []
	for z in Ward.SIZE:
		for x in Ward.SIZE:
			var i: int = ward.idx(x, z)
			var gy := ground_y(i)
			ground.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(x + 0.5, gy - GROUND_H / 2, z + 0.5)))
			ground.multimesh.set_instance_color(i, KIND_COLORS[ward.kind[i]].darkened(0.08 * float((x + z) % 2)))
			match ward.kind[i]:
				Ward.Kind.BUILDING, Ward.Kind.MARKET:
					buildings.append(i)
				Ward.Kind.PARK:
					trees.append(i)

	_bmm = _multimesh(_box(Vector3.ONE), buildings.size(), false)
	_building_colors.resize(buildings.size())
	for k in buildings.size():
		var i: int = buildings[k]
		var h: float = ward.height[i]
		var x := i % Ward.SIZE
		var z := i / Ward.SIZE
		var t := Transform3D(Basis().scaled(Vector3(0.72, h, 0.72)), Vector3(x + 0.5, ground_y(i) + h / 2, z + 0.5))
		_bmm.multimesh.set_instance_transform(k, t)
		var palette: Array = MARKET_COLORS if ward.kind[i] == Ward.Kind.MARKET else BUILDING_COLORS
		_building_colors[k] = palette[(i * 7919) % palette.size()]
		_bmm.multimesh.set_instance_color(k, _building_colors[k])

	var sphere := SphereMesh.new()
	sphere.radius = 0.38
	sphere.height = 0.7
	var tmm := _multimesh(sphere, trees.size(), false)
	for k in trees.size():
		var i: int = trees[k]
		tmm.multimesh.set_instance_transform(k, Transform3D(Basis(), Vector3(i % Ward.SIZE + 0.5, ground_y(i) + 0.45, i / Ward.SIZE + 0.5)))
		tmm.multimesh.set_instance_color(k, Color("3f7f3a").lightened(0.1 * float(i % 3)))

	var plane := PlaneMesh.new()
	plane.size = Vector2(0.96, 0.96)
	_heat = _multimesh(plane, Ward.N, true)
	for i in Ward.N:
		_heat.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(i % Ward.SIZE + 0.5, tile_top(i) + 0.03, i / Ward.SIZE + 0.5)))
		_heat.multimesh.set_instance_color(i, Color(0, 0, 0, 0))
	_heat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_actions_root = Node3D.new()
	add_child(_actions_root)

	var cursor_mesh := PlaneMesh.new()
	cursor_mesh.size = Vector2(1, 1)
	_cursor = MeshInstance3D.new()
	_cursor.mesh = cursor_mesh
	_cursor.material_override = _material(true, Color(1, 1, 1, 0.45))
	_cursor.visible = false
	add_child(_cursor)


func set_heat(risk: PackedFloat32Array) -> void:
	if risk.size() != Ward.N:
		return
	for i in Ward.N:
		if ward.kind[i] == Ward.Kind.LAKE:
			continue
		var c := _gradient.sample(risk[i])
		c.a = 0.62
		_heat.multimesh.set_instance_color(i, c)


func set_heat_visible(v: bool) -> void:
	_heat.visible = v
	for k in _building_colors.size():
		_bmm.multimesh.set_instance_color(k, HEAT_ROOF if v else _building_colors[k])


func show_cursor(x: int, z: int, radius: int) -> void:
	if not ward.in_bounds(x, z):
		_cursor.visible = false
		return
	var i: int = ward.idx(x, z)
	var s := float(radius * 2 + 1)
	_cursor.visible = true
	_cursor.scale = Vector3(s, 1, s)
	_cursor.position = Vector3(x + 0.5, tile_top(i) + 0.06, z + 0.5)


func refresh_actions() -> void:
	for c in _actions_root.get_children():
		c.queue_free()
	for a in ward.actions:
		var def: Dictionary = Ward.ACTIONS[a.id]
		var i: int = ward.idx(a.x, a.z)
		var s := float(def.radius * 2 + 1)
		var area := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(s, s)
		area.mesh = pm
		area.material_override = _material(true, Color(def.color, 0.28))
		area.position = Vector3(a.x + 0.5, tile_top(i) + 0.05, a.z + 0.5)
		_actions_root.add_child(area)
		var pin := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28
		cyl.bottom_radius = 0.28
		cyl.height = 0.5
		pin.mesh = cyl
		pin.material_override = _material(false, def.color)
		pin.position = Vector3(a.x + 0.5, tile_top(i) + 0.25, a.z + 0.5)
		_actions_root.add_child(pin)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _multimesh(mesh: Mesh, count: int, transparent: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = _material(transparent, Color.WHITE, true)
	add_child(inst)
	return inst


func _material(transparent: bool, color: Color, vertex_colors := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = vertex_colors
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = 0.85
	return m
