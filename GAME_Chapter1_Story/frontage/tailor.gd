extends RefCounted
# Pattern pieces in the bind pose of the 26-bone work uniform.
static var cut: ArrayMesh
static var fitted:Dictionary={}
static func underlayer(original:Mesh,role:String)->ArrayMesh:
	if fitted.has(role):return fitted[role]
	var result:=ArrayMesh.new()
	for surface in original.get_surface_count():
		var data:=original.surface_get_arrays(surface)
		if surface==0:
			var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
			for i in points.size():
				var p:=points[i]
				if bones[4*i] not in [0,1] or p.z>-.061:continue
				if (p.y>1.19 and p.y<1.31 and absf(p.x)>.10) or (p.y>.989 and p.y<1.105 and absf(p.x)>.103):
					points[i].z*=.74
			data[Mesh.ARRAY_VERTEX]=points
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		result.surface_set_material(surface,original.surface_get_material(surface))
	fitted[role]=result
	return result
static func garment()->ArrayMesh:
	if cut:return cut
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sample:=[Vector3(.988,.202,.155),Vector3(1.032,.209,.16),Vector3(1.113,.204,.159),Vector3(1.161,.217,.163),Vector3(1.24,.226,.179),Vector3(1.304,.231,.176),Vector3(1.375,.231,.156),Vector3(1.414,.201,.128),Vector3(1.446,.136,.089)]
	for row in 57:
		var f:=float(row)/7.
		var piece:Vector3=sample[mini(int(f),7)].lerp(sample[mini(int(f)+1,8)],f-mini(int(f),7))
		var y:=piece.x
		var w:=clampf((y-.973)/.175,0.,1.)
		for i in 81:
			var theta:=TAU*i/80.
			var bias:=1.-smoothstep(1.17,1.38,y)
			var crease:=.003*sin(14.*theta+7.*y)+bias*(.0034*sin(139.*y+4.*sin(theta*3.))+.004*sin(7.*theta-19.*y))
			var sag:=.0065*sin(5.*theta+1.)*bias
			var p:=Vector3(sin(theta)*(piece.y+crease),y+sag,cos(theta)*(piece.z+crease))
			tool.set_bones(PackedInt32Array([1,0,0,0]))
			tool.set_weights(PackedFloat32Array([w,1.-w,0.,0.]))
			tool.set_uv(Vector2(theta,y))
			tool.add_vertex(p)
			if i<80 and row<56:
				var j:=81*row+i
				for index in [j,j+81,j+1,j+1,j+81,j+82]:tool.add_index(index)
	tool.generate_normals()
	cut=tool.commit()
	return cut
func fit(rig):
	rig.mesh_node.mesh=underlayer(rig.mesh_node.mesh,rig.role)
	var panel:=MeshInstance3D.new()
	panel.name="Tailored reflective shell"
	rig.add_child(panel)
	panel.mesh=garment()
	panel.skin=rig.mesh_node.skin
	panel.skeleton=NodePath("..")
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://frontage/uniform.gdshader")
	finish.set_shader_parameter("rescue",rig.role=="crew")
	panel.material_override=finish
	return finish
