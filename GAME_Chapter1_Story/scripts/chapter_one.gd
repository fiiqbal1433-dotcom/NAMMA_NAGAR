extends "res://scripts/street_day.gd"
## Chapter 1: playable, deterministic comparison of two identical game storms.
## Volumes are gameplay approximations, not a calibrated hydraulic model.
const Grid := preload("res://scripts/monsoon_grid.gd")
var grid := Grid.new()
var hydro_clock := 0.0
var retreat_ticks := 0
var pump_ticks := 0
var worst_balance := 0.0
var first_network := {}
var warned := false
var service_at := -1.0
var discharge_rate := 0.0
var spill_rate := 0.0
var first_legacy := false
var emergency_tool: Node3D
var saved_outcome := ""
var commissioning_pending := false
var built_stages := [false,false,false,false,false]
var proof_out := 0.0
var second_rain_end := {}
var valves: Array[Node3D] = []

var test_pulse := 0.0
var trial_peaks := {}
var trial_roads := {}
var current_roads := 0
var current_homes := 0
var current_peak := 0.0
var critical := 0
const AREA := 172.0 * 80.0
const BASIN_AREA := 60.0 * 50.0
const BASIN_DEPTH := 4.5
const CAPACITY := BASIN_AREA * BASIN_DEPTH
# 3 resource-balanced game designs; capacity/pipe flow are simulated, not field specifications.
const PLANS := [
	{"name":"Basic","depth":2.5,"dig_cost":5.0,"pipe_cost":3.0,"flow":300.0},
	{"name":"Balanced","depth":3.5,"dig_cost":8.0,"pipe_cost":4.0,"flow":380.0},
	{"name":"Maximum","depth":4.5,"dig_cost":11.0,"pipe_cost":5.0,"flow":460.0}]
var plan_index := 1
var plan_depth := 3.5
var plan_flow := 380.0
var plan_capacity := BASIN_AREA * 3.5
var build_spent := 0.0
var overflow_m3 := 0.0
var outlet_m3 := 0.0
var spillway_m3 := 0.0
var _spill_flow: MeshInstance3D
var _planner_file := ""
var _planner_result: Dictionary = {}
var _planner_poll := 0.0
var _basin_floor: Node3D
var _spoil: Array[Node3D] = []
var _vehicles: Array[Dictionary] = []
var _active: Dictionary = {}
var _saved_layer := 1
var _saved_mask := 3
var _blade_down := false
var _drive_stalled := false
var _outlet_flow: MeshInstance3D
var _test_vehicle := false
var _test_vehicle_phase := 0
var _test_dozer_done := false
const STORM_TIME := 42.0
const TRASH := [Vector3(-6,0.25,-4.9), Vector3(8,0.25,4.7), Vector3(25,0.25,-4.9), Vector3(42,0.25,4.9)]
const DRAINS := [Vector3(-12,0.25,-4.4), Vector3(4,0.25,4.4), Vector3(21,0.25,-4.4)]
const DIGS := [Vector3(67,0,43), Vector3(67,0,60), Vector3(67,0,77)]
# Each construction waypoint is outside the equipment footprint, in accessible service space.
const LINKS := [Vector3(72,0,12), Vector3(76,0,29), Vector3(76,0,42), Vector3(76,0,55), Vector3(-4.5,0,75)]
const LINK_NAMES := ["Connect village intake", "Build debris screen", "Build sedimentation tank", "Install media filter", "Connect controlled outlet"]
const TREATMENT_COST := 2.0 # lakh, mandatory allowance included in every plan
const TREATMENT_RATE := 420.0 # m3 per compressed simulation second, NOT engineering sizing
const SEDIMENT_IN := 0.15 # kg/m3, illustrative fixed influent load
const SCREEN_CAPTURE := 0.15
const SETTLE_CAPTURE := 0.65
const FILTER_CAPTURE := 0.70
var treatment_ready := false
var treated_m3 := 0.0
var captured_kg := 0.0
var residual_kg := 0.0
var _treatment_rate := 0.0
var _plant_label: Label3D
var _plant_rotor: Node3D
var _orbit_yaw := 0.0
var _orbit_pitch := 0.46
var _orbit_distance := 7.0
var _test_camera_orbit := false
var _build_preview: Node3D
var _build_duration := 3.0
var stage := "intro"
var _scenario_index := 0
var _budget_cap := -1.0
var _plan_revealed := false
var _manual_plan := -1
var _test_plan := 1
var _judge_demo := false
var _perf_label: Label
var _provenance_label: Label
var _perf_elapsed := 0.0
var _perf_frames: Dictionary = {"first_storm":[],"second_storm":[]}
var _last_safe := Vector3.INF
var _last_vehicle_safe := Vector3.INF
var _last_frame_us := 0
var _last_perf_stage := ""
var _last_frame_ms := 0.0
var _stuck_below := 0.0
var _stall_events := 0
var _first_balance := 0.0
var _first_runoff := 0.0
var _first_village := 0.0
var _first_discharge := 0.0
var _chapter_time := 0.0
var _second_checkpoint: Dictionary = {}
var _second_attempt := 1
var _retry_requested := false
var _test_retry_reference: Dictionary = {}
var _first_storm_wall_s := -1.0
var _first_visible_rain_wall_s := -1.0
var _first_flood_wall_s := -1.0
var _first_flood_game_s := -1.0
var _cleanup_started_s := -1.0
var _cue_player: AudioStreamPlayer
var _task_cue: AudioStreamWAV
var _stage_cue: AudioStreamWAV
var _first_storm_time := -1.0
var _second_peak_village := 0.0
var _first_peak_village := 0.0
var _chosen_recommendation := -1
var village_m3 := 0.0
var basin_m3 := 0.0
var runoff_m3 := 0.0
var discharge_m3 := 0.0
var first_peak := 0.0
var second_peak := 0.0
var stored_peak := 0.0
var repairs := 0
var collected := 0
var excavated := 0
var connected := 0
var storm_no := 0
var _sites: Array[Dictionary] = []
var _covers: Array[Node3D] = []
var _basin: MeshInstance3D
var _dozer: CharacterBody3D
var _blade: Node3D
var _dig_dust: CPUParticles3D
var _driving := false
var _dig_left := 0.0
var _job_left := 0.0
var _job_index := -1
var _camera: Camera3D
var _cinema: CanvasLayer
var _subtitle: Label
var _cinema_title: Label
var _cinema_progress: ProgressBar
var _plant_indicators: Array[StandardMaterial3D] = []
var _plant_status: Array[Label3D] = []
var _earth_material: StandardMaterial3D
var _dozer_sound: AudioStreamPlayer3D
var _pump_sound: AudioStreamPlayer3D
var _cut: Array = []
var _cut_elapsed := 0.0
var _cut_duration := 0.0
var _cut_end := ""
var _saved_input := true
var _flow_meshes: Array[MeshInstance3D] = []
var _track_treads: Array[Node3D] = []
var _pending_toggle := false
var _notice := ""
var _notice_left := 0.0
var _hud_timer := 0.0
var _phase_elapsed := 0.0
var _drive_speed := 0.0
var _manual_headlights := false
var _lamp_brake := false
var _lamp_reverse := false
var _car_lamp_materials: Dictionary = {}
var _vehicle_steering_wheel: Node3D
var _vehicle_lights_ready := false
var _test_mode := false
var _test_elapsed := 0.0
var _finished_test := false
var _scene_root: Node3D
const ChapterMap := preload("res://scripts/chapter_map.gd")
var _map: ChapterMap
const ChapterNavigation := preload("res://frontage/route.gd")
var speech
const ChapterShelter := preload("res://scripts/chapter_treatment_shelter.gd")
var _nav: ChapterNavigation
var _shelter: ChapterShelter
var _mount_left := 0.0
var _mount_from := Vector3.ZERO
var _disaster_shown := false
var _recovery_left := 0.0
var _first_local_peak := 0.0
var _second_local_peak := 0.0
var _first_roads := 0
var _second_roads := 0
var _first_homes := 0
var _second_homes := 0
var _road_samples: Array[Vector3] = []
var _home_samples: Array[Vector3] = []
var _ai_pid := -1
var _cut_shot := -1
var _narration_voice := ""
var _selected_ai_prediction := -1.0
var _selected_ai_recommendation := -1
var _planning_saved_input := true
var _planner_peaks: Array[float] = []
var _test_local_depth := false
var _objective_panel: PanelContainer
var _objective_title: Label
var _objective_body: Label
var _objective_hint: Label
var _objective_progress: ProgressBar
var _impact_until: Dictionary = {}
var _citizen_contacts := 0
var _vehicle_contacts := 0
var _object_contacts := 0
var _test_jump_state := 0
var _test_jump_ticks := 0
var _test_jump_start := 0.0
var _test_jump_done := false

func setup(s: Node3D, layer: CanvasLayer, storm_at: String, advance_at: String, length: float) -> void:
	super.setup(s, layer, "", "", length)
	_test_mode = "--chapter-test" in OS.get_cmdline_user_args()
	_judge_demo = "--judge-demo" in OS.get_cmdline_user_args() and not _test_mode
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--chapter-plan=") and _test_mode:
			_test_plan = clampi(arg.get_slice("=",1).to_int()-1,0,2)
	grid.build()
	street.water.material_override.set_shader_parameter("basis_grid",grid.texture)
	street.jobs.enabled = false
	street.jobs.show_markers(false)
	street.jobs.clear_result()
	_card.visible = false
	_card.visibility_changed.connect(_card_visibility)
	street.set_rain_intensity(0.0)
	street.set_water_now(-0.12)
	_scene_root = Node3D.new()
	_scene_root.name = "ChapterOneWorld"
	street.add_child(_scene_root)
	_build_site()
	_build_detention_garden()
	_build_fence()
	_rescue_make_room()
	_make_feedback()
	_shelter = ChapterShelter.new()
	_scene_root.add_child(_shelter)
	_shelter.setup(self)
	_make_camera()
	_make_map()
	_make_objective_panel()
	_make_diagnostics()
	_nav = ChapterNavigation.new()
	street._hud_root.add_child(_nav)
	_nav.setup(street,self)
	speech = preload("res://frontage/dialogue.gd").new()
	var captions:=CanvasLayer.new()
	captions.name="ChapterSpeech"
	captions.layer=_cinema.layer+1
	street.add_child(captions)
	captions.add_child(speech)
	speech.bind(self)
	_objective_panel.modulate.a = 0.0
	street._hud_missions.get_parent().modulate.a = 0.0
	street._hud_ai.get_parent().modulate.a = 0.0
	_brief.get_parent().modulate.a = 0.0
	_brief.get_parent().add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_brief.add_theme_font_size_override("font_size",16)
	_brief.add_theme_color_override("font_outline_color",Color(0,0,0,0.90))
	_brief.add_theme_constant_override("outline_size",5)
	var pause_menu := preload("res://scripts/chapter_pause.gd").new()
	street.add_child(pause_menu)
	pause_menu.setup(street,self)
	for x in range(-55, 96, 15):
		_road_samples.append(Vector3(x,0,0))
	for z in [-35.0,-24.0,-13.0]:
		_road_samples.append(Vector3(88,0,z))
	for x in [-45.0,-20.0,0.0,25.0,50.0]:
		_road_samples.append(Vector3(x,0,18.8))
		_road_samples.append(Vector3(x,0,-18.8))
	for z in [-5.0,5.0]:
		for x in [-25.0,-14.0,-5.0,5.0,15.0,25.0]:
			_home_samples.append(Vector3(x,0.25,z))
	for plan in PLANS:
		_planner_peaks.append(_preview(plan))
	if not _test_mode and ProjectSettings.get_setting("audio/general/text_to_speech",false) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices := DisplayServer.tts_get_voices_for_language("en")
		if not voices.is_empty():
			_narration_voice = voices[0]
	_register_parked()
	_setup_vehicle_lights()
	_story_setup()
	_story_configure_slots()
	if _judge_demo:
		collected = TRASH.size()
		street.ward.place("waste",12,18)
		stage = "cleanup"
		_weather_warned = true
		_start_chapter_storm(1)
		print("STORY_JUDGE_DEMO simulated first storm; player tasks omitted in guided demo")
		return
	_setup_trash()
	_show_brief()
	_story_intro()
	if get_tree().has_meta("namma_story_load"):
		_story_restore.call_deferred()
	print("CHAPTER_ONE_READY v9 dry=", not street.rain.emitting and not street.water.visible)

func _card_visibility() -> void:
	# Keep the game HUD clear of both the planning and results panels.
	var show_world := not _card.visible
	if not show_world and is_instance_valid(_objective_panel):
		_objective_panel.hide()
	street._hud_missions.get_parent().visible = show_world
	street._hud_ai.get_parent().visible = show_world
	if is_instance_valid(_nav) and not show_world:
		_nav.hide()
	elif is_instance_valid(_nav):
		_nav.show()

func _show_brief() -> void:
	if _brief == null:
		return

	var foot: Vector3 = street.player.global_position
	if not street.player.is_on_floor() and absf(foot.z)<4.0:
		foot.y = 0.0
	var local_depth: float = street.water_depth_at(foot)
	if stage == "boat_rescue" and is_instance_valid(_rescue_boat):
		local_depth = street.chapter_surface_at(_rescue_boat.global_position)
	if not _active.is_empty():
		local_depth = _vehicle_depth(_active)
	_brief.text = "CHAPTER 1  •  BEFORE THE NEXT RAIN\nWater here: %.0f cm  |  Basin: %.0f%%\nBudget: ₹%.1fL  |  Construction: ₹%.1fL" % [local_depth*100.0,100.0*basin_m3/maxf(plan_capacity,1.0),street.ward.budget,build_spent]
	if not _active.is_empty():
		var vehicle_body: CharacterBody3D = _active.body
		var actual := vehicle_body.get_real_velocity()
		var actual_kmh := Vector2(actual.x,actual.z).length()*3.6
		_brief.text += "\n%s · %s · %.0f km/h · limit %.0f cm\nVehicle condition: %.0f%% · [L] lights %s" % [_active.kind,"STALLED" if _drive_stalled else "Drive",actual_kmh,float(_active.limit)*100.0,100.0*float(vehicle_body.get_meta("chapter_condition",1.0)),"ON" if _manual_headlights or street.rain_intensity>0.12 else "OFF"]
	if treatment_ready:
		_brief.text += "\nTreatment: %.0f m³ processed · %.0f kg sediment captured (sim.)" % [treated_m3,captured_kg]
	_account()
	_brief.text += "\nCommunity safety: %d/100" % _safety_score()
	if storm_no>0 and stage not in ["planning","ending","explore"]:
		var counts := _census()
		_brief.text += "\nInside %d • waiting %d • aboard %d • received %d" % [counts.get("sheltered",0),counts.get("awaiting",0)+counts.get("boarding",0),counts.get("aboard",0),counts.get("delivered",0)+counts.get("aided",0)+counts.get("received",0)]
		if stage=="boat_rescue":
			_brief.text += "\nEast crew  •  "+("Shelter reached" if east_leg==8 else ("Returning" if east_leg>=4 else ("At east steps" if east_time>0 else "Responding")))
		if counts.get("unaccounted",0)+counts.get("exposed",0)>0:
			_brief.text += "\nResponse needed %d" % (counts.get("unaccounted",0)+counts.get("exposed",0))
	_brief.get_parent().visible = true

func advance() -> void:
	if stage == "planning" and not _plan_revealed:
		_set_notice("Choose a plan with 1, 2 or 3 first.")
		return
	if not _cut.is_empty():
		_end_cut()
	elif stage == "planning":
		_commit_plan()
	elif stage == "ending":
		get_tree().reload_current_scene()

func _apply_light(k: float) -> void:
	super._apply_light(k)
	street.chapter_visual_light(k)

func key(code: int) -> void:
	if code==KEY_F9 and not _test_mode and not _judge_demo:
		_story_request_load(false)
		return
	if stage=="ending" and _cut.is_empty():
		if code==KEY_TAB:
			_report_page = 1-_report_page
			_story_report_page()
			return
		if code==KEY_Y and not _judge_demo:
			_story_request_load(true)
			return
	if code == KEY_TAB and stage not in ["planning","ending"] and _cut.is_empty():
		_map.hide()
		_nav.toggle_tasks()
		return
	if is_instance_valid(_nav) and _nav.opened and code == KEY_H:
		_nav.close_map()
	if _map.visible and code in [KEY_1,KEY_2,KEY_3]:
		_map.selected = code-KEY_1
		return
	if commissioning_pending and code==KEY_E and _cut.is_empty():
		if _driving:
			_set_notice("Park and step out before authorizing the test.")
			return
		_start_chapter_storm(2)
		return
	if code==KEY_N and stage=="second_storm" and warned and service_at<0:
		service_at = _phase_elapsed
		_set_notice("Operations desk • Trained crew cycling the remote screen rake.")
		return
	if code == KEY_F6:
		_set_notice("Graphics: " + street.cycle_graphics_profile())
		return
	if code == KEY_R and stage == "ending" and _cut.is_empty() and not _second_checkpoint.is_empty():
		_retry_requested = true
		return
	if code == KEY_F3:
		_perf_label.visible = not _perf_label.visible
		return
	if code == KEY_F4:
		_provenance_label.visible = not _provenance_label.visible
		return
	if code == KEY_ENTER or code == KEY_KP_ENTER:
		advance()
		return
	if code == KEY_J and _cut.is_empty():
		if stage == "ending":
			stage = "explore"
			_card.hide()
			street.player.accept_input = not _driving
			street.player.set_physics_process(not _driving)
			if _driving:
				_camera.make_current()
			else:
				street.player.camera.make_current()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_set_notice("Explore the completed site. G: gates • I: inspect • J: report.")
			return
		elif stage == "explore":
			stage = "ending"
			street.player.accept_input = false
			street.player.set_physics_process(false)
			_card.show()
			return
	if not _cut.is_empty() or stage == "ending":
		return
	if stage == "first_storm" and _disaster_shown:
		return
	if stage=="boat_rescue" and code in [KEY_H,KEY_TAB]:
		_map.visible = not _map.visible
		return
	if stage in ["rescue_house","boat_rescue"]:
		if code == KEY_E:
			_rescue_interact()
		elif code == KEY_M and stage == "boat_rescue":
			_map.hide()
			_nav.toggle_map()
		return
	if code == KEY_M and stage != "planning":
		if _job_left>0.0 or _dig_left>0.0 or _mount_left>0.0:
			return
		_map.hide()
		_nav.toggle_map()
		return
	if (code == KEY_H or code == KEY_TAB) and stage != "planning":
		_map.visible = not _map.visible
		_map.queue_redraw()
		return
	if stage == "planning":
		if code in [KEY_1, KEY_2, KEY_3]:
			plan_index = code - KEY_1
			if not _plan_revealed:
				_manual_plan = plan_index
				_start_basin_ai()
			_plan_revealed = true
			_show_plan()
		elif code == KEY_R:
			_scenario_index = (_scenario_index+1)%3
			_show_plan()
		elif code==KEY_G and _project_funding==0.0 and street.ward.budget<19.0:
			_project_funding = minf(2.0,19.0-street.ward.budget)
			street.ward.budget += _project_funding
			_show_plan()
		elif code in [KEY_MINUS,KEY_EQUAL]:
			_budget_cap = clampf(_effective_budget()+(1.0 if code == KEY_EQUAL else -1.0),0.0,street.ward.budget)
			_show_plan()
		return
	if stage == "first_storm" and _disaster_shown:
		return
	if code == KEY_F:
		_pending_toggle = true
	elif code == KEY_L and _driving:
		_manual_headlights = not _manual_headlights
		_update_vehicle_lights()
		_set_notice("Headlights on" if _manual_headlights or street.rain_intensity>0.12 else "Headlights off")
	elif code == KEY_B and _driving and _active.get("kind","") == "Bulldozer" and _dig_left <= 0.0:
		_blade_down = not _blade_down
		create_tween().tween_property(_blade,"position:y",0.22 if _blade_down else 0.68,0.30)
	elif code == KEY_G:
		if _site_gate_action():
			return
		if not _driving and _shelter.gate_action():
			return
		_set_notice("Approach the service entrance or a treatment inspection gate [G].")
	elif code == KEY_I and not _driving:
		if not _shelter.inspect():
			if treatment_ready and absf(street.player.global_position.x+4.6)<2.0 and absf(street.player.global_position.z-63.0)<19.0:
				_set_notice("Covered inspection walk • %.0f m³ stored • %.0f m³ capacity" % [basin_m3,plan_capacity])
			else:
				_set_notice("Enter a treatment inspection aisle [G], then press I.")
	elif code == KEY_E:
		_interact()

func _input(event: InputEvent) -> void:
	if is_instance_valid(_nav) and _nav.opened:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				if event.keycode == KEY_ESCAPE:
					_nav.close_map()
				elif event.keycode == KEY_M:
					_nav.toggle_map()
				elif event.keycode == KEY_TAB:
					_nav.toggle_tasks()
				elif event.keycode == KEY_H:
					_nav.close_map()
					key(KEY_H)
			get_viewport().set_input_as_handled()
		return
	# The pedestrian controller is intentionally suspended when seated. Handle mouse here.
	if not _driving or not _cut.is_empty() or stage in ["planning","ending"]:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit_vehicle(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_orbit_distance = clampf(_orbit_distance-0.65,4.0,12.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_orbit_distance = clampf(_orbit_distance+0.65,4.0,12.0)
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_V:
			_orbit_yaw = 0.0
			_orbit_pitch = 0.46
			get_viewport().set_input_as_handled()

func _orbit_vehicle(relative: Vector2) -> void:
	_orbit_yaw = wrapf(_orbit_yaw-relative.x*0.0032,-PI,PI)
	_orbit_pitch = clampf(_orbit_pitch+relative.y*0.0032,0.10,1.05)

func _vehicle_camera_target(body: CharacterBody3D) -> Vector3:
	var yaw := body.global_rotation.y + _orbit_yaw
	var back := Vector3(-sin(yaw),0.0,-cos(yaw))
	return body.global_position + Vector3.UP*1.7 + back*(_orbit_distance*cos(_orbit_pitch)) + Vector3.UP*(_orbit_distance*sin(_orbit_pitch))

func _process(delta: float) -> void:
	if street == null:
		return
	_chapter_time += delta
	_story_simulated_demo(delta)
	_story_water_effects(delta)
	_east_display()
	if stage in ["rescue_house","rescue_call"] and street.rain_intensity>0:
		street.rain.global_position = RESCUE_HOME+Vector3(0,12,-3)
	if stage=="rescue_house" and is_instance_valid(_caller_lamp):
		_caller_lamp.light_energy = 0.67+0.12*sin(_chapter_time*3.7)
	_tick_diagnostics(delta)
	_update_vehicle_lights()
	_tick_plant_indicators()
	_tick_machine_audio()
	if _test_mode:
		_test_elapsed += delta
		if _test_elapsed > (1100.0 if _visual_tour else 540.0) and not _finished_test:
			push_error("CHAPTER_TEST timeout at " + stage)
			get_tree().quit(3)
	if not _cut.is_empty():
		if _cut_end == "rescue_control":
			_rescue_boat.global_position.x = lerpf(-51.0,-42.0,clampf(_cut_elapsed/5.0,0.0,1.0))
			_rescue_boat.global_position.y = street.chapter_surface_at(_rescue_boat.global_position)
			_rescue_escort.position.x = lerpf(-55.0,-46.0,clampf(_cut_elapsed/5.0,0.0,1.0))
			_rescue_escort.position.y = street.chapter_surface_at(_rescue_escort.position)
		_tick_cut(delta)
	if stage == "first_storm" or stage == "second_storm":
		_tick_storm(delta)
		if _test_mode and warned and "--send-crew" in OS.get_cmdline_user_args() and service_at<0:
			key(KEY_N)
		if _visual_tour and stage=="second_storm" and _phase_elapsed>29 and not has_meta("map_pic"):
			set_meta("map_pic",true)
			key(KEY_H)
			key(KEY_2)
		if _visual_tour and stage=="second_storm" and _phase_elapsed>29.5 and not has_meta("map_view"):
			set_meta("map_view",true)
			_story_capture("map")
		if _visual_tour and stage=="second_storm" and _phase_elapsed>32 and not has_meta("rain_pic"):
			set_meta("rain_pic",true)
			_map.hide()
			_story_capture("rain-live")
	elif stage in ["post_cleanup","repair","draining"]:
		_recede(delta*(5.0 if stage=="draining" else 0.25))
		if stage=="draining" and village_m3<=0.000001:
			if _driving:
				if _notice_left <= 0.0:
					_set_notice("Park and exit the vehicle [F] to open the construction planner.")
			else:
				_story_meeting()
	elif stage == "second_recovery":
		_tick_second_recovery(delta)
	elif stage in ["ending","explore"] and (basin_m3>0 or village_m3>0):
		_recede(delta*2.0)
	if _job_left > 0.0:
		if stage=="repair" and is_instance_valid(emergency_tool):
			emergency_tool.rotation.z = 0.35*sin(_job_left*6.2)
		_job_left = maxf(0.0, _job_left - delta)
		if stage in ["cleanup","post_cleanup"]:
			_collect_frame(1.0-_job_left/COLLECTION_S)
		if is_instance_valid(_build_preview):
			_build_preview.scale.y = lerpf(0.10,1.0,smoothstep(0.0,1.0,1.0-_job_left/_build_duration))
		if _job_left <= 0.0:
			_finish_job()
	if _dig_left > 0.0:
		_dig_left = maxf(0.0,_dig_left-delta)
		_blade.position.y = 0.20 - 0.08 * sin((1.0 - _dig_left / 4.0) * PI)
		var progress := smoothstep(0.0,1.0,1.0-_dig_left/4.0)
		if _job_index >= 0 and _job_index < _covers.size() and is_instance_valid(_covers[_job_index]):
			_covers[_job_index].position.y = -0.20 - plan_depth * progress
			_spoil[_job_index].scale = Vector3.ONE * maxf(0.02,progress)

		if _dig_left <= 0.0:
			_finish_dig()
	if is_instance_valid(_plant_rotor) and stage in ["second_storm","second_recovery","ending","explore"] and _treatment_rate > 0.01:
		_plant_rotor.rotate_y(delta*2.4*clampf(_treatment_rate/TREATMENT_RATE,0.0,1.0))
	if _notice_left > 0.0:
		_notice_left -= delta
	if _planner_result.is_empty() and not _planner_file.is_empty():
		if Time.get_ticks_msec()-_inference_start_ms>45000:
			_planner_result = {"status":"unavailable","reason":"Local model timed out"}
			if stage=="planning":
				_show_plan()
		_planner_poll += delta
		if _planner_poll >= 1.0:
			_planner_poll = 0.0
			_read_basin_ai()
			if _planner_result.is_empty() and _ai_pid > 0 and not OS.is_process_running(_ai_pid):
				_planner_result = {"status":"unavailable"}
				if stage == "planning":
					_show_plan()
	_hud_timer += delta
	if _hud_timer > 0.12:
		_hud_timer = 0.0
		_show_brief()
		_update_prompt()
	if _test_mode:
		_test_tick()

func _physics_process(delta: float) -> void:
	if stage == "boat_rescue":
		_east_tick(delta)
		if _test_mode:
			var a := _rescue_boat.global_position
			var b := _rescue_escort.global_position
			if _boats_overlap(Vector2(a.x,a.z),_rescue_boat.rotation.y,Vector2(b.x,b.z),_rescue_escort.rotation.y):
				push_error("RESCUE_HULL overlap at %s and %s" % [a,b])
				get_tree().quit(46)
				return
		if moored:
			if _handoff_ready():
				moored = false
				_story_land()
			else:
				var focus := _rescue_escort.global_position+Vector3.UP*.8
				_camera.global_position = focus+Vector3(3.2,2.8,-4.8)
				_camera.look_at(focus)
				if _notice_left<=0:
					_set_notice("Shelter control • Waiting for the east crew to complete the roll call")
			return
		_rescue_drive(delta)
		return
	if stage in ["rescue_house","rescue_arrival","rescue_recovery"] or _cut_end == "rescue_shelter" and not _cut.is_empty():
		return
	if _test_mode and treatment_ready and not _inspection_verified:
		_inspection_ticks += 1
		if _inspection_ticks >= 4:
			if not _verify_covered_inspection():
				get_tree().quit(39)
				return
			_inspection_verified = true
	if _retry_requested:
		_retry_requested = false
		_retry_second_storm()
		return
	# Smoke test exercises actual vehicle entry and exit in a physics tick.
	if _test_mode and stage == "cleanup" and _cut.is_empty() and not _test_vehicle:
		if _test_vehicle_phase == 0:
			var v: Dictionary = _vehicles.back()
			var car: CharacterBody3D = v.body
			street.player.global_position = car.to_global(Vector3(float(v.size.x)/2.0+0.65,0.1,0))
			_toggle_vehicle()
			if not _driving:
				push_error("CHAPTER_TEST vehicle enter failed")
				get_tree().quit(5)
			if not _test_vehicle_visuals(car):
				push_error("CHAPTER_TEST vehicle visual/lighting checks failed")
				get_tree().quit(34)
				return
			print("CHAPTER_TEST VEHICLE_LIGHTS PASS")
			var original := _vehicle_camera_target(car)
			_orbit_vehicle(Vector2(250,100))
			_test_camera_orbit = original.distance_to(_vehicle_camera_target(car)) > 0.5 and _orbit_pitch > 0.46
			_orbit_yaw = 0.0
			_orbit_pitch = 0.46
			print("CHAPTER_TEST_ORBIT ","PASS" if _test_camera_orbit else "FAIL")
			_test_vehicle_phase = 1
			return
		elif _test_vehicle_phase == 1:
			_toggle_vehicle()
			if _driving:
				push_error("CHAPTER_TEST vehicle exit failed")
				get_tree().quit(6)
			_test_vehicle = true
			print("CHAPTER_TEST_VEHICLE PASS")
			return
	if _test_mode and stage == "cleanup" and _test_vehicle and not _test_jump_done:
		_test_jump_ticks += 1
		if _test_jump_ticks > 240:
			push_error("CHAPTER_TEST jump failed to complete")
			get_tree().quit(12)
			return
		if _test_jump_state == 0:
			street.player.global_position = Vector3(7,0.10,0)
			street.player.velocity = Vector3.ZERO
			_test_jump_state = 1
		elif _test_jump_state == 1 and street.player.is_on_floor() and _test_jump_ticks > 4:
			_test_jump_start = street.player.global_position.y
			street.player.request_jump()
			_test_jump_state = 2
		elif _test_jump_state == 2 and street.player.global_position.y > _test_jump_start + 0.15:
			_test_jump_state = 3
		elif _test_jump_state == 3 and street.player.is_on_floor():
			_test_jump_done = true
			print("CHAPTER_TEST_JUMP PASS")
		return
	if _test_mode and stage == "excavate" and _cut.is_empty():
		if not _driving:
			street.player.global_position = _dozer.to_global(Vector3(2.05,0.10,0))
			_toggle_vehicle()
			if not _driving or _active.get("kind","") != "Bulldozer":
				push_error("CHAPTER_TEST bulldozer enter failed")
				get_tree().quit(7)
			return
		elif _dig_left <= 0.0:
			for i in range(_sites.size()):
				if not _sites[i].done:
					_dozer.global_position = _sites[i].pos + Vector3.UP*0.04
					_dozer.velocity = Vector3.ZERO
					_drive_speed = 0.0
					_blade_down = true
					_interact()
					if _dig_left <= 0.0:
						push_error("CHAPTER_TEST excavation trigger failed")
						get_tree().quit(8)
					_dig_left = 0.2
					return
	if _test_mode and stage == "connect" and not _test_dozer_done:
		if _driving:
			_drive_speed = 0.0
			_toggle_vehicle()
			if _driving:
				push_error("CHAPTER_TEST bulldozer exit failed")
				get_tree().quit(9)
				return
		_test_dozer_done = true
		print("CHAPTER_TEST_DOZER PASS")
		return
	if not _test_mode and _cut.is_empty() and stage not in ["planning","ending"] and not _nav.opened:
		_recover_below_ground(delta)
	if _pending_toggle:
		_pending_toggle = false
		_toggle_vehicle()
	if not _driving or _active.is_empty():
		return
	var body: CharacterBody3D = _active.body
	if not is_instance_valid(body):
		return
	if not _cut.is_empty() or stage in ["planning","ending"]:
		body.velocity = Vector3.ZERO
		_drive_speed = 0.0
		return
	if _mount_left > 0.0 and not _test_mode:
		_mount_left = maxf(0.0,_mount_left-delta)
		street.player.global_position = _mount_from.lerp(body.to_global(_active.seat),smoothstep(0.0,1.0,1.0-_mount_left/0.40))
		body.velocity = Vector3.ZERO
		return
	var depth := _vehicle_depth(_active)
	var limit: float = _active.limit
	# Hysteresis: do not oscillate around the water-depth limit.
	var previously_stalled := _drive_stalled
	_drive_stalled = _stall_for_depth(_drive_stalled,depth,limit)
	if _drive_stalled and not previously_stalled:
		_stall_events += 1
		_set_notice("Engine stalled in simulated floodwater. Community safety reduced.")
	body.set_meta("chapter_stalled",_drive_stalled)
	var throttle := float(int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S)))
	var steer := float(int(Input.is_physical_key_pressed(KEY_A)) - int(Input.is_physical_key_pressed(KEY_D)))
	var braking := Input.is_physical_key_pressed(KEY_SPACE) or _dig_left > 0.0 or _drive_stalled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _test_mode
	if braking:
		throttle = 0.0
		steer = 0.0
	var slowdown := lerpf(1.0,0.25,smoothstep(0.06,limit,depth))
	var condition := float(body.get_meta("chapter_condition",1.0))
	var target_speed := throttle * float(_active.speed) * slowdown * lerpf(0.50,1.0,condition) * (1.0 if throttle >= 0.0 else 0.45)
	if _active.kind == "Bulldozer" and _blade_down:
		target_speed *= 0.55
	var rate := 2.85
	_steer_input=lerpf(_steer_input,steer,1.-exp(-delta*(5. if body==_dozer else 8.)))
	steer=_steer_input
	if body != _dozer:
		var reversing := throttle*_drive_speed < 0.0
		rate = 3.6 if _active.kind == "Compact car" else 2.9
		if is_zero_approx(throttle):
			rate = 1.0 + absf(_drive_speed)*0.095
		if reversing:
			rate = 6.7
	if braking:
		rate = 7.5 if body == _dozer else lerpf(9.2,6.4,clampf(depth/limit,0.0,1.0))
	var grip:=clampf(1.-street.rain_intensity*.1-float(street.get_meta("street_silt",0.))*.17,.67,1.)
	var accel:=clampf((target_speed-_drive_speed)/delta,-rate,rate)*grip
	if body!=_dozer:
		rate*=grip
		steer*=grip
		for shell in body.get_children():
			if shell is Node3D and not (shell is CollisionShape3D or shell is AudioStreamPlayer3D or shell is Light3D):
				if shell.name=="CompactChamferedChassis" or (body.get_child(0)==shell and _active.kind!="Compact car"):
					# Damped pitch and roll of the sprung chassis, separate from the collision body.
					var rates:Vector2=shell.get_meta("spring_rates",Vector2.ZERO)
					var angles:=Vector2(shell.rotation.x,shell.rotation.z)
					var load_angle:=Vector2(-accel*.004,clampf(steer*_drive_speed*.004,-.072,.072))
					var time_step:=minf(.038,delta)
					rates+=((load_angle-angles)*136.-rates*14.7)*time_step
					angles+=rates*time_step
					shell.rotation.x=clampf(angles.x,-.11,.11)
					shell.rotation.z=clampf(angles.y,-.11,.11)
					shell.set_meta("spring_rates",rates)
	_drive_speed = move_toward(_drive_speed,target_speed,delta*rate)
	if _drive_stalled:
		_drive_speed = 0.0
	if absf(_drive_speed) > 0.12:
		var before := body.rotation.y
		# Speed-dependent steering: no pivoting a stationary car, smaller turns at speed.
		var turn_rate := clampf(absf(_drive_speed)*0.44,0.0,1.45)
		if body == _dozer:
			turn_rate = minf(turn_rate,1.10)
		body.rotation.y += steer * delta * turn_rate * signf(_drive_speed)
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		var size: Vector3 = _active.size
		box.size = size - Vector3(0.10,0.22,0.10)
		q.shape = box
		q.transform = Transform3D(body.global_transform.basis,body.global_position+Vector3.UP*(size.y/2.0+0.15))
		q.collision_mask = 3
		q.exclude = [body.get_rid(),street.player.get_rid()]
		if not street.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			body.rotation.y = before
	var desired_motion := body.global_transform.basis.z * _drive_speed
	if body != _dozer and not _drive_stalled:
		var wet_grip := clampf(maxf(street.rain_intensity*0.45,depth/limit),0.0,1.0)
		var lateral := body.global_transform.basis.x
		var slip_speed := body.velocity.dot(lateral)*exp(-lerpf(8.0,4.1,wet_grip)*delta)
		desired_motion += lateral*clampf(slip_speed,-2.3,2.3)
	body.velocity = desired_motion
	body.velocity.y = -2.0 if body.is_on_floor() else -5.0
	if body == _dozer and body.is_on_floor():
		# The tracks cross flush slabs at the basin entrance. Floor snapping
		# keeps contact without driving a box corner into the join.
		body.velocity.y = 0.0
	var attempted := body.velocity
	var before_motion := body.global_position
	body.move_and_slide()
	_check_impacts(body,attempted)
	# Do not keep accelerating into a wall or another vehicle.
	var real := body.get_real_velocity()
	var moved := body.global_position-before_motion
	var signed_distance := moved.dot(body.global_transform.basis.z)
	_lamp_brake = braking or absf(throttle)<0.01 and absf(_drive_speed)>0.5
	_lamp_reverse = throttle < -0.1 or signed_distance < -0.001
	if Vector2(real.x,real.z).length() < 0.05 and absf(_drive_speed)>0.5:
		_drive_speed = 0.0
	if body == _dozer:
		for tread in _track_treads:
			tread.position.z = fposmod(tread.position.z + signed_distance + 1.8, 3.6) - 1.8
	else:
		for wheel in _active.wheels:
			if is_instance_valid(wheel):
				wheel.rotate_x(signed_distance/0.32)
	street.player.global_position = body.to_global(_active.seat)
	street.player.rotation.y = body.rotation.y
	if _active.has("steering"):
		for swivel in _active.steering:
			swivel.rotation.y = lerpf(swivel.rotation.y,steer*0.46,1.0-exp(-9.0*delta))
	if _active.kind == "Compact car" and is_instance_valid(_vehicle_steering_wheel):
		_vehicle_steering_wheel.rotation.y = lerpf(_vehicle_steering_wheel.rotation.y,steer*0.8,1.0-exp(-9.0*delta))
	# Sweep the chase camera towards its desired location; avoid trees and walls.
	var focus := body.global_position + Vector3.UP * 1.7
	var desired := _vehicle_camera_target(body)
	var ray := PhysicsRayQueryParameters3D.create(focus,desired,3,[body.get_rid(),street.player.get_rid()])
	var hit := street.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = hit.position + hit.normal*0.35
	var next_pos := _camera.global_position.lerp(desired,1.0-exp(-8.0*delta))
	var sweep := PhysicsRayQueryParameters3D.create(focus,next_pos,3,[body.get_rid(),street.player.get_rid()])
	var obstruction := street.get_world_3d().direct_space_state.intersect_ray(sweep)
	if not obstruction.is_empty():
		next_pos = obstruction.position + obstruction.normal*0.3
	_camera.global_position = next_pos
	if next_pos.distance_to(focus)>0.1:
		_camera.look_at(focus,Vector3.UP)

func _unsafe_count() -> int:
	var n := 0
	for status in roster.values():
		n += int(status in ["awaiting","unaccounted","boarding","exposed"])
	return n

func _safety_score() -> int:
	var people := 40.0*(_unsafe_count()+0.5*roster.values().count("aboard"))/maxi(1,roster.size())
	var roads := 15.0*current_roads/maxi(1,_road_samples.size())
	var homes := 20.0*current_homes/maxi(1,_home_samples.size())
	var driving := minf(10.0,5*_citizen_contacts+3*_vehicle_contacts+2*_object_contacts+3*_stall_events)
	return clampi(roundi(100.0-people-homes-roads-5.0*critical-driving),0,100)

var roster := {}
var exposed := {}
var jackets: Array[Node3D] = []
var rescue_ledger := {}
var shelters := {}
var walkers := {}
var first_snapshot := {}
var control_role := "Field Officer"

func _traffic_people() -> void:
	var index := 0
	for cabin in street._traffic_cabins.values():
		index += 1
		for role in ["head","rider"]:
			var head: Node3D = cabin[role]
			if not is_instance_valid(head):
				continue
			var id := "Cabin %d "%index+("driver" if role=="head" else "passenger")
			if walkers.has(id):
				continue
			var model := head
			while model.name not in ["SeatedDriver","SeatedPassenger"]:
				model = model.get_parent()
			var actor := _story_actor("npc_man" if role=="head" else "npc_woman",Vector3.ZERO)
			actor.hide()
			walkers[id] = {"rig":actor,"seat":model,"out":false,"arrived":false}

func _exit_cabs(t: float, delta: float) -> void:
	if walkers.is_empty():
		_traffic_people()
	for id in walkers:
		var w: Dictionary = walkers[id]
		var rig: Node3D = w.rig
		if w.arrived or t<3.6:
			continue
		if not w.out:
			var seat: Node3D = w.seat
			var p := seat.global_position
			var side := 1.0 if p.z>=0 else -1.0
			p.x += -0.5 if id.ends_with("driver") else 0.5
			rig.position = Vector3(p.x,0.07,side*3.55)
			var door := Vector3(p.x,0.25,side*7.7)
			var best := INF
			for plot in street.MAIN_FRONTAGES:
				if plot[0]!=int(side) or plot[3] not in ["house_a","house_c","apartment","kirana_shop"]:
					continue
				var x: float = (plot[1]+plot[2])*0.5
				if absf(x-p.x)<best:
					best = absf(x-p.x)
					door.x = x
			if best>10.0:
				# At the ends of the loop, move up the outer verge to the assembly line.
				door = Vector3(p.x,0.25,side*11.0)
				var high := INF
				for shift in range(-10,11):
					var candidate := Vector3(clampf(p.x+shift,-106,106),0.25,side*(10.0 if id.ends_with("driver") else 10.85))
					var high_water := grid.weights(candidate).dot(Vector3.ONE*1.25)
					if high_water<0.24 and absf(shift)<high and (id.ends_with("driver") or absf(candidate.x-p.x)>0.6):
						door = candidate
						high = absf(shift)
			w.turn = Vector3(door.x,0.25,side*5.25)
			w.door = door
			w.out = true
			w.turned = false
			seat.hide()
			rig.show()
		var step: Vector3 = w.door if w.turned else w.turn
		var point := rig.position.move_toward(step,3.0*delta)
		if street.water_depth_at(point)>0.18:
			roster[id] = "awaiting"
			continue
		_place_actor(rig,point,delta)
		if rig.position.distance_to(step)<0.05:
			if not w.turned:
				w.turned = true
			else:
				w.arrived = true
				shelters[id] = "frontage" if absf(step.z)<9 else "outer muster"
				if absf(step.z)<9:
					rig.hide()
				else:
					print("OUTER_MUSTER ",id," ",rig.position," maximum design level ",grid.weights(rig.position).dot(Vector3.ONE*1.25))

func _return_cabs() -> void:
	for id in walkers:
		var w: Dictionary = walkers[id]
		w.rig.hide()
		w.seat.show()
		w.out = false
		w.arrived = false
		shelters.erase(id)


# The two workers are the existing works team. Their normal assignment resumes
# after relief. No parallel actor or second count is created for either of them.
const EAST_STEP := Vector3(84.12,1.74,-13)
const EAST_SEATS := [Vector3(-.31,-.27,.74),Vector3(.31,-.27,.74)]
# Keep the centre of the avenue and the occupied south stoops clear.
# Approach the east step end-on, then back out before turning for the shelter.
const EAST_LANE := -3.38
# The elbow leaves enough clearance for a simultaneous centreline pass
# while the stern swings around, including the motor and both rubber tubes.
const EAST_ELBOW := Vector2(84.05,-3.95)
const EAST_ROUTE := [Vector2(-20,EAST_LANE),Vector2(1,EAST_LANE),EAST_ELBOW,Vector2(EAST_ELBOW.x,-9.55),EAST_ELBOW,Vector2(-48.3,EAST_LANE),Vector2(-48.3,2.1)]
var east_leg := 0
var east_time := 0.0
var east_states := ["daily","daily"]
var east_log: Array = []
var plaza_max := 0.0
var east_bridge: Node3D
var east_wake: Array[Node3D] = []
var handoff_people := {}
var moored := false
var road_reopened := false

func _east_set(i: int, state: String) -> void:
	if east_states[i]==state:
		return
	east_states[i] = state
	east_log.append({"id":"Works team %d"%i,"state":state,"time_s":_chapter_time})
	if _test_mode:
		print("EAST ",i," ",state," ",_workmates[i].global_position)

func _east_warning(dt: float) -> void:
	plaza_max = maxf(plaza_max,street.water_depth_at(PLAZA))
	if storm_no!=1 or _judge_demo:
		return
	for i in 2:
		var p := PLAZA+Vector3(1.8,0,i-.5)
		var step := EAST_STEP+Vector3(0,0,i-.5)
		var toe := Vector3(81.55,.25,step.z)
		var dest := p.lerp(toe,smoothstep(0,2.6,_phase_elapsed)).lerp(step,smoothstep(2.6,4.8,_phase_elapsed))
		_place_actor(_workmates[i],dest,dt)
		_east_set(i,"awaiting" if dest.is_equal_approx(step) else "evacuating")

func _east_setup() -> void:
	var deck := _box(_scene_root,EAST_STEP-Vector3.UP*.1,Vector3(1.5,.2,2.25),Color("81766a"),true)
	for z in [-.92,.92]:
		for x in [-.55,.55]:
			_box(deck,Vector3(x,-.82,z),Vector3(.14,1.64,.14),Color("605952"),true)
	for k in 8:
		var height := .25+.18625*(k+1)
		_box(_scene_root,Vector3(81.68+.23*k,height*.5,-13),Vector3(.23,height,1.8),Color("a79c89"),true)
	var plate := _rescue_label(deck,"EAST  •  REFUGE",Vector3(.765,0,0),.0035)
	plate.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	plate.rotation.y = PI*.5
	east_bridge = _box(_scene_root,Vector3.ZERO,Vector3(.54,.055,1),Color("c9b489"))
	east_bridge.hide()

var east_monitor: TextureRect
var east_view: SubViewport
var east_camera: Camera3D
var east_next := 0.0

func _east_feed() -> void:
	if DisplayServer.get_name()=="headless":
		return
	east_view = SubViewport.new()
	east_view.size = Vector2i(512,288)
	east_view.world_3d = street.get_world_3d()
	east_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(east_view)
	east_camera = Camera3D.new()
	east_view.add_child(east_camera)
	east_camera.fov = 55
	east_camera.make_current()
	east_monitor = TextureRect.new()
	east_monitor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	east_monitor.texture = east_view.get_texture()
	east_monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street._hud_root.add_child(east_monitor)
	east_monitor.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	var screen := get_viewport().get_visible_rect().size
	var w := minf(350.0,minf(screen.x*.27,screen.y*.48))
	east_monitor.offset_left = -18-w
	east_monitor.offset_right = -18
	east_monitor.offset_top = 119
	east_monitor.offset_bottom = 119+w*.5625
	var caption := Label.new()
	east_monitor.add_child(caption)
	caption.text = "  EAST CREW    /    LIVE  "
	caption.add_theme_color_override("font_color",Color("a2f9dd"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("133031")
	caption.add_theme_stylebox_override("normal",panel)
	caption.position.y = -caption.get_minimum_size().y
	east_monitor.hide()

func _east_display() -> void:
	if not is_instance_valid(east_monitor):
		return
	east_monitor.visible = stage=="boat_rescue" and _cut.is_empty() and not _nav.opened and not moored and (east_leg in [3,7] or (east_leg==4 and _rescue_escort.position.z< -5))
	if not east_monitor.visible or _chapter_time<east_next:
		return
	east_next = _chapter_time+.066
	var target := _rescue_escort.global_position+Vector3.UP*.68
	var delta_pos := Vector3(3.6,2.3,4.6)
	if east_leg==7:
		target = target.lerp(LANDING+Vector3(-2,1,0),.5)
		delta_pos = Vector3(-4.3,2.4,-4.6)
	elif east_time>0:
		target.x -= 1.6
	east_camera.position = target+delta_pos
	east_camera.look_at(target)
	east_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _visual_tour and east_time>2 and not has_meta("east"+str(east_leg)):
		set_meta("east"+str(east_leg),true)
		_story_capture("east-transfer-"+str(east_leg))

# Planar hull footprints include the side floats and outboard motor.
# Test both local frames, independent of the boats' heave and pitch.
const HULL_BEAM_RADIUS := 1.10
const HULL_HALF_LENGTH := 2.17
const MOTOR_OFFSET := .16

func _boats_overlap(a: Vector2, ay: float, b: Vector2, by: float) -> bool:
	var af := Vector2(sin(ay),cos(ay))
	var bf := Vector2(sin(by),cos(by))
	var gap := b-a+(af-bf)*MOTOR_OFFSET
	var width := HULL_BEAM_RADIUS*(1.0+absf(af.dot(bf)))+HULL_HALF_LENGTH*absf(af.cross(bf))
	var length := HULL_HALF_LENGTH*(1.0+absf(af.dot(bf)))+HULL_BEAM_RADIUS*absf(af.cross(bf))
	return absf(gap.dot(af))<length and absf(gap.dot(bf))<length and absf(gap.cross(af))<width and absf(gap.cross(bf))<width

func _boat_passage_free(boat: Node3D, to: Vector3, yaw: float, other: Node3D) -> bool:
	var start := Vector2(boat.global_position.x,boat.global_position.z)
	var end := Vector2(to.x,to.z)
	var fixed := Vector2(other.global_position.x,other.global_position.z)
	var travel := start.distance_to(end)
	if start.distance_to(fixed)>5.3+travel:
		return true
	var turn := angle_difference(boat.rotation.y,yaw)
	# Limit corner travel per sample so a fast crossing or pivot cannot tunnel.
	var steps := maxi(1,ceili((travel+2.6*absf(turn))/.08))
	for i in range(1,steps+1):
		var f := float(i)/steps
		if _boats_overlap(start.lerp(end,f),boat.rotation.y+turn*f,fixed,other.rotation.y):
			return false
	return true

func _east_tick(dt: float) -> void:
	if east_leg>7:
		return
	var boat := _rescue_escort
	var here := Vector2(boat.position.x,boat.position.z)
	var held: bool = (east_leg==1 and _sites.size()==5 and not _sites[3].done) or (east_leg==2 and _sites.size()==5 and not _sites[4].done)
	var moving := false
	if east_leg<7 and not held:
		var goal: Vector2 = EAST_ROUTE[east_leg]
		var dir := goal-here
		if dir.length()>.005:
			var angle := atan2(dir.x,dir.y)+(PI if east_leg==4 else 0.0)
			var turn := rotate_toward(boat.rotation.y,angle,dt*2.6)
			if _boat_passage_free(boat,boat.global_position,turn,_rescue_boat):
				boat.rotation.y = turn
			if absf(angle_difference(boat.rotation.y,angle))<.13:
				var step := here.move_toward(goal,dt*(2.5 if east_leg==4 else 6.8))
				var pos := Vector3(step.x,0,step.y)
				var surface := _hull_sample(pos,boat.rotation.y,false)
				if surface.w>.245 and _boat_passage_free(boat,pos,boat.rotation.y,_rescue_boat):
					boat.position = pos
					moving = true
		elif east_leg==3:
			_east_transfer(dt,true)
		else:
			east_leg += 1
	var sample := _hull_sample(boat.position,boat.rotation.y,false)
	boat.position.y = sample.x-.013*east_states.count("aboard")+.01*sin(_chapter_time*3.1)
	boat.rotation.x = clampf(sample.y,-.08,.08)
	boat.rotation.z = clampf(sample.z,-.07,.07)
	for fan in east_wake:
		fan.visible = moving
	if east_leg==7:
		_east_transfer(dt,false)

func _east_transfer(dt: float, boarding: bool) -> void:
	east_time += dt
	var deck := EAST_STEP if boarding else LANDING+Vector3(-2.55,0,-.8)
	var edge := _rescue_escort.to_global(Vector3(0,.43,1.55) if boarding else Vector3(.78,.43,0))
	_bridge_between(east_bridge,deck-Vector3.UP*.04,edge-Vector3.UP*.08)
	for i in 2:
		var person := _workmates[i]
		var t := smoothstep(i*2.65,i*2.65+3.15,east_time)
		if t<=0 or east_states[i]==("aboard" if boarding else "received"):
			continue
		var seat: Vector3 = EAST_SEATS[i]
		var berth := _rescue_escort.to_global(seat)
		if boarding:
			_east_set(i,"boarding")
			var start := EAST_STEP+Vector3(0,0,i-.5)
			_place_actor(person,start.lerp(edge,smoothstep(0,.72,t)).lerp(berth,smoothstep(.72,1,t)),dt)
			if t>=1:
				person.reparent(_rescue_escort,true)
				person.position = seat
				person.rotation = Vector3.ZERO
				_pose_actor(person,0,dt,true)
				_east_set(i,"aboard")
		else:
			if person.get_parent()==_rescue_escort:
				person.reparent(_scene_root,true)
				_east_set(i,"landing")
			var safe := _worker_landing(i)
			_place_actor(person,berth.lerp(edge,smoothstep(0,.2,t)).lerp(deck,smoothstep(.2,.78,t)).lerp(safe,smoothstep(.78,1,t)),dt)
			if t>=1 and person.global_position.distance_to(safe)<.05 and street.water_depth_at(safe)<.08:
				shelters["Works team %d"%i] = "relief landing"
				_east_set(i,"received")
	var pose = boat_mate.get_meta("story_pose").human
	pose.lifting = east_time<5.8
	if east_states.count("aboard" if boarding else "received")==2:
		east_leg += 1
		east_time = 0.0
		east_bridge.hide()
		pose.lifting = false
		_set_notice("East crew • Two aboard. Returning to the shelter." if boarding else "East crew • Both workers received at the shelter.")
		
func _worker_landing(i: int) -> Vector3:
	return LANDING+Vector3(-2.48+i*.73,0,.02)

func _handoff_ready() -> bool:
	_account()
	if east_leg!=8 or east_states.count("received")!=2 or _rescue_cleared!=2 or _rescue_saved!=3:
		return false
	for id in roster:
		if id not in RESIDENT_NAMES and roster[id] in ["exposed","unaccounted","awaiting","evacuating","boarding","aboard","landing"]:
			return false
	return true

var boat_mate: Node3D
var low_safety := 100
var seat_checks := 0
var order: Array[int] = []

func _account() -> void:
	if _residents.size()!=3:
		return
	for i in 3:
		var actor: Node3D = _residents[i].node
		var state := "daily"
		if storm_no==1 and not _judge_demo:
			if stage=="first_storm":
				state = "high ground" if actor.global_position.y>1.5 else "evacuating"
			elif stage in ["rescue_house","rescue_call","rescue_arrival","boat_rescue","landing"]:
				state = "awaiting"
				if stage=="landing":
					state = "delivered" if i<_delivered else "aboard"
				elif actor.get_parent()==_rescue_boat:
					state = "aboard"
				elif i==_pending_site:
					state = "boarding"
			elif stage in ["rescue_recovery","post_cleanup","repair","draining"]:
				state = "aided" if i<_aid_count else "delivered"
		if storm_no==2 and stage in ["second_storm","second_recovery","ending","explore"]:
			state = "high ground" if actor.global_position.y>1.5 else "daily"
		var footing := actor.global_position
		if i==2 and footing.y<0.24:
			footing.y = 0.25
		if actor.visible and state not in ["aboard","boarding"] and street.water_depth_at(footing)>0.20:
			state = "exposed"
		roster[RESIDENT_NAMES[i]] = state
	for npc in street.npcs:
		if not npc.node.has_meta("story_controlled"):
			_register_person("Kere pedestrian",npc.node)
	_register_person("School friend",_school_friend)
	_register_person("Market customer",_stall_buyer)
	_register_person("Engineer",_engineer)
	for i in _workmates.size():
		var id := "Works team %d"%i
		_register_person(id,_workmates[i])
		if storm_no==1 and not _judge_demo and stage in ["first_storm","rescue_house","rescue_call","rescue_arrival","boat_rescue","landing","rescue_recovery"]:
			roster[id] = east_states[i]
	var index := 0
	for cabin in street._traffic_cabins.values():
		index += 1
		for role in ["head","rider"]:
			var occupant: Node3D = cabin[role]
			if is_instance_valid(occupant):
				var id := "Cabin %d "%index+("driver" if role=="head" else "passenger")
				if walkers.has(id) and walkers[id].out:
					_register_person(id,walkers[id].rig)
					if not walkers[id].arrived and roster[id]=="clear":
						roster[id] = "evacuating"
				else:
					_register_person(id,occupant)
	for id in roster:
		if roster[id] in ["exposed","awaiting","unaccounted"]:
			exposed[id] = true
	low_safety = mini(low_safety,_safety_score())

func _register_person(id: String, person: Node3D) -> void:
	if not is_instance_valid(person):
		roster[id] = "unaccounted"
	elif not person.is_visible_in_tree():
		roster[id] = "sheltered" if shelters.has(id) else "unaccounted"
	elif street.water_depth_at(person.global_position)>0.20:
		roster[id] = "exposed"
	else:
		roster[id] = "daily" if storm_no==0 else "clear"

func _census() -> Dictionary:
	_account()
	var result := {}
	for state in roster.values():
		result[state] = result.get(state,0)+1
	return result


func _check_impacts(body: CharacterBody3D, attempted: Vector3) -> void:
	var now := Time.get_ticks_msec()
	var strongest := 0.0
	for i in range(body.get_slide_collision_count()):
		var collision := body.get_slide_collision(i)
		var normal := collision.get_normal()
		if absf(normal.y) > 0.65:
			continue # wheels/ground and landing are not crashes
		var speed := maxf(0.0,-Vector3(attempted.x,0,attempted.z).dot(normal))
		if speed < 1.0:
			continue
		strongest = maxf(strongest,speed)
		var other := collision.get_collider() as Node
		if not is_instance_valid(other):
			continue
		var id := other.get_instance_id()
		if now < int(_impact_until.get(id,0)):
			continue
		_impact_until[id] = now+1800
		var damage := clampf(speed*0.025,0.025,0.25)
		if other.is_in_group("chapter_citizen"):
			_citizen_contacts += 1
			_set_notice("Citizen collision — stop and give pedestrians space.")
			if is_instance_valid(street.evacuation):
				street.evacuation.vehicle_contact(other)
		elif other.is_in_group("chapter_vehicle"):
			_vehicle_contacts += 1
			_set_notice("Vehicle crash — slow down. Vehicle condition reduced.")
			other.set_meta("chapter_condition",maxf(0.20,float(other.get_meta("chapter_condition",1.0))-damage*0.5))
		else:
			_object_contacts += 1
			_set_notice("Obstacle collision — reverse and steer around it.")
		body.set_meta("chapter_condition",maxf(0.20,float(body.get_meta("chapter_condition",1.0))-damage))
		print("CHAPTER_IMPACT ",other.name," speed=",speed," safety=",_safety_score())
	if strongest > 0.0:
		_drive_speed = 0.0
		body.velocity.x = 0.0
		body.velocity.z = 0.0

func _make_objective_panel() -> void:
	_objective_panel = PanelContainer.new()
	_objective_panel.name = "ChapterObjectiveCaption"
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025,0.047,0.055,0.80)
	style.border_color = Color(0.36,0.67,0.60,0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_objective_panel.add_theme_stylebox_override("panel",style)
	street._hud_root.add_child(_objective_panel)
	_objective_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_objective_panel.anchor_left = 0.23
	_objective_panel.anchor_right = 0.77
	_objective_panel.offset_left = 0.0
	_objective_panel.offset_right = 0.0
	_objective_panel.offset_top = -152.0
	_objective_panel.offset_bottom = -48.0
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",4)
	_objective_panel.add_child(column)
	_objective_title = _objective_label(column,14,Color(0.52,0.87,0.78))
	_objective_body = _objective_label(column,19,Color(0.96,0.98,0.97))
	_objective_progress = ProgressBar.new()
	_objective_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_progress.custom_minimum_size.y = 5.0
	_objective_progress.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.38,0.78,0.61)
	fill.set_corner_radius_all(3)
	_objective_progress.add_theme_stylebox_override("fill",fill)
	column.add_child(_objective_progress)
	_objective_hint = _objective_label(column,14,Color(0.94,0.82,0.56))
	street._hud_prompt.hide()

func _objective_label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color(0,0,0,0.88))
	label.add_theme_constant_override("outline_size",4)
	parent.add_child(label)
	return label

func _objective_content() -> Array:
	match stage:
		"cleanup":
			return ["01 / 08  •  KEEP OUR CITY CLEAN","Collect garbage  •  %d / %d" % [collected,TRASH.size()],_cleanup_hint(),float(collected)/TRASH.size()]
		"first_storm":
			return ["02 / 08  •  MONSOON ALERT","Heavy rainfall — protect yourself and others","Take shelter indoors. The rescue call becomes available after the storm." if _disaster_shown else "Flood alert: get ready to take shelter.",_phase_elapsed/STORM_TIME]
		"rescue_house":
			return ["EMERGENCY RESPONSE","Contact the emergency response team","Walk to the telephone and press E.",0.0]
		"boat_rescue":
			return ["EMERGENCY RESPONSE UNIT","Waiting %d  •  Aboard %d  •  Routes %d/2  •  Delivered %d" % [3-_rescue_saved,_rescue_saved-_delivered,_rescue_cleared,_delivered],"Return to landing and press E." if _rescue_returning else "WASD drive • Space brake • E rescue / clear • M map",float(_rescue_saved+_rescue_cleared)/5.0]
		"post_cleanup":
			return ["RECOVERY • FIELD OFFICER","Clear flood debris %d/%d" % [_rescue_cleaned,RECOVERY_LITTER.size()],"M: debris locations • E: collect",float(_rescue_cleaned)/RECOVERY_LITTER.size()]
		"repair":
			return ["03 / 08  •  RESTORE DRAINAGE","Repair drains  •  %d / %d" % [repairs,DRAINS.size()],"Open M for drain locations. Press E on foot.",float(repairs)/DRAINS.size()]
		"draining":
			return ["03 / 08  •  RESTORE DRAINAGE","Allow floodwater to recede","Park safely and exit with F to open the planner.",1.0]
		"planning":
			return ["04 / 08  •  PLAN THE SOLUTION","Choose a basin design","Press 1, 2 or 3 to select. Enter confirms your plan.",0.0]
		"excavate":
			return ["05 / 08  •  EXCAVATE THE BASIN","Dig marked bays  •  %d / %d" % [excavated,DIGS.size()],"F: enter bulldozer • M: directions • B: lower blade • E: dig.",float(excavated)/DIGS.size()]
		"connect":
			if commissioning_pending:
				return ["COMMISSIONING • FIELD SIGN-OFF","Verify 3 inlets, 5 connections and clear gates","H review chambers • E authorize a metered proof run",1.0]
			var next_job: String = LINK_NAMES[mini(connected,LINK_NAMES.size()-1)]
			return ["06 / 08  •  BUILD THE TREATMENT SYSTEM", "%s  •  %d / %d" % [next_job,connected,LINKS.size()],"Exit the vehicle. Use M to find the active construction site; E builds.",float(connected)/LINKS.size()]
		"second_storm":
			return ["07 / 08  •  TEST YOUR SOLUTION","Market restriction %.0f%% • N send crew" % (100*grid.inlet[0]) if warned and not grid.maintenance else "Follow the runoff into storage","M: treatment locations • G: gate • I: inspect treatment stage.",_phase_elapsed/STORM_TIME]
		"second_recovery":
			return ["08 / 08  •  A BETTER TOMORROW","Outlet %.0f m³/s • deepest road %.0f cm" % [discharge_rate,current_peak*100.0] + "","The impact report will open automatically.",1.0-clampf(_recovery_left,0.0,1.0)]
		"explore":
			return ["CHAPTER 1 • FREE EXPLORATION",saved_outcome+" • inspect the works","M: map • G: gates • I: inspect • J: report",1.0]
		_:
			return ["CHAPTER 1","Before the Next Rain","",0.0]

func _make_map() -> void:
	_map = ChapterMap.new()
	street._hud_root.add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_map.offset_left = 20.0
	_map.offset_right = 365.0
	_map.offset_top = -252.0
	_map.offset_bottom = 252.0
	_map.setup(street,self)
	_map.z_index = 5
	_map.visibility_changed.connect(_refresh_map_layers)

func _refresh_map_layers() -> void:
	if is_instance_valid(_nav):
		_nav.visible = not _map.visible
		_nav.queue_redraw()
	if is_instance_valid(_objective_panel):
		_objective_panel.visible = not _map.visible and _cut.is_empty() and stage not in ["planning","ending"]

func _make_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 64.0
	_camera.far = 350.0
	street.add_child(_camera)
	_cinema = CanvasLayer.new()
	_cinema.layer = 10
	street.add_child(_cinema)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	replay = TextureRect.new()
	root.add_child(replay)
	replay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	replay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	replay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	replay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	replay.hide()
	for bottom in [false,true]:
		var bar := ColorRect.new()
		bar.color = Color(0.018,0.022,0.025)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
		bar.offset_top = -102.0 if bottom else 0.0
		bar.offset_bottom = 0.0 if bottom else 76.0
	_subtitle = Label.new()
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_subtitle)
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle.offset_top = -96.0
	_subtitle.offset_bottom = -8.0
	_subtitle.offset_left = 40.0
	_subtitle.offset_right = -40.0
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_font_size_override("font_size",23)
	_cinema_title = Label.new()
	root.add_child(_cinema_title)
	_cinema_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_cinema_title.offset_left = 28.0
	_cinema_title.offset_top = 15.0
	_cinema_title.offset_bottom = 50.0
	_cinema_title.add_theme_font_size_override("font_size",21)
	_cinema_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema_progress = ProgressBar.new()
	root.add_child(_cinema_progress)
	_cinema_progress.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_cinema_progress.offset_left = 28.0
	_cinema_progress.offset_right = -28.0
	_cinema_progress.offset_top = 58.0
	_cinema_progress.offset_bottom = 64.0
	_cinema_progress.show_percentage = false
	_cinema_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinema.hide()

func _play_cut(shots: Array, next: String) -> void:
	if is_instance_valid(_nav):
		_nav.close_map()
	for site in _sites:
		if site.marker.visible:
			site.marker.set_meta("cut_hidden",true)
			site.marker.hide()
	speech.silence()
	_cut = shots.duplicate(true)
	for take in _cut:
		take[0] = maxf(take[0],speech.length_of(take[4]))
	_cut_elapsed = 0.0
	_cut_shot = -1
	_cut_duration = 0.0
	for shot in _cut:
		_cut_duration += float(shot[0])
	_cut_end = next
	_saved_input = street.player.accept_input
	street.player.accept_input = false
	street.player.velocity = Vector3.ZERO
	street.player.busy = false
	street.player.set_physics_process(false)
	street._hud_root.hide()
	if is_instance_valid(_map):
		_map.hide()
	_cinema.show()
	_camera.make_current()
	_tick_cut(0.0)

func _tick_cut(delta: float) -> void:
	_cut_elapsed += delta
	_story_frame(_cut_end,minf(_cut_duration,_cut_elapsed),_cut_duration,delta)
	_cinema_progress.value = 100.0*clampf(_cut_elapsed/maxf(_cut_duration,0.01),0.0,1.0)
	var titles := {"cleanup":"KERE VILLAGE","rescue_shelter":"THE FIRST MONSOON","weather_warning":"WEATHER BULLETIN","phone_complete":"EMERGENCY CALL","rescue_control":"ON THE WATER","assist":"EMERGENCY RESPONSE","unload":"SHELTER LANDING","rescue_cleanup":"AFTER THE WATER","meeting_complete":"ASSEMBLY PLAZA","commission":"COMMISSIONING DAY","finish":"BEFORE THE NEXT RAIN","storm":"MONSOON","construction":"THE BASIN"}
	_cinema_title.text = "NAMMA NAGAR   /   "+str(titles.get(_cut_end,"CHAPTER ONE"))
	if _cut_elapsed >= _cut_duration:
		_end_cut()
		return
	var elapsed := _cut_elapsed
	for i in range(_cut.size()):
		var shot: Array = _cut[i]
		var seconds: float = shot[0]
		if elapsed <= seconds:
			var a: Vector3 = shot[1]
			var b: Vector3 = shot[2]
			var target: Vector3 = shot[3]
			_camera.global_position = a.lerp(b,smoothstep(0.0,1.0,elapsed / seconds))
			if _cut_end=="rescue_shelter" and i==2:
				target = RESCUE_HOME+Vector3.UP
				_camera.global_position = target+Vector3(2.4,2.7,-5.0)
			if _cut_end=="storm" and i==2:
				target = DRAINS[0]
				_camera.global_position = target+Vector3(0.8,1.8,-1.45)
			if _cut_end=="assist" and _pending_site>=0 and _pending_site<3:
				var moving: Node3D = _residents[_pending_site].node
				target = moving.global_position+Vector3.UP*0.96
				_camera.global_position = target+Vector3(3.9,1.7,-3.6)
			if _cut_end=="unload" or (_cut_end=="rescue_cleanup" and i in [0,6]):
				target = LANDING+Vector3.UP*0.7
				_camera.global_position = target+Vector3(-2,1.6,-6.0)
			if _cut_end=="rescue_shelter" and i==2 and elapsed>2.0:
				target = Vector3(-10,1.0,0)
				_camera.global_position = target+Vector3(10,3.8,1.8)
			if _cut_end=="meeting_complete" and i>=2:
				target.y = maxf(target.y,1.05)
				if i in [2,3,4,5,6,7,8,9,10]:
					var speaker: Node3D = [_residents[1].node,_residents[0].node,_residents[2].node,street.player,_engineer,street.player,_engineer,street.player,_engineer][i-2]
					target = speaker.global_position+Vector3.UP*1.04
					_camera.global_position = target+Vector3(1.84 if i<5 else -1.65,0.45,-1.7)
					if i in [3,4]:
						_camera.global_position = target+Vector3(1.75,0.47,1.1)
					if i in [6,8,10]:
						_camera.global_position = target+Vector3(-1.85,0.6,1.4)
			if _cut_end=="recession":
				_cinema_title.text = _recession_caption(i)
			if _cut_end=="finish":
				replay.visible = i in [7,8] and storm_views[0]!=null and storm_views[1]!=null
				if replay.visible:
					replay.texture = storm_views[i-7]
				if i==9:
					var rise := smoothstep(.0,1.,elapsed/seconds)
					var near_point: Vector3 = street.player.global_position+Vector3.UP
					target = near_point.lerp(Vector3(27,2,17),rise)
					_camera.global_position = (near_point+Vector3(3,2,3)).lerp(Vector3(90,92,115),rise)+Vector3.UP*14*sin(rise*PI)
				if i==0:
					target = _residents[0].node.position+Vector3.UP
					_camera.global_position = target+Vector3(2.5,1.0,3.8)
				if i==1:
					target = _raju_auto.position+Vector3.UP if _story_outcome()=="A Resilient City" or not _second_exposure[1] else REFUGES[1]+Vector3.UP
					_camera.global_position = target+Vector3(1.9,1.4,-4.8)
				if i==2:
					target = _residents[2].node.position+Vector3.UP*0.88
					_camera.global_position = target+Vector3(-2.2,0.9,-3.0)
				if i in [3,4,5,6]:
					target = _residents[0].node.position+Vector3(0.35,1,0.1)
					_camera.global_position = target+Vector3(-1.28,0.54,2.4)
			if _cut_end=="commission" and i<4:
				_cinema_title.text = ["01   INLETS    →    COLLECTOR","02   SCREEN    →    SETTLING","03   MEDIA FILTER    →    BASIN","04   CONTROLLED OUTLET    •    %.1f m³ released"%proof_out][i]
			if _cut_end=="commission" and i in [5,6]:
				target = Vector3(32,1.05,89.8)
				_camera.global_position = target+Vector3(0.5,0.88,-3.4)
			if _cut_end=="rescue_control" and i!=1:
				target = _rescue_boat.global_position+Vector3.UP*0.8
				_camera.global_position = target+Vector3(3.5,2.2,-4.3)
			if _cut_end=="rescue_cleanup" and i==2:
				target = _rescue_truck.position+Vector3(-1,1.2,-0.5)
				_camera.global_position = target+Vector3(-5,3.3,-5.7)
			if _cut_end=="unload":
				target = _rescue_boat.global_position.lerp(LANDING,0.5)+Vector3.UP*0.6
				_camera.global_position = target+Vector3(-5,2.9,-4.9)
			if _cut_end=="rescue_shelter" and i==5:
				_rescue_room.show()
				_window_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
				target=RESCUE_ROOM+Vector3(.45,1.42,-1.25)
				_camera.global_position=RESCUE_ROOM+Vector3(-1.49,1.61,2.79-.48*elapsed/seconds)
			if _cut_end=="phone_complete":
				if i==0:
					target=RESCUE_ROOM+Vector3(.45,1.17,-.65)
					_camera.global_position=RESCUE_ROOM+Vector3(-2.01,1.58,2.87-.37*elapsed/seconds)
				street.player._pose.human.speaking=i in [0,2]
				street.player._pose.human.lifting=i in [0,2]
			if _cut_end=="finish" and i in [3,4,5,6]:
				var resident:Node3D=_residents[0].node
				resident.rotation.y=lerp_angle(resident.rotation.y,.57,1.-exp(-7.*delta))
				resident.get_meta("story_pose").human.speaking=i in [3,5]
				street.player._pose.human.speaking=i in [4,6]
				street.player._pose.human.aim=resident.global_position
				_camera.global_position=target+Vector3(-1.15,.46,2.67-.22*elapsed/seconds)
			var portrait:=_cut_end=="meeting_complete" and i>=2 and i<=10
			if portrait:
				var who:Node3D=[_residents[1].node,_residents[0].node,_residents[2].node,street.player,_engineer,street.player,_engineer,street.player,_engineer][i-2]
				var side:=1. if i<5 else -1.
				target=who.global_position+Vector3.UP*(1.165 if i==3 else 1.362)
				var shift:=smoothstep(0.,1.,elapsed/seconds)
				_camera.global_position=target+Vector3(side*(1.54-.145*shift),.127,(.54 if i==3 else (.57 if i==2 else (-.69 if i in [5,7,9] else .82)))+.13*shift)
				for rig in get_tree().get_nodes_in_group("kere_cast"):
					rig.speaking=rig.host==who and elapsed<seconds-.26
					rig.aim=who.global_position if rig.host!=who else (street.player.global_position if i<5 else _residents[0].node.global_position)
			if street.detail_world!=null:
				var focus:CameraAttributesPractical=street.detail_world.highlights
				focus.dof_blur_far_enabled=portrait and street._graphics_profile>=2
				focus.dof_blur_far_distance=_camera.global_position.distance_to(target)+.51
				focus.dof_blur_far_transition=3.
				focus.dof_blur_amount=.095
			_camera.look_at(target,Vector3.UP)
			_camera.fov = lerpf(65.0,62.0,smoothstep(0.0,1.0,elapsed/seconds))
			if portrait:_camera.fov=34.5
			if _cut_end=="finish" and i in [3,4,5,6]:_camera.fov=43.
			if _cut_end=="finish" and i>=9:_camera.fov=66.
			if _cut_end=="finish" and i==11:
				_cinema_title.text = ""
			if _cut_end=="cleanup" and i==_cut.size()-1:
				var follow: Camera3D = street.player.camera
				_camera.global_transform = _camera.global_transform.interpolate_with(follow.global_transform,smoothstep(0.25,1.0,elapsed/seconds))
			_subtitle.visible = not speech.catalog.has(str(shot[4]))
			_subtitle.text = str(shot[4]) + "\n[Enter] Skip cinematic"
			if _visual_tour and elapsed>=seconds*0.55 and elapsed-delta<seconds*0.55:
				_story_capture(stage+"-"+_cut_end+"-"+str(i)+"-mid")
			if _cut_shot != i:
				_cut_shot = i
				if _visual_tour:
					_story_capture(stage+"-"+_cut_end+"-"+str(i))
				if speech.catalog.has(str(shot[4])):
					speech.say(str(shot[4]))
				elif not _narration_voice.is_empty() and not _test_mode:
					DisplayServer.tts_speak(str(shot[4]),_narration_voice,75,1.0,1.05,i,true)
			return
		elapsed -= seconds

func _end_cut() -> void:
	speech.silence()
	if street.detail_world!=null:street.detail_world.highlights.dof_blur_far_enabled=false
	for rig in get_tree().get_nodes_in_group("kere_cast"):
		rig.speaking=false
		rig.lifting=false
		rig.aim=Vector3.INF
	if _cut.is_empty():
		return
	_cut_elapsed = _cut_duration
	_story_frame(_cut_end,_cut_duration,_cut_duration,0.016)
	_cut.clear()
	for site in _sites:
		if site.marker.has_meta("cut_hidden"):
			site.marker.remove_meta("cut_hidden")
			site.marker.visible = not site.done
	_camera.fov = 64.0
	if not _narration_voice.is_empty():
		DisplayServer.tts_stop()
	replay.hide()
	replay.texture = null
	_cinema.hide()
	street._hud_root.show()
	street.player.accept_input = _saved_input
	street.player.set_physics_process(not _driving)
	if _driving:
		_camera.make_current()
		if not _test_mode:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		street.player.camera.make_current()
		if not _test_mode:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _story_transition(_cut_end):
		return
	if _cut_end == "cleanup":
		stage = "cleanup"
		_cleanup_started_s = _chapter_time
		if not _checkpoint_loading:
			speech.say("Mr. Raghav (Municipal Officer): Let's start with the garbage collection. I've marked the first spot on your map.")
		print("CHAPTER_CLEANUP_READY")
	elif _cut_end == "rescue_shelter":
		for npc in street.npcs:
			if not npc.node.has_meta("story_controlled") and not npc.node.visible:
				shelters["Kere pedestrian"] = "north entrance"
		street.player.accept_input = false
		street.player.set_physics_process(false)
		_camera.make_current()
		# Finish the same hydrograph on skip. Leave the transition to the next tick.
		for step in range(2520):
			if _phase_elapsed>=STORM_TIME-0.017:
				break
			_tick_storm(1.0/60.0)
	elif _cut_end == "rescue_control":
		_rescue_control()
	elif _cut_end == "rescue_cleanup":
		_rescue_cleanup_start()
	elif _cut_end == "finish":
		_finish_chapter()
	_show_brief()

func _start_chapter_storm(number: int) -> void:
	# The only first-storm trigger is the final completed trash job.
	if number == 1 and (stage != "cleanup" or collected != TRASH.size()):
		return
	if number == 2 and (stage != "connect" or connected != LINKS.size() or not treatment_ready):
		return
	if number==1 and not _weather_warned:
		_story_warning()
		return
	if number==2 and not _commissioned:
		_story_save("commission")
		_story_commission()
		return
	if number == 1:
		_first_storm_time = _chapter_time
		_first_storm_wall_s = _wall_seconds()
		_write_timing("storm_trigger")
	elif _second_checkpoint.is_empty():
		_first_balance = runoff_m3-village_m3-basin_m3-discharge_m3
		_first_runoff = runoff_m3
		_first_village = village_m3
		_first_discharge = discharge_m3
		_capture_second_checkpoint()
	saved_outcome = ""
	recession_film = false
	road_reopened = false
	storm_views[1] = null
	if number==2 and storm_no==1:
		first_network = network_snapshot()
	grid.reset(0,number==2 and repairs==3)
	hydro_clock = 0
	retreat_ticks = 0
	pump_ticks = 0
	discharge_rate = 0
	spill_rate = 0
	warned = false
	service_at = -1
	worst_balance = 0.0
	storm_no = number
	officer_start = street.player.global_position
	for r in _residents:
		r.node.remove_meta("climbing")
	_disaster_shown = false
	stage = "first_storm" if number == 1 else "second_storm"
	phase = "storm"
	_phase_elapsed = 0.0
	village_m3 = 0.0
	basin_m3 = 0.0
	runoff_m3 = 0.0
	discharge_m3 = 0.0
	auto_stalled = false
	_clear_sites()
	street._hud_result.text = ""
	_play_cut(_story_storm_shots(number),"storm")
	print("CHAPTER_STORM_START ", number, " trash=", collected, " connections=", connected)

func _rain_curve(t: float) -> float:
	if t < 8.0:
		return smoothstep(0.0,8.0,t)
	if t < 30.0:
		return 1.0
	return 1.0 - smoothstep(30.0,STORM_TIME,t)

func _tick_storm(delta: float) -> void:
	var dt := minf(delta, STORM_TIME - _phase_elapsed)
	if dt <= 0.0:
		return
	var intensity := _rain_curve(_phase_elapsed + dt * 0.5)
	_phase_elapsed += dt
	hydro_clock += dt
	while hydro_clock>=0.0999999 and grid.step_count<420:
		hydro_clock -= 0.1
		_water_step(51.0*_rain_curve((grid.step_count+0.5)*0.1))
	var depth := village_m3 / AREA
	if storm_no == 1:
		first_peak = maxf(first_peak,depth)
		_first_peak_village = maxf(_first_peak_village,village_m3)
	else:
		second_peak = maxf(second_peak,depth)
		_second_peak_village = maxf(_second_peak_village,village_m3)
	_apply_light(0.78 * intensity)
	_apply_rain(intensity)
	if storm_no==1 and _first_visible_rain_wall_s<0.0 and intensity>=0.08:
		_first_visible_rain_wall_s = _wall_seconds()
		_write_timing("visible_rain")
	if storm_no==1 and _first_flood_wall_s<0.0 and depth>=0.05:
		_show_first_blockage(true)
		_first_flood_wall_s = _wall_seconds()
		_first_flood_game_s = _chapter_time
		_write_timing("area_average_depth_5cm")
	street.npc_pace = 1.0 + intensity * 0.6
	street.lightning_gap = Vector2(3.0,7.0)
	_apply_depth()
	_record_impact()
	_story_record_routes()
	_story_weather_people(dt)
	_east_warning(dt)
	_neighbours(dt)
	_exit_cabs(_phase_elapsed,dt)
	if storm_no==2 and _phase_elapsed>=33.0 and not recession_film and _cut.is_empty():
		_recession_story()
	if _phase_elapsed >= STORM_TIME - 0.0001:
		_apply_rain(0.0)
		_play_feedback(true)
		street.npc_pace = 1.0
		if storm_no == 1:
			first_snapshot = network_snapshot()
			phase = "report"
			if not _cut.is_empty():
				_end_cut()
			if _judge_demo:
				repairs = DRAINS.size()
				street.ward.place("desilt",11,18)
				_first_balance = runoff_m3-village_m3-discharge_m3
				for i in 3:
					grid.repair(i)
				while village_m3>0.000001:
					_water_step(0.0,true)
				_apply_depth()
				stage = "demo_planner"
				_play_cut([_shot(5.0,PLAZA,Vector3(5,4,4),"GUIDED DEMO  •  First storm measured. Rescue and repairs are omitted. Choose a design to compare against it.")],"demo_baseline")
				return
			stage = "rescue_house"
			_rescue_enter_room()
			street.set_status_line("Floodwater remains outside. Call rescue from home.")
			_story_save("house")
			print("RESCUE_HOUSE_READY")
		else:
			phase = "report"
			second_rain_end = network_snapshot()
			_road_plate(1)
			stage = "second_recovery"
			_recovery_left = 1.0
			hydro_clock = 0.0

func network_snapshot() -> Dictionary:
	return {"branches":grid.nodes(),"surface_m3":grid.remaining(),"infiltrated_m3":grid.percolated,"municipal_outfall_m3":grid.bypass,"peak_balance_error_m3":worst_balance,"max_step_error_m3":grid.peak_error,"screen_blockage":grid.screen_load,"maintenance_request_s":service_at,"maintenance_done":grid.maintenance,"available_m3_s":grid.available(),"street_peak_now_m":current_peak,"roads_closed_now":current_roads,"home_approaches_closed_now":current_homes}

func _water_step(incoming: float, pump := false) -> void:
	var dt := Grid.STEP
	var plant := storm_no==2
	runoff_m3 += incoming
	var controlled := minf(basin_m3,18.0*dt) if plant and connected==5 else 0.0
	basin_m3 -= controlled
	discharge_rate = controlled/dt
	outlet_m3 += controlled
	var spill := minf(maxf(0.0,basin_m3-plan_capacity*0.95),90.0*dt) if plant else 0.0
	basin_m3 -= spill
	spill_rate = spill/dt
	spillway_m3 += spill
	if plant and service_at>=0 and not grid.maintenance and (grid.step_count*dt-service_at)>=3.0:
		grid.maintenance = true
		grid.inlet[0] *= 0.1
		grid.screen_load *= 0.1
		_set_notice("Rake cycle complete • Market capacity %.0f m³/s" % grid.capacity(0))
	var limit := plan_flow if treatment_ready and connected==5 and _commissioned and built_stages.count(true)==5 else 0.0
	var moved := grid.step(incoming,plant,limit,plan_capacity-basin_m3 if plant else INF,pump)
	if plant and grid.inlet[0]>=0.16 and not warned:
		warned = true
		_set_notice("Market inlet restricted • N dispatch municipal rake crew")
	village_m3 = grid.remaining()
	discharge_m3 = outlet_m3+spillway_m3+grid.bypass+grid.percolated
	overflow_m3 = grid.held_peak
	worst_balance = maxf(worst_balance,absf(runoff_m3-village_m3-basin_m3-moved-discharge_m3))
	basin_m3 += moved
	treated_m3 += moved
	var load_kg := moved*SEDIMENT_IN
	var after_screen := load_kg*(1.0-SCREEN_CAPTURE)
	var after_settling := after_screen*(1.0-SETTLE_CAPTURE)
	var after_filter := after_settling*(1.0-FILTER_CAPTURE)
	captured_kg += load_kg-after_filter
	residual_kg += after_filter
	_treatment_rate = moved/dt
	stored_peak = maxf(stored_peak,basin_m3)

func _record_impact(history := true) -> void:
	var peak := 0.0
	var roads := 0
	var homes := 0
	for sample in _road_samples:
		var depth: float = street.water_depth_at(sample)
		peak = maxf(peak,depth)
		roads += int(depth >= 0.30)
	for sample in _home_samples:
		homes += int(street.water_depth_at(sample)>=0.45)
	current_peak = peak
	current_roads = roads
	current_homes = homes
	critical = 0
	for p in [Vector3(88,0,-26),Vector3(88,0,-18),Vector3(-42,0,0)]:
		critical += int(street.water_depth_at(p)>=0.25)
	if not history:
		return
	if storm_no == 1:
		_first_local_peak = maxf(_first_local_peak,peak)
		_first_roads = maxi(_first_roads,roads)
		_first_homes = maxi(_first_homes,homes)
	else:
		_second_local_peak = maxf(_second_local_peak,peak)
		_second_roads = maxi(_second_roads,roads)
		_second_homes = maxi(_second_homes,homes)

func _recede(seconds: float) -> void:
	hydro_clock += seconds
	while hydro_clock>=0.0999999:
		hydro_clock -= 0.1
		_water_step(0)
		retreat_ticks += 1
	_apply_depth()
	_record_impact(false)

func _tick_second_recovery(delta: float) -> void:
	# Bounded fast forward. Assess a physical state at fixed tick boundaries.
	hydro_clock += delta*(2.0 if _cut_end=="recession" and not _cut.is_empty() else 10.0)
	while hydro_clock>=0.0999999:
		hydro_clock -= 0.1
		_water_step(0)
		retreat_ticks += 1
		if retreat_ticks%10!=0:
			continue
		_apply_depth()
		_record_impact(false)
		_recovery_left = maxf(village_m3/AREA,(basin_m3/plan_capacity-0.84)*6.25)
		if _cut.is_empty() and ((current_peak<0.05 and village_m3<AREA*0.02 and basin_m3<plan_capacity*0.84) or retreat_ticks>=2400):
			phase = "ending"
			stage = "ending"
			hydro_clock = 0
			_story_ending()
			return

func _apply_depth() -> void:
	var depth := village_m3 / AREA
	street.set_water_now(depth if depth>0.000001 else -0.12)
	street.water.material_override.set_shader_parameter("branch_flow",Vector3(grid.rates[0],grid.rates[1],grid.rates[2])/75.0)
	street.water.material_override.set_shader_parameter("flow_strength",clampf(street.rain_intensity*0.7+0.25*float(connected==LINKS.size()),0.0,1.0))
	for i in valves.size():
		valves[i].visible = grid.rates[i]>0.05 and grid.remaining()>0.0
	if is_instance_valid(_basin):
		_basin.position.y = -plan_depth + basin_m3 / BASIN_AREA
		_basin.visible = basin_m3 > 2.0 and connected == LINKS.size()
		_basin.material_override.set_shader_parameter("night",0.35 * street.rain_intensity)
		_basin.material_override.set_shader_parameter("rain_strength",street.rain_intensity*0.8)
	if is_instance_valid(_outlet_flow):
		_outlet_flow.visible = discharge_rate>0
	if is_instance_valid(_spill_flow):
		_spill_flow.visible = spill_rate>0
	for flow in _flow_meshes:
		flow.visible = stage in ["second_storm","second_recovery","ending","explore"] and _treatment_rate > 0.01
	if is_instance_valid(_plant_label):
		_plant_label.text = "STORMWATER TREATMENT\n%s · %.0f m³/sim-s\nProcessed %.0f m³ · sediment %.0f kg" % ["FILTERING" if _treatment_rate > 0.01 and stage in ["second_storm","second_recovery","ending","explore"] else "READY / IDLE",_treatment_rate if stage in ["second_storm","second_recovery","ending","explore"] else 0.0,treated_m3,captured_kg]

func _marker(at: Vector3, wording: String, tint: Color) -> Node3D:
	var root := Node3D.new()
	_scene_root.add_child(root)
	root.position = at
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.65
	torus.outer_radius = 0.78
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	ring.material_override = mat
	ring.scale.y = 0.1
	ring.position.y = 0.035
	root.add_child(ring)
	var label := Label3D.new()
	label.text = wording
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 42
	label.pixel_size = 0.006
	label.outline_size = 8
	label.modulate = tint.lightened(0.35)
	label.position.y = 1.7
	root.add_child(label)
	return root

func _clear_sites() -> void:
	for site in _sites:
		if is_instance_valid(site.marker):
			site.marker.queue_free()
	_sites.clear()

func _add_site(at: Vector3, text: String, tint: Color, prop: Node3D = null) -> void:
	var pin := _marker(at,text,tint)
	for part in pin.get_children():
		if part is GeometryInstance3D: part.layers = 0
	_sites.append({"pos":at,"marker":pin,"prop":prop,"done":false})

func _setup_trash() -> void:
	_clear_sites()
	for i in range(TRASH.size()):
		var p: Vector3 = TRASH[i]
		var prop: Node3D = street.jobs._waste_node if i == 0 else street._part("trash_pile",p + Vector3(0,0,0.45 if p.z > 0 else -0.45))
		_add_site(p,"Trash %d" % (i+1),Color(1.0,0.62,0.16),prop)

# The street scene starts with a blocked grate from the standalone street jobs.
# Chapter 1 pairs that grate with its silt layer only after the storm begins.
func _show_first_blockage(blocked: bool) -> void:
	if _story_drain_waste.visible == blocked:
		return
	_story_drain_waste.visible = blocked
	var previous: Node3D = street._blocked_node
	street._blocked_node = street._part("drain_blocked" if blocked else "drain",previous.position)
	previous.hide()
	previous.queue_free()

func _setup_drains() -> void:
	_clear_sites()
	for i in range(DRAINS.size()):
		var p: Vector3 = DRAINS[i]
		var prop: Node3D = street._blocked_node if i == 0 else street._part("trash_pile",p + Vector3(0,0,0.4 if p.z > 0 else -0.4))
		_add_site(p,"D-0%d • %s • inspect & restore" % [i+1,Grid.LABELS[i]],Color(0.35,0.78,1.0),prop)

func _nearest_site(reach: float) -> int:
	var p: Vector3 = _active.body.global_position if _driving else street.player.global_position
	var best := -1
	for i in range(_sites.size()):
		if _sites[i].done or (stage == "connect" and i != connected):
			continue
		var q: Vector3 = _sites[i].pos
		var d := Vector2(p.x-q.x,p.z-q.z).length()
		if d < reach:
			reach = d
			best = i
	return best

const COLLECTION_S := 1.85
var collection := 0.0
var pickup_start := Vector3.ZERO
var pickup_scale := Vector3.ONE
var basket: Node3D

func _begin_collection(index: int) -> void:
	var prop: Node3D = _sites[index].prop
	if not is_instance_valid(prop):
		return
	pickup_start = prop.global_position
	pickup_scale = prop.scale
	var feet: Vector3 = street.player.global_position
	var forward := (pickup_start-feet).slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		forward = street.player.model.global_basis.z
	var side := Vector3.UP.cross(forward)
	basket = Node3D.new()
	_scene_root.add_child(basket)
	basket.position = feet+side*.68+forward*.21
	var ray := PhysicsRayQueryParameters3D.create(basket.position+Vector3.UP*.46,basket.position-Vector3.UP*.75,1,[street.player.get_rid()])
	var ground := street.get_world_3d().direct_space_state.intersect_ray(ray)
	if not ground.is_empty():
		basket.position.y = ground.position.y
	basket.rotation.y = atan2(forward.x,forward.z)
	var color := Color("396b60") if stage=="cleanup" else Color("a05b30")
	_box(basket,Vector3(0,.026,0),Vector3(.53,.052,.52),color)
	for sign_ in [-1,1]:
		_box(basket,Vector3(.25*sign_,.22,0),Vector3(.03,.44,.52),color)
		_box(basket,Vector3(0,.22,.245*sign_),Vector3(.47,.44,.03),color)
		_box(basket,Vector3(0,.35,.263*sign_),Vector3(.37,.055,.01),Color("ecdfba"))
	collection = 0

func _collect_frame(t: float) -> void:
	collection = sin(PI*smoothstep(.06,.91,t))
	if not is_instance_valid(basket) or _job_index<0 or _job_index>=_sites.size():
		return
	var prop: Node3D = _sites[_job_index].prop
	if not is_instance_valid(prop):
		return
	var hands: Vector3 = street.player.global_position+street.player.model.global_basis.z*.49+Vector3.UP*(.14+.62*smoothstep(.43,.7,t))
	var grip := smoothstep(.26,.51,t)
	var release := smoothstep(.63,.94,t)
	prop.global_position = pickup_start.lerp(hands,grip).lerp(basket.position+Vector3.UP*.14,release)+Vector3.UP*.21*sin(release*PI)
	prop.scale = pickup_scale*lerpf(1.,.26,grip)
	if _visual_tour and t>.57 and not has_meta(stage+"_lift"):
		set_meta(stage+"_lift",true)
		_story_capture(stage+"_lift")

func _interact() -> void:
	if _job_left > 0.0 or _dig_left > 0.0:
		return
	if stage == "excavate":
		if not _driving or _active.get("kind","") != "Bulldozer":
			_set_notice("Enter the bulldozer with F.")
			return
		var i := _nearest_site(4.0)
		if i < 0 or absf(_drive_speed) > 0.5:
			_set_notice("Stop at a marked excavation bay, then press E.")
			return
		if not _blade_down:
			_set_notice("Press B to lower the blade first.")
			return
		_job_index = i
		_dig_left = 4.0
		if is_instance_valid(_dig_dust):
			_dig_dust.emitting = true
		return
	if _driving or not stage in ["cleanup","post_cleanup","repair","connect"]:
		return
	var index := _nearest_site(2.5)
	if index < 0:
		return
	if stage=="repair" and street.water_depth_at(DRAINS[index])>0.08:
		_set_notice("Stand clear until municipal pumping lowers the water.")
		return
	_job_index = index
	_job_left = COLLECTION_S if stage in ["cleanup","post_cleanup"] else (_build_duration if stage == "connect" else 3.0)
	if stage=="repair":
		emergency_tool = Node3D.new()
		_scene_root.add_child(emergency_tool)
		emergency_tool.position = DRAINS[index]
		_story_tube(emergency_tool,Vector3(0,0.49,0),Vector3.UP,1.15,0.035,Color("d9a350"))
		_box(emergency_tool,Vector3(0,-0.05,0),Vector3(0.43,0.08,0.21),Color("465057"))
		_set_notice("Municipal inspection • clear grate and reconnect branch to collector")
	if stage == "connect" and index in [1,2,3]:
		# Temporary staged construction materials appear and rise while assembling the module.
		var pos: Vector3 = _sites[index].pos + Vector3(9,0,0)
		_build_preview = Node3D.new()
		_scene_root.add_child(_build_preview)
		_build_preview.position = pos
		for n in range(4):
			_box(_build_preview,Vector3(-3.0+n*2.0,0.65,0),Vector3(1.65,1.3,5.5),Color(0.65,0.62,0.52))
		_build_preview.scale.y = 0.10
	street.player.busy = true
	street.player.face_target = _sites[index].pos
	if stage in ["cleanup","post_cleanup"]:
		_begin_collection(index)
		if is_instance_valid(basket):
			street.player.face_target = pickup_start

func _finish_job() -> void:
	collection = 0
	if is_instance_valid(basket):
		basket.queue_free()
		basket = null
	if is_instance_valid(_build_preview):
		_build_preview.queue_free()
		_build_preview = null
	street.player.busy = false
	street.player.face_target = Vector3.INF
	if _job_index < 0 or _job_index >= _sites.size():
		return
	var prior_stage := stage
	var site := _sites[_job_index]
	site.done = true
	site.marker.hide()
	if stage == "cleanup":
		if is_instance_valid(site.prop):
			site.prop.queue_free()
		collected += 1
		_set_notice("Litter collected • %d / %d" % [collected,TRASH.size()])
		if collected == TRASH.size():
			# Keep the original ward prediction integration; do not use it as water depth.
			var err: String = street.ward.place("waste",12,18)
			if err.is_empty():
				street.ai.request_risk(street.ward)
			_start_chapter_storm(1)
	elif stage == "post_cleanup":
		if is_instance_valid(site.prop):
			site.prop.queue_free()
		_rescue_cleaned += 1
		if is_instance_valid(_rescue_mud) and _job_index<_rescue_mud.get_child_count():
			_rescue_mud.get_child(_job_index).hide()
		if _rescue_cleaned == RECOVERY_LITTER.size():
			if is_instance_valid(_rescue_mud):
				_rescue_mud.queue_free()
			stage = "repair"
			_setup_drains()
			speech.say("Neighbour: Thank you, officer. The rubbish under that grate is still holding the water back.")
			_set_notice("The branches are gone. Open the blocked drains to draw down the standing water.")
			print("RESCUE_CAMPAIGN_COMPLETE saved=3 cleared=2 cleanup=4 officer=true")
	elif stage == "repair":
		if is_instance_valid(emergency_tool):
			emergency_tool.queue_free()
		if _job_index==0:
			_show_first_blockage(false)
		elif is_instance_valid(site.prop):
			site.prop.queue_free()
		repairs += 1
		var before := grid.capacity(_job_index)
		grid.repair(_job_index)
		if _test_mode:
			print("BRANCH_RESTORED ",_job_index," ",before," -> ",grid.capacity(_job_index))
			assert(grid.capacity(_job_index)>before)
		_set_notice("%s chamber restored • %.0f m³/s available • H inspect" % [Grid.LABELS[_job_index],grid.capacity(_job_index)])
		street.audio.gurgle(site.pos)
		if repairs == DRAINS.size():
			var err: String = street.ward.place("desilt",11,18)
			if err.is_empty():
				street.ai.request_risk(street.ward)
			stage = "draining"
			_clear_sites()
	elif stage == "connect":
		match _job_index:
			0: _make_inlet()
			1: _build_screen()
			2: _build_settler()
			3: _build_filter()
			4: _make_outlet()
		connected += 1
		if connected < LINKS.size():
			_sites[connected].marker.show()
		else:
			treatment_ready = true
			_build_park()
			_clear_sites()
			if _test_mode:
				var nav_route: PackedVector2Array = _nav._route(Vector2(-12,0),Vector2(76,55))
				if _shelter.gates.size()!=3 or nav_route.size()<4:
					push_error("CHAPTER_TEST shelter/navigation setup failed")
					get_tree().quit(15)
				else:
					print("CHAPTER_TEST SHELTER_MAP PASS")
			print("CHAPTER_TREATMENT_READY stages=5")
			commissioning_pending = true
			_set_notice("Outlet connected. E authorize the engineer’s proof run.")
	_play_feedback(stage != prior_stage)
	_job_index = -1

func _set_notice(text: String) -> void:
	if speech != null and speech.catalog.has(text): speech.say(text)
	_notice = text
	_notice_left = 3.0

func _update_prompt() -> void:
	var text := ""
	if _notice_left > 0.0:
		text = _notice
	elif _job_left > 0.0:
		text = (str(LINK_NAMES[mini(connected,LINK_NAMES.size()-1)]) + " · %d%%" % int(100.0*(1.0-_job_left/_build_duration))) if stage == "connect" else "Working... %.1f s" % _job_left
	elif _dig_left > 0.0:
		text = "Excavating: %d%%" % int((1.0-_dig_left/4.0)*100.0)
	elif _driving:
		text = "WASD drive | Mouse orbit | V reset | Space brake | F exit"
		if _drive_stalled:
			text = "ENGINE STALLED — flood too deep | F exit when safe"
		elif _active.kind == "Bulldozer":
			text += " | B blade " + ("down" if _blade_down else "up") + " | E excavate"
	elif stage in ["rescue_house","boat_rescue"]:
		text = ""
	elif stage != "planning" and _nearest_site(2.5) >= 0:
		text = "[E] " + ("Collect litter" if stage in ["cleanup","post_cleanup"] else "Repair drain" if stage == "repair" else str(LINK_NAMES[mini(connected,LINK_NAMES.size()-1)]) if stage == "connect" else "Enter bulldozer with F")
	elif stage not in ["planning","ending","cleanup"]:
		var v := _nearest_vehicle()
		if not v.is_empty():
			text = "[F] Enter " + str(v.kind)
	if _notice_left <= 0.0 and _job_left <= 0.0 and _dig_left <= 0.0 and _near_site_gate():
		text = (text+" | " if not text.is_empty() else "") + ("[G] Close service gate" if _gate_is_open(_nearest_service_gate()) else "[G] Open service gate")
	street._hud_prompt.hide()
	if not is_instance_valid(_objective_panel):
		return
	_objective_panel.visible = not _map.visible and _cut.is_empty() and stage not in ["planning","ending"]
	var info := _objective_content()
	_objective_title.text = str(info[0])
	_objective_body.text = str(info[1])
	_objective_hint.text = text if not text.is_empty() else str(info[2]) + (" | U unstuck" if not _driving and stage not in ["planning","boat_rescue","rescue_house"] else "")
	_objective_hint.modulate = Color(1.0,0.76,0.58) if _notice_left > 0.0 else Color.WHITE
	_objective_progress.value = clampf(float(info[3]),0.0,1.0)*100.0

func _box(parent: Node3D, p: Vector3, size: Vector3, color: Color, solid := false) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = p
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	root.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		root.add_child(body)
	return root

func _build_site() -> void:
	var earth := Color(0.36,0.31,0.25)
	# Ground hole x 2..62, z 35..85 is created by street.gd; three removable covers start flush.
	_basin_floor = _box(_scene_root,Vector3(32,-BASIN_DEPTH-0.15,60),Vector3(60,0.3,50),Color(0.28,0.23,0.16),true)
	for i in range(3):
		var cover := _box(_scene_root,Vector3(32,-0.20,35.0+(i+0.5)*50.0/3.0),Vector3(60,0.4,50.0/3.0),earth,true)
		_covers.append(cover)
		_earth_surface(cover)
		var spoil := _box(_scene_root,Vector3(57,0.7,37.0+i*16.7),Vector3(6,1.4,5),Color(0.40,0.28,0.16))
		spoil.scale = Vector3.ONE * 0.02
		_spoil.append(spoil)
		_shape_spoil(spoil)
	var stone := _park_material("retaining_stone",Color.WHITE,preload("res://assets/bellandur_full/basin_stone.png"),0.55)
	for p in [Vector3(1.8,-2.25,60),Vector3(62.2,-2.25,60)]:
		var retaining := _box(_scene_root,p,Vector3(0.4,4.5,50.8),earth,true)
		(retaining.get_child(0) as MeshInstance3D).material_override = stone
	for p in [Vector3(32,-2.25,34.8),Vector3(32,-2.25,85.2)]:
		var retaining := _box(_scene_root,p,Vector3(60.8,4.5,0.4),earth,true)
		(retaining.get_child(0) as MeshInstance3D).material_override = stone
	var asphalt := Color(0.18,0.19,0.20)
	_box(_scene_root,Vector3(67,0.012,46),Vector3(7,0.024,86),asphalt)
	# Connected rear lanes now belong to street.gd, with one shared surface each.
	for z in range(7,89,6):
		_box(_scene_root,Vector3(67,0.027,z),Vector3(0.12,0.01,2.5),Color(0.8,0.79,0.70))
	_earth_surface(_basin_floor)
	var pm := PlaneMesh.new()
	pm.size = Vector2(59.7,49.7)
	pm.subdivide_width = 30
	pm.subdivide_depth = 25
	_basin = MeshInstance3D.new()
	_basin.mesh = pm
	var water_mat := street.water.material_override.duplicate() as ShaderMaterial
	water_mat.set_shader_parameter("half_size",pm.size/2.0)
	water_mat.set_shader_parameter("chapter_depth",0.0)
	water_mat.set_shader_parameter("flow_strength",0.16)
	water_mat.set_shader_parameter("mud",Color(0.22,0.36,0.34))
	water_mat.set_shader_parameter("deep",Color(0.12,0.23,0.24))
	_basin.material_override = water_mat
	_basin.position = Vector3(32,-BASIN_DEPTH,60)
	_scene_root.add_child(_basin)
	_basin.hide()

func _start_construction() -> void:
	phase = "morning"
	stage = "excavate"
	_apply_light(0.0)
	_apply_rain(0.0)
	street.set_status_line("Prevention: build a stormwater detention lake before the next rainfall.")
	_build_dozer()
	_clear_sites()
	for i in range(DIGS.size()):
		_add_site(DIGS[i],"Excavation bay %d" % (i+1),Color(1.0,0.74,0.12))
	_play_cut([
		[5.0,Vector3(79,16,32),Vector3(76,14,60),Vector3(32,0,60),"Emergency cleanup is not enough. A new stormwater basin will give the rain somewhere to go."],
		[4.0,Vector3(75,5,10),Vector3(73,4,17),Vector3(67,1,12),"Drive the bulldozer to the three marked bays and excavate the storage area."]
	],"construction")

func _build_fence() -> void:
	_park_fence(Vector2(1,34),Vector2(1,86),1.40)
	_park_fence(Vector2(63,34),Vector2(63,86),1.40)
	_park_fence(Vector2(1,34),Vector2(63,34),1.40)
	_park_fence(Vector2(1,86),Vector2(63,86),1.40)
	_park_finish_bars()
	_build_site_access()
	print("DETENTION_BASIN_RAILS_READY perimeter_m=228 service_road_clear=true")

func _build_dozer() -> void:
	_dozer = CharacterBody3D.new()
	_dozer.name = "ChapterBulldozer"
	_scene_root.add_child(_dozer)
	_dozer.position = Vector3(67,0.04,12)
	_dozer.collision_mask = 3
	_dozer.collision_layer = 2
	_dozer.add_to_group("chapter_vehicle")
	_dozer.floor_snap_length = 0.35
	_dozer.safe_margin = 0.015
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.9,2.95,4.9)
	cs.position = Vector3(0,1.49,0.3)
	cs.shape = shape
	_dozer.add_child(cs)
	var yellow := Color(0.95,0.64,0.07)
	var black := Color(0.09,0.10,0.10)
	for x in [-1.10,1.10]:
		_box(_dozer,Vector3(x,0.50,0),Vector3(0.76,0.95,3.75),black)
		for z in range(-7,8):
			_track_treads.append(_box(_dozer,Vector3(x,0.99,z*0.24),Vector3(0.78,0.07,0.13),Color(0.24,0.25,0.25)))
		_box(_dozer,Vector3(x,0.70,1.55),Vector3(0.17,0.20,1.35),yellow)
	_box(_dozer,Vector3(0,1.08,0),Vector3(1.65,0.7,3.35),yellow)
	_box(_dozer,Vector3(0,1.49,0.86),Vector3(1.55,0.65,1.38),yellow)
	_box(_dozer,Vector3(0,1.49,-0.65),Vector3(1.45,0.15,1.23),black)
	_box(_dozer,Vector3(0,1.65,-0.73),Vector3(0.68,0.18,0.60),black)
	_box(_dozer,Vector3(0,1.96,-1.02),Vector3(0.68,0.53,0.13),black)
	_box(_dozer,Vector3(0,1.84,-0.10),Vector3(0.96,0.24,0.22),black)
	_box(_dozer,Vector3(0,2.82,-0.65),Vector3(1.75,0.15,1.50),yellow)
	for x in [-0.78,0.78]:
		for z in [-1.28,-0.02]:
			_box(_dozer,Vector3(x,2.09,z),Vector3(0.10,1.40,0.10),black)
		_box(_dozer,Vector3(x,1.72,1.55),Vector3(0.22,0.14,0.12),Color(0.98,0.94,0.79))
	_box(_dozer,Vector3(0.62,2.15,0.67),Vector3(0.12,0.85,0.12),black)
	_blade = _box(_dozer,Vector3(0,0.5,2.15),Vector3(2.88,0.92,0.22),Color(0.36,0.38,0.39))
	_blade.rotation.x = -0.13
	_detail_dozer()
	street.detail_world.machines()
	_dozer_sound = _machine_audio(_dozer,Vector3(0,1.2,0.8),36.0)
	_dig_dust = CPUParticles3D.new()
	_dig_dust.emitting = false
	_dig_dust.amount = 72
	_dig_dust.lifetime = 0.85
	_dig_dust.direction = Vector3(0,1,0.3)
	_dig_dust.spread = 65.0
	_dig_dust.gravity = Vector3(0,-4.0,0)
	_dig_dust.initial_velocity_min = 0.8
	_dig_dust.initial_velocity_max = 2.1
	_dig_dust.scale_amount_min = 0.65
	_dig_dust.scale_amount_max = 1.6
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.045
	dust_mesh.height = 0.09
	dust_mesh.radial_segments = 6
	dust_mesh.rings = 3
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.48,0.35,0.22)
	dust_mesh.material = dust_mat
	_dig_dust.mesh = dust_mesh
	_blade.add_child(_dig_dust)
	_dig_dust.position = Vector3(0,-0.15,0.25)
	var name_tag := Label3D.new()
	name_tag.text = "BULLDOZER  •  F"
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.position.y = 3.15
	name_tag.pixel_size = 0.007
	_dozer.add_child(name_tag)
	_vehicles.append({"body":_dozer,"kind":"Bulldozer","size":Vector3(2.9,2.95,4.9),"limit":0.85,"speed":5.5,"seat":Vector3(0,0.93,-0.70),"wheels":[]})

func _toggle_dozer() -> void:
	_toggle_vehicle()

func _finish_dig() -> void:
	if is_instance_valid(_dig_dust):
		_dig_dust.emitting = false
	if _job_index < 0 or _job_index >= _covers.size():
		return
	var site := _sites[_job_index]
	var newly_done := not bool(site.done)
	if not site.done:
		site.done = true
		site.marker.hide()
		if is_instance_valid(_covers[_job_index]):
			_covers[_job_index].queue_free()
		excavated += 1
		_spoil[_job_index].scale = Vector3.ONE
	_blade.position.y = 0.68
	_blade_down = false
	_job_index = -1
	if excavated == DIGS.size():
		stage = "connect"
		_clear_sites()
		for i in range(LINKS.size()):
			_add_site(LINKS[i],LINK_NAMES[i],Color(0.30,0.78,1.0))
			if i != 0:
				_sites[i].marker.hide()
	if newly_done:
		_play_feedback(excavated==DIGS.size())

func _make_inlet() -> void:
	built_stages[0] = true
	var gray := Color(0.27,0.31,0.32)
	_box(_scene_root,Vector3(72,0.12,12),Vector3(2.2,0.24,1.4),gray)
	for i in range(7):
		_box(_scene_root,Vector3(71.12+i*0.29,0.25,12),Vector3(0.10,0.04,1.35),Color(0.09,0.11,0.12))
	# Route along the service strip to the screen; no direct village-to-lake link.
	_box(_scene_root,Vector3(72,0.05,20.5),Vector3(0.75,0.10,17),gray)
	_box(_scene_root,Vector3(67,0.055,3.9),Vector3(10.0,0.10,0.65),gray)
	_box(_scene_root,Vector3(72,0.055,7.95),Vector3(0.65,0.10,8.1),gray)
	_treatment_pipe(Vector3(72,0.24,29),Vector3(81,0.24,29),Color(0.36,0.24,0.13))
	_plant_water(Vector3(72,0.13,20.5),Vector2(0.55,17.0),Color(0.36,0.24,0.13))
	_plant_water(Vector3(67,0.13,3.9),Vector2(10.0,0.54),Color(0.36,0.24,0.13))

func _plant_water(at: Vector3, size: Vector2, tint: Color) -> void:
	_flow_strip(at,size)
	var mat := _flow_meshes.back().material_override as ShaderMaterial
	mat.set_shader_parameter("mud",tint)
	mat.set_shader_parameter("deep",tint.darkened(0.22))
	mat.set_shader_parameter("rain_strength",0.0)

func _treatment_pipe(a: Vector3,b: Vector3,tint: Color) -> void:
	# Above-ground pipe casing with a visible, color-coded inspection channel.
	_pipe(a,b,0.34,Color(0.24,0.30,0.32))
	var direction := (b-a).normalized()
	for fraction in [0.12,0.88]:
		var center := a.lerp(b,fraction)
		_detail_cylinder(_scene_root,center,0.40,0.11,direction,Color(0.45,0.49,0.49))
	var span := b-a
	_plant_water((a+b)*0.5+Vector3.UP*0.37,Vector2(maxf(absf(span.x),0.46),maxf(absf(span.z),0.46)),tint)
	var material := _flow_meshes.back().material_override as ShaderMaterial
	material.set_shader_parameter("flow_direction",Vector2(span.x,span.z).normalized())
	street.detail_world.intake(a,b)

func _tank(at: Vector3, title: String, tint: Color) -> void:
	var concrete := Color(0.56,0.59,0.57)
	_box(_scene_root,at+Vector3(0,0.12,0),Vector3(8.4,0.24,8.4),concrete,true)
	for x in [-4.0,4.0]:
		_box(_scene_root,at+Vector3(x,0.86,0),Vector3(0.35,1.6,8.4),concrete,true)
	for z in [-4.0,4.0]:
		_box(_scene_root,at+Vector3(0,0.86,z),Vector3(7.65,1.6,0.35),concrete,true)
	_plant_water(at+Vector3.UP*1.05,Vector2(7.5,7.5),tint)
	# Rims, corner supports and the status panel stay inside existing tank footprint.
	var rim := Color(0.31,0.37,0.38)
	for side in [-1.0,1.0]:
		_box(_scene_root,at+Vector3(side*4.0,1.69,0),Vector3(0.42,0.10,8.4),rim)
		_box(_scene_root,at+Vector3(0,1.69,side*4.0),Vector3(7.6,0.10,0.42),rim)
		for end in [-1.0,1.0]:
			_box(_scene_root,at+Vector3(side*3.98,0.85,end*3.98),Vector3(0.44,1.65,0.44),rim)
	street.detail_world.tank(at)
	_plant_control(at+Vector3(3.55,1.73,-3.45))
	var sign := _marker(at+Vector3(-4.8,0,0),title,Color(0.65,0.92,0.89))
	sign.get_child(0).hide()

func _build_screen() -> void:
	built_stages[1] = true
	var p := Vector3(85,0,29)
	_tank(p,"01 / DEBRIS SCREEN",Color(0.39,0.25,0.14))
	_shelter.add_stage(0)
	for i in range(11):
		_box(_scene_root,p+Vector3(-3.0,0.95,-3.3+i*0.66),Vector3(0.13,1.9,0.13),Color(0.19,0.23,0.25))
	# Removable litter collection skip, outside the service route.
	_box(_scene_root,p+Vector3(5.6,0.62,0),Vector3(2.0,1.24,2.8),Color(0.58,0.39,0.13),true)
	for i in range(5):
		var trapped := _box(_scene_root,p+Vector3(5.6,1.30,-0.9+i*0.45),Vector3(0.7,0.18,0.26),Color(0.32,0.24,0.16))
		trapped.hide()
		_screen_solids.append(trapped)

func _build_settler() -> void:
	built_stages[2] = true
	var p := Vector3(85,0,42)
	_tank(p,"02 / SEDIMENTATION",Color(0.28,0.35,0.25))
	_shelter.add_stage(1)
	_pump_sound = _machine_audio(_scene_root,p+Vector3(0,1.6,0),54.0)
	_treatment_pipe(Vector3(85,0.24,33.2),Vector3(85,0.24,37.8),Color(0.36,0.24,0.13))
	_box(_scene_root,p+Vector3(0,0.45,0),Vector3(6.5,0.18,6.5),Color(0.35,0.24,0.16))
	_box(_scene_root,p+Vector3(0,1.7,0),Vector3(8.2,0.25,0.60),Color(0.26,0.34,0.36),true)
	_plant_rotor = Node3D.new()
	_scene_root.add_child(_plant_rotor)
	_plant_rotor.position = p+Vector3.UP*1.42
	_box(_plant_rotor,Vector3.ZERO,Vector3(6.5,0.10,0.20),Color(0.67,0.72,0.72))
	_box(_plant_rotor,Vector3.ZERO,Vector3(0.20,0.10,6.5),Color(0.67,0.72,0.72))
	_box(_scene_root,p+Vector3(5.5,0.65,0),Vector3(2.0,1.3,2.6),Color(0.36,0.26,0.17),true)

func _build_filter() -> void:
	built_stages[3] = true
	var p := Vector3(85,0,55)
	_tank(p,"03 / MEDIA FILTRATION",Color(0.19,0.43,0.40))
	_shelter.add_stage(2)
	_treatment_pipe(Vector3(85,0.24,46.2),Vector3(85,0.24,50.8),Color(0.28,0.35,0.25))
	for i in range(3):
		_box(_scene_root,p+Vector3(-2.4+i*2.4,0.55,0),Vector3(2.0,0.5,6.8),[Color(0.48,0.42,0.30),Color(0.65,0.55,0.37),Color(0.33,0.40,0.39)][i])
	# Filtered runoff travels through final pipe to lake; no bypass.
	_treatment_pipe(Vector3(81,0.24,55),Vector3(74,0.24,55),Color(0.19,0.43,0.40))
	_treatment_pipe(Vector3(74,0.24,55),Vector3(74,0.24,60),Color(0.19,0.43,0.40))
	_treatment_pipe(Vector3(74,0.24,60),Vector3(62,0.24,60),Color(0.19,0.43,0.40))
	_pipe(Vector3(62,0.24,60),Vector3(61,-0.7,60),0.34,Color(0.24,0.30,0.32))
	var board := _marker(Vector3(94,0,55),"STORMWATER TREATMENT / NON-POTABLE",Color(0.61,0.92,0.80))
	board.get_child(0).hide()
	_plant_label = board.get_child(1) as Label3D
	_plant_label.position.y = 2.2

func _build_park() -> void:
	_shelter.finish_basin()
	for mound in _spoil:
		mound.hide()
	var walk := _park_material("walk",Color.WHITE,preload("res://assets/bellandur_full/park_pavers.png"),0.5)
	var grass := _park_material("lawn",Color.WHITE,preload("res://assets/bellandur_full/park_grass.png"),0.42)
	# Southern viewing promenade links to east-side service road without covering its lane.
	_park_surface(29.0,88.0,68.0,3.0,walk,0.055)
	_park_surface(30.0,92.7,65.0,6.0,grass,0.031)
	for x in [8.0,22.0,36.0,50.0]:
		_park_tree(Vector3(float(x),0,94.0),float(x)*0.2,1.0)
		_park_bench(Vector3(float(x),0,90.9),PI)
	for x in [15.0,43.0]:
		_park_lamp(Vector3(float(x),0,91.0))
	# Retain the original inlet/outlet, roof, water mesh, simulated capacity and work points.
	_box(_scene_root,Vector3(61.7,-0.9,60),Vector3(1.6,1.5,1.8),Color(0.22,0.24,0.25))
	_park_site_sign.text = "BASIN SERVICE ENTRANCE\n[G] OPEN / CLOSE GATE"
	_build_covered_inspection()
	_park_sign(Vector3(55.0,0,91.0),"STORMWATER STORAGE\nNO ENTRY BEYOND RAILING",PI,4.8)
	print("DETENTION_PARK_COMPLETE roof_preserved=true basin_capacity_unchanged=true")

func _flow_strip(at: Vector3, size: Vector2) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	var flow := MeshInstance3D.new()
	flow.mesh = pm
	var m := street.water.material_override.duplicate() as ShaderMaterial
	m.set_shader_parameter("half_size",size/2.0)
	m.set_shader_parameter("chapter_depth",0.0)
	m.set_shader_parameter("flow_strength",0.85)
	m.set_shader_parameter("flow_direction",Vector2(1,0) if size.x>size.y else Vector2(0,1))
	m.set_shader_parameter("edge_soft",0.08)
	flow.material_override = m
	flow.position = at
	_scene_root.add_child(flow)
	flow.hide()
	_flow_meshes.append(flow)

func _finish_chapter() -> void:
	if current_peak<0.05 and _unsafe_count()==0:
		_return_cabs()
		street.evacuation._reset_day()
		for npc in street.npcs:
			if not npc.node.has_meta("story_controlled"):
				npc.node.show()
		street.evacuation._last_storm = 2
		street.evacuation.set_physics_process(true)
		phase = "recovered"
		if _story_outcome()=="A Resilient City":
			_school_friend.show()
			_stall_buyer.show()
			_stall_buyer.position = Vector3(-17,0.25,-4.8)

	var reduction := 100.0 * (1.0 - second_peak/maxf(first_peak,0.001))
	var balance := runoff_m3 - village_m3 - basin_m3 - discharge_m3
	street.player.accept_input = false
	street.player.set_physics_process(false)
	_clear_sites()
	if is_instance_valid(_objective_panel):
		_objective_panel.hide()
	_card.show()
	_play_feedback(true)
	street.set_status_line("Chapter complete. Prevent flooding by planning ahead.")
	var report := {"census":_census(),"rescue_handoff":rescue_ledger,"roster":roster.duplicate(),"ever_at_risk":exposed.keys(),"lowest_safety":low_safety,"proof_pulse_m3":test_pulse,"proof_released_m3":proof_out,"inlets_inspected":grid.serviced.count(true),"total_civilians":roster.size(),"rain_end_second":second_rain_end,"maintenance_dispatch":service_at,"first_at_rain_end":first_snapshot,"first_network":first_network,"legacy_checkpoint":first_legacy,"second_network":network_snapshot(),"simulation":"Illustrative linked catchments, compressed time","processor":OS.get_processor_name(),"actual_outflow_m3":outlet_m3+spillway_m3+grid.bypass,"first_peak_m":first_peak,"second_peak_m":second_peak,"reduction_percent":reduction,"peak_stored_m3":stored_peak,"capacity_m3":plan_capacity,"construction_lakh":build_spent,"budget_remaining_lakh":street.ward.budget,"outlet_m3":outlet_m3,"spillway_m3":spillway_m3,"peak_deferred_per_step_m3":overflow_m3,"plan":PLANS[plan_index].name,"second_storm_mass_balance_error_m3":balance,"trash":collected,"drains":repairs,"excavated":excavated,"connected":connected}
	report.merge({"first_sampled_road_peak_m":_first_local_peak,"second_sampled_road_peak_m":_second_local_peak,"first_blocked_road_samples":_first_roads,"second_blocked_road_samples":_second_roads,"road_samples_total":_road_samples.size(),"first_exposed_home_approaches":_first_homes,"second_exposed_home_approaches":_second_homes,"home_samples_total":_home_samples.size(),"basin_ai_status":_planner_result.get("status","unavailable"),"selected_ml_prediction_m":_selected_ai_prediction,"ai_recommendation_index":_selected_ai_recommendation,"basin_ai_latency_ms":_planner_result.get("latency_ms",null),"basin_ai_synthetic_mae_m":_planner_result.get("mae_m",null)})
	report.merge({"community_safety_score":_safety_score(),"citizen_contacts":_citizen_contacts,"vehicle_crashes":_vehicle_contacts,"obstacle_contacts":_object_contacts})
	var sediment_balance := treated_m3*SEDIMENT_IN-captured_kg-residual_kg
	report.merge({"treatment_ready":treatment_ready,"treatment_capacity_m3_per_sim_s":TREATMENT_RATE,"treated_m3":treated_m3,"sediment_captured_kg":captured_kg,"sediment_residual_in_treated_flow_kg":residual_kg,"sediment_balance_error_kg":sediment_balance,"treatment_cost_lakh":TREATMENT_COST})
	var comparisons: Array = []
	for i in range(PLANS.size()):
		comparisons.append({"plan":PLANS[i].name,"cost_lakh":_cost(i),"nominal_reference_peak_m":_preview(PLANS[i]),"stress_reference_peak_m":_preview(PLANS[i],1.4)})
	report.merge({"model_name":_planner_result.get("model_name","NammaBasinSyntheticPredictor"),"device":_planner_result.get("device",null),"manual_first_choice_index":_manual_plan,"nominal_ai_recommendation_index":_chosen_recommendation,"reference_plan_trials":comparisons,"first_balance_error_m3":_first_balance,"first_runoff_m3":_first_runoff,"first_end_village_m3":_first_village,"first_discharge_m3":_first_discharge,"second_end_village_m3":village_m3,"second_end_basin_m3":basin_m3,"second_discharge_m3":discharge_m3,"first_peak_village_m3":_first_peak_village,"second_peak_village_m3":_second_peak_village,"second_runoff_m3":runoff_m3,"stall_events":_stall_events,"demo_reconstructed_baseline":_judge_demo,"chapter_elapsed_s":_chapter_time,"first_storm_elapsed_s":_first_storm_time,"test_run":_test_mode})
	# The report is composed after both simulation ledgers are finalized.
	report.merge({"second_storm_attempt":_second_attempt,"first_storm_wall_s":_first_storm_wall_s,"first_visible_rain_wall_s":_first_visible_rain_wall_s,"first_flood_wall_s":_first_flood_wall_s,"first_flood_game_s":_first_flood_game_s})
	report.merge({"handoff_people":handoff_people,"east_rescue_events":east_log,"east_received":handoff_people.values().count("received"),"plaza_peak_depth_m":plaza_max,"safe_independent":handoff_people.values().count("sheltered")+handoff_people.values().count("clear"),"maintenance_completed":grid.maintenance})
	_story_report(report)
	if _visual_tour:
		_save_perf()
	if not _test_mode:
		_save_perf()
		var archive := FileAccess.open("user://chapter1_report_attempt_%d.json" % _second_attempt,FileAccess.WRITE)
		if archive != null:
			archive.store_string(JSON.stringify(report,"\t"))
			archive.close()
	var file := FileAccess.open("user://chapter1_test_report.json" if _test_mode else "user://chapter1_report.json",FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report,"\t"))
		file.close()
	print("CHAPTER_ONE_COMPLETE ", JSON.stringify(report))
	if _test_mode:
		if _visual_tour:
			_story_capture("report")
			await get_tree().process_frame
			key(KEY_TAB)
			_story_capture("report-details")
			await get_tree().process_frame
			key(KEY_J)
			for k in 8:
				await get_tree().process_frame
			_story_capture("free-roam")
			await get_tree().process_frame
			print("TOUR_COMPLETE")
			street.finish_chapter_test(0)
			return
		if _second_attempt==1:
			print("LIVE_RESULT ",_story_outcome()," ",_census()," road_peak=",_second_local_peak," risk=",exposed)
			_test_retry_reference = {"second_peak":second_peak,"stored_peak":stored_peak,"treated":treated_m3,"budget":street.ward.budget,"spent":build_spent,"first_peak":first_peak}
			_retry_requested = true
			return
		var retry_ok := absf(second_peak-float(_test_retry_reference.second_peak))<0.002 and absf(stored_peak-float(_test_retry_reference.stored_peak))<0.5 and absf(treated_m3-float(_test_retry_reference.treated))<0.5 and absf(street.ward.budget-float(_test_retry_reference.budget))<0.001 and absf(build_spent-float(_test_retry_reference.spent))<0.001 and absf(first_peak-float(_test_retry_reference.first_peak))<0.001
		print("CHAPTER_TEST_RETRY ","PASS" if retry_ok else "FAIL")
		_finished_test = true
		var handoff_ok: bool = rescue_ledger.get("delivered",0)==3 and rescue_ledger.get("exposed",0)==0 and rescue_ledger.get("unaccounted",0)==0
		var before_explore := basin_m3
		key(KEY_J)
		_recede(0.5)
		var explore_ok := stage=="explore" and basin_m3<before_explore
		key(KEY_J)
		print("EXPLORE ",explore_ok," seat ticks ",seat_checks)
		var ok := handoff_ok and explore_ok and stage=="ending" and seat_checks>0 and _unsafe_count()==0 and worst_balance<0.05 and current_peak<0.05 and retry_ok and _delivered==3 and _aid_count==3 and _rescue_cleared==2 and collected == TRASH.size() and repairs == DRAINS.size() and excavated == DIGS.size() and connected == LINKS.size() and first_peak > 0.9 and second_peak < first_peak and absf(balance) < 0.05 and absf(_first_balance)<0.05 and plan_index==_test_plan and village_m3>=0.0 and basin_m3>=0.0 and basin_m3<=plan_capacity+0.001 and _test_local_depth and _test_jump_done and _test_camera_orbit and treatment_ready and treated_m3 > 0.0 and absf(sediment_balance) < 0.05
		print("CHAPTER_TEST ", "PASS" if ok else "FAIL")
		# Defer normal teardown; preserve original assertion result and all required markers.
		set_process(false)
		set_physics_process(false)
		street.finish_chapter_test(0 if ok else 2)

func _test_tick() -> void:
	# Explicit opt-in smoke test advances real state transitions; not a manual physics playtest.
	if not _cut.is_empty():
		if stage == "intro" and (street.rain.emitting or street.water.visible or not _camera.current):
			push_error("CHAPTER_TEST intro camera/dry-state failure")
			get_tree().quit(4)
			return
		if "--skip-all" in OS.get_cmdline_user_args():
			_end_cut()
		elif not _visual_tour:
			if _cut_end in ["assist","unload","rescue_cleanup","meeting_complete","commission","finish"]:
				_tick_cut(0.18)
			elif stage!="first_storm":
				_end_cut()
		return
	if stage == "cleanup" and (not _test_vehicle or not _test_jump_done):
		return
	if stage == "cleanup" and not _test_local_depth:
		advance()
		if stage != "cleanup" or street.rain.emitting:
			push_error("CHAPTER_TEST early rain/Enter triggered the storm")
			get_tree().quit(10)
			return
		street.set_water_now(1.0)
		var west: float = street.water_depth_at(Vector3(-40,0,0))
		var east: float = street.water_depth_at(Vector3(80,0,0))
		var edge: float = street.water_depth_at(Vector3(-110,0,-46))
		var side: float = street.water_depth_at(Vector3(-40,0,18.8))
		var connected_edge: float = street.water_depth_at(Vector3(-66,0,-46))
		street.set_water_now(-0.12)
		_test_local_depth = west > east and absf(west-east)>0.1 and connected_edge>0.05 and edge<0.002 and absf(side-west)>0.02 and not street.water.visible
		_test_local_depth = _test_local_depth and _stall_for_depth(false,0.35,0.35) and _stall_for_depth(true,0.30,0.35) and not _stall_for_depth(true,0.20,0.35)
		for v in _vehicles:
			var limit: float = v.limit
			_test_local_depth = _test_local_depth and _stall_for_depth(false,limit,limit) and not _stall_for_depth(false,maxf(0.0,limit-0.01),limit)
		print("CHAPTER_TEST_DEPTH ","PASS" if _test_local_depth else "FAIL")
	if stage == "rescue_house":
		street.player.global_position = RESCUE_ROOM+Vector3(2.0,0.1,-1.5)
		_rescue_interact()
		return
	if stage == "boat_rescue":
		if not _test_boat_controls:
			return
		_story_route_check()
		return
	if stage == "planning":
		if _planner_result.is_empty() and _ai_pid>0 and _test_elapsed<360:
			return
		if _visual_tour and has_meta("plan_hold") and _chapter_time<float(get_meta("plan_hold")):
			return
		if _visual_tour and not has_meta("plan_preview"):
			set_meta("plan_preview",true)
			_plan_revealed = true
			_show_plan()
			return
		_commit_plan()
		return
	if commissioning_pending:
		key(KEY_E)
		return
	if stage == "connect" and not _test_dozer_done:
		return
	if stage in ["cleanup","post_cleanup","repair","connect"] and _job_left <= 0.0 and not _sites.is_empty():
		for i in range(_sites.size()):
			if not _sites[i].done:
				street.player.global_position = _sites[i].pos + Vector3(0,0.1,0)
				_interact()
				if not _visual_tour:
					_job_left = minf(_job_left,0.1)
				elif stage in ["cleanup","post_cleanup","repair"]:
					street.player.global_position = _sites[i].pos+Vector3(.68,.06,-.34*signf(_sites[i].pos.z))
					if stage=="repair" and not has_meta("drain_image"):
						set_meta("drain_image",true)
						_story_capture("drain-restoration")
				break


# Shared vehicle registry: parked models become physical bodies, with one driver at a time.
func _register_parked() -> void:
	for spec in street.chapter_parked:
		var visual: Node3D = spec.visual
		var size: Vector3 = spec.size
		var transform_before := visual.global_transform
		var body := CharacterBody3D.new()
		body.name = str(spec.kind).replace(" ","")
		_scene_root.add_child(body)
		body.global_transform = transform_before
		visual.reparent(body,false)
		visual.transform = Transform3D.IDENTITY
		_add_vehicle_shape(body,size)
		var wheels: Array[Node3D] = []
		for wheel in visual.find_children("wheel_*","Node3D",true,false):
			wheels.append(wheel as Node3D)
		var seat := Vector3(0,0.15,0.45) if spec.kind == "Auto-rickshaw" else Vector3(0,0.40,size.z*0.18)
		_vehicles.append({"body":body,"kind":spec.kind,"size":size,"limit":spec.limit,"speed":spec.speed,"seat":seat,"wheels":wheels})
	# An original compact car with open side windows, visible cabin and seat.
	var car := CharacterBody3D.new()
	car.name = "ChapterCompactCar"
	_scene_root.add_child(car)
	car.position = Vector3(91,0.03,11.5)
	car.rotation.y = PI
	var size := Vector3(1.85,2.0,4.1)
	_add_vehicle_shape(car,size)
	var paint := Color(0.15,0.36,0.56)
	var dark := Color(0.10,0.12,0.14)
	_build_compact_chassis(car,paint)
	_vehicle_panel(car,Vector3(0,1.94,-0.20),Vector3(1.60,0.13,1.65),paint,0.3,0.35)
	# The glass is a visual only; the original vehicle collision envelope is retained.
	var windscreen := _vehicle_glass(car,Vector3(0,1.48,0.76),Vector3(1.44,0.84,0.035))
	windscreen.rotation.x = -0.26
	var rear_glass := _vehicle_glass(car,Vector3(0,1.48,-1.03),Vector3(1.44,0.84,0.035))
	rear_glass.rotation.x = 0.26
	_vehicle_panel(car,Vector3(0,0.43,1.97),Vector3(1.54,0.19,0.10),dark,0.05,0.68)
	_vehicle_panel(car,Vector3(0,0.43,-1.97),Vector3(1.54,0.19,0.10),dark,0.05,0.68)
	_vehicle_panel(car,Vector3(0,0.57,-2.025),Vector3(0.42,0.12,0.02),Color(0.9,0.89,0.78),0.0,0.6)
	_vehicle_panel(car,Vector3(0,0.57,2.025),Vector3(0.42,0.12,0.02),Color(0.9,0.89,0.78),0.0,0.6)
	for x in [-0.77,0.77]:
		for z in [-1.0,0.59]:
			_box(car,Vector3(x,1.48,z),Vector3(0.10,0.85,0.11),paint)
		if x < 0.0:
			_box(car,Vector3(x,1.02,-0.22),Vector3(0.14,0.40,1.62),paint)
		_vehicle_panel(car,Vector3(x*0.87,0.83,1.98),Vector3(0.31,0.17,0.08),Color(0.96,0.95,0.80),0.1,0.24,"head")
		_vehicle_panel(car,Vector3(x*0.87,0.83,-1.98),Vector3(0.31,0.17,0.08),Color(0.73,0.08,0.06),0.1,0.24,"tail")
		_vehicle_panel(car,Vector3(x*0.55,0.66,-2.01),Vector3(0.13,0.09,0.045),Color(0.85,0.88,0.91),0.1,0.25,"reverse")
		_vehicle_panel(car,Vector3(x*1.10,1.38,0.54),Vector3(0.15,0.14,0.25),dark,0.1,0.45)
		_vehicle_panel(car,Vector3(x*1.12,1.38,0.407),Vector3(0.12,0.11,0.02),Color(0.53,0.61,0.65),0.75,0.15)
	for x in [-0.40,0.40]:
		_box(car,Vector3(x,0.92,-0.25),Vector3(0.55,0.17,0.55),dark)
		_box(car,Vector3(x,1.22,-0.51),Vector3(0.55,0.53,0.12),dark)
	_box(car,Vector3(0,1.10,0.62),Vector3(1.44,0.22,0.22),dark)
	var door := Node3D.new()
	car.add_child(door)
	door.position = Vector3(0.77,1.02,0.59)
	_box(door,Vector3(0,0,-0.81),Vector3(0.14,0.40,1.62),paint)
	_box(door,Vector3(0.08,0.08,-0.95),Vector3(0.035,0.04,0.22),dark)
	var steering_wheel := MeshInstance3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.11
	rim.outer_radius = 0.16
	steering_wheel.mesh = rim
	steering_wheel.position = Vector3(0.40,1.28,0.38)
	steering_wheel.rotation.x = PI*0.35
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = dark
	steering_wheel.material_override = rim_mat
	car.add_child(steering_wheel)
	_vehicle_steering_wheel = steering_wheel
	var steering: Array[Node3D] = []
	var wheels: Array[Node3D] = []
	for x in [-0.88,0.88]:
		for z in [-1.27,1.27]:
			var pivot := Node3D.new()
			var swivel := Node3D.new()
			car.add_child(swivel)
			swivel.position = Vector3(x,0.32,z)
			swivel.add_child(pivot)
			if z > 0.0:
				steering.append(swivel)
			var tire := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.32
			mesh.bottom_radius = 0.32
			mesh.height = 0.19
			tire.mesh = mesh
			tire.rotation.z = PI/2.0
			var mat := StandardMaterial3D.new()
			mat.albedo_color = dark
			tire.material_override = mat
			pivot.add_child(tire)
			_box(pivot,Vector3(x*0.11,0,0),Vector3(0.03,0.44,0.06),Color(0.58,0.62,0.65))
			wheels.append(pivot)
	if street.has_method("decorate_chapter_car"):
		street.decorate_chapter_car(car,wheels)
	_vehicles.append({"body":car,"kind":"Compact car","size":size,"limit":0.35,"speed":12.0,"seat":Vector3(0.40,0.19,-0.25),"wheels":wheels,"door":door,"steering":steering})
	print("CHAPTER_VEHICLES_READY ",_vehicles.size())


# Cosmetic chassis and working lights. No collision shapes or gameplay positions added.
func _build_compact_chassis(car: Node3D, paint: Color) -> void:
	var points := PackedVector3Array([
		Vector3(-0.660,0.360,-1.980),
		Vector3(-0.660,0.720,-1.980),
		Vector3(-0.520,0.860,-1.980),
		Vector3(0.520,0.860,-1.980),
		Vector3(0.660,0.720,-1.980),
		Vector3(0.660,0.360,-1.980),
		Vector3(0.540,0.300,-1.980),
		Vector3(-0.540,0.300,-1.980),
		Vector3(-0.810,0.360,-1.800),
		Vector3(-0.810,0.850,-1.800),
		Vector3(-0.670,0.990,-1.800),
		Vector3(0.670,0.990,-1.800),
		Vector3(0.810,0.850,-1.800),
		Vector3(0.810,0.360,-1.800),
		Vector3(0.690,0.300,-1.800),
		Vector3(-0.690,0.300,-1.800),
		Vector3(-0.870,0.360,-1.320),
		Vector3(-0.870,0.960,-1.320),
		Vector3(-0.730,1.100,-1.320),
		Vector3(0.730,1.100,-1.320),
		Vector3(0.870,0.960,-1.320),
		Vector3(0.870,0.360,-1.320),
		Vector3(0.750,0.300,-1.320),
		Vector3(-0.750,0.300,-1.320),
		Vector3(-0.880,0.360,-0.780),
		Vector3(-0.880,0.820,-0.780),
		Vector3(-0.740,0.960,-0.780),
		Vector3(0.740,0.960,-0.780),
		Vector3(0.880,0.820,-0.780),
		Vector3(0.880,0.360,-0.780),
		Vector3(0.760,0.300,-0.780),
		Vector3(-0.760,0.300,-0.780),
		Vector3(-0.880,0.360,0.650),
		Vector3(-0.880,0.820,0.650),
		Vector3(-0.740,0.960,0.650),
		Vector3(0.740,0.960,0.650),
		Vector3(0.880,0.820,0.650),
		Vector3(0.880,0.360,0.650),
		Vector3(0.760,0.300,0.650),
		Vector3(-0.760,0.300,0.650),
		Vector3(-0.850,0.360,1.250),
		Vector3(-0.850,0.980,1.250),
		Vector3(-0.710,1.120,1.250),
		Vector3(0.710,1.120,1.250),
		Vector3(0.850,0.980,1.250),
		Vector3(0.850,0.360,1.250),
		Vector3(0.730,0.300,1.250),
		Vector3(-0.730,0.300,1.250),
		Vector3(-0.790,0.360,1.780),
		Vector3(-0.790,0.880,1.780),
		Vector3(-0.650,1.020,1.780),
		Vector3(0.650,1.020,1.780),
		Vector3(0.790,0.880,1.780),
		Vector3(0.790,0.360,1.780),
		Vector3(0.670,0.300,1.780),
		Vector3(-0.670,0.300,1.780),
		Vector3(-0.660,0.360,1.980),
		Vector3(-0.660,0.720,1.980),
		Vector3(-0.520,0.860,1.980),
		Vector3(0.520,0.860,1.980),
		Vector3(0.660,0.720,1.980),
		Vector3(0.660,0.360,1.980),
		Vector3(0.540,0.300,1.980),
		Vector3(-0.540,0.300,1.980)
	])
	var indices := PackedInt32Array([0, 1, 9, 0, 9, 8, 1, 2, 10, 1, 10, 9, 2, 3, 11, 2, 11, 10, 3, 4, 12, 3, 12, 11, 4, 5, 13, 4, 13, 12, 5, 6, 14, 5, 14, 13, 6, 7, 15, 6, 15, 14, 7, 0, 8, 7, 8, 15, 8, 9, 17, 8, 17, 16, 9, 10, 18, 9, 18, 17, 10, 11, 19, 10, 19, 18, 11, 12, 20, 11, 20, 19, 12, 13, 21, 12, 21, 20, 13, 14, 22, 13, 22, 21, 14, 15, 23, 14, 23, 22, 15, 8, 16, 15, 16, 23, 16, 17, 25, 16, 25, 24, 17, 18, 26, 17, 26, 25, 18, 19, 27, 18, 27, 26, 19, 20, 28, 19, 28, 27, 20, 21, 29, 20, 29, 28, 21, 22, 30, 21, 30, 29, 22, 23, 31, 22, 31, 30, 23, 16, 24, 23, 24, 31, 24, 25, 33, 24, 33, 32, 25, 26, 34, 25, 34, 33, 26, 27, 35, 26, 35, 34, 27, 28, 36, 27, 36, 35, 28, 29, 37, 28, 37, 36, 29, 30, 38, 29, 38, 37, 30, 31, 39, 30, 39, 38, 31, 24, 32, 31, 32, 39, 32, 33, 41, 32, 41, 40, 33, 34, 42, 33, 42, 41, 34, 35, 43, 34, 43, 42, 35, 36, 44, 35, 44, 43, 36, 37, 45, 36, 45, 44, 37, 38, 46, 37, 46, 45, 38, 39, 47, 38, 47, 46, 39, 32, 40, 39, 40, 47, 40, 41, 49, 40, 49, 48, 41, 42, 50, 41, 50, 49, 42, 43, 51, 42, 51, 50, 43, 44, 52, 43, 52, 51, 44, 45, 53, 44, 53, 52, 45, 46, 54, 45, 54, 53, 46, 47, 55, 46, 55, 54, 47, 40, 48, 47, 48, 55, 48, 49, 57, 48, 57, 56, 49, 50, 58, 49, 58, 57, 50, 51, 59, 50, 59, 58, 51, 52, 60, 51, 60, 59, 52, 53, 61, 52, 61, 60, 53, 54, 62, 53, 62, 61, 54, 55, 63, 54, 63, 62, 55, 48, 56, 55, 56, 63, 0, 2, 1, 56, 57, 58, 0, 3, 2, 56, 58, 59, 0, 4, 3, 56, 59, 60, 0, 5, 4, 56, 60, 61, 0, 6, 5, 56, 61, 62, 0, 7, 6, 56, 62, 63])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		surface.add_vertex(points[index])
	surface.generate_normals()
	var shell := MeshInstance3D.new()
	shell.name = "CompactChamferedChassis"
	shell.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = paint
	material.metallic = 0.25
	material.roughness = 0.36
	shell.material_override = material
	car.add_child(shell)

func _vehicle_panel(parent: Node3D, at: Vector3, size: Vector3, color: Color, metallic: float, roughness: float, lamp: String = "") -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	model.mesh = mesh
	model.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if not lamp.is_empty():
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.0
		if not _car_lamp_materials.has(lamp):
			_car_lamp_materials[lamp] = []
		_car_lamp_materials[lamp].append(material)
	model.material_override = material
	parent.add_child(model)
	return model

func _vehicle_glass(parent: Node3D, at: Vector3, size: Vector3) -> MeshInstance3D:
	var model := _vehicle_panel(parent,at,size,Color(0.42,0.58,0.66,0.28),0.12,0.15)
	var material := model.material_override as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return model

func _setup_vehicle_lights() -> void:
	for record in _vehicles:
		var body: CharacterBody3D = record.body
		var size: Vector3 = record.size
		var lamps: Array[SpotLight3D] = []
		for side in [-1.0,1.0]:
			var lamp := SpotLight3D.new()
			lamp.name = "HeadlampLeft" if side<0.0 else "HeadlampRight"
			lamp.position = Vector3(size.x*0.32*float(side),minf(size.y*0.43,1.25),size.z*0.5+0.04)
			lamp.rotation = Vector3(-0.08,PI,0)
			lamp.light_color = Color(1.0,0.93,0.81)
			lamp.light_energy = 2.2
			lamp.spot_range = 24.0
			lamp.spot_angle = 34.0
			lamp.shadow_enabled = false
			lamp.visible = false
			body.add_child(lamp)
			lamps.append(lamp)
		body.set_meta("chapter_headlamps",lamps)
	_vehicle_lights_ready = true
	print("CHAPTER_VEHICLE_VISUALS_READY bodies=",_vehicles.size()," compact_shell=true")

func _update_vehicle_lights() -> void:
	if not _vehicle_lights_ready:
		return
	var active_body: CharacterBody3D = _active.get("body",null) as CharacterBody3D
	var lit: bool = _driving and (_manual_headlights or street.rain_intensity>0.12) and _cut.is_empty() and stage not in ["planning","ending"]
	for record in _vehicles:
		var body: CharacterBody3D = record.body
		var lamps: Array = body.get_meta("chapter_headlamps",[])
		for lamp in lamps:
			if is_instance_valid(lamp):
				lamp.visible = lit and body == active_body
	var compact_active: bool = _driving and _active.get("kind","") == "Compact car"
	for key in _car_lamp_materials:
		var energy := 0.0
		if compact_active:
			if key == "head":
				energy = 2.5 if lit else 0.0
			elif key == "tail":
				energy = 3.0 if _lamp_brake else (0.7 if lit else 0.0)
			elif key == "reverse":
				energy = 2.1 if _lamp_reverse else 0.0
		for mat in _car_lamp_materials[key]:
			mat.emission_energy_multiplier = energy

func _test_vehicle_visuals(car: CharacterBody3D) -> bool:
	var shell := car.get_node_or_null("CompactChamferedChassis") as MeshInstance3D
	if shell == null or shell.mesh == null or shell.mesh.get_surface_count() != 1:
		return false
	var lamps: Array = car.get_meta("chapter_headlamps",[])
	if lamps.size()!=2 or _car_lamp_materials.size()!=3:
		return false
	_manual_headlights = true
	_lamp_brake = true
	_lamp_reverse = true
	_update_vehicle_lights()
	var result: bool = lamps[0].visible and lamps[1].visible
	for key in ["head","tail","reverse"]:
		var mats: Array = _car_lamp_materials.get(key,[])
		if mats.size()!=2:
			result = false
		else:
			for mat in mats:
				result = result and mat.emission_energy_multiplier>0.0
	_manual_headlights = false
	_lamp_brake = false
	_lamp_reverse = false
	_update_vehicle_lights()
	result = result and not lamps[0].visible and not lamps[1].visible
	return result

func _add_vehicle_shape(body: CharacterBody3D, size: Vector3) -> void:
	body.collision_layer = 2
	body.add_to_group("chapter_vehicle")
	body.collision_mask = 3
	body.floor_snap_length = 0.25
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position.y = size.y/2.0 + 0.03
	body.add_child(collider)

func _stall_for_depth(previous: bool, depth: float, limit: float) -> bool:
	return depth >= limit or (previous and depth > limit * 0.72)

func _vehicle_depth(v: Dictionary) -> float:
	var body: CharacterBody3D = v.body
	var center := body.global_position
	var offset := body.global_transform.basis.z * float(v.size.z)*0.34
	var d: float = street.water_depth_at(center)
	d = maxf(d,street.water_depth_at(center+offset))
	return maxf(d,street.water_depth_at(center-offset))

func _nearest_vehicle() -> Dictionary:
	var best: Dictionary = {}
	var distance := 3.7
	for v in _vehicles:
		var body: CharacterBody3D = v.body
		if not is_instance_valid(body):
			continue
		var local := body.to_local(street.player.global_position)
		var size: Vector3 = v.size
		var horizontal := Vector2(maxf(absf(local.x)-size.x/2.0,0.0),maxf(absf(local.z)-size.z/2.0,0.0)).length()
		if horizontal < distance and absf(local.y) < 1.5:
			distance = horizontal
			best = v
	return best if distance < 1.6 else {}

func _safe_exit(v: Dictionary) -> Vector3:
	var body: CharacterBody3D = v.body
	var size: Vector3 = v.size
	var state := street.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.7
	for distance in [0.70,1.25,1.80]:
		for offset in [Vector3(size.x/2.0+distance,0,0),Vector3(-size.x/2.0-distance,0,0),Vector3(0,0,size.z/2.0+distance),Vector3(0,0,-size.z/2.0-distance)]:
			var at := body.to_global(offset)
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.3,at-Vector3.UP*1.6,1,[street.player.get_rid()])
			var hit := state.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y < 0.65:
				continue
			var p: Vector3 = hit.position + Vector3.UP*0.08
			if absf(p.y-body.global_position.y)>0.55:
				continue
			if absf(p.x)>107.0 or absf(p.z)>107.0:
				continue
			if street.water_depth_at(p)>1.2:
				continue
			var access := PhysicsRayQueryParameters3D.create(body.global_position+Vector3.UP*0.85,p+Vector3.UP*0.85,3,[body.get_rid(),street.player.get_rid()])
			if not state.intersect_ray(access).is_empty():
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = capsule
			q.transform = Transform3D(Basis.IDENTITY,p+Vector3.UP*0.88)
			q.collision_mask = 3
			q.exclude = [street.player.get_rid()]
			if state.intersect_shape(q,1).is_empty():
				return p
	return Vector3.INF

func _toggle_vehicle() -> void:
	if _dig_left > 0.0 or _job_left > 0.0 or _mount_left > 0.0 or not _cut.is_empty() or stage in ["planning","ending"]:
		return
	if _driving:
		if absf(_drive_speed)>0.6:
			_set_notice("Brake before exiting.")
			return
		var exit_point := _safe_exit(_active)
		if exit_point == Vector3.INF:
			_set_notice("No clear exit. Try moving away from the obstacle or wait for water to recede.")
			return
		var body: CharacterBody3D = _active.body
		body.velocity = Vector3.ZERO
		_driving = false
		_drive_speed = 0.0
		_drive_stalled = false
		street.player.global_position = exit_point
		street.player.rotation.y = 0.0
		street.player.pivot.rotation.y = body.rotation.y + PI
		street.player.velocity = Vector3.ZERO
		street.player.chapter_unseat_pose()
		if not _test_mode:
			var model:Node3D=street.player.model
			model.position=street.player.to_local(body.to_global(_active.seat)).limit_length(1.15)
			model.position.y=maxf(.02,model.position.y)
			var leave:=create_tween()
			leave.tween_property(model,"position",Vector3.ZERO,.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		street.player.collision_layer = _saved_layer
		street.player.collision_mask = _saved_mask
		street.player.accept_input = true
		street.player.set_physics_process(true)
		street.player.camera.make_current()
		_animate_door(_active)
		_active.clear()
		_lamp_brake = false
		_lamp_reverse = false
		_update_vehicle_lights()
		print("CHAPTER_VEHICLE_EXIT")
		return
	var v := _nearest_vehicle()
	if v.is_empty():
		_set_notice("Walk closer to a parked vehicle.")
		return
	if street.water_depth_at(street.player.global_position)>1.2:
		_set_notice("Too deep to board from here.")
		return
	# Require line of sight to vehicle, so doors cannot be operated through a wall.
	var body: CharacterBody3D = v.body
	var ray := PhysicsRayQueryParameters3D.create(street.player.global_position+Vector3.UP*0.9,body.global_position+Vector3.UP*0.9,3,[street.player.get_rid()])
	var hit := street.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider != body:
		_set_notice("Vehicle access is blocked.")
		return
	_active = v.duplicate()
	_driving = true
	_steer_input=0.
	_lamp_brake = false
	_lamp_reverse = false
	_drive_speed = 0.0
	_drive_stalled = _stall_for_depth(bool(body.get_meta("chapter_stalled",false)),_vehicle_depth(v),float(v.limit))
	_saved_layer = street.player.collision_layer
	_saved_mask = street.player.collision_mask
	street.player.velocity = Vector3.ZERO
	street.player.collision_layer = 0
	street.player.collision_mask = 0
	street.player.accept_input = false
	street.player.set_physics_process(false)
	if not _test_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_mount_from = street.player.global_position
	_mount_left = 0.0 if _test_mode else 0.40
	if _test_mode:
		street.player.global_position = body.to_global(v.seat)
	_animate_door(v)
	street.player.rotation.y = body.rotation.y
	street.player.chapter_seat_pose()
	_orbit_yaw = 0.0
	_orbit_pitch = 0.46
	_orbit_distance = 8.6 if body == _dozer else 7.0
	_camera.global_position = _vehicle_camera_target(body)
	_camera.look_at(body.global_position+Vector3.UP*1.6,Vector3.UP)
	_camera.make_current()
	print("CHAPTER_VEHICLE_ENTER ",v.kind)

func _animate_door(v: Dictionary) -> void:
	if v.has("door") and not _test_mode:
		var door: Node3D = v.door
		var tween := create_tween()
		tween.tween_property(door,"rotation:y",-0.95,0.20)
		tween.tween_interval(0.20)
		tween.tween_property(door,"rotation:y",0.0,0.28)

func traffic_blocked(at: Vector3) -> bool:
	for v in _vehicles:
		var body: CharacterBody3D = v.body
		if not is_instance_valid(body):
			continue
		var local := body.to_local(at)
		var size: Vector3 = v.size
		if absf(local.x)<size.x/2.0+0.8 and absf(local.z)<size.z/2.0+0.8:
			return true
	return false

func basin_depth_at(p: Vector3) -> float:
	if excavated == DIGS.size() and p.x>2.0 and p.x<62.0 and p.z>35.0 and p.z<85.0:
		return maxf(0.0,-plan_depth+basin_m3/BASIN_AREA-p.y)
	return 0.0

func _open_plan() -> void:
	if is_instance_valid(_nav):
		_nav.close_map()
	stage = "planning"
	phase = "morning"
	_map.hide()
	_plan_revealed = false
	_manual_plan = -1
	_scenario_index = 0
	_budget_cap = -1.0
	if _test_mode and _qa_slot.is_empty():
		_start_basin_ai()
		# Exercise the same capped council grant offered by the planning panel.
		if _test_plan==2 and street.ward.budget<19.0:
			key(KEY_G)
		plan_index = _test_plan
		_manual_plan = _test_plan
		_plan_revealed = true
	_planning_saved_input = street.player.accept_input
	street.player.accept_input = false
	street.player.velocity = Vector3.ZERO
	street.player.set_physics_process(false)
	_apply_light(0.0)
	_apply_rain(0.0)
	street.set_status_line("Plan before building: compare storage capacity, pipe throughput and budget.")
	_show_plan()

func _preview(plan: Dictionary, severity: float = 1.0) -> float:
	var tag := str(plan.name)+str(severity)
	if trial_peaks.has(tag):
		return trial_peaks[tag]
	var trial := Grid.new()
	trial.fraction = grid.fraction.duplicate()
	trial.reset(0,true)
	var b := 0.0
	var peak := 0.0
	var road := 0.0
	var samples := PackedVector3Array()
	for p in _road_samples:
		samples.append(grid.weights(p))
	var cap := BASIN_AREA*float(plan.depth)
	for i in 420:
		b -= minf(b,1.8)
		b -= minf(maxf(0,b-cap*0.95),9.0)
		b += trial.step(51.0*severity*_rain_curve((i+0.5)*0.1),true,plan.flow,cap-b)
		peak = maxf(peak,trial.remaining()/AREA)
		for w in samples:
			road = maxf(road,trial.head.dot(w))
	trial_peaks[tag] = peak
	trial_roads[tag] = road
	return peak

func _effective_budget() -> float:
	return street.ward.budget if _budget_cap < 0.0 else minf(street.ward.budget,_budget_cap)

func _cost(i: int) -> float:
	var p: Dictionary = PLANS[i]
	return float(p.dig_cost)+float(p.pipe_cost)+1.0+TREATMENT_COST

func _prediction_for(i: int, scenario: int) -> float:
	var keys := ["predictions","moderate_predictions_m","stress_predictions_m"]
	var values: Array = _planner_result.get(keys[scenario],[])
	if _planner_result.get("status","") == "openvino" and values.size()==3:
		return float(values[i])
	return _preview(PLANS[i],[1.0,1.2,1.4][scenario])

func _recommend(scenario: int, budget: float) -> int:
	# 25 cm nominal gameplay target. Stress scenario separately visible.
	for i in range(PLANS.size()):
		var severity: float = [1.0,1.2,1.4][scenario]
		_preview(PLANS[i],severity)
		if _cost(i)<=budget and _prediction_for(i,scenario)<=0.25 and trial_roads[str(PLANS[i].name)+str(severity)]<0.30 and grid.available()>=minf(PLANS[i].flow,TREATMENT_RATE):
			return i
	return -1

func _show_plan() -> void:
	_card_text.add_theme_font_size_override("font_size",15)
	var text := "INFRASTRUCTURE PLANNER\nSame storm, different investments • area-average depths\nBudget ₹%.1fL / cap ₹%.1fL • treatment included\n" % [street.ward.budget,_effective_budget()]
	for i in range(PLANS.size()):
		var p: Dictionary = PLANS[i]
		text += "[%d] %s%s · ₹%.0fL · %.0f m³ · %s\n" % [i+1,p.name," ←" if plan_index==i and _plan_revealed else "",_cost(i),BASIN_AREA*float(p.depth),"affordable" if _cost(i)<=_effective_budget() else "over cap"]
		if _plan_revealed:
			text += "     %.0f m³/s max   •   %.0f cm nominal   /   %.0f (+20%%)   /   %.0f (+40%%)\n" % [minf(float(p.flow),TREATMENT_RATE),100.0*_prediction_for(i,0),100.0*_prediction_for(i,1),100.0*_prediction_for(i,2)]
	var genuine: bool = _planner_result.get("status","")=="openvino"
	text += "\nSource: " + ("OpenVINO %s • %.2f ms/batch" % [_planner_result.get("device",""),float(_planner_result.get("latency_ms",0.0))] if genuine else "Deterministic simulation fallback (AI pending/unavailable)")
	if _plan_revealed:
		_selected_ai_recommendation = _recommend(_scenario_index,_effective_budget()) if genuine else -1
		var suggested := _recommend(_scenario_index,_effective_budget())
		text += "\nWhat-if: %s • mean ≤25 cm • roads <30 cm" % ["nominal","+20% runoff","+40% runoff"][_scenario_index]
		text += "\n" + ("AI" if genuine else "Rule") + (": %s is the cheapest plan meeting target." % PLANS[suggested].name if suggested>=0 else ": no affordable design meets target.")
		var severity: float = [1.0,1.2,1.4][_scenario_index]
		var selected: Dictionary = PLANS[plan_index]
		_preview(selected,severity)
		text += "\nNetwork trial • worst road %.0f cm • collector %.0f m³/s" % [100*trial_roads[str(selected.name)+str(severity)],grid.available()]
		text += "\n%s   •   First choice %s" % ["Road warning likely" if trial_roads[str(selected.name)+str(severity)]>=.30 else "Road trial below warning",PLANS[_manual_plan].name]
		text += "\n[R] Rain scenario  [- / =] Budget cap  [1–3] Choose  [Enter] Build"
	else:
		text += "\nChoose a design [1–3] first to reveal predictions."
	text += "\nDrains and storage reduce flooding. Larger storms can exceed both."
	if street.ward.budget<19.0 and _project_funding==0.0:
		text += "\n[G] Request up to ₹2L in simulated municipal co-funding"
	text += "\nSynthetic training storms   •   Your build faces the same rain again."
	if _plan_revealed and _planner_result.is_empty():
		text += "\nWaiting for the local planner…"
	elif _plan_revealed and _cost(plan_index)>_effective_budget()+.001:
		text += "\nOver budget. Choose a smaller plan or change the cap."
	_card_text.text = text
	_card.show()
	if _visual_tour and _plan_revealed and _planner_result.get("status","")=="openvino" and not has_meta("plan_image"):
		set_meta("plan_image",true)
		set_meta("plan_hold",_chapter_time+.45)
		_story_capture("planning")

func _commit_plan() -> void:
	if _planner_result.is_empty() and _ai_pid>0:
		_set_notice("Waiting for the local model. The comparison will appear here.")
		return
	var p: Dictionary = PLANS[plan_index]
	var cost := float(p.dig_cost)+float(p.pipe_cost)+1.0+TREATMENT_COST
	if _effective_budget()+0.001<cost:
		_set_notice("Not enough budget; choose a smaller plan.")
		return
	var predictions: Array = _planner_result.get("predictions",[])
	if _planner_result.get("status","")=="openvino" and predictions.size()==3:
		_selected_ai_prediction = float(predictions[plan_index])
	_chosen_recommendation = _recommend(0,_effective_budget()) if _planner_result.get("status","")=="openvino" else -1
	street.ward.budget -= cost
	street.ward.spent_today += cost
	build_spent = cost
	plan_depth = float(p.depth)
	plan_flow = float(p.flow)
	plan_capacity = BASIN_AREA*plan_depth
	_basin_floor.position.y = -plan_depth-0.15
	_card.hide()
	street.player.accept_input = _planning_saved_input
	street.player.set_physics_process(true)
	print("CHAPTER_PLAN ",p.name," cost=",cost," capacity=",plan_capacity)
	_start_construction()
	_story_mood("work")
	_story_save("excavate")
	_play_feedback(true)

func _pipe(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = a.distance_to(b)
	mi.mesh = cylinder
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	mi.material_override = mat
	_scene_root.add_child(mi)
	mi.position = (a+b)*0.5
	mi.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func _make_outlet() -> void:
	built_stages[4] = true
	var gray := Color(0.30,0.33,0.34)
	_pipe(Vector3(2.3,-0.35,75),Vector3(-4,-0.35,75),0.37,gray)
	_box(_scene_root,Vector3(-5,0.10,75),Vector3(1.6,0.20,1.5),gray)
	for k in range(5):
		_box(_scene_root,Vector3(-5.6+k*0.3,0.23,75),Vector3(0.10,0.05,1.25),Color(0.13,0.15,0.16))
	# Above-water spillway and low controlled outlet are separately visible.
	_box(_scene_root,Vector3(1.9,-0.15,75),Vector3(1.0,0.32,2.0),gray)
	_flow_strip(Vector3(-4.5,0.24,75),Vector2(4.5,0.65))
	_outlet_flow = _flow_meshes.pop_back()
	_flow_strip(Vector3(-1.0,0.23,77.0),Vector2(5.0,0.8))
	_spill_flow = _flow_meshes.pop_back()
	var label := _marker(Vector3(-4.5,0,75),"CONTROLLED OUTFLOW / SPILLWAY",Color(0.40,0.75,0.95))
	label.get_child(0).hide()

func _start_basin_ai() -> void:
	_planner_result.clear()
	_selected_ai_prediction = -1.0
	_selected_ai_recommendation = -1
	# Separate local model uses basin capacity and pipe flow; old ward model does not.
	# It is optional, runs out of process and never blocks gameplay.
	var root := ProjectSettings.globalize_path("res://") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	var runner := root.path_join("../.venv/Scripts/python.exe").simplify_path() if OS.has_feature("editor") else root.path_join("../runtime/python.exe").simplify_path()
	if not FileAccess.file_exists(runner):
		runner = root.path_join("../.venv/bin/python").simplify_path()
	var script := root.path_join("tools/chapter_basin_ai.py")
	if not FileAccess.file_exists(runner) or not FileAccess.file_exists(script):
		_planner_result = {"status":"unavailable"}
		return
	_planner_file = ProjectSettings.globalize_path("user://chapter_basin_ai_%d_%d.json" % [int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	_inference_start_ms = Time.get_ticks_msec()
	_ai_pid = OS.create_process(runner,PackedStringArray([script,"--output",_planner_file]),false)
	if _ai_pid < 0:
		_planner_result = {"status":"unavailable"}

func _read_basin_ai() -> void:
	if not FileAccess.file_exists(_planner_file):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_planner_file))
	if data is Dictionary:
		_planner_result = data
		if stage == "planning":
			_show_plan()

func _exit_tree() -> void:
	if _ai_pid > 0 and OS.is_process_running(_ai_pid):
		if OS.get_name() == "Windows":
			OS.execute("taskkill",["/PID",str(_ai_pid),"/T","/F"])
		else:
			OS.kill(_ai_pid)
	if not _narration_voice.is_empty():
		DisplayServer.tts_stop()
	if not _planner_file.is_empty() and FileAccess.file_exists(_planner_file):
		DirAccess.remove_absolute(_planner_file)


func _baseline_peak() -> float:
	var v := 0.0
	var peak := 0.0
	for i in range(420):
		v += 510.0*_rain_curve((float(i)+0.5)*0.1)*0.1
		v -= minf(v,3.5)
		peak = maxf(peak,v/AREA)
	return peak

func _make_diagnostics() -> void:
	_perf_label = Label.new()
	street._hud_root.add_child(_perf_label)
	_perf_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_perf_label.offset_left = -240.0
	_perf_label.offset_right = -18.0
	_perf_label.add_theme_color_override("font_outline_color",Color.BLACK)
	_perf_label.add_theme_constant_override("outline_size",5)
	_perf_label.hide()
	_provenance_label = Label.new()
	street._hud_root.add_child(_provenance_label)
	_provenance_label.position = Vector2(20,150)
	_provenance_label.add_theme_font_size_override("font_size",15)
	_provenance_label.add_theme_color_override("font_outline_color",Color.BLACK)
	_provenance_label.add_theme_constant_override("outline_size",5)
	_provenance_label.hide()

func _tick_diagnostics(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_frame_us > 0:
		_last_frame_ms = float(now-_last_frame_us)/1000.0
		if _perf_frames.has(stage) and stage == _last_perf_stage and (not _test_mode or _visual_tour):
			_perf_frames[stage].append(_last_frame_ms)
	_last_frame_us = now
	_last_perf_stage = stage
	_perf_elapsed += delta
	if _perf_elapsed<0.5:
		return
	_perf_elapsed = 0.0
	_perf_label.text = "FPS %d | %.1f ms\nF3 hide" % [Engine.get_frames_per_second(),_last_frame_ms]
	var p: Dictionary = _planner_result
	_provenance_label.text = "Basin predictor • synthetic regression\n3,200 training / 700 held out\nBackend: %s" % p.get("status","pending")
	if p.get("status","")=="openvino":
		_provenance_label.text += "\nDevice: %s\nMAE: %.2f cm\n5 warmups / 40 calls: %.3f ms" % [p.get("device","unknown"),float(p.get("mae_m",0.0))*100.0,float(p.get("latency_ms",0.0))]
	else:
		_provenance_label.text += "\nDeterministic preview; no inference timing."
	_provenance_label.text += "\nF4 hide"

func _save_perf() -> void:
	if _test_mode and not _visual_tour:
		return
	var data := {"machine":OS.get_processor_name(),"renderer":RenderingServer.get_video_adapter_name(),"mode":"automated-tour" if _visual_tour else ("judge-demo" if _judge_demo else "full"),"size":str(get_viewport().size),"samples":{}}
	for name in _perf_frames:
		var frames: Array = _perf_frames[name].duplicate()
		frames.sort()
		if frames.is_empty():
			continue
		var total := 0.0
		for sample in frames:
			total += float(sample)
		var mean := total/frames.size()
		data.samples[name] = {"frame_count":frames.size(),"mean_frame_ms":mean,"mean_fps":1000.0/maxf(mean,0.001),"p95_frame_ms":frames[int((frames.size()-1)*0.95)]}
	var f := FileAccess.open("user://tour_perf.json" if _visual_tour else "user://chapter1_perf.json",FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data,"\t"))
		f.close()

func _recover_below_ground(delta: float) -> void:
	# Only recover a genuine fall, never ordinary slow driving or waiting.
	var p: Vector3 = street.player.global_position
	if _driving:
		var body: CharacterBody3D = _active.body
		p = body.global_position
		if body.is_on_floor() and p.y>=-0.05 and not _inside_basin(p):
			_last_vehicle_safe = p
	elif street.player.is_on_floor() and p.y>=-0.05 and not _inside_basin(p):
		_last_safe = p
	_stuck_below = _stuck_below+delta if p.y < -0.8 else 0.0
	if _stuck_below < 3.0:
		return
	_stuck_below = 0.0
	var moving: CharacterBody3D = _active.body if _driving else street.player
	var shape: Shape3D
	var center_y: float
	if _driving:
		var box := BoxShape3D.new()
		box.size = _active.size
		shape = box
		center_y = box.size.y*0.5+0.12
	else:
		var cap := CapsuleShape3D.new()
		cap.radius = 0.32
		cap.height = 1.7
		shape = cap
		center_y = 0.88
	var remembered := _last_vehicle_safe if _driving else _last_safe
	var candidates: Array[Vector3] = []
	if remembered!=Vector3.INF:
		candidates.append(remembered)
	for z in [12.0,20.0,43.0,60.0,77.0]:
		candidates.append(Vector3(67,0.20,z))
	candidates.append(Vector3(7,0.15,0))
	var state := street.get_world_3d().direct_space_state
	for candidate in candidates:
		var ray := PhysicsRayQueryParameters3D.create(candidate+Vector3.UP*2.0,candidate-Vector3.UP*0.6,1,[moving.get_rid(),street.player.get_rid()])
		var hit := state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<0.7 or hit.position.y< -0.1 or hit.position.y>0.5:
			continue
		var safe: Vector3 = hit.position+Vector3.UP*0.12
		if _inside_basin(safe):
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = Transform3D(moving.global_transform.basis,safe+Vector3.UP*center_y)
		query.collision_mask = 3
		query.exclude = [moving.get_rid(),street.player.get_rid()]
		if not state.intersect_shape(query,1).is_empty():
			continue
		moving.global_position = safe
		moving.velocity = Vector3.ZERO
		if _driving:
			_drive_speed = 0.0
			street.player.global_position = moving.to_global(_active.seat)
		_set_notice("Recovered from the excavation pit.")
		return
	_set_notice("No safe recovery point found. Pause and restart if trapped.")

func _inside_basin(p: Vector3) -> bool:
	return p.x>1.0 and p.x<63.0 and p.z>34.0 and p.z<86.0


# V9: second storm checkpoint. Preserve construction nodes, plan, budget,
# the first-storm measurements, and all work before the second-storm trigger.
func _capture_second_checkpoint() -> void:
	var parked: Array[Dictionary] = []
	for v in _vehicles:
		var body: CharacterBody3D = v.body
		parked.append({"body":body,"pose":body.global_transform,"condition":float(body.get_meta("chapter_condition",1.0)),"stalled":bool(body.get_meta("chapter_stalled",false))})
	_second_checkpoint = {"player":street.player.global_transform,"pivot":street.player.pivot.rotation,"model_yaw":street.player.model.rotation.y,"vehicles":parked,"traffic":street.auto.global_transform,"traffic_distance":street.traffic_distance,"traffic_speed":street.traffic_speed,"contacts":[_citizen_contacts,_vehicle_contacts,_object_contacts,_stall_events],"budget":street.ward.budget,"spent":build_spent,"blade_down":_blade_down,"blade_y":_blade.position.y if is_instance_valid(_blade) else 0.68}
	print("CHAPTER_SECOND_CHECKPOINT_READY")

	_second_checkpoint.fleet = []
	for car in street._fleet:
		_second_checkpoint.fleet.append({"car":car,"pose":car.node.global_transform,"speed":car.speed,"distance":car.distance})

func _retry_second_storm() -> void:
	if stage!="ending" or not _cut.is_empty() or _second_checkpoint.is_empty():
		return
	var cp := _second_checkpoint
	# Unseat before restoring poses, even if the report was reached while driving.
	if _driving:
		street.player.collision_layer = _saved_layer
		street.player.collision_mask = _saved_mask
		street.player.chapter_unseat_pose()
	_driving = false
	_active.clear()
	_pending_toggle = false
	_mount_left = 0.0
	_drive_speed = 0.0
	_drive_stalled = false
	for saved in cp.vehicles:
		var body: CharacterBody3D = saved.body
		if is_instance_valid(body):
			body.global_transform = saved.pose
			body.velocity = Vector3.ZERO
			body.set_meta("chapter_condition",saved.condition)
			body.set_meta("chapter_stalled",saved.stalled)
	street.auto.global_transform = cp.traffic
	street.traffic_distance = float(cp.traffic_distance)
	street.traffic_speed = float(cp.traffic_speed)
	street.player.global_transform = cp.player
	street.player.model.rotation.y = float(cp.model_yaw)
	street.player.pivot.rotation = cp.pivot
	street.player.velocity = Vector3.ZERO
	street.player.accept_input = not _test_mode
	street.player.set_physics_process(true)
	street.player.camera.make_current()
	street.player.busy = false
	street.player.face_target = Vector3.INF
	if is_instance_valid(street.evacuation):
		street.evacuation._reset_day()
		street.evacuation._last_storm = 2
	_traffic_anchors.clear()
	_traffic_shift = 0.0
	for f in cp.fleet:
		f.car.node.global_transform = f.pose
		f.car.distance = f.distance
		f.car.speed = f.speed
	_citizen_contacts = int(cp.contacts[0])
	_vehicle_contacts = int(cp.contacts[1])
	_object_contacts = int(cp.contacts[2])
	_stall_events = int(cp.contacts[3])
	_impact_until.clear()
	_blade_down = bool(cp.blade_down)
	if is_instance_valid(_blade):
		_blade.position.y = float(cp.blade_y)
	_notice_left = 0.0
	_second_exposure = [false,false,false]
	_worst_route = [0.0,0.0,0.0]
	_second_local_peak = 0.0
	_second_roads = 0
	_second_homes = 0
	second_peak = 0.0
	_second_peak_village = 0.0
	stored_peak = 0.0
	overflow_m3 = 0.0
	outlet_m3 = 0.0
	spillway_m3 = 0.0
	treated_m3 = 0.0
	captured_kg = 0.0
	residual_kg = 0.0
	_treatment_rate = 0.0
	_recovery_left = 0.0
	_perf_frames["second_storm"] = []
	_stuck_below = 0.0
	_last_safe = street.player.global_position
	_last_vehicle_safe = Vector3.INF
	_second_attempt += 1
	_card.hide()
	stage = "connect"
	_apply_rain(0.0)
	_apply_light(0.0)
	_start_chapter_storm(2)
	_apply_depth()
	print("CHAPTER_SECOND_RETRY attempt=",_second_attempt," construction=",build_spent," budget=",street.ward.budget)

# Wall time includes scene loading and pauses; game time excludes paused frames.
# Headless runs are tagged separately and never overwrite human timing data.
func _wall_seconds() -> float:
	return maxf(0.0,float(Time.get_ticks_msec()-int(street.chapter_launch_ms))/1000.0)

func _write_timing(event: String) -> void:
	var timing := {"event":event,"mode":"automated_test" if _test_mode else ("judge_demo" if _judge_demo else "normal_play"),"storm_trigger_wall_s":_first_storm_wall_s,"visible_rain_wall_s":_first_visible_rain_wall_s,"first_flood_5cm_wall_s":_first_flood_wall_s,"first_flood_5cm_game_s":_first_flood_game_s,"storm_trigger_game_s":_first_storm_time,"target_wall_s":180.0,"human_target_met":(_first_flood_wall_s<=180.0) if _first_flood_wall_s>=0.0 and not _test_mode and not _judge_demo else null,"elapsed_from":"street_scene_ready_entry"}
	var f := FileAccess.open("user://chapter1_test_timing.json" if _test_mode else "user://chapter1_timing.json",FileAccess.WRITE)
	if f!=null:
		f.store_string(JSON.stringify(timing,"\t"))
		f.close()
	print("CHAPTER_PACING ",JSON.stringify(timing))

func _cleanup_hint() -> String:
	var nearest := INF
	for site in _sites:
		if not site.done:
			var p: Vector3 = site.pos
			nearest = minf(nearest,street.player.global_position.distance_to(p))
	if nearest==INF:
		return "Finishing cleanup…"
	var elapsed := maxf(0.0,_chapter_time-_cleanup_started_s)
	if elapsed>60.0:
		return "Next pile %.0f m away • M: route • Shift: sprint • E: collect" % nearest
	return "Next pile %.0f m away • M: directions • E: collect" % nearest

# Original short synthesised UI cues. No external assets or network dependency.
func _make_feedback() -> void:
	_cue_player = AudioStreamPlayer.new()
	_cue_player.name = "ChapterFeedback"
	_cue_player.bus = "SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"
	_cue_player.volume_db = -15.0
	add_child(_cue_player)
	_task_cue = _synth_cue([660.0,880.0],0.085)
	_stage_cue = _synth_cue([523.25,659.25,783.99,1046.5],0.115)

func _synth_cue(notes: Array, duration: float) -> AudioStreamWAV:
	var rate := 22050
	var samples := int(duration*rate)
	var pcm := PackedByteArray()
	pcm.resize(samples*notes.size()*2)
	for n in range(notes.size()):
		for i in range(samples):
			var t := float(i)/rate
			var envelope := minf(t/0.008,1.0)*maxf(0.0,1.0-t/duration)
			var wave := sin(TAU*float(notes[n])*t)+0.20*sin(TAU*float(notes[n])*2.0*t)
			pcm.encode_s16((n*samples+i)*2,int(clampf(wave*envelope*0.55,-1.0,1.0)*32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = pcm
	return stream

func _play_feedback(stage_complete: bool) -> void:
	if _test_mode or not is_instance_valid(_cue_player):
		return
	_cue_player.stream = _stage_cue if stage_complete else _task_cue
	_cue_player.play()


# Visual-only detail; the tested construction collision shapes and volumes are unchanged.
func _earth_surface(node: Node3D) -> void:
	if _earth_material == null:
		_earth_material = StandardMaterial3D.new()
		_earth_material.albedo_texture = preload("res://assets/bellandur_full/earth_albedo.png")
		_earth_material.normal_texture = preload("res://assets/bellandur_full/earth_normal.png")
		_earth_material.normal_enabled = true
		_earth_material.normal_scale = 0.7
		_earth_material.roughness = 0.96
		_earth_material.uv1_triplanar = true
		_earth_material.uv1_world_triplanar = true
		_earth_material.uv1_scale = Vector3(0.55,0.55,0.55)
	var mesh := node.get_child(0) as MeshInstance3D
	if mesh != null:
		mesh.material_override = _earth_material

func _shape_spoil(node: Node3D) -> void:
	var original := node.get_child(0) as MeshInstance3D
	original.hide()
	for i in range(5):
		var mound := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = 0.5
		shape.height = 1.0
		shape.radial_segments = 12
		shape.rings = 6
		mound.mesh = shape
		mound.scale = Vector3(2.2,1.35+0.2*sin(float(i)),3.5)
		mound.position = Vector3(-2.0+float(i),-0.28,0.35*sin(float(i)*2.0))
		mound.material_override = _earth_material
		node.add_child(mound)

func _detail_cylinder(parent: Node3D, at: Vector3, radius: float, length: float, axis: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = 16
	mesh.mesh = cylinder
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.35
	material.roughness = 0.58
	mesh.material_override = material
	parent.add_child(mesh)
	mesh.position = at
	mesh.quaternion = Quaternion(Vector3.UP,axis.normalized())
	return mesh

func _detail_dozer() -> void:
	var steel := Color(0.30,0.32,0.31)
	var hub := Color(0.71,0.53,0.15)
	for side in [-1.0,1.0]:
		for i in range(6):
			var z := -1.42+float(i)*0.56
			_detail_cylinder(_dozer,Vector3(side*1.49,0.48,z),0.33,0.10,Vector3.RIGHT,steel)
			_detail_cylinder(_dozer,Vector3(side*1.55,0.48,z),0.14,0.04,Vector3.RIGHT,hub)
		var arm_start := Vector3(side*0.95,1.38,0.82)
		var arm_end := Vector3(side*1.18,0.75,1.95)
		# Articulated cylinders follow the blade.
		_box(_blade,Vector3(side*1.13,0,0.13),Vector3(0.13,0.72,0.17),hub)
	for i in range(9):
		_box(_dozer,Vector3(-0.60+float(i)*0.15,1.48,1.57),Vector3(0.045,0.37,0.035),steel)
	_box(_blade,Vector3(0,-0.40,0.12),Vector3(2.75,0.10,0.05),steel)
	for i in range(8):
		_box(_blade,Vector3(-1.2+float(i)*0.34,0.27,0.13),Vector3(0.20,0.10,0.04),hub if i%2==0 else Color(0.12,0.13,0.13))
	print("MAJOR_DOZER_DETAILS_READY")

func _plant_control(at: Vector3) -> void:
	_box(_scene_root,at+Vector3(0,0.33,0),Vector3(0.53,0.65,0.36),Color(0.34,0.40,0.41))
	var lamp := _detail_cylinder(_scene_root,at+Vector3(0,0.50,-0.19),0.075,0.035,Vector3.FORWARD,Color(0.87,0.55,0.12))
	var mat := lamp.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(0.87,0.55,0.12)
	_plant_indicators.append(mat)
	var status := Label3D.new()
	status.position = at+Vector3(0,0.95,0)
	status.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status.pixel_size = 0.005
	status.text = "READY"
	_scene_root.add_child(status)
	_plant_status.append(status)
	print("MAJOR_PLANT_PANEL_READY count=",_plant_indicators.size())

func _tick_plant_indicators() -> void:
	if _cut_end=="commission" and not _cut.is_empty():
		return
	var active := stage in ["second_storm","second_recovery","ending","explore"] and _treatment_rate>0.01
	var tint := Color(0.16,0.82,0.38) if active else Color(0.87,0.55,0.12)
	for i in range(_plant_indicators.size()):
		var material := _plant_indicators[i]
		material.albedo_color = tint
		material.emission = tint
		if is_instance_valid(_plant_status[i]):
			_plant_status[i].text = "FLOW ACTIVE" if active else "READY / IDLE"
	for i in range(_screen_solids.size()):
		_screen_solids[i].visible = treated_m3*SEDIMENT_IN*SCREEN_CAPTURE>10.0+i*35.0


# Original loop synthesized from integer-period harmonics, not external audio.
func _machine_audio(parent: Node3D, at: Vector3, frequency: float) -> AudioStreamPlayer3D:
	var rate := 22050
	var pcm := PackedByteArray()
	pcm.resize(rate*2)
	for i in range(rate):
		var t := float(i)/float(rate)
		var wave := (0.52*sin(TAU*frequency*t)+0.22*sin(TAU*frequency*2.0*t)+0.12*sin(TAU*frequency*3.0*t))*(0.82+0.18*cos(TAU*6.0*t))
		pcm.encode_s16(i*2,int(clampf(wave*0.5,-1.0,1.0)*32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = rate
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.unit_size = 5.0
	sound.max_distance = 32.0
	sound.volume_db = -20.0
	parent.add_child(sound)
	sound.position = at
	return sound

func _tick_machine_audio() -> void:
	if _test_mode:
		return
	if is_instance_valid(_dozer_sound):
		var engaged: bool = _driving and str(_active.get("kind","")) == "Bulldozer"
		if engaged or _dig_left>0.0:
			_dozer_sound.pitch_scale = 1.0+0.22*clampf(absf(_drive_speed)/5.5,0.0,1.0)
			_dozer_sound.volume_db = -14.0 if _dig_left>0.0 else -20.0
			if not _dozer_sound.playing:
				_dozer_sound.play()
		elif _dozer_sound.playing:
			_dozer_sound.stop()
	if is_instance_valid(_pump_sound):
		var active := stage in ["second_storm","second_recovery","ending","explore"] and _treatment_rate>0.01
		if active:
			_pump_sound.pitch_scale = 0.8+0.3*clampf(_treatment_rate/TREATMENT_RATE,0.0,1.0)
			if not _pump_sound.playing:
				_pump_sound.play()
		elif _pump_sound.playing:
			_pump_sound.stop()


# Existing public garden beside the future detention construction site.
# All coordinates are outside the 60 x 50 m storage volume and the east service road.
var _park_root: Node3D
var _park_site_sign: Label3D
var _park_materials: Dictionary = {}
var _park_bars: Array[Transform3D] = []
var _park_tree_count: int = 0
var _park_light_count: int = 0
var _park_bench_count: int = 0

func _park_material(key: String, tint: Color, tex: Texture2D = null, tile_scale: float = 0.5) -> StandardMaterial3D:
	if _park_materials.has(key):
		return _park_materials[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.91
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * tile_scale
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_park_materials[key] = m
	return m

func _park_piece(at: Vector3, size_: Vector3, mat: Material, solid: bool = false) -> Node3D:
	var item := _box(_park_root,at,size_,Color.WHITE,solid)
	var mesh := item.get_child(0) as MeshInstance3D
	mesh.material_override = mat
	return item

func _park_surface(x: float,z: float,w: float,d: float,mat: Material,y: float = 0.018) -> void:
	# Decorative top is nearly flush; original ground collision is authoritative.
	_park_piece(Vector3(x,y-0.012,z),Vector3(w,0.024,d),mat)

func _park_bar(at: Vector3, dimensions: Vector3, yaw: float = 0.0) -> void:
	var basis_ := Basis(Vector3.UP,yaw) * Basis.from_scale(dimensions)
	_park_bars.append(Transform3D(basis_,at))

func _park_fence(a: Vector2,b: Vector2,height: float = 1.35) -> void:
	var span := a.distance_to(b)
	if span < 0.1:
		return
	var axis := (b-a)/span
	var mid := (a+b)*0.5
	var yaw := -atan2(axis.y,axis.x)
	var count := maxi(1,ceili(span/0.19))
	var base := _park_material("coping",Color(0.54,0.54,0.48),preload("res://assets/bellandur_full/park_pavers.png"),0.7)
	var thick := 0.16
	var base_size := Vector3(span,0.16,0.24) if absf(axis.x)>0.5 else Vector3(0.24,0.16,span)
	_park_piece(Vector3(mid.x,0.08,mid.y),base_size,base)
	for j in range(count+1):
		var p := a.lerp(b,float(j)/float(count))
		var post := j == 0 or j == count or j%12 == 0
		var width := 0.095 if post else 0.030
		_park_bar(Vector3(p.x,height*0.5+0.08,p.y),Vector3(width,height-0.16,width))
	for y in [0.31,height-0.12]:
		_park_bar(Vector3(mid.x,float(y),mid.y),Vector3(span,0.065,0.065),yaw)
	# Continuous collision matches the visible railing. Actual entrance gaps are separate runs.
	var collider := Vector3(span,height,thick) if absf(axis.x)>0.5 else Vector3(thick,height,span)
	street._box_collider(collider,Vector3(mid.x,height*0.5,mid.y))

func _park_finish_bars() -> void:
	if _park_bars.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	unit.material = _park_material("rail",Color(0.12,0.21,0.20))
	batch.mesh = unit
	batch.instance_count = _park_bars.size()
	for i in range(_park_bars.size()):
		batch.set_instance_transform(i,_park_bars[i])
	var mesh := MultiMeshInstance3D.new()
	mesh.name = "ContinuousProtectiveRailings"
	mesh.multimesh = batch
	_park_root.add_child(mesh)
	_park_bars.clear()

func _park_sign(at: Vector3, wording: String, yaw: float, width: float = 3.8) -> Label3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	_park_root.add_child(root)
	var metal := Color(0.14,0.23,0.22)
	for side in [-1.0,1.0]:
		_box(root,Vector3(float(side)*(width*0.5-0.2),0.95,0),Vector3(0.11,1.9,0.11),metal,true)
	_box(root,Vector3(0,1.65,0),Vector3(width,0.93,0.14),Color(0.075,0.21,0.21))
	var label := Label3D.new()
	label.text = wording
	label.font_size = 50
	label.pixel_size = 0.0055
	label.position = Vector3(0,1.65,0.115)
	label.modulate = Color(0.95,0.96,0.88)
	label.outline_size = 0
	root.add_child(label)
	return label

func _park_gate(at: Vector3, yaw: float, width: float) -> void:
	# Two permanent open public entrances: pillars and folded leaves outside the clear span.
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	_park_root.add_child(root)
	for side in [-1.0,1.0]:
		var x := float(side)*(width*0.5+0.19)
		_box(root,Vector3(x,0.84,0),Vector3(0.38,1.68,0.42),Color(0.65,0.62,0.53),true)
		_box(root,Vector3(x,1.71,0),Vector3(0.46,0.10,0.50),Color(0.32,0.35,0.30))
		# Open leaf lies parallel to entrance approach, behind the outside pillar.
		var leaf_x := float(side)*(width*0.5+0.30)
		for z in [0.20,0.52,0.84,1.16,1.48]:
			_box(root,Vector3(leaf_x,0.72,float(z)),Vector3(0.04,1.25,0.045),Color(0.12,0.21,0.20))
		for y in [0.25,1.24]:
			_box(root,Vector3(leaf_x,float(y),0.84),Vector3(0.06,0.06,1.40),Color(0.12,0.21,0.20))
		# Actual open leaf is outside the entrance and has matching narrow collision.
		var leaf := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.10,1.35,1.44)
		var col := CollisionShape3D.new()
		col.shape = shape
		leaf.add_child(col)
		leaf.position = Vector3(leaf_x,0.72,0.84)
		root.add_child(leaf)

func _park_bench(at: Vector3,yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	_park_root.add_child(root)
	var timber := Color(0.46,0.27,0.12)
	var steel := Color(0.13,0.19,0.18)
	for j in range(5):
		_box(root,Vector3(0,0.46,-0.25+float(j)*0.12),Vector3(1.85,0.075,0.105),timber)
	for j in range(3):
		_box(root,Vector3(0,0.68+float(j)*0.14,-0.28),Vector3(1.85,0.11,0.065),timber)
	for x in [-0.72,0.72]:
		_box(root,Vector3(float(x),0.23,0),Vector3(0.09,0.46,0.56),steel)
		_box(root,Vector3(float(x),0.68,-0.28),Vector3(0.07,0.55,0.08),steel)
		_box(root,Vector3(float(x),0.68,0.03),Vector3(0.07,0.07,0.48),steel)
	# A bench's small footprint, not the adjacent sidewalk, is collidable.
	var coll := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.86,0.95,0.65)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	coll.add_child(cs)
	coll.position.y = 0.475
	root.add_child(coll)
	_park_bench_count += 1

func _park_lamp(at: Vector3) -> void:
	var metal := Color(0.15,0.20,0.19)
	_box(_park_root,at+Vector3.UP*0.13,Vector3(0.30,0.26,0.30),metal,true)
	_detail_cylinder(_park_root,at+Vector3.UP*1.65,0.045,3.3,Vector3.UP,metal)
	_box(_park_root,at+Vector3.UP*3.31,Vector3(0.33,0.30,0.33),Color(0.95,0.86,0.61))
	_box(_park_root,at+Vector3.UP*3.49,Vector3(0.43,0.08,0.43),metal)
	street._box_collider(Vector3(0.11,3.1,0.11),at+Vector3.UP*1.55)
	var lamp := OmniLight3D.new()
	lamp.position = at+Vector3.UP*3.22
	lamp.light_color = Color(1.0,0.83,0.56)
	lamp.light_energy = 0.0
	lamp.omni_range = 6.5
	lamp.shadow_enabled = false
	_park_root.add_child(lamp)
	street.lamps.append(lamp)
	_park_light_count += 1

func _park_tree(at: Vector3,yaw: float, factor: float) -> void:
	var tree: Node3D = street._bellandur_art.prop("tree")
	if tree == null:
		push_error("DETENTION_PARK missing tree asset")
		return
	_park_root.add_child(tree)
	tree.position = at
	tree.rotation.y = yaw
	tree.scale = Vector3.ONE*factor
	street._box_collider(Vector3(0.42*factor,2.4*factor,0.42*factor),at+Vector3.UP*1.2*factor)
	if street.detail_world!=null:
		for m in tree.get_children():m.hide()
		street.detail_world.plant_tree(tree,Vector3.ZERO,1.1,_park_tree_count)
	_park_tree_count += 1

func _park_plant_batch() -> void:
	# Compact clustered shrubs and flower heads. Instanced by material, not hundreds of nodes.
	var rng := RandomNumberGenerator.new()
	rng.seed = 61831
	var batches: Array = [[],[],[],[]]
	var palette: Array[Color] = [Color(0.19,0.35,0.12),Color(0.89,0.39,0.49),Color(0.97,0.72,0.15),Color(0.83,0.30,0.16)]
	var soil := _park_material("planter_soil",Color(0.32,0.23,0.15))
	# Beds lie in lawns, away from all primary and secondary path centerlines.
	for x in [-53.0,-18.0]:
		for z in [45.0,59.0,73.0,89.0]:
			_park_surface(float(x),float(z),3.2,2.2,soil,0.036)
			for k in range(19):
				var p := Vector3(float(x)+rng.randf_range(-1.40,1.40),0.16,float(z)+rng.randf_range(-0.92,0.92))
				var scale_ := rng.randf_range(0.22,0.47)
				batches[0].append(Transform3D(Basis.from_scale(Vector3(scale_,scale_*0.75,scale_)),p))
				for j in range(3):
					var bloom := p+Vector3(rng.randf_range(-0.12,0.12),scale_*0.38,rng.randf_range(-0.12,0.12))
					batches[1+(k%3)].append(Transform3D(Basis.from_scale(Vector3(0.10,0.07,0.10)),bloom))
	for i in range(batches.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 7
		sphere.rings = 4
		sphere.material = _park_material("flower_%d"%i,palette[i])
		mm.mesh = sphere
		mm.instance_count = batches[i].size()
		for j in range(batches[i].size()):
			mm.set_instance_transform(j,batches[i][j])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		_park_root.add_child(node)

func _build_detention_garden() -> void:
	_park_root = Node3D.new()
	_park_root.name = "BellandurDetentionPark"
	_scene_root.add_child(_park_root)
	var grass := _park_material("lawn",Color.WHITE,preload("res://assets/bellandur_full/park_grass.png"),0.42)
	var walk := _park_material("walk",Color.WHITE,preload("res://assets/bellandur_full/park_pavers.png"),0.5)
	var border := _park_material("path_border",Color(0.66,0.62,0.53))
	# Park is x=-62..-9, z=36..98. No overlap with excavation or residential foundations.
	_park_surface(-35.5,67.0,53.0,62.0,grass)
	# Green buffer outside the public fence, inside the old world boundary.
	_park_surface(-35.5,103.1,53.0,10.0,grass)
	_park_surface(31.0,100.6,80.0,15.0,grass)
	# Complete residential-side promenade, on the existing raised rear plinth.
	_park_surface(0.0,32.1,128.0,2.5,walk,0.258)
	# Continuous loop, a cross-axis, and two connected entry approaches.
	for x in [-58.0,-13.0,-32.4]:
		# Join cross strips edge to edge, without coplanar overlapping faces.
		for span in [Vector2(41.4,64.6),Vector2(67.4,92.6)]:
			_park_surface(float(x),(span.x+span.y)*0.5,2.8,span.y-span.x,border,0.039)
			_park_surface(float(x),(span.x+span.y)*0.5,2.5,span.y-span.x,walk,0.045)
	for z in [40.0,66.0,94.0]:
		_park_surface(-35.5,float(z),48.0,2.8,border,0.039)
		_park_surface(-35.5,float(z),48.0,2.5,walk,0.045)
	_park_surface(-32.4,36.9,3.0,3.4,walk,0.050)
	street._market_driveway_ramp(-32.4,33.35,35.20,0.25,0.0,walk,3.0)
	# Second entry connects to the existing outlet/inspection promenade at x=-4.5.
	_park_surface(-8.75,88.0,5.7,2.5,walk,0.050)
	_park_surface(-4.6,63.0,2.6,54.0,walk,0.032)
	# Four fenced boundaries, only two designed openings.
	_park_fence(Vector2(-62,36),Vector2(-34.1,36))
	_park_fence(Vector2(-30.7,36),Vector2(-9,36))
	_park_fence(Vector2(-9,36),Vector2(-9,86.3))
	_park_fence(Vector2(-9,89.7),Vector2(-9,98))
	_park_fence(Vector2(-62,98),Vector2(-9,98))
	_park_fence(Vector2(-62,36),Vector2(-62,98))
	_park_gate(Vector3(-32.4,0,36),0.0,3.4)
	_park_gate(Vector3(-9,0,88),-PI/2.0,3.4)
	# Deliberate lawns: trees and furniture never placed on walking axes.
	for x in [-48.0,-22.0]:
		for z in [47.0,57.0,76.0,87.0]:
			_park_tree(Vector3(float(x),0,float(z)),float(z)*0.17,1.12 if int(z)%2==0 else 1.35)
	for x in [-43.0,-25.0]:
		for z in [43.0,63.0,69.0,91.0]:
			_park_bench(Vector3(float(x),0,float(z)),PI if int(z) in [43,69] else 0.0)
	for x in [-55.5,-15.5]:
		for z in [42.5,63.5,70.0,91.5]:
			_park_lamp(Vector3(float(x),0,float(z)))
	_park_plant_batch()
	# Small shaded seating court in a lawn quadrant, clear of loop and cross paths.
	_park_surface(-42.0,79.0,7.0,5.5,walk,0.055)
	_park_surface(-35.65,79.0,5.7,2.0,walk,0.048)
	for x in [-45.0,-39.0]:
		for z in [77.0,81.0]:
			_box(_park_root,Vector3(float(x),1.42,float(z)),Vector3(0.18,2.84,0.18),Color(0.22,0.25,0.20),true)
	for i in range(12):
		_box(_park_root,Vector3(-45.3+float(i)*0.60,2.9,79.0),Vector3(0.22,0.14,5.0),Color(0.39,0.25,0.13))
	_park_bench(Vector3(-42.0,0,79.9),PI)
	_park_sign(Vector3(-37.8,0,38.5),"NAMMA NAGAR\nBELLANDUR PUBLIC PARK",PI)
	_park_finish_bars()
	print("DETENTION_GARDEN_READY gates=2 trees=",_park_tree_count," benches=",_park_bench_count," lamps=",_park_light_count," fenced=true")

func verify_detention_garden() -> bool:
	# Physics queries run after the initial scene has synchronized, in street._physics_process.
	var checks := 0
	for x in [-58.0,-13.0,-32.4]:
		for z in range(40,95):
			if not street._walkable_ground(Vector3(float(x),0,float(z)),1).is_finite():
				push_error("DETENTION_GARDEN blocked path at "+str(Vector2(float(x),float(z))))
				return false
			checks += 1
	for z in [40.0,66.0,94.0]:
		for x in range(-58,-12):
			if not street._walkable_ground(Vector3(float(x),0,float(z)),1).is_finite():
				push_error("DETENTION_GARDEN blocked crosspath at "+str(Vector2(float(x),float(z))))
				return false
			checks += 1
	for z in [32.8,33.4,34.0,34.8,35.5,36.0,36.8,38.0,39.0]:
		if not street._walkable_ground(Vector3(-32.4,0,float(z)),1).is_finite():
			push_error("DETENTION_GARDEN blocked north entrance at "+str(z))
			return false
		checks += 1
	for x in [-13.0,-12.0,-11.0,-10.0,-9.0,-8.0,-7.0,-6.0,-5.0,-4.5]:
		if not street._walkable_ground(Vector3(float(x),0,88.0),1).is_finite():
			push_error("DETENTION_GARDEN blocked east entrance at "+str(x))
			return false
		checks += 1
	# Reserve the east machine approach; no park objects in the 7 m service lane.
	for x in [65.5,67.0,68.5]:
		for z in [43.0,60.0,77.0]:
			if not street._walkable_ground(Vector3(float(x),0,float(z)),1).is_finite():
				push_error("DETENTION_GARDEN blocked construction access at "+str(Vector2(float(x),float(z))))
				return false
			checks += 1
	# Ray tests ensure fences really block movement while gates remain open.
	var space: PhysicsDirectSpaceState3D = street.get_world_3d().direct_space_state
	for pair in [[Vector3(-50,0.8,35.3),Vector3(-50,0.8,36.7)],[Vector3(-62.7,0.8,60),Vector3(-61.3,0.8,60)],[Vector3(-10,0.8,55),Vector3(-8,0.8,55)],[Vector3(-40,0.8,97.3),Vector3(-40,0.8,98.7)],[Vector3(32,0.8,33.5),Vector3(32,0.8,34.5)],[Vector3(0.5,0.8,60),Vector3(1.5,0.8,60)],[Vector3(63.6,0.8,60),Vector3(62.4,0.8,60)],[Vector3(32,0.8,86.6),Vector3(32,0.8,85.4)]]:
		var ray := PhysicsRayQueryParameters3D.create(pair[0],pair[1],1)
		if space.intersect_ray(ray).is_empty():
			push_error("DETENTION_GARDEN missing protective fence")
			return false
	print("DETENTION_GARDEN_TEST paths=",checks," fence_sides=8")
	return true


# Continuous construction and stormwater boundary. The public park stays independent.
const SITE_GATE_CENTER := Vector3(67.0,0.0,38.5)
const REAR_SITE_GATE_CENTER := Vector3(67.0,0.0,86.0)
# Axis-aligned runs join the existing basin guardrail and both gate posts.
const SITE_PERIMETER := [
	[Vector2(63,38.5),Vector2(63.65,38.5)],
	[Vector2(70.35,38.5),Vector2(73.5,38.5)],
	[Vector2(73.5,38.5),Vector2(73.5,23)],
	[Vector2(73.5,23),Vector2(98,23)],
	[Vector2(98,23),Vector2(98,86)],
	[Vector2(98,86),Vector2(70.35,86)],
	[Vector2(63.65,86),Vector2(63,86)]]
var _site_gate_leaves: Array[Node3D] = []
var _rear_site_gate_leaves: Array[Node3D] = []
var _site_gate_open: bool = false
var _rear_site_gate_open: bool = false

func _build_site_access() -> void:
	# Put the pad down at chapter start; machinery still appears through the original missions.
	var hardstand := _park_material("treatment_hardstand",Color(0.70,0.71,0.66),preload("res://assets/bellandur_full/park_pavers.png"),0.40)
	_park_surface(84.75,44.0,19.5,39.0,hardstand,0.028)
	for segment in SITE_PERIMETER:
		_park_fence(segment[0],segment[1],2.05)
	_park_finish_bars()
	_build_service_gate(SITE_GATE_CENTER,_site_gate_leaves)
	_build_service_gate(REAR_SITE_GATE_CENTER,_rear_site_gate_leaves)
	_park_site_sign = _park_sign(Vector3(72.0,0,34.8),"CONSTRUCTION SERVICE ENTRANCE\n[G] OPEN / CLOSE GATE",-PI/2.0,4.8)
	_park_sign(Vector3(79.0,0,21.0),"STORMWATER TREATMENT SITE\nUSE SERVICE GATE [G]",PI,4.8)
	_park_sign(Vector3(74.5,0,88.5),"SERVICE EXIT\n[G]",0.0,3.3)
	print("SITE_ACCESS_READY service_gate=2 public_park_separate=true")
	print("SITE_PERIMETER_READY runs=7 gates=2 treatment_pad=true")

func _build_service_gate(center: Vector3,leaves: Array[Node3D]) -> void:
	var metal := Color(0.19,0.25,0.24)
	var post_color := Color(0.65,0.58,0.46)
	for side in [-1.0,1.0]:
		var hinge_x: float = center.x+float(side)*3.35
		_box(_park_root,Vector3(hinge_x,1.10,center.z),Vector3(0.24,2.20,0.30),post_color,true)
		_box(_park_root,Vector3(hinge_x,2.24,center.z),Vector3(0.32,0.12,0.38),metal)
		var leaf := Node3D.new()
		_park_root.add_child(leaf)
		leaf.position = Vector3(hinge_x,0,center.z)
		var direction: float = -float(side)
		var span: float = 3.22
		var mid: float = direction*(0.10+span*0.5)
		for y in [0.30,1.05,1.92]:
			_box(leaf,Vector3(mid,float(y),0),Vector3(span,0.085,0.085),metal)
		for i in range(15):
			_box(leaf,Vector3(direction*(0.12+float(i)*0.225),1.12,0),Vector3(0.045,1.70,0.06),metal)
		# One continuous collision per leaf, never an invisible permanent wall.
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(span,2.00,0.12)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		leaf.add_child(body)
		body.position = Vector3(mid,1.0,0)
		leaves.append(leaf)

func _set_site_gate(opening: bool,rear: bool = false) -> void:
	if rear:
		_rear_site_gate_open = opening
		_rear_site_gate_leaves[0].rotation.y = PI/2.0 if opening else 0.0
		_rear_site_gate_leaves[1].rotation.y = -PI/2.0 if opening else 0.0
	else:
		_site_gate_open = opening
		_site_gate_leaves[0].rotation.y = -PI/2.0 if opening else 0.0
		_site_gate_leaves[1].rotation.y = PI/2.0 if opening else 0.0

func _site_actor_position() -> Vector3:
	if _driving and not _active.is_empty():
		var body: CharacterBody3D = _active.body
		return body.global_position
	return street.player.global_position

func _nearest_service_gate() -> int:
	var p := _site_actor_position()
	var limit := 8.0 if _driving else 4.0
	var front := Vector2(p.x-SITE_GATE_CENTER.x,p.z-SITE_GATE_CENTER.z).length()
	var rear := Vector2(p.x-REAR_SITE_GATE_CENTER.x,p.z-REAR_SITE_GATE_CENTER.z).length()
	if front <= limit and front <= rear:
		return 0
	if rear <= limit:
		return 1
	return -1

func _gate_is_open(index: int) -> bool:
	return _rear_site_gate_open if index == 1 else _site_gate_open

func _near_site_gate() -> bool:
	return _nearest_service_gate() >= 0

func _site_gate_sweep_occupied(rear: bool = false) -> bool:
	var center := REAR_SITE_GATE_CENTER if rear else SITE_GATE_CENTER
	var direction := -1.0 if rear else 1.0
	var p: Vector3 = street.player.global_position
	var offset := (p.z-center.z)*direction
	if not _driving and absf(p.x-center.x)<4.0 and offset > -0.7 and offset < 4.0:
		return true
	for vehicle in _vehicles:
		var body: CharacterBody3D = vehicle.body
		if not is_instance_valid(body):
			continue
		var q: Vector3 = body.global_position
		var size_: Vector3 = vehicle.size
		var radius: float = Vector2(size_.x,size_.z).length()*0.5+0.15
		var along := (q.z-center.z)*direction
		if absf(q.x-center.x)<3.5+radius and along > -radius and along < 3.5+radius:
			return true
	return false

func _site_gate_action() -> bool:
	var index := _nearest_service_gate()
	if index < 0:
		return false
	if _driving and absf(_drive_speed)>0.5:
		_set_notice("Stop the vehicle before operating the gate.")
		return true
	var rear := index == 1
	if _site_gate_sweep_occupied(rear):
		_set_notice("Step or drive clear of the gate swing area first.")
		return true
	var opening := not _gate_is_open(index)
	_set_site_gate(opening,rear)
	_set_notice("Service gate open — keep clear of basin railings." if opening else "Service gate closed.")
	return true

func verify_site_gate(expected_open: bool) -> bool:
	var space: PhysicsDirectSpaceState3D = street.get_world_3d().direct_space_state
	for center in [SITE_GATE_CENTER,REAR_SITE_GATE_CENTER]:
		for x in [65.0,66.5,67.5,69.0]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(float(x),1.0,center.z-0.7),Vector3(float(x),1.0,center.z+0.7),1)
			var clear: bool = space.intersect_ray(ray).is_empty()
			if clear != expected_open:
				push_error("SITE_GATE collision mismatch gate="+str(center)+" x="+str(x))
				return false
		if expected_open:
			for dz in [-1.0,-0.5,0.0,0.5,1.0]:
				if not street._walkable_ground(Vector3(67,0,center.z+float(dz)),1).is_finite():
					push_error("SITE_GATE open route blocked at "+str(center))
					return false
	return true

func verify_site_perimeter() -> bool:
	var space: PhysicsDirectSpaceState3D = street.get_world_3d().direct_space_state
	var checked := 0
	for segment in SITE_PERIMETER:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var axis := (b-a).normalized()
		var normal := Vector2(-axis.y,axis.x)*0.45
		var samples := maxi(1,ceili(a.distance_to(b)/2.0))
		for i in range(samples):
			var p := a.lerp(b,(float(i)+0.5)/float(samples))
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x+normal.x,1.6,p.y+normal.y),Vector3(p.x-normal.x,1.6,p.y-normal.y),1)
			if space.intersect_ray(ray).is_empty():
				push_error("SITE_PERIMETER missing fence at "+str(p))
				return false
			checked += 1
	# Check the real work points and inside connector. Intake and public outlet remain outside.
	for p in [Vector3(76,0,29),Vector3(76,0,42),Vector3(76,0,55),Vector3(72,0,12),Vector3(67,0,43),Vector3(67,0,60),Vector3(67,0,77),Vector3(70,0,42),Vector3(73,0,42),Vector3(76,0,35)]:
		if not street._walkable_ground(p,1).is_finite():
			push_error("SITE_PERIMETER blocked work route at "+str(p))
			return false
	print("SITE_PERIMETER_TEST runs=7 collision_samples=",checked," work_routes_clear=true")
	return true

func _build_covered_inspection() -> void:
	# A safe roofed viewing walkway outside the storage volume, not an opening into the pit.
	var mat := Color(0.34,0.42,0.43)
	var roof := _box(_park_root,Vector3(-4.6,3.15,63),Vector3(4.8,0.18,36.0),Color(0.59,0.68,0.68),true)
	var rain_stop := GPUParticlesCollisionBox3D.new()
	rain_stop.size = Vector3(4.8,0.18,36.0)
	roof.add_child(rain_stop)
	for x in [-6.65,-2.55]:
		for z in [46.0,57.0,68.0,80.0]:
			_box(_park_root,Vector3(float(x),1.53,float(z)),Vector3(0.18,3.06,0.18),mat,true)
	for z in [46.0,57.0,68.0,80.0]:
		_box(_park_root,Vector3(-4.6,3.0,float(z)),Vector3(4.5,0.16,0.16),mat)
	_park_sign(Vector3(-6.8,0,44),"COVERED INSPECTION WALK\n[I] STORAGE STATUS",PI,2.6)
	print("SITE_INSPECTION_READY covered_walkway=true pit_rails_unchanged=true")

var _inspection_ticks: int = 0
var _inspection_verified: bool = false

func _verify_covered_inspection() -> bool:
	var space: PhysicsDirectSpaceState3D = street.get_world_3d().direct_space_state
	for z in [46.0,50.0,57.0,64.0,71.0,80.0]:
		if not street._walkable_ground(Vector3(-4.6,0,float(z)),1).is_finite():
			push_error("SITE_INSPECTION blocked walking path at "+str(z))
			return false
		var ray := PhysicsRayQueryParameters3D.create(Vector3(-4.6,2.0,float(z)),Vector3(-4.6,3.4,float(z)),1)
		if space.intersect_ray(ray).is_empty():
			push_error("SITE_INSPECTION overhead shelter missing at "+str(z))
			return false
	print("SITE_INSPECTION_TEST clear_path_and_roof_verified")
	return true

# FIRST FLOOD RESCUE CAMPAIGN — staged before existing drainage and construction.
const RESCUE_HOME := Vector3(5.6,0.25,7.8)
const RESCUE_ROOM := Vector3(5.6,32.0,130.0)
const RESCUE_DOCK := Vector3(-42,0,0)
const RESCUE_POINTS := [Vector3(86.3,0,-27),Vector3(22,0,2.3),Vector3(-26,0,2.3)]
const RESCUE_BLOCKS := [Vector3(-16,0,0),Vector3(5,0,0)]
const RECOVERY_LITTER := [Vector3(-24,0.25,4.9),Vector3(-5,0.25,-4.9),Vector3(12,0.25,4.9),Vector3(35,0.25,-4.9)]
var _rescue_room: Node3D
var _rescue_boat: CharacterBody3D
var _rescue_escort: Node3D
var _rescue_crew: Node3D
var _rescue_truck: Node3D
var _rescue_heli: Node3D
var _rescue_crate: Node3D
var _rescue_mud: Node3D
var _rescue_litter: Array[Node3D] = []
var _rescue_runners: Array[Dictionary] = []
var officer_start := Vector3.ZERO

func _early_exit() -> void:
	var turn := Vector3(5.6,0.25,4.9)
	var t := minf(1.0,_phase_elapsed/11.8)
	var p := officer_start.lerp(turn,t)
	if officer_start.z<0.0:
		# Cross at the start of the alert, before the carriageway ponds.
		p.z = lerpf(officer_start.z,4.9,smoothstep(0,0.3,t))
	street.player.global_position = p
	var facing := turn-officer_start
	if facing.length()>0.1:
		street.player.model.rotation.y = atan2(facing.x,facing.z)
		if street.player._pose!=null:
			street.player._pose.animate(3.0,0.016,true,0.0)

var _rescue_saved := 0
var _rescue_cleared := 0
var _rescue_cleaned := 0
var _yaw_rate:=0.0
var _steer_input:=0.0
var _rescue_speed := 0.0
var _rescue_returning := false
var _rescue_test_moved := false
var _rescue_blue := Color(0.02,0.35,0.65)
var _rescue_orange := Color(0.98,0.37,0.06)

func _rescue_label(parent: Node3D, wording: String, at: Vector3, size_: float = 0.008) -> Label3D:
	var l := Label3D.new()
	l.text = wording
	l.font_size = 48
	l.pixel_size = size_
	l.outline_size = 5
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at
	parent.add_child(l)
	return l

func _rescue_make_room() -> void:
	_rescue_room = Node3D.new()
	_scene_root.add_child(_rescue_room)
	_rescue_room.position = RESCUE_ROOM
	var wall := Color(0.79,0.72,0.60)
	_box(_rescue_room,Vector3(0,-0.15,0),Vector3(8,0.3,7),Color(0.43,0.35,0.25),true)
	for x in [-4.0,4.0]:
		_box(_rescue_room,Vector3(x,1.6,0),Vector3(0.2,3.2,7),wall,true)
	for z in [-3.5,3.5]:
		_box(_rescue_room,Vector3(0,1.6,z),Vector3(8,3.2,0.2),wall,true)
	_box(_rescue_room,Vector3(0,3.3,0),Vector3(8,0.2,7),wall,true)
	_box(_rescue_room,Vector3(-2.8,0.4,1.7),Vector3(1.3,0.8,2.2),Color(0.22,0.36,0.43),true)
	_box(_rescue_room,Vector3(2.75,0.52,-1.9),Vector3(1.6,1.04,0.8),Color(0.35,0.22,0.13),true)
	_box(_rescue_room,Vector3(2.75,1.12,-1.9),Vector3(0.22,0.14,0.35),Color(0.05,0.07,0.08))
	_rescue_label(_rescue_room,"CALL RESCUE [E]",Vector3(2.75,1.9,-1.9),0.005)
	_box(_rescue_room,Vector3(0,1.9,-3.37),Vector3(2.7,1.3,0.05),Color(0.28,0.42,0.54))
	_box(_rescue_room,Vector3(0,1.0,3.36),Vector3(1.3,2.0,0.06),Color(0.34,0.23,0.14))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,2.8,0)
	lamp.light_energy = 2.5
	lamp.omni_range = 12.0
	_rescue_room.add_child(lamp)
	_rescue_room.hide()

func _rescue_enter_room() -> void:
	_story_mood("inside")
	_rescue_room.show()
	_window_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_apply_rain(0.20)
	street.player.global_position = RESCUE_ROOM+Vector3(0,0.1,1.0)
	street.player.velocity = Vector3.ZERO
	street.player.model.show()
	street.player.accept_input = true
	street.player.set_physics_process(true)
	street.player.camera.make_current()

func _rescue_start_flight() -> void:
	# Existing residential plot entrances, not the middle of buildings.
	_story_leave_driver_seat()
	_story_prepare_runners()

func _story_leave_driver_seat() -> void:
	_pending_toggle = false
	if _driving:
		# Return the field officer to pedestrian control before the scripted evacuation.
		var car: CharacterBody3D = _active.body
		car.velocity = Vector3.ZERO
		_driving = false
		_active.clear()
		_drive_speed = 0.0
		_mount_left = 0.0
		street.player.collision_layer = _saved_layer
		street.player.collision_mask = _saved_mask
		street.player.chapter_unseat_pose()
		street.player.accept_input = true

func _story_prepare_runners() -> void:
	street.evacuation.set_physics_process(false)
	_rescue_runners.clear()
	_story_runner_starts.clear()
	for r in _residents:
		_story_runner_starts.append(r.node.global_position)
	var doors := [Vector3(-27.6,0.25,7.8),Vector3(19.625,0.25,-7.8),Vector3(-5.65,0.25,7.8),Vector3(27.2,0.25,7.8)]
	for i in range(street.npcs.size()):
		var npc: Dictionary = street.npcs[i]
		var model: Node3D = npc.node
		if model.has_meta("story_controlled") or not model.visible:
			continue
		model.show()
		for c in street.evacuation.citizens:
			if c.npc.node == model:
				c.marker.hide()
		var target: Vector3 = doors[i%doors.size()]
		var start := model.global_position
		_rescue_runners.append({"model":model,"start":start,"turn":Vector3(target.x,0.25,start.z),"end":target,"npc":npc,"officer":false})
	_rescue_runners.append({"model":street.player,"start":street.player.global_position,"turn":Vector3(5.6,0.25,4.9),"end":RESCUE_HOME,"officer":true})
	_play_cut([
		_shot(4.0,Vector3(-26,1.7,4.6),Vector3(3,2.0,-5),"Flood warning. The neighbours climb to higher ground."),
		_shot(4.0,REFUGES[0],Vector3(3.4,1.6,2.2),"Kavya waits on the school steps. Her friend has made it inside."),
		_shot(8.0,RESCUE_HOME,Vector3(2,3,-5),"Field Officer: I made it inside. I’ll call for a boat."),
		_shot(4.5,REFUGES[1],Vector3(3,1.5,-4),"Raju leaves his auto. The road to the school is cut off."),
		_shot(5.0,Vector3(-24,1,3),Vector3(-8,4,-7),"At the west stoop the elder watches the water reach the lower steps."),
		_shot(4.7,RESCUE_HOME+Vector3.UP,Vector3(3,2,-6),"Inside the house  •  Find the telephone and call the emergency response team.")],"rescue_shelter")

func _rescue_animate_flight() -> void:
	for i in range(_rescue_runners.size()):
		var r: Dictionary = _rescue_runners[i]
		var t := clampf(_cut_elapsed/(2.8 if r.officer else 3.2),0.0,1.0)
		if r.officer and r.start.distance_to(r.turn)>7.0:
			t = clampf((_phase_elapsed+_cut_elapsed*0.1)/12.5,0.0,1.0)
			if _cut_elapsed>=_cut_duration:
				t = 1.0
		var model: Node3D = r.model
		var a: Vector3 = r.start
		var b: Vector3 = r.turn
		var c: Vector3 = r.end
		var split := clampf(a.distance_to(b)/maxf(0.01,a.distance_to(b)+b.distance_to(c)),0.1,0.92)
		var target := a.lerp(b,t/split) if t<split else b.lerp(c,(t-split)/(1.0-split))
		var direction := target-model.global_position
		model.global_position = target
		if direction.length()>0.001:
			var yaw := atan2(direction.x,direction.z)
			if r.officer:
				street.player.model.rotation.y = yaw
				if street.player._pose != null:
					street.player._pose.animate(4.0,0.016,true,0.0)
			else:
				model.rotation.y = yaw
				if r.npc.has("civilian_pose"):
					r.npc.civilian_pose.animate(4.0,0.016,true,0.0)
		if t>=1.0:
			if r.officer:
				street.player.model.hide()
			else:
				model.hide()

func _rescue_person(parent: Node3D, at: Vector3, uniform: bool) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = at
	var shirt := _rescue_blue if uniform else Color(0.64,0.28,0.35)
	_box(root,Vector3(0,0.88,0),Vector3(0.48,0.62,0.32),shirt)
	_box(root,Vector3(0,1.37,0),Vector3(0.27,0.29,0.27),Color(0.68,0.46,0.30))
	for x in [-0.16,0.16]:
		_box(root,Vector3(x,0.30,0),Vector3(0.16,0.6,0.19),Color(0.12,0.19,0.25))
	for x in [-0.30,0.30]:
		_box(root,Vector3(x,0.88,0),Vector3(0.14,0.55,0.15),shirt)
	if uniform:
		_box(root,Vector3(0,1.55,0),Vector3(0.36,0.14,0.36),_rescue_blue)
		_box(root,Vector3(0,0.94,0),Vector3(0.53,0.44,0.37),_rescue_orange)
	var rig = street._civilian_visual(root,"crew")
	if rig!=null:
		root.set_meta("story_pose",rig)
	if rig==null and uniform:
		_box(root,Vector3(0,1.09,0),Vector3(0.48,0.47,0.34),_rescue_orange)
		for side in [-0.13,0.13]:
			_box(root,Vector3(side,1.10,0.178),Vector3(0.065,0.37,0.018),Color("ece7ad"))
		var helmet := MeshInstance3D.new()
		var dome := SphereMesh.new()
		dome.radius = 0.179
		dome.height = 0.29
		dome.is_hemisphere = true
		helmet.mesh = dome
		helmet.position.y = 1.56
		helmet.material_override = _park_material("crew_helmet",Color("dddcd0"))
		root.add_child(helmet)
	return root

func _story_tube(parent: Node3D, at: Vector3, axis: Vector3, length_m: float, radius: float, paint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var tube := CapsuleMesh.new()
	tube.radius = radius
	tube.height = length_m
	tube.radial_segments = 16
	tube.rings = 6
	node.mesh = tube
	node.position = at
	node.quaternion = Quaternion(Vector3.UP,axis.normalized())
	node.material_override = _park_material("response_"+paint.to_html(),paint)
	parent.add_child(node)
	return node

func _rescue_make_boat(parent: Node3D) -> Node3D:
	var hull := Node3D.new()
	parent.add_child(hull)
	_box(hull,Vector3(0,0.04,0),Vector3(1.65,0.24,3.5),_rescue_blue)
	for x in [-0.79,0.79]:
		_story_tube(hull,Vector3(x,0.24,0),Vector3.BACK,3.88,0.225,_rescue_orange)
		_story_tube(hull,Vector3(x*1.25,0.24,0),Vector3.BACK,3.46,0.045,_rescue_blue)
		for z in [-1.2,-0.46,0.46,1.2]:
			_box(hull,Vector3(x,0.47,z),Vector3(0.13,0.05,0.14),Color("2b3743"))
		_story_tube(hull,Vector3(x,0.50,0),Vector3.BACK,2.52,0.018,Color("d9c199"))
	for end in [-1.71,1.71]:
		_story_tube(hull,Vector3(0,0.22,end),Vector3.RIGHT,1.95,0.20,_rescue_orange)
	for z in [-1.06,-0.17,0.74]:
		_box(hull,Vector3(0,0.30,z),Vector3(1.20,0.28,0.36),Color("344957"))
	_box(hull,Vector3(0,0.37,-2.02),Vector3(0.46,0.68,0.48),Color(0.11,0.15,0.18))
	_story_rescue_equipment(hull)
	street.detail_world.boat(hull)
	for side in [-1,1]:
		var marking := _rescue_label(hull,"KERE RESCUE",Vector3(1.023,.28,0),.0042)
		marking.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		marking.rotation.y = side*PI*.5
	return hull

func _rescue_call() -> void:
	stage = "rescue_arrival"
	_rescue_boat = CharacterBody3D.new()
	_rescue_boat.collision_layer = 0
	_rescue_boat.collision_mask = 3
	_scene_root.add_child(_rescue_boat)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9,0.5,3.8)
	collision.shape = shape
	collision.position.y = 0.2
	_rescue_boat.add_child(collision)
	_rescue_make_boat(_rescue_boat)
	_rescue_crew = _rescue_person(_rescue_boat,Vector3(0,-0.30,-1.06),true)
	_rescue_crew.name = "EmergencyCommander"
	_pose_actor(_rescue_crew,0,0.016,true)
	_rescue_boat.global_position = RESCUE_DOCK+Vector3(-9,street.chapter_surface_at(RESCUE_DOCK),0)
	_rescue_boat.rotation.y = PI/2.0
	_rescue_escort = _rescue_make_boat(_scene_root)
	_rescue_escort.global_position = Vector3(-55,street.chapter_surface_at(Vector3(-55,0,EAST_LANE)),EAST_LANE)
	_rescue_escort.rotation.y = PI/2.0
	boat_mate = _rescue_person(_rescue_escort,Vector3(0,-0.30,-1.06),true)
	boat_mate.set_meta("boat_crew",true)
	_pose_actor(boat_mate,0,0.016,true)
	_story_rapid_response()

func _rescue_control() -> void:
	stage = "boat_rescue"
	control_role = "Rescue Commander"
	_pending_toggle = false
	street.player.accept_input = false
	street.player.set_physics_process(false)
	_rescue_boat.global_position = RESCUE_DOCK+Vector3.UP*street.chapter_surface_at(RESCUE_DOCK)
	_rescue_escort.show()
	_rescue_escort.position = Vector3(-46,street.chapter_surface_at(Vector3(-46,0,EAST_LANE)),EAST_LANE)
	_camera.make_current()
	_clear_sites()
	_story_rescue_sites()
	_east_feed()
	_road_plate(0)
	_rescue_test_start = _rescue_boat.global_position
	_officer_at_phone = street.player.global_position
	_window_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _test_mode:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--order="):
				_route_order(arg.get_slice("=",1))
		if "--cross-streets" in OS.get_cmdline_user_args():
			var detour := [Vector2(-84,0),Vector2(-84,-12),Vector2(-84,0),Vector2(-32.4,0),Vector2(-32.4,-16),Vector2(-32.4,0)]
			test_channel = detour+test_channel
			test_stops = [-1,-1,-1,-1,-1,-1]+test_stops
			print("FLOOD SURVEY ",_hull_sample(Vector3(88,0,-36),PI,true)," dry ",_hull_sample(Vector3(104,0,92),0,true))
	print("RESCUE_CONTROL crew=true officer_at_home=true")
	_rescue_camera()

func _rescue_camera() -> void:
	var p := _rescue_boat.global_position
	var back := Vector3(0,4.2,-7.2).rotated(Vector3.UP,_rescue_boat.rotation.y)
	var target := p+Vector3.UP*.85
	var ray := PhysicsRayQueryParameters3D.create(target,p+back,1)
	var hit := street.get_world_3d().direct_space_state.intersect_ray(ray)
	_camera.global_position = p+back if hit.is_empty() else hit.position+hit.normal*.25
	_camera.look_at(target,Vector3.UP)

func _rescue_drive(delta: float) -> void:
	if not _cut.is_empty() or _nav.opened:
		return
	var throttle := float(int(Input.is_physical_key_pressed(KEY_W))-int(Input.is_physical_key_pressed(KEY_S)))
	var steer := float(int(Input.is_physical_key_pressed(KEY_A))-int(Input.is_physical_key_pressed(KEY_D)))
	if Input.is_physical_key_pressed(KEY_SPACE) or (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _test_mode):
		throttle = 0.0
		steer = 0.0
	var braking := Input.is_physical_key_pressed(KEY_SPACE)
	if _visual_tour and _route_leg==6 and _cut.is_empty() and not has_meta("boat_pic"):
		set_meta("boat_pic",true)
		_story_capture("boat-seated")
	if _test_mode and not _test_boat_controls:
		_rescue_test_time += delta
		throttle = 1.0 if _rescue_test_time<1.1 else 0.0
		steer = 0.06 if _rescue_test_time<0.5 else 0.0
		braking = _rescue_test_time>=1.1
	elif _test_mode:
		var orders := _story_pilot()
		throttle = orders.x
		steer = orders.y
		braking = orders.z>0.5
	var prior_speed := _rescue_speed
	var target_speed := throttle*(7.0 if throttle>=0.0 else 2.5)
	_rescue_speed = move_toward(_rescue_speed,target_speed,delta*(6.5 if braking else ((2.55-.10*order.size()) if throttle!=0.0 else (.82+.024*_rescue_speed*_rescue_speed))))
	if is_instance_valid(_motor):
		_motor.pitch_scale = 0.78+absf(_rescue_speed)*0.095
	_yaw_rate=lerpf(_yaw_rate,steer*(1.65-.09*absf(_rescue_speed)/7.),1.-exp(-12.*delta))
	var yaw := _rescue_boat.rotation.y
	var next_yaw := yaw+_yaw_rate*delta
	# Test the pivot first. Even if it is blocked, straight reverse still works.
	if next_yaw!=yaw and not _boat_passage_free(_rescue_boat,_rescue_boat.global_position,next_yaw,_rescue_escort):
		next_yaw = yaw
		_yaw_rate = 0.0
	var forward := Vector3.BACK.rotated(Vector3.UP,next_yaw)
	var from := _rescue_boat.global_position
	var movement := forward*_rescue_speed*delta
	var candidate := _story_boat_limit(from+movement,from)
	var hull := _hull_sample(candidate,next_yaw,true)
	var draft := 0.19+0.013*order.size()
	var clearance := hull.w-draft
	if clearance<0.18:
		var current := _hull_sample(from,yaw,true)
		if clearance<0.0 and hull.w<current.w+0.00001:
			candidate = from
			next_yaw = yaw
			_rescue_speed = 0.0
		else:
			var drag := lerpf(0.24,1.0,smoothstep(0.0,0.18,clearance))
			candidate = from.lerp(candidate,drag)
			_rescue_speed = clampf(_rescue_speed,-2.5*drag,7.0*drag)
		if _notice_left<=0.0:
			_set_notice("Shallows or obstruction • reverse gently into deeper water")
	_rescue_boat.rotation.y = next_yaw
	if not _boat_passage_free(_rescue_boat,candidate,next_yaw,_rescue_escort):
		candidate = from
		_rescue_speed = 0.0
		if _notice_left<=0.0:
			_set_notice("Other rescue boat nearby • reverse or steer clear")
	for i in order:
		var passenger: Node3D = _residents[i].node
		_pose_actor(passenger,0,delta,true)
		if _test_mode:
			assert(passenger.get_parent()==_rescue_boat and passenger.position.distance_to(_story_seat(i))<0.01)
			seat_checks += 1
	movement = candidate-_rescue_boat.global_position
	movement.y = 0.0
	var contact := _rescue_boat.move_and_collide(movement)
	if contact!=null and movement.length()>0.001:
		_rescue_speed = move_toward(_rescue_speed,0,delta*8.0)
	if _test_mode and not _test_boat_controls and _rescue_test_time>=1.9:
		_test_boat_controls = _rescue_test_start.distance_to(_rescue_boat.global_position)>0.45 and absf(_rescue_speed)<0.1 and street.player.global_position.distance_to(_officer_at_phone)<0.05 and not street.player.accept_input
		if not _test_boat_controls:
			push_error("STORY_TEST independent commander, hull motion or braking failed")
			get_tree().quit(43)
		else:
			print("STORY_BOAT_DRIVER PASS")
	var sample := _hull_sample(_rescue_boat.global_position,_rescue_boat.rotation.y,false)
	var heel := 0.0
	for rider in order:
		heel += _story_seat(rider).x
	var gain := 1.0-exp(-6.5*delta)
	var accel := clampf((_rescue_speed-prior_speed)/maxf(delta,0.001),-5.0,3.0)
	_rescue_boat.rotation.x = lerpf(_rescue_boat.rotation.x,clampf(sample.y-.004*_rescue_speed-.006*accel+.008*sin(3.*_chapter_time),-.085,.085),gain)
	_rescue_boat.rotation.z = lerpf(_rescue_boat.rotation.z,clampf(sample.z+.005*_yaw_rate*_rescue_speed-.044*heel+.011*sin(1.9*_chapter_time),-.086,.086),gain)
	var target := sample.x-.013*order.size()+.009*sin(_chapter_time*3.)
	_rescue_boat.global_position.y = clampf(lerpf(_rescue_boat.global_position.y,target,1.-exp(-18.*delta)),target-.038,target+.038)
	_rescue_camera()

# Mooring freezes the command boat. Reserve the escort's return lane and
# turning space first so neither crew can be stranded waiting for the other.
func _east_berth_clear(p: Vector3) -> bool:
	if east_leg>=7:
		return true
	var yaw := _rescue_boat.rotation.y
	var corner: Vector2 = EAST_ROUTE[5]
	if east_leg<=5:
		var reach_z := HULL_HALF_LENGTH*absf(cos(yaw))+HULL_BEAM_RADIUS*absf(sin(yaw))+MOTOR_OFFSET*cos(yaw)
		if p.z-reach_z<EAST_LANE+HULL_BEAM_RADIUS+.03:
			return false
	# Keep the largest possible rotating footprint clear at the last bend.
	return p.x-corner.x>HULL_BEAM_RADIUS+absf(sin(yaw))*HULL_HALF_LENGTH+absf(cos(yaw))*HULL_BEAM_RADIUS+MOTOR_OFFSET and Vector2(p.x,p.z).distance_to(corner)>5.3

func _rescue_interact() -> void:
	if stage == "rescue_house":
		if street.player.global_position.distance_to(RESCUE_ROOM+Vector3(2.75,0.1,-1.9))<2.0:
			stage = "rescue_call"
			_story_phone()
		else:
			_set_notice("Walk to the phone on the table and press E.")
		return
	if stage != "boat_rescue":
		return
	var p := _rescue_boat.global_position
	if absf(_rescue_speed)>0.25:
		_set_notice("Stop the boat using Space before helping.")
		return
	if _rescue_returning:
		if moored:
			return
		if Vector2(p.x-RESCUE_DOCK.x,p.z-RESCUE_DOCK.z).length()<3.2:
			if _handoff_ready():
				_story_land()
			elif not _east_berth_clear(p):
				_set_notice("Leave room for the east crew • move closer to the shelter steps")
			else:
				moored = true
				_rescue_speed = 0
		return
	var best := -1
	var reach := 3.3
	for i in range(_sites.size()):
		var s: Dictionary = _sites[i]
		var q: Vector3 = s.pos
		var d := Vector2(p.x-q.x,p.z-q.z).length()
		if not s.done and d<reach:
			best = i
			reach = d
	if best<0:
		_set_notice("Approach a marked resident or blockage and press E.")
		return
	_story_assist(best)

func _rescue_begin_recovery() -> void:
	rescue_ledger = _census()
	handoff_people = roster.duplicate()
	print("EAST_HANDOFF ",east_states," plaza peak ",plaza_max," roster ",handoff_people)
	print("SHELTER_HANDOFF ",rescue_ledger," order=",order," risk=",exposed)
	if _test_mode and "--route-only" in OS.get_cmdline_user_args():
		var valid := seat_checks>0 and _rescue_cleared==2 and _delivered==3 and _unsafe_count()==0 and order.size()==3 and roster.size()==14 and _handoff_ready() and east_log.size()>=10
		print("ROUTE_VALID ",valid)
		set_process(false)
		set_physics_process(false)
		street.finish_chapter_test(0 if valid else 8)
		return
	_clear_sites()
	stage = "rescue_recovery"
	control_role = "Field Officer"
	_rescue_speed = 0.0
	_recovery_volume = village_m3
	_recovery_base_discharge = discharge_m3
	_window_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_apply_rain(0.0)
	_story_mood("recovery")
	_story_aftermath()
	_rescue_truck = Node3D.new()
	_scene_root.add_child(_rescue_truck)
	_rescue_truck.position = Vector3(-32,0,0)
	_rescue_truck.rotation.y = PI/2.0
	_box(_rescue_truck,Vector3(0,0.64,0),Vector3(2.6,0.55,6.2),Color(0.15,0.18,0.20))
	_box(_rescue_truck,Vector3(0,1.65,-2.0),Vector3(2.5,1.8,2.0),_rescue_blue)
	_box(_rescue_truck,Vector3(0,2.0,-3.02),Vector3(2.05,0.7,0.05),Color(0.16,0.29,0.36))
	for side in [-1.0,1.0]:
		_box(_rescue_truck,Vector3(1.26*side,1.99,-2.07),Vector3(0.04,0.69,1.36),Color("324654"))
		_box(_rescue_truck,Vector3(1.4*side,1.91,-2.74),Vector3(0.29,0.33,0.14),Color("243138"))
		_box(_rescue_truck,Vector3(0.94*side,1.08,-3.05),Vector3(0.42,0.19,0.08),Color("f4ddb0"))
		_box(_rescue_truck,Vector3(1.30*side,0.84,0.92),Vector3(0.035,0.10,4.14),_rescue_orange)
	for slat in range(4):
		_box(_rescue_truck,Vector3(0,1.04+slat*0.12,-3.03),Vector3(1.13,0.06,0.08),Color("172737"))
	for x in [-1.27,1.27]:
		for z in [-2.1,1.8,2.65]:
			_detail_cylinder(_rescue_truck,Vector3(x,0.48,z),0.48,0.30,Vector3.RIGHT,Color(0.08,0.09,0.10))
	_rescue_label(_rescue_truck,"KERE | RELIEF TRANSPORT",Vector3(0,2.9,-1.6),0.006)
	for rail in [-1.05,1.05]:
		_box(_rescue_truck,Vector3(rail,1.42,0.8),Vector3(0.09,1.25,3.95),Color("655f50"))
	_rescue_heli = Node3D.new()
	_scene_root.add_child(_rescue_heli)
	_rescue_heli.position = Vector3(58,24,0)
	var body := _story_tube(_rescue_heli,Vector3.ZERO,Vector3.BACK,5.3,1.10,_rescue_blue)
	body.scale.z = 0.84
	var glass := _story_tube(_rescue_heli,Vector3(0,0.19,-1.47),Vector3.BACK,2.53,1.025,Color("243f51"))
	glass.scale.z = 0.70
	for side in [-1,1]:
		_box(_rescue_heli,Vector3(1.07*side,0.12,-0.15),Vector3(0.075,0.64,1.15),Color("365660"))
		_box(_rescue_heli,Vector3(1.04*side,-0.31,0),Vector3(0.095,0.15,3.0),_rescue_orange)
		for rail in [-0.84,0.84]:
			_box(_rescue_heli,Vector3(0.87*side,-0.87,rail),Vector3(0.10,0.63,0.10),Color("444854"))
	var tail_rotor := Node3D.new()
	tail_rotor.name = "TailRotor"
	_rescue_heli.add_child(tail_rotor)
	tail_rotor.position = Vector3(0.24,0.87,5.28)
	_box(tail_rotor,Vector3.ZERO,Vector3(0.06,1.78,0.12),Color("242931"))
	_box(tail_rotor,Vector3.ZERO,Vector3(0.06,0.12,1.78),Color("242931"))
	_box(_rescue_heli,Vector3(0,0.2,3.6),Vector3(0.4,0.5,4.1),_rescue_blue)
	_box(_rescue_heli,Vector3(0,1.0,5.3),Vector3(0.35,1.45,0.8),_rescue_blue)
	for x in [-0.95,0.95]:
		_box(_rescue_heli,Vector3(x,-1.15,0),Vector3(0.14,0.15,3.4),Color(0.13,0.15,0.16))
	var rotor := Node3D.new()
	_rescue_heli.add_child(rotor)
	rotor.name = "ReliefRotor"
	rotor.position.y = 1.18
	_box(rotor,Vector3.ZERO,Vector3(8.8,0.08,0.25),Color(0.12,0.13,0.14))
	_box(rotor,Vector3.ZERO,Vector3(0.25,0.08,8.8),Color(0.12,0.13,0.14))
	_rescue_label(_rescue_heli,"KERE | AIR RELIEF",Vector3(0,0.9,0),0.007)
	_rescue_crate = _box(_scene_root,Vector3(19,11,1),Vector3(1.15,0.85,1.0),Color(0.71,0.53,0.29))
	_rescue_label(_rescue_crate,"FOOD & WATER",Vector3(0,0.75,0),0.005)
	_rescue_crate.hide()
	_story_recovery_props()
	street.detail_world.aircraft()
	_play_cut([
		_shot(4.0,LANDING,Vector3(3,3,-6),"Shelter desk: All three received. Returning the radio to the field officer."),
		_shot(4.0,RESCUE_ROOM+Vector3(1.7,1.1,-1.4),Vector3(-1,0.4,2),"Field Officer: I have the handover. Start the drainage pumps and bring the carrier in when the road clears."),
		_shot(11.0,Vector3(-42,1,1),Vector3(-1,3.5,-6),"The crew winches both boats onto the carrier and secures the load."),
		_shot(6.0,Vector3(-57,1,1.45),Vector3(1,5,-7),"The carrier takes the cleared west road. Water remains pooled along the kerb."),
		_shot(7.0,Vector3(-40,5,-2),Vector3(6,4,9),"Air relief holds above the marked unloading lane. Residents wait at the shelter."),
		_shot(8.0,Vector3(-40,1,-2),Vector3(-3,2,4),"The crew releases the cable and opens the food and drinking-water supplies."),
		_shot(16.0,LANDING,Vector3(4,3,-7),"The shelter worker hands a parcel to Kavya, Raju and their neighbour."),
		_shot(3.5,RESCUE_HOME,Vector3(3,2.5,-5),"Municipal Field Officer • The doorway is clear. Time to inspect the damage.")],"rescue_cleanup")
	print("RESCUE_RETURN officer=true saved=",_rescue_saved," cleared=",_rescue_cleared)

func _rescue_cleanup_start() -> void:
	_gangway.hide()
	if is_instance_valid(_rotor_sound):
		_rotor_sound.stop()
	_return_cabs()
	stage = "post_cleanup"
	_receiver.hide()
	for n in [_rescue_crew,boat_mate]:
		if is_instance_valid(n):
			n.hide()
	street.player.global_position = RESCUE_HOME+Vector3(0,0.20,-2.9)
	street.player.model.show()
	_rescue_room.hide()
	street.player.accept_input = true
	street.player.set_physics_process(true)
	street.player.camera.make_current()
	for n in [_rescue_truck,_rescue_heli,_rescue_crate,_rescue_boat,_rescue_escort]:
		if is_instance_valid(n):
			n.hide()
	for i in range(RECOVERY_LITTER.size()):
		_add_site(RECOVERY_LITTER[i],"Flood debris %d [E]"%(i+1),Color(0.95,0.68,0.24),_rescue_litter[i])
	for npc in street.npcs:
		npc.node.show()
	street.evacuation._reset_day()
	street.evacuation.set_physics_process(true)
	_story_save("recovery")
	print("RESCUE_CLEANUP_READY")

# Story actors live for the whole chapter. Their patrol controller yields while
# a scripted performance owns them. Boarding reparents the same node to the hull.
const RESIDENT_NAMES := ["Kavya", "Raju", "Elderly resident"]
const REFUGES := [Vector3(84.25,1.74,-27),Vector3(22,1.74,4.65),Vector3(-26,1.74,4.65)]
const ROUTE_SAMPLES := [Vector3(85,0,-26),Vector3(22,0,1.7),Vector3(-26,0,4.6)]
const PLAZA := Vector3(75.5,0.22,-13)
const LANDING := Vector3(-42,1.75,5.0)
const AUTO_STAND := Vector3(25.5,0.04,4.3)
var _rotor_sound: AudioStreamPlayer3D
var _wake: Array[MeshInstance3D] = []
var _beacons: Array[StandardMaterial3D] = []
var _residents: Array[Dictionary] = []
var _engineer: Node3D
var _receiver: Node3D
var _raju_auto: Node3D
var _seat: Node3D
var _morning_stall: Node3D
var _shutter: Node3D
var _stall_buyer: Node3D
var _school_friend: Node3D
var _bags: Array[Node3D] = []
var _pending_site := -1
var _delivery_start: Array[Vector3] = []
var _delivered := 0
var _aid_count := 0
var _boarding_start := Vector3.ZERO
var _debris_start := Vector3.ZERO
var _load_start: Array[Transform3D] = []
var _recovery_volume := 0.0
var _recovery_base_discharge := 0.0
var _first_exposure := [false,false,false]
var _second_exposure := [false,false,false]
var _worst_route := [0.0,0.0,0.0]
var _safe_thresholds := [0.20,0.30,0.15]
var _score_player: AudioStreamPlayer
var _motor: AudioStreamPlayer3D
var _caller_lamp: OmniLight3D
var _window_view: SubViewport
var _mooring: Node3D
var _hoist: Node3D
var _crate_lid: Node3D
var _weather_warned := false
var _commissioned := false
var _checkpoint_loading := false
var _meeting_from: Array[Vector3] = []
var _story_runner_starts: Array[Vector3] = []
var _last_story_mood := ""
var _inference_start_ms := 0
var _visual_tour := false
var _capture_index := 0
var _capture_dir := ""
var _gangway: Node3D
var _towline: Node3D
var _straps: Array[Node3D] = []
var _screen_solids: Array[Node3D] = []
var _winch_line: Node3D
var _story_sun: DirectionalLight3D
var _sun_original := Color.WHITE
var _birds: AudioStreamPlayer3D
var _rescue_test_time := 0.0
var _rescue_test_start := Vector3.ZERO
var _officer_at_phone := Vector3.ZERO
var _test_boat_controls := false
var _workmates: Array[Node3D] = []
var _story_drain_waste: Node3D

func _story_actor(kind: String, at: Vector3, casting: String = "") -> Node3D:
	var body: Node3D = street._part(kind,at,0.0,_scene_root)
	body.set_meta("cast_id",casting if casting!="" else ("man" if kind=="npc_man" else "woman"))
	var pose = street._civilian_visual(body,kind)
	if pose != null:
		body.set_meta("story_pose",pose)
	return body

func _pose_actor(body: Node3D, speed: float, delta: float, sitting := false) -> void:
	if not body.has_meta("story_pose"):
		return
	var pose = body.get_meta("story_pose")
	if sitting:
		pose.seated()
	else:
		pose.animate(speed,maxf(delta,0.001),true,0.0)

func _place_actor(body: Node3D, at: Vector3, delta: float) -> void:
	var diff := at-body.global_position
	body.global_position = at
	if Vector2(diff.x,diff.z).length()>0.003:
		body.rotation.y = lerp_angle(body.rotation.y,atan2(diff.x,diff.z),1.0-exp(-14.0*delta))
	_pose_actor(body,minf(2.7,diff.length()/maxf(delta,0.01)),delta)

func _story_setup() -> void:
	_visual_tour = _test_mode and "--story-visual-tour" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	if _visual_tour:
		_capture_dir = "user://story_frames_%d"%int(Time.get_unix_time_from_system())
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_capture_dir))
	for kind in ["kavya","npc_man","npc_elder"]:
		for npc in street.npcs:
			if npc.prefix != kind:
				continue
			var body: Node3D = npc.node
			body.set_meta("story_controlled",true)
			if npc.has("civilian_pose"):
				body.set_meta("story_pose",npc.civilian_pose)
			_residents.append(npc)
			break
	for i in range(3):
		var at: Vector3 = REFUGES[i]
		_box(_scene_root,at-Vector3.UP*0.11,Vector3(1.65,0.22,2.4),Color("8b806a"),true)
		for side in [-0.55,0.55]:
			_box(_scene_root,at+Vector3(side,-0.85,0.7),Vector3(0.15,1.7,0.15),Color("827761"),true)
		for step in range(8):
			var h := 0.1875*(step+1)+0.24
			_box(_scene_root,at+Vector3(-2.85+0.27*step,h/2.0-at.y,0),Vector3(0.28,h,1.02),Color("9a907b"),true)
		for dx in [-0.65,0.65]:
			_box(_scene_root,at+Vector3(dx,-0.87,-0.82),Vector3(0.18,1.74,0.18),Color("786f60"))
			_box(_scene_root,at+Vector3(dx,0.45,1.03),Vector3(0.07,0.9,0.07),Color("534c40"))
		_box(_scene_root,at+Vector3(0,0.89,1.03),Vector3(1.4,0.07,0.07),Color("68584c"))
		var bag := _box(_scene_root,Vector3.ZERO,Vector3(0.32,0.24,0.18),Color("ac7950"))
		_box(bag,Vector3(0,0.02,0.093),Vector3(0.10,0.22,0.01),Color("ead9b9"))
		bag.hide()
		_bags.append(bag)
	_raju_auto = street._vehicle_visual("auto_rickshaw",AUTO_STAND,PI/2.0)
	_seat = _box(_scene_root,Vector3(-29.95,0.55,5.25),Vector3(1.30,0.17,0.6),Color("70604b"))
	for x in [-0.48,0.48]:
		_box(_seat,Vector3(x,-0.24,0),Vector3(0.12,0.5,0.35),Color("403d39"))
	_engineer = _story_actor("npc_woman",PLAZA+Vector3(1,0,1),"engineer")
	_box(_engineer,Vector3(0.32,0.87,0.20),Vector3(0.23,0.03,0.32),Color("514538"))
	_receiver = _rescue_person(_scene_root,LANDING+Vector3(-1.1,0,0.4),true)
	_receiver.hide()
	_mooring = _box(_scene_root,LANDING-Vector3.UP*0.14,Vector3(6.2,0.26,3.4),Color("746556"),true)
	var sign := _box(_mooring,Vector3(0,1.85,1.48),Vector3(3.2,0.48,0.08),Color("275852"))
	for x in [-1.25,1.25]:
		_box(_mooring,Vector3(x,0.88,1.48),Vector3(0.085,1.80,0.085),Color("565850"))
	for side in [-2.94,2.94]:
		for z in [-1.4,0,1.4]:
			_box(_mooring,Vector3(side,-0.77,z),Vector3(0.23,1.53,0.23),Color("766b58"))
			_box(_mooring,Vector3(side,1.30,z),Vector3(0.09,2.6,0.09),Color("385557"))
		for y in [0.6,1.06]:
			_box(_mooring,Vector3(side,y,0),Vector3(0.08,0.08,3.0),Color("e0c378"))
	_box(_mooring,Vector3(0,2.68,0),Vector3(6.45,0.14,3.6),Color("246b70"))
	_box(_mooring,Vector3(-1.95,0.44,1),Vector3(1.6,0.18,0.52),Color("bb8959"))
	for j in 9:
		var h := (9-j)*1.75/9.0
		_box(_scene_root,Vector3(-38.75+j*0.26,h*0.5,5),Vector3(0.27,h,1.2),Color("857b68"),true)
	var kit := _box(_mooring,Vector3(2.28,0.42,0.91),Vector3(0.82,0.55,0.64),Color("ebefdb"))
	for dims in [Vector3(0.10,0.38,0.03),Vector3(0.38,0.10,0.03)]:
		_box(kit,Vector3(0,0,-0.33),dims,Color("be3931"))
	for j in 3:
		_box(kit,Vector3(-0.25+j*0.22,0.46,0),Vector3(0.17,0.37,0.17),Color("5bb4da"))
	var board := _rescue_label(sign,"KERE ROAD  •  RELIEF SHELTER",Vector3(0,0,-0.049),0.0026)
	board.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	board.rotation.y = PI
	for v in [Vector3(-2.7,-0.68,1.3),Vector3(2.7,-0.68,1.3)]:
		_box(_mooring,v,Vector3(0.17,1.4,0.17),Color("655f55"))
	_school_friend = _story_actor("kavya",Vector3(82.7,0.24,-22),"friend")
	_stall_buyer = _story_actor("npc_woman",Vector3(-17.0,0.25,-4.8))
	_morning_stall = _box(_scene_root,Vector3(-16,0.78,-5.9),Vector3(1.6,0.10,0.70),Color("886448"))
	for dx in [-0.64,0.64]:
		_box(_morning_stall,Vector3(dx,-0.27,0),Vector3(0.1,0.54,0.48),Color("6c503c"))
		_box(_morning_stall,Vector3(dx,0.85,-0.27),Vector3(0.07,1.7,0.07),Color("66594c"))
	_shutter = _box(_morning_stall,Vector3(0,1.05,-0.29),Vector3(1.6,1.4,0.07),Color("4a6863"))
	for i in range(12):
		var tomato := MeshInstance3D.new()
		var fruit := SphereMesh.new()
		fruit.radius = 0.09
		fruit.height = 0.16
		fruit.radial_segments = 8
		fruit.rings = 4
		tomato.mesh = fruit
		tomato.material_override = _park_material("produce_%d"%(i%2),Color("c65835") if i%2==0 else Color("71883c"))
		tomato.position = Vector3(-0.58+(i%6)*0.22,0.13,0.05 if i<6 else -0.13)
		_morning_stall.add_child(tomato)
	for inlet in DRAINS:
		var chamber := _box(_scene_root,inlet-Vector3.UP*0.012,Vector3(1.25,0.044,0.46),Color("354348"))
		for j in 9:
			_box(chamber,Vector3(-0.54+j*0.135,0.025,0),Vector3(0.044,0.028,0.43),Color("919189"))
		var wet := _box(chamber,Vector3(0,0.023,0),Vector3(1.14,0.012,0.36),Color("3b9eaf"))
		wet.hide()
		valves.append(wet)
	var drain_pos: Vector3 = DRAINS[0]
	_story_drain_waste = _box(_scene_root,drain_pos+Vector3(0,.06,0),Vector3(1.2,0.09,0.45),Color("4b4439"))
	_show_first_blockage(false)
	for i in range(5):
		_box(_story_drain_waste,Vector3(-0.48+i*0.24,0.055,0.04*sin(i)),Vector3(0.13,0.07,0.20),Color("85784f"))
	for i in range(2):
		var worker := _rescue_person(_scene_root,PLAZA+Vector3(1.8,0,i-.5),true)
		_workmates.append(worker)
	_east_setup()
	_score_player = AudioStreamPlayer.new()
	_score_player.volume_db = -25.0
	add_child(_score_player)
	_birds = AudioStreamPlayer3D.new()
	_birds.stream = _story_bird_call()
	_birds.position = Vector3(-12,4,-5.8)
	_birds.volume_db = -17
	_birds.unit_size = 12
	_scene_root.add_child(_birds)
	_story_morning(0.0,0.016)
	_story_window()
	for light in street.find_children("*","DirectionalLight3D",true,false):
		_story_sun = light
		_sun_original = _story_sun.light_color
		break
	_gangway = _box(_scene_root,Vector3.ZERO,Vector3(0.84,0.09,1),Color("8c826e"))
	_gangway.hide()
	_towline = _box(_scene_root,Vector3.ZERO,Vector3(0.035,0.035,1),Color("bc9b68"))
	_towline.hide()

func _story_capture(label: String) -> void:
	_capture_index += 1
	var path := _capture_dir+"/%03d-%s.png"%[_capture_index,label]
	await RenderingServer.frame_post_draw
	if is_inside_tree():
		var frame := get_viewport().get_texture().get_image()
		if frame!=null and not frame.is_empty():
			var error := frame.save_png(path)
			if error!=OK:
				push_warning("Could not write story frame "+path)

func _bridge_between(prop: Node3D, a: Vector3, b: Vector3) -> void:
	if a.distance_to(b)<0.02:
		prop.hide()
		return
	prop.show()
	prop.global_position = (a+b)*0.5
	prop.look_at(b,Vector3.UP)
	prop.scale.z = a.distance_to(b)

func _story_window() -> void:
	_window_view = SubViewport.new()
	_window_view.size = Vector2i(768,384) if street._graphics_profile>=2 else Vector2i(384,192)
	_window_view.world_3d = street.get_world_3d()
	_window_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_rescue_room.add_child(_window_view)
	var eye := Camera3D.new()
	_window_view.add_child(eye)
	eye.global_position = RESCUE_HOME+Vector3(0,2.25,-0.5)
	eye.look_at(RESCUE_HOME+Vector3(-6,0,-9),Vector3.UP)
	eye.current = true
	var pane := MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(2.60,1.22)
	pane.mesh = glass
	pane.position = Vector3(0,1.9,-3.30)
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if DisplayServer.get_name()!="headless":
		surface.albedo_texture = _window_view.get_texture()
	pane.material_override = surface
	_rescue_room.add_child(pane)
	_box(_rescue_room,Vector3(0,1.9,-3.25),Vector3(0.045,1.28,0.05),Color("544b41"))
	_box(_rescue_room,Vector3(-2.8,0.88,2.49),Vector3(1.12,0.14,0.5),Color("c6bdaa"))
	_box(_rescue_room,Vector3(-2.8,0.82,1.16),Vector3(1.2,0.12,1.25),Color("7a6673"))
	_caller_lamp = OmniLight3D.new()
	_caller_lamp.light_color = Color("ffbd76")
	_caller_lamp.omni_range = 2.5
	_caller_lamp.position = Vector3(2.56,1.36,-1.85)
	_rescue_room.add_child(_caller_lamp)

func _story_morning(time: float, delta: float) -> void:
	var kavya: Node3D = _residents[0].node
	var t := clampf(time/9.0,0.0,1.0)
	_place_actor(kavya,Vector3(82.8,0.25,-18).lerp(Vector3(82.8,0.25,-25),t),delta)
	_place_actor(_school_friend,kavya.position+Vector3(-0.68,0,0.5),delta)
	_place_actor(_residents[1].node,Vector3(23.15,0.25,6.85).lerp(Vector3(23.7,0.25,4.4),t),delta)
	var elder: Node3D = _residents[2].node
	elder.position = _seat.position+Vector3(0,-0.59,-0.02)
	elder.rotation.y = PI
	_pose_actor(elder,0.0,delta,true)
	_shutter.scale.y = 1.0-0.93*t
	_shutter.position.y = 1.05+0.65*t
	_stall_buyer.rotation.y = PI*0.8
	_pose_actor(_stall_buyer,0.0,delta)

func _story_mood(mood: String) -> void:
	if mood == _last_story_mood or _test_mode or not is_instance_valid(_score_player):
		return
	_last_story_mood = mood
	var previous := _score_player
	var fade := create_tween()
	fade.tween_property(previous,"volume_db",-60.0,1.1)
	fade.tween_callback(previous.queue_free)
	_score_player = AudioStreamPlayer.new()
	add_child(_score_player)
	if mood=="meeting" or mood=="inside":
		return
	var tracks := {
		"morning":preload("res://story_music/morning.wav"),
		"alert":preload("res://story_music/storm.wav"),
		"storm":preload("res://story_music/storm.wav"),
		"response":preload("res://story_music/response.wav"),
		"recovery":preload("res://story_music/recovery.wav"),
		"work":preload("res://story_music/work.wav"),
		"relief":preload("res://story_music/relief.wav")}
	var track := tracks[mood] as AudioStreamWAV
	track.loop_end = roundi(track.get_length()*track.mix_rate)
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_score_player.stream = track
	_score_player.volume_db = -55.0
	_score_player.play()
	create_tween().tween_property(_score_player,"volume_db",-23.0 if mood in ["morning","recovery"] else -19.0,1.45)

func _shot(seconds: float, at: Vector3, offset: Vector3, line: String, drift := Vector3(0.65,0.12,0.3)) -> Array:
	return [seconds,at+offset,at+offset+drift,at,line]

func _story_intro() -> void:
	_story_mood("morning")
	if not _test_mode:
		_birds.play()
	var work: Vector3 = street.player.global_position+Vector3.UP
	_play_cut([
		_shot(5.0,Vector3(0,3,0),Vector3(-33,18,20),"Every morning, thousands of people begin another ordinary day.",Vector3(8,-2,-3)),
		_shot(4.0,_morning_stall.global_position+Vector3.UP*0.5,Vector3(2.5,1.0,3.2),"At the vegetable stall, the first customer waits for the shutter."),
		_shot(3.8,Vector3(82.8,1.1,-23),Vector3(4.2,1.2,-2.8),"Kavya takes the same footpath to Kere Public School every morning."),
		_shot(3.5,Vector3(23,1.0,4.2),Vector3(1.2,1.3,-3.8),"Raju checks his auto before the school run."),
		_shot(3.3,_seat.position+Vector3.UP*0.75,Vector3(2.0,0.8,-3.0),"Across the road, a neighbour takes his usual seat."),
		_shot(4.0,work,Vector3(2,0.8,-3),"Dispatch: Field Officer, check the drain mouths on your morning round."),
		_shot(4.0,DRAINS[0],Vector3(1.1,1.2,1.3),"But beneath these streets, a problem has been growing for years."),
		_shot(3.2,work,Vector3(-2.1,1.5,-3.6),"CHAPTER ONE — BEFORE THE NEXT RAIN")],"cleanup")

func _story_bird_call() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(2*wave.mix_rate*8)
	for start in [0.15,0.43,2.45,2.75,6.40]:
		for i in range(3300):
			var t := float(i)/wave.mix_rate
			var chirp := sin(TAU*(1850.0*t+2250.0*t*t))*pow(sin(PI*i/3300.0),2)
			pcm.encode_s16(2*(int(float(start)*wave.mix_rate)+i),int(chirp*3700))
	wave.data = pcm
	return wave

func _story_warning() -> void:
	_weather_warned = true
	_story_mood("alert")
	_play_cut([
		_shot(6.7,DRAINS[0],Vector3(1.8,1.5,2.1),"Dispatch: Field Officer, the weather department has issued a heavy rainfall warning. Several drainage channels are already operating near capacity."),
		_shot(5.0,street.player.global_position+Vector3.UP,Vector3(2.5,0.7,-2.8),"Field Officer: The streets are cleaner, but the drainage system may not handle another major storm.")],"weather_warning")

func _story_phone() -> void:
	for label in _rescue_room.find_children("*","Label3D",true,false):
		label.hide()
	street.player.model.rotation.y=1.96
	street.player._pose.animate(0.,.5,true)
	var phone := RESCUE_ROOM+Vector3(2.4,1.2,-1.7)
	_play_cut([
		_shot(7.5,phone,Vector3(-1.8,0.5,2.1),"Field Officer: Emergency response, this is the municipal field officer. Our neighborhood is flooding. Several residents are trapped and require immediate assistance."),
		_shot(5.8,RESCUE_HOME,Vector3(-3,2,-6),"Rescue Commander: We have received your location. Remain in a safe place. Our rescue teams are approaching."),
		_shot(4.0,phone,Vector3(-1.4,0.45,1.6),"Field Officer: Please prioritize the school area and vulnerable residents."),
		_shot(3.5,phone,Vector3(-1.1,0.4,1.4),"Rescue Commander: Understood. We're deploying now.")],"phone_complete")

func _story_refuge_positions() -> void:
	for i in range(_residents.size()):
		var r: Node3D = _residents[i].node
		r.show()
		r.global_position = REFUGES[i]
		r.rotation.y = PI/2.0 if i == 0 else PI
		_pose_actor(r,0.0,1.0)

func _story_rescue_equipment(hull: Node3D) -> void:
	for z in [-1.35,1.30]:
		var ring := MeshInstance3D.new()
		var rope := TorusMesh.new()
		rope.inner_radius = 0.20
		rope.outer_radius = 0.27
		rope.rings = 14
		rope.ring_segments = 6
		ring.mesh = rope
		ring.material_override = _park_material("rescue_line",Color("d6a966"))
		ring.position = Vector3(-0.62,0.49,z)
		hull.add_child(ring)
	var beacon := _box(hull,Vector3(0.65,0.66,-1.5),Vector3(0.13,0.21,0.13),Color("ef9551"))
	var lens := (beacon.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	lens.emission_enabled = true
	lens.emission = Color("ed833e")
	lens.emission_energy_multiplier = 1.8
	_beacons.append(lens)

func _story_rapid_response() -> void:
	_story_mood("response")
	_story_make_wake()
	for fan in _wake:
		var copy := fan.duplicate() as Node3D
		_rescue_escort.add_child(copy)
		east_wake.append(copy)
	_story_refuge_positions()
	_receiver.show()
	_motor = _machine_audio(_rescue_boat,Vector3(0,0,-1.5),62.0)
	if not _test_mode:
		_motor.volume_db = -22.0
		_motor.play()
	var chart := _box(_rescue_boat,Vector3(0.25,0.84,-0.30),Vector3(0.37,0.035,0.27),Color("becbc0"))
	_box(chart,Vector3(0.02,0.023,0),Vector3(0.03,0.01,0.23),Color("36889b"))
	_play_cut([
		_shot(4.5,Vector3(-47,1.35,0),Vector3(3.9,2.0,-4.4),"Rescue Commander: Three calls. The school steps, the auto stand and the west stoop."),
		_shot(4.2,EAST_STEP+Vector3.UP,Vector3(4,1.2,1.7),"East crew: Two workers cut off beyond the plaza. We’ll go as soon as the channel opens."),
		_shot(3.8,RESCUE_DOCK+Vector3.UP,Vector3(-1.8,1.4,-3.4),"CHARACTER SWITCH  •  EMERGENCY RESPONSE UNIT")],"rescue_control")

func _story_rescue_sites() -> void:
	_story_refuge_positions()
	for i in range(3):
		var target: Vector3 = RESCUE_POINTS[i]
		target.y = street.chapter_surface_at(target)
		_add_site(target,RESIDENT_NAMES[i]+"  •  assist [E]",Color("f3cb69"))
	for i in range(RESCUE_BLOCKS.size()):
		var p: Vector3 = RESCUE_BLOCKS[i]
		p.y = street.chapter_surface_at(p)
		var barrier := _box(_scene_root,p,Vector3(0.33,0.24,5.8),Color("71523d"))
		for j in range(4):
			var slat := _box(barrier,Vector3(0.23*sin(j),0.12,-2+j*1.2),Vector3(0.72,0.23,0.45),Color("706d57"))
			slat.rotation.y = j*0.4
		_add_site(p,"Blocked channel  •  coordinate crew [E]",Color("f1a05b"),barrier)

# Mean water elevation, longitudinal and lateral slopes, least keel clearance.
# The same surface field drives rendering. Downward casts catch kerbs and raised plots.
func _hull_sample(at: Vector3, yaw: float, ground: bool) -> Vector4:
	var basis := Basis(Vector3.UP,yaw)
	var result := Vector4(0,0,0,INF)
	var space := street.get_world_3d().direct_space_state
	# Terrain only. Layer 2 includes the passengers already aboard.
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.DOWN,1)
	ray.hit_from_inside = true
	for i in [-1,0,1]:
		for j in [-1,0,1]:
			var p: Vector3 = at+basis.z*(1.66*i)+basis.x*(0.81*j)
			var h: float = street.chapter_surface_at(p)
			result.x += h/9.0
			result.y -= h*i/9.96
			result.z += h*j/4.86
			var bed := 0.0
			if ground:
				ray.from = Vector3(p.x,h+.44,p.z)
				ray.to = Vector3(p.x,-.50,p.z)
				var hit := space.intersect_ray(ray)
				bed = hit.position.y if not hit.is_empty() else h
			result.w = minf(result.w,h-bed)
	return result

func _story_boat_limit(p: Vector3, previous: Vector3) -> Vector3:
	# Only the real debris footprint blocks passage. Adjacent streets remain usable.
	for i in RESCUE_BLOCKS.size():
		if _sites.size()!=5 or _sites[i+3].done:
			continue
		var b: Vector3 = RESCUE_BLOCKS[i]
		var reach := Vector2(absf(p.x-b.x),maxf(0,absf(p.z-b.z)-2.9))
		var old := Vector2(absf(previous.x-b.x),maxf(0,absf(previous.z-b.z)-2.9))
		if reach.length()<2.02 and reach.length()<old.length():
			_rescue_speed = 0.0
			return previous
	return p

func _story_assist(index: int) -> void:
	_pending_site = index
	_rescue_speed = 0.0
	var p := _rescue_boat.global_position+Vector3.UP
	if index<3:
		var person: Node3D = _residents[index].node
		for proxy in person.find_children("*","AnimatableBody3D",true,false):
			_rescue_boat.add_collision_exception_with(proxy)
		_boarding_start = person.global_position
		var lines := [
			["Kavya: I thought nobody was coming.","Rescue Commander: You're safe now. We'll get you to the shelter."],
			["Raju: This is happening again. Every time it rains, everything stops.","Rescue Commander: Leave the vehicle for now. Your safety comes first."],
			["Elderly resident: My knee won't take that step on its own.","Rescue Commander: Take my arm. We'll go at your pace."]]
		var gaze := (_boarding_start+p)*0.5+Vector3.UP*0.25
		_play_cut([_shot(4.0,gaze,Vector3(2.8,1.6,-2.4),lines[index][0]),_shot(6.0 if index==2 else 4.0,gaze,Vector3(2.3,1.4,-2.8),lines[index][1])],"assist")
	else:
		var block: Node3D = _sites[index].prop
		_debris_start = block.global_position
		_play_cut([_shot(4.6,_debris_start,Vector3(4.7,3.2,-4.5),"Rescue Commander: Hold position. Trained crew, take the line and secure the debris at the bank.")],"assist")

func _story_seat(index: int) -> Vector3:
	return [Vector3(-0.31,-0.10,0.74),Vector3(0.31,-0.25,0.74),Vector3(0.0,-0.23,-0.17)][index]

func _story_board(t: float, delta: float) -> void:
	if _pending_site<0:
		return
	var f := smoothstep(0.16,0.88,t)
	if _pending_site<3:
		var person: Node3D = _residents[_pending_site].node
		var dest := _rescue_boat.to_global(_story_seat(_pending_site))
		dest.y = lerpf(_rescue_boat.global_position.y+0.38,dest.y,smoothstep(0.9,1.0,f))
		_bridge_between(_gangway,_boarding_start-Vector3.UP*0.04,dest-Vector3.UP*0.10)
		var step := _boarding_start.lerp(dest,f)+Vector3.UP*sin(PI*f)*0.20
		_place_actor(person,step,delta)
		var reach := _rescue_boat.to_local(step)
		var lean := sin(f*PI)
		_rescue_crew.position = Vector3(0,-0.30,-1.06).lerp(Vector3(clampf(reach.x,-0.60,0.60),0.16,0.08),lean)
		_rescue_crew.rotation.z = lean*signf(reach.x)*-0.20
		_pose_actor(_rescue_crew,0,delta,lean<0.3)
		if _rescue_crew.has_meta("story_pose"):
			_rescue_crew.get_meta("story_pose").human.lifting=lean>=.3
		if person.has_meta("story_pose"):
			person.get_meta("story_pose").human.aim=_rescue_crew.global_position+Vector3.UP
		if f>=0.9:
			_pose_actor(person,0.0,delta,true)
	else:
		var debris: Node3D = _sites[_pending_site].prop
		debris.global_position = _debris_start+Vector3(0.65*f,0.06*sin(f*PI),4.7*f)
		debris.rotation.y = f*PI/2
		_bridge_between(_towline,_rescue_boat.to_global(Vector3(0,0.45,1.4)),debris.global_position)

func _story_finish_assist() -> void:
	var index := _pending_site
	if index<0 or _sites[index].done:
		return
	_sites[index].done = true
	_sites[index].marker.hide()
	if index<3:
		var person: Node3D = _residents[index].node
		person.reparent(_rescue_boat,true)
		var rig=person.get_meta("story_pose").human
		var vest:=MeshInstance3D.new()
		vest.mesh=preload("res://kere/jacket.res")
		vest.skin=rig.mesh_node.skin
		vest.custom_aabb=rig.mesh_node.custom_aabb
		vest.material_override=rig.mesh_node.get_surface_override_material(0)
		rig.add_child(vest)
		vest.skeleton=NodePath("..")
		jackets.append(vest)
		order.append(index)
		rig.aim = Vector3.INF
		person.position = _story_seat(index)
		person.rotation = Vector3.ZERO
		_pose_actor(person,0.0,0.016,true)
		_rescue_saved += 1
	else:
		_rescue_cleared += 1
		_sites[index].prop.queue_free()
	_pending_site = -1
	_gangway.hide()
	_towline.hide()
	_play_feedback(false)
	if _rescue_saved==3 and _rescue_cleared==2:
		_clear_sites()
		_rescue_returning = true
		_add_site(RESCUE_DOCK+Vector3.UP*street.chapter_surface_at(RESCUE_DOCK),"Relief shelter  •  moor [E]",Color("72cfa4"))
	_rescue_camera()
	street.player.set_physics_process(false)
	street.player.accept_input = false
	_camera.make_current()

func _story_land() -> void:
	stage = "landing"
	_rescue_speed = 0.0
	_delivery_start.clear()
	for r in _residents:
		var person: Node3D = r.node
		_delivery_start.append(person.global_position)
		person.reparent(_scene_root,true)
	_play_cut([
		_shot(4.0,LANDING,Vector3(-4,3,-6),"Shelter worker: Kavya, over here. Raju, follow her up the ramp."),
		_shot(5.0,LANDING,Vector3(3.0,2.4,-4.6),"Rescue Commander: Give us one more moment. I'm walking our last passenger across.")],"unload")

func _story_disembark(t: float, delta: float) -> void:
	_delivered = 0
	_bridge_between(_gangway,_rescue_boat.to_global(Vector3(0,0.32,1.3)),LANDING+Vector3(0,-0.08,-1.2))
	for i in range(3):
		var f := smoothstep(0.05+i*0.20,0.48+i*0.24,t)
		var dest := LANDING+Vector3(i*0.90-0.6,0.0,0.35)
		var bow := _rescue_boat.to_global(Vector3(0,0.4,1.3))
		var exit := LANDING+Vector3(0,0,-1.2)
		var pos := _delivery_start[i].lerp(bow,smoothstep(0,0.25,f)).lerp(exit,smoothstep(0.25,0.8,f)).lerp(dest,smoothstep(0.8,1,f))
		_place_actor(_residents[i].node,pos,delta)
		if f<0.04:
			_pose_actor(_residents[i].node,0,delta,true)
		if f>=1:
			jackets[order.find(i)].hide()
		if f>=1.0:
			_delivered += 1
	var last: Node3D = _residents[2].node
	_receiver.global_position = (LANDING+Vector3(1.6,0,0.2)).lerp(last.global_position+Vector3(0.48,0,0),smoothstep(0.32,0.55,t))

func _story_recovery_props() -> void:
	_load_start = [_rescue_boat.global_transform,_rescue_escort.global_transform]
	_rescue_boat.collision_mask = 0
	_rescue_escort.show()
	_rescue_crew.reparent(_scene_root,true)
	var mate := boat_mate
	if mate!=null and mate.has_meta("boat_crew"):
		boat_mate = mate
		mate.reparent(_scene_root,true)
		mate.global_position = LANDING+Vector3(2.32,0,-.65)
	_crate_lid = _box(_rescue_crate,Vector3(0,0.46,0),Vector3(1.2,0.095,1.04),Color("c6a776"))
	_hoist = _box(_scene_root,Vector3.ZERO,Vector3(0.04,1,0.04),Color("d1c7a4"))
	_hoist.hide()
	_box(_rescue_truck,Vector3(-1.02,2.02,1.8),Vector3(0.13,2.4,0.16),Color("718084"))
	_box(_rescue_truck,Vector3(-0.3,3.18,1.8),Vector3(1.55,0.12,0.16),Color("718084"))
	_winch_line = _box(_scene_root,Vector3.ZERO,Vector3(0.045,0.045,1),Color("4a5050"))
	_winch_line.hide()
	for i in range(3):
		_bags[i].global_position = Vector3(-40.4+i*0.33,0.64,-2.0)
	_rotor_sound = _machine_audio(_rescue_heli,Vector3.ZERO,26.0)
	_rotor_sound.volume_db = -18
	if not _test_mode:
		_rotor_sound.play()
	for z in [-0.55,1.95]:
		var belt := _box(_rescue_truck,Vector3(0,1.98,z),Vector3(2.12,0.06,0.09),Color("c6a345"))
		for x in [-1.02,1.02]:
			_box(belt,Vector3(x,-0.5,0),Vector3(0.07,1.05,0.09),Color("c6a345"))
		belt.hide()
		_straps.append(belt)
	if is_instance_valid(_motor):
		_motor.stop()
	_story_detail_debris()

func _story_detail_debris() -> void:
	for i in range(RECOVERY_LITTER.size()):
		var debris: Node3D = _rescue_litter[i]
		if i%2==0:
			var log_piece := _box(debris,Vector3(0,0.102,0),Vector3(1.65,0.19,0.24),Color("66513c"))
			log_piece.rotation.y = 0.55
			_box(log_piece,Vector3(0.42,0.09,0.24),Vector3(0.14,0.12,0.51),Color("745f48"))
		else:
			var stool := _box(debris,Vector3(0.32,0.20,0),Vector3(0.6,0.12,0.52),Color("8a674d"))
			stool.rotation.z = -0.4
			for x in [-0.21,0.21]:
				_box(stool,Vector3(x,0.18,0.15),Vector3(0.09,0.40,0.09),Color("634c38"))

func _story_recovery_frame(t: float, delta: float) -> void:
	var drain := smoothstep(0.0,9.0,t)
	# Compress ~60 simulated seconds of municipal pumping into nine seconds.
	while pump_ticks<roundi(drain*600) and village_m3>AREA*0.12:
		_water_step(0,true)
		pump_ticks += 1
	_record_impact(false)
	_apply_depth()
	_apply_light(lerpf(0.53,0.12,drain))
	_rescue_truck.position = Vector3(lerpf(-34.0,-40.5,smoothstep(5,9,t))-32.0*smoothstep(19,25,t),0.0,1.45)
	_rescue_truck.rotation.y = PI/2.0
	for strap in _straps:
		strap.visible = t>=18.5
	for i in range(2):
		var hull: Node3D = _rescue_boat if i==0 else _rescue_escort
		var xform: Transform3D = _load_start[i]
		xform.origin.y = maxf(0.09,street.chapter_surface_at(xform.origin))
		var target := _rescue_truck.to_global(Vector3(0,0.99+i*0.69,0.78))
		var f := smoothstep(8.0+i*5.0,13.0+i*5.0,t)
		hull.global_position = xform.origin.lerp(target,f)+Vector3.UP*(1.15*sin(f*PI))
		hull.global_rotation.y = lerp_angle(xform.basis.get_euler().y,PI/2,f)
		if f>0.0 and f<1.0:
			_bridge_between(_winch_line,_rescue_truck.to_global(Vector3(0.45,3.15,1.8)),hull.global_position+Vector3.UP*0.45)
	if t<=8.0 or t>=18.0:
		_winch_line.hide()
	_place_actor(_rescue_crew,_load_start[0].origin.lerp(LANDING+Vector3(-1.25,0,0.3),smoothstep(0,3,t)),delta)
	_rescue_heli.get_node("ReliefRotor").rotate_y(delta*28.0)
	_rescue_heli.get_node("TailRotor").rotate_x(delta*38.0)
	_rescue_heli.rotation.y = lerp_angle(-PI/2,PI/2,smoothstep(28,34,t))
	var pad := Vector3(-40,0,-2)
	var hover := pad+Vector3.UP*8.0
	_rescue_heli.position = Vector3(-78,28,-6).lerp(hover,smoothstep(20,28,t))+Vector3(-65,23,-8)*smoothstep(34,40,t)
	_rescue_crate.show()
	var load_at := _rescue_heli.position-Vector3.UP*1.9
	if t>=28:
		load_at = (hover-Vector3.UP*1.9).lerp(pad+Vector3.UP*0.48,smoothstep(28,33,t))
	_rescue_crate.position = load_at
	_hoist.visible = t>=20 and t<34
	_hoist.position = (_rescue_heli.position+load_at)*0.5
	_hoist.scale.y = maxf(0.2,_rescue_heli.position.y-load_at.y)
	_crate_lid.rotation.z = -1.18*smoothstep(38,40,t)
	_crate_lid.position.x = -0.55*smoothstep(38,40,t)
	var worker_start := LANDING+Vector3(1.38,0,0.35)
	var supply_side := pad+Vector3(-0.9,0.12,0.45)
	var ramp_top := LANDING+Vector3(1.1,0.0,-1.66)
	if t>=34:
		_bridge_between(_gangway,supply_side-Vector3.UP*0.05,ramp_top-Vector3.UP*0.05)
	var carrying := worker_start.lerp(ramp_top,smoothstep(34.0,35.1,t)).lerp(supply_side,smoothstep(35.1,39.8,t))
	_aid_count = 0
	for i in range(3):
		var send := 40.0+i*6.0
		var f := smoothstep(send,send+3.0,t)
		var person: Node3D = _residents[i].node
		var parcel := _bags[i]
		var from := pad+Vector3(-0.36+i*0.33,0.79,0)
		var to := person.global_position+Vector3(0,0.86,-0.22)
		var bedside := to-Vector3(0.27,0.85,0.35)
		var walk := supply_side.lerp(ramp_top,minf(1.0,f/0.73)).lerp(bedside,smoothstep(0.73,1.0,f))
		var hand := from.lerp(walk+Vector3(0.27,0.88,0.35),smoothstep(0,0.14,f)).lerp(to,smoothstep(0.9,1,f))
		parcel.visible = t>=39.2
		parcel.global_position = hand
		if t>=send and t<=send+3.0:
			carrying = walk
		elif t>send+3.0 and (t<send+6.0 or i==2):
			carrying = bedside if i==2 else bedside.lerp(ramp_top,smoothstep(send+3.0,send+3.8,t)).lerp(supply_side,smoothstep(send+3.8,send+6.0,t))
		if f>=1.0:
			_aid_count += 1
	_place_actor(_receiver,carrying,delta)
	if _receiver.has_meta("story_pose"):
		_receiver.get_meta("story_pose").human.lifting=t>=40 and t<55.2 and fposmod(t-40.,6.)<3.1
	_shutter.scale.y = 1.0
	_shutter.position.y = 1.05
	if t>=55.8:
		_rescue_room.hide()
		street.player.model.show()
		street.player.global_position = RESCUE_HOME.lerp(RESCUE_HOME+Vector3(0,0.20,-2.9),smoothstep(55.8,59.5,t))

func _story_meeting() -> void:
	_story_leave_driver_seat()
	stage = "meeting"
	_story_mood("meeting")
	_story_circle()
	_residents[1].node.global_position = PLAZA+Vector3(-1.65,0,-1.55)
	_meeting_from.clear()
	for i in range(3):
		_bags[i].hide()
		var r: Node3D = _residents[i].node
		_meeting_from.append(r.global_position)
	var seats := [PLAZA+Vector3(-1.2,0,0),PLAZA+Vector3(0,0,-0.75),PLAZA+Vector3(-1.5,0,1)]
	_play_cut([
		_shot(4.5,PLAZA+Vector3(0,1.2,-0.5),Vector3(1.15,0.85,-3.4),"Later that afternoon  •  Raju: Thank you for helping us. But what happens when it rains again?"),
		_shot(3.8,PLAZA,Vector3(9,9,6),"Kere Road  •  Neighbourhood meeting at the assembly plaza."),
		_shot(6.3,seats[1]+Vector3.UP,Vector3(2.7,0.7,2.4),"Raju: Every monsoon, these roads flood. I lose days of work. How long can we continue like this?"),
		_shot(3.6,seats[0]+Vector3.UP,Vector3(2.1,0.5,2.3),"Kavya: Will our school flood again when it rains?"),
		_shot(4.5,seats[2]+Vector3.UP,Vector3(2.3,0.7,1.8),"Elderly resident: We cannot keep depending on someone coming to rescue us."),
		_shot(5.3,PLAZA+Vector3(1,1,0),Vector3(-2.8,0.65,2.8),"Field Officer: We saved people today. But next time, we shouldn't have to rescue them at all."),
		_shot(6.7,PLAZA+Vector3(1,1,1),Vector3(-2.4,0.7,2.9),"Municipal Engineer: Our drainage system cannot manage this amount of rainfall. We need a permanent stormwater storage and treatment system."),
		_shot(3.2,PLAZA+Vector3(1,1,0),Vector3(-2.4,0.70,2.7),"Field Officer: Can we build one before the next storm?"),
		_shot(5.8,PLAZA+Vector3(1,1,1),Vector3(-2.5,0.9,2.8),"Municipal Engineer: We have several possible designs, but our resources are limited. We need to compare them carefully."),
		_shot(4.0,PLAZA+Vector3(0,1,0),Vector3(3.8,1.8,3.1),"Field Officer: Then let's use the data and make the right decision."),
		_shot(6.5,PLAZA+Vector3(1,1,1),Vector3(-2.5,0.9,2.8),"Municipal Engineer: The AI is comparing how each design could perform during another severe storm. We still need to choose a solution that fits our budget and protects the community."),
		_shot(2.3,PLAZA,Vector3(5,4,5),"NEW MISSION — BUILD A SAFER CITY")],"meeting_complete")

func _story_circle() -> void:
	_engineer.show()
	var offsets := [Vector3(-1.2,0,0),Vector3(0,0,-0.75),Vector3(-1.5,0,1)]
	for i in range(3):
		var person: Node3D = _residents[i].node
		person.show()
		person.global_position = PLAZA+offsets[i]
		person.rotation.y = PI/2
		# A load starts with the elder seated in the opening scene. Settle the
		# limbs immediately when cutting to a standing position.
		_pose_actor(person,0,1.0 if _checkpoint_loading else 0.016)
	street.player.global_position = PLAZA+Vector3(1,0,0)
	street.player.model.rotation.y = -PI/2
	street.player._pose.animate(0.,.04,true)
	_engineer.global_position = PLAZA+Vector3(1,0,1)
	_engineer.rotation.y = -PI/2

func _story_commission() -> void:
	# Closed-loop proof pulse, isolated from the paired rainfall ledgers.
	_commissioned = false
	var proof := Grid.new()
	proof.fraction = grid.fraction.duplicate()
	proof.reset(12.0,true)
	proof.pipe = grid.pipe.duplicate()
	proof.inlet = grid.inlet.duplicate()
	test_pulse = proof.step(0,true,plan_flow,plan_capacity-basin_m3)
	proof_out = 0.0
	var proof_storage := test_pulse
	for tick in 10:
		var dose := minf(1.8,proof_storage) if built_stages[4] else 0.0
		proof_storage -= dose
		proof_out += dose
	var valid := built_stages.count(true)==5 and proof_storage<0.0001 and absf(proof_out+proof.percolated+proof.remaining()-12.0)<0.001 and connected==5 and treatment_ready and repairs==3 and grid.serviced.count(true)==3 and _plant_status.size()>=3 and is_instance_valid(_outlet_flow) and is_instance_valid(_basin) and _shelter.gates.size()==3 and _site_gate_leaves.size()==2 and _rear_site_gate_leaves.size()==2
	if not valid or test_pulse<9.0 or proof.rates.min()<=0 or proof.peak_error>0.001:
		_set_notice("Commissioning held • inspect the inlets, filter, outlet and perimeter. F9 reload.")
		return
	commissioning_pending = false
	print("COMMISSION PULSE ",test_pulse," rates ",proof.rates)
	_story_mood("work")
	var rail := Vector3(32,0.09,89.8)
	_play_cut([
		_shot(4.5,DRAINS[0],Vector3(1.2,1.5,1.8),"Engineer: Rain → street → drain. If this grate blocks, even an empty lake cannot help."),
		_shot(3.2,Vector3(72,0.5,20),Vector3(-3.5,4,2),"Proof run • %.1f m³ from three chambers. Follow the inlet to the screen." % test_pulse),
		_shot(3.2,Vector3(85,1.35,42),Vector3(-4.5,2.6,-2),"Grit settles before the media filter. This water is not potable."),
		_shot(3.0,Vector3(-4.45,0.28,75),Vector3(2.2,1.9,-3),"Outlet test • Metered release restores storage for the next storm."),
		_shot(4.5,rail+Vector3.UP,Vector3(-4,2.2,4.5),"Municipal Engineer: The park walk is open. The treatment yard stays behind the service gate."),
		_shot(4.0,rail+Vector3(-1,1,0),Vector3(2.3,0.6,2.5),"Kavya: Does this mean our school will be safe now?"),
		_shot(4.5,rail+Vector3(1,1,0),Vector3(-2.7,0.7,2.8),"Field Officer: We have done everything we can. But the real test is still coming."),
		_shot(3.0,Vector3(40,7,50),Vector3(-9,5,18),"THE NEXT RAIN IS COMING")],"commission")

func _story_storm_shots(number: int) -> Array:
	_raju_auto.position = AUTO_STAND
	var shots := [
		_shot(4.0,Vector3(21,1,1.5),Vector3(-7,4,6),"Wind lifts the edge of the market awning." if number==1 else ("Same storm • %s • model forecast %.1f cm peak average"%[PLANS[plan_index].name,100*_selected_ai_prediction] if _selected_ai_prediction>=0 else "The rain returns. Raju waits for the road reading.")),
		_shot(4.0,Vector3(83,0.9,-26),Vector3(5.5,2.2,1.8),"Kere Public School  •  Watch the bottom step as the gutter fills."),
		_shot(3.8,DRAINS[0],Vector3(1.0,1.7,-1.7),"Water backs up under the grate." if number==1 else "Road runoff → inlet → collector. Watch the market grate. Press N if it clogs.")]
	if number==2:
		shots.append(_shot(4.1,Vector3(85,1.42,29),Vector3(-4.6,2.4,-2.5),"The screen catches debris. Heavy sediment settles before filtration."))
		shots.append(_shot(4.0,Vector3(54,-1.8,60),Vector3(5,5.3,-6),"Storage fills at the actual inlet rate. Excess water stays in the village."))
	_story_mood("storm")
	return shots

func _story_record_routes() -> void:
	for i in range(3):
		var depth: float = street.water_depth_at(ROUTE_SAMPLES[i])
		if storm_no==2:
			_worst_route[i] = maxf(float(_worst_route[i]),depth)
		if depth>=float(_safe_thresholds[i]):
			if storm_no==1:
				_first_exposure[i] = true
			else:
				_second_exposure[i] = true

func _story_outcome() -> String:
	if not saved_outcome.is_empty():
		return saved_outcome
	var improved := 1.0-second_peak/maxf(first_peak,0.001)
	_account()
	var failed: bool = current_roads>0 or current_homes>0 or current_peak>=0.15 or basin_m3>=plan_capacity*0.95 or treated_m3<=0 or worst_balance>0.05 or street.ward.budget<0 or grid.available()<plan_flow*0.5 or _unsafe_count()>0
	if failed or improved<0.40 or _second_homes>_home_samples.size()/2 or _second_roads>_road_samples.size()/2:
		return "Lessons for the Future"
	if improved>=0.80 and _second_local_peak<0.30 and spillway_m3<runoff_m3*0.10 and critical==0 and _second_homes==0 and _second_roads==0 and street.ward.budget>=0 and _safety_score()>=80:
		return "A Resilient City"
	return "Progress, But Not Enough"

# One exposure per event, from exactly the same camera. No continuous second render.
var storm_views: Array[Texture2D] = [null,null]
var replay: TextureRect
var first_plate := PackedByteArray()
var recession_film := false

func _road_plate(slot: int) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var view := SubViewport.new()
	view.size = Vector2i(1280,720)
	view.world_3d = street.get_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 59
	camera.position = Vector3(-49,4.8,-2.6)
	camera.look_at(Vector3(-31,.96,1.5))
	camera.make_current()
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view):
		return
	var frame := view.get_texture().get_image()
	view.queue_free()
	if frame==null or frame.is_empty():
		return
	storm_views[slot] = ImageTexture.create_from_image(frame)
	if slot==0:
		first_plate = frame.save_jpg_to_buffer(.91)
	print("STORM_PLATE ",slot," ",frame.get_size())

func _recession_story() -> void:
	recession_film = true
	_story_leave_driver_seat()
	_play_cut([
		_shot(4.6,Vector3(21,1,1.5),Vector3(-7,4,6),"The rain is easing. The lowest doorways still need a watch."),
		_shot(3.9,DRAINS[0],Vector3(1.2,1.55,1.9),"Road runoff → inlet → collector. A blocked grate can cut off the lake."),
		_shot(3.5,Vector3(72,.45,20),Vector3(-3.2,3.1,-5),"The connected branches feed one treatment line."),
		_shot(4.1,Vector3(85,1.35,42),Vector3(-4.5,2.6,-2),"Screen → settling tank → media filter. Captured sediment stays out of storage."),
		_shot(4.4,Vector3(32,0,60),Vector3(18,17,-24),"Stored runoff takes pressure off the streets while the outlet meters the release."),
		_shot(3.8,Vector3(-4.45,.25,75),Vector3(3,2,-4),"The outlet makes room for the next rain. The basin can still overflow.")],"recession")

func _recession_caption(i: int) -> String:
	match i:
		0: return "KERE ROAD    /    %.0f cm at the deepest sampled road point"%[100*current_peak]
		1: return "MARKET    /    %.1f m³/s entering   •   %s"%[grid.rates[0],"rake cycle complete" if grid.maintenance else ("crew dispatched" if service_at>=0 else "no rake dispatched")]
		2: return "COLLECTOR    /    %.1f m³/s to treatment"%_treatment_rate
		3: return "TREATMENT    /    %.0f m³ processed   •   %.0f kg captured"%[treated_m3,captured_kg]
		4: return "DETENTION    /    %.0f of %.0f m³   •   %.0f%% full"%[basin_m3,plan_capacity,100*basin_m3/maxf(plan_capacity,1)]
	return "OUTLET    /    %.1f m³/s controlled   •   %.0f m³ spilled so far"%[discharge_rate,spillway_m3]

func _story_ending() -> void:
	_story_leave_driver_seat()
	_map.hide()
	_nav.close_map()
	var outcome := _story_outcome()
	saved_outcome = outcome
	_story_mood("relief" if outcome=="A Resilient City" else "recovery")
	_shutter.scale.y = 0.07 if outcome=="A Resilient City" else 1.0
	_shutter.position.y = 1.70 if outcome=="A Resilient City" else 1.05
	var success := outcome=="A Resilient City"
	var girl_line := "Kavya: Last time it rained, we needed rescue boats. Today, I can finally go back to school."
	var field_line := "Field Officer: That's what we were building. Not just a lake, but a safer future."
	var question := "Kavya: Will it always be safe now?"
	var answer := "Field Officer: We still have to look after our city. But now we're better prepared."
	if outcome=="Progress, But Not Enough":
		girl_line = "Kavya: The water went down sooner. Why did we still have to wait?"
		field_line = "Field Officer: Some streets flooded faster than the drains could carry the water away."
		question = "Kavya: Can we start with the road my friends take?"
		answer = "Field Officer: Yes. We'll check those inlets and test more storage before the next rain."
	elif outcome=="Lessons for the Future":
		girl_line = "Kavya: I kept my books packed. I didn't know if we'd be back today."
		field_line = "Field Officer: We still had roads over the warning level. We have more work to do." if _second_roads>0 else "Field Officer: We need to check every route before we give the all-clear."
		question = "Kavya: Will you come back and check with us?"
		answer = "Field Officer: I will. We'll take the readings to the meeting and try another design."
	if _judge_demo and success:
		girl_line = "Kavya: The school route stayed below its warning level this time."
	var paired := storm_views[0]!=null and storm_views[1]!=null
	var compare := "Kere Road" if paired else "Recorded storm readings"
	var school := Vector3(83,1,-26)
	_play_cut([
		_shot(4.0,school,Vector3(5.5,2.2,1.8),"Kere Public School  •  "+outcome),
		_shot(4.2,Vector3(23,1,3.5),Vector3(1.2,1.3,-3.8),"Raju reopens his route." if success or not _second_exposure[1] else "Raju keeps his auto parked. His road crossed the warning level."),
		_shot(3.7,REFUGES[2],Vector3(2.5,1,-3),"The elder takes his usual seat." if success or not _second_exposure[2] else "At the west stoop, the elder waits for the all-clear."),
		_shot(6.7,school,Vector3(3,1.1,2.8),girl_line),
		_shot(5.7,school,Vector3(3,1.4,3.4),field_line),
		_shot(3.9,school,Vector3(3,1.1,2.8),question),
		_shot(6.1,school,Vector3(3,1.4,3.4),answer),
		_shot(4.2,Vector3(-31,.96,1.5),Vector3(-18,3.84,-4.1),"%s  •  First storm   /   %.1f cm peak average   /   %d road points closed"%( [compare,first_peak*100,_first_roads] )),
		_shot(4.2,Vector3(-31,.96,1.5),Vector3(-18,3.84,-4.1),"%s  •  Second storm   /   %.1f cm peak average   /   %d road points closed"%[compare,second_peak*100,_second_roads]),
		_shot(10.8,school,Vector3(3,1,3),"NAMMA NAGAR     /     THE CITY NEEDS YOU\nCHAPTER ONE  •  BEFORE THE NEXT RAIN"),
		_shot(5.6,Vector3(27,2,17),Vector3(63,90,98),"You cannot stop the rain. But you can change what happens next.",Vector3(0,4,5)),
		_shot(1.8,Vector3(27,2,17),Vector3(63,94,103),"",Vector3.ZERO)],"finish")

func _story_ending_frame(seconds: float, delta: float) -> void:
	var reopen := _story_outcome()=="A Resilient City"
	if reopen and current_peak<.05:
		if not road_reopened:
			road_reopened = true
			_return_cabs()
		_stall_buyer.show()
		_school_friend.show()
		var rise := smoothstep(.15,3.4,seconds)
		_shutter.scale.y = 1.-.93*rise
		_shutter.position.y = 1.05+.65*rise
		_place_actor(_stall_buyer,Vector3(-17.5,.25,-7.8).lerp(Vector3(-17,.25,-4.8),rise),delta)
		_place_actor(_school_friend,Vector3(80.55,.25,-29).lerp(Vector3(81.4,.25,-27.6),rise),delta)
	var k := smoothstep(0.2,4.0,seconds)
	var girl: Node3D = _residents[0].node
	var boy: Node3D = _residents[1].node
	var elder: Node3D = _residents[2].node
	_place_actor(girl,REFUGES[0] if (_second_exposure[0] and not reopen) else Vector3(82.8,0.25,-21).lerp(Vector3(82.8,0.25,-26),k),delta)
	street.player.global_position = Vector3(83.45,0.25,-24.95)
	street.player.pivot.rotation = Vector3(-0.19,0.0,0.0)
	street.player.model.rotation.y = -PI/2
	street.player._pose.animate(0.,.04,true)
	if reopen or not _second_exposure[1]:
		_raju_auto.position = AUTO_STAND.lerp(Vector3(31,0.04,3.4),smoothstep(4.3,9.0,seconds))
		boy.global_position = _raju_auto.to_global(Vector3(0,0.07,0.45))
		boy.rotation.y = PI/2
		_pose_actor(boy,0.0,delta,true)
	else:
		boy.position = REFUGES[1]
	elder.position = REFUGES[2] if (_second_exposure[2] and not reopen) else _seat.position-Vector3.UP*0.59
	elder.rotation.y = PI
	_pose_actor(elder,0.0,delta,not (_second_exposure[2] and not reopen))

func _story_frame(next: String, elapsed: float, duration: float, delta: float) -> void:
	var t := clampf(elapsed/maxf(duration,0.01),0,1)
	match next:
		"cleanup":
			_story_morning(elapsed,delta)
			if is_instance_valid(_story_sun):
				_story_sun.light_color = Color("ffd8a7").lerp(_sun_original,smoothstep(0,22,elapsed))
		"rescue_shelter":
			_rescue_animate_flight()
			for i in range(3):
				var r: Node3D = _residents[i].node
				var approach: Vector3 = REFUGES[i]-Vector3(2.92,1.5,0)
				var f := smoothstep(0.0,0.22,t)
				var p: Vector3 = _story_runner_starts[i].lerp(approach,minf(1.0,f*1.7)) if f<0.59 else approach.lerp(REFUGES[i],clampf((f-0.59)/0.41,0,1))
				if _story_runner_starts[i].distance_to(REFUGES[i])<0.5:
					p = REFUGES[i]
				_place_actor(r,p,delta)
		"assist": _story_board(t,delta)
		"unload": _story_disembark(t,delta)
		"rescue_cleanup": _story_recovery_frame(elapsed,delta)
		"meeting_complete":
			if elapsed<4.5 and _meeting_from.size()==3:
				var dest := PLAZA+Vector3(0,0,-0.75)
				_place_actor(_residents[1].node,_meeting_from[1].lerp(dest,smoothstep(0,3.6,elapsed)),delta)
			else:
				_story_circle()
		"construction":
			if is_instance_valid(_dozer):
				_dozer.position.z = lerpf(6.5,12.0,smoothstep(0.0,6.8,elapsed))
				for i in range(_workmates.size()):
					_workmates[i].position = Vector3(70.0+i*0.8,0.20,12.5+i*1.4)
		"commission":
			for channel in _flow_meshes:
				var arrival := clampf((channel.position.z-10.0)/6.7,0.0,8.0)
				channel.visible = elapsed>arrival and elapsed<arrival+7.0
			for i in _plant_status.size():
				_plant_status[i].text = "TEST FLOW" if elapsed>3+i*2 and elapsed<10+i*2 else "TEST • READY"
			_outlet_flow.visible = elapsed>10 and elapsed<14
			street.player.global_position = Vector3(33,0.15,89.8)
			street.player.model.rotation.y=-PI*.5
			street.player._pose.animate(0,delta,true)
			_engineer.rotation.y=-2.22
			for visitor in _residents:
				visitor.node.rotation.y=1.4
				_pose_actor(visitor.node,0.,delta)
			_engineer.position = Vector3(32,0.15,90.7)
			for i in range(3):
				_residents[i].node.position = Vector3(31-i,0.15,89.8)
		"finish": _story_ending_frame(elapsed,delta)

func _story_transition(next: String) -> bool:
	match next:
		"storm":
			if stage!="first_storm" or _judge_demo:
				return false
			_disaster_shown = true
			_rescue_start_flight()
		"weather_warning": _start_chapter_storm(1)
		"phone_complete": _rescue_call()
		"assist": _story_finish_assist()
		"unload":
			if _delivered==3:
				_gangway.hide()
				_rescue_begin_recovery()
		"meeting_complete":
			_open_plan()
			_story_save("planning")
		"commission":
			_commissioned = true
			var rumble := AudioStreamPlayer.new()
			rumble.stream = preload("res://assets/audio/thunder_1.wav")
			rumble.volume_db = -19.0
			add_child(rumble)
			rumble.finished.connect(rumble.queue_free)
			if not _test_mode:
				rumble.play()
			_start_chapter_storm(2)
		"demo_baseline":
			_open_plan()
		_:
			return false
	return true

func _neighbours(dt: float) -> void:
	if not is_instance_valid(street.evacuation):
		return
	street.evacuation.set_physics_process(false)
	for c in street.evacuation.citizens:
		var actor: Node3D = c.npc.node
		if actor.has_meta("story_controlled") or not actor.visible:
			continue
		c.marker.hide()
		var p := actor.global_position
		var best := INF
		var target := p
		for x in [-5.65,5.6,19.625]:
			var door := Vector3(x,0.25,-7.8)
			var corner := Vector3(x,0.25,p.z)
			if absf(p.x-x)<0.12:
				corner = door
			if not street.evacuation._water_path_clear(p,corner,0.15) or not street.evacuation._water_path_clear(corner,door,0.15):
				continue
			if door.distance_to(p)<best:
				best = door.distance_to(p)
				target = corner
		actor.global_position = p.move_toward(target,dt*2.7)
		if actor.global_position!=p:
			actor.rotation.y = atan2(target.x-p.x,target.z-p.z)
		street.evacuation._civilian_animate(c.npc,p,dt)
		if best<0.14:
			actor.hide()
			shelters["Kere pedestrian"] = "north entrance"
			c.state = "safe"
		elif best==INF:
			roster["Kere pedestrian"] = "awaiting"
	if _phase_elapsed<11 and storm_no==1:
		_place_actor(_engineer,_engineer.global_position.move_toward(Vector3(81,0.25,-26),dt*2.9),dt)
		if _engineer.global_position.distance_to(Vector3(81,0.25,-26))<0.1:
			_engineer.hide()
			shelters["Engineer"] = "school"

func _story_weather_people(delta: float) -> void:
	var force := _rain_curve(_phase_elapsed)
	if storm_no==1 and not _disaster_shown and not _judge_demo:
		_early_exit()
	var rain_mat := street.rain.process_material as ParticleProcessMaterial
	if rain_mat!=null:
		rain_mat.direction = Vector3(0.12+0.28*force,-1,0.045+0.08*force)
	if _phase_elapsed<=delta*1.5 and storm_no==2:
		_stall_buyer.position = Vector3(-17,0.25,-4.8)
		for npc in street.npcs:
			if not npc.node.has_meta("story_controlled"):
				npc.node.show()
		_story_morning(22.0,delta)
		_school_friend.show()
		_stall_buyer.show()
	if _phase_elapsed<=12.0:
		var friend_time := smoothstep(0.2,7.4,_phase_elapsed)
		_place_actor(_school_friend,Vector3(82.12,0.25,-24.5).lerp(Vector3(80.45,0.25,-29),friend_time),delta)
		_school_friend.visible = friend_time<1.0
		if not _school_friend.visible:
			shelters["School friend"] = "school"
		var shopper_time := smoothstep(2,9,_phase_elapsed)
		_place_actor(_stall_buyer,Vector3(-17,0.25,-4.8).lerp(Vector3(-16,0.25,-7.95),shopper_time),delta)
		_stall_buyer.visible = shopper_time<1.0
		if not _stall_buyer.visible:
			shelters["Market customer"] = "shop"
		_shutter.scale.y = lerpf(0.07,1.0,shopper_time)
		_shutter.position.y = lerpf(1.70,1.05,shopper_time)
	if (storm_no==1 and not _disaster_shown) or storm_no==2:
		for i in range(3):
			if street.water_depth_at(ROUTE_SAMPLES[i])<float(_safe_thresholds[i])*0.35 and _phase_elapsed<4.0:
				continue
			var who: Node3D = _residents[i].node
			var landing: Vector3 = REFUGES[i]
			if i==2 and who.position.y<0.24:
				who.position.y = 0.25
			var toe := landing-Vector3(2.92,1.49,0)
			if who.global_position.distance_to(toe)<0.35:
				who.set_meta("climbing",true)
			var goal := landing if who.has_meta("climbing") else toe
			_place_actor(who,who.global_position.move_toward(goal,(1.0 if i==2 else 1.9)*delta),delta)

var _slot_prefix := "user://chapter1_story_"
var _save_test := false
var _qa_slot := ""
var _project_funding := 0.0
var _demo_job_clock := 0.0
var _report_summary := ""
var _report_details := ""
var _report_page := 0

func _story_configure_slots() -> void:
	if not _test_mode:
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--story-save-token="):
			var token := arg.get_slice("=",1)
			if token.length()==32 and token.is_valid_hex_number(false):
				_slot_prefix = "user://qa_chapter1_"+token+"_"
				_save_test = true
		if arg.begins_with("--story-resume="):
			_qa_slot = arg.get_slice("=",1)
	if _save_test and _qa_slot in ["house","recovery","planning","excavate","commission"]:
		var stored := _story_read_slot(_qa_slot)
		if stored.is_empty():
			push_error("STORY_CHECKPOINT missing "+_qa_slot)
			get_tree().quit(40)
			return
		get_tree().set_meta("namma_story_load",stored)

func _story_save(slot: String) -> void:
	if (_test_mode and not _save_test) or _judge_demo or _checkpoint_loading:
		return
	var data := {"version":1,"slot":slot,"collected":collected,"repairs":repairs,"excavated":excavated,
		"ward_actions":street.ward.actions.duplicate(true),"budget":street.ward.budget,"spent":street.ward.spent_today,
		"first_peak":first_peak,"first_local":_first_local_peak,"first_roads":_first_roads,"first_homes":_first_homes,
		"first_exposure":_first_exposure.duplicate(),"first_peak_volume":_first_peak_village,
		"rain_end":first_snapshot,"handoff":rescue_ledger,"risk_ids":exposed,"low":low_safety,"hydro":[grid.volumes.duplicate(),grid.percolated,grid.bypass,first_legacy],"runoff":runoff_m3,"village":village_m3,"outflow":discharge_m3,"saved":_rescue_saved,"delivered":_delivered,
		"cleared":_rescue_cleared,"cleaned":_rescue_cleaned,"aid":_aid_count,"plan":plan_index,"manual":_manual_plan,
		"choice_ml":_chosen_recommendation,"device_advice":_selected_ai_recommendation,"prediction":_selected_ai_prediction,
		"model":_planner_result.duplicate(true),"build":build_spent,"funding":_project_funding,
		"contacts":[_citizen_contacts,_vehicle_contacts,_object_contacts,_stall_events],"time":_chapter_time,
		"officer":street.player.global_transform,"yaw":street.player.model.rotation.y,"pivot":street.player.pivot.rotation}
	data.first_plate = first_plate
	data.east_log = east_log.duplicate(true)
	data.plaza_max = plaza_max
	data.handoff_people = handoff_people.duplicate()
	data.evacuations = shelters.duplicate()
	# Two alternating files keep the last intact snapshot across an interrupted write.
	var oldest := 0
	var history := _story_read_slot(slot)
	if not history.is_empty():
		oldest = 1-int(history.get("copy",1))
	data.copy = oldest
	data.serial = int(history.get("serial",0))+1
	data.written = Time.get_unix_time_from_system()
	var file := FileAccess.open(_slot_prefix+slot+str(oldest)+".save",FileAccess.WRITE)
	if file!=null:
		file.store_var(data)
		file.close()

func _story_read_slot(slot: String) -> Dictionary:
	var best := {}
	for copy in range(2):
		var path := _slot_prefix+slot+str(copy)+".save"
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path,FileAccess.READ)
		if file==null:
			continue
		var value: Variant = file.get_var(false)
		file.close()
		if not value is Dictionary or value.get("version",0)!=1 or value.get("slot","")!=slot:
			continue
		if not value.has_all(["serial","copy","written","officer","yaw","pivot","contacts","first_exposure","ward_actions","model"]):
			continue
		if not value.officer is Transform3D or not value.pivot is Vector3 or not value.model is Dictionary:
			continue
		if not value.contacts is Array or value.contacts.size()!=4 or not value.first_exposure is Array or value.first_exposure.size()!=3 or not value.ward_actions is Array:
			continue
		var complete := true
		for field in ["serial","written","yaw","collected","repairs","excavated","budget","spent","first_peak","first_local","first_roads","first_homes","first_peak_volume","runoff","village","outflow","saved","delivered","cleared","cleaned","aid","plan","manual","choice_ml","device_advice","prediction","build","funding","time"]:
			if typeof(value.get(field)) not in [TYPE_INT,TYPE_FLOAT]:
				complete = false
				break
		if complete and value.copy==copy and value.serial>best.get("serial",0) and value.plan>=0 and value.plan<PLANS.size():
			best = value
	return best

func _story_request_load(planning_only: bool) -> void:
	var found := {}
	for slot in (["planning"] if planning_only else ["house","recovery","planning","excavate","commission"]):
		var recent := _story_read_slot(slot)
		if not recent.is_empty() and float(recent.written)>float(found.get("written",0)):
			found = recent
	if found.is_empty():
		_set_notice("No saved chapter checkpoint yet.")
		return
	get_tree().set_meta("namma_story_load",found)
	get_tree().reload_current_scene.call_deferred()

func _story_restore() -> void:
	if not get_tree().has_meta("namma_story_load"):
		return
	var data: Dictionary = get_tree().get_meta("namma_story_load")
	get_tree().remove_meta("namma_story_load")
	_checkpoint_loading = true
	if not _cut.is_empty():
		_end_cut()
	for site in _sites:
		if is_instance_valid(site.prop):
			site.prop.queue_free()
	_clear_sites()
	collected = data.collected
	repairs = data.repairs
	first_peak = data.first_peak
	_first_peak_village = data.first_peak_volume
	_first_exposure.assign(data.first_exposure)
	_first_roads = data.first_roads
	_first_homes = data.first_homes
	_first_local_peak = data.first_local
	runoff_m3 = data.runoff
	village_m3 = data.village
	discharge_m3 = data.outflow
	rescue_ledger = data.get("handoff",{})
	exposed = data.get("risk_ids",{})
	low_safety = data.get("low",100)
	grid.reset(village_m3,repairs==3)
	first_legacy = not data.has("hydro")
	if not first_legacy:
		grid.volumes = data.hydro[0].duplicate()
		grid.percolated = data.hydro[1]
		grid.bypass = data.hydro[2]
		first_legacy = data.hydro[3]
	else:
		grid.bypass = discharge_m3
	grid.refresh()
	if data.get("first_plate") is PackedByteArray and not data.first_plate.is_empty() and DisplayServer.get_name()!="headless":
		var plate := Image.new()
		if plate.load_jpg_from_buffer(data.first_plate)==OK:
			first_plate = data.first_plate
			storm_views[0] = ImageTexture.create_from_image(plate)
	east_log = data.get("east_log",[]).duplicate(true)
	plaza_max = data.get("plaza_max",0.0)
	handoff_people = data.get("handoff_people",{}).duplicate()
	_rescue_saved = data.saved
	_rescue_cleared = data.cleared
	_rescue_cleaned = data.cleaned
	_delivered = data.delivered
	_aid_count = data.aid
	_citizen_contacts = data.contacts[0]
	_vehicle_contacts = data.contacts[1]
	_object_contacts = data.contacts[2]
	_stall_events = data.contacts[3]
	street.ward.actions.assign(data.ward_actions)
	street.ward.budget = data.budget
	street.ward.spent_today = data.spent
	_project_funding = data.funding
	_chapter_time = data.time
	street.player.global_transform = data.officer
	street.player.model.rotation.y = data.yaw
	street.player.pivot.rotation = data.pivot
	street.player.accept_input = true
	street.player.set_physics_process(true)
	_weather_warned = true
	storm_no = 1
	phase = "report"
	_apply_depth()
	street.ai.request_risk(street.ward)
	first_snapshot = data.get("rain_end",{})
	if data.slot in ["house","recovery"]:
		_show_first_blockage(true)
		_school_friend.hide()
		_stall_buyer.hide()
		_engineer.hide()
		shelters = {"School friend":"school","Market customer":"shop","Engineer":"school","Kere pedestrian":"north entrance"}
	if data.slot=="house":
		for npc in street.npcs:
			if not npc.node.has_meta("story_controlled"):
				npc.node.hide()
		_traffic_people()
		for id in walkers:
			walkers[id].out = true
			walkers[id].arrived = true
			walkers[id].seat.hide()
			shelters[id] = data.get("evacuations",{}).get(id,"frontage")
		for i in 2:
			_workmates[i].position = EAST_STEP+Vector3(0,0,i-.5)
			_east_set(i,"awaiting")
		_story_mood("inside")
		_story_refuge_positions()
		street.evacuation.set_physics_process(false)
		stage = "rescue_house"
		_rescue_enter_room()
	elif data.slot=="recovery":
		_story_mood("recovery")
		for i in _workmates.size():
			_workmates[i].global_position = _worker_landing(i)
			_pose_actor(_workmates[i],0.0,1.0)
		for i in range(3):
			_residents[i].node.global_position = LANDING+Vector3(i*0.9-0.6,0,0.35)
			_pose_actor(_residents[i].node,0.0,1.0)
		_story_aftermath()
		_story_detail_debris()
		_rescue_cleanup_start()
	else:
		_story_circle()
		if data.slot=="planning":
			_story_mood("meeting")
			_open_plan()
		else:
			_story_mood("work")
			plan_index = data.plan
			_manual_plan = data.manual
			_chosen_recommendation = data.choice_ml
			_selected_ai_recommendation = data.device_advice
			_selected_ai_prediction = data.prediction
			_planner_result = data.model
			build_spent = data.build
			plan_depth = PLANS[plan_index].depth
			plan_flow = PLANS[plan_index].flow
			plan_capacity = BASIN_AREA*plan_depth
			_basin_floor.position.y = -plan_depth-0.15
			_start_construction()
			if data.slot=="commission":
				_end_cut()
				_story_completed_site()
				_story_commission()
	_checkpoint_loading = false
	print("STORY_CHECKPOINT_LOADED ",data.slot)
	if _save_test and not _qa_slot.is_empty():
		var expected := {"house":"rescue_house","recovery":"post_cleanup","planning":"planning","excavate":"excavate","commission":"connect"}
		var passed: bool = stage==expected[_qa_slot] and absf(street.ward.budget-float(data.budget))<0.001 and _delivered==int(data.delivered) and _first_exposure==data.first_exposure
		if _qa_slot=="commission":
			passed = passed and excavated==3 and connected==5 and treatment_ready and _shelter.gates.size()==3
		if _qa_slot=="recovery":
			passed = passed and _sites.size()==4 and street.player.accept_input
		if _qa_slot=="house":
			passed = passed and street.player.global_position.distance_to(RESCUE_ROOM)<3 and street.player.accept_input
		if passed:
			print("STORY_FRESH_LOAD PASS ",_qa_slot)
		else:
			push_error("STORY_FRESH_LOAD failed at "+_qa_slot)
		set_process(false)
		set_physics_process(false)
		street.finish_chapter_test(0 if passed else 41)

func _story_completed_site() -> void:
	# Reconstruct only from a completed construction save or the labelled demo.
	for cover in _covers:
		if is_instance_valid(cover):
			cover.queue_free()
	excavated = DIGS.size()
	_clear_sites()
	_make_inlet()
	_build_screen()
	_build_settler()
	_build_filter()
	_make_outlet()
	connected = LINKS.size()
	treatment_ready = true
	stage = "connect"
	_build_park()

func _story_aftermath() -> void:
	_rescue_mud = Node3D.new()
	_scene_root.add_child(_rescue_mud)
	for i in range(RECOVERY_LITTER.size()):
		var group := Node3D.new()
		_rescue_mud.add_child(group)
		group.position = RECOVERY_LITTER[i]
		for j in range(3):
			_box(group,Vector3(j-1,.002,(j-1)*0.32),Vector3(1.8,0.02,0.85),Color("584739"))
		_rescue_litter.append(street._part("trash_pile",RECOVERY_LITTER[i]))

func _story_simulated_demo(delta: float) -> void:
	if not _judge_demo or not _cut.is_empty():
		return
	if stage=="excavate":
		_demo_job_clock += delta
		if _demo_job_clock>2.0:
			_demo_job_clock = 0
			_story_completed_site()
			_story_commission()

func _story_report(report: Dictionary) -> void:
	var source := "OpenVINO "+str(_planner_result.get("device","device unreported")) if _planner_result.get("status","")=="openvino" else "Deterministic simulation fallback"
	var latency: Variant = _planner_result.get("latency_ms",null)
	var model_line := source+("  •  %.3f ms per 9-design/scenario batch"%float(latency) if latency!=null and _planner_result.get("status","")=="openvino" else "")
	# Keep the full simulation and model fields in the exported report.
	report.merge({"ending":_story_outcome(),"runoff_curve":"510 m³/sim-s peak, identical 42-second design storms","residents_embarked":_rescue_saved,"residents_delivered":_delivered,"routes_cleared":_rescue_cleared,"relief_parcels_received":_aid_count,"resident_route_exposure_first":_first_exposure.duplicate(),"resident_route_exposure_second":_second_exposure.duplicate(),"resident_order":RESIDENT_NAMES,"route_warning_depth_m":_safe_thresholds,"second_route_peak_m":_worst_route,"community_funding_lakh":_project_funding,"judge_guided_construction":_judge_demo,"demo_reconstructed_baseline":false},true)
	var advice := str(PLANS[_chosen_recommendation].name) if _chosen_recommendation>=0 else ("no affordable match" if _planner_result.get("status","")=="openvino" else "unavailable")
	var utilization := 100.0*stored_peak/maxf(.001,plan_capacity)
	var assisted := _delivered+int(report.east_received)
	var note := "Keep the inlets clear. A larger storm could still close roads."
	if _story_outcome()=="Progress, But Not Enough":
		note = "Check vulnerable streets and compare a larger storage plan."
	elif _story_outcome()=="Lessons for the Future":
		note = "Review intake limits and overflow. Try another plan with Y."
	var handoff := "Primary rescue   %d   •   Older save has no secondary log"%_delivered
	if not handoff_people.is_empty():
		handoff = "Rescued   %d + %d   •   Safe independently   %d   •   Roll call   %d/%d"%[_delivered,report.east_received,report.safe_independent,assisted+int(report.safe_independent),roster.size()]
	if _judge_demo:
		handoff = "Guided comparison   •   First response omitted"
	report.merge({"shelter_deliveries_total":assisted,"basin_peak_percent":utilization,"residual_average_m":village_m3/AREA,"residual_sample_max_m":current_peak,"nominal_advice":advice,"comparison_images":storm_views[0]!=null and storm_views[1]!=null})
	_report_summary = "KERE VILLAGE     /     IMPACT     •     1 of 2\n\n%s\n\nPEAK AVERAGE FLOOD DEPTH      •      %.1f%% lower\n\n\n\n\n"%[_story_outcome().to_upper(),report.reduction_percent]
	_report_summary += "%s\n%d of %d road samples closed at peak, down from %d\nHome approaches at risk   %d → %d    •    Safety   %d/100\n\n"%[handoff,_second_roads,_road_samples.size(),_first_roads,_first_homes,_second_homes,_safety_score()]
	_report_summary += "Built   %s     /     Model advice   %s\nCost ₹%.1fL   •   Balance ₹%.1fL   •   %d connections\n\n%s"%[PLANS[plan_index].name,advice,build_spent,street.ward.budget,connected,note]
	_report_details = "KERE VILLAGE     /     EVIDENCE     •     2 of 2\n\nSIMULATED WATER    •    %.0f m³ runoff per storm\nWorst road   %.1f → %.1f cm   •   Residual   %.1f cm\nCaptured at peak   %.0f / %.0f m³   (%.1f%%)\nRetained   %.0f m³   •   Treated   %.0f m³\nOutlet   %.0f m³   •   Spillway   %.0f m³\nSediment captured   %.0f kg   •   Inlets restored   %d/3\n"%[runoff_m3,_first_local_peak*100,_second_local_peak*100,current_peak*100,stored_peak,plan_capacity,utilization,basin_m3,treated_m3,outlet_m3,spillway_m3,captured_kg,repairs]
	_report_details += ("Rake crew dispatched at %.1f s   •   %s"%[service_at,"completed" if grid.maintenance else "pending"]) if service_at>=0 else "No additional rake cycle requested"
	_report_details += "\n\nLOCAL PLANNER    •    "+str(report.basin_ai_status)+"\n"+model_line
	if _selected_ai_prediction>=0.0:
		_report_details += "\nForecast %.1f cm   •   Simulated peak %.1f cm"%[100*_selected_ai_prediction,100*second_peak]
	if report.basin_ai_synthetic_mae_m!=null:
		_report_details += "\nSynthetic validation   •   Mean absolute error %.2f cm"%(100*float(report.basin_ai_synthetic_mae_m))
	_report_details += "\nThe model compares designs. The built network moves water."
	_report_page = 0
	_story_report_page()

var impact_bars: Control
func _story_report_page() -> void:
	var size := clampi(int(get_viewport().get_visible_rect().size.y/41.),14,18)
	_card_text.add_theme_font_size_override("font_size",size)
	_card_text.custom_minimum_size.x = minf(640,get_viewport().get_visible_rect().size.x-62)
	_card_text.text = (_report_summary if _report_page==0 else _report_details)+"\n\n[Tab] Report page   [R] Repeat storm   [J] Explore\n"+("[Y] Reconsider plan   " if not _judge_demo else "")+"[Enter] New chapter"
	if is_instance_valid(impact_bars):
		impact_bars.queue_free()
	if _report_page!=0:
		return
	impact_bars = Control.new()
	impact_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_text.add_child(impact_bars)
	var line := _card_text.get_line_height()+_card_text.get_theme_constant("line_spacing")
	var width := _card_text.custom_minimum_size.x
	for i in 2:
		var depth := first_peak if i==0 else second_peak
		var tint := Color("ffb277") if i==0 else Color("65e6cf")
		var top := (5.4+i*1.67)*line
		var bar := ColorRect.new()
		bar.position = Vector2(0,top+size*.38)
		bar.size = Vector2((width-177)*depth/maxf(.001,maxf(first_peak,second_peak)),size*.65)
		bar.color = tint
		impact_bars.add_child(bar)
		var key := Label.new()
		key.position = Vector2(width-165,top)
		key.text = "%s   %.1f cm"%["First" if i==0 else "Next",100*depth]
		key.add_theme_font_size_override("font_size",size)
		key.modulate = tint
		impact_bars.add_child(key)

# Keep the same traffic nodes, proxies and route distances. Pull onto the
# shoulders before the water rises, hold through relief and rejoin at low speed.
var _traffic_anchors: Array[Vector3] = []
var _traffic_shift := 0.0
func _story_pull_over(delta: float) -> bool:
	var hold := (stage=="ending" and not _cut.is_empty() and not road_reopened) or stage in ["second_storm","second_recovery","first_storm","rescue_house","rescue_call","rescue_arrival","boat_rescue","landing","rescue_recovery"]
	if not hold and _traffic_anchors.is_empty():
		return false
	var cars: Array[Node3D] = [street.auto]
	for item in street._fleet:
		cars.append(item.node)
	if _traffic_anchors.is_empty():
		for car in cars:
			_traffic_anchors.append(car.global_position)
	if cars.size()!=_traffic_anchors.size():
		return false
	_traffic_shift = move_toward(_traffic_shift,1.0 if hold else 0.0,delta/3.5)
	for i in range(cars.size()):
		var base := _traffic_anchors[i]
		var goal := base
		if absf(base.x)<98.0:
			goal.z = signf(base.z)*2.37
			if absf(base.x-88.0)<5.6:
				goal.x = 82.4 if base.z>0 else 93.6
			if absf(base.x+42.0)<5.0:
				goal.x = -47.0 if base.z>0 else -37.0
		cars[i].global_position = base.lerp(goal,smoothstep(0,1,_traffic_shift))
	street.traffic_speed = 0.0
	for item in street._fleet:
		item.speed = 0.0
	if _traffic_shift<=0.0:
		_traffic_anchors.clear()
	return true

# A pair of fading foam fans trails the stern. Vertex alpha falls off at
# the outer edge of each ripple. No extra viewports or particle simulation.
func _story_make_wake() -> void:
	for side in [-1.0,1.0]:
		var mesh_node := MeshInstance3D.new()
		var foam := StandardMaterial3D.new()
		foam.vertex_color_use_as_albedo = true
		foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		foam.cull_mode = BaseMaterial3D.CULL_DISABLED
		foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var strip := SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(32):
			var u := i/31.0
			var x: float = side*(0.81+1.05*u+0.055*sin(i*2.1))
			for j in range(2):
				strip.set_color(Color(0.85,0.94,0.95,(1.0-u)*(0.04 if j==0 else 0.58)))
				strip.add_vertex(Vector3(x+side*j*(0.11+u*0.43),0.0,-u*3.6))
		mesh_node.mesh = strip.commit()
		mesh_node.material_override = foam
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rescue_boat.add_child(mesh_node)
		mesh_node.position = Vector3(0,0.062,-0.5)
		mesh_node.hide()
		_wake.append(mesh_node)

func _story_water_effects(_delta: float) -> void:
	if _beacons.is_empty():
		return
	var working := stage in ["boat_rescue","rescue_arrival","landing"]
	if is_instance_valid(_rescue_boat):
		var keel:=_rescue_boat.global_position
		var bow:=_rescue_boat.global_transform.basis.z
		street.water.material_override.set_shader_parameter("rescue_keel",Vector4(keel.x,keel.z,bow.x,bow.z))
		street.water.material_override.set_shader_parameter("propwash",clampf(_rescue_speed/6.,0.,1.) if working else 0.)
	for lens in _beacons:
		lens.emission_energy_multiplier = 0.25+3.4*pow(maxf(0.0,sin(_chapter_time*8)),6) if working else 0.0
	for fan in _wake:
		fan.visible = working and _rescue_speed>0.25
		if fan.visible:
			fan.scale.z = maxf(0.08,_rescue_speed/7.0)*(1.0+0.06*sin(_chapter_time*15.0))

# Drive the same hull with steering, throttle and brake during destination QA.
# Negative IDs are navigation marks, except -2 which means shelter.
var test_channel := [Vector2(-26,0),Vector2(-18.25,0),Vector2(2.75,0),Vector2(22,0),Vector2(88,0),Vector2(88,-27),Vector2(88,0),Vector2(-42,0)]
var test_stops := [2,3,4,1,-1,0,-1,-2]
var _route_leg := 0
var _route_since := -1.0

func _route_order(ids: String) -> void:
	if ids not in ["012","021","102","120","201","210"]:
		return
	test_channel = []
	test_stops = []
	var blocked := true
	for digit in ids:
		var id := digit.to_int()
		if blocked and id!=2:
			test_channel.append_array([Vector2(-18.25,0),Vector2(2.75,0)])
			test_stops.append_array([3,4])
			blocked = false
		if id==0:
			test_channel.append_array([Vector2(88,0),Vector2(88,-27),Vector2(88,0)])
			test_stops.append_array([-1,0,-1])
		else:
			test_channel.append(Vector2(-26 if id==2 else 22,0))
			test_stops.append(id)
	test_channel.append(Vector2(-42,0))
	test_stops.append(-2)

func _story_pilot() -> Vector3:
	if _route_leg>=test_channel.size():
		return Vector3(0,0,1)
	var at := _rescue_boat.global_position
	var gap: Vector2 = test_channel[_route_leg]-Vector2(at.x,at.z)
	var yaw := wrapf(atan2(gap.x,gap.y)-_rescue_boat.rotation.y,-PI,PI)
	var steer := clampf(yaw*2.7,-1,1)
	var stopping := _rescue_speed*_rescue_speed/13.0+0.13
	if gap.length()<=0.28:
		return Vector3(0,0,1)
	if absf(yaw)>0.08 or gap.length()<stopping:
		return Vector3(0,steer,1)
	return Vector3(1,steer,0)

func _story_route_check() -> void:
	if _route_leg>=test_channel.size():
		return
	if _route_since<0:
		_route_since = _chapter_time
	var at := _rescue_boat.global_position
	if _chapter_time-_route_since>42 or street.player.global_position.distance_to(_officer_at_phone)>0.05 or street.player.accept_input:
		push_error("STORY_ROUTE blocked or officer control lost at leg %d, position %s"%[_route_leg,str(at)])
		get_tree().quit(44)
		return
	if Vector2(at.x,at.z).distance_to(test_channel[_route_leg])>0.29 or absf(_rescue_speed)>0.07:
		return
	if "--cross-streets" in OS.get_cmdline_user_args():
		print("WATER WAYPOINT ",at)
	var site: int = test_stops[_route_leg]
	_route_leg += 1
	_route_since = -1.0
	if site==-1:
		return
	_rescue_interact()
	if site==-2 and (stage=="landing" or moored):
		print("STORY_CHANNEL PASS")
	elif _pending_site!=site or _cut.is_empty():
		push_error("STORY_ROUTE incorrect boarding or obstruction at "+str(at))
		get_tree().quit(45)
