extends RefCounted
## Visual dressing for the street slice, kept apart from gameplay in street.gd:
## wet/weathered kit materials, overhead power lines, Kannada signboards, backdrop buildings.

const PEOPLE := ["player", "npc_man", "npc_woman", "npc_elder", "kavya"]
const BUILDINGS := ["house_a", "house_b", "house_c", "apartment", "kirana_shop", "chai_stall",
		"compound_wall", "gate", "electric_pole", "streetlight"]
const GROUND := ["sidewalk", "drain", "drain_blocked", "drain_cover"]
# Windows ships Nirmala UI (Kannada + Latin); the others are fallbacks.
const FONT_NAMES := ["Nirmala UI", "Noto Sans Kannada", "Tunga", "Noto Sans"]


## Rain-soaked look for the kit, done once on the template so every copy shares it:
## streaky grime on walls, puddled glossy asphalt, damp footpaths, wet paint on the auto.
static func weather_kit(kit: Node) -> void:
	var grime := _ramp_noise(5, 0.025, [0.0, 0.55, 1.0], [0.72, 0.95, 1.0])
	var puddles := _ramp_noise(9, 0.03, [0.0, 0.3, 0.55, 1.0], [0.06, 0.1, 0.45, 0.6])
	var damp := _ramp_noise(13, 0.04, [0.0, 1.0], [0.35, 0.7])
	var cache := {}
	for mi in kit.find_children("*", "MeshInstance3D", true, false):
		var top: Node = mi
		while top.get_parent() != kit:
			top = top.get_parent()
		var kind := "other"
		if top.name in PEOPLE:
			continue
		elif top.name == "road":
			kind = "road"
		elif top.name in GROUND:
			kind = "ground"
		elif top.name in BUILDINGS:
			kind = "wall"
		elif top.name == "auto_rickshaw":
			kind = "paint"
		elif top.name.begins_with("tree"):
			kind = "leaf"
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as BaseMaterial3D
			if src == null or src.emission_enabled or src.roughness < 0.3:
				continue                                   # lamps, glass, metal stay as built
			var key := [src, kind]
			if not cache.has(key):
				cache[key] = _wet(src.duplicate(), kind, grime, puddles, damp)
			mesh.surface_set_material(s, cache[key])


static func _wet(m: BaseMaterial3D, kind: String, grime: Texture2D, puddles: Texture2D, damp: Texture2D) -> BaseMaterial3D:
	match kind:
		"wall":
			m.albedo_texture = grime
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.11, 0.035, 0.11)      # tall streaks: rain run-off stains
			m.roughness = 0.75
		"road":
			m.albedo_color = m.albedo_color.darkened(0.15)
			m.roughness = 1.0
			m.roughness_texture = puddles
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.05, 0.05, 0.05)
		"ground":
			m.albedo_color = m.albedo_color.darkened(0.12)
			m.roughness = 1.0
			m.roughness_texture = damp
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.08, 0.08, 0.08)
		"paint":
			m.roughness = 0.25
			m.clearcoat_enabled = true
			m.clearcoat = 0.6
		"leaf":
			m.roughness = 0.45
			m.albedo_color = m.albedo_color.darkened(0.1)
	return m


static func _ramp_noise(seed_: int, freq: float, offsets: Array, values: Array) -> NoiseTexture2D:
	var fn := FastNoiseLite.new()
	fn.seed = seed_
	fn.frequency = freq
	fn.fractal_octaves = 5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	var cols := PackedColorArray()
	for v in values:
		cols.append(Color(v, v, v))
	g.colors = cols
	var tex := NoiseTexture2D.new()
	tex.width = 1024
	tex.height = 1024
	tex.seamless = true
	tex.noise = fn
	tex.color_ramp = g
	tex.generate_mipmaps = true
	return tex


# ------------------------------------------------------------------ power lines

