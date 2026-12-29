extends Node3D
## 第二章現場：依進度擺人、車、保全與可互動的點，並把結果交回 ChapterTwo。

const Sites = preload("res://scripts/chapter2/sites.gd")
const Guard = preload("res://scripts/chapter2/guard.gd")
const Truck = preload("res://scripts/chapter2/truck.gd")
const Person = preload("res://scripts/chapter2/person.gd")
const Spot = preload("res://scripts/chapter2/spot.gd")
const Readout = preload("res://scripts/chapter2/readout.gd")
const Shadow = preload("res://scripts/world/contact_shadow.gd")
const People = preload("res://scripts/world/people.gd")
const SHOP := Vector3(-49.0, 0.12, 54.2)
const DROP := Vector3(-46.0, 0.1, 42.0)
const LIVE := ["convoy", "gather", "leave", "secure"]
const WING := AABB(Vector3(136, -1, -250), Vector3(40, 7, 34))

var game: Node3D
var state: RefCounted
var panel: CanvasLayer
var sites: Node3D
var readout: CanvasLayer
var font: Font
var actors: Dictionary = {}
var spots: Dictionary = {}
var guards: Array[Node] = []
var trucks: Dictionary = {}
var evacuees: Dictionary = {}
var arms: Dictionary = {}
var clock := 0.0
var alarm := -1.0
var interior := 0.0
var box_state := "" # "", carried, loaded
var ledger := false
var module := false
var shift_done := false
var fail_note := ""
var hold: Dictionary = {}
var _far := 0.0
var _key := ""
var _stage: Node3D
var _box: Node3D
var _announce := false
var _gate := {"north": false, "east": false}


func setup(owner_game: Node3D, chapter: RefCounted, chapter_panel: CanvasLayer) -> void:
	game = owner_game
	state = chapter
	panel = chapter_panel
	name = "ChapterTwoField"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font
	sites = Sites.new()
	sites.name = "ChapterTwoSites"
	add_child(sites)
	readout = Readout.new()
	add_child(readout)
	readout.setup(game.hud, game.touch_controls)
	state.mission_completed.connect(func(_index: int) -> void: _announce = true)


func at(site: String, x: float, z: float, y: float = 0.1) -> Vector3:
	return Sites.ORIGIN[site] + Vector3(x, y, z)


## 進度改變就重擺現場；同一段落不重建。
func sync(force: bool = false) -> void:
	var key: String = "%d:%s" % [state.mission, state.key()] if state.running() else ""
	if key == _key and not force: return
	ensure_places()
	if not key.is_empty() and not sites.built: return
	_key = key
	if state.key() not in ["leave", "cargo", "exit"] or force: _clear()
	else: _clear_spots()
	if not key.is_empty(): _build(state.key())
	_contacts()


## 第二章開始後（含已完成的存檔），三處地點都留在街區裡。
func ensure_places() -> void:
	if not state.active or sites.built or not game.expansion_complete: return
	sites.build()
	sites.open_streets(game)
	game.chapter_map_ready(sites)


func _clear_spots() -> void:
	hold = {}
	readout.progress = -1.0
	for spot: Node in spots.values():
		if is_instance_valid(spot): spot.queue_free()
	spots.clear()


func _clear() -> void:
	_clear_spots()
	if is_instance_valid(_stage): _stage.queue_free()
	_stage = Node3D.new()
	_stage.name = "Stage"
	add_child(_stage)
	actors.clear()
	guards.clear()
	trucks.clear()
	evacuees.clear()
	arms.clear()
	_box = null
	clock = 0.0
	alarm = -1.0
	box_state = ""
	ledger = false
	module = false
	shift_done = false
	fail_note = ""
	_gate = {"north": false, "east": false}


# ---- 擺人與物 ----
func _actor(id: String, key: String, spot: Vector3, look: Vector3) -> Node3D:
	var model := People.scene("ch2_" + key if key in ["yuan", "surong", "jiang", "liao", "zhou"] else key).instantiate() as Node3D
	model.name = "Actor_" + id
	_stage.add_child(model)
	model.global_position = spot
	model.rotation.y = atan2(look.x - spot.x, look.z - spot.z)
	model.add_child(Shadow.new())
	game._apply_character_rim(model)
	for draw: Node in model.find_children("*", "MeshInstance3D", true, false): draw.set_meta("device_keep_visible", true)
	for player: Node in model.find_children("*", "AnimationPlayer", true, false):
		for clip: StringName in player.get_animation_list():
			if str(clip) == "idle" or str(clip).ends_with("/idle"):
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				player.play(clip)
	actors[id] = model
	return model


func _spot(id: String, caption: String, where: Vector3, verb: String = "互動", parent: Node3D = null) -> Node3D:
	var spot := Spot.new()
	spot.object_id = id
	spot.caption = caption
	spot.verb = verb
	spot.used.connect(_used)
	(parent if parent else _stage).add_child(spot)
	if parent: spot.position = where
	else: spot.global_position = where
	spots[id] = spot
	return spot


func _thing(key: String, where: Vector3, yaw: float = 0.0) -> Node3D:
	var model := Sites.model(key)
	_stage.add_child(model)
	model.global_position = where
	model.rotation.y = yaw
	return model


