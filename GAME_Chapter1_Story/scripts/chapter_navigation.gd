extends Control
## Schematic navigation based on actual chapter coordinates. Not a navmesh.
var street: Node3D
var chapter: Node
var opened := false
var saved_mouse := Input.MOUSE_MODE_CAPTURED
var saved_input := true
var selected := ""
var custom := Vector2.INF
var current_rect := Rect2()
var graph := AStar2D.new()
var roads: Array[Vector2] = [Vector2(-62,0),Vector2(-12,0),Vector2(22,0),Vector2(67,0),Vector2(88,0),Vector2(105,0),Vector2(88,-43),Vector2(67,12),Vector2(67,29),Vector2(67,43),Vector2(67,60),Vector2(67,77),Vector2(67,88),Vector2(-4.5,88),Vector2(-4.5,75),Vector2(-4.5,30),Vector2(-4.5,0),Vector2(76,29),Vector2(76,42),Vector2(76,55),Vector2(76,12),Vector2(-84,0),Vector2(-103,0),Vector2(-84,-65),Vector2(-84,65),Vector2(88,-83),Vector2(97.75,11.6)]
var edges := [Vector2i(0,1),Vector2i(1,16),Vector2i(16,2),Vector2i(2,3),Vector2i(3,4),Vector2i(4,5),Vector2i(4,6),Vector2i(3,7),Vector2i(7,8),Vector2i(8,9),Vector2i(9,10),Vector2i(10,11),Vector2i(11,12),Vector2i(12,13),Vector2i(13,14),Vector2i(7,20),Vector2i(17,18),Vector2i(18,19),Vector2i(9,18),Vector2i(10,19),Vector2i(0,21),Vector2i(21,22),Vector2i(21,23),Vector2i(21,24),Vector2i(6,25),Vector2i(4,26)]
var elapsed := 0.0
var last_stage := ""

func setup(s: Node3D,c: Node) -> void:
	street = s
	chapter = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Connect the two residential alleys to both northern cross streets.
	for pair in [[-32.4,0,1],[32.4,2,3]]:
		var x := float(pair[0])
		var head := roads.size()
		for z in [0.0,-18.8,-52.0,-87.0,-100.0]:
			roads.append(Vector2(x,z))
		edges.append(Vector2i(int(pair[1]),head))
		edges.append(Vector2i(head,int(pair[2])))
		for j in range(4):
			edges.append(Vector2i(head+j,head+j+1))
		if x>0:
			for offset in [2,3]:
				var left := head-5+int(offset)
				var right := head+int(offset)
				edges.append(Vector2i(left,right))
				for endpoint in [left,right]:
					var east: bool = endpoint == right
					edges.append(Vector2i(endpoint,roads.size()))
					roads.append(Vector2(63.0 if east else -63.0,roads[endpoint].y))
	for i in range(roads.size()):
		if i != 15:
			graph.add_point(i,roads[i])
	for edge in edges:
		graph.connect_points(edge.x,edge.y,true)

func toggle_map() -> void:
	if opened:
		close_map()
		return
	if chapter.stage in ["planning","ending"] or not chapter._cut.is_empty():
		return
	saved_mouse = Input.mouse_mode
	saved_input = street.player.accept_input
	street.player.accept_input = false
	street.player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func close_map() -> void:
	if not opened:
		return
	opened = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	street.player.accept_input = saved_input
	Input.mouse_mode = saved_mouse
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 0.12:
		elapsed = 0.0
		if last_stage != chapter.stage:
			selected = ""
			custom = Vector2.INF
			last_stage = chapter.stage
		queue_redraw()

func _player_pos() -> Vector2:
	var p: Vector3 = street.player.global_position
	if chapter.stage == "boat_rescue" and is_instance_valid(chapter._rescue_boat):
		p = chapter._rescue_boat.global_position
	return Vector2(p.x,p.z)

