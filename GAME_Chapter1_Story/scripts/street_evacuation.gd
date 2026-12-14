extends Node
## Simulation-only evacuation rules. Not an ML model or real flood safety advice.
## Uses the existing street coordinates and the current flood mesh extent.
## Future rescue tasks can query citizens and counts().
const PlayerScript := preload("res://scripts/player.gd")
const ALERT_DEPTH := 0.15
const FOOTPATH_LIMIT := 0.10
const CHILD_LIMIT := 0.06
const ROUTE_EAST_X := 80.5
var street: Node3D
var citizens: Array[Dictionary] = []
var _day_index := -1
var _alerted := false
var _status: Label
var _last_counts := ""
var _last_storm := 0
var _civilian_walk_verified := false
var _civilian_idle_verified := false
var _civilian_reported := false


func setup(s: Node3D) -> void:
	street = s
	_day_index = int(street.ward.day)
	for i in range(street.npcs.size()):
		var npc: Dictionary = street.npcs[i]
		var model: Node3D = npc.node
		var marker := Label3D.new()
		marker.position.y = 2.05
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.font_size = 30
		marker.outline_size = 7
		marker.pixel_size = 0.005
		marker.visible = false
		model.add_child(marker)
		citizens.append({"npc": npc, "index": i, "marker": marker, "state": "patrol", "route": [], "waypoint": 0, "phase": 0.0, "destination": "", "reason": ""})
	# The optional HUD upgrade already supplies a mission container.
	if "_hud_missions" in street:
		var host: Control = street.get("_hud_missions")
		if is_instance_valid(host):
			_status = Label.new()
			_status.add_theme_font_size_override("font_size", 16)
			_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			_status.add_theme_constant_override("outline_size", 5)
			_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_status.hide()
			host.add_child(_status)
	print("NPC_EVACUATION_READY citizens=", citizens.size())


func counts() -> Dictionary:
	var totals := {"patrol": 0, "evacuating": 0, "waiting": 0, "safe": 0}
	for c in citizens:
		totals[c.state] += 1
	return totals


func _physics_process(delta: float) -> void:
	if not is_instance_valid(street) or not is_instance_valid(street.day):
		return
	if int(street.ward.day) != _day_index:
		_reset_day()
	var phase: String = street.day.phase
	if street.chapter_mode:
		var storm: int = street.day.storm_no
		if storm != _last_storm:
			_last_storm = storm
			# The first storm's evacuation is not carried over to the second trial.
			_reset_day()
		if street.day.stage == "planning" and _alerted:
			_reset_day()
	if phase == "storm" and (street.water_level >= ALERT_DEPTH or (street.chapter_mode and street.rain_intensity >= 0.35)):
		_alerted = true
	if phase == "ending" or (street.chapter_mode and street.day.stage == "planning"):
		return
	for c in citizens:
		if c.npc.node.has_meta("story_controlled"):
			continue
		var before: Vector3 = c.npc.node.position
		var recovery := float(c.get("impact_left",0.0))
		if recovery > 0.0:
			c.impact_left = maxf(0.0,recovery-delta)
			var model: Node3D = c.npc.node
			model.rotation.z = sin(recovery*10.0)*0.12*minf(recovery,1.0)
			PlayerScript.swing(model,c.npc.prefix,0.0,0.0)
			if c.impact_left <= 0.0:
				model.rotation.z = 0.0
				var previous: String = c.state
				var reason: String = c.reason
				c.state = "impact_recovery"
				_set_state(c,previous,reason)
			_civilian_animate(c.npc,before,delta)
			continue
		if c.state == "patrol":
			if _alerted and (phase == "storm" or phase == "report"):
				_plan(c)
			else:
				_patrol(c.npc, delta)
		if c.state == "evacuating" or c.state == "waiting":
			_follow(c, delta)
		elif c.state == "safe":
			var npc: Dictionary = c.npc
			PlayerScript.swing(npc.node, npc.prefix, 0.0, 0.0)
		_civilian_animate(c.npc,before,delta)
	_update_status()


func _civilian_animate(npc: Dictionary, before: Vector3, delta: float) -> void:
	if not npc.has("civilian_pose"):
		return
	var model: Node3D = npc.node
	var movement := model.position - before
	var speed := Vector2(movement.x,movement.z).length()/maxf(delta,0.0001)
	# Measured displacement drives the gait; a blocked citizen stands still.
	npc.civilian_pose.animate(minf(speed,3.2),delta,true,0.0)
	if speed > 0.25 and speed < 3.3:
		_civilian_walk_verified = true
	if speed < 0.05:
		_civilian_idle_verified = true
	if _civilian_walk_verified and _civilian_idle_verified and not _civilian_reported:
		_civilian_reported = true
		print("CIVILIAN_ANIMATION_TEST walking_and_idle_observed")