func _patrol(id: String, points: Array[Vector3], extra: Array[Node3D] = []) -> Node:
	var guard := Guard.new()
	guard.name = "Chapter_" + id
	guard.position = points[0]
	guard.patrol_points = points
	guard.watching = extra
	guard.target = game.player
	guard.setup_visual(game._model(guard.actor_key()))
	_stage.add_child(guard)
	guard.global_position = points[0]
	guard._home = points[0]
	guard.add_child(Shadow.new())
	game._apply_character_rim(guard)
	guard.spotted.connect(_spotted)
	guards.append(guard)
	return guard


func _bring_car(spot: Vector3, yaw: float) -> void:
	var car: CharacterBody3D = game.car
	if game.player.mounted_vehicle == car or car.global_position.distance_to(spot) < 35.0: return
	car.global_position = spot
	car.rotation.y = yaw
	car.speed_mps = 0.0
	car.velocity = Vector3.ZERO


## 許予安和周成在車店時，街上原本那兩位先不出現，不會同時看到兩個人。
func _contacts() -> void:
	if game.contact_people.size() < 3: return
	var busy: bool = game.optional.status == "active"
	game.contact_people[1].visible = busy or not actors.has("yuan")
	game.contact_people[2].visible = busy or not actors.has("zhou")


func _build(key: String) -> void:
	match "%d:%s" % [state.mission, key]:
		"0:meet", "0:board":
			_actor("yuan", "yuan", SHOP, game.player.global_position)
			_actor("zhou", "zhou", SHOP + Vector3(2.3, 0, 1.0), SHOP + Vector3(-3, 0, -3))
			_spot("yuan", "許予安" if key == "meet" else "許予安｜繼續比對名單", SHOP, "交談")
		"0:travel", "0:surong", "0:bag":
			_actor("surong", "surong", at("reception", 12.6, 1.4), at("reception", 24, 6))
			var stall := (load("res://assets/models/tw_breakfast_stall.glb") as PackedScene).instantiate() as Node3D
			_stage.add_child(stall)
			stall.global_position = at("reception", 15.6, -6.4, 0.06)
			stall.rotation.y = PI * 0.5
			if key == "surong": _spot("surong", "早餐店老闆", at("reception", 12.6, 1.4), "交談")
			for row: Dictionary in state.definition()["exhibits"]:
				var place: Array = row["place"]
				var model := _thing(row["model"], Sites.ORIGIN["reception"] + Vector3(place[0], place[1], place[2]), float(place[0]) * 0.7)
				model.name = "Exhibit_" + str(row["id"])
				actors[row["id"]] = model
				if key == "bag":
					var near: Array = row["spot"]
					_spot(row["id"], row["name"], Sites.ORIGIN["reception"] + Vector3(near[0], near[1], near[2]), "裝袋")
			if key == "bag":
				_spot("seal", "把證物袋封起來", at("reception", 12.4, -1.0), "封袋")
				_refresh_bag()
		"1:travel":
			_actor("jiang", "jiang", at("yard", 2.6, -58.0), at("yard", 0, -80))
			_yard()
		"1:convoy":
			_actor("jiang", "jiang", at("yard", 8.6, -46.0), at("yard", 0, -60))
			_yard()
			_bring_car(at("yard", -9, -66, 0.12), 0.0)
			_convoy()
		"1:cargo":
			for guard: Node in guards: guard.calm = true
			if trucks.is_empty(): _yard()
			var last: Node3D = trucks[state.trucks.keys()[-1]]
			_spot("cargo", "打開貨廂", Vector3(0, 0, -3.7), "打開", last)
		"2:travel", "2:plan":
			_actor("zhou", "zhou", at("mirror", -14.2, 45.0), at("mirror", -10, 60))
			_spot("zhou", "周成" if key == "travel" else "周成｜排座位", at("mirror", -14.2, 45.0), "交談")
			_mirror_goal()
		"2:gather":
			_mirror_goal()
			_actor("zhou", "zhou", at("mirror", -14.2, 45.0), at("mirror", -30, 20))
			_bring_car(at("mirror", -10, 30, 0.12), PI)
			_evacuate()
		"2:leave":
			for guard: Node in guards: guard.watching.clear()
		"3:travel":
			_archive_door()
		"3:secure":
			_archive_door()
			_archive()
		"3:exit": pass
		"3:deliver":
			_actor("yuan", "yuan", SHOP, SHOP + Vector3(-5, 0, -4))
			_actor("zhou", "zhou", SHOP + Vector3(2.3, 0, 1.0), SHOP + Vector3(-3, 0, -3))
			_spot("yuan", "許予安｜交出帳冊" if not state.backup else "許予安｜交出備份帳冊", SHOP, "交談")


