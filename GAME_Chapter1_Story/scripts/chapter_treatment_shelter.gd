extends Node3D
## Built as part of the actual treatment construction, not an extra decorative plant.
var chapter: Node
var gates: Array[Dictionary] = []
var metal := Color(0.37,0.43,0.45)
var roof_color := Color(0.67,0.73,0.75)

func setup(c: Node) -> void:
	chapter = c

func _box(p: Vector3,s: Vector3,tint: Color,solid: bool = false) -> Node3D:
	return chapter._box(self,p,s,tint,solid)

func _roof(p: Vector3,s: Vector3,tilt: float = 0.0) -> void:
	var panel := _box(p,s,roof_color,true)
	panel.rotation.z = tilt
	var rain_stop := GPUParticlesCollisionBox3D.new()
	rain_stop.size = s
	panel.add_child(rain_stop)

func add_stage(i: int) -> void:
	var z := 29.0+float(i)*13.0
	# Existing tanks are centered on x=85. Keep their west inspection aisle clear.
	_roof(Vector3(85,4.8,z),Vector3(15.6,0.26,11.6))
	for x in [78.0,92.0]:
		for offset in [-5.2,5.2]:
			_box(Vector3(x,2.3,z+offset),Vector3(0.30,4.6,0.30),metal,true)
	# Perimeter safety rails. Leave a genuine doorway in the west side.
	for off in [-3.45,3.45]:
		_box(Vector3(78,0.65,z+off),Vector3(0.17,1.3,3.5),metal,true)
	for off in [-5.2,5.2]:
		_box(Vector3(85,0.65,z+off),Vector3(13.8,1.3,0.16),metal,true)
	_box(Vector3(92,0.65,z),Vector3(0.17,1.3,10.4),metal,true)
	# Sliding inspection gate across the clear 3.4 m gap. Opens alongside the fence.
	var gate := _box(Vector3(78,1.05,z),Vector3(0.15,2.1,3.2),Color(0.23,0.36,0.39),true)
	var shape := gate.get_child(1).get_child(0) as CollisionShape3D
	for k in range(7):
		var strip: Node3D = chapter._box(gate,Vector3(-0.10,0,-1.35+k*0.45),Vector3(0.05,1.8,0.06),Color(0.69,0.75,0.74))
	gates.append({"gate":gate,"shape":shape,"z":z,"open":false,"id":i,"moving":false})
	var sign := Label3D.new()
	sign.position = Vector3(77.8,2.7,z)
	sign.text = ["SCREENING","SEDIMENTATION","MEDIA FILTRATION"][i]+"\n[G] Inspection gate"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 35
	sign.pixel_size = 0.008
	add_child(sign)
	# Local service light, kept above the inspection walkway.
	var light := OmniLight3D.new()
	light.position = Vector3(79.6,3.8,z)
	light.light_color = Color(0.88,0.96,1.0)
	light.light_energy = 1.3
	light.omni_range = 8.0
	add_child(light)

func finish_basin() -> void:
	# Full 60 x 50 m basin canopy: two pitched roof halves, exterior supports,
	# unobstructed storage volume and gutter collection separate from the lake.
	var angle := atan2(2.5,33.0)
	var length := sqrt(33.0*33.0+2.5*2.5)
	_roof(Vector3(15.5,7.75,60),Vector3(length,0.28,54),angle)
	_roof(Vector3(48.5,7.75,60),Vector3(length,0.28,54),-angle)
	for z in [35.0,45.0,55.0,65.0,75.0,85.0]:
		_box(Vector3(32,6.45,z),Vector3(64.6,0.30,0.24),metal)
	for x in [-0.2,64.2]:
		for z in [35.0,45.0,55.0,65.0,75.0,85.0]:
			_box(Vector3(x,3.2,z),Vector3(0.35,6.4,0.35),metal,true)
		_box(Vector3(x,6.38,60),Vector3(0.60,0.32,54),metal)
	# Roof gutters discharge outside the basin; the modeled aggregate catchment runoff
	# still goes through the existing treatment train. No direct-rain volume is added.
	for z in [34.0,86.0]:
		_box(Vector3(64.2,3.0,z),Vector3(0.20,6.0,0.20),Color(0.23,0.30,0.31))
	_box(Vector3(64.2,0.08,60),Vector3(0.28,0.16,54),metal)
	var sign := Label3D.new()
	sign.text = "COVERED STORMWATER STORAGE\nTreated inflow only • roof drainage separate"
	sign.position = Vector3(66,3.0,82)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 36
	sign.pixel_size = 0.008
	add_child(sign)

func gate_action() -> bool:
	var player_pos: Vector3 = chapter.street.player.global_position
	for i in range(gates.size()):
		var entry: Dictionary = gates[i]
		var at := Vector3(78,0,float(entry.z))
		if Vector2(player_pos.x-at.x,player_pos.z-at.z).length()>3.0:
			continue
		if bool(entry.open) and absf(player_pos.x-78.0)<0.85 and absf(player_pos.z-float(entry.z))<1.8:
			chapter._set_notice("Step clear of the gate before closing it.")
			return true
		if bool(entry.moving):
			return true
		var opening := not bool(entry.open)
		entry.moving = true
		entry.open = opening
		var gate: Node3D = entry.gate
		var shape: CollisionShape3D = entry.shape
		shape.set_deferred("disabled",true)
		var tween := create_tween()
		tween.tween_property(gate,"position:z",float(entry.z)+(3.35 if opening else 0.0),0.45)
		tween.tween_callback(func():
			entry.moving = false
			shape.set_deferred("disabled",opening))
		chapter._set_notice("Gate open • enter the inspection aisle [I]" if opening else "Gate closed")
		return true
	return false

func inspect() -> bool:
	var p: Vector3 = chapter.street.player.global_position
	for entry in gates:
		if absf(p.x-79.5)>2.7 or absf(p.z-float(entry.z))>4.5:
			continue
		var load_kg: float = chapter.treated_m3*chapter.SEDIMENT_IN
		var screen: float = load_kg*chapter.SCREEN_CAPTURE
		var settled: float = (load_kg-screen)*chapter.SETTLE_CAPTURE
		var filtered: float = (load_kg-screen-settled)*chapter.FILTER_CAPTURE
		var i: int = entry.id
		var masses := [screen,settled,filtered]
		var name_: String = ["Debris screen","Sedimentation","Media filtration"][i]
		chapter._set_notice("%s • %.0f m³ processed • %.0f kg captured (sim.)" % [name_,chapter.treated_m3,masses[i]])
		return true
	return false
