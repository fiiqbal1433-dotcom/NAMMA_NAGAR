extends Node
## Campaign presentation, objectives and measured simulation results.
## No external services or generated statistics. District delivery is a game mission.
const Days := preload("res://scripts/days.gd")
const MapView := preload("res://scripts/street_command_map.gd")
const STATION := Vector3(90.0, 0.05, -34.0)
const HOSPITAL := Vector3(90.0, 0.05, -18.0)
const TARGET_RADIUS := 3.2
var street: Node3D
var records: Array[Dictionary] = []
var delivery := 0 # 0 uncollected, 1 carrying, 2 delivered
var baseline := -1.0
var _day_index := -1
var _overlay: CanvasLayer
var _menu: Control
var _heading: Label
var _details: Label
var _start: Button
var _restart: Button
var _mission: Label
var _station_marker: Label3D
var _hospital_marker: Label3D
var _map: Control
var _clock := 0.0
var _intro := false
var _restart_armed := false
var _previous_mouse := Input.MOUSE_MODE_VISIBLE
var _initial_fog := false
var _initial_ssr := false
var _save_note := ""

func setup(s: Node3D) -> void:
	street = s
	process_mode = Node.PROCESS_MODE_ALWAYS
	_initial_fog = street.env.volumetric_fog_enabled
	_initial_ssr = street.env.ssr_enabled
	_mission = Label.new()
	_mission.add_theme_font_size_override("font_size", 16)
	_mission.add_theme_color_override("font_outline_color", Color.BLACK)
	_mission.add_theme_constant_override("outline_size", 5)
	_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street._hud_missions.add_child(_mission)
	_station_marker = _marker(STATION, "RESPONSE UNIT\n[J] Collect emergency supplies")
	_hospital_marker = _marker(HOSPITAL, "HOSPITAL\n[J] Deliver supplies")
	_map = MapView.new()
	street._hud_root.add_child(_map)
	_map.setup(street, self)
	_map.hide()
	_build_menu()
	begin_day()
	# Dev flags still launch directly, including --at and scripted screenshots.
	if OS.get_cmdline_user_args().is_empty():
		_open_menu.call_deferred(true)

func _marker(at: Vector3, wording: String) -> Label3D:
	var marker := Label3D.new()
	marker.text = wording
	marker.position = at + Vector3.UP * 2.4
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size = 38
	marker.outline_size = 8
	marker.pixel_size = 0.006
	marker.modulate = Color(0.70, 1.0, 0.86)
	street.add_child(marker)
	marker.hide()
	return marker

func begin_day() -> void:
	_day_index = int(street.ward.day)
	var data: Dictionary = Days.DAYS[_day_index]
	var reference: PackedFloat32Array = street.ward.truth_risk(1000 + _day_index, float(data.noise))
	baseline = street.mean_here(reference)
	delivery = 0
	_refresh_objective()

func _build_menu() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 30
	add_child(_overlay)
	_menu = Control.new()
	_overlay.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.035, 0.05, 0.90)
	_menu.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", street._hud_panel_style())
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 430.0
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	_heading = _label(content, "NAMMA NAGAR", 35)
	_label(content, "MONSOON WEEK  /  BENGALURU", 19)
	_details = _label(content, "", 17)
	_details.custom_minimum_size.x = 430.0
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_start = _button(content, "Start campaign", _close_menu)
	_restart = _button(content, "Restart week", _restart_week)
	_label(content, "Master volume", 16)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	volume.value_changed.connect(func(v: float): AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, v))))
	content.add_child(volume)
	var perf := CheckButton.new()
	perf.text = "Performance mode (less fog and reflections)"
	perf.toggled.connect(func(on: bool):
		street.env.volumetric_fog_enabled = _initial_fog and not on
		street.env.ssr_enabled = _initial_ssr and not on)
	content.add_child(perf)
	_button(content, "Quit game", func(): get_tree().quit())
	_label(content, "P pause • M map • H / Tab command tablet", 15)
	_menu.hide()

func _label(parent: Control, wording: String, size: int) -> Label:
	var l := Label.new()
	l.text = wording
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l

func _button(parent: Control, wording: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = wording
	b.custom_minimum_size.y = 42.0
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _open_menu(intro: bool = false) -> void:
	_intro = intro
	_restart_armed = false
	_restart.text = "Restart week"
	_restart.visible = not intro
	_heading.text = "NAMMA NAGAR" if intro else "CAMPAIGN PAUSED"
	_start.text = "Start campaign" if intro else "Resume"
	_details.text = ("Seven days. One neighborhood.\nPrepare for the monsoon, protect residents and respond to emergencies.\nYour decisions change the simulated flood outcome." if intro else "Day %d · %s\nWASD move / drive • E work • F vehicle • C sit\nR rescue • J supplies • M map • H command" % [street.ward.day + 1, str(street.day.phase).capitalize()])
	_previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.show()
	get_tree().paused = true
	_start.grab_focus()

func _close_menu() -> void:
	_menu.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _intro else _previous_mouse
	_intro = false

func _restart_week() -> void:
	if not _restart_armed:
		_restart_armed = true
		_restart.text = "Confirm restart — current progress will reset"
		return
	get_tree().paused = false
	get_tree().reload_current_scene()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_menu) or street._scripted():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		get_viewport().set_input_as_handled()
		if _menu.visible:
			_close_menu()
		else:
			_open_menu()