# ---- MAIN-007 ----
func _yard() -> void:
	for gate: String in ["north", "east"]:
		var pivot := Node3D.new()
		_stage.add_child(pivot)
		pivot.global_position = at("yard", 4.6, -55, 1.05) if gate == "north" else at("yard", 45, 4.6, 1.05)
		pivot.rotation.y = PI * 0.5 if gate == "north" else 0.0
		var arm := Sites.model("gate_arm")
		pivot.add_child(arm)
		arm.rotation.x = 1.32
		arms[gate] = arm
		_thing("gate_box", at("yard", 8.8, -50.4, 0.04) if gate == "north" else at("yard", 40.4, 9.4, 0.04), PI)
	var docks := {"22": -27.0, "07": -9.0, "64": 9.0, "31": 27.0}
	var early := 12.0 if state.branch == "smash" else 0.0
	var starts := {"22": 40.0 - early, "07": 65.0 - early, "64": 95.0 - early, "31": 122.0 - early}
	for plate: String in docks:
		var x: float = docks[plate]
		var north: bool = plate in ["07", "64"]
		var path := PackedVector3Array([at("yard", x, 22.6, 0.05), at("yard", x, 9, 0.05)])
		if north: path.append_array([at("yard", x * 0.35, 1, 0.05), at("yard", 0, -10, 0.05), at("yard", 0, -55, 0.05), at("yard", 0, -120, 0.05), at("yard", 8, -126.5, 0.05), at("yard", 62, -126.5, 0.05)])
		else: path.append_array([at("yard", minf(x + 8, 34), 1.5, 0.05), at("yard", 45, 0, 0.05), at("yard", 63, 0, 0.05), at("yard", 69, 6, 0.05), at("yard", 69, 116, 0.05)])
		var truck := Truck.new()
		_stage.add_child(truck)
		truck.setup(plate, plate in state.TRUCKS, path, starts[plate], font)
		var ahead := 0.0
		for index: int in path.size() - 1:
			if (north and path[index + 1].z <= at("yard", 0, -54).z) or (not north and path[index + 1].x >= at("yard", 44, 0).x):
				ahead += path[index].distance_to(path[index + 1]) - 2.6
				break
			ahead += path[index].distance_to(path[index + 1])
		truck.gate_at = ahead
		truck.walker = game.player
		trucks[plate] = truck


func _convoy() -> void:
	for plate: String in trucks:
		var truck: Node3D = trucks[plate]
		truck.stopped.connect(_truck_stopped)
		truck.escaped.connect(func(number: String) -> void:
			if number in state.TRUCKS: fail("尾號 %s 開走了。" % number))
		for side: float in [-1.0, 1.0]:
			_spot("truck_%s_%s" % [plate, "l" if side < 0 else "r"], "上輪擋", Vector3(side * 1.75, 0, -1.6), "上輪擋", truck)
	_spot("gate_north", "北門柵欄", at("yard", 8.8, -49.2), "放柵欄")
	_spot("gate_east", "東門柵欄", at("yard", 40.4, 8.2), "放柵欄")
	if state.branch == "rescue":
		_set_gate("east", true, false)
		spots["gate_east"].enabled = false
	_patrol("a", [at("yard", -30, 15.5), at("yard", -2, 15.5)])
	if state.branch != "smash": _patrol("b", [at("yard", 33, 15.5), at("yard", 5, 15.5)])


func _set_gate(gate: String, closed: bool, sound: bool = true) -> void:
	_gate[gate] = closed
	var arm: Node3D = arms[gate]
	arm.create_tween().tween_property(arm, "rotation:x", 0.0 if closed else 1.32, 0.9).set_trans(Tween.TRANS_SINE)
	for truck: Node in trucks.values():
		if (truck.plate in ["07", "64"]) == (gate == "north"): truck.gate_closed = closed
	if sound: game._play_sfx("chain")


func _truck_stopped(plate: String, how: String) -> void:
	var counted: bool = state.stop_truck(plate, how)
	if counted:
		game._play_sfx("mission")
		game.hud.show_toast("尾號 %s %s｜%d／2" % [plate, "輪擋鎖上了" if how == "sealed" else "開不動了", state.trucks.size()])
	elif not state.TRUCKS.has(plate):
		game.hud.show_toast("尾號 %s 不在派車單上，攔錯車了｜街坊信任 -2" % plate, Color("ff9a86"))
	sync()


# ---- MAIN-008 ----
func walk_goal() -> Vector3:
	return at("mirror", -45.5, 3.0) if state.branch == "smash" else at("mirror", -44.0, 45.0)


func _mirror_goal() -> void:
	var goal := walk_goal()
	var shelter := (load("res://assets/models/tw_bus_shelter.glb") as PackedScene).instantiate() as Node3D
	_stage.add_child(shelter)
	shelter.global_position = goal + Vector3(-1.5, 0, 1.5)
	shelter.rotation.y = PI * 0.5
	var sign_label := Label3D.new()
	sign_label.text = "步行集合點"
	sign_label.font = font
	sign_label.font_size = 36
	sign_label.pixel_size = 0.010
	sign_label.outline_size = 8
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.modulate = Color("9fe0b0")
	_stage.add_child(sign_label)
	sign_label.global_position = goal + Vector3(0, 3.0, 0)


