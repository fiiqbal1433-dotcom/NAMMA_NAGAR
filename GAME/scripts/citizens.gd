extends Node3D
## Citizens on the ward's roads.
##  - Walkers and Raju's auto route with A* where each road tile costs 1 + 6 x the AI's forecast
##    risk, so people visibly avoid streets the AI flags red (the AI changes how the city moves).
##  - During the storm, tiles under water become impassable: agents re-plan, wade slowly, or get stranded.
##  - Kavya walks home -> school during the storm along the route the report scores.

const Ward = preload("res://scripts/ward.gd")

const WALKERS := 40
const REPATH_EVERY := 0.4
const RISK_WEIGHT := 6.0
const CLOTHES := [Color("e63946"), Color("f4a261"), Color("2a9d8f"), Color("e9c46a"), Color("8338ec"),
	Color("ff006e"), Color("3a86ff"), Color("fb5607"), Color("06d6a0"), Color("f1faee")]

var ward
var view
var astar := AStarGrid2D.new()
var agents: Array[Dictionary] = []   # {pos: Vector3, path: Array[Vector2i], speed, kind, stranded, color}
var kavya: Dictionary
var raju: Dictionary
var _roads: Array[Vector2i] = []
var _mm: MultiMeshInstance3D
var _kavya_node: Node3D
var _raju_node: Node3D
var _rng := RandomNumberGenerator.new()
var _depth := PackedFloat32Array()
var _threshold := 1.0
var _repath_t := 0.0
var _peak_stranded := 0   # worst moment of the storm (by the report, the water has drained)