## Sagging lines between pole insulators, plus service drops to houses. Poles are rotated
## so the cross-arm runs across the street; insulator tops sit at y = 7.85.
static func power_lines(parent: Node3D, pole_x: Array, pole_z: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.05, 0.05)
	m.roughness = 0.5
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.014
	mesh.bottom_radius = 0.014
	mesh.height = 1.0
	mesh.radial_segments = 4
	mesh.rings = 1
	mesh.material = m
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for k in pole_x.size() - 1:
		for off in [-0.75, -0.25, 0.25, 0.75]:
			var a := Vector3(pole_x[k], 7.85, pole_z - off)
			var b := Vector3(pole_x[k + 1], 7.85, pole_z - off)
			_wire(parent, mesh, a, b, rng.randf_range(0.45, 0.75))
		# service drops into the houses behind the pole, and one across the street
		for j in 2:
			var drop := Vector3(pole_x[k] + rng.randf_range(-3.5, 3.5), rng.randf_range(4.6, 5.6), pole_z + 2.0)
			_wire(parent, mesh, Vector3(pole_x[k], 7.6, pole_z + 0.75), drop, 0.35)
		_wire(parent, mesh, Vector3(pole_x[k], 7.6, pole_z - 0.75),
				Vector3(pole_x[k] + rng.randf_range(-2, 2), 6.2, -7.8), 0.9)


static func _wire(parent: Node3D, mesh: Mesh, a: Vector3, b: Vector3, sag: float) -> void:
	const SEGS := 10
	var prev := a
	for i in range(1, SEGS + 1):
		var t := float(i) / SEGS
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		var dir := p - prev
		var y_axis := dir
		var x_axis := dir.cross(Vector3.UP).normalized()
		if x_axis.length() < 0.5:
			x_axis = Vector3.RIGHT
		var z_axis := x_axis.cross(y_axis.normalized())
		var seg := MeshInstance3D.new()
		seg.mesh = mesh
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (prev + p) * 0.5)
		parent.add_child(seg)
		prev = p


# ------------------------------------------------------------------ signs

static func font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(FONT_NAMES)
	f.font_weight = 700
	return f


static func sign_text(parent: Node3D, text: String, pos: Vector3, rot_y: float, size: int,
		color: Color, f: Font) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = f
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.rotation.y = rot_y
	parent.add_child(l)
	return l


## Blue BBMP-style street name board on a post.
static func street_sign(parent: Node3D, pos: Vector3, rot_y: float, f: Font) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.04
	pm.bottom_radius = 0.04
	pm.height = 2.6
	post.mesh = pm
	post.position.y = 1.3
	root.add_child(post)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 0.62, 0.04)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.25, 0.55)
	mat.roughness = 0.35
	bm.material = mat
	board.mesh = bm
	board.position.y = 2.75
	root.add_child(board)
	sign_text(root, "ಕೆರೆ ರಸ್ತೆ", Vector3(0, 2.86, 0.025), 0.0, 44, Color.WHITE, f)
	sign_text(root, "KERE ROAD · WARD 18", Vector3(0, 2.62, 0.025), 0.0, 30, Color(0.9, 0.93, 1.0), f)
	sign_text(root, "ಕೆರೆ ರಸ್ತೆ · KERE ROAD", Vector3(0, 2.75, -0.025), PI, 34, Color.WHITE, f)


# ------------------------------------------------------------------ backdrop

## Fills [x0, x1) on one side of the street with kit buildings (no gameplay, has collision).
static func backdrop_row(street, x0: float, x1: float, north: bool, seed_: int, front := 7.6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var kinds := [["house_a", 7.0, 8.0], ["house_b", 6.5, 8.0], ["house_c", 7.5, 8.0], ["apartment", 12.0, 10.0]]
	var x := x0
	while x < x1:
		var k: Array = kinds[rng.randi() % kinds.size()]
		var w: float = k[1]
		if x + w > x1:
			break
		var cx := x + w / 2.0
		var z: float = (-front - k[2] / 2.0) if north else (front + k[2] / 2.0)
		street._part(k[0], Vector3(cx, 0, z), 0.0 if north else PI)
		street._box_collider(Vector3(w, 9.0, k[2]), Vector3(cx, 4.5, z))
		x += w + rng.randf_range(0.8, 2.5)
