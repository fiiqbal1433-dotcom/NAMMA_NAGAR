extends SceneTree
# Run: godot --headless --path GAME_Chapter1_Story --script res://tools/check_graphics.gd
const GraphicsSettings=preload("res://kere/display.gd")

func _initialize() -> void:
	var cases=[
		["Intel(R) UHD Graphics",RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,0],
		["Intel(R) HD Graphics 620",RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,0],
		["Intel(R) Iris(R) Xe Graphics",RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,1],
		["Intel(R) Arc(TM) Graphics",RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,1],
		["Intel(R) Arc(TM) 140V GPU",RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,2],
		["Intel(R) Arc(TM) A770 Graphics",RenderingDevice.DEVICE_TYPE_DISCRETE_GPU,2],
		["Generic integrated GPU",RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,1],
		["Generic discrete GPU",RenderingDevice.DEVICE_TYPE_DISCRETE_GPU,2],
		["Unknown adapter",RenderingDevice.DEVICE_TYPE_OTHER,0]
	]
	var failures:=0
	for entry in cases:
		var actual:=GraphicsSettings.preset_for_adapter(str(entry[0]),int(entry[1]))
		if actual!=int(entry[2]):
			push_error("%s: expected %d, got %d"%[entry[0],entry[2],actual])
			failures+=1
	print("GRAPHICS PRESET CHECK: ",cases.size()-failures,"/",cases.size()," passed")
	quit(0 if failures==0 else 1)
