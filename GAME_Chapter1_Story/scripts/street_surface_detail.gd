extends RefCounted
## Visual-only road/footpath material treatment. Original meshes, textures and collisions stay intact.
var _copies: Dictionary = {}
var _asphalt: Array[StandardMaterial3D] = []
var _concrete: Array[StandardMaterial3D] = []
var _asphalt_tex: ImageTexture
var _slab_tex: ImageTexture
var _wet := 0.0
var _applied_wet := -1.0


func decorate(root: Node, is_road: bool) -> void:
	if root is MeshInstance3D:
		var m := root as MeshInstance3D
		if m.material_override != null:
			var replacement := _copy_material(m.material_override, is_road)
			if replacement != null:
				m.material_override = replacement
		elif m.mesh != null:
			for i in range(m.mesh.get_surface_count()):
				var replacement := _copy_material(m.get_active_material(i), is_road)
				if replacement != null:
					m.set_surface_override_material(i, replacement)
	for child in root.get_children():
		decorate(child, is_road)


func _copy_material(source: Material, is_road: bool) -> StandardMaterial3D:
	# Do not overwrite custom shaders, transparent surfaces, paint or brightly coloured kerbs.
	if not source is StandardMaterial3D:
		return null
	var original := source as StandardMaterial3D
	if original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or original.emission_enabled:
		return null
	var c := original.albedo_color
	var high := maxf(c.r, maxf(c.g, c.b))
	var low := minf(c.r, minf(c.g, c.b))
	var label := original.resource_name.to_lower()
	if "paint" in label or "marking" in label or "kerb" in label or "curb" in label or "yellow" in label:
		return null
	if high - low > 0.18:
		return null
	if is_road:
		if high > 0.55 and not ("asphalt" in label or "tarmac" in label or "road" in label):
			return null
	else:
		if high < 0.16 or high > 0.88:
			return null
	var key := "%s:%s" % [str(source.get_instance_id()), str(is_road)]
	if _copies.has(key):
		return _copies[key] as StandardMaterial3D
	var mat := original.duplicate() as StandardMaterial3D
	# Retain existing texture maps and UVs. Add detail only to bare materials.
	if mat.albedo_texture == null and not mat.normal_enabled and mat.roughness_texture == null and mat.metallic_texture == null and mat.ao_texture == null:
		if is_road:
			if _asphalt_tex == null:
				_asphalt_tex = _make_texture(false)
			mat.albedo_texture = _asphalt_tex
		else:
			if _slab_tex == null:
				_slab_tex = _make_texture(true)
			mat.albedo_texture = _slab_tex
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * (1.0 if is_road else 0.65)
		mat.metallic = 0.0
	mat.roughness = 0.88 if is_road else 0.94
	if is_road:
		_asphalt.append(mat)
	else:
		_concrete.append(mat)
	_copies[key] = mat
	return mat


func _make_texture(slabs: bool) -> ImageTexture:
	# Small, shared, seamless procedural texture. No import or external assets needed.
	const N := 256
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 819 if slabs else 429
	for y in range(N):
		for x in range(N):
			var grain := rng.randf_range(-0.095, 0.095)
			var u := float(x) / float(N)
			var v := float(y) / float(N)
			var broad := sin(u * TAU * 2.0) * cos(v * TAU * 3.0) * 0.045
			var tone := 0.85 + grain + broad
			if slabs:
				var sx := x % 128
				var sy := y % 128
				var joint := mini(mini(sx, 127 - sx), mini(sy, 127 - sy))
				if joint <= 1:
					tone *= 0.52
				elif joint <= 3:
					tone *= 0.80
				else:
					tone += 0.035 if (floori(float(x) / 128.0) + floori(float(y) / 128.0)) % 2 == 0 else -0.025
			var c := clampf(tone, 0.0, 1.0)
			img.set_pixel(x, y, Color(c, c, c))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func tick(delta: float, rain_intensity: float) -> void:
	# Wet quickly, dry slowly. This affects materials, never the flood simulation.
	var target := clampf(rain_intensity, 0.0, 1.0)
	var rate := 0.45 if target > _wet else 0.035
	_wet = move_toward(_wet, target, rate * delta)
	if absf(_wet - _applied_wet) < 0.015 and _wet != 0.0 and _wet != 1.0:
		return
	if is_equal_approx(_wet, _applied_wet):
		return
	_applied_wet = _wet
	for mat in _asphalt:
		mat.roughness = lerpf(0.88, 0.26, _wet)
	for mat in _concrete:
		mat.roughness = lerpf(0.94, 0.58, _wet)


func report() -> void:
	print("STREET_SURFACES: asphalt materials=%d pavement materials=%d" % [_asphalt.size(), _concrete.size()])
