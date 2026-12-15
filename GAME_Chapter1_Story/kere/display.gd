extends CanvasLayer
# Presets are independent from save slots and from the simulation's update rate.
const PATH="user://kere_display.cfg"
const DIMENSIONS=[Vector2i.ZERO,Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]
const SCALE=[.67,.8,.9,1.,1.15,1.25]
const FPS=[0,30,45,60,90,120,144]
const OPTIONS={
"Preset":["Low","Medium","High","Ultra","Cinematic"],
"Window size":["Current","1280 × 720","1600 × 900","1920 × 1080","2560 × 1440"],
"Display":["Windowed","Fullscreen"],
"Render scale":["67%","80%","90%","100%","115%","125%"],
"VSync":["Off","On"],
"Frame limit":["Unlimited","30","45","60","90","120","144"],
"Anti-aliasing":["Off","FXAA","MSAA 2×","TAA","MSAA 4×"],
"Surface textures":["Economy","Balanced","Sharp"],
"Shadows":["Short","Medium","Long","Extended"],
"Reflections":["Sky","Screen","Detailed screen"],
"Indirect light":["Sky & ambient","Screen-space bounce"],
"Ambient occlusion":["Off","On"],
"Volumetric fog":["Off","On"],
"Trees":["Sparse","Standard","Full"],
"View distance":["Near","Medium","Far","Skyline"],
"Water detail":["Low","Ripples","Foam + depth"],
"Rain & spray":["Reduced","Standard","Dense"],
"Cast animation":["Near","Medium","Far"],
"Motion blur":["Off  ·  unavailable"]}
const TUNING=[
[1,1,0,0,0,0,0,0,0,0,0,0,0],
[3,2,1,1,1,0,1,0,1,1,1,1,1],
[3,3,2,2,2,1,1,1,2,2,2,1,2],
[4,3,2,3,2,1,1,1,2,3,2,2,2],
[5,3,2,3,2,1,1,1,2,3,2,2,2]]
const FIELDS=["Render scale","Anti-aliasing","Surface textures","Shadows","Reflections","Indirect light","Ambient occlusion","Volumetric fog","Trees","View distance","Water detail","Rain & spray","Cast animation"]
var street
var w
var controls:Dictionary={}
var current:Dictionary={}
var edited:Dictionary={}
var overlay:ColorRect
var prompt:PanelContainer
var countdown:Label
var left:=0.
var pause_panel
var previous_size:=Vector2i.ZERO
var previous_mode:=0
var isolated:=false
var reset_clock:=0.
var session_high:=false

func profile(index:int)->Dictionary:
	var v={}
	for key in OPTIONS:v[key]=current.get(key,0)
	if current.is_empty():v["VSync"]=1
	v.Preset=index
	for i in FIELDS.size():v[FIELDS[i]]=TUNING[index][i]
	return v

func init(s):
	street=s
	w=s.detail_world
	isolated=s.day._test_mode or DisplayServer.get_name()=="headless"
	layer=35
	process_mode=Node.PROCESS_MODE_ALWAYS
	current=profile(2)
	var config:=ConfigFile.new()
	if not isolated:
		var valid:=false
		var pending:=false
		if config.load(PATH)==OK:
			var check=config.get_value("graphics","options",{})
			valid=check is Dictionary
			for key in OPTIONS:
				if not valid or not check.has(key) or not check[key] is int or check[key]<0 or check[key]>=OPTIONS[key].size():
					valid=false
					break
			if valid:current=check
			pending=config.get_value("graphics","pending",false)==true
		# A clean install must also detect the adapter, not start at High.
		if pending or not valid or "--auto-graphics" in OS.get_cmdline_user_args():
			current=profile(0 if pending else _auto_gpu_preset())
			current["Window size"]=2 if current.Preset == 2 else 1
			current.Display=0
	if not isolated and "--street-high" in OS.get_cmdline_user_args() and "--safe-graphics" not in OS.get_cmdline_user_args():
		session_high=true
		current=profile(2)
		current["Window size"]=2
		current.Display=0
		print("SESSION HIGH windowed, stored preset retained")
	if "--safe-graphics" in OS.get_cmdline_user_args():
		current=profile(0)
		current.Display=0
		current["Window size"]=1
	build_menu()
	if not isolated:
		save(true)
		reset_clock=6.
	apply(current,not isolated)

func save(pending:bool):
	if isolated or session_high:return
	var cfg:=ConfigFile.new()
	cfg.set_value("graphics","options",current)
	cfg.set_value("graphics","pending",pending)
	if cfg.save(PATH)!=OK:push_warning("Graphics settings could not be saved.")

