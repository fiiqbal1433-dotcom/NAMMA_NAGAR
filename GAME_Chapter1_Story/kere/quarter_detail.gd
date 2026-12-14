extends Node3D

const MASON=preload("res://kere/masonry.gdshader")
const GROUND=preload("res://kere/paving.gdshader")
const MARK=preload("res://street_art/weather.png")
const MICRO=preload("res://assets/bellandur_full/concrete_micro_normal.png")
const TREES=[preload("res://kere/tree01.res"),preload("res://kere/tree11.res")]
const SIMPLE=preload("res://kere/tree00.res")
const PAVER=preload("res://assets/bellandur_full/namma_extended_visual_library_concrete_floor_worn_001_Rough.png")
const TAR=preload("res://assets/bellandur_full/namma_extended_visual_library_clean_asphalt_Rough.png")
var street
var d
var leaves:=ShaderMaterial.new()
var surfaces:Dictionary={}
var woods: Array=[]
var batches:Dictionary={}
var paint:Dictionary={}
var wet:=0.0
var silt:=0.0
var update:=0.0
var knobs:Array=[]
var plant_wheels:Array=[]
var level_led:Node3D
var gust:=0.0
var spray:GPUParticles3D
var wash:GPUParticles3D
var chips:GPUParticles3D
var rotor_fx:AudioStreamPlayer3D
var rake_sfx:AudioStreamPlayer3D
var benchmark
var details:=2
var light:=0.0
var highlights:=CameraAttributesPractical.new()
var state:={}
var floaters:Array=[]
var extra_green:Array=[]
var planters:Dictionary={}
var leaf_mat:ShaderMaterial

func masonry(tint:Color,kind:int)->ShaderMaterial:
	var key:=str(tint)+str(kind)
	if surfaces.has(key):return surfaces[key]
	var mat:=ShaderMaterial.new()
	mat.shader=MASON
	mat.set_shader_parameter("tone",tint)
	mat.set_shader_parameter("part",kind)
	mat.set_shader_parameter("plaster",preload("res://kere/light/plastered_wall_02_Diffuse.res"))
	mat.set_shader_parameter("grain",preload("res://kere/light/plastered_wall_02_nor_gl.res"))
	mat.set_shader_parameter("stain",MARK)
	mat.set_shader_parameter("arm",preload("res://kere/light/plastered_wall_02_arm.res"))
	surfaces[key]=mat
	return mat

func paving(src:StandardMaterial3D,layer:int)->ShaderMaterial:
	if surfaces.has(layer):return surfaces[layer]
	var mat:=ShaderMaterial.new()
	mat.shader=GROUND
	mat.set_shader_parameter("tiles",src.albedo_texture)
	mat.set_shader_parameter("grit",src.normal_texture)
	mat.set_shader_parameter("wear",MARK)
	mat.set_shader_parameter("rough",PAVER)
	if layer<2:
		var surface:="res://kere/light/"+("asphalt_04" if layer==0 else "pavement_02")
		mat.set_shader_parameter("tiles",load(surface+"_Diffuse.res"))
		mat.set_shader_parameter("grit",load(surface+"_nor_gl.res"))
		mat.set_shader_parameter("rough",load(surface+"_arm.res"))
	mat.set_shader_parameter("layer",layer)
	surfaces[layer]=mat
	return mat

func plant_tree(parent:Node3D,at:Vector3,scale_:float,id:int)->void:
	var m:=MeshInstance3D.new()
	if id%4==3:
		m.mesh=TREES[id%2]
		m.material_override=leaves
	else:
		m.mesh=preload("res://kere/light/island_tree_02.res")
		if not leaf_mat:
			leaf_mat=ShaderMaterial.new()
			leaf_mat.shader=preload("res://kere/light/canopy.gdshader")
			leaf_mat.set_shader_parameter("foliage",m.mesh.surface_get_material(2).albedo_texture)
		m.set_surface_override_material(2,leaf_mat)
	parent.add_child(m)
	m.position=at
	m.rotation.y=id*1.787
	m.scale=Vector3.ONE*scale_
	if id%4!=3:m.scale*=Vector3(.89,1.51,.89)
	woods.append([m,m.mesh])
	var far:=MeshInstance3D.new()
	far.mesh=SIMPLE
	if id%4!=3:far.scale=Vector3(1./.89,1./1.51,1./.89)
	far.material_override=leaves
	far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(far)
	far.visibility_range_begin=46
	m.visibility_range_end=46
	woods.back().append(far)

