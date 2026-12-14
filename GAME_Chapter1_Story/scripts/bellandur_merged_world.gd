extends Node3D
## One continuous Chapter 1 world. Original GLB bytes and all source geometry are retained.
## Only source preview weather is hidden; the ground is clipped at runtime for the excavation.
const SOURCE = "res://assets/bellandur_full/Namma_Nagar_Bellandur_Character.glb"
const FIT = "res://assets/bellandur_full/chapter_fit.json"
const GROUND_SHADER = preload("res://shaders/bellandur_ground.gdshader")
var imported: Node3D
var street: Node3D
var info: Dictionary = {}
var mesh_total := 0
var collider_total := 0
var weather_hidden := 0
var infill_total := 0
var ground: MeshInstance3D
var asphalt: MeshInstance3D
var meshes: Dictionary = {}
var source_meshes: Array[MeshInstance3D] = []
var road_candidates: Array[MeshInstance3D] = []
var origin := Vector3(342.0,-0.1,-79.0)
var yaw := deg_to_rad(177.0)

func _canonical(value: String) -> String:
	# glTF importer can remove separators or change case in node names.
	var key := ""
	for ch in value.to_lower():
		if ch in "abcdefghijklmnopqrstuvwxyz0123456789":
			key += ch
	return key

func setup(s: Node3D) -> bool:
	street = s
	var file := FileAccess.open(FIT,FileAccess.READ)
	if file == null:
		push_error("BELLANDUR_MERGE missing fit data")
		return false
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		push_error("BELLANDUR_MERGE invalid fit data")
		return false
	info = data
	var packed := load(SOURCE) as PackedScene
	if packed == null:
		push_error("BELLANDUR_MERGE missing imported exact GLB")
		return false
	imported = packed.instantiate() as Node3D
	if imported == null:
		push_error("BELLANDUR_MERGE invalid imported root")
		return false
	imported.name = "OriginalBellandurGLB"
	add_child(imported)
	imported.rotation.y = yaw
	imported.position = -(Basis(Vector3.UP,yaw)*origin)
	_scan(imported)
	if road_candidates.size() == 1:
		asphalt = road_candidates[0]
		# Asphalt collision comes from the non-overlapping ground partition below.
		print("BELLANDUR_ROAD_IDENTIFIED node=",asphalt.name," mesh=",asphalt.mesh.resource_name," bounds=",_source_bounds(asphalt))
	else:
		push_error("BELLANDUR_MERGE expected one original asphalt mesh; candidates="+str(road_candidates.size()))
		return false
	if mesh_total < 1300 or ground == null or asphalt == null or weather_hidden < 2:
		push_error("BELLANDUR_MERGE missing source components: meshes=%d weather=%d ground=%s road=%s" % [mesh_total,weather_hidden,str(ground!=null),str(asphalt!=null)])
		return false
	var terrain_material := ground.get_active_material(0) as StandardMaterial3D
	if terrain_material == null:
		push_error("BELLANDUR_MERGE expected original ground material")
		return false
	var cut := ShaderMaterial.new()
	cut.shader = GROUND_SHADER
	cut.set_shader_parameter("ground_tint",terrain_material.albedo_color)
	cut.set_shader_parameter("ground_roughness",terrain_material.roughness)
	ground.material_override = cut
	# All walkable ground is represented by ONE non-overlapping top-surface mesh.
	# Asphalt, curb and service road occupy disjoint footprints. No stacked road
	# box, duplicate curb trimesh, or terrain directly underneath those faces.
	var faces := PackedVector3Array()
	var regions: Array = info.get("collision_surface_v2", [])
	if regions.size() != 4:
		push_error("BELLANDUR_COLLISION missing four partitioned surface regions")
		return false
	for region in regions:
		var section := _faces(region["faces"],float(region["height"]))
		if section.is_empty() or section.size()%3 != 0:
			push_error("BELLANDUR_COLLISION invalid surface: "+str(region["name"]))
			return false
		faces.append_array(section)
		print("BELLANDUR_SURFACE region=",region["name"]," triangles=",section.size()/3," height=",region["height"])
	var body := StaticBody3D.new()
	body.name = "BellandurSingleWalkableGround"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "PartitionedGroundSurface"
	var shape := ConcavePolygonShape3D.new()
	# Explicit upward face winding in the offline geometry. No underside contacts.
	shape.backface_collision = false
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	collider_total += 1
	print("BELLANDUR_COLLISION_PARTITION_READY triangles=",faces.size()/3," area_m2=",info["collision_partition_area_m2"])
	# Connect the district to the existing road and dry refuge. Added surfacing only; imported asphalt stays visible above it.
	var road_mat := asphalt.get_active_material(0)
	var extend := SurfaceTool.new()
	extend.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in _faces(info["extension_faces"],-0.025):
		extend.set_normal(Vector3.UP)
		extend.add_vertex(vertex)
	var apron := MeshInstance3D.new()
	apron.name = "MissionDistrictGroundExtension"
	apron.mesh = extend.commit()
	apron.material_override = terrain_material
	add_child(apron)
	_box_road(Vector3(0,0.055,0),Vector3(152,0.11,10),road_mat)
	# Reuse the exact uploaded architectural meshes as additional instances on verified clear verges.
	for entry in info["infill"]:
		if not _place_instance(entry):
			push_error("BELLANDUR_MERGE missing source model: "+str(entry["name"]))
			return false
	print("BELLANDUR_MERGED_READY source_meshes=",mesh_total," colliders=",collider_total," preview_weather_hidden=",weather_hidden," new_source_instances=",infill_total)
	return true

