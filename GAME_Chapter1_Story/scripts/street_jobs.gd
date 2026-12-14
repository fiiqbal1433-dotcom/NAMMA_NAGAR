extends Node
## Street interventions. Each is a physical job at one spot on the street, and each spot maps to
## one ward action on one tile of ward road row 18 (the street). Finishing a job calls the real
## ward.place(), the AI re-scores, and the floodwater follows the new risk. The five jobs cost
## Rs 10.5L against a Day 3 budget of Rs 10L, so the player has to choose.
##
## Measured on the street's five flood tiles (fallback rule, Day 3, 2026-12-08):
##   base 0.83 | desilt alone 0.59, waste 0.77, sandbag 0.69, garden 0.66, paving 0.76
##   waste after desilt drops 0.59 -> 0.47: garbage matters once the drain can carry water.

const Ward := preload("res://scripts/ward.gd")
const RANGE := 2.6
const ROW := 18                     # the street's ward road row (street.gd WARD_ROW)

## pos: where the player stands; look: what they face while working.
const SITES := [
	{"id": "desilt", "tile": 11, "pos": Vector3(-11.2, 0.25, -5.0), "look": Vector3(-12, 0, -3.9),
		"title": "Clear the blocked drain", "doing": "Clearing silt and plastic", "secs": 3.0},
	{"id": "waste", "tile": 12, "pos": Vector3(-6.0, 0.25, -4.9), "look": Vector3(-6.0, 0, -5.8),
		"title": "Clear the garbage heap", "doing": "Bagging the garbage", "secs": 2.5},
	{"id": "sandbag", "tile": 9, "pos": Vector3(-17.5, 0.25, 4.8), "look": Vector3(-17.5, 0, 6.4),
		"title": "Sandbag the apartment gate", "doing": "Stacking sandbags", "secs": 2.5},
	{"id": "garden", "tile": 13, "pos": Vector3(-1.5, 0.25, 4.7), "look": Vector3(-1.5, 0, 5.6),
		"title": "Dig a rain garden in the verge", "doing": "Digging and planting", "secs": 4.0},
	{"id": "paving", "tile": 10, "pos": Vector3(-15.2, 0.25, -4.8), "look": Vector3(-15.2, 0, -5.6),
		"title": "Relay the footpath with permeable pavers", "doing": "Laying pavers", "secs": 3.5},
]
const WASTE_PILE := Vector3(-6.0, 0.25, -5.8)

var street: Node3D
var done := {}                      # id -> true
var enabled := true                 # false during the storm and the night report
var _built := {}                    # id -> nodes the job put on the street (undone when it wears off)
var _markers := {}                  # id -> Node3D
var _active := {}                   # the site being worked on
var _left := 0.0
var _pending := {}                  # {title, before}: result line waits for the AI's new risk
var _queue: Array = []              # scripted runs: [[id, time], ...]
var _waste_node: Node3D
var _prompt: Label
var _result: Label


func setup(s: Node3D, prompt: Label, result: Label, script_jobs: String) -> void:
	street = s
	_prompt = prompt
	_result = result
	_waste_node = street._part("trash_pile", WASTE_PILE)
	for site in SITES:
		_markers[site.id] = _marker(site)
	for item in script_jobs.split(",", false):          # "desilt@6,waste@10"
		_queue.append([item.get_slice("@", 0), item.get_slice("@", 1).to_float()])


func _cost(id: String) -> float:
	return Ward.ACTIONS[id].cost