var avenue:=preload("res://frontage/avenue.gd").new()
func build(s):
	street=s
	d=s.day
	var art=s._bellandur_art
	leaves.shader=preload("res://kere/leaves.gdshader")
	var road=art.urban_surface("asphalt_source")
	var walk=art.urban_surface("concrete_source")
	var houses:=0
	for rec in art.architecture.values():
		var mesh:Mesh=rec.mesh
		for i in mesh.get_surface_count():
			var m=mesh.surface_get_material(i)
			if not m is StandardMaterial3D:continue
			var key:String=m.resource_name.to_lower()
			if key in ["wall","trim","base","accent","glass"]:
				mesh.surface_set_material(i,masonry(m.albedo_color,{"wall":1,"base":2,"glass":3}.get(key,0)))
			elif key in ["tank","tankrib","pipe","metal","frame","shutter","shutterline","ac"]:
				m.metallic=.58 if key!="tank" else .04
				m.roughness=.42
			elif key=="doorpanel":
				m.albedo_texture=MARK
				m.uv1_triplanar=true
				m.uv1_scale=Vector3(3,.18,3)
	var east=s.get_node_or_null("EastDistrict")
	for child in s.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if mi.mesh==null:continue
		if mi.has_meta("north_architecture"):
			houses+=1
			services(mi,houses)
		elif mi.mesh==art.assets.tree.mesh:
			var bounds:Vector3=mi.get_parent().get_meta("visual_size")
			mi.hide()
			plant_tree(mi.get_parent(),Vector3.ZERO,bounds.x*.29,woods.size())
		elif mi.material_override==road or mi.material_override==walk:
			mi.material_override=paving(mi.material_override,0 if mi.material_override==road else 1)
		elif mi.mesh is PlaneMesh and mi.material_override is StandardMaterial3D and mi.material_override.albedo_texture==preload("res://assets/bellandur_full/urban_verge.png"):
			mi.material_override=paving(mi.material_override,2)
		elif mi.mesh is BoxMesh and mi.material_override is StandardMaterial3D and east!=null and east.is_ancestor_of(mi):
			var dims:Vector3=mi.mesh.size
			var c:Color=mi.material_override.albedo_color
			if dims.y>3. and dims.x>4.:mi.material_override=masonry(c,0)
			elif dims.y>1. and minf(dims.x,dims.z)<.07 and c.b>c.r:mi.material_override=masonry(c,3)
		if mi.material_override==null and not mi.has_meta("north_architecture"):
			for k in mi.mesh.get_surface_count():
				var src=mi.get_surface_override_material(k)
				if src==road or src==walk:mi.set_surface_override_material(k,paving(src,0 if src==road else 1))
	for node in s.get_children():
		if node is Node3D and node.has_meta("kere_tree"):
			node.hide()
			plant_tree(self,node.position,.81,woods.size())
	var group:=0
	for item in s.get_node("ChapterHorizon").get_children():
		if item is MultiMeshInstance3D:
			if group==7:
				var mm:MultiMesh=item.multimesh
				mm.mesh=SIMPLE
				item.material_override=leaves
				for i in mm.instance_count:
					var at:=mm.get_instance_transform(i).origin
					at.y=0.
					mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,float(i)).scaled(Vector3.ONE*1.55),at))
			elif group==8 or group==6:item.hide()
			group+=1
	for i in 34:
		var x:float=-97.+float(i%17)*11.9
		var z:=103.5 if i>=17 else -105.
		plant_tree(self,Vector3(x,0,z),1.12,woods.size())
		extra_green.append(woods.back())
	for i in 14:
		var z:=39.+i*4.6
		plant_tree(self,Vector3(-104,0,z),1.34,woods.size())
	avenue.roadside(self)
	for i in 9:
		var at:=Vector3(-54.+float(i)*12.0,.028,1.76 if i%2==0 else -1.8)
		disc(self,at,.345,.015,"353535")
		disc(self,at+Vector3.UP*.012,.302,.014,"55554f")
		for j in 6:piece(self,at+Vector3(0,.021,j*.066-.163),Vector3(.41,.008,.022),"343430")
	for x in [-62.,54.]:
		for i in 9:piece(self,Vector3(x,.033,-2.82+.71*i),Vector3(1.75,.009,.30),"c4c1af")
	batch()
	room()
	shelter()
	vehicles()
	d._camera.attributes=highlights
	for i in 24:
		var chip:=piece(self,Vector3.ZERO,Vector3(.08+(i%4)*.035,.013,.045+(i%3)*.024),["78512f","836945","77714f","917843"][i%4])
		chip.hide()
		floaters.append(chip)
	print("KERE DISTRICT homes=",houses," trees=",woods.size()," materials=",surfaces.size()," cast=",get_tree().get_nodes_in_group("kere_cast").size())

func services(mi:MeshInstance3D,id:int):
	var b:=mi.mesh.get_aabb()
	var transforms:=mi.global_transform
	var h:=b.end.y
	var w:=b.size.x
	terraces(transforms,w,h,id)
	avenue.facade(self,transforms,w,h,id)
	if "apartment" in mi.get_parent().name:
		var roof:=Vector3(-w*.24,h,-1.4)
		inst(transforms,roof+Vector3.UP*.65,Vector3(1.45,1.30,1.45),"283538",true)
		for i in 6:inst(transforms,roof+Vector3.UP*(.1+.23*i),Vector3(1.51,.055,1.51),"384649",true)
		inst(transforms,roof+Vector3.UP*1.37,Vector3(.78,.15,.78),"161d20",true)
		inst(transforms,Vector3(.32*w,h+.59,-1.6),Vector3(1.9,1.18,2.7),"948675")
		inst(transforms,Vector3(.32*w,h+1.23,-1.6),Vector3(2.18,.17,2.9),"ccbead")
		# Enclosed stair core and tread edges within the stilted ground floor.
		inst(transforms,Vector3(-2,1.5,-1.4),Vector3(2.14,3.,2.5),"948575")
		for j in 14:inst(transforms,Vector3(.15,.104*(j+1),2.62-.265*j),Vector3(1.37,.208*(j+1),.29),"958778")
	if id%3==0 and w>5.5:
		var base:=Vector3(-w*.5,1.55,-.62)
		inst(transforms,base,Vector3(.19,.47,.33),"747a75")
		inst(transforms,base+Vector3(-.102,.06,0),Vector3(.02,.13,.17),"263f49")
		inst(transforms,base+Vector3(-.04,-.80,0),Vector3(.041,1.42,.04),"434241")
	if w>6.0:
		for n in (2 if h>9 else 1):
			var ac:=Vector3(w*.5,2.+n*3.1,.08)
			inst(transforms,ac,Vector3(.46,.55,.91),"afa99b")
			for j in 6:inst(transforms,ac+Vector3(.235,-.173+j*.067,0),Vector3(.035,.026,.68),"505958")
			inst(transforms,ac+Vector3(.09,-.32,0),Vector3(.38,.069,1.03),"594f48")

