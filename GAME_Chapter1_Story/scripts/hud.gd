extends CanvasLayer
## On-screen UI: day/rain/budget, action toolbar, AI panel (source, device, inference time), hover info.

const Ward = preload("res://scripts/ward.gd")

signal tool_selected(id: String)
signal device_requested(device: String)
signal storm_requested
signal center_confirmed  # briefing "Start planning", report "Next day", ending "Play again"

var _status: Label
var _toolbar: HBoxContainer
var _storm_btn: Button
var _progress: ProgressBar
var _center: PanelContainer
var _center_title: Label
var _center_body: RichTextLabel
var _center_btn: Button
var _ai: Label
var _hover: Label
var _toast: Label
var _devices: OptionButton
var _tool_buttons := {}
var _toast_tween: Tween


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_status = _panel_label(root, Control.PRESET_TOP_LEFT, Vector2(16, 16), 20)
	_hover = _panel_label(root, Control.PRESET_BOTTOM_LEFT, Vector2(16, -200), 15)

	# AI panel (top-right): the "measurable demonstration" for judges.
	var ai_box := _panel(root, Control.PRESET_TOP_RIGHT, Vector2(-380, 16))
	var v := VBoxContainer.new()
	ai_box.add_child(v)
	var title := Label.new()
	title.text = "FLOOD AI  ·  on-device"
	title.add_theme_font_size_override("font_size", 18)
	v.add_child(title)
	_ai = Label.new()
	_ai.custom_minimum_size = Vector2(340, 0)
	_ai.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_ai)
	_devices = OptionButton.new()
	_devices.item_selected.connect(func(k): device_requested.emit(_devices.get_item_text(k)))
	v.add_child(_devices)

	# Action toolbar (bottom-centre).
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-500, -86)
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	_toolbar = bar
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for id in Ward.ACTION_ORDER:
		var def: Dictionary = Ward.ACTIONS[id]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(160, 52)
		b.text = "%s\nRs %.1fL · %s" % [def.name, def.cost, "permanent" if def.days < 0 else "%d day%s" % [def.days, "" if def.days == 1 else "s"]]
		b.add_theme_color_override("font_pressed_color", def.color.lightened(0.3))
		b.toggled.connect(func(on): tool_selected.emit(id if on else ""))
		bar.add_child(b)
		_tool_buttons[id] = b

	_storm_btn = Button.new()
	_storm_btn.text = "START STORM\n(Space)"
	_storm_btn.custom_minimum_size = Vector2(160, 52)
	_storm_btn.add_theme_color_override("font_color", Color("ffd166"))
	_storm_btn.pressed.connect(func(): storm_requested.emit())
	bar.add_child(_storm_btn)

	_progress = ProgressBar.new()
	_progress.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_progress.position = Vector2(-250, 70)
	_progress.custom_minimum_size = Vector2(500, 26)
	_progress.show_percentage = false
	_progress.visible = false
	root.add_child(_progress)

	# Centre card: briefings, daily report, ending.
	_center = _panel(root, Control.PRESET_CENTER, Vector2(-320, -230))
	_center.custom_minimum_size = Vector2(640, 0)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	_center.add_child(cv)
	_center_title = Label.new()
	_center_title.add_theme_font_size_override("font_size", 28)
	cv.add_child(_center_title)
	_center_body = RichTextLabel.new()
	_center_body.bbcode_enabled = true
	_center_body.fit_content = true
	_center_body.custom_minimum_size = Vector2(610, 0)
	_center_body.add_theme_font_size_override("normal_font_size", 18)
	_center_body.add_theme_font_size_override("bold_font_size", 18)
	cv.add_child(_center_body)
	_center_btn = Button.new()
	_center_btn.custom_minimum_size = Vector2(0, 46)
	_center_btn.pressed.connect(func(): center_confirmed.emit())
	cv.add_child(_center_btn)
	_center.visible = false

	var hint := Label.new()
	hint.text = "LMB place · RMB remove · [ ] rain · H heatmap · WASD pan · Q/E rotate · wheel zoom"
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(-330, -22)
	hint.modulate = Color(1, 1, 1, 0.7)
	root.add_child(hint)

	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-200, 24)
	_toast.custom_minimum_size = Vector2(400, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 20)
	_toast.modulate.a = 0.0
	root.add_child(_toast)


func set_status(day_title: String, rain: float, budget: float) -> void:
	_status.text = "%s\nRain forecast: %d mm/hr\nBudget: Rs %.1f lakh" % [day_title, int(rain), budget]


func set_ai(source: String, ms: float, info: Dictionary) -> void:
	var lines := [source]
	if info.get("ok", false):
		lines.append(str(info.get("device_name", "")))
	lines.append("Inference: %.3f ms for %d tiles" % [ms, Ward.N])
	lines.append("Model trained on SYNTHETIC data")
	if info.has("error"):
		lines.append("! " + str(info.error))
	_ai.text = "\n".join(lines)


func set_devices(info: Dictionary) -> void:
	_devices.clear()
	_devices.disabled = not info.get("ok", false)
	for d in info.get("available", []):
		_devices.add_item(str(d))
		if str(d) == str(info.get("device", "")):
			_devices.select(_devices.item_count - 1)


func show_center(title: String, bbcode: String, button: String) -> void:
	_center_title.text = title
	_center_body.text = bbcode
	_center_btn.text = button
	_center.visible = true
	_center_btn.grab_focus()


func hide_center() -> void:
	_center.visible = false


## Toolbar + storm button only during planning; progress bar only during the storm.
func set_phase(planning: bool, storm: bool) -> void:
	_toolbar.visible = planning
	_progress.visible = storm
	if not planning:
		for b in _tool_buttons.values():
			b.button_pressed = false


func set_storm_progress(f: float) -> void:
	_progress.value = f * 100.0


func set_hover(text: String) -> void:
	_hover.text = text
	_hover.get_parent().visible = text != ""


func toast(text: String, color := Color.WHITE) -> void:
	_toast.text = text
	_toast.modulate = Color(color, 1.0)
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _panel(root: Control, preset: int, pos: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(preset)
	p.position = pos
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.12, 0.82)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	root.add_child(p)
	return p


func _panel_label(root: Control, preset: int, pos: Vector2, size: int) -> Label:
	var p := _panel(root, preset, pos)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	p.add_child(l)
	return l