func _reset_day() -> void:
	_day_index = int(street.ward.day)
	_alerted = false
	_last_counts = ""
	for c in citizens:
		if c.npc.node.has_meta("story_controlled"):
			continue
		var npc: Dictionary = c.npc
		var model: Node3D = npc.node
		npc.t = 0.0
		npc.patrol_direction = 1.0
		npc.patrol_pause = 0.0
		model.position = npc.a
		model.rotation.z = 0.0
		c.impact_left = 0.0
		c.retry_left = 0.0
		c.detour_left = 0.0
		c.route = []
		c.waypoint = 0
		c.phase = 0.0
		c.destination = ""
		_set_state(c, "patrol")
	if is_instance_valid(_status):
		_status.hide()


func _patrol(npc: Dictionary, delta: float) -> void:
	if npc.speed <= 0.0:
		PlayerScript.swing(npc.node, npc.prefix, Time.get_ticks_msec() * 0.001, 0.05)
		return
	var length: float = npc.a.distance_to(npc.b)
	if length <= 0.001:
		return
	var direction := float(npc.get("patrol_direction",1.0))
	var pause := float(npc.get("patrol_pause",0.0))
	var heading: Vector3 = (npc.b - npc.a)*direction
	var model: Node3D = npc.node
	model.rotation.y = lerp_angle(model.rotation.y,atan2(heading.x,heading.z),1.0-exp(-8.0*delta))
	if pause > 0.0:
		npc.patrol_pause = maxf(0.0,pause-delta)
		PlayerScript.swing(model,npc.prefix,0.0,0.0)
		return
	var next_t: float = clampf(float(npc.t)+direction*delta*float(npc.speed)*float(street.npc_pace)/length,0.0,1.0)
	var candidate: Vector3 = npc.a.lerp(npc.b,next_t)
	if street.chapter_mode and _obstructed(model.position,candidate,model):
		PlayerScript.swing(model,npc.prefix,0.0,0.0)
		return
	npc.t = next_t
	model.position = candidate
	PlayerScript.swing(model,npc.prefix,npc.t*length*3.2,0.55)
	if next_t >= 1.0 or next_t <= 0.0:
		npc.patrol_direction = -direction
		npc.patrol_pause = 0.85


func _plan(c: Dictionary) -> void:
	var npc: Dictionary = c.npc
	var p: Vector3 = npc.node.position
	var bounds: Vector2 = street.water_x()
	var side := -5.0 if p.z < 0.0 else 4.9
	# Do not send people on the western side across the low-lying stretch.
	# Those already inside it take the shorter escape towards its edge.
	var east := p.x >= (bounds.x + bounds.y) * 0.5
	if street.chapter_mode:
		# Dry west refuge lies outside the simulated village catchment.
		var refuge_x := -70.0 - float(c.index) * 1.3
		var west_route: Array[Vector3] = [Vector3(p.x,0.25,side),Vector3(-64,0.25,side),Vector3(refuge_x,0,side)]
		c.route = west_route
		c.waypoint = 0
		c.destination = "West refuge (outside flood zone)"
		_set_state(c,"evacuating")
		return
	var route: Array[Vector3] = [Vector3(p.x, 0.25, side)]
	if east:
		route.append(Vector3(ROUTE_EAST_X, 0.25, side))
		if side > 0.0:
			# Cross beyond the moving auto's loop, not through the flood.
			route.append(Vector3(ROUTE_EAST_X, 0.0, 3.0))
			route.append(Vector3(ROUTE_EAST_X, 0.0, -3.0))
			route.append(Vector3(ROUTE_EAST_X, 0.25, -5.0))
		route.append(Vector3(82.7, 0.25, -6.4))
		route.append(Vector3(82.7, 0.25, -12.0 - float(c.index) * 0.65))
		route.append(Vector3(76.0 + float(c.index % 2) * 1.2, 0.2, -12.0 - float(c.index) * 0.65))
		c.destination = "East assembly"
	else:
		route.append(Vector3(-54.0 - float(c.index) * 1.5, 0.25, side))
		c.destination = "West refuge"
	c.route = route
	c.waypoint = 0
	_set_state(c, "evacuating")


