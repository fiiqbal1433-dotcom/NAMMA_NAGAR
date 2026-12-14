extends RefCounted
# The street centre lines define connectivity. Physics and the live flood
# field validate each candidate segment before it reaches the HUD.
var street
var day
var net:=AStar2D.new()
var ids:Dictionary={}
var lane_segments:Array=[]
var checked:Dictionary={}
var mode:=""
var ignore:Array[RID]=[]
var space:PhysicsDirectSpaceState3D
var locks:=[]
var blocked_gate:=-1
var probe:=PhysicsRayQueryParameters3D.new()
var caches:Dictionary={}
func point(p:Vector2)->int:
	var key:Vector2=p.snapped(Vector2(.01,.01))
	if not ids.has(key):
		var id:=ids.size()
		ids[key]=id
		net.add_point(id,p)
	return ids[key]
func span(a:Vector2,b:Vector2):
	var prev:=point(a)
	var steps:=ceili(a.distance_to(b)/3.7)
	for i in range(1,steps+1):
		var k:=point(a.lerp(b,float(i)/steps))
		if k!=prev:net.connect_points(prev,k)
		prev=k
func line(a:Vector2,b:Vector2,show:=true):
	if show:lane_segments.append([a,b])
	span(a,b)
func chain(knots:Array,horizontal:bool,fixed:float,show:=true):
	for i in range(1,knots.size()):
		line(Vector2(knots[i-1],fixed) if horizontal else Vector2(fixed,knots[i-1]),Vector2(knots[i],fixed) if horizontal else Vector2(fixed,knots[i]),show)
func build(kind:String):
	mode=kind
	ids.clear()
	net.clear()
	lane_segments.clear()
	var main:=[-103.,-84.,-62.,-42.,-32.4,-26.,-18.4,-16.,-13.6,-12.,-6.,-4.5,0.,2.6,5.,7.4,8.,21.,22.,25.,32.4,42.,54.,67.,88.,105.]
	chain(main,true,0.)
	chain([-85.,-52.,-43.,-27.,-22.,-13.,0.],false,88.)
	chain([-65.,-18.8,0.,30.,65.],false,-84.)
	chain([0.,12.,29.,30.,35.6,38.5,41.4,43.,55.,60.,77.,83.2,86.,88.],false,67.)
	chain([-4.5,67.],true,88.)
	chain([67.,72.,76.],true,12.)
	chain([-4.5,67.],true,30.)
	chain([30.,63.,75.,88.],false,-4.5)
	for x in [-32.4,32.4]:
		chain([-100.,-87.,-52.,-18.8,0.],false,x)
	for z in [-87.,-52.]:
		chain([-63.,-32.4,32.4,63.],true,z)
	if mode=="boat":return
	line(Vector2(88,0),Vector2(97.75,11.6))
	if mode=="drive":return
	chain([29.,42.,43.,55.],false,76.)
	for z in [43.,55.]:line(Vector2(67,z),Vector2(76,z))
	for z in [-4.95,4.95]:
		chain(main,true,z,false)
		for x in main:
			if absf(x)<98:line(Vector2(x,0),Vector2(x,z),false)
	for x in [-58.,-32.4,-13.]:
		chain([40.,66.,94.],false,x,false)
	for z in [40.,66.,94.]:chain([-58.,-32.4,-13.],true,z,false)
	line(Vector2(-13,66),Vector2(-4.5,66),false)
	line(Vector2(-4.5,66),Vector2(-4.5,63),false)
func begin(s,c):
	street=s
	day=c
	var kind:="boat" if c.stage=="boat_rescue" else ("drive" if c._driving else "walk")
	if mode!=kind:build(kind)
	space=s.get_world_3d().direct_space_state
	ignore=[s.player.get_rid()]
	if kind=="drive":ignore.append(c._active.body.get_rid())
	if kind=="boat":ignore.append(c._rescue_boat.get_rid())
	probe.exclude=ignore
	probe.collision_mask=3
	probe.hit_from_inside=true
	checked.clear()
	locks.clear()
	if kind!="boat":
		for i in 2:
			if not day._gate_is_open(i):locks.append(38.5 if i==0 else 86.)
func clear(a:Vector2,b:Vector2)->bool:
	if a.distance_squared_to(b)<.0001:return true
	var key:=Vector4(a.x,a.y,b.x,b.y)
	if checked.has(key):return checked[key]
	var ok:=inspect(a,b)
	checked[key]=ok
	checked[Vector4(b.x,b.y,a.x,a.y)]=ok
	return ok