func inst(base:Transform3D,at:Vector3,size_:Vector3,c:String,cyl:=false):
	var group:=str(Vector2i(floori(base.origin.x/62),floori(base.origin.z/62)))+c+str(cyl)
	if not batches.has(group):batches[group]=[c,cyl,[]]
	batches[group][2].append(base*Transform3D(Basis.from_scale(size_),at))

func balcony_green(t:Transform3D,at:Vector3,size_:float,angle:float):
	var cell:=Vector2i(floori(t.origin.x/42),floori(t.origin.z/42))
	if not planters.has(cell):planters[cell]=[]
	planters[cell].append(t*Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*size_),at))

func terraces(t:Transform3D,w:float,h:float,id:int):
	var stucco:String=["c1b6a2","948575","958778","ccbead"][id%4]
	var iron:="374049"
	var screen:String=["496864","954e38","405361","986e3c"][id%4]
	var shop:=w<5.8
	var flat:=h>9.
	if not flat and not shop and h<6.:return
	if shop:
		# Canvas shade projects over the closed shutter with brackets on each side.
		var roll:=t*Transform3D(Basis(Vector3.RIGHT,.34),Vector3(0,3.265,3.51))
		for i in 14:
			var col:String=screen if i%2==0 else "ccbead"
			inst(roll,Vector3(-2.145+i*.33,0,0),Vector3(.331,.042,1.647),col)
			inst(t,Vector3(-2.145+i*.33,2.89,4.28),Vector3(.331,.211,.037),col)
		for side in [-1.,1.]:
			inst(t,Vector3(2.15*side,2.98,3.54),Vector3(.058,.05,1.56),iron)
			balcony_green(t,Vector3(side*1.84,3.58,2.78),.8,side*id)
		return
	# A continuous balcony meets the raised entrance. Drip edge, brackets, rails and pots.
	var levels:=3 if flat else 1
	for i in levels:
		var y:float=(3.42+i*2.59) if flat else 3.16
		var half:=3.65 if flat else w*.374
		var depth:=.94 if flat else .81
		if i==0 or id%2==1:
			inst(t,Vector3(0,y-.091,4.04),Vector3(half*2,.182,depth),stucco)
			inst(t,Vector3(0,y-.097,4.04+depth*.503),Vector3(half*2,.067,.03),iron)
			var outer:=4.04+depth*.44
			for level in [.12,.47,.81]:
				inst(t,Vector3(0,y+level,outer),Vector3(2*half,.038,.038),iron)
			for k in 9:
				var x:=half*(float(k)/4.-1.)
				inst(t,Vector3(x,y+.415,outer),Vector3(.042,.83,.045),iron)
				if k%4==0:inst(t,Vector3(x*.96,y-.235,4.01),Vector3(.106,.118,.77),iron)
			for side in [-1.,1.]:
				inst(t,Vector3(side*half,y+.81,4.04),Vector3(.042,.04,depth),iron)
				if (id+i)%4!=0:
					balcony_green(t,Vector3((half-.31)*side,y,4.16),.94+.17*((i+id)%3),id*.932)
					balcony_green(t,Vector3((half-.89)*side,y,4.16),.67,id*.273)
		if (id+i)%3!=0:
			var ledge:=y+(1.99 if flat else 2.20)
			var span:=1.51 if flat else .98
			for sign_ in [-1.,1.]:
				var x:float=sign_*(2.17 if flat else w*.226)
				var anchor:=t*Transform3D(Basis(Vector3.RIGHT,.21),Vector3(x,ledge,3.98))
				inst(anchor,Vector3.ZERO,Vector3(span*2,.072,.84),screen)
				inst(anchor,Vector3(0,-.045,.42),Vector3(span*2,.135,.025),screen)
				for k in [-1.,1.]:
					inst(t,Vector3(x+span*k*.91,ledge-.143,3.91),Vector3(.036,.045,.62),iron)
	if not flat:
		var doorx:=-w*.19
		for j in 3:inst(t,Vector3(doorx,.073+.142*j,4.17-.23*j),Vector3(1.47,.142,.45),stucco)
		if id%2==1:
			inst(t,Vector3(doorx,2.58,4.03),Vector3(1.971,.12,.913),stucco)
			for side in [-1.,1.]:inst(t,Vector3(doorx+.869*side,1.29,4.32),Vector3(.13,2.58,.13),stucco)
		balcony_green(t,Vector3(doorx+1.15,.015,4.01),1.28,float(id))
		balcony_green(t,Vector3(doorx-.98,.015,4.02),1.02,-float(id))
	if id%2==0:
		inst(t,Vector3(0,h+.18,3.53),Vector3(w*.99,.36,.14),stucco)
		inst(t,Vector3(0,h+.37,3.53),Vector3(w,.065,.21),iron)

