extends Node
## Monsoon Week on the street: morning work, evening storm, night report, next day.
##
## Morning: the AI forecast for today's rain sets the standing water and the street jobs are open.
##   Enter starts the evening storm.
## Storm: what really happens is Ward.truth_risk (the forecast rule plus the day's weather noise),
##   the same "reality" the isometric overview's storm.gd uses, so the forecast can be wrong.
##   The water climbs to the depth that implies, holds, then drains. Evening falls to night: the sky
##   and sun darken, streetlights come up, rain and lightning build, people hurry home.
## Report: peak depth on Kere Road, Kavya's footpath, homes past the plinth, Raju's auto, a score.
##   Enter: overnight (ward.end_day()), temporary fixes wear off and their sites reopen, next morning.
## After Day 7 the week's average picks one of the three endings in days.gd.

const Days := preload("res://scripts/days.gd")
const Dressing := preload("res://scripts/street_dressing.gd")
const WATER_MIN := -0.12     # street.gd WATER_MIN
const SUN_DAY := 0.85        # street.gd SUN_ENERGY
const FOOTPATH := 0.25       # footpath top, metres above the road
const KNEE := 0.40           # this far above the road the footpath is impassable for a child
const PLINTH := 0.45         # plinth height of the homes on the low stretch
const AUTO_STALL := 0.30     # an auto's engine floods
const PEAK_MAX := 0.62       # storm water level when reality's risk is 0.9 or more
const HOMES := 5             # buildings fronting the low stretch (x -22..-2)

# overcast day -> stormy night
const SKY_DAY := [Color(0.25, 0.48, 0.72), Color(0.76, 0.84, 0.92), Color(0.68, 0.73, 0.79), Color(0.38, 0.36, 0.33)]
const SKY_NIGHT := [Color(0.055, 0.075, 0.13), Color(0.20, 0.23, 0.30), Color(0.10, 0.13, 0.19), Color(0.10, 0.11, 0.13)]
const SKY_KEYS := ["top_color", "horizon_color", "cloud_color", "ground_color"]

var street: Node3D
var phase := "morning"       # morning | storm | report | dawn | ending
var storm_len := 45.0
var scores: Array[float] = []
var auto_stalled := false
var _t := 0.0
var _start_level := 0.0
var _peak_level := 0.0
var _peak_seen := -1.0
var _truth := 0.0
var _forecast := 0.0
var _script_storm: Array = []      # scripted runs: clock times to "press Enter"
var _brief: Label
var _card: PanelContainer
var _card_text: Label
var _worn_off: Array = []


func setup(s: Node3D, layer: CanvasLayer, storm_at: String, advance_at: String, length: float) -> void:
	street = s
	storm_len = length
	for v in (storm_at + "," + advance_at).split(",", false):
		_script_storm.append(v.to_float())
	_script_storm.sort()
	# The shared top row owns the briefing width; never position it at negative X.
	_brief = _panel(street._hud_missions, 0)
	# The report is centered by a container rather than manual offsets.
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street._hud_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_text = _panel(center, minf(560.0, maxf(240.0, street.get_viewport().get_visible_rect().size.x - 56.0)))
	_card = _card_text.get_parent()
	_card.visible = false
	_apply_light(0.0)
	_apply_rain(0.0)
	_show_brief()


func _panel(parent: Control, width: float) -> Label:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", street._hud_panel_style())
	parent.add_child(p)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_font_override("font", Dressing.font())
	p.add_child(l)
	return l


func _day() -> Dictionary:
	return Days.DAYS[street.ward.day]


func _show_brief() -> void:
	var d := _day()
	var text := "CURRENT MISSION\n%s · forecast %d mm/hr\n%s: “%s”\n" % [d.title, int(d.rain), d.who, d.line]
	if not _worn_off.is_empty():
		text += "\nWorn off overnight: %s.\n" % ", ".join(_worn_off)
	text += "\nFix what you can on Kere Road before evening.\n[Enter]  Let the evening storm come"
	_brief.text = text
	_brief.get_parent().visible = true


## Enter (or a scripted time): morning -> storm, report -> next day.
func advance() -> void:
	match phase:
		"morning":
			if not street.jobs.idle():
				return
			_start_storm()
		"report":
			_next_day()