func _targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if chapter.stage == "excavate" and not chapter._driving and is_instance_valid(chapter._dozer):
		var p: Vector3 = chapter._dozer.global_position
		result.append({"id":"dozer","label":"Enter bulldozer [F]","p":Vector2(p.x,p.z)})
		return result
	for i in range(chapter._sites.size()):
		var site: Dictionary = chapter._sites[i]
		if site.done or (chapter.stage == "connect" and i != chapter.connected):
			continue
		var p: Vector3 = site.pos
		var label := "Objective %d" % (i+1)
		if is_instance_valid(site.marker) and site.marker.get_child_count()>1:
			var sign_label := site.marker.get_child(1) as Label3D
			if sign_label != null:
				label = sign_label.text
		result.append({"id":str(i),"label":label,"p":Vector2(p.x,p.z)})
	if result.is_empty() and chapter.treatment_ready and chapter.stage in ["second_storm","second_recovery","explore"]:
		for i in range(3):
			result.append({"id":"inspect"+str(i),"label":["Debris screen","Settling tank","Media filter"][i],"p":Vector2(76,29+13*i)})
		result.append({"id":"covered_walk","label":"Covered basin inspection walk","p":Vector2(-4.6,63)})
	return result

func _target(targets: Array[Dictionary]) -> Dictionary:
	if custom != Vector2.INF:
		return {"label":"Custom waypoint","p":custom}
	var best: Dictionary = {}
	var distance := INF
	for item in targets:
		if item.id == selected:
			return item
		var d: float = _player_pos().distance_squared_to(item.p)
		if d < distance:
			best = item
			distance = d
	return best

func _point(p: Vector2,rect: Rect2) -> Vector2:
	return rect.position+(p+Vector2(110,110))/220.0*rect.size

func _world(p: Vector2,rect: Rect2) -> Vector2:
	return (p-rect.position)/rect.size*220.0-Vector2(110,110)

