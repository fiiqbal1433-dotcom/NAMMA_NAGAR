extends Control
## Small world-space schematic, generated from live player, flood and NPC positions.
var street: Node3D
var campaign: Node
const WORLD := Rect2(-108.0, -80.0, 216.0, 94.0)
const PAD := 18.0

func setup(s: Node3D, c: Node) -> void:
	street = s
	campaign = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -290.0
	offset_right = 290.0
	offset_top = -200.0
	offset_bottom = 200.0

func _point(xz: Vector2) -> Vector2:
	var map_size := Vector2(size.x - 2.0 * PAD, size.y - 116.0)
	return Vector2(PAD, 50.0) + (xz - WORLD.position) / WORLD.size * map_size

func _rect(area: Rect2) -> Rect2:
	return Rect2(_point(area.position), _point(area.end) - _point(area.position))

func _dot(p: Vector3, color: Color, radius: float) -> void:
	draw_circle(_point(Vector2(p.x, p.z)), radius, color)

func _draw() -> void:
	if not is_instance_valid(street):
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.09, 0.97))
	draw_string(font, Vector2(PAD, 28.0), "KERE ROAD • RESPONSE MAP [M] CLOSE", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color.WHITE)
	draw_rect(_rect(WORLD), Color(0.13, 0.19, 0.20))
	for area in [Rect2(-64, -3.5, 170, 7), Rect2(84.5, -45.5, 7, 45.5), Rect2(86.3, -75.5, 3.4, 30)]:
		draw_rect(_rect(area), Color(0.47, 0.49, 0.50))
	var bounds: Vector2 = street.water_x()
	if street.water_level > 0.03:
		draw_rect(_rect(Rect2(bounds.x, -6.6, bounds.y - bounds.x, 13.2)), Color(0.24, 0.64, 1.0, 0.68))
	for zone in street.world_upgrade.zones:
		if float(zone.height) > 0.035:
			draw_rect(_rect(zone.rect), Color(0.24, 0.64, 1.0, 0.58))
	var west := Vector3(-54, 0.25, 5)
	var east := Vector3(76, 0.25, -13)
	_dot(west, Color(0.4, 1, 0.65), 6.0)
	_dot(east, Color(0.4, 1, 0.65), 6.0)
	_dot(Vector3(90, 0.05, -34), Color(1.0, 0.74, 0.28), 6.0)
	_dot(Vector3(90, 0.05, -18), Color(0.9, 0.95, 1.0), 6.0)
	for citizen in street.evacuation.citizens:
		var col := Color(1.0, 0.38, 0.34) if citizen.state == "waiting" else Color(0.9, 0.87, 0.50)
		if citizen.state == "safe":
			col = Color(0.4, 1.0, 0.65)
		_dot(citizen.npc.node.global_position, col, 4.0)
	_dot(street.player.global_position, Color.WHITE, 6.5)
	var base := size.y - 47.0
	draw_string(font, Vector2(PAD, base), "White: you | Blue: water | Red: needs help | Green: refuge", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color.WHITE)
	draw_string(font, Vector2(PAD, base + 22.0), "Orange: response unit | Pale marker: hospital | Yellow: citizen", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(0.85, 0.92, 0.95))