func _faces(values: Array, height: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,values.size(),2):
		out.append(Vector3(float(values[i]),height,float(values[i+1])))
	return out

func _scan(node: Node) -> void:
	if node is MeshInstance3D:
		var m := node as MeshInstance3D
		if m.mesh != null:
			mesh_total += 1
			var title := _canonical(str(m.name))
			var resource_title := _canonical(m.mesh.resource_name)
			meshes[title] = m
			source_meshes.append(m)
			var size := m.get_aabb().size
			if title.contains("fictionalgameplayfloodreach") or title.contains("rainstreaks") or resource_title.contains("fictionalgameplayfloodreach") or resource_title.contains("monsoonraingeometry"):
				m.hide()
				weather_hidden += 1
			elif title.contains("largescaleground") or (size.x>700 and size.z>600 and size.y>0.1 and size.y<1.0):
				ground = m
			elif _is_original_asphalt(m,title,resource_title):
				road_candidates.append(m)
			elif title.contains("roadsideconcreteedges") or resource_title.contains("roadsideconcreteedges"):
				pass # curb geometry is included in the partition, not a second collider
			elif _solid(title):
				_add_collision(m)
	# Snapshot children; collision helpers may add nodes, but are not source meshes.
	for child in node.get_children():
		_scan(child)

func _source_bounds(m: MeshInstance3D) -> AABB:
	var to_source := imported.global_transform.affine_inverse() * m.global_transform
	return to_source * m.get_aabb()

func _is_original_asphalt(m: MeshInstance3D, _title: String, _resource_title: String) -> bool:
	# Original GLB contains two flat 720 x 660 m networks: concrete at y=.025,
	# asphalt at y=.058. Use source-space bounds, not the rotated world AABB.
	var b := _source_bounds(m)
	if absf(b.size.x-720.0)>1.0 or absf(b.size.z-660.0)>1.0 or b.size.y>0.015:
		return false
	var material := m.get_active_material(0)
	var material_title := _canonical(material.resource_name) if material != null else ""
	print("BELLANDUR_NETWORK_CANDIDATE node=",m.name," mesh=",m.mesh.resource_name," material=",material_title," y=",b.get_center().y)
	if absf(b.get_center().y-0.058)>0.012:
		return false
	# Geometry is unique in the verified GLB, even if importer changes names.
	return true

func _solid(title: String) -> bool:
	# Compact name matching also tolerates Godot's import naming conventions.
	return title.begins_with("osmbuilding") or title.ends_with("wall") or title.contains("detailedindianhouse") or title.contains("detailedbengalururesidence") or title.contains("bellandurmarketshoprow") or title.contains("bellandurapartmentwithbalconies") or title.contains("cc0detailedgreenyellowauto") or title.contains("bengaluruautocopy") or title.contains("openmonsoondrain") or title.contains("streetutilitypole") or title.contains("branchingavenuetree") or title.contains("bengaluruteastall") or title.contains("indianstreetfoodcart")

func _add_collision(m: MeshInstance3D) -> void:
	if not m.is_visible_in_tree():
		return
	m.create_trimesh_collision()
	collider_total += 1