func _marker(site: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = site.look + Vector3(0, 0.27, 0)
	street.add_child(root)
	var col: Color = Ward.ACTIONS[site.id].color
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.62
	ring.mesh = torus
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.8
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(1, 0.15, 1)
	ring.name = "Ring"
	root.add_child(ring)
	var tag := Label3D.new()
	tag.text = "%s · ₹%.1fL" % [Ward.ACTIONS[site.id].name, _cost(site.id)]
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.0045
	tag.font_size = 40
	tag.outline_size = 10
	tag.modulate = col.lightened(0.35)
	tag.position.y = 2.8 if site.id == "paving" else 2.1   # paving sits next to the drain: stagger labels
	tag.name = "Tag"
	root.add_child(tag)
	return root


func _nearest() -> Dictionary:
	var p: Vector3 = street.player.global_position
	var best := {}
	var best_d := RANGE
	for site in SITES:
		if done.has(site.id):
			continue
		var d := Vector2(p.x - site.pos.x, p.z - site.pos.z).length()
		if d < best_d:
			best_d = d
			best = site
	return best


func show_markers(on: bool) -> void:
	for id in _markers:
		if is_instance_valid(_markers[id]):
			_markers[id].visible = on


func clear_result() -> void:
	_result.text = ""


func idle() -> bool:
	return _active.is_empty()


func try_interact(scripted_id := "") -> void:
	if not _active.is_empty() or not enabled:
		return
	var site := _nearest()
	if scripted_id != "":
		for s in SITES:
			if s.id == scripted_id and not done.has(s.id):
				site = s
				street.player.global_position = s.pos + Vector3(0, 0.05, 0)   # dev runs: walk over
	if site.is_empty():
		return
	if street.ward.budget < _cost(site.id) - 0.001:
		_show_result("Not enough ward budget for %s (needs ₹%.1fL, ₹%.1fL left)." % [
				Ward.ACTIONS[site.id].name, _cost(site.id), street.ward.budget], Color(1, 0.7, 0.5))
		return
	_active = site
	_left = site.secs
	street.player.busy = true
	street.player.face_target = site.look


func tick(delta: float) -> void:
	for item in _queue.duplicate():
		if street._clock >= item[1]:
			_queue.erase(item)
			try_interact(item[0])
	for id in _markers:                                    # gentle pulse on open sites
		if not done.has(id):
			var k := 1.0 + 0.08 * sin(street._clock * 3.0 + id.length())
			_markers[id].get_node("Ring").scale = Vector3(k, 0.15, k)
	if not enabled:
		_prompt.visible = false
		return
	if _active.is_empty():
		var near := _nearest()
		_prompt.visible = not near.is_empty()
		if not near.is_empty():
			_prompt.text = "[E]  %s   (₹%.1fL)" % [near.title, _cost(near.id)]
		return
	_left -= delta
	_prompt.visible = true
	_prompt.text = "%s...  %d%%" % [_active.doing, int(100.0 * (1.0 - _left / _active.secs))]
	if _left > 0.0:
		return
	_finish(_active)
	_active = {}
	street.player.busy = false


func _finish(site: Dictionary) -> void:
	done[site.id] = true
	call("_after_" + site.id)
	var marker: Node3D = _markers[site.id]
	marker.get_node("Tag").text = "✓ " + Ward.ACTIONS[site.id].name
	var t := street.create_tween()
	t.tween_interval(3.0)
	t.tween_property(marker, "scale", Vector3(0.01, 0.01, 0.01), 0.6)
	t.tween_callback(marker.queue_free)
	var err: String = street.ward.place(site.id, site.tile, ROW)
	if err != "":
		_show_result(err, Color(1, 0.7, 0.5))
		return
	_pending = {"title": Ward.ACTIONS[site.id].name, "before": street.risk_here}
	street.ai.request_risk(street.ward)


## Called by street.gd whenever the AI returns a new risk for the stretch.
func on_risk(risk: float) -> void:
	if _pending.is_empty():
		return
	var names := []
	for site in SITES:
		if done.has(site.id):
			names.append(Ward.ACTIONS[site.id].name)
	_show_result("%s: risk %d%% -> %d%%.   Done: %s" % [_pending.title, int(_pending.before * 100.0),
			int(risk * 100.0), ", ".join(names)], Color(0.6, 1.0, 0.7))
	_pending = {}


func _show_result(text: String, col: Color) -> void:
	if street._scripted():
		print("JOB_RESULT t=%.1f " % street._clock, text)
	_result.text = text
	_result.add_theme_color_override("font_color", col)


# ------------------------------------------------------------------ what each job changes on the street

func _after_desilt() -> void:
	var blocked: Node3D = street._blocked_node
	street._blocked_node = street._part("drain", blocked.position)
	blocked.queue_free()
	var heap: Node3D = street._part("trash_pile", Vector3(-13.2, 0.25, -5.6))
	heap.scale = Vector3(0.7, 0.7, 0.7)
	_keep("desilt", heap)
	street.audio.gurgle(Vector3(-12, 0.2, -3.9))


func _after_waste() -> void:
	var pile := _waste_node
	var t := street.create_tween()
	t.tween_property(pile, "scale", Vector3(0.05, 0.05, 0.05), 0.8).set_trans(Tween.TRANS_BACK)
	t.tween_callback(pile.queue_free)
	for k in 3:                                            # tied bags left for the BBMP truck
		var bag := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.22
		s.height = 0.5
		bag.mesh = s
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.06, 0.06, 0.07)
		m.roughness = 0.25
		bag.material_override = m
		bag.position = WASTE_PILE + Vector3(-0.9 + k * 0.42, 0.22, 0.35)
		street.add_child(bag)
		_keep("waste", bag)


