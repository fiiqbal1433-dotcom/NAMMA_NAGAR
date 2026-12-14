extends Skeleton3D
# Kere cast. Read the original limb controllers after AI and player movement.
var host: Node3D
var model: Node3D
var cabin_head:Node3D
var pose
var street
var role: String
var joints := {}
var clock := 0.0
var lag := 0.0
var sit := 0.0
var lean := 0.0
var shock := 0.0
var gaze := 0.0
var face := 0.0
var feet := [0.0,0.0]
var last_speed := 0.0
var mesh_node: MeshInstance3D
var speaking := false
var detail := 2
var seated := false
var blink := 0.0
var talking := 0.0
var aim := Vector3.INF
var lifting := false
var outerwear:ShaderMaterial
var sway:=0.
var swing_rate:=0.

func bind(m:Node3D,driver,part:String) -> void:
	model=m
	pose=driver
	host=model.get_parent()
	street=host
	while street!=null and not street.has_method("chapter_surface_at"):
		street=street.get_parent()
	role=part
	process_priority=6
	name="KereRig"
	model.add_child(self)
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://kere/joints.json"))
	var skin:=Skin.new()
	for key in data:
		joints[key]=int(data[key][0])
	var keys:=data.keys()
	keys.sort_custom(func(a,b):return joints[a]<joints[b])
	for key in keys:
		var rec:Array=data[key]
		var at:=Vector3(rec[1][0],rec[1][1],rec[1][2])
		var offset:=at
		var i:=add_bone(key)
		if rec[2]!=null:
			set_bone_parent(i,joints[rec[2]])
			var pt:Array=data[rec[2]][1]
			offset-=Vector3(pt[0],pt[1],pt[2])
		set_bone_rest(i,Transform3D(Basis.IDENTITY,offset))
		skin.add_bind(i,Transform3D(Basis.IDENTITY,-at))
	reset_bone_poses()
	for node in model.find_children("*","MeshInstance3D",true,false):
		node.hide()
	mesh_node=MeshInstance3D.new()
	mesh_node.name="Resident"
	add_child(mesh_node)
	mesh_node.mesh=load("res://kere/"+part+".res")
	mesh_node.skeleton=NodePath("..")
	mesh_node.skin=skin
	mesh_node.custom_aabb=AABB(Vector3(-.65,-.20,-.8),Vector3(1.30,2.3,1.90))
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.74
	mat.metallic_specular=.28
	mat.detail_enabled=true
	mat.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_albedo=preload("res://street_art/canvas.png")
	mat.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	mat.uv2_triplanar=true
	mat.uv2_scale=Vector3.ONE*3.0
	mesh_node.set_surface_override_material(0,mat)
	if role in ["officer","crew"]:
		outerwear=preload("res://frontage/tailor.gd").new().fit(self)
	clock=float(get_instance_id()%137)*.047
	add_to_group("kere_cast")
	if street!=null: detail=int(street.get_meta("cast_detail",2))

func turn(key:String,x:float,y:=0.0,z:=0.0) -> void:
	set_bone_pose_rotation(joints[key],Quaternion.from_euler(Vector3(x,y,z)))

func offset(key:String,d:Vector3) -> void:
	var i:int=joints[key]
	set_bone_pose_position(i,get_bone_rest(i).origin+d)

