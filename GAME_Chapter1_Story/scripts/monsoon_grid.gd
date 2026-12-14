extends RefCounted
## Three communicating subcatchments. Each basis map integrates to that branch's
## effective ponding area. Surface volume is stored once, in double precision.
const N := 111
const AREA := 13760.0
const STEP := 0.1
const LABELS := ["Market", "Homes", "School link"]
const INLETS := [Vector2(-12,-4.4),Vector2(4,4.4),Vector2(21,-4.4)]
const SILL := [0.0,0.025,0.065]
const LINKS := [[0,1],[1,2]]
var field := PackedVector3Array()
var texture: ImageTexture
var fraction := [0.4,0.2,0.4]
var volumes := [0.0,0.0,0.0]
var head := Vector3.ZERO
var inlet := [0.97,0.98,0.97]
var pipe := [0.85,0.90,0.85]
var rates := [0.0,0.0,0.0]
var serviced := [false,false,false]
var exchange := [0.0,0.0]
var screen_load := 0.0
var maintenance := false
var percolated := 0.0
var bypass := 0.0
var peak_error := 0.0
var held_peak := 0.0
var step_count := 0

func build() -> void:
	var sum := Vector3.ZERO
	var img := Image.create_empty(N,N,false,Image.FORMAT_RGBAF)
	for row in N:
		for col in N:
			var x := float(2*col-110)
			var z := float(2*row-110)
			# Street corridors, permeable shoulders, northern high ground,
			# and the separate fenced works / excavated basin to the south.
			var avenue := minf(absf(z),absf(absf(z)-18.8)+2.0)
			var lateral := minf(absf(absf(x)-32.4),minf(absf(x-88),absf(x+84)))
			var northern := minf(absf(z+52),absf(z+87))
			var road := minf(minf(avenue,lateral),northern)
			var rim := 1.0-smoothstep(99,110,maxf(absf(x),absf(z)))
			var grade := (1.0-smoothstep(19,35,z+1.6*sin(x*0.135)))*(1.0-0.85*smoothstep(26,94,-z))
			var land := 1.0-smoothstep(3.8,9.0,road+0.72*sin(x*0.41+z*0.16))
			var hollow := 1.06-0.0014*x+0.038*cos(z*0.31)+0.03*sin(x*0.25)
			var base := rim*grade*hollow*lerpf(0.10,1.0,land)
			if z>=34 or (x>=64 and z>=16):
				base = 0.0
			if x>=64:
				base *= 1.0-smoothstep(7,16,z)
			var west := 1.0-smoothstep(-12,1,x)
			var east := smoothstep(7,21,x)
			var w := Vector3(west,1.0-west-east,east)*base
			sum += w
			field.append(w)
	var total := 4.0*(sum.x+sum.y+sum.z)
	for i in 3:
		fraction[i] = 4.0*sum[i]/total
	for i in field.size():
		var w := field[i]*(AREA/total)
		field[i] = w
		img.set_pixel(i%N,floori(float(i)/N),Color(w.x,w.y,w.z,1))
	texture = ImageTexture.create_from_image(img)

func weights(p: Vector3) -> Vector3:
	var x := (p.x+110.0)*0.5
	var z := (p.z+110.0)*0.5
	if x<0 or z<0 or x>=N-1 or z>=N-1:
		return Vector3.ZERO
	var i := floori(z)*N+floori(x)
	var u := x-floorf(x)
	return field[i].lerp(field[i+1],u).lerp(field[i+N].lerp(field[i+N+1],u),z-floorf(z))

func surface(p: Vector3) -> float:
	return weights(p).dot(head)

func reset(amount := 0.0, restored := false) -> void:
	inlet = [0.97,0.98,0.97]
	pipe = [0.85,0.90,0.85]
	serviced = [false,false,false]
	for i in 3:
		volumes[i] = amount*fraction[i]
		rates[i] = 0.0
		if restored:
			repair(i)
	maintenance = false
	screen_load = 0
	percolated = 0
	bypass = 0
	peak_error = 0
	held_peak = 0
	step_count = 0
	exchange = [0.0,0.0]
	refresh()

func repair(i: int) -> void:
	inlet[i] = 0.0
	pipe[i] = 0.0
	serviced[i] = true

func capacity(i: int) -> float:
	return 480.0*fraction[i]*minf(1.0-inlet[i],1.0-pipe[i])

func available() -> float:
	return capacity(0)+capacity(1)+capacity(2)

func remaining() -> float:
	return volumes[0]+volumes[1]+volumes[2]

func refresh() -> void:
	for i in 3:
		head[i] = volumes[i]/(AREA*fraction[i])

func step(rain: float, plant: bool, limit: float, space: float, emergency := false) -> float:
	var old := remaining()
	var losses := 0.0
	var dt := STEP
	step_count += 1
	for i in 3:
		volumes[i] += rain*fraction[i]
		var loss := minf(volumes[i],dt*fraction[i]*[20.0,14.0,24.0][i])
		volumes[i] -= loss
		losses += loss
	percolated += losses
	refresh()
	for k in LINKS.size():
		var a: int = LINKS[k][0]
		var b: int = LINKS[k][1]
		var diff: float = head[a]+SILL[a]-head[b]-SILL[b]
		var q := clampf(diff*220.0*dt,-volumes[b]*0.22,volumes[a]*0.22)
		volumes[a] -= q
		volumes[b] += q
		exchange[k] = q/dt
	if plant and not maintenance:
		# Wash-in at the market and screen fouling follow actual storm load.
		inlet[0] = minf(0.28,inlet[0]+rain*0.000018)
	var demand := 0.0
	for i in 3:
		rates[i] = minf(volumes[i]/dt,capacity(i))
		demand += rates[i]
	var allowed := minf(limit,420.0*(1.0-screen_load)) if plant else 235.0
	var moved := minf(maxf(0.0,space),minf(demand,allowed)*dt)
	if plant:
		held_peak = maxf(held_peak,demand*dt-moved)
		if not maintenance:
			screen_load = minf(0.045,screen_load+moved*0.000003)
	for i in 3:
		rates[i] *= moved/maxf(0.00000001,demand*dt)
		volumes[i] = maxf(0.0,volumes[i]-rates[i]*dt)
		if emergency:
			var pump := minf(volumes[i],dt*180.0*fraction[i])
			volumes[i] -= pump
			bypass += pump
			losses += pump
	if not plant:
		bypass += moved
	refresh()
	peak_error = maxf(peak_error,absf(old+rain-remaining()-moved-losses))
	return moved if plant else 0.0

func nodes() -> Array:
	var result := []
	for i in 3:
		result.append({"branch":LABELS[i],"inlet_xz":[INLETS[i].x,INLETS[i].y],"sill_m":SILL[i],"inlet_blockage":inlet[i],"pipe_blockage":pipe[i],"serviced":serviced[i],"capacity_m3_s":capacity(i),"flow_m3_s":rates[i],"street_m3":volumes[i],"downstream":"inspection chamber → common collector"})
	return result


