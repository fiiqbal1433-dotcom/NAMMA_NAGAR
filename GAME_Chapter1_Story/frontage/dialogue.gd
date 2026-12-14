extends Control
const PREFS="user://frontage.cfg"
var catalog:Dictionary
var audio:=AudioStreamPlayer.new()
var level:=0.
var chapter
const DEFAULT_ROUTE_ARROWS := false
var enabled:=DEFAULT_ROUTE_ARROWS
var volume:=90
var font_size:=18
var record:Dictionary={}
var portrait:Texture2D
var ink
var manual_clock:=0.
var pages:Array=[]
var page_index:=0
var last_size:=Vector2.ZERO

func bind(owner_day):
	chapter=owner_day
	ink=preload("res://frontage/ink.gd").new(self)
	name="Voices"
	z_index=12
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(audio)
	catalog=JSON.parse_string(FileAccess.get_file_as_string("res://frontage/voice/catalog.json"))
	var cfg:=ConfigFile.new()
	if cfg.load(PREFS)==OK:
		enabled=bool(cfg.get_value("hud","arrows",DEFAULT_ROUTE_ARROWS))
		volume=clampi(int(cfg.get_value("hud","voice",90)),0,100)
		font_size=clampi(int(cfg.get_value("hud","type",18)),16,28)
	sync_volume()
	hide()
func sync_volume():
	audio.volume_db=linear_to_db(maxf(volume*.01,.00001))
func persist():
	var cfg:=ConfigFile.new()
	cfg.set_value("hud","arrows",enabled)
	cfg.set_value("hud","voice",volume)
	cfg.set_value("hud","type",font_size)
	cfg.save(PREFS)
	sync_volume()
	last_size=Vector2.ZERO
func silence():
	audio.stop()
	record={}
	level=0.
	hide()
func length_of(line:String)->float:
	return float(catalog[line].duration)+.18 if catalog.has(line) else 0.
func say(line:String):
	silence()
	if not catalog.has(line):return
	record=catalog[line]
	var role:String={"Field Officer":"officer","Municipal Engineer":"engineer","Engineer":"engineer","Raju":"raju","Kavya":"kavya","Elderly resident":"elder","Rescue Commander":"crew","Neighbour":"friend"}.get(record.actor,"man" if record.actor.begins_with("Mr.") else "")
	portrait=null
	if role!="":
		var path:="res://frontage/portraits/"+role+".png"
		if ResourceLoader.exists(path):portrait=load(path)
	audio.stream=load(record.file)
	last_size=Vector2.ZERO
	manual_clock=0.
	audio.play()
	show()
	queue_redraw()
func _process(dt:float):
	if record.is_empty():return
	manual_clock+=dt
	var time:=audio.get_playback_position() if audio.playing else manual_clock
	if time>=float(record.duration) or (not audio.playing and manual_clock>.2):
		silence()
		return
	visible=not chapter._nav.opened and not chapter._map.visible and chapter.stage!="planning"
	var i:=mini(int(time*25),record.mouth.size()-1)
	level=float(record.mouth[i])*.01
	if visible:queue_redraw()
func _draw():
	if record.is_empty() or size.y<2:return
	var scale_ui:=minf(size.y/941.,size.x/1320.)
	var w:=size.x/scale_ui
	var h:=size.y/scale_ui
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	var width:=minf(923.,w-590.)
	var x:=(w-width)*.5
	var left:=x+(135. if portrait else 24.)
	var cap:=x+width-102.-left
	if last_size!=size:
		last_size=size
		pages.clear()
		var rows:PackedStringArray=ink.lines(record.words,cap,font_size)
		for i in range(0,rows.size(),2):pages.append(rows.slice(i,i+2))
	if pages.is_empty():return
	var clock:=audio.get_playback_position() if audio.playing else manual_clock
	page_index=clampi(int(clock*pages.size()/record.duration),0,pages.size()-1)
	var lines:PackedStringArray=pages[page_index]
	var depth:=maxf(81.,53.+lines.size()*(font_size+5))
	var y:=h-(11. if not chapter._cut.is_empty() else 76.)-depth
	var mid:=y+depth*.5
	ink.panel(Rect2(x+26 if portrait else x,y,width-26 if portrait else width,depth),Color(.014,.015,.016,.77),15)
	if portrait:
		var poly:=PackedVector2Array()
		var uv:=PackedVector2Array()
		for p in [Vector2(-52,11),Vector2(-28,-41),Vector2(31,-41),Vector2(50,-14),Vector2(26,41),Vector2(-32,41)]:
			poly.append(Vector2(x+55,mid)+p)
			uv.append(Vector2(.5,.50)+p/106.)
		draw_colored_polygon(poly,Color("242627"))
		draw_colored_polygon(poly,Color.WHITE,uv,portrait)
		poly.append(poly[0])
		draw_polyline(poly,ink.GOLD,2.5,true)
	ink.label(Vector2(left,y+28),record.actor,19,ink.GOLD,true,cap)
	for i in lines.size():
		ink.label(Vector2(left,y+38+font_size+i*(font_size+5)),lines[i],font_size)
	var end:=x+width-50.
	draw_line(Vector2(end-33,mid),Vector2(end+33,mid),Color("8dbbcf"),1.)
	for i in 23:
		var val:float=record.mouth[clampi(int(clock*25)+i-11,0,record.mouth.size()-1)]*.13
		var a:=Vector2(end+(i-11)*2.8,mid)
		draw_line(a-Vector2.UP*val,a+Vector2.UP*val,Color("97dff9"),1.3,true)
	if not chapter._cut.is_empty():ink.label(Vector2(w-165,h-25),"Enter   Skip",16,Color(1,1,1,.85))