func _process(delta: float) -> void:
	if street == null or street.ward == null:
		return
	if not _script_storm.is_empty() and street._clock >= _script_storm[0]:
		_script_storm.pop_front()
		advance()
	if phase != "storm":
		return
	_t += delta
	var f := minf(_t / storm_len, 1.0)
	var k := _intensity(f)                 # existing water-level curve
	var rain_k := _rain_intensity(f)       # rainfall reaches zero independently
	_apply_light(smoothstep(0.0, 0.55, f))
	_apply_rain(rain_k)
	street.set_water_now(lerpf(_start_level, _peak_level, k))
	_peak_seen = maxf(_peak_seen, street.water_level)
	street.npc_pace = 1.0 + 0.8 * k
	street.lightning_gap = Vector2(3.0, 8.0) if rain_k > 0.5 else Vector2(6.0, 14.0)
	if f >= 1.0:
		_report()


## Existing floodwater curve: water builds, holds, then gradually recedes.
func _intensity(f: float) -> float:
	if f < 0.45:
		return smoothstep(0.0, 0.45, f)
	if f < 0.75:
		return 1.0
	return lerpf(1.0, 0.2, smoothstep(0.75, 1.0, f))


## Rain starts dry, builds to a cloudburst, then fades all the way to zero.
## Keep the original floodwater curve so peak depth and scoring are unchanged.
func _rain_intensity(f: float) -> float:
	if f < 0.75:
		return _intensity(f)
	return 1.0 - smoothstep(0.75, 1.0, f)


func _start_storm() -> void:
	var w = street.ward
	var truth: PackedFloat32Array = w.truth_risk(1000 + w.day, _day().noise)
	_truth = street.mean_here(truth)
	_forecast = street.risk_here
	_start_level = street.water_level
	_peak_level = lerpf(WATER_MIN, PEAK_MAX, smoothstep(0.35, 0.9, _truth))
	_peak_seen = _start_level
	auto_stalled = false
	_t = 0.0
	phase = "storm"
	street.jobs.enabled = false
	street.jobs.show_markers(false)
	street.jobs.clear_result()
	_brief.get_parent().visible = false
	street.set_status_line("Evening storm · %s" % _day().title)
	if street._scripted():
		print("STORM_START day=%d t=%.1f forecast=%.2f truth=%.2f peak_level=%.2f" % [
				w.day + 1, street._clock, _forecast, _truth, _peak_level])


func _report() -> void:
	phase = "report"
	_apply_rain(0.0)
	street.npc_pace = 1.0
	street.lightning_gap = Vector2(10.0, 24.0)
	var w = street.ward
	var peak := maxf(_peak_seen, 0.0)
	var over_path := peak - FOOTPATH
	var kavya := "dry"
	var kavya_pen := 0.0
	if peak > KNEE:
		kavya = "blocked: %d cm of water over the footpath" % int(over_path * 100.0)
		kavya_pen = 20.0
	elif over_path > 0.0:
		kavya = "wet feet: %d cm over the footpath" % int(over_path * 100.0)
		kavya_pen = 5.0
	var homes := HOMES if peak > PLINTH else 0
	auto_stalled = auto_stalled or peak > AUTO_STALL   # any auto that tried would have stalled
	var score := clampf(100.0 - 50.0 * clampf(peak / PEAK_MAX, 0.0, 1.0) - kavya_pen
			- (20.0 if homes > 0 else 0.0) - (10.0 if auto_stalled else 0.0), 0.0, 100.0)
	scores.append(score)
	var last: bool = w.day + 1 >= Days.DAYS.size()
	_card_text.text = "\n".join([
		"%s  ·  night report" % _day().title,
		"",
		"Forecast (%s): %d%% flood risk on this stretch" % [street.ai_source, int(_forecast * 100.0)],
		"What actually happened: %d%%%s" % [int(_truth * 100.0),
				"   (the forecast was off by more than 15 points)" if absf(_truth - _forecast) > 0.15 else ""],
		"",
		"Peak water on Kere Road: %d cm above the road" % int(peak * 100.0),
		"Kavya's footpath: %s" % kavya,
		"Homes on the stretch: %s" % ("water crossed the plinth of %d homes" % homes if homes > 0 else "every plinth held"),
		"Raju's auto: %s" % ("stalled at the water's edge" if auto_stalled else "got through"),
		"Spent today: ₹%.1fL   ·   left: ₹%.1fL" % [w.spent_today, w.budget],
		"",
		"Street score: %d / 100" % int(score),
		"",
		"[Enter]  %s" % ("See how the week ended" if last else "Sleep. Day %d" % (w.day + 2)),
	])
	_card.visible = true
	street.set_status_line("Night · %s" % _day().title)
	if street._scripted():
		print("STORM_REPORT day=%d t=%.1f forecast=%.2f truth=%.2f peak=%.2f kavya=%s homes=%d auto_stalled=%s spent=%.1f score=%d" % [
				w.day + 1, street._clock, _forecast, _truth, peak, kavya.get_slice(":", 0), homes,
				auto_stalled, w.spent_today, int(score)])


