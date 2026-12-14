extends Node
## Street soundscape. All sounds are synthesised by ART/scripts/make_sounds.py (no samples).
## Beds: rain, close patter, distant traffic. Positional: the moving auto's two-stroke engine
## (with doppler) and its horn, distant car horns. Events: thunder after lightning, wet/splashing
## footsteps, shovel scrapes, the cleared drain gurgling.

const DIR := "res://assets/audio/"
const AMBIENCE_BUS := "Ambience"
const SFX_BUS := "SFX"

var _street: Node3D
var _auto_engine: AudioStreamPlayer3D
var _auto_horn: AudioStreamPlayer3D
var _far_horn: AudioStreamPlayer3D
var _steps: Array[AudioStream] = []
var _splashes: Array[AudioStream] = []
var _scrapes: Array[AudioStream] = []
var _thunders: Array[AudioStream] = []
var _one_shot: AudioStreamPlayer
var _step_player: AudioStreamPlayer
var _horn_timer := 5.0
var _far_horn_timer := 9.0
var _beds := {}              # name -> [player, calm dB, storm dB]
var log_events := false
var indoor:=0.
var previous_k:=0.      # scripted runs print each sound with a timestamp


func _log(what: String) -> void:
	if log_events:
		print("SFX %-10s t=%.2f" % [what, _street._clock])


func setup(street: Node3D, auto: Node3D) -> void:
	_street = street
	_buses()
	_bed("rain_loop", -7.0, -1.5)
	_bed("rain_patter_loop", -9.0, -4.0)
	_bed("city_loop", -15.0, -24.0)          # the storm drowns out the traffic
	_auto_engine = _positional("auto_engine_loop", auto, -4.0, 7.0, true)
	_auto_engine.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	_auto_horn = _positional("auto_horn", auto, -9.0, 7.0, false)
	_far_horn = _positional("car_horn_distant", street, -6.0, 30.0, false)
	for k in 3:
		_steps.append(load(DIR + "step_wet_%d.wav" % (k + 1)))
	for k in 2:
		_splashes.append(load(DIR + "step_splash_%d.wav" % (k + 1)))
		_scrapes.append(load(DIR + "scrape_%d.wav" % (k + 1)))
		_thunders.append(load(DIR + "thunder_%d.wav" % (k + 1)))
	_one_shot = _flat(-3.0)
	_step_player = _flat(-8.0)
	_step_player.max_polyphony = 3


func _buses() -> void:
	var master := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master) == 0:       # a horn right next to you must not clip
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(master, lim)
	# created once per run; they outlive scene changes (Tab to the overview and back)
	if AudioServer.get_bus_index(AMBIENCE_BUS) == -1:
		AudioServer.add_bus()
		var a := AudioServer.bus_count - 1
		AudioServer.set_bus_name(a, AMBIENCE_BUS)
		AudioServer.set_bus_send(a, "Master")
	if AudioServer.get_bus_index(SFX_BUS) == -1:
		AudioServer.add_bus()
		var s := AudioServer.bus_count - 1
		AudioServer.set_bus_name(s, SFX_BUS)
		AudioServer.set_bus_send(s, "Master")
		var verb := AudioEffectReverb.new()       # hard house fronts either side: short slap
		verb.room_size = 0.35
		verb.damping = 0.6
		verb.wet = 0.12
		verb.dry = 1.0
		AudioServer.add_bus_effect(s, verb)


