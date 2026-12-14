extends RefCounted
## Only complete static meshes from the exact source; no imported terrain or physics.
const SOURCE := "res://assets/bellandur_full/namma_extended_visual_library.glb"
const COMPLETE := ["house", "apartment", "shop", "tree", "chai_stall", "food_cart", "road_sign", "tire", "grille", "asphalt_source", "concrete_source"]
const LOTS := {"house_a":Vector3(7,8.8,8),"house_b":Vector3(6.5,6.4,8),"house_c":Vector3(7.5,6.4,8),"apartment":Vector3(12,8.8,10),"kirana_shop":Vector3(5,4.3,6)}
var assets: Dictionary = {}
var placed: Dictionary = {}
var facade_parts: Dictionary = {} # compatibility with existing shutdown; never populated

var architecture: Dictionary = {}

func _load_architecture() -> void:
	for kind in ["house_a","house_b","house_c","apartment","kirana_shop"]:
		var packed := load("res://district/%s.glb" % kind) as PackedScene
		var scene := packed.instantiate()
		var nodes := scene.find_children("*","MeshInstance3D",true,false)
		var mi := (scene if scene is MeshInstance3D else nodes[0]) as MeshInstance3D
		var mesh := mi.mesh
		for i in mesh.get_surface_count():
			var base := mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as StandardMaterial3D
			var part := base.resource_name.to_lower()
			if part in ["wall","base","trim","accent"]:
				mat.albedo_texture = preload("res://assets/bellandur_full/plaster_weathering.png")
				mat.uv1_triplanar = true
				mat.uv1_world_triplanar = true
				mat.uv1_scale = Vector3.ONE*0.52
				mat.normal_enabled = true
				mat.normal_texture = preload("res://assets/bellandur_full/concrete_micro_normal.png")
				mat.normal_scale = 0.24
				mat.roughness = 0.85
			elif part == "glass":
				mat.albedo_color = Color("#304b58")
				mat.metallic = 0.38
				mat.roughness = 0.19
			mesh.surface_set_material(i,mat)
		architecture[kind] = {"mesh":mesh,"override":null,"surfaces":[],"bounds":mesh.get_aabb()}
		scene.free()

func setup() -> bool:
	_load_architecture()
	var packed := load(SOURCE) as PackedScene
	if packed == null:
		push_error("BELLANDUR_ART missing extracted visual library")
		return false
	var root := packed.instantiate()
	_scan(root)
	root.free()
	for key in COMPLETE:
		if not assets.has(key):
			push_error("BELLANDUR_ART missing whole model: " + key)
			return false
	print("BELLANDUR_ART_LIBRARY_READY complete=",assets.size()," no_facade_shells=true")
	return true

func _scan(node: Node) -> void:
	if node is MeshInstance3D:
		var m := node as MeshInstance3D
		var key := String(m.name).trim_prefix("namma_")
		if key in COMPLETE and m.mesh != null:
			var mats: Array[Material] = []
			for i in range(m.mesh.get_surface_count()):
				mats.append(m.get_surface_override_material(i))
			assets[key] = {"mesh":m.mesh,"override":m.material_override,"surfaces":mats,"bounds":m.get_aabb()}
	for child in node.get_children():
		_scan(child)

func _fit(key: String, envelope: Vector3, planar := false) -> Node3D:
	if not assets.has(key) and not architecture.has(key):
		return null
	var rec: Dictionary = architecture[key] if architecture.has(key) else assets[key]
	var b: AABB = rec["bounds"]
	if not b.position.is_finite() or not b.size.is_finite() or b.size.x<0.001 or b.size.y<0.001 or (not planar and b.size.z<0.001):
		return null
	var factor := minf(envelope.x/b.size.x,envelope.y/b.size.y)
	if not planar:
		factor = minf(factor,envelope.z/b.size.z)
	if factor<=0.0 or not is_finite(factor):
		return null
	var dimensions := b.size*factor
	if dimensions.x>envelope.x+0.001 or dimensions.y>envelope.y+0.001 or dimensions.z>envelope.z+0.001:
		return null
	var root := Node3D.new()
	root.name = "Bellandur_"+key
	root.set_meta("visual_size",dimensions)
	var model := MeshInstance3D.new()
	model.mesh = rec["mesh"] as Mesh
	if architecture.has(key):
		model.set_meta("north_architecture",true)
	model.material_override = rec["override"] as Material
	var mats: Array = rec["surfaces"]
	for i in range(mats.size()):
		if mats[i] != null:
			model.set_surface_override_material(i,mats[i] as Material)
	# Uniform scaling preserves proportions, materials and all parts of the mesh.
	model.scale = Vector3.ONE*factor
	model.position = -Vector3(b.get_center().x,b.position.y,b.get_center().z)*factor
	root.add_child(model)
	return root

