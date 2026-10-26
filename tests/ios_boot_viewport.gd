extends SceneTree
class SoftwareProgress:
	extends "res://scripts/systems/startup_progress.gd"
	func _uses_software_renderer() -> bool:
		return true
var failures: Array[String] = []
var checks := 0
var priority_results: Array[bool] = []
func _wait_priority(progress: RefCounted) -> void:
	priority_results.append(await progress.checkpoint())
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	Engine.set_meta("seven_district_no_records",true)
	var original := root.disable_3d
	var packed := load("res://scenes/main.tscn") as PackedScene
	for baseline: bool in [false,true]:
		root.disable_3d = baseline
		var early: Node = packed.instantiate()
		root.add_child(early)
		var canceled: RefCounted = early._startup_progress
		check(root.disable_3d,"early_load_suspends_3d_"+str(baseline))
		early.queue_free()
		await process_frame
		await process_frame
		check(not canceled.running(),"early_owner_canceled_"+str(baseline))
		check(root.disable_3d == baseline,"early_exit_restores_baseline_"+str(baseline))
		var game: Node = packed.instantiate()
		root.add_child(game)
		var deadline := Time.get_ticks_msec()+20000
		while not game.startup_complete and Time.get_ticks_msec()<deadline:
			await process_frame
		check(game.startup_complete,"core_ready_"+str(baseline))
		check(root.disable_3d == baseline,"core_restores_baseline_"+str(baseline))
		if game.startup_complete:
			game._set_title_world_hidden(true)
			check(root.disable_3d and not game.visible,"mobile_title_mask_"+str(baseline))
			game._set_title_world_hidden(false)
			check(root.disable_3d == baseline,"title_resume_restores_baseline_"+str(baseline))
			game._set_title_world_hidden(true)
		game.queue_free()
		await process_frame
		await process_frame
		check(root.disable_3d == baseline,"title_scene_exit_restores_baseline_"+str(baseline))
	root.disable_3d = original
	# Exercise the native software policy without claiming a headless draw.
	var owner := Node3D.new()
	root.add_child(owner)
	var progress := SoftwareProgress.new()
	progress.setup(owner)
	check(not is_instance_valid(progress._layer),"software_setup_omits_loading_canvas")
	check(not is_instance_valid(progress._label),"software_setup_omits_loading_font")
	check(await progress.first_frame(),"software_first_draw_observer_registered")
	check(not progress.first_frame_drawn,"deferred_draw_not_falsely_claimed")
	var callback: Callable = progress._first_draw_callback
	progress.cancel()
	check(not RenderingServer.frame_post_draw.is_connected(callback),"cancel_disconnects_deferred_draw_observer")
	check(root.disable_3d == original,"software_cancel_restores_viewport")
	owner.queue_free()
	await process_frame
	var previous_mode := root.content_scale_mode
	var previous_size := root.content_scale_size
	preload("res://scripts/systems/boot_trace.gd").configure_software_viewport(root)
	check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT,"software_renders_logical_framebuffer")
	check(root.content_scale_size == previous_size,"software_preserves_logical_gui_layout")
	root.content_scale_mode = previous_mode
	# Scheduler-only checks: no headless frame is presented as native evidence.
	var priority_owner := Node3D.new()
	root.add_child(priority_owner)
	var priority := preload("res://scripts/systems/startup_progress.gd").new()
	priority.setup(priority_owner)
	priority.prioritize_world_frame()
	_wait_priority.call_deferred(priority)
	await process_frame
	await process_frame
	check(priority_results.is_empty(),"first_world_priority_holds_next_background_batch")
	priority.release_world_frame_priority()
	await process_frame
	check(priority_results == [true],"first_world_priority_release_resumes_live_batch")
	priority.prioritize_world_frame()
	_wait_priority.call_deferred(priority)
	await process_frame
	priority.cancel()
	await process_frame
	check(priority_results == [true,false],"cancel_releases_pending_batch_without_fake_success")
	check(root.disable_3d == original,"priority_cancel_restores_viewport")
	priority_owner.queue_free()
	await process_frame
	var material := StandardMaterial3D.new()
	var original_texture := load("res://assets/art/r8/dusk-sky.webp") as Texture2D
	material.albedo_texture = original_texture
	material.albedo_color = Color(0.4,0.5,0.6)
	material.normal_enabled = true
	material.ao_enabled = true
	material.rim_enabled = true
	material.clearcoat_enabled = true
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = material
	mesh.mesh = box
	preload("res://scripts/systems/software_render_budget.gd").apply_geometry(mesh)
	check(material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,"software_budget_uses_textured_unlit_material")
	check(not material.normal_enabled and not material.ao_enabled and not material.rim_enabled and not material.clearcoat_enabled,"software_budget_removes_expensive_pixel_features")
	check(material.albedo_texture == original_texture and material.albedo_color == Color(0.4,0.5,0.6),"software_budget_preserves_authored_texture_and_color")
	mesh.free()
	var profiles := preload("res://scripts/systems/device_profiles.gd").new()
	profiles._software_renderer = true
	profiles.initialize(Vector2(1366,768),false,"desktop",false)
	var settings: Dictionary = profiles.get_settings()
	check(settings.resolution_scale == 0.5 and not settings.shadows and settings.camera_distance <= 120.0 and settings.max_citizens <= 4,"software_budget_caps_actual_3d_cost")
	check(settings.profile == "desktop" and settings.input_mode == "keyboard_mouse","software_budget_keeps_logical_input_profile")
	profiles.free()
	print("IOS_BOOT_VIEWPORT_TEST "+JSON.stringify({"checks":checks,"failures":failures,"headless":true,"native_render_verified":false}))
	quit(0 if failures.is_empty() else 1)
