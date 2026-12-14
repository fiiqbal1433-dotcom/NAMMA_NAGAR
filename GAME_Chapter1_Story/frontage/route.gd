extends "res://scripts/chapter_navigation.gd"
var paths:=preload("res://frontage/network.gd").new()
var ink
var focus:Dictionary={}
var route:=PackedVector2Array()
var remaining:=0.
var last_pos:=Vector2.INF
var previous:=""
var timer:=0.
var playtime:=0.
var objectives:=false
var gate:=-1
var marked:=Vector2.INF
var aisles:=ImmediateMesh.new()
var ribbon:=MeshInstance3D.new()
var arrow:=StandardMaterial3D.new()
var buttons:Dictionary={}
var icon_scale:=1.
var width:=1672.
var height:=941.
var zoom:=2.6
var turn:="walk"
var buildings:Array[Vector2]=[]
var camera_yaw:=0.
var refresh:=0.
var waypoints:=[
	["Hospital",Vector2(88,-22)],["School",Vector2(88,-27)],["Relief shelter",Vector2(-42,0)],
	["Market drain",Vector2(-12,-4.4)],["Central drain",Vector2(4,4.4)],["East drain",Vector2(21,-4.4)],
	["Construction site",Vector2(67,35.6)],["Treatment",Vector2(76,43)],["Detention basin",Vector2(-4.5,63)]]
func setup(s:Node3D,c:Node)->void:
	super.setup(s,c)
	ink=preload("res://frontage/ink.gd").new(self)
	arrow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow.vertex_color_use_as_albedo=true
	arrow.cull_mode=BaseMaterial3D.CULL_DISABLED
	arrow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon.name="Road guidance"
	ribbon.mesh=aisles
	ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(ribbon)
	paths.build("walk")
	for mesh in s.find_children("*","MeshInstance3D",true,false):
		if mesh.has_meta("north_architecture"):
			var at:Vector3=mesh.global_position
			buildings.append(Vector2(at.x,at.z))
func toggle_map()->void:
	if objectives and opened:
		objectives=false
	else:
		objectives=false
		super.toggle_map()
	queue_redraw()
func toggle_tasks():
	if opened and objectives:
		close_map()
		return
	if not opened:super.toggle_map()
	objectives=opened
	queue_redraw()
func close_map()->void:
	objectives=false
	super.close_map()
func _player_pos()->Vector2:
	if chapter._driving and not chapter._active.is_empty():
		var body:Vector3=chapter._active.body.global_position
		return Vector2(body.x,body.z)
	return super._player_pos()
func _targets()->Array[Dictionary]:
	var result:=super._targets()
	if chapter.stage=="rescue_house":
		result.clear()
		result.append({"id":"call","label":"Emergency telephone","p":Vector2(8.35,128.1)})
	if chapter.stage=="boat_rescue" and chapter.moored:
		result.clear()
	return result
func _route(a:Vector2,b:Vector2)->PackedVector2Array:
	paths.begin(street,chapter)
	return paths.plan(a,b,1.6)
func reroute(list:Array[Dictionary]):
	var start:=_player_pos()
	paths.begin(street,chapter)
	turn=paths.mode
	var reach:=2.55 if turn=="boat" else (5.6 if turn=="drive" else 1.1)
	if turn=="drive" and chapter._active.kind=="Bulldozer":reach=1.8
	if custom!=Vector2.INF:
		list=[{"id":"custom","label":"Waypoint","p":custom}]
		if start.distance_to(custom)<maxf(1.75,reach):
			custom=Vector2.INF
			list=_targets()
	if selected!="" and not list.any(func(item):return item.id==selected):selected=""
	list.sort_custom(func(a,b):return start.distance_squared_to(a.p)<start.distance_squared_to(b.p))
	var best:=INF
	focus={}
	gate=-1
	route.clear()
	for item in list:
		if selected!="" and item.id!=selected:continue
		if start.distance_to(item.p)>best+reach:break
		var candidate:=paths.plan(start,item.p,reach)
		if candidate.is_empty():continue
		var cost:=paths.dist(candidate)+candidate[-1].distance_to(item.p)
		if cost<best:
			best=cost
			gate=paths.blocked_gate
			focus=item
			route=candidate
	if not list.is_empty() and focus.is_empty():
		for item in list:
			if selected=="" or item.id==selected:
				focus=item
				break
	marked=Vector2.INF if focus.is_empty() else (route[-1] if gate>=0 else focus.p)
	last_pos=start
	remaining=0. if route.is_empty() else paths.dist(route)+route[-1].distance_to(marked)
	timer=0.
	render_ribbon()