func _ground_height(at: Vector3, fallback: float) -> float:
	var world: World3D = street.get_world_3d()
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.7 - at.y, 0), at + Vector3(0, -0.2 - at.y, 0))
	q.exclude = [street.player.get_rid()]
	q.collision_mask = 1
	var hit := world.direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var normal: Vector3 = hit.normal
		var point: Vector3 = hit.position
		if normal.y > 0.5 and point.y >= -0.03 and point.y <= 0.4:
			return point.y
	return fallback


func _unsafe_water(at: Vector3, limit: float) -> bool:
	if street.chapter_mode:
		return street.water_depth_at(at) > limit
	var bounds: Vector2 = street.water_x()
	return at.x >= bounds.x and at.x <= bounds.y and absf(at.z) <= 6.6 and street.water_level - at.y > limit


func _obstructed(origin: Vector3, to: Vector3, model: Node3D) -> bool:
	var flat := Vector3(to.x - origin.x, 0, to.z - origin.z)
	if flat.length_squared() < 0.000001:
		return false
	var heading := flat.normalized()
	var right := Vector3(-heading.z, 0, heading.x) * 0.19
	var world: World3D = street.get_world_3d()
	# A short three-ray body-width check, above the kerb. Static obstacles
	# stop pedestrians instead of letting them walk through buildings.
	for offset in [Vector3.ZERO, right, -right]:
		var q := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.52 + offset, Vector3(to.x, origin.y, to.z) + Vector3.UP * 0.52 + heading * 0.23 + offset)
		var ignored: Array[RID] = []
		if street.chapter_mode:
			for collider in model.find_children("*","CollisionObject3D",true,false):
				var body := collider as CollisionObject3D
				if body != null:
					ignored.append(body.get_rid())
		else:
			ignored.append(street.player.get_rid())
		q.exclude = ignored
		q.hit_from_inside = true
		q.collision_mask = 3 if street.chapter_mode else 1
		if not world.direct_space_state.intersect_ray(q).is_empty():
			return true
	return false


func _follow(c: Dictionary, delta: float) -> void:
	var npc: Dictionary = c.npc
	var model: Node3D = npc.node
	var route: Array = c.route
	var index: int = c.waypoint
	if index >= route.size():
		_set_state(c, "safe")
		return
	var p := model.position
	c.detour_left = maxf(0.0,float(c.get("detour_left",0.0))-delta)
	c.retry_left = maxf(0.0,float(c.get("retry_left",0.0))-delta)
	if street.chapter_mode and c.state == "waiting" and float(c.retry_left)>0.0:
		PlayerScript.swing(model,npc.prefix,0.0,0.0)
		return
	var target: Vector3 = route[index]
	var flat := Vector3(target.x - p.x, 0, target.z - p.z)
	if flat.length() < 0.07:
		c.waypoint += 1
		if c.waypoint >= route.size():
			_set_state(c, "safe")
		return
	var limit := CHILD_LIMIT if npc.prefix == "kavya" else FOOTPATH_LIMIT
	var speed := 1.45 if npc.prefix == "npc_elder" else 2.45
	var next := p + flat.limit_length(speed * delta)
	next.y = _ground_height(next, p.y)
	if street.chapter_mode:
		# Do not resume on a single clear frame: require a usable stretch ahead.
		var look := next if c.state != "waiting" else p+flat.limit_length(0.90)
		var wet := not _water_path_clear(p,look,limit)
		var blocked := _obstructed(p,look,model)
		if wet or blocked:
			if float(c.detour_left)<=0.0:
				c.detour_left = 1.4
				if _try_detour(c,p,target,limit):
					# Re-evaluate the newly inserted path next physics tick.
					c.retry_left = 0.0
					return
			_set_state(c,"waiting","Floodwater" if wet else "Path blocked")
			c.retry_left = 0.8
			PlayerScript.swing(model,npc.prefix,0.0,0.0)
			return
	else:
		if _unsafe_water(next,limit):
			_set_state(c,"waiting","Floodwater")
			PlayerScript.swing(model,npc.prefix,0.0,0.0)
			return
		if _obstructed(p,next,model):
			_set_state(c,"waiting","Path blocked")
			PlayerScript.swing(model,npc.prefix,0.0,0.0)
			return
	_set_state(c, "evacuating")
	model.position = next
	model.rotation.y = lerp_angle(model.rotation.y, atan2(flat.x, flat.z), 1.0 - exp(-10.0 * delta))
	c.phase += delta * speed * 4.0
	PlayerScript.swing(model, npc.prefix, c.phase, 0.65)