func batch():
	for rows in planters.values():
		var pots:=MultiMesh.new()
		pots.transform_format=MultiMesh.TRANSFORM_3D
		pots.mesh=preload("res://kere/light/potted_plant_02.res")
		pots.instance_count=rows.size()
		for i in rows.size():pots.set_instance_transform(i,rows[i])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=pots
		node.visibility_range_end=37
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	planters.clear()
	for rec in batches.values():
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		if rec[1]:
			var tube:=CylinderMesh.new()
			tube.top_radius=.5
			tube.bottom_radius=.5
			tube.height=1.
			tube.radial_segments=14
			m.mesh=tube
		else:m.mesh=BoxMesh.new()
		m.instance_count=rec[2].size()
		for i in m.instance_count:m.set_instance_transform(i,rec[2][i])
		var group:=MultiMeshInstance3D.new()
		group.material_override=material(rec[0])
		group.multimesh=m
		group.visibility_range_end=72
		add_child(group)
	batches.clear()

func material(hex:String)->StandardMaterial3D:
	if paint.has(hex):return paint[hex]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(hex)
	m.normal_enabled=true
	m.normal_texture=MICRO
	m.normal_scale=.22
	m.uv1_triplanar=true
	m.uv1_scale=Vector3.ONE*1.3
	m.roughness=.64
	if hex in ["babcb7","455459","55666b","374049","65727a","949b94"]:
		m.metallic=.68
		m.roughness=.35
	paint[hex]=m
	return m
func piece(parent,at:Vector3,dims:Vector3,hex:String)->MeshInstance3D:
	var box:=BoxMesh.new()
	box.size=dims
	return put(parent,at,box,hex)
func disc(parent,at:Vector3,r:float,h:float,hex:String)->MeshInstance3D:
	var tube:=CylinderMesh.new()
	tube.top_radius=r
	tube.bottom_radius=r
	tube.height=h
	tube.radial_segments=18
	return put(parent,at,tube,hex)
func put(parent,at:Vector3,mesh:Mesh,hex:String)->MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=material(hex)
	item.position=at
	parent.add_child(item)
	return item
func rail(parent,a:Vector3,b:Vector3,r:float,c:String)->MeshInstance3D:
	var tube:=disc(parent,(a+b)*.5,r,a.distance_to(b),c)
	tube.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return tube