func _evacuate() -> void:
	var people: Array[Node3D] = []
	for row: Dictionary in state.definition()["people"]:
		var id: String = row["id"]
		var person := Person.new()
		var model := People.scene("evac_" + id).instantiate() as Node3D
		for draw: Node in model.find_children("*", "MeshInstance3D", true, false): draw.set_meta("device_keep_visible", true)
		person.setup(row, model, font, state.definition()["speakers"][id]["name"])
		_stage.add_child(person)
		person.add_child(Shadow.new())
		game._apply_character_rim(person)
		var place: Array = row["place"]
		person.global_position = Sites.ORIGIN["mirror"] + Vector3(place[0], place[1] + 0.1, place[2])
		person.riding = state.plan[id] == "ride"
		person.tired = id == "xia" and not person.riding
		person.car = game.car
		person.goal = walk_goal()
		person.lost.connect(func(who: String) -> void: fail("%s走散了。" % state.definition()["speakers"][who]["name"]))
		person.boarded.connect(_boarded)
		person.arrived.connect(_walked)
		evacuees[id] = person
		people.append(person)
		_spot(id, "帶%s走" % state.definition()["speakers"][id]["name"], Vector3.ZERO, "帶走", person)
	if state.plan["box"]:
		_box = _thing("name_box", at("mirror", -39.4, 17.0, 0.05), 0.3)
		_spot("box", "搬名冊箱", at("mirror", -39.4, 17.0), "搬")
	_patrol("plaza", [at("mirror", -22, 3.6), at("mirror", 11, 3.6), at("mirror", 11, 27.6), at("mirror", -4, 27.6)], people)
	_patrol("lane", [at("mirror", -37, -22), at("mirror", -36.4, 19)], people)
	if state.branch == "smash": _patrol("east", [at("mirror", 32, -8), at("mirror", 32, 8), at("mirror", 44, 8)], people)


func _boarded(id: String) -> void:
	var person: Node3D = evacuees[id]
	person.visible = false
	person.set_physics_process(false)
	if spots.has(id): spots[id].enabled = false
	game._play_sfx("objective")
	game.hud.show_toast("%s上車了" % state.definition()["speakers"][id]["name"])
	_check_gather()


func _walked(id: String) -> void:
	if spots.has(id): spots[id].enabled = false
	state.save_person(id)
	game._play_sfx("objective")
	game.hud.show_toast("%s到集合點了" % state.definition()["speakers"][id]["name"])
	_check_gather()


func _check_gather() -> void:
	if state.key() != "gather": return
	for person: Node in evacuees.values():
		if not person.done: return
	if state.plan["box"] and box_state != "loaded": return
	state.advance("gather")
	sync()


func _deliver_people() -> void:
	for id: String in evacuees: state.save_person(id)
	state.box_saved = box_state == "loaded"
	var talk: Array = ["m8_done"]
	if state.box_saved: talk.append("m8_box")
	state.advance("leave")
	panel.talk(talk, _settle)


# ---- MAIN-009 ----
func _archive_door() -> void:
	# 西側小門：救援選法給門卡，其他人過不去。
	if state.branch == "rescue": return
	var door := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 2.8, 3.5)
	shape.shape = box
	door.add_child(shape)
	var draw := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 2.7, 3.4)
	draw.mesh = mesh
	draw.material_override = Sites.material("C2_Steel").duplicate()
	draw.material_override.vertex_color_use_as_albedo = false
	door.add_child(draw)
	_stage.add_child(door)
	door.global_position = at("mirror", 10, -38.6, 1.4)


func _archive() -> void:
	_actor("jiang", "jiang", at("mirror", 30.5, -20.8, 0.18), at("mirror", 20, -14))
	_actor("liao", "liao", at("mirror", 38.6, -41.2, 0.15), at("mirror", 32, -40))
	_spot("jiang", "江岳", at("mirror", 30.5, -20.0), "交談")
	for index: int in 3:
		_spot("cabinet_%d" % (index + 1), "%s號櫃｜%s" % [["一", "二", "三"][index], "帳冊在這裡" if (state.branch == "evidence" or (game.get("crew") != null and game.crew.decision == "copy")) and index == 1 else "翻找"], at("mirror", 13.0 + 3.4 * index, -25.2), "翻找")
	# 監視器主機掀開上蓋放在機房桌上，硬碟插在裡面的托架。
	_thing("cctv_dvr", at("mirror", 41.0, -30.35, 0.785), 0.0)
	actors["module"] = _thing("hard_disk", at("mirror", 40.885, -30.33, 0.845), 0.0)
	_spot("module", "監視器主機的硬碟", at("mirror", 41.0, -29.0), "拆下")
	actors["backup"] = _thing("ledger", at("mirror", 16.6, -42.0, 0.77), 0.4)
	_patrol("hall", [at("mirror", 14.5, -19.6), at("mirror", 45, -19.6)])
	_patrol("corridor", [at("mirror", 29, -25), at("mirror", 29, -46)])
	# 繞著檔案架走：走進架子之間那幾秒，看不到鐵櫃前面。
	_patrol("archive", [at("mirror", 22.2, -28.2), at("mirror", 11.4, -28.2), at("mirror", 11.4, -31.8), at("mirror", 22.2, -31.8)])
	if state.branch == "smash": _patrol("server", [at("mirror", 45.6, -26.8), at("mirror", 35, -26.8), at("mirror", 35, -32.6), at("mirror", 45.6, -32.6)])


