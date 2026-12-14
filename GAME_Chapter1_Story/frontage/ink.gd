extends RefCounted
const GOLD := Color("ffd132")
const PAPER := Color("f9f9f8")
const SHADE := Color(.015,.019,.021,.79)
var canvas:Control
var font:=ThemeDB.fallback_font
var bold:=FontVariation.new()
func _init(node:Control):
	canvas=node
	bold.base_font=font
	bold.variation_embolden=.65
func panel(box:Rect2,fill:=SHADE,r:=13,border:=Color(1,1,1,.12)):
	var b:=StyleBoxFlat.new()
	b.bg_color=fill
	b.set_corner_radius_all(r)
	b.set_border_width_all(1)
	b.border_color=border
	canvas.draw_style_box(b,box)
func label(p:Vector2,s:String,px:int,c:=PAPER,heavy:=false,w:float=-1,align:=HORIZONTAL_ALIGNMENT_LEFT):
	var f:Font=bold if heavy else font
	canvas.draw_string(f,p+Vector2(1,2),s,align,w,px,Color(0,0,0,c.a*.6))
	canvas.draw_string(f,p,s,align,w,px,c)
func diamond(p:Vector2,r:float):
	var a:=PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r,p+Vector2.UP*r])
	canvas.draw_colored_polygon(a.slice(0,4),Color(0,0,0,.68))
	canvas.draw_polyline(a,Color(0,0,0,.5),r*.34,true)
	canvas.draw_polyline(a,GOLD,r*.205,true)
	canvas.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r*.47,p+Vector2.RIGHT*r*.44,p+Vector2.DOWN*r*.47,p+Vector2.LEFT*r*.44]),GOLD)
func lines(s:String,w:float,px:int)->PackedStringArray:
	var out:=PackedStringArray()
	var row:=""
	for word in s.split(" ",false):
		if not row.is_empty() and font.get_string_size(row+" "+word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:
			out.append(row)
			row=""
		row=(row+" "+word).strip_edges()
	if row!="":out.append(row)
	return out
