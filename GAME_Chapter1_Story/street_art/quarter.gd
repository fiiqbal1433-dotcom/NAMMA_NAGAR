extends "res://scripts/street.gd"

const FRONT := preload("res://street_art/frontage.gdshader")
const WEATHER := preload("res://street_art/weather.png")
const STONE := preload("res://street_art/pavers.png")
const TAR := preload("res://street_art/asphalt.png")
const PAINT := [Color("#e5c39f"),Color("#b8c8c0"),Color("#cda797"),Color("#d4ccb6"),Color("#bdc4cd")]
var detail_world
var menu
var _fronts: Dictionary = {}
var _fabric: Dictionary = {}

func set_graphics_profile(index: int) -> void:
	super.set_graphics_profile(index)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if index == 0 else Viewport.SCREEN_SPACE_AA_DISABLED

func chapter_visual_light(k: float) -> void:
	super.chapter_visual_light(k)
	var rain_mix := clampf(k,0.0,1.0)
	_sun.rotation_degrees = Vector3(-38,52,0)
	_sun.light_color = Color("#ffe3c1").lerp(Color("#b8c6dc"),rain_mix)
	env.ambient_light_color = Color("#aabbd1").lerp(Color("#8c9ab2"),rain_mix)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=.73
	env.ambient_light_energy = lerpf(.545,.88,rain_mix)
	env.volumetric_fog_density=lerpf(.00031,.0058,rain_mix)
	env.tonemap_exposure = lerpf(1.12,1.27,rain_mix)
	env.adjustment_contrast = lerpf(1.095,1.062,rain_mix)
	env.adjustment_saturation = lerpf(.91,.84,rain_mix)
	env.fog_density = lerpf(0.00155,0.011,rain_mix)
	env.fog_light_color = Color("#b9bbbc").lerp(Color("#505e70"),rain_mix)
	_sky_mat.set_shader_parameter("cover",lerpf(0.41,0.92,rain_mix))
	_sky_mat.set_shader_parameter("horizon_color",Color("#c8d3dd").lerp(Color("#596471"),rain_mix))

func _ready() -> void:
	super._ready()
	if not chapter_mode or _bellandur_art == null or player == null:
		return
	_sky_mat.shader=preload("res://kere/light/monsoon.gdshader")
	_sky_mat.set_shader_parameter("fair",preload("res://kere/light/afternoon.res"))
	_sky_mat.set_shader_parameter("cloud",preload("res://kere/light/overcast.res"))
	env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_sky_affect=.19
	env.volumetric_fog_sky_affect=.11
	chapter_visual_light(clampf((1.15-sun_base)/.95,0.,1.))
	var north := preload("res://district/north.gd").new()
	add_child(north)
	north.build(self)
	north.batch(self)
	var road := _bellandur_art.urban_surface("asphalt_source")
	road.albedo_texture = TAR
	road.uv1_scale = Vector3.ONE * 0.19
	var path := _bellandur_art.urban_surface("concrete_source")
	path.albedo_texture = STONE
	path.uv1_scale = Vector3.ONE * 0.29
	var facades: Dictionary = {}
	for key in ["house","shop","apartment"]:
		facades[_bellandur_art.assets[key]["mesh"]] = key
	for child in find_children("*","MeshInstance3D",true,false):
		var mesh_node := child as MeshInstance3D
		if facades.has(mesh_node.mesh):
			_finish_front(mesh_node)
		elif String(mesh_node.name) == "CompactChamferedChassis":
			var body_paint := mesh_node.get_active_material(0) as StandardMaterial3D
			if body_paint != null:
				var enamel := body_paint.duplicate() as StandardMaterial3D
				enamel.clearcoat_enabled = true
				enamel.clearcoat = 0.72
				enamel.clearcoat_roughness = 0.18
				mesh_node.material_override = enamel
		elif String(mesh_node.name).begins_with("player_"):
			_finish_uniform(mesh_node)
	detail_world=preload("res://kere/quarter_detail.gd").new()
	add_child(detail_world)
	detail_world.build(self)
	menu=preload("res://kere/display.gd").new()
	add_child(menu)
	menu.init(self)
	print("STREET_ART_READY district_materials=",detail_world.surfaces.size()," uniform_materials=",_fabric.size())

func _finish_front(node: MeshInstance3D) -> void:
	var paint_id := posmod(roundi(node.global_position.x*1.73 + node.global_position.z*0.77),PAINT.size())
	for i in node.mesh.get_surface_count():
		var src := node.get_active_material(i) as BaseMaterial3D
		if src == null or src.albedo_texture == null or src.normal_texture == null or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key := "%s:%d" % [src.get_instance_id(),paint_id]
		if not _fronts.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = FRONT
			mat.set_shader_parameter("atlas",src.albedo_texture)
			mat.set_shader_parameter("normals",src.normal_texture)
			mat.set_shader_parameter("weather",WEATHER)
			mat.set_shader_parameter("pigment",PAINT[paint_id])
			_fronts[key] = mat
		node.set_surface_override_material(i,_fronts[key])

func _finish_uniform(node: MeshInstance3D) -> void:
	if node.mesh == null:
		return
	var part := String(node.name)
	if not ("pants" in part or "shirt" in part or "boot" in part or "vest_mesh" in part or "helmet_mesh" in part):
		return
	for i in node.mesh.get_surface_count():
		var src := node.get_active_material(i) as StandardMaterial3D
		if src == null:
			continue
		if not _fabric.has(src):
			var mat := src.duplicate() as StandardMaterial3D
			mat.albedo_color = src.albedo_color.darkened(0.07)
			mat.roughness = 0.88
			if "helmet" in part:
				mat.roughness = 0.39
			else:
				mat.detail_enabled = true
				mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				mat.detail_albedo = preload("res://street_art/canvas.png")
				mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
				mat.uv2_triplanar = true
				mat.uv2_scale = Vector3.ONE * 4.0
			_fabric[src] = mat
		node.set_surface_override_material(i,_fabric[src])