func _spotted(_who: Node3D) -> void:
	game._play_sfx("spotted")
	if state.mission == 3 and state.key() == "secure" and alarm < 0.0 and not (ledger and module):
		alarm = 32.0 if state.branch == "smash" else 45.0
		game.hud.show_banner("全館廣播", "開始銷毀", "廖啟宏：各位同學，樓下有客人。檔案室跟機房全部清掉，把執行力拿出來！")
		game._play_sfx("chain")
	# 廣播已經在喊了，再被別人看到不會更糟，也不要把廣播蓋掉。
	elif alarm < 0.0: game.hud.show_toast("被看到了", Color("ff9a86"))


func _have_records() -> void:
	alarm = -1.0
	_clear_spots()
	panel.talk(["m9_liao_backup" if state.backup else "m9_liao"], func() -> void:
		state.advance("secure")
		sync())


# ---- 互動 ----
func _used(id: String) -> void:
	if id == "yuan": _talk_yuan()
	elif id == "surong":
		panel.talk(["m6_surong"], func() -> void: state.advance("surong"); sync())
	elif id == "seal": _seal()
	elif state.key() == "bag" and not state.exhibit(id).is_empty(): _take(id)
	elif id.begins_with("truck_"):
		var truck: Node3D = trucks[id.split("_")[1]]
		if truck.still(): _start_hold(id, 3.0, truck, 3.6, func() -> void: truck.seal())
		else: game._notice("車還在動，先讓它停下來")
	elif id.begins_with("gate_"):
		var gate := id.trim_prefix("gate_")
		_start_hold(id, 1.6, spots[id], 3.2, func() -> void: _switch_gate(gate))
	elif id == "cargo":
		panel.talk(["m7_cargo", "m7_jiang"], func() -> void: state.advance("cargo"); _settle())
	elif id == "zhou":
		if state.key() == "travel": panel.talk(["m8_plan"], func() -> void: state.advance("travel"); sync(); panel.open_plan(_settle))
		else: panel.open_plan(_settle)
	elif evacuees.has(id): _call_person(id)
	elif id == "box": _start_hold(id, 1.5, spots[id], 3.0, func() -> void: box_state = "carried"; spots["box"].enabled = false; game._notice("名冊箱抱好了｜走到車邊放上去"))
	elif id == "jiang": _face_jiang()
	elif id.begins_with("cabinet_"):
		var matched: bool = id == "cabinet_2" and game.get("crew") != null and game.crew.decision == "copy"
		_start_hold(id, 0.5 if matched else 2.5, spots[id], 2.4, func() -> void: _search(id))
	elif id == "module": _start_hold(id, 5.0, spots[id], 2.6, func() -> void: module = true; actors["module"].visible = false; _took("監視器硬碟到手"))
	elif id == "backup": _start_hold(id, 3.0, spots[id], 2.6, func() -> void: actors["backup"].visible = false; _have_records())


func _talk_yuan() -> void:
	match state.key():
		"meet": panel.talk(["m6_intro", "m6_" + state.branch], func() -> void: state.advance("meet"); sync(); panel.open_board(_after_board))
		"board": panel.open_board(_after_board)
		"deliver": panel.talk(["m9_deliver"], func() -> void: state.advance("deliver"); sync(); panel.open_ending(game.chapter_two_finished))


func _after_board() -> void:
	if state.key() != "travel": return
	panel.talk(["m6_solved_oral" if state.oral else "m6_solved"], _settle)


func _take(id: String) -> void:
	var row: Dictionary = state.exhibit(id)
	match state.take(id):
		"full": game._notice("證物袋只裝得下三件｜先放回一件")
		"added": game.hud.show_toast("裝袋 %d／3｜%s" % [state.bag.size(), row["name"]])
		"removed": game.hud.show_toast("放回｜%s" % row["name"])
	game._play_sfx("objective")
	_refresh_bag()


func _refresh_bag() -> void:
	for row: Dictionary in state.definition()["exhibits"]:
		var id: String = row["id"]
		var taken: bool = state.bag.has(id)
		if actors.has(id): actors[id].visible = not taken
		if spots.has(id):
			spots[id].caption = ("放回｜" if taken else "") + str(row["name"])
			spots[id].verb = "放回" if taken else "裝袋"


func _seal() -> void:
	if state.bag.is_empty():
		game._notice("袋子還是空的啦｜進店裡找三件能佐證名單的東西")
		return
	var result: Dictionary = state.seal_bag()
	if result["ok"]:
		panel.talk(["m6_bagged"], _settle)
		return
	_refresh_bag()
	var rows: Array = []
	for id: String in result["returned"]: rows.append(["surong", "%s？%s" % [state.exhibit(id)["name"], state.exhibit(id)["note"]]])
	rows.append(["yuan", "對得上的我留在袋子裡了，現在 %d 件，還差 %d 件。不准湊數喔。" % [state.bag.size(), 3 - state.bag.size()]])
	panel.say(rows)


