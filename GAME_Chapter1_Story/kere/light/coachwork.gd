extends RefCounted

# Both versions use the original wheel pivots, steering, seats, passenger and door hinge.
var coat:=StandardMaterial3D.new()
var trim:=StandardMaterial3D.new()
var panes:=StandardMaterial3D.new()
var alloy:=StandardMaterial3D.new()

func panel(size:Vector3,radius:float)->ArrayMesh:
	# Box with cylindrical edges and corner octants, built once at spawn.
	var mesh:=BoxMesh.new()
	mesh.size=size
	mesh.subdivide_width=5
	mesh.subdivide_height=5
	mesh.subdivide_depth=5
	var a:=mesh.get_mesh_arrays()
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var r:=minf(radius,minf(size.x,minf(size.y,size.z))*.487)
	var inner:=size*.5-Vector3.ONE*r
	for i in v.size():
		var p:=v[i]
		for k in 3:
			var u:=absf(p[k])/size[k]
			if u>.49:continue
			p[k]=signf(p[k])*(inner[k]+r*.49 if u>.28 else inner[k]*.83)
		var core:=p.clamp(-inner,inner)
		n[i]=(p-core).normalized()
		v[i]=core+n[i]*r
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TANGENT]=null
	var soft:=ArrayMesh.new()
	soft.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return soft

func put(base:Node3D,at:Vector3,mesh:Mesh,m:Material)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.position=at
	part.mesh=mesh
	part.material_override=m
	base.add_child(part)
	return part

func bar(base:Node3D,a:Vector3,b:Vector3,r:float,m:Material):
	var beam:=CylinderMesh.new()
	beam.radial_segments=10
	beam.height=a.distance_to(b)
	beam.top_radius=r
	beam.bottom_radius=r
	var ob:=put(base,(a+b)*.5,beam,m)
	ob.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func sheet(base:Node3D,rows:Array,m:Material):
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows.size()-1:
		for i in rows[j].size()-1:
			var a:Vector3=rows[j][i]
			var b:Vector3=rows[j][i+1]
			var c:Vector3=rows[j+1][i]
			var d:Vector3=rows[j+1][i+1]
			for pt in [a,b,c,b,d,c]:s.add_vertex(pt)
	s.index()
	s.generate_normals()
	var part:=put(base,Vector3.ZERO,s.commit(),m)
	if m==panes:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func screen(at:float,u:float,front:float)->Vector3:
	var z:float=lerpf(1.01,.481,at) if front>0 else lerpf(-1.28,-.921,at)
	return Vector3(u*(.79-.122*at),1.047+.829*at+.035*at*(1.-u*u),z+front*(.093*(1.-u*u)+sin(at*PI)*.024))