func toggle_map() -> void:
	_map.visible = not _map.visible
	if _map.visible:
		street.world_upgrade._panel.hide()
		_map.queue_redraw()

func interact_supply() -> void:
	if street.day.phase not in ["storm", "recovery"] or street.player.busy or street.world_upgrade.seated:
		return
	var p: Vector3 = street.player.global_position
	if not street.world_upgrade.active.is_empty():
		if absf(float(street.world_upgrade.active.speed)) > 0.5:
			street.set_status_line("Stop your vehicle before handling supplies.")
			return
	var target := STATION if delivery == 0 else HOSPITAL
	if delivery >= 2:
		return
	if Vector2(p.x - target.x, p.z - target.z).length() > TARGET_RADIUS:
		street.set_status_line("Follow the map to the response unit." if delivery == 0 else "Follow the map to the hospital.")
		return
	if street.world_upgrade.depth_at(target) > 0.20:
		street.set_status_line("Delivery point flooded. Return during recovery.")
		return
	delivery += 1
	street.set_status_line("Supplies collected. Deliver to hospital." if delivery == 1 else "Hospital supplies delivered successfully.")
	_refresh_objective()

func _refresh_objective() -> void:
	if not is_instance_valid(_mission):
		return
	var phase: String = street.day.phase
	var active := phase in ["storm", "recovery"]
	_station_marker.visible = active and delivery == 0
	_hospital_marker.visible = active and delivery == 1
	_mission.visible = phase not in ["report", "ending"]
	if active:
		var counts: Dictionary = street.evacuation.counts()
		var task := "Collect supplies at response unit [J]" if delivery == 0 else ("Deliver supplies at hospital [J]" if delivery == 1 else "Hospital supplies delivered")
		_mission.text = "%s\n%d/%d citizens safe • [R] rescue • [M] map\n%s" % [phase.capitalize(), counts.safe, street.evacuation.citizens.size(), task]
	else:
		var data: Dictionary = Days.DAYS[street.ward.day]
		_mission.text = "%s\n[E] interventions • [H] command • [M] map" % data.goal

func _process(delta: float) -> void:
	if not is_instance_valid(street) or get_tree().paused:
		return
	if _day_index != int(street.ward.day):
		begin_day()
	_clock += delta
	if _clock >= 0.25:
		_clock = 0.0
		_refresh_objective()
		if _map.visible:
			_map.queue_redraw()

func record_day() -> void:
	var day_index: int = street.ward.day
	if not records.is_empty() and int(records[-1].day) == day_index + 1:
		return
	var counts: Dictionary = street.evacuation.counts()
	var source: String = street.day._forecast_source
	var predicted: float = street.day._forecast
	var actual: float = street.day._truth
	var row := {"day": day_index + 1, "baseline_simulated_risk": baseline, "simulated_risk_after_actions": actual,
		"forecast": predicted, "forecast_source": source, "forecast_error_pp": absf(predicted - actual) * 100.0 if predicted >= 0.0 else null,
		"model_latency_ms": street.day._forecast_ms if source.begins_with("OpenVINO") else null,
		"peak_depth_cm": maxf(0.0, street.day._peak_seen) * 100.0, "citizens": street.evacuation.citizens.size(),
		"safe": counts.safe, "escorted": street.evacuation.rescued_today, "supply_delivery": delivery == 2,
		"spent_lakh": street.ward.spent_today, "budget_left_lakh": street.ward.budget, "street_score": street.day.scores[-1]}
	records.append(row)
	_save_results(false)

func daily_summary() -> String:
	if records.is_empty():
		return ""
	var row: Dictionary = records[-1]
	return "Morning scenario: %.0f%% → %.0f%% after work (same weather)\nCitizens safe: %d/%d • Medical supplies: %s" % [row.baseline_simulated_risk * 100.0, row.simulated_risk_after_actions * 100.0, row.safe, row.citizens, "delivered" if row.supply_delivery else "not delivered"]

func finish_week() -> String:
	var safe := 0
	var total := 0
	var deliveries := 0
	var error_sum := 0.0
	var model_days := 0
	var latency_sum := 0.0
	for row in records:
		safe += int(row.safe)
		total += int(row.citizens)
		deliveries += 1 if row.supply_delivery else 0
		if row.model_latency_ms != null and row.forecast_error_pp != null:
			model_days += 1
			error_sum += float(row.forecast_error_pp)
			latency_sum += float(row.model_latency_ms)
	_save_results(true)
	var ai_line := "No OpenVINO storm forecasts recorded."
	if model_days > 0:
		ai_line = "OpenVINO: %d days • mean error %.1f pp • %.2f ms" % [model_days, error_sum / model_days, latency_sum / model_days]
	return "Safe citizen-days: %d/%d • Supply deliveries: %d/%d\n%s\n%s" % [safe, total, deliveries, records.size(), ai_line, _save_note]

func _save_results(complete: bool) -> void:
	var f := FileAccess.open("user://namma_campaign_results.json", FileAccess.WRITE)
	if f == null:
		_save_note = "Results could not be written."
		return
	f.store_string(JSON.stringify({"simulation_only": true, "completed": complete, "days": records}, "  "))
	f.close()
	_save_note = "Results saved locally • P for menu / restart"