func apply(v:Dictionary,screen:=false):
	street.set_graphics_profile(v.Preset)
	var view:=get_viewport()
	var env:Environment=street.env
	var forward:=RenderingServer.get_current_rendering_method()=="forward_plus"
	var aa:int=v["Anti-aliasing"]
	view.scaling_3d_scale=SCALE[v["Render scale"]]
	view.use_taa=aa==3 and forward
	view.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if aa==1 or (aa==3 and not forward) else Viewport.SCREEN_SPACE_AA_DISABLED
	view.msaa_3d=Viewport.MSAA_2X if aa==2 else (Viewport.MSAA_4X if aa==4 else Viewport.MSAA_DISABLED)
	env.ssil_enabled=v["Indirect light"]==1 and forward
	env.ssao_enabled=v["Ambient occlusion"]==1 and forward
	env.ssr_enabled=v.Reflections>0 and forward
	env.ssr_max_steps=[52,56,64,84,112][v.Preset] if v.Reflections==2 else 28
	env.volumetric_fog_enabled=v["Volumetric fog"]==1 and forward
	env.glow_intensity=.24
	env.ssao_radius=1.28
	env.ssao_intensity=2.15
	env.ssao_power=1.68
	env.ssil_intensity=1.18
	street._sun.shadow_normal_bias=1.12
	street._sun.shadow_blur=1.13 if v.Shadows>1 else 1.32
	street._sun.directional_shadow_blend_splits=v.Shadows>1
	street._sun.directional_shadow_split_1=.087
	street._sun.directional_shadow_split_2=.215
	street._sun.directional_shadow_split_3=.48
	view.texture_mipmap_bias=-.34 if aa==3 and forward else .0
	env.glow_bloom=.013
	street._sun.directional_shadow_max_distance=[43.,72.,94.,127.][v.Shadows]
	street._sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if v.Shadows>1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for cam in [street.player.camera,street.day._camera]:
		cam.far=[148.,212.,320.,420.][v["View distance"]]
	for m in w.surfaces.values():m.set_shader_parameter("bias",[1.65,.65,0.0][v["Surface textures"]])
	for entry in w.woods:
		var limit:float=[20.,33.,51.][v.Trees]
		entry[0].visibility_range_end=limit
		entry[2].visibility_range_begin=limit
		entry[2].visibility_range_end=[106.,150.,222.][v.Trees]
	for i in w.extra_green.size():
		var show_tree:bool=i%(3-v.Trees)==0
		w.extra_green[i][0].visible=show_tree
		w.extra_green[i][2].visible=show_tree
	w.details=v["Rain & spray"]
	street.rain.amount=[3600,8700,12500][w.details]
	street.water.material_override.set_shader_parameter("detail",v["Water detail"])
	if is_instance_valid(street.day._basin):street.day._basin.material_override.set_shader_parameter("detail",v["Water detail"])
	street.set_meta("cast_detail",v["Cast animation"])
	for rig in get_tree().get_nodes_in_group("kere_cast"):rig.detail=v["Cast animation"]
	if screen:
		Engine.max_fps=FPS[v["Frame limit"]]
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.VSync else DisplayServer.VSYNC_DISABLED)
		var mode:=DisplayServer.WINDOW_MODE_FULLSCREEN if v.Display else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode()!=mode:DisplayServer.window_set_mode(mode)
		if v["Window size"]!=0 and not v.Display:
			var requested:Vector2i=DIMENSIONS[v["Window size"]]
			var desktop:=DisplayServer.screen_get_usable_rect()
			requested=requested.min(desktop.size-Vector2i(32,60))
			DisplayServer.window_set_size(requested)
			DisplayServer.window_set_position(desktop.position+(desktop.size-requested)/2)
	print("KERE RENDER ",OPTIONS.Preset[v.Preset]," scale=",view.scaling_3d_scale," SSAO=",env.ssao_enabled," SSR=",env.ssr_enabled," TAA=",view.use_taa)

func shortcut():
	if left>0:return
	current=profile((current.Preset+1)%5)
	save(true)
	reset_clock=7.
	apply(current)
func button(parent,title:String,action:Callable):
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(155,38)
	parent.add_child(b)
	b.pressed.connect(action)
func heading(parent,s:String,px:int):
	var label:=Label.new()
	label.text=s
	label.add_theme_font_size_override("font_size",px)
	label.modulate=Color("8aead4")
	parent.add_child(label)
	return label

