extends Control
## Live ward forecast (model grid, not a geographic survey) and chapter local map.
var street: Node3D
var chapter: Node
var selected := 0
var _elapsed := 0.0
var _style: StyleBoxFlat

func setup(s: Node3D, c: Node) -> void:
	street = s
	chapter = c
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(330, 504)
	_style = _panel()
	hide()

func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _elapsed > 0.20:
		_elapsed = 0.0
		queue_redraw()

func _ink(at: Vector2, words: String, font_size := 13) -> void:
	draw_string(ThemeDB.fallback_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.93,0.96,0.95))

func _risk_color(r: float) -> Color:
	return Color(0.15,0.62,0.49).lerp(Color(0.95,0.73,0.22),r*2.0) if r<0.5 else Color(0.95,0.73,0.22).lerp(Color(0.87,0.23,0.24),(r-0.5)*2.0)

func _draw() -> void:
	if not is_instance_valid(street) or not is_instance_valid(chapter):
		return
	draw_style_box(_style, Rect2(Vector2.ZERO,size))
	_ink(Vector2(12,21),"NAMMA INTELLIGENCE / LIVE MAP",15)
	_ink(Vector2(12,40),"Ward forecast • " + str(street.ai_source),11)
	var cell := minf((size.x-24.0)/32.0,4.0)
	var origin := Vector2(12,48)
	var risks: PackedFloat32Array = street.chapter_risk_grid
	if risks.size()==1024:
		for z in range(32):
			for x in range(32):
				draw_rect(Rect2(origin+Vector2(x,z)*cell,Vector2.ONE*cell),_risk_color(clampf(risks[z*32+x],0.0,1.0)))
		# highlight the portion of the ward explicitly mapped to the original street
		draw_rect(Rect2(origin+Vector2(9,18)*cell,Vector2(5,1)*cell),Color.WHITE,false,1.0)
	else:
		_ink(origin+Vector2(0,20),"Forecast pending",12)
	var legend := origin+Vector2(32*cell+9,12)
	for i in range(3):
		draw_rect(Rect2(legend+Vector2(0,i*18),Vector2(9,9)),_risk_color(float(i)/2.0))
		_ink(legend+Vector2(13,9+i*18),["Low","Med","High"][i],11)
	_ink(Vector2(12,190),"Village • simulated local depth",13)
	var box := Rect2(12,199,size.x-24,145)
	draw_rect(box,Color(0.12,0.22,0.20))
	# Separate schematic of the chapter catchment; not the ward forecast raster.
	for z in range(22):
		for x in range(22):
			var p := Vector3(-105+x*10,0,-105+z*10)
			var d: float = street.water_depth_at(p)
			var color := Color(0.24,0.35,0.30).lerp(Color(0.17,0.47,0.82),clampf(d/1.2,0.0,1.0))
			var step := box.size/Vector2(22,22)
			draw_rect(Rect2(box.position+Vector2(x,z)*step,step+Vector2.ONE*0.1),color)
	var pp: Vector3 = street.player.global_position
	if chapter.stage=="boat_rescue":
		pp = chapter._rescue_boat.global_position
	var uv := Vector2((pp.x+110.0)/220.0,(pp.z+110.0)/220.0)
	if uv.x>=0.0 and uv.x<=1.0 and uv.y>=0.0 and uv.y<=1.0:
		draw_circle(box.position+uv*box.size,3.5,Color(1.0,0.86,0.37))
	var network = chapter.grid
	var cyan := Color("5de9f0")
	var plant := Vector2(72,12)
	var blue := Color("56a2ff")
	var green := Color("75e4a6")
	var red := Color("ff654d")
	var orange := Color("ffba60")
	var route := [Vector2(-42,0),Vector2(88,0),Vector2(88,-27)]
	for i in 2:
		draw_line(_map_at(box,route[i]),_map_at(box,route[i+1]),Color.WHITE,1.3)
	for j in 3:
		var point: Vector2 = network.INLETS[j]
		var chamber := point+Vector2(0,15)
		var loss: float = maxf(network.inlet[j],network.pipe[j])
		var color := red if loss>0.6 else (orange if loss>0.05 else blue)
		draw_line(_map_at(box,point),_map_at(box,chamber),color,2)
		draw_line(_map_at(box,chamber),_map_at(box,plant),cyan if network.rates[j]>0 else Color.GRAY,1.5)
		draw_circle(_map_at(box,point),4,color)
		if j==selected:
			draw_arc(_map_at(box,point),6,0,TAU,20,Color.WHITE,1.2)
		if network.rates[j]>0:
			var end := _map_at(box,chamber.lerp(plant,0.6))
			draw_line(end-Vector2(5,-3),end,cyan,2)
			draw_line(end-Vector2(5,3),end,cyan,2)
	_ink(_map_at(box,Vector2(-88,16)),"+ Shelter",10)
	draw_circle(_map_at(box,Vector2(-42,5)),3,green)
	_ink(_map_at(box,plant),"Works",10)
	_ink(_map_at(box,Vector2(8,76)),"Basin",10)
	if chapter.connected==5:
		draw_polyline(PackedVector2Array([_map_at(box,plant),_map_at(box,Vector2(80,52)),_map_at(box,Vector2(32,52)),_map_at(box,Vector2(-4,75))]),cyan if chapter._treatment_rate>0 else blue,2)
	_ink(Vector2(12,362),"White rescue route • cyan flow • blue open",12)
	_ink(Vector2(12,379),"Amber restricted • red blocked • green shelter",12)
	_ink(Vector2(12,402),"[1–3]  D-0%d  %s   •   %.0f cm at road" % [selected+1,network.LABELS[selected],street.chapter_surface_at(chapter.DRAINS[selected])*100],13)
	_ink(Vector2(12,421),"Grate %.0f%% blocked   •   Pipe %.0f%% blocked" % [100*network.inlet[selected],100*network.pipe[selected]],12)
	_ink(Vector2(12,440),"Flow %.1f / %.1f m³/s   •   Total capacity %.0f" % [network.rates[selected],network.capacity(selected),network.available()],12)
	_ink(Vector2(12,461),"Request trained crew [N]" if chapter.warned and not network.maintenance and chapter.stage=="second_storm" else ("Restored • monitor downstream storage" if network.serviced[selected] else "Inspect after floodwater recedes"),12)
	_ink(Vector2(12,485),"H / Tab close  •  gold dot = player",12)

func _map_at(box: Rect2, p: Vector2) -> Vector2:
	return box.position+(p+Vector2(110,110))*box.size/220.0

func _panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025,0.055,0.065,0.94)
	style.border_color = Color(0.30,0.62,0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	return style