func room():
	var r=d._rescue_room
	avenue.fittings(self,r)
	for i in 3:
		var y:=.238+.275*i
		piece(r,Vector3(2.75,y,-1.484),Vector3(1.46,.253,.048),"6e4a31")
		piece(r,Vector3(2.75,y,-1.447),Vector3(.27,.034,.047),"babcb7")
	for i in 2:
		var x:=2.45+.77*i
		piece(r,Vector3(x,2.32,-3.354),Vector3(.65,.82,.075),"543b29")
		piece(r,Vector3(x,2.32,-3.302),Vector3(.58,.75,.048),"e7d4af")
		piece(r,Vector3(x,2.32,-3.267),Vector3(.44,.61,.017),"33545b" if i==1 else "c67a4f")
		disc(r,Vector3(x+.04,2.39,-3.246),.136,.015,"e8ce89").rotation.x=PI*.5
		for j in 4:
			piece(r,Vector3(x,2.075+.039*j,-3.239),Vector3(.44,.04,.019),"476969" if i==0 else "96644b")
	# Low woven runner in the clear strip beside the bed.
	piece(r,Vector3(-.78,.006,.91),Vector3(1.39,.006,2.59),"8b5043")
	for i in 11:piece(r,Vector3(-.78,.011,-.28+.237*i),Vector3(1.32,.003,.037),"be865f")
	for side in [-1.,1.]:piece(r,Vector3(-.78+side*.59,.013,.91),Vector3(.054,.003,2.49),"d6b592")
	var vase:=Vector3(3.45,1.07,-2.042)
	disc(r,vase+Vector3.UP*.117,.115,.21,"a55835")
	for j in 13:
		var tip:=vase+Vector3(.21*sin(j*2.4),.27+.29*absf(sin(j)),.21*cos(j*2.4))
		rail(r,vase+Vector3.UP*.135,tip,.008,"477242")
		var leaf:=SphereMesh.new()
		leaf.radius=.05
		leaf.height=.187
		var blade:=put(r,tip,leaf,"4e7137" if j%2 else "64914b")
		blade.rotation=Vector3(.66,j*2.4,.68)
		blade.scale.z=.25
	for obj in r.find_children("*","MeshInstance3D",true,false):
		if obj.mesh is BoxMesh and obj.mesh.size.y>3.:
			obj.material_override=masonry(Color("e5ded2"),0)
	for i in 16:
		for j in 14:
			var at:=Vector3(-3.75+i*.5,.001,-3.25+j*.5)
			inst(r.global_transform,at,Vector3(.496,.004,.496),["c0ac94","c7b298","c5b097"][(i*13+j*7)%3])
	# The house is outside the ward at its own elevation. Parent the floor to the same visibility group.
	for arr in batches.values():
		for i in arr[2].size():arr[2][i]=r.global_transform.affine_inverse()*arr[2][i]
	var start:=get_child_count()
	batch()
	for obj in get_children().slice(start):obj.reparent(r,false)
	for sign_ in [-1,1]:
		piece(r,Vector3(3.865*sign_,.078,0),Vector3(.09,.14,6.8),"594533")
		piece(r,Vector3(0,.078,3.36*sign_),Vector3(7.8,.14,.09),"594533")
		for i in 9:
			disc(r,Vector3(sign_*(1.43+.067*i),1.72,-3.16-.034*cos(i*2.5)),.054,1.99,"876344" if i%2==0 else "b7916b")
		piece(r,Vector3(.696*sign_,1.03,3.28),Vector3(.089,2.09,.13),"513722")
		piece(r,Vector3(1.339*sign_,1.9,-3.245),Vector3(.062,1.345,.12),"513722")
		piece(r,Vector3(0,1.9+.661*sign_,-3.245),Vector3(2.72,.071,.12),"513722")
	rail(r,Vector3(-2.12,2.74,-3.15),Vector3(2.12,2.74,-3.15),.021,"455459")
	piece(r,Vector3(0,2.06,3.28),Vector3(1.47,.09,.13),"513722")
	piece(r,Vector3(.47,1.,3.267),Vector3(.22,.052,.11),"babcb7")
	for j in 4:piece(r,Vector3(0,.34+j*.436,3.319),Vector3(1.04,.38,.025),"674831")
	piece(r,Vector3(2.75,1.045,-1.9),Vector3(1.67,.045,.88),"835c3e")
	for i in 3:
		piece(r,Vector3(2.27,1.097+.052*i,-1.92),Vector3(.33,.05,.41),["3c615a","c7ab82","753e31"][i])
	disc(r,Vector3(3.24,1.155,-1.9),.077,.182,"e2cfb6")
	piece(r,Vector3(2.75,1.192,-1.9),Vector3(.175,.01,.223),"629791")
	piece(r,Vector3(-2.8,.86,2.83),Vector3(1.37,1.32,.12),"634c39")
	for j in 5:piece(r,Vector3(-2.8,.89,.74+j*.096),Vector3(1.25,.02,.036),"c4ab97")
	for j in 5:
		var at:=Vector3(-3.78,1.05+.34*j,-1.56)
		piece(r,at,Vector3(.22,.055,2.6),"73513e")
		for i in 9:
			piece(r,at+Vector3(0,.144,-1.14+.1*i),Vector3(.161,.204+.04*sin(i),.084),["9c4532","d8bf9f","385661","466654"][(i+j)%4])
	for y in [3.085,2.64]:disc(r,Vector3(0,y,0),.31,.127,"895f40")
	disc(r,Vector3(0,2.847,0),.018,.49,"374049")
	var shade:=disc(r,Vector3(0,2.57,0),.27,.027,"ffe5b3")
	var lamp:=StandardMaterial3D.new()
	lamp.emission_enabled=true
	lamp.emission=Color("ffdaa0")
	lamp.emission_energy_multiplier=2
	shade.material_override=lamp
	for bulb in r.find_children("*","OmniLight3D",true,false):
		bulb.light_color=Color("ffd39c")
	var rim:=OmniLight3D.new()
	rim.light_color=Color("a9c8ec")
	rim.position=Vector3(0,1.91,-2.88)
	rim.omni_range=5
	rim.light_energy=2.1
	r.add_child(rim)

func shelter():
	var m=d._mooring
	for j in 8:piece(m,Vector3(0,2.783,-1.54+.44*j),Vector3(6.35,.06,.038),"455459")
	for x in [-2.9,2.9]:
		for z in [-1.3,1.3]:
			rail(m,Vector3(x,1.99,z),Vector3(.78*x,2.63,z),.044,"55666b")
	for i in 3:
		for j in 2:
			var pt:=Vector3(1.55+.39*i,.276+.253*j,1.28)
			piece(m,pt,Vector3(.37,.245,.33),"b58a59")
			piece(m,pt+Vector3(0,0,-.17),Vector3(.06,.24,.01),"e5d7ab")
	for x in [-1.65,1.65]:
		disc(m,Vector3(x,2.54,0),.17,.104,"f3dfb1")
		var bulb:=OmniLight3D.new()
		bulb.position=Vector3(x,2.37,0)
		bulb.light_color=Color("ffdeaa")
		bulb.light_energy=.69
		bulb.omni_range=4.1
		m.add_child(bulb)
	for side in [-1.,1.]:
		for i in [0,4,8]:
			var pt:=Vector3(-38.75+i*.26,(9-i)*1.75/9.,5+.57*side)
			rail(d._scene_root,pt,pt+Vector3.UP*.86,.027,"455459")
		rail(d._scene_root,Vector3(-38.75,2.61,5+.57*side),Vector3(-36.59,1.054,5+.57*side),.032,"e6ac36")


