extends RefCounted
## 完整流程的自動檢查，由 tools/test_game.py 以 `-- --self-test` 啟動。
## 放在 tests/，所有平台匯出時都排除，正式包裡沒有這個入口。

const Save = preload("res://scripts/save/save_manager.gd")


func run(game: Node3D) -> void:
	await game.get_tree().process_frame
	game._new_game()
	var checks: Array[String] = []
	assert(game.objects.size() >= 24)
	checks.append("world_interactables_present")
	assert(not game._event("read_phone", "phone"))
	assert(game._event("talk_mei", "mei"))
	assert(game._event("read_phone", "phone"))
	game._use_object("wrench")
	assert(game.player.get("inventory") != null)
	assert(game._event("practice_hit", "practice_1"))
	assert(not game._event("practice_hit", "practice_1"))
	assert(game._event("practice_hit", "practice_2"))
	checks.append("mission_order_and_event_deduplication")
	assert(game._event("alternate_route", "service_gate"))
	assert(game._event("disable_sign", "fake_sign"))
	assert(game._event("collect_pass", "pass"))
	assert(game._event("mount_bicycle", "bicycle"))
	for id: String in ["route_1", "route_2", "route_3"]:
		assert(game._event("route_checkpoint", id))
	assert(game._event("return_shop", "mei_shop"))
	assert(game._event("unlock_car", "car"))
	checks.append("bike_and_car_mission_unlocks")
	for id: String in ["rescue_A", "rescue_B"]:
		assert(game._event("free_rescue", id))
	for id: String in ["rescue_A", "rescue_B"]:
		assert(game._event("escort_safe", id))
	assert(game.missions.scores["rescued_count"] == 2)
	checks.append("rescue_identity_and_safe_point_counting")
	assert(game._event("select_branch", "evidence"))
	assert(game._event("collect_evidence", "record_1"))
	assert(game._event("collect_evidence", "record_2"))
	assert(game._event("disable_console", "console"))
	assert(game._event("return_shop", "mei_shop"))
	checks.append("five_mission_evidence_branch")
	var snapshot: Dictionary = game._snapshot()
	assert(Save.save_state(snapshot, 97) == OK)
	var loaded: Dictionary = Save.load_state(97)
	assert(game.missions.from_dict(loaded["missions"]))
	assert(game.missions.chapter_complete and game.missions.branch == "evidence")
	assert(game.missions.scores["evidence_score"] == 30)
	assert(game.missions.scores["rescued_count"] == 2)
	assert(game._restore(loaded))
	assert(game.player.get("inventory")["melee"].has("wrench"))
	checks.append("atomic_save_roundtrip")
	game._resume()
	game.player.position = Vector3(0, 0.2, 10)
	var before: Vector3 = game.player.position
	Input.action_press("move_forward")
	await game.get_tree().create_timer(0.5).timeout
	Input.action_release("move_forward")
	assert(game.player.position.distance_to(before) > 0.5)
	checks.append("player_actual_physics_movement")
	game.player.position = game.bicycle.position + Vector3(2, 0, 0)
	assert(game.bicycle.enter(game.player))
	var bike_before: Vector3 = game.bicycle.position
	Input.action_press("move_forward")
	await game.get_tree().create_timer(0.8).timeout
	Input.action_release("move_forward")
	assert(game.bicycle.position.distance_to(bike_before) > 0.3)
	Input.action_press("brake")
	await game.get_tree().create_timer(0.4).timeout
	Input.action_release("brake")
	assert(game.bicycle.exit())
	checks.append("bicycle_actual_physics_enter_move_exit")
	game.player.position = game.car.position + Vector3(3, 0, 0)
	assert(game.car.enter(game.player))
	var car_before: Vector3 = game.car.position
	Input.action_press("move_forward")
	await game.get_tree().create_timer(0.8).timeout
	Input.action_release("move_forward")
	assert(game.car.position.distance_to(car_before) > 0.3)
	Input.action_press("brake")
	await game.get_tree().create_timer(0.4).timeout
	Input.action_release("brake")
	var exited_car: bool = game.car.exit()
	assert(exited_car, "Car exit failed: %s, speed=%s, position=%s" % [game.car.last_exit_error, game.car.speed_mps, game.car.position])
	checks.append("car_actual_physics_enter_move_exit")
	print("INTEGRATION_PASS ", JSON.stringify(checks))
	game.get_tree().quit()
