extends SceneTree
var failures: Array[String] = []
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var started := Time.get_ticks_msec()
	var previous_disable_3d := root.disable_3d
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if not root.disable_3d: failures.append("loading_did_not_suspend_3d_viewport")
	while not game.startup_complete and Time.get_ticks_msec()-started < 20000:
		await process_frame
	var core_ms := Time.get_ticks_msec()-started
	if not game.startup_complete:
		failures.append("core_exceeded_20_seconds")
	else:
		if root.disable_3d != previous_disable_3d: failures.append("core_did_not_restore_viewport")
		game.is_test_mode = true
		game.hud._title_start_button.pressed.emit()
		if not game.play_started or paused: failures.append("start_button_did_not_start_game")
		var before: Vector3 = game.player.global_position
		Input.action_press("move_forward")
		for frame in 20: await physics_frame
		Input.action_release("move_forward")
		var after: Vector3 = game.player.global_position
		if Vector2(after.x,after.z).distance_to(Vector2(before.x,before.z)) < 0.1: failures.append("horizontal_movement_failed")
	game.queue_free()
	await process_frame
	if root.disable_3d != previous_disable_3d: failures.append("scene_exit_did_not_restore_viewport")
	print("IOS_BOOT_TEST "+JSON.stringify({"core_ms":core_ms,"failures":failures,"headless":true,"native_render_verified":false}))
	quit(0 if failures.is_empty() else 1)
