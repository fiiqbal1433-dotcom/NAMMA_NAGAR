extends RefCounted
# Reserve the curb, rescue lanes, curb cuts, pedestrian paths and service gates.
var kit
var crowns:=0
func roadside(detail):
	kit=detail
	var tree_mesh:Mesh=preload("res://kere/light/island_tree_02.res")
	var bounds:=tree_mesh.get_aabb()
	var rng:=RandomNumberGenerator.new()
	rng.seed=17191
	for side in [-1.,1.]:
		var east:bool=side>0
		var spots:Array=[-71.,-53.,-36.,-20.,-10.2,3.,13.2,31.,46.,60.,77.,99.] if east else [-75.,-57.,-44.,-28.,-13.,-.9,10.9,19.1,36.,50.,64.,80.,100.]
		for x in spots:
			var pos:=Vector3(x,.252,side*5.98)
			var near_trees:=false
			for entry in kit.woods:
				if entry[0].global_position.distance_to(pos)<3.6:near_trees=true
			if near_trees:continue
			var mult:=rng.randf_range(6.8,9.25)/(bounds.size.y*1.51)
			var id:=crowns*4+2
			kit.plant_tree(kit,pos-Vector3.UP*bounds.position.y*mult*1.51,mult,id)
			var mesh:MeshInstance3D=kit.woods.back()[0]
			mesh.rotation.y=rng.randf_range(-PI,PI)
			mesh.scale.x*=1.10
			mesh.scale.z*=1.03
			crowns+=1
			if crowns%3==0:kit.extra_green.append(kit.woods.back())
			var base:=Transform3D(Basis.IDENTITY,pos)
			kit.inst(base,Vector3.ZERO,Vector3(.75,.035,.69),"504635")
			for i in [-1.,1.]:
				kit.inst(base,Vector3(i*.41,.028,0),Vector3(.075,.067,.86),"948575")
				kit.inst(base,Vector3(0,.028,.38*i),Vector3(.764,.067,.08),"948575")
			solid(pos,.19,2.73)
		for x in ([-51.,-18.,6.,28.,55.,79.] if east else [-69.,-35.,-9.,15.8,39.,73.]):
			waste_bin(Vector3(x,.25,side*6.19),PI if east else 0.)
		for i in 490:
			var x:=rng.randf_range(-79,84)
			var curb:=rng.randf()
			var z:=rng.randf_range(4.48,6.42) if curb>.44 else rng.randf_range(2.93,3.53)
			var pos:=Vector3(x,.265 if curb>.44 else .039,side*z)
			var t:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)),pos)
			var tint:String=["96622b","987235","6d592d","ae873d","968a45"][i%5]
			var span:=rng.randf_range(.059,.129)
			for j in [-1.,1.]:
				var tilt:=t*Transform3D(Basis(Vector3.RIGHT,j*.23),Vector3(0,.005,-.009*j))
				kit.inst(tilt,Vector3.ZERO,Vector3(span,.003,.023),tint)
		for x in [-48.,-27.,-2.,15.,34.,58.]:
			var base:=Transform3D(Basis.IDENTITY,Vector3(x,.041,3.29*side))
			kit.inst(base,Vector3.ZERO,Vector3(.795,.017,.377),"242627")
			for k in 13:kit.inst(base,Vector3(-.369+k*.061,.012,0),Vector3(.034,.012,.332),"55666b")
			for k in [-1.,1.]:kit.inst(base,Vector3(0,.018,k*.15),Vector3(.79,.019,.036),"374049")
	print("AVENUE mature trees ",crowns," mesh bounds ",bounds)
func solid(pos:Vector3,r:float,h:float):
	var root:=StaticBody3D.new()
	root.name="FootpathFurniture"
	root.position=pos+Vector3.UP*h*.5
	var collider:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.height=h
	shape.radius=r
	collider.shape=shape
	root.add_child(collider)
	kit.add_child(root)
func waste_bin(at:Vector3,yaw:float):
	var t:=Transform3D(Basis(Vector3.UP,yaw),at)
	var body:="355944"
	var cap:="537546"
	var trim:="283538"
	for i in 6:
		var span:=.458+i*.012
		kit.inst(t,Vector3(0,.182+i*.137,0),Vector3(span,.138,span*.94),body)
	for j in [-1.,1.]:
		kit.inst(t,Vector3(.195*j,.52,.243),Vector3(.023,.661,.034),body)
		kit.inst(t,Vector3(j*.254,.11,-.177),Vector3(.096,.206,.137),trim)
		kit.inst(t,Vector3(.21*j,.979,-.241),Vector3(.044,.093,.093),trim)
	kit.inst(t,Vector3(0,.88,0),Vector3(.57,.049,.544),trim)
	kit.inst(t,Vector3(0,.932,0),Vector3(.58,.056,.552),cap)
	kit.inst(t,Vector3(0,.968,-.018),Vector3(.46,.037,.418),cap)
	kit.inst(t,Vector3(0,.992,-.252),Vector3(.416,.032,.04),trim)
	kit.inst(t,Vector3(0,.681,.257),Vector3(.159,.124,.014),"c7b298")
	for i in 3:kit.inst(t,Vector3(0,.647+i*.03,.266),Vector3(.11,.013,.008),body)
	solid(at,.288,.98)
