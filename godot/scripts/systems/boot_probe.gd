extends Node
## Only the validation export feature enables synthetic GUI and movement input.
const Trace = preload("res://scripts/systems/boot_trace.gd")
func _init() -> void:
	if OS.has_feature("boot_validation"): AudioServer.set_bus_mute(0,true)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("boot_validation"):
		Engine.set_meta("seven_district_no_records", true)
		_run.call_deferred()
func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	get_viewport().push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	get_viewport().push_input(event, true)
func _run() -> void:
	var game: Node = get_tree().current_scene
	while not is_instance_valid(game) or not game.get("startup_complete"):
		await get_tree().process_frame
		game = get_tree().current_scene
	await RenderingServer.frame_post_draw
	await get_tree().process_frame # Leave the renderer callback before GUI/scene changes.
	if not is_instance_valid(game) or not game.is_inside_tree(): return
	Trace.mark("title_drawn", {"synthetic_input":true})
	_click(game.hud._title_start_button)
	# Wait for the actual intro layout/presentation, not a fixed frame count.
	if is_instance_valid(game.story_intro):
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		if not is_instance_valid(game) or not game.is_inside_tree(): return
	if is_instance_valid(game.story_intro):
		for button: Node in game.story_intro.find_children("*", "Button", true, false):
			if "跳過" in button.text and button.is_visible_in_tree() and not button.disabled:
				_click(button)
				break
	if not game.play_started or get_tree().paused:
		Trace.mark("probe_failed", {"reason":"start_or_skip_input_failed"})
		return
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var before: Vector3 = game.player.global_position
	var event := InputEventAction.new()
	event.action = "move_forward"
	event.pressed = true
	Input.parse_input_event(event)
	for frame in 12: await get_tree().physics_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var after: Vector3 = game.player.global_position
	var distance := Vector2(after.x,after.z).distance_to(Vector2(before.x,before.z))
	var draws := get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var camera := get_viewport().get_camera_3d()
	var visible_world: bool = not get_viewport().disable_3d and not is_instance_valid(game.story_intro) and game.is_visible_in_tree() and game.player.is_visible_in_tree() and is_instance_valid(camera) and camera.is_current()
	var playable: bool = distance > 0.1 and draws > 0 and visible_world and game.player.controls_enabled and not get_tree().paused
	Trace.mark("playable_verified" if playable else "probe_failed", {"moved_horizontal_metres":distance,"draw_calls_3d":draws,"world_visible":visible_world,"controls_enabled":game.player.controls_enabled,"paused":get_tree().paused,"synthetic_input":true,"physical_device":false})