func inspect(a:Vector2,b:Vector2)->bool:
	var dist:=a.distance_to(b)
	var dir:=(b-a)/dist
	if mode!="boat":
		var height:=32. if day.stage=="rescue_house" else 0.
		for z in locks:
			if (a.y-z)*(b.y-z)<=0 and absf(dir.y)>.001 and absf(a.x+dir.x*(z-a.y)/dir.y-67.)<3.65:return false
		var delta:=dir.orthogonal()*(.83 if mode=="drive" else .19)
		for bias in [Vector2.ZERO,delta,-delta]:
			var off:Vector2=bias
			probe.from=Vector3(a.x+off.x,height+.81,a.y+off.y)
			probe.to=Vector3(b.x+off.x,height+.81,b.y+off.y)
			if not space.intersect_ray(probe).is_empty():return false
		if height>0:return true
	var count:=maxi(1,ceili(dist/1.35))
	for i in range(count+1):
		var q:=a.lerp(b,float(i)/count)
		var at:=Vector3(q.x,0,q.y)
		if mode=="boat":
			if day._sites.size()==5:
				for j in 2:
					var dx:float=absf(q.x-day.RESCUE_BLOCKS[j].x)
					if not day._sites[3+j].done and Vector2(dx,maxf(0.,absf(q.y)-2.9)).length()<2.02:return false
			if day._hull_sample(at,atan2(dir.x,dir.y),true).w<.19+.013*day.order.size():return false
		elif street.water_level>.01:
			var depth:float=street.water_depth_at(at)
			if depth>(.28 if mode=="drive" else .59):return false
		if q.x>1.95 and q.x<62.1 and q.y>35. and q.y<85.:return false
	return true
func dist(path:PackedVector2Array)->float:
	var total:=0.
	for i in range(1,path.size()):total+=path[i-1].distance_to(path[i])
	return total
func solve(start:Vector2,goal:Vector2,reach:float)->PackedVector2Array:
	var path:=PackedVector2Array()
	blocked_gate=-1
	var gap:=start.distance_to(goal)
	if gap<=reach:return PackedVector2Array([start])
	var end:=goal.move_toward(start,minf(reach,.76))
	if gap<12. and mode!="drive" and clear(start,end):return PackedVector2Array([start,end])
	if day.stage=="rescue_house":
		var bend:=Vector2(start.x,end.y)
		if clear(start,bend) and clear(bend,end):return PackedVector2Array([start,bend,end])
		return path
	var id:=ids.size()
	var finish:=id+1
	net.add_point(id,start)
	net.add_point(finish,goal)
	var starts:Array=[]
	var ends:Array=[]
	for idx in id:
		var q:=net.get_point_position(idx)
		var d1:=start.distance_squared_to(q)
		var d2:=goal.distance_squared_to(q)
		if d1<169.:starts.append(Vector2(d1,idx))
		if d2<maxf(100.,reach*reach):ends.append(Vector2(d2,idx))
	starts.sort()
	ends.sort()
	for pair in starts.slice(0,8):
		net.connect_points(id,int(pair.y))
	for pair in ends.slice(0,8):
		if mode=="drive" and pair.x>reach*reach:continue
		net.connect_points(finish,int(pair.y))
	var rejected:Array=[]
	for attempt in 28:
		var route:=net.get_id_path(id,finish)
		if route.is_empty():break
		var valid:=true
		var previous:=start
		path=PackedVector2Array([start])
		for j in range(1,route.size()):
			var next:=net.get_point_position(route[j])
			if route[j]==finish:
				next=goal.move_toward(previous,reach)
			if not clear(previous,next):
				valid=false
				net.disconnect_points(route[j-1],route[j])
				rejected.append([route[j-1],route[j]])
				break
			if previous.distance_squared_to(next)>.01:path.append(next)
			previous=next
		if valid:break
		path.clear()
	for edge in rejected:net.connect_points(edge[0],edge[1])
	net.remove_point(id)
	net.remove_point(finish)
	return path
func plan(start:Vector2,goal:Vector2,reach:float)->PackedVector2Array:
	var route:=solve(start,goal,reach)
	if not route.is_empty() or mode=="boat":return route
	var inside:=start.x>63. and start.x<98. and start.y>22.9 and start.y<86. and (start.y>=38.5 or start.x>73.5)
	var yard:=goal.x>63. and goal.x<98. and goal.y>22.9 and goal.y<86. and (goal.y>=38.5 or goal.x>73.5)
	if inside==yard:return route
	var best:=INF
	var index:=-1
	for z in locks:
		var gate:=Vector2(67,z+(-1 if z<50 else 1)*(1 if not inside else -1)*2.65)
		var candidate:=solve(start,gate,.32)
		if candidate.is_empty():continue
		if dist(candidate)<best:
			route=candidate
			best=dist(route)
			index=0 if z<50 else 1
	blocked_gate=index
	return route