func _process(dt:float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(street):return
	var cam:=get_viewport().get_camera_3d()
	if cam==null:return
	var dist:=cam.global_position.distance_squared_to(global_position)
	lag+=dt
	if dist>pow(10+detail*8,2) and lag<(.16 if dist>1600 else .067):return
	dt=minf(lag,.22)
	lag=0
	clock+=dt
	var d=street.day
	var a:=1.0-exp(-15.0*dt)
	var run:float=pose._run
	var swing:float=pose._motion*sin(pose._phase*TAU)
	var active:=role=="officer" and host.is_physics_processing()
	var job:bool=active and host.busy
	var crouch:float=d.collection if job else 0.0
	var speed:float=Vector2(host.velocity.x,host.velocity.z).length() if active else pose._motion
	var decel:=clampf((last_speed-speed)/maxf(dt,.001)*.005,-.08,.10)
	last_speed=speed
	if outerwear:
		var impulse:=clampf(7.*decel+1.4*shock+.18*swing,-.78,1.)
		var step:=minf(dt,.042)
		swing_rate+=((impulse-sway)*176.-swing_rate*14.)*step
		sway=clampf(sway+swing_rate*step,-1.,1.)
		outerwear.set_shader_parameter("motion",sway)
	sit=lerpf(sit,1.0 if seated else 0.0,a)
	lean=lerpf(lean,(-decel+.37+.39*crouch if job else decel+.045*run)+shock*.25,a)
	shock=move_toward(shock,0,dt*4.5)
	turn("chest",lean+.012*sin(clock*1.7),swing*.10,-.038*swing)
	turn("hips",0,-.062*swing,.026*swing)
	offset("hips",Vector3(.014*swing,-.064*shock-.026*absf(swing)-.26*crouch,-.075*crouch))
	var look:=0.0
	if aim.is_finite() and (aim-global_position).length_squared()>.04:
		var v:=to_local(aim)
		look=clampf(atan2(v.x,v.z),-.62,.62)
	elif active:
		look=clampf(angle_difference(model.rotation.y,host.pivot.rotation.y+PI),-.33,.33)*.54
	if is_instance_valid(cabin_head):look=cabin_head.rotation.y
	gaze=lerpf(gaze,look,1.0-exp(-7.0*dt))
	turn("neck",.013*sin(clock*2.9)-lean*.45,gaze*.35)
	turn("head",.03*sin(clock*1.1)-face*.08,gaze*.65+.044*sin(clock*1.33),.028*sin(clock*1.24))
	turn("hair",sin(clock*3.4)*(.024+.064*street.rain_intensity)+lean*.42,0,.06*swing)
	for i in 2:
		var k:String=["L","R"][i]
		var side:=float(i*2-1)
		var l:float=pose._limbs[i+2].rotation.x
		var knee:float=pose._angles[i+2]
		var correction:=0.0
		if active and host.is_on_floor() and not job and speed<4.0 and dist<160:
			var pt:=model.to_global(Vector3(side*.111,0,clampf(-l*.65,-.28,.28)))
			var q:=PhysicsRayQueryParameters3D.create(pt+Vector3.UP*.34,pt-Vector3.UP*.20,1,[host.get_rid()])
			var hit:=get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():correction=clampf(hit.position.y-global_position.y,0,.24)
		feet[i]=lerpf(feet[i],correction,a)
		var bend:=acos(clampf(1.0-feet[i]/.78,0.0,1.0))+.31*shock+.78*crouch
		turn("leg"+k,l-bend)
		turn("knee"+k,knee+2*bend)
		turn("ankle"+k,clampf(-l-knee-bend,-.52,.58)*(.75+.25*sit))
		var arm:float=pose._limbs[i].rotation.x
		var elbow:float=pose._angles[i]
		var driving_cab:=is_instance_valid(cabin_head) and lifting
		var grip:bool=seated and ((role in ["crew","officer"] and not host in d._workmates) or driving_cab)
		if crouch>.04:
			arm = -.36-.29*crouch
			elbow = -.18-.4*crouch
		elif grip or lifting:
			# Bounded two-link reach to the shared console or parcel plane.
			var dz:=.504 if driving_cab else (.415 if grip else .345)
			var drop:=.116 if driving_cab else (.24 if grip else .32)
			elbow=-acos(clampf((dz*dz+drop*drop-.286*.286-.259*.259)/(.572*.259),-1.0,1.0))
			arm=-atan2(dz,drop)-atan2(.259*sin(elbow),.286+.259*cos(elbow))
		elif seated:
			arm=-.29
			elbow=-.78
		turn("arm"+k,arm,side*.08,-side*.19 if grip or lifting else side*(.058+.041*run))
		turn("elbow"+k,elbow)
		turn("hand"+k,-.17 if driving_cab else -.12*run,-side*(.58 if grip else .12))
		turn("fingers"+k,-.72 if grip or lifting else -.18-.12*run)
	var unsafe:bool=d.stage in ["first_storm","rescue_house","rescue_arrival","boat_rescue","landing","second_storm"]
	var warm:bool=d.stage=="intro" or (d.stage in ["ending","explore"] and d.saved_outcome=="A Resilient City")
	var relieved:bool=d.stage=="rescue_recovery" or (d.stage=="boat_rescue" and seated and role!="crew")
	face=lerpf(face,.54 if relieved else (-1.0 if unsafe else (.93 if warm else -.30)),a)
	if dist>pow(6+detail*6,2):return
	blink=smoothstep(.0,.084,absf(fposmod(clock+1.7,3.8)-1.9))
	set_bone_pose_scale(joints.eyes,Vector3(1,maxf(.045,blink*(1.0-face*.12)),1))
	offset("iris",Vector3(clampf(.004*gaze+.001*sin(clock*2.2),-.003,.003),0,0))
	var mouth_level := 0.0
	if speaking and street != null and street.day != null and street.day.get("speech") != null:
		mouth_level = street.day.speech.level
	talking=lerpf(talking,mouth_level,1.0-exp(-28.*dt))
	offset("mouth",Vector3(0,-talking*.009,0))
	for k in ["L","R"]:
		var side:=1.0 if k=="R" else -1.0
		turn("brow"+k,0,0,face*side*.23)
		offset("brow"+k,Vector3(0,-face*.003+talking*.002,0))
		turn("lip"+k,0,0,side*face*.17)
		offset("lip"+k,Vector3(0,face*.0035,0))

