extends RefCounted
## Ward data model: 32x32 tiles, base features, player actions, and the AI's input rows.
## Feature order must match AI/flood_model.py FEATURES exactly.

const SIZE := 32
const N := SIZE * SIZE
enum Kind { ROAD, BUILDING, PARK, LAKE, MARKET }

const LAKE_CENTER := Vector2(5, 26)
const LAKE_RADIUS := 5.0
const MARKET_CENTER := Vector2(21, 9)
const KAVYA_HOME := Vector2i(30, 24)   # both on roads; her route crosses the low ground by the lake
const SCHOOL := Vector2i(6, 18)

## cost in lakh rupees; radius in tiles (square); days = -1 means permanent.
## Balanced with `--sim` playthroughs (2026-12-07): at radius 1 a full budget changed nothing.
const ACTIONS := {
	"desilt": {"name": "Desilt drain", "cost": 2.0, "radius": 2, "days": 3, "color": Color(0.25, 0.55, 1.0)},
	"waste": {"name": "Waste pickup", "cost": 1.0, "radius": 3, "days": 1, "color": Color(1.0, 0.6, 0.15)},
	"garden": {"name": "Rain garden", "cost": 4.0, "radius": 2, "days": -1, "color": Color(0.2, 0.8, 0.35)},
	"paving": {"name": "Permeable paving", "cost": 3.0, "radius": 2, "days": -1, "color": Color(0.7, 0.7, 0.75)},
	"sandbag": {"name": "Sandbags", "cost": 0.5, "radius": 1, "days": 1, "color": Color(0.85, 0.75, 0.5)},
}
const ACTION_ORDER := ["desilt", "waste", "garden", "paving", "sandbag"]

var kind := PackedInt32Array()
var elevation := PackedFloat32Array()   # -1..1, negative = low-lying
var drain := PackedFloat32Array()       # 0..1, 1 = clean drain
var waste := PackedFloat32Array()       # 0..1
var paved := PackedFloat32Array()       # 0..1
var lake_dist := PackedFloat32Array()   # 0..1, 0 = lake edge
var inflow := PackedFloat32Array()      # 0..1
var height := PackedFloat32Array()      # building height (visual only)
var rain := 60.0                        # mm/hr for the current day
var budget := 0.0                       # lakh rupees (each day's allowance is added in begin_day)
var spent_today := 0.0
var lake_surge := 0.0                   # extra inflow near the lake on an overflow day (that day only)
var day := 0                            # index into Days.DAYS
var actions: Array[Dictionary] = []     # {id, x, z, days_left, day}


func _init(seed_value := 7) -> void:
	generate(seed_value)


func idx(x: int, z: int) -> int:
	return z * SIZE + x