func finish_sedan(parent:Node3D):
	preload("res://kere/light/coachwork.gd").new().build(parent)
	var enamel:=StandardMaterial3D.new()
	enamel.albedo_color=Color("213038")
	enamel.roughness=.29
	enamel.metallic=.59
	var grille:=piece(parent,Vector3(0,.771,2.025),Vector3(.92,.241,.047),"20272d")
	grille.material_override=enamel
	for j in 4:
		piece(parent,Vector3(0,.701+j*.048,2.054),Vector3(.873-j*.043,.013,.024),"949b94")
	var badge:=disc(parent,Vector3(0,.771,2.069),.071,.031,"babcb7")
	badge.rotation.x=PI*.5
	for sign_ in [-1.,1.]:
		var fog:=disc(parent,Vector3(.55*sign_,.42,2.03),.054,.015,"babcb7")
		fog.rotation.x=PI*.5
		piece(parent,Vector3(.72*sign_,.83,2.026),Vector3(.088,.157,.018),"ed9930")
		piece(parent,Vector3(.85*sign_,.732,-1.3),Vector3(.026,.041,.38),"374049")
		piece(parent,Vector3(.887*sign_,.81,.02),Vector3(.027,.044,1.91),"55666b")

func vehicles():
	preload("res://kere/light/coachwork.gd").new().finish_fleet(street)
	var taxi=street.find_child("AmbientCompactTaxi",true,false)
	if taxi!=null:finish_sedan(taxi.get_child(0))
	var coatings:={}
	for node in street.find_children("*","MeshInstance3D",true,false):
		if node.mesh==null or node.material_override!=null or node.has_meta("north_architecture"):continue
		for j in node.mesh.get_surface_count():
			var old:=node.get_active_material(j) as StandardMaterial3D
			if old==null:continue
			var label:=old.resource_name.to_lower()
			var car:=false
			for token in ["chassis","bodypaint","rickshaw","taxi","car_","ambulance","truck","auto_","vehicle","windshield","tyre","tire","rubber"]:
				if token in label:car=true
			if not car:continue
			if not coatings.has(old):
				var m:=old.duplicate() as StandardMaterial3D
				if "tire" in label or "rubber" in label or "tyre" in label:
					m.roughness=.86
					m.metallic_specular=.21
				else:
					m.metallic=.27
					m.clearcoat_enabled=true
					m.clearcoat=.57
					m.roughness=.29
				coatings[old]=m
			node.set_surface_override_material(j,coatings[old])
	print("KERE vehicle surfaces ",coatings.size())
	for rec in d._vehicles:
		var body:Node3D=rec.body
		if rec.kind=="Compact car":
			finish_sedan(body)
			for side in [-1.,1.]:
				for z in [-.59,.34]:piece(body,Vector3(.89*side,1.13,z),Vector3(.052,.034,.208),"babcb7")
				piece(body,Vector3(.90*side,.53,0),Vector3(.06,.073,1.86),"374049")
		for pivot in rec.wheels:
			var x:float=body.to_local(pivot.global_position).x
			if absf(x)<.12:continue
			var radius:=.09 if rec.kind=="Auto-rickshaw" else .14
			var rim:=disc(pivot,Vector3(signf(x)*radius*.73,0,0),radius,.035,"65727a")
			rim.rotation.z=PI*.5
			for i in 5:
				var pt:=Vector3(cos(i*TAU/5)*radius*.64,-signf(x)*.02,sin(i*TAU/5)*radius*.64)
				disc(rim,pt,.014,.019,"babcb7")

func cloud(parent,at:Vector3,col:Color,amount:int,r:float)->GPUParticles3D:
	var fx:=GPUParticles3D.new()
	fx.position=at
	fx.emitting=false
	fx.amount=amount
	fx.lifetime=.66
	fx.visibility_aabb=AABB(Vector3(-8,-3,-8),Vector3(16,9,16))
	var pm:=ParticleProcessMaterial.new()
	pm.direction=Vector3(0,1,-.3)
	pm.spread=63.
	pm.initial_velocity_min=1.1
	pm.initial_velocity_max=3.25
	pm.gravity=Vector3(0,-8,0)
	pm.scale_min=.25
	pm.scale_max=1.25
	fx.process_material=pm
	var mesh:=SphereMesh.new()
	mesh.radial_segments=6
	mesh.rings=3
	mesh.radius=r
	mesh.height=r*1.5
	var m:=StandardMaterial3D.new()
	m.albedo_color=col
	mesh.material=m
	fx.draw_pass_1=mesh
	fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fx)
	return fx

func boat(hull):
	for sign_ in [-1.,1.]:
		rail(hull,Vector3(.185*sign_,.21,-.635),Vector3(.178*sign_,.756,-.657),.021,"55666b")
		rail(hull,Vector3(.178*sign_,.756,-.657),Vector3(.092*sign_,.756,-.735),.026,"374049")
		for z in [-1.18,-.25,.66,1.22]:
			rail(hull,Vector3(.624*sign_,.414,z),Vector3(.946*sign_,.422,z),.013,"374049")
		for j in 6:piece(hull,Vector3(.235*sign_,.35+j*.042,-2.04),Vector3(.021,.014,.318),"65727a")
	disc(hull,Vector3(0,.765,-.63),.062,.041,"babcb7")
	piece(hull,Vector3(0,.196,-2.14),Vector3(.11,.73,.16),"374049")
	if hull==d._rescue_boat:
		spray=cloud(hull,Vector3(0,.06,-2.29),Color("d2e0e3"),130,.041)