func _route(a: Vector2,b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	if chapter.stage=="boat_rescue":
		if absf(a.y)>3.0:
			var x := 88.0
			for lane in [-84.0,-32.4,32.4,88.0]:
				if absf(a.x-lane)<absf(a.x-x):
					x = lane
			if absf(a.x-x)<3.3 and absf(b.x-x)<3.3 and b.y*a.y>0:
				out.append(b)
				return out
			out.append(Vector2(x,a.y))
			out.append(Vector2(x,0))
		var barriers := [3,4] if a.x<b.x else [4,3]
		for k in barriers:
			if chapter._sites.size()==5 and not chapter._sites[k].done:
				var barrier: Vector3 = chapter._sites[k].pos
				if minf(a.x,b.x)<barrier.x and maxf(a.x,b.x)>barrier.x:
					out.append(Vector2(barrier.x,0))
					return out
		if b.y< -3.0:
			out.append(Vector2(88,0))
		out.append(b)
		return out
	var start := graph.get_closest_point(a)
	var finish := graph.get_closest_point(b)
	if start != -1 and finish != -1:
		for p in graph.get_point_path(start,finish):
			out.append(p)
	out.append(b)
	return out

func _gui_input(event: InputEvent) -> void:
	if not opened or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		custom = Vector2.INF
		selected = ""
		accept_event()
	elif event.button_index == MOUSE_BUTTON_LEFT and current_rect.has_point(event.position):
		var nearest: Dictionary = {}
		var distance := 24.0
		for t in _targets():
			var d: float = event.position.distance_to(_point(t.p,current_rect))
			if d < distance:
				nearest = t
				distance = d
		if nearest.is_empty():
			custom = roads[graph.get_closest_point(_world(event.position,current_rect))]
			selected = ""
		else:
			selected = nearest.id
			custom = Vector2.INF
		queue_redraw()
		accept_event()

func _caption(at: Vector2,text: String,font_size: int = 13,tint: Color = Color(0.93,0.96,0.97)) -> void:
	draw_string_outline(ThemeDB.fallback_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,Color(0.02,0.04,0.05,0.95))
	draw_string(ThemeDB.fallback_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func _draw() -> void:
	if not is_instance_valid(street) or not is_instance_valid(chapter) or size.x < 180.0 or size.y < 180.0:
		return
	if chapter.stage == "ending" or chapter.stage == "planning" or chapter._map.visible:
		return
	var side := minf(190.0,minf(size.y*0.24,size.x*0.18))
	if opened:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.04,0.06,0.96))
		side = minf(size.x-100.0,size.y-128.0)
		current_rect = Rect2((size-Vector2.ONE*side)*0.5,Vector2.ONE*side)
	else:
		current_rect = Rect2(18,size.y-side-65,side,side)
	var rect := current_rect
	draw_rect(rect.grow(5),Color(0.025,0.055,0.07,0.86))
	draw_rect(rect,Color(0.12,0.20,0.19))
	var basin := Rect2(_point(Vector2(2,35),rect),Vector2(60,50)/220.0*rect.size)
	draw_rect(basin,Color(0.18,0.39,0.48) if chapter.treatment_ready else Color(0.44,0.36,0.24))
	var garden := Rect2(_point(Vector2(-62,36),rect),Vector2(53,62)/220.0*rect.size)
	draw_rect(garden,Color(0.24,0.40,0.23))
	for x in [-58.0,-13.0,-32.4]:
		draw_line(_point(Vector2(float(x),40),rect),_point(Vector2(float(x),94),rect),Color(0.65,0.65,0.49),1.0,true)
	for z in [40.0,66.0,94.0]:
		draw_line(_point(Vector2(-58,float(z)),rect),_point(Vector2(-13,float(z)),rect),Color(0.65,0.65,0.49),1.0,true)
	if opened:
		_caption(_point(Vector2(-58,51),rect),"BELLANDUR PARK",12)
	for segment in chapter.SITE_PERIMETER:
		draw_line(_point(segment[0],rect),_point(segment[1],rect),Color(0.88,0.73,0.43),2.0,true)
	for gate in [chapter.SITE_GATE_CENTER,chapter.REAR_SITE_GATE_CENTER]:
		var gp := _point(Vector2(gate.x,gate.z),rect)
		draw_circle(gp,4.0 if opened else 2.0,Color(0.95,0.73,0.35))
		if opened:
			_caption(gp+Vector2(5,-5),"GATE [G]",10)
	for edge in edges:
		var a := _point(roads[edge.x],rect)
		var b := _point(roads[edge.y],rect)
		draw_line(a,b,Color(0.43,0.49,0.49),maxf(2.0,side*0.027),true)
	var targets := _targets()
	var target := _target(targets)
	if not target.is_empty():
		var path := _route(_player_pos(),target.p)
		for i in range(path.size()-1):
			draw_line(_point(path[i],rect),_point(path[i+1],rect),Color(0.35,0.93,0.85),3.0 if opened else 2.0,true)
		draw_circle(_point(target.p,rect),6.0 if opened else 4.0,Color(0.35,0.93,0.85),false,2.0,true)
	for item in targets:
		var p := _point(item.p,rect)
		draw_circle(p,4.5 if opened else 3.0,Color(1.0,0.78,0.23),true,-1.0,true)
		if opened:
			_caption(p+Vector2(7,-6),str(item.label),12)
	if is_instance_valid(street.auto):
		var traffic_p: Vector3 = street.auto.global_position
		draw_circle(_point(Vector2(traffic_p.x,traffic_p.z),rect),3.0,Color(0.90,0.90,0.90))
	var player_p := _point(_player_pos(),rect)
	var yaw: float = street.player.rotation.y if chapter._driving else street.player.model.rotation.y
	if chapter.stage == "boat_rescue" and is_instance_valid(chapter._rescue_boat):
		yaw = chapter._rescue_boat.rotation.y
	var f := Vector2(sin(yaw),cos(yaw))
	var right := Vector2(-f.y,f.x)
	draw_colored_polygon(PackedVector2Array([player_p+f*8.0,player_p-f*5.0+right*5.0,player_p-f*5.0-right*5.0]),Color.WHITE)
	_caption(rect.position+Vector2(6,15),"N ↑",12)
	if opened:
		_caption(Vector2(24,28),"KERE VILLAGE / NAVIGATION",21)
		_caption(Vector2(24,size.y-20),"Click mission or road waypoint • right-click clears • M / Esc closes • H = AI forecast",14)
		_caption(rect.position+Vector2(10,rect.size.y-10),"Road-waypoint route (schematic)",12)
	else:
		_caption(rect.position+Vector2(5,rect.size.y-5),"M  MAP",12)
	if not target.is_empty():
		var meters: int = roundi(_player_pos().distance_to(target.p))
		if opened:
			_caption(Vector2(24,52),str(target.label)+"  •  %d m direct" % meters,16,Color(0.49,0.95,0.83))
		else:
			_caption(rect.position+Vector2(5,-10),"Target  %d m" % meters,13,Color(0.49,0.95,0.83))