func _box_road(at: Vector3,size: Vector3,material: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = material
	mi.position = at
	add_child(mi)
	# Visual only: the partitioned ground already contains the exact link footprint.
	mi.name = "MissionRoadVisualOnly"

func _place_instance(entry: Dictionary) -> bool:
	var source := meshes.get(_canonical(str(entry["name"]))) as MeshInstance3D
	if source == null:
		var xyz: Array = entry["source_position"]
		var expected := Vector3(float(xyz[0]),float(xyz[1]),float(xyz[2]))
		var candidates: Array[MeshInstance3D] = []
		for m in source_meshes:
			if imported.to_local(m.global_position).distance_to(expected) < 0.025:
				candidates.append(m)
		if candidates.size() != 1:
			print("BELLANDUR_INFILL_LOOKUP name=",entry["name"]," candidates=",candidates.size())
			return false
		source = candidates[0]
	print("BELLANDUR_INFILL_IDENTIFIED requested=",entry["name"]," imported=",source.name)
	var mi := MeshInstance3D.new()
	mi.name = "MissionInfill_%d" % infill_total
	mi.mesh = source.mesh
	mi.material_override = source.material_override
	for i in range(source.get_surface_override_material_count()):
		mi.set_surface_override_material(i,source.get_surface_override_material(i))
	var source_basis := imported.global_transform.basis.inverse()*source.global_transform.basis
	var basis := Basis(Vector3.UP,deg_to_rad(float(entry["yaw"])))*source_basis
	var aabb := source.get_aabb()
	var lo := Vector3(INF,INF,INF)
	var hi := Vector3(-INF,-INF,-INF)
	for i in range(8):
		var p := basis*aabb.get_endpoint(i)
		lo = lo.min(p)
		hi = hi.max(p)
	var at := Vector3(float(entry["x"])-(lo.x+hi.x)*0.5,-lo.y+0.01,float(entry["z"])-(lo.z+hi.z)*0.5)
	mi.transform = Transform3D(basis,at)
	add_child(mi)
	_add_collision(mi)
	infill_total += 1
	return true

func samples(key: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for p in info.get(key,[]):
		points.append(Vector3(float(p[0]),float(p[1]),float(p[2])))
	return points

func contains_point(p: Vector3) -> bool:
	var source := imported.to_local(p)
	return (absf(source.x)<399.0 and absf(source.z)<359.0) or (absf(p.x)<109.0 and absf(p.z)<109.0)

func verify_after_setup() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var state := get_world_3d().direct_space_state
	# All actual mission coordinates, road spawn, service road, and dry refuge must have low walkable ground.
	var positions: Array[Vector3] = [Vector3(7,0,4.8),Vector3(7,0,0),Vector3(33,0,-1.85),Vector3(-70,0,4.9)]
	for key in ["TRASH","DRAINS","DIGS","LINKS"]:
		var constants: Dictionary = street.day.get_script().get_script_constant_map()
		for p in constants[key]:
			positions.append(p)
	for p in positions:
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x,1.0,p.z),Vector3(p.x,-0.3,p.z),1)
		var hit := state.intersect_ray(query)
		if hit.is_empty() or hit.normal.y<0.6 or hit.position.y>0.35:
			push_error("BELLANDUR_MERGE missing usable mission ground at "+str(p))
			get_tree().quit(13)
			return
	# Recheck the exact location that failed in both prior runs. Its uploaded
	# asphalt footprint has a top at .158 m, NOT the old road box at .11 m.
	var old_jump := PhysicsRayQueryParameters3D.create(Vector3(7,0.8,-3.2),Vector3(7,-0.3,-3.2),1,[street.player.get_rid()])
	var floor_hit := state.intersect_ray(old_jump)
	if floor_hit.is_empty() or absf(floor_hit.position.y-0.158)>0.02 or floor_hit.normal.y<0.85 or str(floor_hit.collider.name)!="BellandurSingleWalkableGround":
		push_error("BELLANDUR_COLLISION old jump point floor mismatch: "+str(floor_hit))
		get_tree().quit(16)
		return
	print("BELLANDUR_COLLISION_FLOOR_CHECK point=(7,-3.2) y=",floor_hit.position.y," body=",floor_hit.collider.name)
	# At depth under the removable soil covers, original GLB ground must not bridge the pit.
	var hole := PhysicsRayQueryParameters3D.create(Vector3(32,-0.48,60),Vector3(32,-4.7,60),1)
	var result := state.intersect_ray(hole)
	if result.is_empty() or result.position.y > -2.0:
		push_error("BELLANDUR_MERGE excavation opening is obstructed")
		get_tree().quit(14)
		return
	print("BELLANDUR_MERGED_GROUND_CHECK mission_points=",positions.size()," pit_clear=true")
	get_tree().quit(0)