func _switch_gate(gate: String) -> void:
	var other := "east" if gate == "north" else "north"
	var closing: bool = not _gate[gate]
	_set_gate(gate, closing)
	if closing and _gate[other] and state.branch != "rescue":
		_set_gate(other, false, false)
		game.hud.show_toast("%s放下，%s升起來了｜一次只能放一道" % ["北門" if gate == "north" else "東門", "東門" if gate == "north" else "北門"])
	else: game.hud.show_toast("%s柵欄%s" % ["北門" if gate == "north" else "東門", "放下了" if closing else "升起來了"])
	spots["gate_" + gate].verb = "升柵欄" if closing else "放柵欄"
	if spots["gate_" + other].enabled: spots["gate_" + other].verb = "升柵欄" if _gate[other] else "放柵欄"


func _call_person(id: String) -> void:
	var person: Node3D = evacuees[id]
	var who: String = state.definition()["speakers"][id]["name"]
	if not person.following:
		panel.talk(["m8_" + id], func() -> void: person.follow(game.player); spots[id].caption = "請%s等一下" % who; spots[id].verb = "等一下")
		return
	person.toggle_wait()
	spots[id].caption = ("叫%s跟上" if person.waiting else "請%s等一下") % who
	spots[id].verb = "跟上" if person.waiting else "等一下"


func _face_jiang() -> void:
	if state.can_persuade():
		state.jiang = true
		spots["jiang"].enabled = false
		panel.talk(["m9_jiang_yes"], func() -> void:
			for guard: Node in guards:
				if guard.name == "Chapter_corridor":
					guard.calm = true
					guard.patrol_points = [at("mirror", 29, -21), at("mirror", 20, -17), at("mirror", 20, -4)] as Array[Vector3]
					guard._patrol_index = 0
			game.hud.show_toast("江岳把走廊的保全叫走了"))
	else:
		spots["jiang"].enabled = false
		panel.talk(["m9_jiang_no"], func() -> void: _spotted(game.player))


func _search(id: String) -> void:
	if id != "cabinet_2":
		spots[id].enabled = false
		game.hud.show_toast("空的，只剩舊傳單")
		return
	ledger = true
	for key: String in spots:
		if key.begins_with("cabinet_"): spots[key].enabled = false
	_took("紙本帳冊到手")


func _took(text: String) -> void:
	game._play_sfx("mission")
	game.hud.show_toast(text)
	if spots.has("module") and module: spots["module"].enabled = false
	if ledger and module: _have_records()


## 進度圈：離開範圍、受傷或上車都會中斷，什麼都不會少。
func _start_hold(id: String, need: float, anchor: Node3D, reach: float, done: Callable) -> void:
	hold = {"id": id, "time": 0.0, "need": need, "anchor": anchor, "reach": reach, "done": done, "health": game.player.health}


func _advance_hold(delta: float) -> void:
	readout.progress = -1.0
	if hold.is_empty(): return
	var player: Node3D = game.player
	var anchor: Variant = hold["anchor"]
	if not is_instance_valid(anchor) or player.global_position.distance_to(anchor.global_position) > hold["reach"] or player.health < hold["health"] or player.mounted_vehicle != null or (str(hold["id"]).begins_with("truck_") and not anchor.still()):
		hold = {}
		game._notice("中斷了，再來一次")
		return
	hold["time"] += delta
	readout.progress = clampf(hold["time"] / hold["need"], 0.0, 1.0)
	if hold["time"] >= hold["need"]:
		var done: Callable = hold["done"]
		hold = {}
		readout.progress = -1.0
		done.call()


## 任務結束後：重擺現場，必要時播下一環的標題。
func _settle() -> void:
	sync()
	if not _announce: return
	_announce = false
	# 上一環受的傷不帶到下一環。
	game.player.heal(100.0)
	announce()


func announce() -> void:
	if not state.running(): return
	var info: Dictionary = state.info()
	game.hud.show_banner("第二章｜%s" % state.title().get_slice("｜", 0), info["title"], info["line"])
	game._notice(state.influence())


# ---- 每一格 ----
func tick(delta: float) -> void:
	if not state.running():
		readout.refresh("")
		return
	sync()
	if not sites.built: return
	var player: Node3D = game.player
	var here: Vector3 = player.global_position
	_advance_hold(delta)
	match "%d:%s" % [state.mission, state.key()]:
		"0:travel":
			if here.distance_to(at("reception", 14, 0)) < 26.0:
				state.advance("travel")
				sync()
		"1:travel":
			if here.distance_to(at("yard", 0, -60)) < 13.0:
				if player.mounted_vehicle: player.mounted_vehicle.speed_mps = 0.0
				panel.talk(["m7_gate", "m7_mei", "m7_tip" if state.neighbours_help() else "m7_notip"], func() -> void: state.advance("travel"); _settle(); game._notice(state.influence()))
		"1:convoy": _tick_convoy(delta)
		"2:gather": _tick_people(delta)
		"2:leave":
			if here.distance_to(DROP) < 11.0: _deliver_people()
		"3:travel":
			if here.distance_to(at("mirror", 20, -9.5)) < 6.5:
				panel.talk(["m9_enter"], func() -> void: state.advance("travel"); _settle(); game._notice(state.influence()))
		"3:secure": _tick_archive(delta)
		"3:exit":
			if not WING.grow(1.2).has_point(here):
				state.advance("exit")
				sync()
	interior = move_toward(interior, 1.0 if WING.has_point(here) else 0.0, delta * 2.2)
	_limit_view(interior > 0.5)
	readout.refresh(status())
	if not fail_note.is_empty():
		var why := fail_note
		fail_note = ""
		game.hud.show_toast(why, Color("ff9a86"))
		game._retry()