func build_menu():
	overlay=ColorRect.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color=Color("09141ce8")
	var center:=CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box:=VBoxContainer.new()
	center.add_child(box)
	box.add_theme_constant_override("separation",12)
	heading(box,"NAMMA NAGAR    /    Graphics",25)
	heading(box,"Choose a preset first, then adjust individual settings. Window size applies in windowed mode.",15)
	var columns:=HBoxContainer.new()
	box.add_child(columns)
	columns.add_theme_constant_override("separation",32)
	var grid:GridContainer
	for k in OPTIONS:
		if controls.size()%10==0:
			grid=GridContainer.new()
			grid.columns=2
			grid.add_theme_constant_override("h_separation",14)
			grid.add_theme_constant_override("v_separation",7)
			columns.add_child(grid)
		var text:=Label.new()
		text.text=k
		grid.add_child(text)
		var b:=OptionButton.new()
		b.custom_minimum_size=Vector2(194,31)
		grid.add_child(b)
		for item in OPTIONS[k]:b.add_item(item)
		b.disabled=OPTIONS[k].size()==1
		b.item_selected.connect(choose.bind(k))
		controls[k]=b
	heading(box,"Cinematic renders above native resolution. Preview lasts 15 seconds. Esc cancels.",14)
	var row:=HBoxContainer.new()
	box.add_child(row)
	button(row,"Back",back)
	button(row,"Preview",preview)
	prompt=PanelContainer.new()
	add_child(prompt)
	prompt.add_theme_stylebox_override("panel",street._hud_panel_style())
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	prompt.position.y=42
	var col:=VBoxContainer.new()
	prompt.add_child(col)
	countdown=heading(col,"Keep these graphics settings?",19)
	var bar:=HBoxContainer.new()
	col.add_child(bar)
	button(bar,"Keep settings",confirm)
	button(bar,"Restore previous",revert)
	overlay.hide()
	prompt.hide()

func choose(index:int,key:String):
	edited[key]=index
	if key=="Preset":
		for k in FIELDS:edited[k]=profile(index)[k]
		refresh()
func refresh():
	for k in controls:controls[k].select(edited[k])
func open(panel):
	pause_panel=panel
	panel.hide()
	edited=current.duplicate()
	refresh()
	overlay.show()
func back():
	overlay.hide()
	pause_panel.show()
func preview():
	previous_mode=DisplayServer.window_get_mode()
	previous_size=DisplayServer.window_get_size()
	overlay.hide()
	save(true)
	reset_clock=0.
	left=15.
	apply(edited,true)
	prompt.show()
	prompt.set_deferred("position",Vector2((get_viewport().get_visible_rect().size.x-356)/2.,38))
func revert():
	left=0.
	prompt.hide()
	apply(current,true)
	DisplayServer.window_set_mode(previous_mode)
	if previous_mode==DisplayServer.WINDOW_MODE_WINDOWED:DisplayServer.window_set_size(previous_size)
	save(false)
	overlay.show()
func confirm():
	left=0.
	current=edited.duplicate()
	session_high=false
	prompt.hide()
	save(false)
	back()
func _process(dt:float):
	if reset_clock>0.:
		reset_clock-=dt
		if reset_clock<=0.:save(false)
	if left>0:
		left-=dt
		countdown.text="Keep these graphics settings?   %d s"%ceili(left)
		if left<=0:revert()
func _input(e:InputEvent):
	if not (overlay.visible or prompt.visible):return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_P,KEY_ESCAPE]:
			if prompt.visible:revert()
			else:back()
			get_viewport().set_input_as_handled()
		elif e.keycode in [KEY_F6,KEY_F9,KEY_M,KEY_H,KEY_E,KEY_F,KEY_B]:
			get_viewport().set_input_as_handled()


# Intel-oriented initial quality tiers; user overrides remain available.
# Use adapter capabilities as a generic fallback rather than vendor-specific tuning.
static func preset_for_adapter(gpu_name:String,kind:int) -> int:
	var gpu:=gpu_name.to_lower().replace("(r)","").replace("(tm)","")
	if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return 2
	if "uhd" in gpu or "hd graphics" in gpu:
		return 0
	if "arc" in gpu and "140" in gpu:
		return 2
	if "arc" in gpu or ("iris" in gpu and "xe" in gpu):
		return 1
	if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return 1
	return 0

func _auto_gpu_preset() -> int:
	var gpu:=RenderingServer.get_video_adapter_name()
	var selected:=preset_for_adapter(gpu,RenderingServer.get_video_adapter_type())
	print("AUTO_GRAPHICS GPU=",gpu," preset=",selected)
	return selected