func _process(dt:float)->void:
	if not is_instance_valid(chapter) or chapter.speech==null:return
	var active:bool=is_visible_in_tree() and chapter.stage not in ["ending","planning"] and chapter._cut.is_empty() and not chapter._map.visible
	ribbon.visible=active and not opened and chapter.speech.enabled
	if not active:return
	if last_stage!=chapter.stage:
		selected=""
		custom=Vector2.INF
		previous=""
		last_stage=chapter.stage
	if not opened:playtime+=dt
	timer+=dt
	refresh+=dt
	elapsed+=dt
	if elapsed>.052 or previous=="":
		elapsed=0.
		var list:=_targets()
		var state:=str([chapter.stage,chapter._driving,chapter._site_gate_open,chapter._rear_site_gate_open,list.size(),selected,custom,chapter.speech.enabled])
		if state!=previous or timer>.93 or (timer>.18 and last_pos.distance_to(_player_pos())>.67):
			previous=state
			reroute(list)
		var desired:=1.32 if turn=="boat" or turn=="drive" else clampf(85./maxf(remaining,1.),1.35,2.22)
		if chapter.stage=="rescue_house":desired=19.
		zoom=lerpf(zoom,desired,.21)
	if refresh>=.025:
		refresh=0.
		queue_redraw()
func render_ribbon():
	aisles.clear_surfaces()
	if route.size()<2 or remaining<3. or not chapter.speech.enabled:return
	var total:=paths.dist(route)
	var at:=0.
	var count:=0
	var step:=2.4 if turn!="walk" else 1.94
	var mark:=fmod(total,step)+.72
	var ray:=PhysicsRayQueryParameters3D.new()
	ray.collision_mask=1
	var gain:=1.24 if turn!="walk" else 1.
	for i in range(1,route.size()):
		var a:=route[i-1]
		var b:=route[i]
		var length:=a.distance_to(b)
		var dir:=a.direction_to(b)
		while mark<at+length and mark<34. and mark<total-.55:
			var q:=a+dir*(mark-at)
			if turn=="walk" and absf(q.y)<.12 and absf(dir.x)>.99:
				var shift:=Vector2(0.,-1.04*dir.x)*smoothstep(1.,3.,total-mark)
				if paths.clear(q+shift-dir*.55,q+shift+dir*.55):q+=shift
			var h:=32. if chapter.stage=="rescue_house" else 0.
			var v:=Vector3(q.x,h,q.y)
			ray.from=v+Vector3.UP*.78
			ray.to=v+Vector3.DOWN*.45
			var hit:=street.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():v.y=hit.position.y
			v.y=maxf(v.y,street.chapter_surface_at(v))+.046
			var f:=Vector3(dir.x,0.,dir.y)*gain
			var right:=f.cross(Vector3.UP)
			if count==0:aisles.surface_begin(Mesh.PRIMITIVE_TRIANGLES,arrow)
			count+=1
			var alpha:float=(1.-smoothstep(15.,34.,mark))*smoothstep(1.,3.,total-mark)*smoothstep(1.,3.,mark)
			for side in [-1.,1.]:
				for p in [Vector2(0,.21),Vector2(.46,-.02),Vector2(.46,-.21),Vector2(0,.21),Vector2(.46,-.21),Vector2(0,.02)]:
					aisles.surface_set_color(Color(.007,.54,1.,alpha*.97))
					aisles.surface_add_vertex(v+f*p.y+right*p.x*float(side))
			mark+=step
		at+=length
	if count>0:aisles.surface_end()