func in_bounds(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < SIZE and z < SIZE


func generate(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.06
	for arr in [kind, elevation, drain, waste, paved, lake_dist, inflow, height]:
		arr.resize(N)

	for z in SIZE:
		for x in SIZE:
			var i := idx(x, z)
			var p := Vector2(x, z)
			var dl := p.distance_to(LAKE_CENTER)
			var dm := p.distance_to(MARKET_CENTER)
			# Rolling terrain that bowls down toward the lake, like Bengaluru's valley lakes.
			var e := noise.get_noise_2d(x, z) * 0.8 - clampf(1.0 - dl / 14.0, 0.0, 1.0) * 0.6
			elevation[i] = clampf(e, -1.0, 1.0)
			lake_dist[i] = clampf((dl - LAKE_RADIUS) / 20.0, 0.0, 1.0)

			var k: int
			if dl < LAKE_RADIUS:
				k = Kind.LAKE
			elif x % 6 == 0 or z % 6 == 0:
				k = Kind.ROAD
			elif dm < 4.0:
				k = Kind.MARKET
			elif rng.randf() < 0.12:
				k = Kind.PARK
			else:
				k = Kind.BUILDING
			kind[i] = k

			var near_market := clampf(1.0 - dm / 10.0, 0.0, 1.0)
			match k:
				Kind.LAKE:
					paved[i] = 0.0; drain[i] = 1.0; waste[i] = 0.0; height[i] = 0.0
				Kind.ROAD:
					paved[i] = 0.95
					drain[i] = rng.randf_range(0.55, 0.9)
					waste[i] = clampf(rng.randf_range(0.1, 0.3) + 0.3 * near_market, 0.0, 1.0)
					height[i] = 0.0
				Kind.MARKET:
					paved[i] = 0.95
					drain[i] = rng.randf_range(0.4, 0.6)
					waste[i] = rng.randf_range(0.5, 0.8)
					height[i] = rng.randf_range(0.25, 0.4)
				Kind.PARK:
					paved[i] = 0.15; drain[i] = 0.5; waste[i] = 0.05; height[i] = 0.0
				_:
					paved[i] = rng.randf_range(0.8, 0.95)
					drain[i] = rng.randf_range(0.55, 0.85)
					waste[i] = clampf(rng.randf_range(0.1, 0.25) + 0.2 * near_market, 0.0, 1.0)
					# Mostly 1-3 storey; a few taller apartment blocks.
					height[i] = rng.randf_range(0.9, 1.8) if rng.randf() < 0.12 else rng.randf_range(0.3, 0.9)

	for i in N:
		inflow[i] = clampf(0.7 * pow(1.0 - lake_dist[i], 2.0) + 0.4 * maxf(0.0, -elevation[i]), 0.0, 1.0)


## Copies of the action-affected features with every active action applied.
func effective() -> Dictionary:
	var d := drain.duplicate()
	var w := waste.duplicate()
	var p := paved.duplicate()
	var f := inflow.duplicate()
	if lake_surge > 0.0:
		for i in N:
			f[i] = minf(1.0, f[i] + lake_surge * pow(1.0 - lake_dist[i], 2.0))
	var b := PackedFloat32Array()
	b.resize(N)
	for a in actions:
		var r: int = ACTIONS[a.id].radius
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var x: int = a.x + dx
				var z: int = a.z + dz
				if not in_bounds(x, z):
					continue
				var i := idx(x, z)
				match a.id:
					"desilt": d[i] = minf(1.0, d[i] + 0.5)
					"waste": w[i] = maxf(0.0, w[i] - 0.6)
					"garden":  # soaks rain and the runoff arriving from neighbours
						p[i] = maxf(0.0, p[i] - 0.35)
						f[i] = maxf(0.0, f[i] - 0.25)
					"paving": p[i] = maxf(0.0, p[i] - 0.25)
					"sandbag": b[i] = 1.0
	return {"drain": d, "waste": w, "paved": p, "inflow": f, "barrier": b}


## Rows for the AI service, in AI/flood_model.py FEATURES order.
func feature_rows() -> Array:
	var e := effective()
	var rows := []
	rows.resize(N)
	for i in N:
		rows[i] = [rain, e.drain[i], e.waste[i], e.paved[i], elevation[i], e.inflow[i], lake_dist[i], e.barrier[i]]
	return rows


## Offline fallback: the same physics rule the model was trained on (used only if the AI service is down).
func fallback_risk() -> PackedFloat32Array:
	var e := effective()
	var out := PackedFloat32Array()
	out.resize(N)
	var r := rain / 120.0
	for i in N:
		var eff_drain: float = e.drain[i] * (1.0 - 0.7 * e.waste[i])
		var runoff: float = r * (0.25 + 0.75 * e.paved[i])
		var inflow_eff: float = e.inflow[i] * (1.0 - 0.75 * e.barrier[i])
		var excess: float = runoff + 0.6 * inflow_eff + 0.5 * (1.0 - lake_dist[i]) * r \
			+ 0.35 * -elevation[i] - 0.75 * eff_drain
		out[i] = 1.0 / (1.0 + exp(-6.0 * (excess - 0.45)))  # must match AI/flood_model.py RISK_OFFSET
	return out


## "Reality" for the storm: the training rule plus spatially smooth noise the AI never saw.
## amp is per-day (Day 6 is deliberately far from the training data).
func truth_risk(seed_value: int, amp: float) -> PackedFloat32Array:
	var out := fallback_risk()
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.15
	for i in N:
		out[i] = clampf(out[i] + noise.get_noise_2d(i % SIZE, i / SIZE) * amp * 2.0, 0.0, 1.0)
	return out


func begin_day(d: Dictionary, index: int) -> void:
	day = index
	rain = d.rain
	spent_today = 0.0
	if d.get("budget_cut", false):
		budget *= 0.5
	budget += d.budget
	lake_surge = 0.35 if d.get("lake_overflow", false) else 0.0


## Overnight: temporary actions wear off, the market's waste builds up again.
func end_day() -> void:
	for k in range(actions.size() - 1, -1, -1):
		var a: Dictionary = actions[k]
		if a.days_left > 0:
			a.days_left -= 1
			if a.days_left == 0:
				actions.remove_at(k)
	for i in N:
		if kind[i] == Kind.MARKET or kind[i] == Kind.ROAD:
			var near_market := clampf(1.0 - Vector2(i % SIZE, i / SIZE).distance_to(MARKET_CENTER) / 10.0, 0.0, 1.0)
			waste[i] = minf(1.0, waste[i] + 0.03 + 0.07 * near_market)


## Returns "" on success, otherwise a reason the player can read.
func place(action_id: String, x: int, z: int) -> String:
	if not in_bounds(x, z):
		return "Outside the ward"
	if kind[idx(x, z)] == Kind.LAKE:
		return "Can't build in the lake"
	for a in actions:
		if a.x == x and a.z == z:
			return "Already an action on this tile"
	var cost: float = ACTIONS[action_id].cost
	if cost > budget + 0.001:
		return "Not enough budget (needs Rs %.1fL)" % cost
	budget -= cost
	spent_today += cost
	actions.append({"id": action_id, "x": x, "z": z, "days_left": ACTIONS[action_id].days, "day": day})
	return ""


## Removes today's action on a tile and refunds it. Earlier days' work is already built.
func remove_at(x: int, z: int) -> bool:
	for k in actions.size():
		var a: Dictionary = actions[k]
		if a.x == x and a.z == z and a.day == day:
			budget += ACTIONS[a.id].cost
			spent_today -= ACTIONS[a.id].cost
			actions.remove_at(k)
			return true
	return false