## 室內看不到遠處街區，就不送去畫；出來再還原。
func _limit_view(inside: bool) -> void:
	var camera: Camera3D = game.player.get_camera()
	if inside and _far == 0.0:
		_far = camera.far
		camera.far = minf(_far, 70.0)
	elif not inside and _far > 0.0:
		camera.far = _far
		_far = 0.0


func _tick_convoy(delta: float) -> void:
	clock += delta
	for plate: String in trucks:
		var truck: Node3D = trucks[plate]
		truck.obstacle = game.car
		truck.walker = game.player if game.player.mounted_vehicle == null else null
		truck.advance(clock, delta)
		if state.key() != "convoy": return
		var near: float = truck.global_position.distance_to(game.player.global_position)
		var known: bool = state.branch == "evidence" and truck.wanted
		if known or near < 9.0: truck.set_meta("read", true)
		var tail := "尾號 " + plate if truck.has_meta("read") else "尾號看不清楚"
		var doing: String = {"parked": "%d 秒後發車" % ceili(maxf(0.0, truck.depart_at - clock)), "driving": "行駛中", "blocked": "被擋住了", "gate": "等柵欄", "sealed": "已上輪擋", "smashed": "已敲壞", "escaped": ""}[truck.state]
		truck.label.text = ("名單上的車\n" if known else "") + tail + "\n" + doing
		truck.label.modulate = Color("9fe0b0") if truck.done() else Color("ff9a86") if known else Color("ffe2a6")
		for side: String in ["l", "r"]:
			var spot: Node3D = spots.get("truck_%s_%s" % [plate, side])
			if spot:
				spot.enabled = truck.still()
				spot.caption = "%s｜上輪擋" % tail


func _tick_people(delta: float) -> void:
	clock += delta
	var car: Node3D = game.car
	if box_state == "carried":
		_box.global_position = game.player.global_position + Vector3.UP * 0.95 + game.player._facing * 0.42
		if game.player.global_position.distance_to(car.global_position) < 3.4:
			box_state = "loaded"
			_box.visible = false
			game.hud.show_toast("名冊箱放上車了")
			_check_gather()
			if state.key() != "gather": return
	var fu: Node3D = evacuees["fu"]
	var hao: Node3D = evacuees["hao"]
	hao.companion = fu.following and not fu.riding and hao.global_position.distance_to(fu.global_position) < 9.0
	for id: String in evacuees:
		var person: Node3D = evacuees[id]
		person.seen = false
		if person.following and not person.done:
			for guard: Node in guards:
				if guard.sees(person):
					person.seen = true
					break
		var who: String = state.definition()["speakers"][id]["name"]
		person.label.text = who + ("\n被看到了" if person.seen else "\n" + person.note if not person.note.is_empty() else "\n等著" if person.waiting else "")
		person.label.modulate = Color("ff9a86") if person.seen else Color("bff2cf")
	if not shift_done and clock >= shift_time():
		shift_done = true
		var people: Array[Node3D] = []
		people.assign(evacuees.values())
		_patrol("shift_a", [at("mirror", -12.5, -9), at("mirror", -12.5, 26)], people)
		_patrol("shift_b", [at("mirror", -9.5, -9), at("mirror", -9.5, 4.8), at("mirror", 12, 4.8), at("mirror", 22, 3.2), at("mirror", 36, 9), at("mirror", 22, 3.2), at("mirror", 12, 4.8), at("mirror", -9.5, 4.8)], people)
		game.hud.show_toast("換班了｜多兩個保全", Color("ff9a86"))


func shift_time() -> float:
	return 195.0 if state.branch == "evidence" else 150.0


func _tick_archive(delta: float) -> void:
	if alarm < 0.0 or state.backup: return
	alarm -= delta
	if alarm > 0.0: return
	alarm = -1.0
	hold = {}
	state.lose_main()
	for key: String in spots: spots[key].enabled = key == "jiang" and spots[key].enabled
	actors["module"].visible = false
	_spot("backup", "備份帳冊", at("mirror", 16.6, -41.1), "拿走")
	game.hud.show_banner("主紀錄毀了", "去備份間", "許予安：先不要難過，還有一份備份！走廊左邊最裡面，快去。")


func fail(why: String) -> void:
	if fail_note.is_empty() and state.key() in LIVE: fail_note = why + "回這一段開頭，再來一次"