func compass(center:Vector2,unit:float,wide:bool):
	var r:=110.
	var origin:=_player_pos()
	if wide:origin=Vector2.ZERO
	if not wide:
		var view:=get_viewport().get_camera_3d()
		if view:camera_yaw=view.global_rotation.y
		draw_set_transform((center-center.rotated(camera_yaw))*icon_scale,camera_yaw,Vector2.ONE*icon_scale)
		draw_circle(center,r+4,Color(0,0,0,.6),true,-1,true)
		draw_circle(center,r,Color(.039,.065,.078,.93),true,-1,true)
	if chapter.stage=="rescue_house" and not wide:
		for pair in [[Vector2(1.6,126.5),Vector2(9.6,126.5)],[Vector2(9.6,126.5),Vector2(9.6,133.5)],[Vector2(9.6,133.5),Vector2(1.6,133.5)],[Vector2(1.6,133.5),Vector2(1.6,126.5)]]:
			traced(center,(pair[0]-origin)*unit,(pair[1]-origin)*unit,Color("807e77"),4.,false)
	else:
		for at in buildings:
			var off:Vector2=(at-origin)*unit
			if wide or off.length()<98.:
				draw_rect(Rect2(center+off-Vector2(3.7,3.2)*unit,Vector2(7.4,6.4)*unit),Color(.15,.18,.19,.84))
		for area in [[Vector2(-62,36),Vector2(53,62),Color("385538")],[Vector2(2,35),Vector2(60,50),Color("254854") if chapter.treatment_ready else Color("504631")]]:
			var box:=Rect2(center+(area[0]-origin)*unit,area[1]*unit)
			if wide:draw_rect(box,area[2])
			else:
				for y in range(-108,110,2):
					var dx:=sqrt(11881.-y*y)
					if center.y+y>=box.position.y and center.y+y<=box.end.y:
						var x1:=maxf(center.x-dx,box.position.x)
						var x2:=minf(center.x+dx,box.end.x)
						if x2>x1:draw_line(Vector2(x1,center.y+y),Vector2(x2,center.y+y),area[2],2.)
		for pair in paths.lane_segments:traced(center,(pair[0]-origin)*unit,(pair[1]-origin)*unit,Color("50585a"),7. if wide else 8.,wide)
		for span in chapter.SITE_PERIMETER:traced(center,(span[0]-origin)*unit,(span[1]-origin)*unit,Color("968769"),1.6,wide)
		for x in [-58.,-32.4,-13.]:traced(center,(Vector2(x,40)-origin)*unit,(Vector2(x,94)-origin)*unit,Color("909984"),1.6,wide)
		for z in [40.,66.,94.]:traced(center,(Vector2(-58,z)-origin)*unit,(Vector2(-13,z)-origin)*unit,Color("909984"),1.6,wide)
	for i in range(1,route.size()):
		traced(center,(route[i-1]-origin)*unit,(route[i]-origin)*unit,ink.GOLD,8.6 if not wide else 5.5,wide)
	if marked!=Vector2.INF:
		var aim:Vector2=(marked-origin)*unit
		if not wide and aim.length()>.2:aim=aim.normalized()*clampf(aim.length(),32.,92.)
		ink.diamond(center+aim,15.)
	var yaw:float=street.player.model.rotation.y
	if turn=="drive" and chapter._driving:yaw=chapter._active.body.rotation.y
	if turn=="boat" and is_instance_valid(chapter._rescue_boat):yaw=chapter._rescue_boat.rotation.y
	var pos:=center+(_player_pos()-origin)*unit
	var fore:=Vector2(sin(yaw),cos(yaw))
	var side:=fore.orthogonal()
	for sz in [1.27,1.]:
		draw_colored_polygon(PackedVector2Array([pos+fore*14*sz,pos+(side*9-fore*10)*sz,pos-fore*5*sz,pos+(-side*9-fore*10)*sz]),Color.BLACK if sz>1. else Color.WHITE)
	if not wide:
		for i in 8:draw_arc(center,93.+2.*i,0,TAU,96,Color(0,0,0,.025*i),2.,true)
		draw_arc(center,110,0,TAU,128,Color(.84,.86,.87,.91),2.3,true)
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*icon_scale)
		var north:=center+Vector2.UP.rotated(camera_yaw)*109
		draw_circle(north,13,Color(.02,.02,.03,.96),true,-1.,true)
		ink.label(north+Vector2(-6,5),"N",14,Color.WHITE,true)
