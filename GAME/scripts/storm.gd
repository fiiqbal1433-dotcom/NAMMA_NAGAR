extends Node
## Storm phase: turns "reality" (Ward.truth_risk) into water depth, plays it over DURATION seconds,
## then scores the day: homes and roads flooded, Kavya's trip, Raju's lost hours, and how well the
## AI forecast matched what actually flooded.

const Ward = preload("res://scripts/ward.gd")

signal progress(f: float)
signal finished(report: Dictionary)

const DURATION := 16.0
const FLOODED := 0.12        # depth (m-ish) at which a tile counts as flooded
const MAX_DEPTH := 0.55
const LAKE_BASE := 0.38

var ward
var view
var running := false
var peak := PackedFloat32Array()
var _forecast := PackedFloat32Array()
var _depth := PackedFloat32Array()
var _t := 0.0


func start(w, v, forecast: PackedFloat32Array, day: Dictionary) -> void:
	ward = w
	view = v
	_forecast = forecast
	var truth: PackedFloat32Array = ward.truth_risk(1000 + ward.day, day.noise)
	peak = _spread(truth)
	_depth.resize(Ward.N)
	_t = 0.0
	running = true


func _process(delta: float) -> void:
	if not running:
		return
	_t += delta
	var f := minf(_t / DURATION, 1.0)
	var k := _intensity(f)
	for i in Ward.N:
		_depth[i] = (LAKE_BASE + peak[i] * k) if ward.kind[i] == Ward.Kind.LAKE else peak[i] * k
	view.set_water(_depth)
	progress.emit(f)
	if f >= 1.0:
		running = false
		finished.emit(_report())


## Rain builds, holds, then drains clear it (how well depends on the player's drains).
func _intensity(f: float) -> float:
	if f < 0.45:
		return smoothstep(0.0, 0.45, f)
	if f < 0.75:
		return 1.0
	return lerpf(1.0, 0.2, smoothstep(0.75, 1.0, f))


## Risk -> peak depth, then let water spill to lower neighbours a few times so it pools naturally.
func _spread(truth: PackedFloat32Array) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(Ward.N)
	for i in Ward.N:
		d[i] = 0.12 * ward.rain / 120.0 if ward.kind[i] == Ward.Kind.LAKE else smoothstep(0.35, 0.9, truth[i]) * MAX_DEPTH
	for _pass in 3:
		var nd := d.duplicate()
		for z in Ward.SIZE:
			for x in Ward.SIZE:
				var i: int = ward.idx(x, z)
				if ward.kind[i] == Ward.Kind.LAKE:
					continue
				var level: float = ward.elevation[i]
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + o.x
					var nz: int = z + o.y
					if not ward.in_bounds(nx, nz):
						continue
					var j: int = ward.idx(nx, nz)
					if ward.kind[j] != Ward.Kind.LAKE and ward.elevation[j] > level:
						nd[i] = maxf(nd[i], d[j] * 0.6)  # water runs down from higher tiles
		d = nd
	return d


func _report() -> Dictionary:
	var homes := 0
	var roads := 0
	var total_homes := 0
	var total_roads := 0
	var agree := 0
	var counted := 0
	for i in Ward.N:
		if ward.kind[i] == Ward.Kind.LAKE:
			continue
		if ward.kind[i] == Ward.Kind.BUILDING or ward.kind[i] == Ward.Kind.MARKET:
			total_homes += 1
		elif ward.kind[i] == Ward.Kind.ROAD:
			total_roads += 1
		var flooded := peak[i] > FLOODED
		if flooded and (ward.kind[i] == Ward.Kind.BUILDING or ward.kind[i] == Ward.Kind.MARKET):
			homes += 1
		if flooded and ward.kind[i] == Ward.Kind.ROAD:
			roads += 1
		if _forecast.size() == Ward.N:
			counted += 1
			if (_forecast[i] >= 0.5) == flooded:
				agree += 1

	var dry := route(false)
	var wet := route(true)
	var kavya := "Stranded: no dry road to school"
	var kavya_pen := 25.0
	if not wet.is_empty():
		var extra := wet.size() - dry.size()
		kavya = "On time" if extra <= 2 else "Late: detour of %d blocks" % extra
		kavya_pen = 0.0 if extra <= 2 else 10.0

	var raju_hours := clampf(roads / 8.0, 0.0, 10.0)
	# Relative to ward size: 15% of homes + roads flooded costs ~27 points.
	var home_frac := float(homes) / maxf(1.0, total_homes)
	var road_frac := float(roads) / maxf(1.0, total_roads)
	var score := clampf(100.0 - 120.0 * home_frac - 60.0 * road_frac - kavya_pen, 0.0, 100.0)
	return {
		"homes": homes,
		"roads": roads,
		"kavya": kavya,
		"kavya_path": wet if not wet.is_empty() else dry,
		"kavya_ok": not wet.is_empty(),
		"raju_hours": raju_hours,
		"agreement": (100.0 * agree / counted) if counted > 0 else -1.0,
		"spent": ward.spent_today,
		"score": score,
	}


## Shortest road route home -> school. With flooded=true, tiles under water at peak are impassable.
func route(flooded: bool) -> Array[Vector2i]:
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, Ward.SIZE, Ward.SIZE)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.update()
	for i in Ward.N:
		var blocked: bool = ward.kind[i] != Ward.Kind.ROAD or (flooded and peak[i] > FLOODED)
		if blocked:
			a.set_point_solid(Vector2i(i % Ward.SIZE, i / Ward.SIZE), true)
	if a.is_point_solid(Ward.KAVYA_HOME) or a.is_point_solid(Ward.SCHOOL):
		return [] as Array[Vector2i]
	return a.get_id_path(Ward.KAVYA_HOME, Ward.SCHOOL)
