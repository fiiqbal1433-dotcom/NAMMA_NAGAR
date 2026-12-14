extends Node
## Run only after the existing headless chapter assertions finish.
func _quiesce(node: Node) -> void:
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
		node.stop()
		node.stream = null
	if node is GPUParticles3D or node is CPUParticles3D:
		node.emitting = false
	for child in node.get_children():
		_quiesce(child)

func finish(code: int) -> void:
	var tree := get_tree()
	var scene := tree.current_scene
	if not is_instance_valid(scene):
		push_error("CHAPTER_SHUTDOWN no current scene")
		tree.quit(17)
		return
	if is_instance_valid(scene.ai):
		if scene.ai.has_method("prepare_shutdown"):
			scene.ai.prepare_shutdown()
	_quiesce(scene)
	for tween in tree.get_processed_tweens():
		tween.kill()
	# Allow audio/physics servers to consume stop requests before destroying resources.
	for i in range(4):
		await tree.process_frame
	tree.unload_current_scene()
	scene = null
	var deadline_ms := Time.get_ticks_msec()+500
	for i in range(12):
		await tree.process_frame
	while Time.get_ticks_msec()<deadline_ms:
		OS.delay_msec(10)
		await tree.process_frame
	print("CHAPTER_SHUTDOWN scene_unloaded=",tree.current_scene==null)
	if OS.is_debug_build():
		Node.print_orphan_nodes()
	tree.quit(code)