func traced(center:Vector2,a:Vector2,b:Vector2,tint:Color,thick:float,wide:bool):
	if not wide:
		var dir:=a.direction_to(b)
		var near:=a-dir*a.dot(dir)
		var rad:=(109.-thick*.5)**2-near.length_squared()
		if rad<=0.:return
		var extent:=sqrt(rad)
		var first:=maxf(a.dot(dir),-extent)
		var last:=minf(b.dot(dir),extent)
		if first>=last:return
		a=near+dir*first
		b=near+dir*last
	draw_line(center+a,center+b,tint,thick,true)
	if tint==ink.GOLD:
		draw_circle(center+a,thick*.5,tint,true,-1,true)
		draw_circle(center+b,thick*.5,tint,true,-1,true)
func monument(base:Vector2):
	var c:=Color(.95,.96,.94,.93)
	draw_line(base+Vector2(-36,0),base+Vector2(36,0),c,1.7,true)
	for side in [-24,0,24]:
		var high:=33. if side==0 else 14.
		var w:=12. if side==0 else 6.
		var p:=base+Vector2(side,0)
		draw_rect(Rect2(p+Vector2(-w,-high),Vector2(w*2,high)),c,false,1.4,true)
		var dome:=p-Vector2(0,high+4)
		draw_arc(dome,w,PI,TAU,20,c,1.4,true)
		draw_line(dome-Vector2(0,w),dome-Vector2(0,w+6),c,1.5,true)
		for i in [-1.,1.]:
			draw_line(dome+Vector2(w*i,2),dome+Vector2(w*i,7),c,1.2,true)
		draw_arc(p-Vector2(0,high*.53),w*.49,PI,TAU,20,c,1.4,true)
		for i in [-1.,1.]:draw_line(p+Vector2(i*w*.49,0),p+Vector2(i*w*.49,-high*.53),c,1.4,true)
		draw_line(dome+Vector2(-w-2,4),dome+Vector2(w+2,4),c,1.6,true)
func card()->Array:
	var data:Array=chapter._objective_content()
	var title:=str(data[0]).split("•")[-1].strip_edges().to_lower().capitalize()
	var desc:=str(data[1]).replace("  •  ","   ")
	match chapter.stage:
		"cleanup":
			title="Keep Our City Clean"
			desc="Collect garbage at marked spots (%d/4)"%chapter.collected
		"boat_rescue":
			title="Emergency Response"
			desc="Rescue residents (%d/3)   Clear routes (%d/2)"%[chapter._rescue_saved,chapter._rescue_cleared]
			if chapter._rescue_returning:desc="Return to the relief shelter" if not chapter.moored else "Wait for the east crew"
		"repair":desc="Restore blocked drains (%d/3)"%chapter.repairs
		"excavate":
			if not chapter._driving:desc="Enter the bulldozer"
	if gate>=0:desc="Open the service gate to continue"
	return [title,desc,str(data[2])]
func prompt()->String:
	if chapter._notice_left>0. and not chapter.speech.catalog.has(chapter._notice):return chapter._notice
	var hint:String=chapter._objective_hint.text
	if chapter._job_left>0. or chapter._dig_left>0.:return hint
	if chapter.stage=="boat_rescue":
		if chapter.moored:return ""
		if marked!=Vector2.INF and _player_pos().distance_to(marked)<(3.2 if chapter._rescue_returning else 3.3):
			if absf(chapter._rescue_speed)>.25:return "Space   Stop boat"
			return "E   Moor" if chapter._rescue_returning else ("E   Coordinate crew" if int(focus.id)>=3 else "E   Assist")
		return ""
	if chapter.stage=="rescue_house" and _player_pos().distance_to(Vector2(8.35,128.1))<1.92:return "E   Call rescue"
	if chapter.commissioning_pending:return "E   Authorize test storm"
	if chapter._near_site_gate():return "G   Toggle service gate"
	if chapter._driving:
		if chapter._drive_stalled:return "Engine stalled    F   Exit"
		if chapter._active.kind=="Bulldozer":return "E   Excavate     F   Exit" if chapter._blade_down else "B   Lower blade     F   Exit"
		return "F   Exit vehicle"
	if hint.begins_with("["):return hint
	if chapter.stage=="explore":return "I   Inspect     J   Report"
	return ""