func building(key: String) -> Node3D:
	if not LOTS.has(key):
		return null
	var source := "house"
	if key=="apartment":
		source = "apartment"
	elif key=="kirana_shop":
		source = "shop"
	var model := _fit(key,LOTS[key])
	if model != null:
		placed[key] = int(placed.get(key,0))+1
	return model

func prop(key: String) -> Node3D:
	var size := Vector3.ZERO
	match key:
		"tree": size = Vector3(4.0,4.6,4.0)
		"grille": size = Vector3(0.80,0.17,0.05)
		"chai_stall": size = Vector3(1.45,1.75,1.1)
		"food_cart": size = Vector3(1.25,2.2,1.5)
		"road_sign": size = Vector3(1.90,0.62,0.04)
		_: return null
	var model := _fit(key,size,key=="road_sign")
	if model != null:
		placed[key] = int(placed.get(key,0))+1
	return model

func report() -> void:
	print("BELLANDUR_ART_PLACED ",JSON.stringify(placed))

# Reuse the original building footprint; no new road or colliders are created.
func backdrop_building(kind: String, yaw: float) -> Node3D:
	var model := building(kind)
	if model != null:
		var envelope: Vector3 = LOTS[kind]
		var actual: Vector3 = model.get_meta("visual_size")
		model.position = Vector3(0,0,(envelope.z-actual.z)*0.5).rotated(Vector3.UP,yaw)
		placed["backdrop"] = int(placed.get("backdrop",0))+1
	return model

func street_tree(kind: String) -> Node3D:
	# Keep canopies within the old tree slots and retain their original trunk colliders.
	var envelope := Vector3(3.1,4.0,3.1) if kind=="tree_rain" else Vector3(2.4,3.3,2.4)
	var model := _fit("tree",envelope)
	if model != null:
		placed["street_trees"] = int(placed.get("street_trees",0))+1
	return model

func decorate_car(car: Node3D, wheels: Array[Node3D]) -> void:
	# The original compact-car physics, seat, steer pivots and doors remain intact.
	if assets.has("tire"):
		var rec: Dictionary = assets["tire"]
		var bounds: AABB = rec["bounds"]
		if bounds.size.x>0.01 and bounds.size.z>0.01 and bounds.size.y>0.01:
			var factor := minf(0.64/maxf(bounds.size.x,bounds.size.z),0.19/bounds.size.y)
			for pivot in wheels:
				for child in pivot.get_children():
					if child is MeshInstance3D and child.mesh is CylinderMesh:
						var tire := child as MeshInstance3D
						tire.mesh = rec["mesh"] as Mesh
						tire.material_override = rec["override"] as Material
						tire.scale = Vector3.ONE*factor
						placed["car_tires"] = int(placed.get("car_tires",0))+1
						break
	var grille := prop("grille")
	if grille != null:
		grille.position = Vector3(0,0.60,2.005)
		car.add_child(grille)
	print("BELLANDUR_CAR_DETAILS tires=",placed.get("car_tires",0)," grille=",placed.get("grille",0))

# Use only the actual imported texture of a matching surface. Road geometry and paint remain original.
var urban_materials: Dictionary = {}
var urban_wet := 0.0

func urban_surface(key: String) -> StandardMaterial3D:
	if urban_materials.has(key):
		return urban_materials[key] as StandardMaterial3D
	var rec: Dictionary = assets[key]
	var source := rec["override"] as BaseMaterial3D
	if source == null:
		source = (rec["mesh"] as Mesh).surface_get_material(0) as BaseMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30,0.31,0.32) if key=="asphalt_source" else Color(0.60,0.59,0.56)
	if source != null and source.albedo_texture != null:
		mat.albedo_texture = source.albedo_texture
		mat.albedo_color = Color.WHITE
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE*0.32
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.metallic = 0.0
	mat.roughness = 0.92
	mat.normal_enabled = true
	# Retain the original albedo. The source concrete already has a normal map.
	if key == "concrete_source" and source != null and source.normal_texture != null:
		mat.normal_texture = source.normal_texture
	else:
		mat.normal_texture = preload("res://assets/bellandur_full/asphalt_micro_normal.png") if key == "asphalt_source" else preload("res://assets/bellandur_full/concrete_micro_normal.png")
	mat.normal_scale = 0.48 if key == "asphalt_source" else 0.32
	mat.metallic_specular = 0.35
	urban_materials[key] = mat
	return mat