func machines():
	var body:Node3D=d._dozer
	for sign_ in [-1.,1.]:
		var from:=Vector3(sign_*.95,1.38,.82)
		var barrel:=disc(body,from,.09,.83,"dd9220")
		var piston:=disc(body,from,.049,.7,"babcb7")
		knobs.append([barrel,piston,from])
		for n in 6:
			var wheel:=disc(body,Vector3(sign_*1.578,.48,-1.42+n*.56),.14,.051,"db9118")
			wheel.rotation.z=PI*.5
			for m in 6:disc(wheel,Vector3(.095*cos(m*PI/3),-.031*sign_,.095*sin(m*PI/3)),.021,.022,"455459")
			wheel.add_to_group("drive_hubs")
		for n in 3:piece(body,Vector3(sign_*.884,1.05+n*.21,-.68),Vector3(.124,.062,.68),"55666b")
		rail(body,Vector3(sign_*.29,1.65,-.33),Vector3(sign_*.19,1.96,-.35),.025,"374049")
		disc(body,Vector3(sign_*.19,1.97,-.35),.051,.125,"374049")
		for j in 12:piece(body,Vector3(.784*sign_,1.49,.36+j*.095),Vector3(.036,.348,.048),"374049")
		for j in 2:piece(body,Vector3(.64*sign_,2.82,-.45+j*.45),Vector3(.235,.055,.28),"455459")
		piece(d._blade,Vector3(1.422*sign_,.03,.17),Vector3(.05,.84,.35),"d49629")
	for j in 15:piece(d._blade,Vector3(-1.308+.185*j,-.45,.187),Vector3(.15,.124,.177),"65727a")
	chips=cloud(d._blade,Vector3(0,.11,.37),Color("7c4c2a"),122,.098)
	chips.process_material.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	chips.process_material.emission_box_extents=Vector3(1.17,.04,.12)
	rake_sfx=d._machine_audio(body,Vector3(0,1,1.2),125.)
	rake_sfx.volume_db=-27

func aircraft():
	var h=d._rescue_heli
	for sign_ in [-1.,1.]:
		rail(h,Vector3(.34*sign_,.72,.23),Vector3(.34*sign_,.72,1.75),.29,"455459")
		rail(h,Vector3(.34*sign_,.72,1.74),Vector3(.34*sign_,.72,1.78),.236,"191f23")
		rail(h,Vector3(.91*sign_,.34,-1.24),Vector3(.46*sign_,.89,-1.21),.042,"babcb7")
		piece(h,Vector3(.7*sign_,.4,4.4),Vector3(1.3,.074,.42),"374049")
		for z in [-2.1,1.8,2.65]:
			var hub=disc(d._rescue_truck,Vector3(1.43*sign_,.48,z),.27,.079,"65727a")
			hub.rotation.z=PI*.5
			for j in 6:disc(hub,Vector3(.18*cos(j*PI/3),-.058*sign_,.18*sin(j*PI/3)),.025,.039,"babcb7")
			hub.add_to_group("truck_hubs")
		for z in [-1.5,-2.67]:
			piece(d._rescue_truck,Vector3(1.28*sign_,1.36,z),Vector3(.055,.11,.34),"374049")
		piece(d._rescue_truck,Vector3(1.27*sign_,1.53,-2.1),Vector3(.041,.07,1.78),"e5ae42")
	disc(h,Vector3(0,1.06,0),.18,.38,"65727a")
	rail(h,Vector3(0,-.55,-2.19),Vector3(0,.61,-2.14),.053,"455459")
	wash=cloud(self,Vector3.ZERO,Color("b4c0c2"),245,.041)
	wash.process_material.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_RING
	wash.process_material.emission_ring_axis=Vector3.UP
	wash.process_material.emission_ring_radius=3.5
	wash.process_material.emission_ring_inner_radius=2.35
	wash.process_material.emission_ring_height=.03
	wash.process_material.spread=88.

func intake(a:Vector3,b:Vector3):
	var mid:=a.lerp(b,.45)
	var valve:=Node3D.new()
	d._scene_root.add_child(valve)
	valve.position=mid+Vector3(.32,.57,0)
	rail(d._scene_root,mid+Vector3(.32,0,0),valve.position,.034,"babcb7")
	var rim:=TorusMesh.new()
	rim.inner_radius=.176
	rim.outer_radius=.221
	rim.rings=18
	rim.ring_segments=6
	put(valve,Vector3.ZERO,rim,"ab4126")
	for j in 3:piece(valve,Vector3.ZERO,Vector3(.38,.023,.023),"ab4126").rotation.y=j*PI/3
	plant_wheels.append([valve,d._flow_meshes.back()])
	for end in [.12,.88]:
		for i in 8:
			var at:=a.lerp(b,end)+Vector3.UP.rotated((b-a).normalized(),i*PI/4)*.375
			rail(d._scene_root,at-(b-a).normalized()*.077,at+(b-a).normalized()*.077,.022,"babcb7")