func world_pin():
	if marked==Vector2.INF:return
	var cam:=get_viewport().get_camera_3d()
	if not cam:return
	var here:=Vector3(marked.x,0.,marked.y)
	var distance:=_player_pos().distance_to(marked)
	here.y=33.6 if chapter.stage=="rescue_house" else maxf(.2,street.chapter_surface_at(here))+1.9+clampf(distance*.019,0.,1.)
	var mid:=Vector2(width,height)*.5
	var goal:=cam.unproject_position(here)/icon_scale
	var vec:=goal-mid
	var behind:=cam.is_position_behind(here)
	if behind:vec=-vec
	if behind or absf(vec.x)>mid.x-48 or absf(vec.y)>mid.y-125:
		var loc:=cam.to_local(here)
		if behind:vec=Vector2(loc.x,maxf(.1,loc.z*.32))
		goal=mid+vec/maxf(.001,maxf(absf(vec.x)/(mid.x-48.),absf(vec.y)/(mid.y-135.)))
		if goal.x<295 and goal.y>height-284:goal.y=height-295
		if goal.x<468 and goal.y<238:goal.y=248
		if absf(goal.x-mid.x)<475 and goal.y>height-230:goal.y=height-230
		var v:=vec.normalized()
		var h:=v.orthogonal()
		draw_colored_polygon(PackedVector2Array([goal+v*30,goal+v*20+h*6,goal+v*20-h*6]),ink.GOLD)
		ink.diamond(goal,14.)
	else:
		if absf(goal.x-mid.x)<70:goal.y=minf(goal.y,.386*height)
		ink.diamond(goal,19.)
	var meters:=("No route" if route.is_empty() else "%d m"%roundi(remaining))
	ink.label(goal+Vector2(-60,42),meters,18,Color.WHITE,true,120,HORIZONTAL_ALIGNMENT_CENTER)