func _looped(name: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load(DIR + name + ".wav").duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(round(s.get_length() * s.mix_rate))
	return s


func _bed(name: String, db: float, storm_db: float) -> void:
	var p := AudioStreamPlayer.new()
	var rain_bed := name.begins_with("rain_")
	p.stream = _looped(name)
	p.volume_db = -80.0 if rain_bed else db
	p.bus = AMBIENCE_BUS
	p.autoplay = not rain_bed
	add_child(p)
	_beds[name] = [p, db, storm_db]


## 0 = dry, 1 = cloudburst. Rain beds stop at zero; city ambience continues.
func set_intensity(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	previous_k=k
	for name in _beds:
		var b: Array = _beds[name]
		var p: AudioStreamPlayer = b[0]
		if name.begins_with("rain_"):
			if k <= 0.001:
				p.volume_db = -80.0
				if p.playing:
					p.stop()
			else:
				p.volume_db = lerpf(b[1], b[2], k) + linear_to_db(k)-indoor*(3. if "patter" in name else 13.)
				if not p.playing:
					p.play()
		else:
			p.volume_db = lerpf(b[1], b[2], k)-indoor*12.


func _flat(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	p.bus = SFX_BUS
	add_child(p)
	return p


func _positional(name: String, parent: Node, db: float, unit: float, loop: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _looped(name) if loop else load(DIR + name + ".wav")
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = 90.0
	p.bus = SFX_BUS
	p.attenuation_filter_cutoff_hz = 3500.0   # far sounds lose their top end
	p.attenuation_filter_db = -18.0
	parent.add_child(p)
	if loop:
		p.autoplay = true
	return p


# ------------------------------------------------------------------ events

func thunder(delay: float) -> void:
	# a node-bound tween, not a SceneTreeTimer: a timer still pending at quit leaks its callable
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(func():
		# A scheduled thunder sound must not start after the storm has ended.
		if _street.rain_intensity < 0.5:
			return
		_one_shot.stream = _thunders.pick_random()
		_one_shot.volume_db = randf_range(-6.0, 0.0) - delay * 2.0   # later = further away = quieter
		_one_shot.pitch_scale = randf_range(0.85, 1.05)
		_one_shot.play()
		_log("thunder"))


func footstep(in_water: bool) -> void:
	_step_player.stream = (_splashes if in_water else _steps).pick_random()
	_step_player.pitch_scale = randf_range(0.9, 1.12)
	_step_player.volume_db = -5.0 if in_water else -9.0
	if not in_water:
		var at:Vector3=_street.player.global_position
		var mud:float=_street.get_meta("street_silt",0.)
		if at.z>35. and at.x>=2. and at.x<65.:mud=maxf(mud,.65)
		_step_player.pitch_scale*=lerpf(1.09 if absf(at.z)>3.62 else .95,.72,mud)
		if mud>.35:_step_player.stream=_scrapes.pick_random()
		if at.y>28.:_step_player.volume_db-=5.
	_step_player.play()
	_log("splash" if in_water else "step")


func scrape() -> void:
	_step_player.stream = _scrapes.pick_random()
	_step_player.pitch_scale = randf_range(0.92, 1.08)
	_step_player.volume_db = -4.0
	_step_player.play()
	_log("scrape")


func gurgle(at: Vector3) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(DIR + "drain_gurgle.wav")
	p.unit_size = 5.0
	p.bus = SFX_BUS
	p.position = at
	_street.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	_log("gurgle")


func _process(delta: float) -> void:
	if _auto_engine == null:
		return
	var listener: Vector3 = _street.player.global_position
	var eye:=get_viewport().get_camera_3d()
	var before:=indoor
	indoor=move_toward(indoor,1. if eye!=null and eye.global_position.z>120 and eye.global_position.y>30 else 0.,delta*3)
	if before!=indoor:set_intensity(previous_k)
	# the auto honks at people and puddles when it's near the player
	_horn_timer -= delta
	if _horn_timer <= 0.0:
		_horn_timer = randf_range(4.0, 11.0)
		if _auto_horn.global_position.distance_to(listener) < 30.0:
			_auto_horn.pitch_scale = randf_range(0.97, 1.03)
			_auto_horn.play()
			_log("auto_horn")
	# somebody leaning on a horn a couple of streets away
	_far_horn_timer -= delta
	if _far_horn_timer <= 0.0:
		_far_horn_timer = randf_range(7.0, 18.0)
		var side := -1.0 if randf() < 0.5 else 1.0
		_far_horn.position = listener + Vector3(randf_range(-45, 45), 2.0, side * randf_range(25, 45))
		_far_horn.pitch_scale = randf_range(0.9, 1.1)
		_far_horn.play()
		_log("far_horn")