func _after_sandbag() -> void:
	for k in 3:
		_keep("sandbag", street._part("sandbags", Vector3(-18.6 + k * 1.1, 0.25, 6.25), PI))


func _after_garden() -> void:
	var soil := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(2.8, 0.06, 1.3)
	soil.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.16, 0.1)
	m.roughness = 0.9
	soil.material_override = m
	soil.position = Vector3(-1.5, 0.24, 5.75)
	street.add_child(soil)
	for k in 5:
		var shrub: Node3D = street._part("tree_small", Vector3(-2.6 + k * 0.55, 0.27, 5.6 + 0.25 * (k % 2)), k * 1.3)
		shrub.scale = Vector3.ONE * (0.16 + 0.03 * (k % 3))


func _after_paving() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.62, 0.6, 0.55))
	for i in 64:
		for j in [0, 31, 32, 63]:                          # grass in the joints: water soaks through
			img.set_pixel(i, j, Color(0.25, 0.42, 0.2))
			img.set_pixel(j, i, Color(0.25, 0.42, 0.2))
	var tex := ImageTexture.create_from_image(img)
	var pavers := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(3.6, 0.02, 1.7)
	pavers.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = Vector3(7, 3.3, 1)
	m.roughness = 0.6
	pavers.material_override = m
	pavers.position = Vector3(-15.2, 0.262, -5.35)
	street.add_child(pavers)


# ------------------------------------------------------------------ overnight: temporary fixes wear off

func _keep(id: String, node: Node3D) -> void:
	if not _built.has(id):
		_built[id] = []
	_built[id].append(node)


## After ward.end_day(): any finished job whose ward action has expired reopens, and the street goes
## back to how it was (the drain silts up, garbage piles up again, the sandbags are gone).
## Returns the names of what wore off.
func new_day() -> Array:
	var worn := []
	for site in SITES:
		if not done.has(site.id):
			continue
		var still := false
		for a in street.ward.actions:
			if a.x == site.tile and a.z == ROW:
				still = true
		if still:
			continue
		done.erase(site.id)
		for n in _built.get(site.id, []):
			if is_instance_valid(n):
				n.queue_free()
		_built.erase(site.id)
		if has_method("_undo_" + site.id):
			call("_undo_" + site.id)
		if is_instance_valid(_markers.get(site.id)):
			_markers[site.id].queue_free()
		_markers[site.id] = _marker(site)
		worn.append(Ward.ACTIONS[site.id].name)
	return worn


func _undo_desilt() -> void:
	var clean: Node3D = street._blocked_node
	street._blocked_node = street._part("drain_blocked", clean.position)
	clean.queue_free()


func _undo_waste() -> void:
	_waste_node = street._part("trash_pile", WASTE_PILE)