func setup(w, v) -> void:
	ward = w
	view = v
	_rng.seed = 11
	astar.region = Rect2i(0, 0, Ward.SIZE, Ward.SIZE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	for i in Ward.N:
		var t := Vector2i(i % Ward.SIZE, i / Ward.SIZE)
		if ward.kind[i] == Ward.Kind.ROAD:
			_roads.append(t)
		else:
			astar.set_point_solid(t, true)

	var body := CapsuleMesh.new()
	body.radius = 0.13
	body.height = 0.5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = body
	mm.instance_count = WALKERS
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	_mm.material_override = mat
	add_child(_mm)

	for k in WALKERS:
		var c: Color = CLOTHES[k % CLOTHES.size()]
		agents.append(_agent(_random_road(), _rng.randf_range(1.1, 1.7), "walker", c))
		mm.set_instance_color(k, c)

	kavya = _agent(Ward.KAVYA_HOME, 3.2, "kavya", Color("ffd166"))
	_kavya_node = _person_node(Color("ffd166"), "Kavya")
	raju = _agent(_random_road(), 3.5, "auto", Color("2a9d55"))
	_raju_node = _auto_node()
	reset_day()


func _agent(tile: Vector2i, speed: float, kind: String, color: Color) -> Dictionary:
	return {"pos": _tile_pos(tile), "path": [] as Array[Vector2i], "speed": speed, "kind": kind,
		"stranded": false, "color": color}


## Morning: water gone, everyone free to move, Kavya back home.
func reset_day() -> void:
	_depth = PackedFloat32Array()
	_peak_stranded = 0
	for t in _roads:
		astar.set_point_solid(t, false)
	for a in agents + [raju]:
		a.stranded = false
		a.path = [] as Array[Vector2i]
	kavya.pos = _tile_pos(Ward.KAVYA_HOME)
	kavya.path = [] as Array[Vector2i]
	kavya.stranded = false


## Planning: the AI forecast becomes the routing cost of every road tile.
func set_risk(risk: PackedFloat32Array) -> void:
	if risk.size() != Ward.N:
		return
	for t in _roads:
		astar.set_point_weight_scale(t, 1.0 + RISK_WEIGHT * risk[ward.idx(t.x, t.y)])
	for a in agents + [raju]:
		a.path = [] as Array[Vector2i]  # re-plan with the new forecast


## Storm: called every frame with current depth; road tiles above threshold are closed.
func set_flood(depth: PackedFloat32Array, threshold: float) -> void:
	_depth = depth
	_threshold = threshold


## Kavya's trip, decided by the storm's peak (same rule as the report, so screen and report agree).
func start_kavya(path: Array) -> void:
	kavya.pos = _tile_pos(Ward.KAVYA_HOME)
	kavya.path = path.duplicate()
	if not kavya.path.is_empty():
		kavya.path.remove_at(0)


## Most citizens stranded at once during today's storm.
func stranded_count() -> int:
	return _peak_stranded


func _stranded_now() -> int:
	var n := 0
	for a in agents:
		if a.stranded:
			n += 1
	return n


func _process(delta: float) -> void:
	if ward == null:
		return
	_repath_t -= delta
	if _repath_t <= 0.0 and _depth.size() == Ward.N:
		_repath_t = REPATH_EVERY
		_update_closures()

	for k in agents.size():
		var a: Dictionary = agents[k]
		_step(a, delta)
		_mm.multimesh.set_instance_transform(k, Transform3D(Basis(), a.pos + Vector3(0, 0.25, 0)))
		_mm.multimesh.set_instance_color(k, Color("ff4d4d") if a.stranded else a.color)
	if _depth.size() == Ward.N:
		_peak_stranded = maxi(_peak_stranded, _stranded_now())
	_step(raju, delta)
	_place(_raju_node, raju, 0.0)
	_step(kavya, delta)
	_place(_kavya_node, kavya, 0.19)


func _update_closures() -> void:
	for t in _roads:
		astar.set_point_solid(t, _depth[ward.idx(t.x, t.y)] > _threshold)
	for a in agents + [raju]:
		for p in a.path:
			if astar.is_point_solid(p):
				a.path = [] as Array[Vector2i]  # road ahead flooded: re-plan
				break


func _step(a: Dictionary, delta: float) -> void:
	if a.path.is_empty():
		if a.kind == "kavya":
			return
		a.path = _path_from(_tile_of(a.pos), _random_road())
		a.stranded = a.path.is_empty() and _depth.size() == Ward.N
		if a.path.is_empty():
			return
	var target := _tile_pos(a.path[0])
	var here := _tile_of(a.pos)
	var wading := _depth.size() == Ward.N and _depth[ward.idx(here.x, here.y)] > 0.04
	var step: float = a.speed * delta * (0.35 if wading else 1.0)
	var to: Vector3 = target - a.pos
	if to.length() <= step:
		a.pos = target
		a.path.remove_at(0)
	else:
		a.pos += to.normalized() * step


## A* from the agent's tile; its own tile may already be flooded, so open it just for the search.
func _path_from(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not astar.is_in_boundsv(from) or ward.kind[ward.idx(from.x, from.y)] != Ward.Kind.ROAD:
		return [] as Array[Vector2i]
	var was_solid := astar.is_point_solid(from)
	astar.set_point_solid(from, false)
	var p := astar.get_id_path(from, to)
	astar.set_point_solid(from, was_solid)
	if not p.is_empty():
		p.remove_at(0)
	return p


func _random_road() -> Vector2i:
	return _roads[_rng.randi() % _roads.size()]


func _tile_of(pos: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(pos.x), 0, Ward.SIZE - 1), clampi(floori(pos.z), 0, Ward.SIZE - 1))


func _tile_pos(t: Vector2i) -> Vector3:
	return Vector3(t.x + 0.5, view.ground_y(ward.idx(t.x, t.y)), t.y + 0.5)


func _place(node: Node3D, a: Dictionary, lift: float) -> void:
	var prev := node.position
	node.position = a.pos + Vector3(0, lift, 0)
	var dir := node.position - prev
	dir.y = 0
	if dir.length() > 0.001:
		node.rotation.y = atan2(dir.x, dir.z)


func _person_node(color: Color, name_text: String) -> Node3D:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.11
	cap.height = 0.42
	m.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.4
	m.material_override = mat
	n.add_child(m)
	var label := Label3D.new()
	label.text = name_text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.01
	label.outline_size = 10
	label.modulate = color
	label.no_depth_test = true
	label.position = Vector3(0, 0.55, 0)
	n.add_child(label)
	add_child(n)
	return n


## Bengaluru auto: green body, yellow canopy.
func _auto_node() -> Node3D:
	var n := Node3D.new()
	for part in [[Vector3(0.34, 0.2, 0.52), Vector3(0, 0.14, 0), Color("2a9d55")],
			[Vector3(0.36, 0.14, 0.44), Vector3(0, 0.32, -0.03), Color("f2c230")]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		m.mesh = b
		m.position = part[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[2]
		m.material_override = mat
		n.add_child(m)
	var label := Label3D.new()
	label.text = "Raju"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.01
	label.outline_size = 10
	label.modulate = Color("f2c230")
	label.no_depth_test = true
	label.position = Vector3(0, 0.7, 0)
	n.add_child(label)
	add_child(n)
	return n