# Local bounded obstacle detour; no teleporting or marking a blocked citizen safe.
func _water_path_clear(a: Vector3,b: Vector3,limit: float) -> bool:
	var prior := float(street.water_depth_at(a))
	var steps := maxi(1,ceili(a.distance_to(b)/0.25))
	for j in range(1,steps+1):
		var at := a.lerp(b,float(j)/steps)
		at.y = _ground_height(at,at.y)
		var depth := float(street.water_depth_at(at))
		# Permit gradual escape from already flooded ground, never worsening exposure.
		if depth>limit and (street.chapter_mode or depth>prior+0.0005):
			return false
		prior = depth
	return true

func _try_detour(c: Dictionary,p: Vector3,target: Vector3,limit: float) -> bool:
	var route: Array = c.route
	if route.size()>=24:
		return false
	var model: Node3D = c.npc.node
	var flat := Vector3(target.x-p.x,0,target.z-p.z)
	if flat.length()<0.4:
		return false
	var heading := flat.normalized()
	var right := Vector3(-heading.z,0,heading.x)
	for offset in [0.85,-0.85,1.35,-1.35,1.8,-1.8]:
		for forward in [2.0,3.5]:
			var a: Vector3 = p+right*float(offset)
			var b: Vector3 = p+heading*minf(float(forward),flat.length())+right*float(offset)
			# Do not detour into traffic lanes or house plots; keep to existing street margin.
			if absf(a.z)<3.65 or absf(a.z)>6.25 or absf(b.z)<3.65 or absf(b.z)>6.25:
				continue
			a.y = _ground_height(a,p.y)
			b.y = _ground_height(b,a.y)
			if _obstructed(p,a,model) or _obstructed(a,b,model):
				continue
			if not _water_path_clear(p,a,limit) or not _water_path_clear(a,b,limit):
				continue
			# Only insert a detour if a rejoin point ahead is accessible, rather than oscillating.
			var rejoin := p+heading*minf(float(forward),flat.length())
			rejoin.y = _ground_height(rejoin,b.y)
			if _obstructed(b,rejoin,model) or not _water_path_clear(b,rejoin,limit):
				continue
			var index: int = c.waypoint
			route.insert(index,rejoin)
			route.insert(index,b)
			route.insert(index,a)
			print("NPC_DETOUR ",c.npc.prefix," via ",a," ",b," -> ",rejoin)
			return true
	return false

func _set_state(c: Dictionary, state: String, reason := "") -> void:
	if c.state == state and c.reason == reason:
		return
	c.state = state
	c.reason = reason
	var marker: Label3D = c.marker
	var who: String = "Kavya" if c.npc.prefix == "kavya" else ("Elder" if c.npc.prefix == "npc_elder" else "Citizen")
	marker.visible = state != "patrol"
	match state:
		"evacuating":
			marker.text = who + " • Evacuating"
			marker.modulate = Color(1.0, 0.82, 0.36)
		"waiting":
			marker.text = who + " • Waiting for help\n" + reason
			marker.modulate = Color(1.0, 0.44, 0.34)
		"safe":
			marker.text = who + " • Safe\n" + str(c.destination)
			marker.modulate = Color(0.48, 1.0, 0.65)
	print("NPC_STATE ", c.npc.prefix, " ", state, " ", reason)


## Non-graphic recovery reaction after a verified physics contact. No injury simulation.
func vehicle_contact(collider: Node) -> void:
	if collider == null:
		return
	for c in citizens:
		if collider.get_parent() != c.npc.node:
			continue
		c.impact_left = 2.5
		var marker: Label3D = c.marker
		marker.visible = true
		marker.text = "Citizen — recovering"
		marker.modulate = Color(1.0,0.68,0.32)
		return

func _update_status() -> void:
	if street.chapter_mode:
		if is_instance_valid(_status):
			_status.hide()
		return
	if not _alerted:
		return
	var totals := counts()
	var line := "Evacuation: %d safe • %d moving • %d waiting" % [totals.safe, totals.evacuating, totals.waiting]
	if line != _last_counts:
		_last_counts = line
		print(line)
		if is_instance_valid(_status):
			_status.text = line
			_status.show()