func inherit_surface_materials(kit: Node) -> void:
	for pair in [["road","asphalt_source"],["sidewalk","concrete_source"]]:
		var slot := kit.get_node_or_null(NodePath(pair[0]))
		if slot == null:
			continue
		var meshes: Array[Node] = slot.find_children("*","MeshInstance3D",true,false)
		if slot is MeshInstance3D:
			meshes.append(slot)
		for child in meshes:
			var mi := child as MeshInstance3D
			if mi.mesh == null:
				continue
			for i in range(mi.mesh.get_surface_count()):
				var existing := mi.get_active_material(i) as BaseMaterial3D
				if existing == null or existing.emission_enabled or existing.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue
				var n := (existing.resource_name+" "+String(mi.name)).to_lower()
				var c := existing.albedo_color
				var high := maxf(c.r,maxf(c.g,c.b))
				var low := minf(c.r,minf(c.g,c.b))
				if "paint" in n or "marking" in n or "lane" in n or "kerb" in n or "curb" in n or high-low>0.20:
					continue
				var matches := ("asphalt" in n or "tarmac" in n or high<0.50) if pair[0]=="road" else ("concrete" in n or "footpath" in n or "sidewalk" in n or (high>0.18 and high<0.86))
				if matches:
					mi.set_surface_override_material(i,urban_surface(pair[1]))
					placed["surface_textures"] = int(placed.get("surface_textures",0))+1
	# Both the straight street and all additional slabs share the same materials.
	urban_surface("asphalt_source")
	urban_surface("concrete_source")

func style_flat_slabs(root: Node) -> void:
	# Only known road/pavement slabs: never replace markings, drains, water, roofs or equipment.
	for node in root.find_children("*","MeshInstance3D",true,false):
		var mi := node as MeshInstance3D
		if not mi.mesh is BoxMesh:
			continue
		var size: Vector3 = (mi.mesh as BoxMesh).size
		if size.y>0.251 or size.x<1.9 or size.z<1.9:
			continue
		var mat := mi.material_override as BaseMaterial3D
		if mat == null:
			continue
		if mat.albedo_color.is_equal_approx(Color(0.18,0.19,0.20)):
			mi.material_override = urban_surface("asphalt_source")
		elif mat.albedo_color.is_equal_approx(Color(0.56,0.53,0.49)):
			mi.material_override = urban_surface("concrete_source")

func update_wetness(delta: float, rain: float) -> void:
	urban_wet = move_toward(urban_wet,clampf(rain,0,1),delta*(0.5 if rain>urban_wet else 0.05))
	var asphalt := urban_surface("asphalt_source")
	var concrete := urban_surface("concrete_source")
	asphalt.roughness = lerpf(0.94,0.36,urban_wet)
	asphalt.albedo_color = Color(0.91,0.91,0.90).lerp(Color(0.66,0.69,0.72),urban_wet) if asphalt.albedo_texture != null else Color(0.30,0.31,0.32).lerp(Color(0.19,0.21,0.23),urban_wet)
	asphalt.metallic_specular = lerpf(0.28,0.56,urban_wet)
	asphalt.normal_scale = lerpf(0.48,0.25,urban_wet)
	concrete.roughness = lerpf(0.95,0.70,urban_wet)
	concrete.albedo_color = Color(1.0,0.99,0.96).lerp(Color(0.77,0.79,0.80),urban_wet) if concrete.albedo_texture != null else Color(0.60,0.59,0.56).lerp(Color(0.45,0.46,0.46),urban_wet)


# Fit to a deliberately planned frontage rather than forcing every model into a legacy slot.
func planned_building(kind: String, envelope: Vector3) -> Node3D:
	var key := "house"
	if kind == "apartment":
		key = "apartment"
	elif kind == "kirana_shop":
		key = "shop"
	var model := _fit(kind,envelope)
	if model != null:
		placed[kind] = int(placed.get(kind,0))+1
		placed["backdrop"] = int(placed.get("backdrop",0))+1
	return model

func planned_tree() -> Node3D:
	# Keep full geometry but constrain canopy to the designated private planting bay.
	var model := _fit("tree",Vector3(2.65,3.0,2.65))
	if model != null:
		placed["tree"] = int(placed.get("tree",0))+1
		placed["street_trees"] = int(placed.get("street_trees",0))+1
	return model