func facade(d,t:Transform3D,w:float,h:float,id:int):
	if w<5.8 or h<5.8:return
	var graphite:="374049"
	var concrete:="ccbead"
	var edge:=w*.459
	var sign_:=1. if id%2==0 else -1.
	var pipe:=Vector3(-sign_*edge,0.,3.754)
	d.inst(t,pipe+Vector3.UP*(h*.5),Vector3(.093,h,.093),concrete,true)
	for i in ceili(h*.66):
		d.inst(t,pipe+Vector3.UP*(.33+i*1.44),Vector3(.127,.041,.127),graphite,true)
	var floor_y:=3.42 if h>9. else 3.16
	for i in (3 if h>9. else 1):
		var base:=Vector3(sign_*(edge-.43),floor_y+1.28+i*2.59,3.876)
		if (id+i)%3!=2:
			d.inst(t,base,Vector3(.796,.488,.382),"c7b298")
			d.inst(t,base+Vector3(0.,0.,.193),Vector3(.696,.402,.022),graphite)
			for j in 8:d.inst(t,base+Vector3(.02,j*.045-.158,.214),Vector3(.65,.017,.026),concrete)
			for j in [-1.,1.]:d.inst(t,base+Vector3(.25*j,-.264,0.),Vector3(.063,.048,.465),graphite)
			d.inst(t,base+Vector3(.41,.28,0.),Vector3(.042,.82,.049),graphite)
		for k in [-1.,1.]:
			var frame:=Vector3((2.17 if h>9. else w*.226)*k,floor_y+i*2.59+.96,3.723)
			var half:=1.11 if h>9. else .71
			for j in [-1.,1.]:
				d.inst(t,frame+Vector3(j*half,0,0),Vector3(.078,1.474,.114),"948575")
				d.inst(t,frame+Vector3(0,.737*j,0),Vector3(2.*half+.151,.089,.169),concrete)
			d.inst(t,frame+Vector3(0,.045,.021),Vector3(2.*half,.032,.058),graphite)
	if h<9.:
		var t2:=t*Transform3D(Basis.IDENTITY,Vector3(-w*.19+1.19,1.47,3.79))
		d.inst(t2,Vector3.ZERO,Vector3(.362,.197,.065),"594533")
		for i in 3:d.inst(t2,Vector3(-.078+.077*i,0,.039),Vector3(.027,.104,.01),"c7b298")
func fittings(d,r):
	var fan:=Vector3(-1.88,2.92,-.32)
	d.disc(r,fan+Vector3.UP*.225,.034,.445,"534738")
	d.disc(r,fan,.168,.125,"836945")
	for i in 3:
		var angle:=TAU*i/3.
		var blade=d.piece(r,fan+Vector3.RIGHT.rotated(Vector3.UP,angle)*.553,Vector3(.824,.032,.18),"5e4936")
		blade.rotation=Vector3(.09,angle,0)
	for x in [-1.16,1.16]:
		d.piece(r,Vector3(x,1.32,3.342),Vector3(.204,.126,.064),"e0ceb7")
		for i in 3:d.piece(r,Vector3(x-.064+.064*i,1.32,3.301),Vector3(.044,.076,.018),"958778")
	var chair:=Vector3(3.13,0.,1.93)
	for x in [-.239,.239]:
		for z in [-.234,.234]:d.piece(r,chair+Vector3(x,.226,z),Vector3(.051,.462,.051),"684c32")
		d.piece(r,chair+Vector3(x,.693,.235),Vector3(.053,.496,.053),"684c32")
	d.piece(r,chair+Vector3.UP*.472,Vector3(.565,.083,.524),"976853")
	for i in 4:d.piece(r,chair+Vector3(0,.608+i*.092,.242),Vector3(.49,.061,.036),"705137")
	d.disc(r,Vector3(3.19,1.082,-1.906),.14,.013,"d4bba6")
	d.piece(r,Vector3(2.757,1.207,-1.975),Vector3(.109,.012,.041),"d4bba6")