func build(base:Node3D):
	trim.albedo_color=Color("192125")
	trim.metallic=.37
	trim.roughness=.3
	alloy.albedo_color=Color("b4b6b4")
	alloy.metallic=.86
	alloy.roughness=.21
	coat.albedo_color=Color("225a7b")
	coat.roughness=.229
	coat.metallic=.48
	coat.clearcoat_enabled=true
	coat.clearcoat=.94
	coat.clearcoat_roughness=.114
	coat.cull_mode=BaseMaterial3D.CULL_DISABLED
	panes.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	panes.albedo_color=Color(.145,.227,.271,.49)
	panes.roughness=.111
	panes.metallic=.38
	panes.metallic_specular=.59
	panes.cull_mode=BaseMaterial3D.CULL_DISABLED
	var door:Node3D
	for child in base.get_children():
		if child is Node3D and child.position.distance_to(Vector3(.77,1.02,.59))<.005:door=child
		if not child is MeshInstance3D:continue
		var m:=child.material_override as StandardMaterial3D
		if m==null:continue
		if child.mesh is ArrayMesh and child.position==Vector3.ZERO:
			coat.albedo_color=m.albedo_color
			child.material_override=coat
			continue
		if not child.mesh is BoxMesh:continue
		var size:Vector3=child.mesh.size
		if child.position.y>1.9 or size.is_equal_approx(Vector3(.1,.85,.11)) or size.is_equal_approx(Vector3(1.44,.84,.035)):
			child.hide()
			continue
		child.mesh=panel(size,.051)
		if m.albedo_color==coat.albedo_color:child.material_override=coat
	# Earlier city props have a pivot between the body and the mesh.
	for pivot in base.get_children():
		if pivot.get_class()!="Node3D":continue
		for b in pivot.get_children():
			if not b is MeshInstance3D or not b.mesh is BoxMesh or not b.position.is_zero_approx():continue
			var dims:Vector3=b.mesh.size
			if dims.is_equal_approx(Vector3(.1,.85,.11)):
				b.hide()
				continue
			b.mesh=panel(dims,.056)
			if dims.is_equal_approx(Vector3(.14,.40,1.62)):b.material_override=coat
	if door:
		for b in door.get_children():
			if b is MeshInstance3D and b.mesh is BoxMesh:
				b.mesh=panel(b.mesh.size,.05)
				if b.position.x<.01:b.material_override=coat
	put(base,Vector3(0,1.091,.773),panel(Vector3(1.486,.198,.361),.073),trim)
	put(base,Vector3(0,1.749,.672),panel(Vector3(.255,.083,.067),.029),trim)
	bar(base,Vector3(0,1.765,.672),Vector3(0,1.889,.52),.014,trim)
	var taxi:=base.get_parent().name=="AmbientCompactTaxi"
	# Seat wings, head restraints and piping sit inside the original cabin envelope.
	var fabric:=StandardMaterial3D.new()
	fabric.albedo_color=Color("392f2d") if taxi else Color("242b31")
	fabric.roughness=.79
	fabric.albedo_texture=preload("res://street_art/canvas.png")
	fabric.uv1_triplanar=true
	fabric.uv1_scale=Vector3.ONE*3.
	for side in [-1.,1.]:
		var x:float=side*.39
		put(base,Vector3(x,1.217,-.48),panel(Vector3(.541,.552,.159),.074),fabric)
		put(base,Vector3(x,1.569,-.473),panel(Vector3(.293,.199,.139),.064),fabric)
		for rail in [-1.,1.]:
			bar(base,Vector3(x+rail*.074,1.413,-.467),Vector3(x+rail*.074,1.538,-.467),.011,alloy)
			put(base,Vector3(x+rail*.24,1.233,-.414),panel(Vector3(.087,.428,.148),.038),fabric)
		put(base,Vector3(side*.864,.68,.217),panel(Vector3(.034,.052,1.782),.015),trim)
		put(base,Vector3(side*.872,.79,-1.247),panel(Vector3(.025,.117,.231),.021),alloy)
		for j in 6:
			put(base,Vector3(x-.092+j*.036,1.171,.688),panel(Vector3(.012,.023,.125),.004),alloy)
	put(base,Vector3(0,1.135,.564),panel(Vector3(.237,.142,.062),.021),trim)
	put(base,Vector3(0,1.145,.528),panel(Vector3(.176,.092,.01),.004),panes)
	if taxi:
		for b in base.get_parent().get_children():
			if b is MeshInstance3D and b.mesh is BoxMesh and b.position.y>1.6:
				b.mesh=panel(Vector3(.464,.137,.209),.063)
				b.position.y=1.64
	for side in [-1.,1.]:
		var rows:=[]
		for i in 7:
			var row:=[]
			for j in 13:row.append(screen(i/6.,(j/6.-1.)*side,side))
			rows.append(row)
		sheet(base,rows,panes)
		for k in [-1.,1.]:
			bar(base,screen(.0,k,side),screen(1.,k,side),.05,coat)
			bar(base,screen(.0,k*.95,side),screen(1.,k*.95,side),.022,trim)
		for i in [0,6]:
			for j in 6:bar(base,rows[i][2*j],rows[i][2*j+2],.023,trim)
		var bottom:=Vector3(side*.789,1.062,-.204)
		var top:=Vector3(side*.668,1.874,-.222)
		bar(base,bottom,top,.045,trim)
		bar(base,screen(1.,side,-1.),screen(1.,side,1.),.051,coat)
		bar(base,screen(.0,side,-1.),screen(.0,side,1.),.045,coat)
		bar(base,screen(.0,side,-1.)+Vector3.UP*.042,screen(.0,side,1.)+Vector3.UP*.042,.011,alloy)
		sheet(base,[[screen(.0,side,-1.),bottom],[screen(1.,side,-1.),top]],panes)
		var mount:Node3D=door if door!=null and side>0 else base
		var move:=mount.position if mount!=base else Vector3.ZERO
		sheet(mount,[[bottom-move,screen(.0,side,1.)-move],[top-move,screen(1.,side,1.)-move]],panes)
		for z in [-.76,.01]:
			put(base,Vector3(side*.886,.931,z),panel(Vector3(.05,.047,.196),.022),alloy)
		var mirror:=put(base,Vector3(.926*side,1.38,.552),panel(Vector3(.198,.15,.227),.072),coat)
		mirror.rotation.y=side*.21
		bar(base,Vector3(.063*side,1.096,1.097),Vector3(.577*side,1.159,1.028),.011,trim)
	# Smooth convex roof with rolled edges.
	var rows:=[]
	for j in 11:
		var v:=j*.1
		var row:=[]
		for i in 17:
			var u:=i*.125-1.
			var at:=screen(1.,u,-1.).lerp(screen(1.,u,1.),v)
			at.y+=.071*sin(PI*v)*(.97-.73*u*u)
			at.x+=.041*u*sin(PI*v)
			row.append(at)
		rows.append(row)
	sheet(base,rows,coat)
	for i in 2:
		put(base,Vector3(.43 if i==0 else -.43,1.53,-.52),panel(Vector3(.293,.183,.159),.065),trim)
	for arm in base.find_children("*","MeshInstance3D",true,false):
		if not arm.mesh is BoxMesh:
			if not arm.mesh is ArrayMesh or not arm.get_parent() is Node3D or not is_equal_approx(absf(arm.get_parent().position.x),.0968):continue
		elif not arm.mesh.size.is_equal_approx(Vector3(.03,.44,.06)):continue
		var pivot:Node3D=arm.get_parent()
		var side:=signf(arm.position.x)
		if is_zero_approx(side):
			side=signf(pivot.position.x)
			pivot=pivot.get_parent()
		arm.hide()
		var ring:=TorusMesh.new()
		ring.inner_radius=.145
		ring.outer_radius=.183
		ring.rings=24
		ring.ring_segments=8
		var rim:=put(pivot,Vector3(side*.113,0,0),ring,alloy)
		rim.rotation.z=PI*.5
		for i in 8:
			var angle:=TAU*i/8.
			var beam:=put(pivot,Vector3(.119*side,.095*cos(angle),.095*sin(angle)),panel(Vector3(.029,.152,.038),.012),alloy)
			beam.rotation.x=angle
		var hub:=CylinderMesh.new()
		hub.top_radius=.051
		hub.bottom_radius=.051
		hub.height=.043
		put(pivot,Vector3(.124*side,0,0),hub,trim).rotation.z=PI*.5


