extends CanvasLayer
## Optional pause controls. Scene opening remains the requested automatic cinematic.
var street: Node3D
var chapter: Node
var _root: Control
var _previous_mouse := Input.MOUSE_MODE_CAPTURED
var _quality: Button

func setup(s: Node3D,c: Node) -> void:
	street = s
	chapter = c
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.018,0.032,0.038,0.78)
	_root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 330.0
	panel.add_theme_stylebox_override("panel",street._hud_panel_style())
	center.add_child(panel)
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation",12)
	panel.add_child(menu)
	var title := Label.new()
	title.text = "NAMMA NAGAR\nChapter 1 paused"
	title.add_theme_font_size_override("font_size",24)
	menu.add_child(title)
	var resume := Button.new()
	resume.text = "Resume [P]"
	menu.add_child(resume)
	resume.pressed.connect(_resume)
	_quality = Button.new()
	_quality.text = "Graphics & display"
	menu.add_child(_quality)
	_quality.pressed.connect(func(): street.menu.open(_root))
	var volume_label := Label.new()
	volume_label.text = "Master volume"
	menu.add_child(volume_label)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	menu.add_child(volume)
	volume.value_changed.connect(func(value: float):
		AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value,0.0001))))
	var help := Label.new()
	help.text = "E interact · F vehicle · B blade\nH map · Space jump/brake · Enter confirm\nVehicle mouse orbit · V reset · wheel zoom"
	help.add_theme_font_size_override("font_size",15)
	menu.add_child(help)
	var restart := Button.new()
	restart.text = "Restart chapter"
	menu.add_child(restart)
	restart.pressed.connect(func():
		_resume()
		get_tree().reload_current_scene())
	_root.hide()

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or event.keycode != KEY_P:
		return
	if not is_instance_valid(_root) or chapter._test_mode or not chapter._cut.is_empty() or chapter.stage in ["planning","ending"] or chapter._nav.opened:
		return
	get_viewport().set_input_as_handled()
	if _root.visible:
		_resume()
	else:
		_previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_quality.text = "Graphics & display   ·   "+str(street.GRAPHICS_NAMES[street._graphics_profile])
		_root.show()
		get_tree().paused = true

func _resume() -> void:
	get_tree().paused = false
	_root.hide()
	Input.mouse_mode = _previous_mouse