func _draw()->void:
	if size.y<2 or not is_instance_valid(chapter) or chapter.stage in ["planning","ending"] or chapter._map.visible:return
	icon_scale=minf(size.y/941.,size.x/1320.)
	width=size.x/icon_scale
	height=size.y/icon_scale
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*icon_scale)
	buttons.clear()
	if opened:
		full_screen()
		return
	var fade:=1.-smoothstep(5.,9.,playtime)
	for i in range(0,115,3):
		draw_rect(Rect2(0,i,width,3),Color(0,0,0,.33*(1.-i/115.)**2))
	for i in range(0,510,5):
		draw_rect(Rect2(i,0,5,102),Color(0,0,0,.39*(1.-i/510.)))
	monument(Vector2(67,76))
	ink.label(Vector2(115,51),"NAMMA NAGAR",28,Color.WHITE,true)
	ink.label(Vector2(115,76),"KERE VILLAGE",17,ink.GOLD,true)
	draw_line(Vector2(250,70),Vector2(333,70),Color(1,1,1,.54),1.)
	var copy:=card()
	var rows:PackedStringArray=ink.lines(copy[1],376,19)
	var cw:=maxf(420.,minf(475.,ink.font.get_string_size(copy[1],HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+88.))
	ink.panel(Rect2(28,105,cw,106+23*(rows.size()-1)),Color(.012,.014,.014,.77),15)
	ink.diamond(Vector2(58,138),17.)
	ink.label(Vector2(86,146),copy[0],22,Color.WHITE,true,cw-67.)
	draw_rect(Rect2(48,169,20,20),Color("bbac71"),false,1.1,true)
	for i in rows.size():ink.label(Vector2(86,185+23*i),rows[i],19)
	if fade>0.:
		ink.panel(Rect2(width-492,23,492,45),Color(0,0,0,.43*fade),3,Color.TRANSPARENT)
		ink.label(Vector2(width-476,53),"CHAPTER 1   –   BEFORE THE NEXT RAIN",20,Color(1,1,1,fade),true,436,HORIZONTAL_ALIGNMENT_RIGHT)
	compass(Vector2(140,height-150),zoom,false)
	world_pin()
	var anchor:=Vector2(width-190,height-71)
	ink.panel(Rect2(anchor,Vector2(52,33)),Color(.98,.98,.98,.99),7)
	draw_string(ink.bold,anchor+Vector2(9,23),"TAB",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.BLACK)
	ink.label(anchor+Vector2(63,24),"Objectives",19,Color.WHITE,true)
	var action:=prompt()
	if not action.is_empty():
		var limit:=minf(462.,width*.3)
		var lines:PackedStringArray=ink.lines(action,limit-26.,18)
		var top:=height-90.-lines.size()*24.
		if chapter.speech.visible:top-=126.
		var box:=0.
		for row in lines:box=maxf(box,ink.font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+32)
		ink.panel(Rect2(width-36-box,top-23,box,12+lines.size()*24),ink.SHADE,9)
		for i in lines.size():ink.label(Vector2(width-20-box,top+24*i),lines[i],18,ink.PAPER,false,box-32,HORIZONTAL_ALIGNMENT_RIGHT)
func button(id:String,box:Rect2,label:String,active:=false):
	buttons[id]=box
	ink.panel(box,Color(.14,.16,.17,.96) if not active else Color(.34,.27,.07,.96),8)
	ink.label(box.position+Vector2(14,box.size.y*.5+7),label,18,ink.GOLD if active else Color.WHITE,true,box.size.x-27)
func full_screen():
	draw_rect(Rect2(0,0,width,height),Color(.025,.04,.049,.965))
	var left:=(width-1240.)*.5
	var off:=(height-941.)*.5
	var base:=Vector2(left,off)
	button("map",Rect2(base+Vector2(0,34),Vector2(167,50)),"M    Village map",not objectives)
	button("tasks",Rect2(base+Vector2(179,34),Vector2(184,50)),"TAB   Objectives",objectives)
	button("exit",Rect2(base+Vector2(1100,34),Vector2(140,50)),"Esc    Close")
	var copy:=card()
	ink.label(base+Vector2(0,141),copy[0],30,ink.GOLD,true)
	ink.label(base+Vector2(0,174),copy[1],21)
	if objectives:
		var y:=228.
		for row in ink.lines(copy[2],645.,20):
			ink.label(base+Vector2(0,y),row,20)
			y+=26.
		y+=40.
		var tasks:=[["Clean the streets",chapter.collected,4],["Rescue residents",chapter._delivered,3],["Clear blocked routes",chapter._rescue_cleared,2],["Recovery",chapter._rescue_cleaned,chapter.RECOVERY_LITTER.size()],["Repair inlets",chapter.repairs,3],["Excavate basin",chapter.excavated,3],["Connect treatment",chapter.connected,5]]
		for row in tasks:
			ink.label(base+Vector2(0,y),row[0],20,Color.WHITE,true)
			ink.label(base+Vector2(447,y),"Complete" if row[1]>=row[2] else "%d / %d"%[row[1],row[2]],19,ink.GOLD)
			y+=45.
		ink.label(base+Vector2(682,138),"Field readings",23,ink.GOLD,true)
		y=179.
		for item in [chapter._brief.text,street._hud_status.text,street._hud_ai.text]:
			for line in str(item).split("\n",false):
				for row in ink.lines(line,553.,17):
					ink.label(base+Vector2(682,y),row,17)
					y+=23.
		button("arrows",Rect2(base+Vector2(0,701),Vector2(310,54)),"Route arrows     "+("On" if chapter.speech.enabled else "Off"))
		button("type",Rect2(base+Vector2(330,701),Vector2(310,54)),"Subtitle size     "+str(chapter.speech.font_size))
		button("volume",Rect2(base+Vector2(660,701),Vector2(310,54)),"Dialogue volume    %d%%"%chapter.speech.volume)
		ink.label(base+Vector2(0,818),"Click an option to increase it. Right-click to decrease.",18)
		ink.label(base+Vector2(0,883),"H    Flood map        P    Pause & graphics        F3    Performance        F4    AI details        U    Recover on foot",19)
	else:
		var box:=Rect2(base+Vector2(527,126),Vector2(710,710))
		current_rect=box
		ink.panel(box,Color("151f24"),12)
		if chapter.stage=="rescue_house":
			ink.label(base+Vector2(0,270),"Emergency telephone",23,ink.GOLD,true)
			ink.label(base+Vector2(0,310),"Walk to the table and press E.",20)
			var floorplan:=Rect2(box.get_center()-Vector2(280,245),Vector2(560,490))
			draw_rect(floorplan,Color("253238"))
			draw_rect(floorplan,Color("85918e"),5.)
			var here:=floorplan.position+(_player_pos()-Vector2(1.6,126.5))*70.
			var phone:=floorplan.position+Vector2(6.75,1.6)*70.
			draw_rect(Rect2(phone-Vector2(60,31),Vector2(120,62)),Color("584533"))
			for j in range(1,route.size()):draw_line(floorplan.position+(route[j-1]-Vector2(1.6,126.5))*70.,floorplan.position+(route[j]-Vector2(1.6,126.5))*70.,ink.GOLD,6.,true)
			ink.diamond(phone,19.)
			draw_circle(here,10.,Color.WHITE)
			return
		compass(box.get_center(),710./220.,true)
		ink.label(base+Vector2(0,238),"Active mission",21,ink.GOLD,true)
		var list:=_targets()
		var y:=258.
		for item in list:
			var at:=_point(item.p,box)
			draw_circle(at,6.,ink.GOLD)
			button("go"+item.id,Rect2(base+Vector2(0,y),Vector2(480,37)),item.label,focus.get("id","")==item.id)
			y+=40.
		for i in waypoints.size():
			var row:Array=waypoints[i]
			var p:=_point(row[1],box)
			if i<2:p.x+=14 if i==0 else -14
			draw_circle(p,11,Color("30424c"))
			ink.label(p+Vector2(-5,5),str(i+1),14)
			button("poi"+str(i),Rect2(base+Vector2(0,493+38*i),Vector2(479,35)),str(i+1)+"     "+row[0])
		ink.label(base+Vector2(0,891),"Click a destination or road to guide you. Right-click to clear the waypoint.",19)
		if not focus.is_empty():ink.label(base+Vector2(770,891),str(focus.label)+("   ·   No safe route" if route.is_empty() else "   ·   %d m"%roundi(remaining)),18,ink.GOLD,false,466,HORIZONTAL_ALIGNMENT_RIGHT)
func _gui_input(event:InputEvent)->void:
	if not opened or not event is InputEventMouseButton or not event.pressed:return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	var pos:Vector2=event.position/icon_scale
	var delta:=1 if event.button_index==MOUSE_BUTTON_LEFT else -1
	if delta<0 and not objectives:
		custom=Vector2.INF
		selected=""
	elif not objectives and current_rect.has_point(pos) and chapter.stage!="rescue_house":
		var point:=_world(pos,current_rect)
		selected=""
		var idx:=paths.net.get_closest_point(point)
		custom=paths.net.get_point_position(idx) if idx>=0 else Vector2.INF
		for item in _targets():
			if point.distance_to(item.p)<4.:
				selected=item.id
				custom=Vector2.INF
				break
	else:
		for id in buttons:
			if not buttons[id].has_point(pos):continue
			match id:
				"map":objectives=false
				"tasks":objectives=true
				"exit":close_map()
				"arrows":chapter.speech.enabled=not chapter.speech.enabled
				"type":chapter.speech.font_size=16+posmod(chapter.speech.font_size-16+2*delta,14)
				"volume":chapter.speech.volume=posmod(chapter.speech.volume+10*delta,110)
				_:
					if id.begins_with("go"):
						selected=id.substr(2)
						custom=Vector2.INF
					if id.begins_with("poi"):
						selected=""
						custom=waypoints[int(id.substr(3))][1]
			if id in ["type","arrows","volume"]:chapter.speech.persist()
			break
	previous=""
	queue_redraw()
	accept_event()