func finish_fleet(street:Node3D):
	var colours:={"green":"076244","yellow":"e5a521","orange":"de711c","glass":"3d5b66","silver":"a6aeab","seat":"47312a","rubber":"161719","black":"1d2022","white":"dedfdc","red":"9d181a","blue":"24446a","gray":"596166","light":"eee0c7"}
	var materials:={}
	var roots:={}
	for wheel in street.find_children("wheel_front","Node3D",true,false):
		var root:Node3D=wheel.get_parent()
		if root.has_node("world_green"):roots[root]=true
	for node in street.find_children("world_*","MeshInstance3D",true,false):
		var parent:Node3D=node.get_parent()
		if not roots.has(parent) and not (parent.has_node("world_rubber") or parent.has_node("wheel_front_l")):continue
		var key:=str(node.name).trim_prefix("world_")
		if not colours.has(key):continue
		if not materials.has(key):
			var m:=StandardMaterial3D.new()
			m.albedo_color=Color(colours[key])
			m.roughness=.32
			m.metallic=.37
			if key in ["green","white","blue","orange","red"]:
				m.clearcoat_enabled=true
				m.clearcoat=.86
				m.clearcoat_roughness=.137
			if key in ["yellow","seat","rubber"]:
				m.metallic=.0
				m.roughness=.76
				m.normal_enabled=true
				m.normal_texture=preload("res://assets/bellandur_full/concrete_micro_normal.png")
				m.normal_scale=.225
				m.uv1_triplanar=true
				m.uv1_scale=Vector3.ONE*2.4
			if key=="glass":
				m.albedo_color=Color(.185,.296,.336,.44)
				m.roughness=.113
				m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
				m.cull_mode=BaseMaterial3D.CULL_DISABLED
			if key=="silver":m.metallic=.88
			materials[key]=m
		node.material_override=materials[key]
	if roots.size()==0:return
	var black:Material=materials.black
	var chrome:Material=materials.silver
	var yellow:Material=materials.yellow
	var rubber:=StandardMaterial3D.new()
	rubber.albedo_color=Color("171818")
	rubber.roughness=.8
	var endcap:=panel(Vector3(.117,.16,.077),.035)
	var apron:=panel(Vector3(.047,.84,.665),.02)
	var plate:=panel(Vector3(.295,.127,.031),.014)
	for root in roots:
		for piece in root.find_children("wheel_*","MeshInstance3D",true,false):
			var k:=str(piece.name).get_slice("_",str(piece.name).get_slice_count("_")-1)
			if k=="rubber":piece.material_override=rubber
			elif materials.has(k):piece.material_override=materials[k]
		for s in [-1.,1.]:
			bar(root,Vector3(s*.66,1.69,-1.16),Vector3(s*.66,1.69,.894),.036,black)
			bar(root,Vector3(s*.657,1.745,-1.16),Vector3(s*.657,1.745,.879),.012,chrome)
			bar(root,Vector3(s*.643,.954,-1.13),Vector3(s*.643,1.69,-1.11),.026,black)
			bar(root,Vector3(s*.626,1.681,.92),Vector3(s*.581,1.05,1.07),.031,black)
			bar(root,Vector3(s*.537,1.23,1.),Vector3(s*.716,1.34,1.138),.014,chrome)
			put(root,Vector3(s*.726,1.38,1.15),endcap,black)
			# Rear canvas quarter panel and stainless grab rail.
			put(root,Vector3(s*.63,1.29,-.833),apron,black)
			bar(root,Vector3(s*.66,.94,-.486),Vector3(s*.66,1.674,-.486),.019,chrome)
			bar(root,Vector3(s*.66,.471,-1.177),Vector3(s*.66,.471,.802),.026,chrome)
			bar(root,Vector3(s*.664,.536,-1.181),Vector3(s*.664,.536,.792),.021,black)
			bar(root,Vector3(s*.65,1.686,-1.163),Vector3(s*.65,.976,-1.17),.033,black)
			for i in 4:bar(root,Vector3(s*.661,.76+i*.042,-1.07),Vector3(s*.661,.76+i*.042,-.69),.011,black)
		put(root,Vector3(0,.68,-1.212),plate,yellow)
		bar(root,Vector3(-.55,1.677,1.012),Vector3(.55,1.677,1.012),.036,black)
		bar(root,Vector3(-.52,1.114,1.08),Vector3(.52,1.114,1.08),.023,black)
		bar(root,Vector3(0,1.115,1.085),Vector3(.34,1.472,1.046),.012,black)
		bar(root,Vector3(-.639,.453,-1.233),Vector3(.639,.453,-1.233),.044,chrome)
	print("STREETLIGHT detailed autos=",roots.size())

