extends Node3D
## Isometric orthographic camera: WASD / middle-drag pan, wheel zoom, Q/E rotate 90 degrees.

const PAN_SPEED := 18.0
const ZOOM_MIN := 10.0
const ZOOM_MAX := 42.0

var camera: Camera3D
var _yaw := 45.0
var _dragging := false


func _ready() -> void:
	rotation_degrees = Vector3(-35.0, _yaw, 0.0)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 30.0
	camera.position = Vector3(0, 0, 60)
	camera.far = 200.0
	add_child(camera)


func _process(delta: float) -> void:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_W): v.y -= 1
	if Input.is_key_pressed(KEY_S): v.y += 1
	if v != Vector2.ZERO:
		_pan(v.limit_length(1.0) * PAN_SPEED * delta * camera.size / 30.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: camera.size = maxf(ZOOM_MIN, camera.size * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN: camera.size = minf(ZOOM_MAX, camera.size * 1.1)
			MOUSE_BUTTON_MIDDLE: _dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		var px := camera.size / get_viewport().get_visible_rect().size.y
		_pan(-event.relative * px)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q: _rotate(-90.0)
		elif event.keycode == KEY_E: _rotate(90.0)


func _pan(v: Vector2) -> void:
	var yaw := deg_to_rad(_yaw)
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	position += right * v.x - forward * v.y


func _rotate(deg: float) -> void:
	_yaw += deg
	create_tween().tween_property(self, "rotation_degrees:y", _yaw, 0.35) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
