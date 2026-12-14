extends SceneTree
const Grid := preload("res://scripts/monsoon_grid.gd")
func _initialize() -> void:
	var g := Grid.new()
	g.build()
	print(g.fraction)
	g.reset(g.AREA)
	for p in [Vector3(-40,0,0),Vector3(80,0,0),Vector3(-66,0,-46),Vector3(-40,0,18.8),Vector3(88,0,-26),Vector3(22,0,4.6),Vector3(-26,0,4.6)]:
		print(p," ",g.surface(p))
	var total := 0.0
	for z in range(-110,110,2):
		for x in range(-110,110,2):
			total += 4*g.surface(Vector3(x,0,z))
	assert(absf(total-g.AREA)<0.05)
	g.reset()
	g.volumes[0]=500
	g.step(0.0,true,0,100)
	assert(g.volumes[1]>0 and g.peak_error<0.00001)
	g.reset(100,true)
	g.pipe[0]=1.0
	assert(g.step(0.0,true,400,0)==0.0)
	g.step(0.0,true,400,100)
	assert(g.rates[0]==0.0)
	var pool: float = g.volumes[0]
	g.repair(0)
	g.step(0.0,true,400,100)
	assert(g.rates[0]>0 and g.volumes[0]<pool)
	for mode in 4:
		g.reset(0,mode>0)
		var b := 0.0
		var peak := 0.0
		var capacity: float = [0,7500,10500,13500][mode]
		var out := 0.0
		for i in 420:
			var t := (i+0.5)*0.1
			var rain := 51.0*smoothstep(0,8,t)*(1.0-smoothstep(30,42,t))
			var release := minf(1.8,b)
			b -= release
			var spill := minf(9,maxf(0,b-capacity*0.95))
			b -= spill
			out += release+spill
			b += g.step(rain,mode>0,[0,300,380,460][mode],capacity-b if mode>0 else INF)
			assert(b<=capacity+0.001)
			peak = maxf(peak,g.remaining()/g.AREA)
		print(mode," peak ",peak," retained ",b," residual ",g.remaining()," levels ",g.head)
		assert(absf(16320-g.remaining()-b-g.bypass-g.percolated-out)<0.05)
		assert(g.peak_error<0.000001)
		if mode==0:
			for i in range(-48,91):
				assert(g.surface(Vector3(i,0,0))>0.3)
			for i in range(-33,0):
				assert(g.surface(Vector3(88,0,i))>0.3)
	print("GRID PASS")
	quit()