func tank(at:Vector3):
	for x in [-4.,4.]:
		for z in [-3.85,-1.93,0,1.93,3.85]:
			disc(d._scene_root,at+Vector3(x,2.23,z),.031,1.02,"55666b")
		for y in [2.22,2.73]:
			rail(d._scene_root,at+Vector3(x,y,-3.86),at+Vector3(x,y,3.86),.034,"dda334")
	for j in range(10):
		piece(d._scene_root,at+Vector3(-4.213,.27+j*.14,-2.7),Vector3(.13,.045,.53),"65727a")
	if level_led==null:
		# A staff gauge fixed to the west basin wall, graduated across the chosen depth.
		var length:float=d.plan_depth
		var pt:=Vector3(2.18,-length*.5,47.)
		piece(d._park_root,pt,Vector3(.14,length,.45),"273d43")
		for j in 11:
			piece(d._park_root,Vector3(2.26,-length*(1.-j*.1),47),Vector3(.03,.024,.39 if j%5==0 else .20),"eef1d7")
		level_led=piece(d._park_root,Vector3(2.30,-length,47),Vector3(.07,.084,.54),"f1a326")
		piece(d._park_root,Vector3(2.0,.13,47),Vector3(.57,.26,.58),"505c5a")
		var post:Node3D=d._box(d._park_root,Vector3(2.,.68,47),Vector3(.115,1.36,.12),Color("354c4c"),true)
		piece(post,Vector3(0,.57,0),Vector3(.12,.53,1.88),"183e3d")
		for side in [-1,1]:
			var signboard:Label3D=d._rescue_label(post,"DETENTION LEVEL",Vector3(.07*side,.57,0),.0038)
			signboard.rotation.y=side*PI*.5
			signboard.billboard=BaseMaterial3D.BILLBOARD_DISABLED
			signboard.name="Level"+str(side)

func _process(delta:float):
	if not is_instance_valid(d):return
	var rain:float=street.rain_intensity
	var depth:float=d.village_m3/d.AREA
	var flood:=smoothstep(.025,.65,depth)
	var desired:=maxf(rain,.89*flood)
	wet=move_toward(wet,desired,delta*(.53 if desired>wet else .016))
	var mud:=maxf(flood,.78 if d.stage in ["rescue_recovery","post_cleanup"] else 0.)
	silt=move_toward(silt,mud,delta*(.29 if mud>silt else .009))
	street.set_meta("street_silt",silt)
	var factor:=1.-exp(-2.2*delta)
	gust=lerpf(gust,maxf(.29*flood,rain),factor)
	leaves.set_shader_parameter("wind",gust)
	if leaf_mat:leaf_mat.set_shader_parameter("gust",gust)
	if is_instance_valid(wash):
		var heli:Vector3=d._rescue_heli.position
		leaves.set_shader_parameter("wash",heli)
		wash.position=Vector3(heli.x,.11,heli.z)
		wash.emitting=heli.y<12 and d.stage=="rescue_recovery" and details>0
		var dx:float=d._rescue_truck.position.x-float(d._rescue_truck.get_meta("previous_x",d._rescue_truck.position.x))
		d._rescue_truck.set_meta("previous_x",d._rescue_truck.position.x)
		if absf(dx)>.001:
			for item in get_tree().get_nodes_in_group("truck_hubs"):item.rotate_y(dx/.48)
	if is_instance_valid(spray):
		spray.emitting=d.stage=="boat_rescue" and absf(d._rescue_speed)>.8 and details>0
		spray.amount_ratio=clampf(absf(d._rescue_speed)/6.,0,1)
	if is_instance_valid(chips):
		chips.emitting=d._dig_left>0 and details>0
		if not d._test_mode:
			if d._dig_left>0:
				if not rake_sfx.playing:rake_sfx.play()
				rake_sfx.pitch_scale=1.+.31*sin(d._dig_left*1.73)
			elif rake_sfx.playing:rake_sfx.stop()
		for row in knobs:
			var from:Vector3=row[2]
			var to:=Vector3(signf(from.x)*1.18,d._blade.position.y+.22,2.03)
			var v:=to-from
			for part in [row[0],row[1]]:
				part.quaternion=Quaternion(Vector3.UP,v.normalized())
			row[0].position=from+v.normalized()*.415
			row[1].position=to-v.normalized()*.35
		if d._driving and d._active.get("kind","")=="Bulldozer":
			for hub in get_tree().get_nodes_in_group("drive_hubs"):hub.rotate_y(-delta*d._drive_speed/.36)
	for row in plant_wheels:
		if is_instance_valid(row[1]) and is_instance_valid(row[0]):
			row[0].rotation.y=lerp_angle(row[0].rotation.y,2.65 if row[1].visible else 0.,delta*4.)
	if is_instance_valid(level_led):
		level_led.position.y=-d.plan_depth+clampf(d.basin_m3/d.BASIN_AREA,0,d.plan_depth)
	update-=delta
	if update<=0.:
		update=.083
		for m in surfaces.values():
			m.set_shader_parameter("wet",wet)
			m.set_shader_parameter("silt",silt)
		if d.stage in ["rescue_house","rescue_arrival","boat_rescue","landing"]:
			street.chapter_visual_light(.52+.21*gust)
		if d.stage in ["ending","explore"]:
			var won:bool=d.saved_outcome=="A Resilient City"
			street._sun.light_color=Color("ffdbab") if won else Color("d2dbdf")
			street.env.fog_light_color=Color("c2b597") if won else Color("93a0a6")
		for i in floaters.size():
			var chip:MeshInstance3D=floaters[i]
			chip.visible=details>0 and depth>.04
			if chip.visible:
				var xp:=fposmod(i*17.3-d._chapter_time*.16,105.)-52.
				var pt:=Vector3(xp,0,3.13*sin(i*2.17)+.4*sin(d._chapter_time*.34+i))
				var h:float=street.chapter_surface_at(pt)
				chip.visible=h>.044
				chip.position=pt+Vector3.UP*(h+.016+.007*sin(d._chapter_time*2+i))
				chip.rotation.y=i+.39*sin(i+d._chapter_time)