func _next_day() -> void:
	var w = street.ward
	_card.visible = false
	if w.day + 1 >= Days.DAYS.size():
		_ending()
		return
	w.end_day()
	w.begin_day(Days.DAYS[w.day + 1], w.day + 1)
	_worn_off = street.jobs.new_day()
	phase = "dawn"
	_apply_rain(0.0)
	var t := create_tween()
	t.set_parallel()
	t.tween_method(_apply_light, 1.0, 0.0, 4.0)
	t.chain().tween_callback(func():
		phase = "morning"
		street.jobs.enabled = true
		street.jobs.show_markers(true))
	street.ai.request_risk(w)           # the new day's forecast sets the morning water
	_show_brief()
	street.set_status_line("")
	if street._scripted():
		print("NEW_DAY day=%d t=%.1f budget=%.1f rain=%d worn_off=%s" % [
				w.day + 1, street._clock, w.budget, int(w.rain), ",".join(_worn_off)])


func _ending() -> void:
	phase = "ending"
	var avg := 0.0
	for s in scores:
		avg += s
	avg /= maxf(1.0, scores.size())
	var e := Days.ending_for(avg)
	var days := []
	for k in scores.size():
		days.append(str(int(scores[k])))
	_card_text.text = "%s\n\n%s\n\nWeek on Kere Road: %d / 100\nDay by day: %s\n\n[Tab]  See the whole ward" % [
			e.title, e.text, int(avg), " · ".join(days)]
	_card.visible = true
	if street._scripted():
		print("ENDING avg=%d title=%s" % [int(avg), e.title])


# ------------------------------------------------------------------ light, rain, sound per phase

## k = 0: overcast monsoon afternoon. k = 1: stormy night lit by streetlights.
func _apply_light(k: float) -> void:
	for n in SKY_KEYS.size():
		street._sky_mat.set_shader_parameter(SKY_KEYS[n], SKY_DAY[n].lerp(SKY_NIGHT[n], k))
	street.sun_base = lerpf(SUN_DAY, 0.14, k)
	street._sun.light_energy = street.sun_base
	street._sun.light_color = Color(1.0, 0.94, 0.84).lerp(Color(0.66, 0.76, 1.0), k)
	street.env.ambient_light_color = Color(0.76, 0.81, 0.88).lerp(Color(0.40, 0.48, 0.62), k)
	street.env.ambient_light_energy = lerpf(0.8, 0.75, k)
	street.env.tonemap_exposure = lerpf(1.25, 1.65, k)
	street.water.material_override.set_shader_parameter("night", k)
	street.env.fog_density = lerpf(0.0025, 0.008, k)
	street.env.fog_light_color = Color(0.70, 0.76, 0.82).lerp(Color(0.20, 0.24, 0.32), k)
	if street.env.volumetric_fog_enabled:
		street.env.volumetric_fog_density = lerpf(0.003, 0.014, k)
	for lamp in street.lamps:
		lamp.light_energy = 4.5 * smoothstep(0.25, 0.85, k)


## k = 0: dry. k = 1: cloudburst.
func _apply_rain(k: float) -> void:
	street.set_rain_intensity(k)