# ---- 給主程式用 ----
func status() -> String:
	match "%d:%s" % [state.mission, state.key()]:
		"0:bag": return "證物袋 %d／3" % state.bag.size()
		"1:convoy":
			var next := INF
			for truck: Node in trucks.values():
				if truck.state == "parked": next = minf(next, truck.depart_at - clock)
			return "要攔 07、31｜已攔 %d／2\n%s" % [state.trucks.size(), "下一台 %d 秒後發車" % ceili(maxf(0, next)) if is_finite(next) else "四台都出發了"]
		"2:gather":
			var parts: Array[String] = []
			for id: String in evacuees:
				var person: Node = evacuees[id]
				var who: String = str(state.definition()["speakers"][id]["name"]).substr(1)
				parts.append("%s %s" % [who, "到了" if person.done else "%d" % roundi(person.nerve) if person.following else "還沒帶"])
			return "　".join(parts) + "\n%s" % ("已換班" if shift_done else "%d 秒後換班" % ceili(shift_time() - clock))
		"3:secure":
			if state.backup: return "主紀錄已毀｜拿備份帳冊"
			return "帳冊 %s｜硬碟 %s%s" % ["拿到" if ledger else "還沒", "拿到" if module else "還沒", "\n銷毀倒數 %d 秒" % ceili(alarm) if alarm >= 0.0 else ""]
	return ""


func interactables() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for spot: Node in spots.values():
		if is_instance_valid(spot) and spot.enabled and hold.get("id", "") != spot.object_id: result.append(spot)
	return result


func fighting() -> bool:
	var here: Vector3 = game.player.global_position
	for guard: Node in guards:
		if is_instance_valid(guard) and guard.health > 0.0 and guard.global_position.distance_to(here) < 8.0: return true
	if state.key() == "convoy":
		for truck: Node in trucks.values():
			if not truck.done() and truck.global_position.distance_to(here) < 6.0: return true
	return false


func target_position() -> Vector3:
	var here: Vector3 = game.player.global_position
	match "%d:%s" % [state.mission, state.key()]:
		"0:meet", "0:board", "3:deliver": return SHOP
		"0:travel": return at("reception", 14, 0)
		"0:surong": return at("reception", 12.6, 1.4)
		"0:bag": return at("reception", 12.4, -1.0) if state.bag.size() == 3 else at("reception", 6, 0)
		"1:travel": return at("yard", 0, -58)
		"1:convoy":
			var best := at("yard", 0, 16)
			var soonest := INF
			for plate: String in state.TRUCKS:
				var truck: Node3D = trucks.get(plate)
				if truck and not truck.done() and truck.has_meta("read"):
					var left: float = truck.remaining() + maxf(0.0, truck.depart_at - clock) * 6.0
					if left < soonest:
						soonest = left
						best = truck.global_position
			return best
		"1:cargo": return spots["cargo"].global_position if spots.has("cargo") else at("yard", 0, 16)
		"2:travel", "2:plan": return at("mirror", -14.2, 45.0)
		"2:gather":
			var nearest := INF
			var goal := walk_goal()
			for person: Node3D in evacuees.values():
				if person.done: continue
				var point: Vector3 = person.global_position if not person.following else (game.car.global_position if person.riding else walk_goal())
				if here.distance_to(point) < nearest:
					nearest = here.distance_to(point)
					goal = point
			if nearest == INF and state.plan["box"] and box_state != "loaded": goal = game.car.global_position if box_state == "carried" else at("mirror", -39.4, 17.0)
			return goal
		"2:leave": return DROP
		"3:travel", "3:exit": return at("mirror", 20, -9.5)
		"3:secure":
			if state.backup: return at("mirror", 16.6, -41.1)
			return at("mirror", 41.0, -29.0) if ledger else at("mirror", 16.4, -25.2)
	return SHOP


func checkpoint() -> Vector3:
	match state.mission:
		1: return at("yard", -4, -67, 0.2)
		2: return at("mirror", -12, 48, 0.2)
		3: return at("mirror", 20, -7.0, 0.2)
	return Vector3(-56, 0.2, 52)


func place_player() -> void:
	var player: CharacterBody3D = game.player
	game.car.force_release()
	game.bicycle.force_release()
	player.global_position = checkpoint()
	player.velocity = Vector3.ZERO
	var look := target_position() - player.global_position
	player.reset_view(PI + atan2(look.x, look.z))


func retry() -> void:
	state.retry()
	_announce = false
	place_player()
	sync(true)
	if state.mission == 1: game.car.global_position = at("yard", -9, -66, 0.12)
	elif state.mission == 2: game.car.global_position = at("mirror", -10, 30, 0.12)
	if state.mission in [1, 2]: game.car.rotation.y = 0.0 if state.mission == 1 else PI
	game._notice("回到這一段開頭了，再來一次")


## 讀檔之後：即時段落從檢查點開始，其他段落留在原地。
func resumed() -> void:
	_limit_view(false)
	_key = ""
	_announce = false
	interior = 0.0
	if state.key() in LIVE:
		sync(true)
		place_player()
	else: sync(true)


func stop() -> void:
	_limit_view(false)
	_key = ""
	_announce = false
	interior = 0.0
	_clear()
	ensure_places()
	_contacts()
	readout.refresh("")
