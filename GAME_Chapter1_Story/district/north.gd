extends Node3D

# Two local streets reached from the existing signed alleys. All coordinates are
# in the unused north field, within the playable perimeter.
func build(street) -> void:
	name = "NorthResidentialBlocks"
	var art = street._bellandur_art
	var road: Material = art.urban_surface("asphalt_source")
	var paving: Material = art.urban_surface("concrete_source")
	for z in [-52.0,-87.0]:
		street._urban_box(Vector3(0,0.012,z),Vector3(126,0.024,5.6),road)
		for side in [-1.0,1.0]:
			for bounds in [Vector2(-63,-35.5),Vector2(-29.3,29.3),Vector2(35.5,63)]:
				street._urban_box(Vector3((bounds.x+bounds.y)*0.5,0.049,z+side*3.65),Vector3(bounds.y-bounds.x,0.098,1.7),paving,true)
	for x in [-32.4,32.4]:
		for bounds in [Vector2(-49.2,-33.42),Vector2(-84.2,-54.8),Vector2(-100,-89.8)]:
			street._urban_box(Vector3(x,0.012,(bounds.x+bounds.y)*0.5),Vector3(6.2,0.024,bounds.y-bounds.x),road)
	var canopy_scene := preload("res://assets/street/vegetation/namma_flowering_tree.glb")
	var count := 0
	for z in [-42.0,-62.0,-77.0,-97.0]:
		for x in [-55.0,-42.0,-21.0,-7.0,7.0,21.0,44.0,57.0]:
			var code := (count*3+floori(absf(z)))%5
			var kind: String = ["house_a","apartment","house_b","house_c","house_a"][code]
			var home: Node3D = art.planned_building(kind,Vector3(9.6,13.0,8.7))
			var yaw := PI if z in [-42.0,-77.0] else 0.0
			home.position = Vector3(x,0.0,z)
			home.rotation.y = yaw
			street.add_child(home)
			var size: Vector3 = home.get_meta("visual_size")
			street._building_collision(kind,home,size)
			var entry_z: float = z+cos(yaw)*size.z*0.5
			var walk_z: float = z+cos(yaw)*5.6
			street._urban_box(Vector3(x,0.008,(entry_z+walk_z)*0.5),Vector3(1.3,0.016,absf(walk_z-entry_z)),paving)
			if count%3==0:
				var tree := canopy_scene.instantiate() as Node3D
				tree.set_meta("kere_tree",true)
				tree.scale = Vector3.ONE*0.61
				tree.position = Vector3(x+5.5,0,z+1.3)
				street.add_child(tree)
				street._box_collider(Vector3(0.36,2.0,0.36),tree.position+Vector3.UP)
			count += 1
	var group_index := 0
	for child in street.get_node("ChapterHorizon").get_children():
		if child is MultiMeshInstance3D:
			if group_index < 5:
				var original := child.material_override as StandardMaterial3D
				var windows := ShaderMaterial.new()
				windows.shader = preload("res://district/skyline.gdshader")
				windows.set_shader_parameter("paint",original.albedo_color)
				child.material_override = windows
			group_index += 1
	print("NORTH_BLOCKS homes=",count)

# Group static copies by mesh and city block to retain culling while sharing draw calls.
func batch(street: Node3D) -> void:
	var batches := {}
	for child in street.find_children("*","MeshInstance3D",true,false):
		var mi := child as MeshInstance3D
		if not mi.has_meta("north_architecture"):
			continue
		var at := mi.global_position
		var block := Vector2i(floori(at.x/32.0),floori(at.z/32.0))
		var key := "%d/%s" % [mi.mesh.get_instance_id(),block]
		if not batches.has(key):
			batches[key] = {"mesh":mi.mesh,"transforms":[]}
		batches[key].transforms.append(mi.global_transform)
		mi.hide()
	for record in batches.values():
		var batch_mesh := MultiMesh.new()
		batch_mesh.transform_format = MultiMesh.TRANSFORM_3D
		batch_mesh.mesh = record.mesh
		batch_mesh.instance_count = record.transforms.size()
		for i in record.transforms.size():
			batch_mesh.set_instance_transform(i,record.transforms[i])
		var view := MultiMeshInstance3D.new()
		view.multimesh = batch_mesh
		add_child(view)
