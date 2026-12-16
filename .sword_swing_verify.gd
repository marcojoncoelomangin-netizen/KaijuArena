extends Node
func _ready() -> void:
	call_deferred("_run")
func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	Game.add_child(self)
	Game.start_fight()
	var player = null
	for _i in range(120):
		await tree.process_frame
		player = tree.get_first_node_in_group("player")
		if player != null: break
	if player == null:
		push_error("No player after Quick Fight")
		tree.quit(1)
		return
	Game.intro = false
	for child in tree.current_scene.get_children():
		if child is DeployIntro: child.call("_finish")
	player.head.visible = true
	player.camera.make_current()
	player.gear.wl = "sword"
	player.gear.wr = "sword"
	player.gear._style_weapon("left", "sword")
	player.gear._style_weapon("right", "sword")
	player.gear._swing("left")
	await tree.create_timer(0.135).timeout
	print("LEFT_MID_SWING yaw=", snappedf(player.fists.left.rotation.y, 0.01), " x=", snappedf(player.fists.left.position.x, 0.01))
	await tree.create_timer(0.28).timeout
	player.gear._swing("right")
	await tree.create_timer(0.135).timeout
	print("RIGHT_MID_SWING yaw=", snappedf(player.fists.right.rotation.y, 0.01), " x=", snappedf(player.fists.right.position.x, 0.01))
	await tree.create_timer(0.25).timeout
	tree.quit()
