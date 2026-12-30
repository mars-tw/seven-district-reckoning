extends Node3D
const BootTraceScript = preload("res://scripts/systems/boot_trace.gd")
const SoftwareBudgetScript = preload("res://scripts/systems/software_render_budget.gd")

const PlayerScript = preload("res://scripts/player/player_controller.gd")
const VehicleScript = preload("res://scripts/vehicles/arcade_vehicle.gd")
const GuardScript = preload("res://scripts/combat/guard.gd")
const ObjectScript = preload("res://scripts/world/interactable.gd")
const RescueScript = preload("res://scripts/world/rescue.gd")
const MissionScript = preload("res://scripts/missions/mission_manager.gd")
const HUDScript = preload("res://scripts/ui/game_hud.gd")
const SaveScript = preload("res://scripts/save/save_manager.gd")
const OptionalScript = preload("res://scripts/content/optional_content.gd")
const CityScript = preload("res://scripts/world/district_life.gd")
const ContentWorldScript = preload("res://scripts/content/content_world.gd")
const TouchScript = preload("res://scripts/ui/mobile_touch_controls.gd")
const RevisitScript = preload("res://scripts/content/chapter_revisits.gd")
const SystemsScript = preload("res://scripts/systems/district_systems.gd")
const StreetScript = preload("res://scripts/systems/street_state.gd")
const UrbanScript = preload("res://scripts/world/urban_detail.gd")
const ContactShadowScript = preload("res://scripts/world/contact_shadow.gd")
const TaiwanLifeScript = preload("res://scripts/content/taiwan_life.gd")
const TaiwanActivitiesScript = preload("res://scripts/content/taiwan_activities.gd")
const TaiwanActivityPanelScript = preload("res://scripts/ui/taiwan_activity_panel.gd")
const TaiwanWorldScript = preload("res://scripts/content/taiwan_world.gd")
const TaiwanExpansionScript = preload("res://scripts/world/taiwan_expansion.gd")
const DeviceScript = preload("res://scripts/systems/device_profiles.gd")
const HitFeedbackScript = preload("res://scripts/systems/hit_feedback.gd")
const BeaconScript = preload("res://scripts/world/objective_beacon.gd")
const EvidenceInspectorScript = preload("res://scripts/ui/evidence_inspector.gd")
const RunRecordsScript = preload("res://scripts/systems/run_records.gd")
const StoryIntroScript = preload("res://scripts/ui/story_intro.gd")
const MusicScript = preload("res://scripts/systems/music_director.gd")
const FraudCaseScript = preload("res://scripts/content/fraud_case.gd")
const InvestigationScript = preload("res://scripts/content/content_investigations.gd")
const InvestigationPanel = preload("res://scripts/ui/investigation_panel.gd")
const RewardAdsScript = preload("res://scripts/systems/reward_ads.gd")
const ChapterTwoScript = preload("res://scripts/missions/chapter_two.gd")
const ChapterFieldScript = preload("res://scripts/chapter2/field.gd")
const ChapterPanelScript = preload("res://scripts/ui/chapter_two_panel.gd")
const PropsScript = preload("res://scripts/world/street_props.gd")
const PurseScript = preload("res://scripts/systems/purse.gd")
const CommissionsScript = preload("res://scripts/content/commissions.gd")
const RouteScript = preload("res://scripts/systems/street_route.gd")
const TransferScript = preload("res://scripts/save/save_transfer.gd")
const WardrobeScript = preload("res://scripts/world/wardrobe.gd")
const GlowScript = preload("res://scripts/world/target_glow.gd")
const PeopleScript = preload("res://scripts/world/people.gd")
const CarsScript = preload("res://scripts/world/street_cars.gd")
const SoundsScript = preload("res://scripts/systems/sounds.gd")
const NightScript = preload("res://scripts/world/street_night.gd")

var player: CharacterBody3D
var missions: Node
var hud: CanvasLayer
var car: CharacterBody3D
var bicycle: CharacterBody3D
var objects: Dictionary = {}
var people: Dictionary = {}
var guards: Dictionary = {}
var targets: Dictionary = {}
var route_done: Dictionary = {}
var nearest: Node3D
var nearest_vehicle: CharacterBody3D
var play_started: bool = false
var mission_state: int = 0
var heat: float = 0.0
var heat_clock: float = 0.0
var seconds_played: float = 0.0
var info_text: String = ""
var info_time: float = 0.0
var checkpoint_state: Dictionary = {}
var freeze_events: bool = false
var is_test_mode: bool = false
var optional: Node
var city_life: Node3D
var content_world: Node
var touch_controls: CanvasLayer
var _web_callback_ref
var _web_window
var _web_clock: float = 0
var base_obstacle_bounds: Array[AABB] = []
var district_systems: Node
var street_state: RefCounted
var urban_detail: Node3D
var district_environment: WorldEnvironment
var district_sun: DirectionalLight3D
var _light_clock: float = 0.0
var contact_people: Array[Node3D] = []
var _relocated_save: bool = false
var taiwan_life: Node
var taiwan_activities: Node
var activity_panel: RefCounted
var taiwan_world: Node3D
var taiwan_expansion: Node3D
var device_profiles: Node
var _device_settings: Dictionary = {}
const WORLD_RADIUS: float = 400.0
## 要用工具敲的東西；其他都是走過去按互動。
const HITTABLE := ["practice_hit", "destroy_target", "scam_board", "street_hit"]
## 任務寫「關掉或砸掉」的招牌：互動和攻擊兩顆鈕都要在，手機上才砸得到。
const EITHER_WAY := ["disable_sign"]
## 招生看板：x、z、面向。轉運站前、停車場口、前站廣場和舊街口都有。
const SCAM_BOARDS := [Vector3(93.5, 24, -90), Vector3(93.5, 46, -90), Vector3(87, 31, 12), Vector3(90, 38, 172), Vector3(91, 88, -78), Vector3(-28.5, -85.5, 8), Vector3(28.5, -85.5, -6), Vector3(-95.5, 22, 82)]
const StartupScript = preload("res://scripts/systems/startup_progress.gd")
var startup_complete := false
var expansion_complete := false
var _title_world_hidden := false
var _title_previous_disable_3d := false
var _title_viewport: Viewport
var _startup_started := false
var _startup_progress: RefCounted
# R1 fun/polish layer.
var hit_feedback: Node3D
var objective_beacon: Node3D
const Crew = preload("res://scripts/systems/crew.gd")
var crew := Crew.new()
var purse: RefCounted
var commissions: RefCounted
var wardrobe: Node
var night: Node3D
var street_route: RefCounted
var _near_glow: RefCounted
var run_records: RefCounted
var music: Node
var story_intro: CanvasLayer
var sounds: Node
var _music_clock := 0.0
var _win_until := 0.0
var _last_car_speed := 0.0
var _last_bike_speed := 0.0
var _skid_wait := 0.0
var _pass_wait := 0.0
var _feedback_mission: int = -1
var _feedback_objective: int = -1
var _shop_camera: Camera3D
var _entry_tip := false
var _fight_tip := false
var _route_side := false
var revisits: Node
var fraud_case: RefCounted
var _interrupted_case := ""
var investigations: RefCounted
var investigation_panel: CanvasLayer
var reward_ads: Node
var chapter_two: RefCounted
var chapter_field: Node3D
var chapter_panel: CanvasLayer
var _lit_interior := 0.0
var _lit_rain := -1.0
var _shop_key: SpotLight3D
var _edge_light: DirectionalLight3D
var _ad_muted := false
## 最近一次存檔的結果。寫不進去時不能跟玩家說存好了。
var save_error := OK
var _load_waiting := false
## 標題畫面改的設定，讀檔後要留著，不被存檔裡的舊設定蓋回去。
var _title_settings: Dictionary = {}
var _deferred_actor_visuals: Array[Dictionary] = []

func _ready() -> void:
	BootTraceScript.mark("main_scene_ready")
	if _startup_started: return
	_startup_started = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	_startup_progress = StartupScript.new()
	_startup_progress.setup(self)
	if not await _startup_progress.first_frame(): return
	street_state = StreetScript.new()
	street_state.world_radius = WORLD_RADIUS-5.0
	street_state.reset()
	if Engine.has_meta("seven_district_preferences"):
		street_state.from_dict(Engine.get_meta("seven_district_preferences"))
		Engine.remove_meta("seven_district_preferences")
	# 正式包不認任何指令參數；測試開關只有編輯器執行檔才有。
	is_test_mode = OS.has_feature("editor") and "--self-test" in OS.get_cmdline_user_args()
	_register_inputs()
	_create_lighting()
	if not await _startup_progress.checkpoint(0,true): return
	_startup_progress.phase("base_world")
	if not await _create_world(): return
	missions = MissionScript.new()
	add_child(missions)
	optional = OptionalScript.new()
	add_child(optional)
	district_systems = SystemsScript.new()
	add_child(district_systems)
	taiwan_life = TaiwanLifeScript.new()
	add_child(taiwan_life)
	taiwan_activities = TaiwanActivitiesScript.new()
	add_child(taiwan_activities)
	if not await _startup_progress.checkpoint(0,true): return
	_startup_progress.phase("actors")
	if not await _startup_progress.checkpoint(0,true): return
	player = PlayerScript.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.name = "Player"
	add_child(player)
	player.position = Vector3(-56, 0.2, 52)
	if not await _startup_progress.checkpoint(1,true): return
	player.setup_visual(_model("hero"))
	BootTraceScript.mark("hero_instance_complete")
	if not await _startup_progress.checkpoint(1,true): return
	player.interaction_requested.connect(_interact)
	player.mount_requested.connect(_mount)
	player.health_changed.connect(_on_health)
	player.attacked.connect(_on_attack)
	if not await _create_vehicles(): return
	if not await _startup_progress.checkpoint(1,true): return
	if not await _create_guards(): return
	if not await _startup_progress.checkpoint(1,true): return
	if not await _create_rescues(): return
	if not await _startup_progress.checkpoint(1,true): return
	_polish_characters()
	_startup_progress.phase("district_life")
	city_life = CityScript.bootstrap(self)
	city_life.process_mode = Node.PROCESS_MODE_PAUSABLE
	city_life.setup(player)
	if not await _startup_progress.checkpoint(0,true): return
	_startup_progress.phase("content_world")
	content_world = ContentWorldScript.new()
	add_child(content_world)
	content_world.setup(self, optional, player)
	if not await _startup_progress.checkpoint(0,true): return
	_startup_progress.phase("contacts")
	if not await _create_contact_people(): return
	for model: Node3D in contact_people: _apply_character_rim(model)
	if not await _startup_progress.checkpoint(0,true): return
	_startup_progress.phase("expansion_terrain")
	taiwan_expansion = TaiwanExpansionScript.new()
	taiwan_expansion.name = "TaiwanExpansion"
	add_child(taiwan_expansion)
	if not await taiwan_expansion.prepare_world(player): return
	if not await _startup_progress.checkpoint(0,true): return
	_startup_progress.phase("bindings")
	hud = HUDScript.new()
	add_child(hud)
	hud.bind_missions(missions)
	hud.bind_optional(optional)
	hud.bind_systems(district_systems,street_state)
	hud.bind_life(taiwan_life,{"start":_start_life_task,"route":_choose_life_route,"act":_act_life_station,"cancel":_cancel_life_task,"mark":_mark_life_station,"discover":_discover_life_station,"resume":_resume,"activities":_open_activities,"activity_station":_open_station_activity})
	activity_panel = TaiwanActivityPanelScript.new()
	activity_panel.setup(hud,taiwan_activities,{"start":_start_activity,"input":_activity_input,"visit":_visit_activity_station,"cancel":_cancel_activity,"mark":_mark_life_station,"resume":_resume_activity,"close":_open_life})
	hud.bind_activities(taiwan_activities)
	hud.life_requested.connect(_open_life)
	hud.device_selected.connect(_select_device)
	var all_bounds: Array[AABB] = base_obstacle_bounds.duplicate()
	all_bounds.append_array(city_life.get_obstacle_bounds())
	var all_regions: Array[Dictionary] = city_life.get_districts()
	var map_points: Dictionary = {"car":Vector2(car.position.x,car.position.z),"bicycle":Vector2(bicycle.position.x,bicycle.position.z),"mei_shop":Vector2(-58,57),"safe_point":Vector2(-46,42)}
	for id: String in taiwan_life.stations:
		var p: Array = taiwan_life.stations[id]["position"]
		map_points[id] = Vector2(float(p[0]),float(p[1]))
	hud.setup_district_map(all_regions,all_bounds,map_points)
	var empty_roads: Array[Dictionary] = []
	hud.set_expanded_map(WORLD_RADIUS,empty_roads)
	hud.supplies_requested.connect(_open_supplies)
	hud.waypoint_selected.connect(_set_waypoint)
	hud.waypoint_cleared.connect(func() -> void: street_state.has_waypoint = false)
	hud.setting_changed.connect(_setting_changed)
	hud.new_game_requested.connect(_new_game)
	hud.resume_requested.connect(_resume)
	hud.case_continue_requested.connect(_continue_case)
	hud.save_requested.connect(_save)
	hud.load_requested.connect(_load)
	hud.has_save = func() -> bool: return SaveScript.has_save(_save_slot())
	hud.retry_requested.connect(_retry)
	hud.quit_requested.connect(func() -> void: get_tree().quit())
	hud.branch_selected.connect(func(branch: String) -> void: _event("select_branch", branch); _resume())
	touch_controls = TouchScript.new()
	add_child(touch_controls)
	hud.menu_opened.connect(touch_controls.release_all)
	hud.menu_opened.connect(_end_shop_shot)
	touch_controls.camera_step.connect(player.nudge_camera)
	hud.camera_requested.connect(player.nudge_camera)
	touch_controls.phone_requested.connect(hud.show_book)
	hud.touch = touch_controls
	touch_controls.pause_requested.connect(hud.show_pause)
	touch_controls.map_requested.connect(func() -> void: if play_started: hud.show_district_map())
	taiwan_life.notice.connect(_notice)
	taiwan_activities.notice.connect(_notice)
	taiwan_life.completed.connect(func(_id: String,_result: Dictionary) -> void: _notice("街坊的工作做完了，存檔時會一起存"))
	optional.notice.connect(_notice)
	optional.rewarded.connect(_optional_rewarded)
	district_systems.notice.connect(_notice)
	district_systems.updated.connect(_refresh_system_stats)
	missions.updated.connect(_on_mission_updated)
	missions.mission_completed.connect(_on_mission_completed)
	missions.chapter_completed.connect(_on_chapter_complete)
	_setup_fun_layer()
	revisits = RevisitScript.new()
	revisits.persist = not is_test_mode and not Engine.has_meta("seven_district_no_records")
	add_child(revisits)
	revisits.notice.connect(func(text: String) -> void: hud.show_toast(text); _notice(text))
	revisits.completed.connect(func(_id: String) -> void: _play_sfx("mission"); hud.show_revisits())
	hud.bind_revisits(revisits,_start_revisit)
	fraud_case = FraudCaseScript.new()
	fraud_case.changed.connect(_case_changed)
	hud.bind_fraud_case(fraud_case)
	investigations = InvestigationScript.new()
	investigations.changed.connect(func() -> void: _save(false); hud._refresh_mission())
	investigation_panel = InvestigationPanel.new()
	add_child(investigation_panel)
	investigation_panel.setup(hud,investigations)
	var investigation_field := preload("res://scripts/content/investigation_field.gd").new()
	add_child(investigation_field)
	investigation_field.setup(self,investigations)
	hud.investigations = investigations
	hud.investigation_panel = investigation_panel
	reward_ads = RewardAdsScript.new()
	add_child(reward_ads)
	reward_ads.reward_waiting.connect(_claim_supply)
	reward_ads.note.connect(hud.show_message)
	reward_ads.changed.connect(_ads_changed)
	hud.bind_ads(reward_ads)
	chapter_two = ChapterTwoScript.new()
	chapter_panel = ChapterPanelScript.new()
	add_child(chapter_panel)
	chapter_panel.setup(hud,chapter_two)
	chapter_field = ChapterFieldScript.new()
	add_child(chapter_field)
	chapter_field.setup(self,chapter_two,chapter_panel)
	chapter_two.mission_completed.connect(_on_chapter_mission)
	chapter_two.updated.connect(hud._refresh_mission)
	hud.bind_chapter(chapter_two,_enter_chapter_two)
	purse = PurseScript.new()
	purse.sources = func() -> Dictionary: return {"crew":crew.earnings(),"supply":district_systems.credits,"life":taiwan_life.cash,"vouchers":int(missions.parts_vouchers)+int(optional.wallet)+int(chapter_two.vouchers)}
	commissions = CommissionsScript.new()
	commissions.setup(self)
	wardrobe = WardrobeScript.new()
	add_child(wardrobe)
	wardrobe.setup(self,purse)
	hud.purse = purse
	hud.crew_host = self
	hud.shop_changed = crew_changed
	hud.commissions = commissions
	hud.wardrobe = wardrobe
	hud.heal = func() -> void: player.heal(100.0)
	hud.export_code = _export_code
	hud.accept_code = _accept_code
	hud.can_restore = _valid_world_save
	hud.save_card = func() -> Dictionary: return TransferScript.card(_snapshot(false) if play_started else SaveScript.load_state(_save_slot()))
	device_profiles = DeviceScript.new()
	add_child(device_profiles)
	device_profiles.profile_changed.connect(_device_changed)
	_initialize_device()
	_refresh_system_stats()
	_apply_preferences(false)
	if not _startup_progress.running(): return
	if not _startup_progress.release_to_play(): return
	startup_complete = true
	var first_time:=first_visit(DisplayServer.get_name(),SaveScript.has_save(_save_slot()))
	if not first_time:
		hud.show_title()
		if music: music.play("title")
	# The title is a CanvasLayer. Suspending its 3D backdrop on mobile keeps
	# the Start button responsive while the outer neighbourhood is constructed.
	if OS.has_feature("mobile") and not first_time: _set_title_world_hidden(true)
	print("SEVEN_TITLE "+JSON.stringify({"menu":hud.get_menu_mode(),"world_render_suspended":_title_world_hidden,"loading_layer_visible":is_instance_valid(_startup_progress._layer) and _startup_progress._layer.visible}))
	set_process(true)
	set_physics_process(true)
	set_process_unhandled_input(true)
	_setup_web_bridge()
	# 第一次打開、這支手機還沒有進度：不停在首頁，直接站在車店門口開始。
	if first_time: _start_story.call_deferred()
	# The title is drawn and its Start button is live before outer kits are baked.
	# This coroutine keeps the original expansion order and continues through pause.
	call_deferred("_complete_expansion_background")
	if Engine.has_meta("seven_district_autostart"):
		Engine.remove_meta("seven_district_autostart")
		_new_game()

static func first_visit(display: String, saved: bool) -> bool:
	return display != "headless" and not saved

func _complete_expansion_background() -> void:
	if not await _startup_progress.playable_frame(): return
	# 第一個街景畫面後先接車店的天色、招牌和路面，外圈街區建完後沿用同一批燈。
	var weather := NightScript.new()
	add_child(weather)
	weather.start_rain(self)
	if not _startup_progress._software_renderer:
		night = weather
		night.setup(self)
		night.set_quality(street_state.quality)
		night.open_frontage()
		if not await _startup_progress.checkpoint(1,true): return
	# Distant mission actors keep their save IDs and physics definitions, but
	# load real skeletal visuals after Start is already responsive.
	_startup_progress.phase("actors")
	for actor: Dictionary in _deferred_actor_visuals:
		if not await _startup_progress.checkpoint(1,true): return
		var node: Node3D = actor.node
		if actor.guard: node.setup_visual(_model(actor.model))
		else: node.attach_visual(_model(actor.model))
		_apply_character_rim(node)
		node.visible = true; node.process_mode = Node.PROCESS_MODE_PAUSABLE
	_deferred_actor_visuals.clear()
	_startup_progress.phase("urban_detail")
	urban_detail = await UrbanScript.bootstrap(self)
	if not _startup_progress.running() or not is_instance_valid(urban_detail): return
	if not await urban_detail.setup(player): return
	if not _startup_progress.running(): return
	_apply_urban_material_quality()
	# UrbanDetail arrived after the first device-profile pass. Apply the active
	# visibility/shadow budget before building another streamed district.
	device_profiles.apply_scene(self,player)
	_set_sun_budget()
	_startup_progress.phase("expansion")
	taiwan_expansion.seed_streaming_profile(_device_settings)
	if not await taiwan_expansion.build_world():
		if _startup_progress.running(): push_error("TaiwanExpansion did not complete; core remains playable")
		return
	if not _startup_progress.running(): return
	_startup_progress.phase("taiwan_world")
	taiwan_world = TaiwanWorldScript.new()
	add_child(taiwan_world)
	taiwan_world.setup(self,taiwan_life,player)
	if not await _startup_progress.checkpoint(0,true): return
	var all_bounds: Array[AABB] = base_obstacle_bounds.duplicate()
	all_bounds.append_array(city_life.get_obstacle_bounds())
	all_bounds.append_array(taiwan_expansion.get_obstacle_bounds())
	var all_regions: Array[Dictionary] = city_life.get_districts()
	all_regions.append_array(taiwan_expansion.get_regions())
	var map_points: Dictionary = {"car":Vector2(car.position.x,car.position.z),"bicycle":Vector2(bicycle.position.x,bicycle.position.z),"mei_shop":Vector2(-58,57),"safe_point":Vector2(-46,42)}
	for id: String in taiwan_life.stations:
		var p: Array = taiwan_life.stations[id]["position"]
		map_points[id] = Vector2(float(p[0]),float(p[1]))
	hud.setup_district_map(all_regions,all_bounds,map_points)
	hud.set_expanded_map(WORLD_RADIUS,taiwan_expansion.get_navigation_roads())
	street_route = RouteScript.new()
	street_route.build(all_bounds,WORLD_RADIUS)
	if not _device_settings.is_empty():
		taiwan_world.apply_profile(_device_settings)
		taiwan_expansion.apply_profile(_device_settings)
		device_profiles.apply_scene(self,player)
		_set_sun_budget()
	taiwan_expansion.set_hour(street_state.hour)
	if not await _startup_progress.checkpoint(0,true): return
	if night: night.build()
	wardrobe.apply()
	if not _startup_progress.running() or not _startup_progress.finish(): return
	expansion_complete = true
	if chapter_two.running(): chapter_field.sync()
	else: chapter_field.ensure_places()
	if _load_waiting and hud.get_menu_mode() == "title": _load()
	_load_waiting = false
	# 自動檢查放在不會匯出的 tests/，正式包裡沒有這段程式。
	if is_test_mode and ResourceLoader.exists("res://tests/integration_checks.gd"):
		var checks: RefCounted = load("res://tests/integration_checks.gd").new()
		set_meta("integration_checks",checks) # 檢查跑到一半會等待，要有人拿著它。
		checks.run(self)

func _register_inputs() -> void:
	var keys: Dictionary = {"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"parry": KEY_V, "dodge": KEY_C, "sprint": KEY_SHIFT, "jump": KEY_SPACE, "brake": KEY_SPACE, "interact": KEY_E, "mount": KEY_F,
		"cycle_weapon": KEY_Q, "reset_vehicle": KEY_R, "pause": KEY_ESCAPE, "phone": KEY_TAB,
		"quick_save": KEY_F5, "quick_load": KEY_F9, "district_map":KEY_M,"life_jobs":KEY_J}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		InputMap.action_add_event(action, event)
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mouse)

func _unhandled_input(event: InputEvent) -> void:
	if not startup_complete: return
	if chapter_panel.is_open(): return
	if event.is_action_pressed("pause") and play_started:
		if get_tree().paused:
			_resume()
		else:
			hud.show_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("phone") and play_started:
		hud.show_phone()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("district_map") and play_started:
		if hud.get_menu_mode()=="map": _resume()
		else: hud.show_district_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("life_jobs") and play_started:
		_open_life()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_save") and play_started:
		_save()
	elif event.is_action_pressed("quick_load"):
		_load()

func _process(delta: float) -> void:
	if not startup_complete: return
	_update_web_bridge(delta)
	if music: music.set_ducked(play_started and hud.is_menu_open())
	# R1: a slow orbit gives the title screen a living street backdrop.
	if not play_started and hud.get_menu_mode() == "title" and player: player.nudge_camera(delta * 0.06)
	if optional:
		optional.set_paused(get_tree().paused)
	if district_systems and district_systems.paused != get_tree().paused:
		district_systems.set_paused(get_tree().paused)
	if taiwan_life: taiwan_life.set_paused(get_tree().paused)
	if taiwan_activities:
		var culture_open: bool = play_started and hud._mode=="culture_activity"
		var walk_active: bool = play_started and not get_tree().paused and taiwan_activities.status=="active" and taiwan_activities.activities[taiwan_activities.active_id]["kind"]=="walk"
		taiwan_activities.set_paused(not (culture_open or walk_active))
		if culture_open: taiwan_activities.advance_time(delta)
	if not play_started or get_tree().paused: return
	if not expansion_complete and (absf(player.global_position.x)>145 or absf(player.global_position.z)>145):
		# Outer scenery/colliders are committed together, district by district.
		# Keep the player on known core ground until that full world is ready.
		if player.mounted_vehicle: player.mounted_vehicle.reset()
		var boundary_position := _safe_saved_position(Vector3(clampf(player.global_position.x,-130,130),.2,clampf(player.global_position.z,-130,130)))
		if absf(boundary_position.x)>145 or absf(boundary_position.z)>145:
			boundary_position = Vector3(-56,.2,52)
		player.global_position = boundary_position
		player.velocity = Vector3.ZERO
		_notice("外圍街區還在載入，先在這一區繞繞。")
	seconds_played += delta
	if crew.tick(delta):
		crew_changed()
		_play_sfx("objective")
		if save_error == OK:
			hud.show_toast("%s帶回第 %d 封信，補給金 +%d" % [crew.helper(),crew.found,50 if crew.found == 2 else 60])
	if _shop_camera and (seconds_played >= 1.85 or Vector2(player.velocity.x, player.velocity.z).length_squared() > 0.5 or player._look_hold > 0.0 or player.mounted_vehicle):
		_end_shop_shot()
	if revisits: revisits.advance(delta)
	taiwan_life.advance_time(delta)
	street_state.advance(delta)
	_update_daylight(delta)
	district_systems.record_walk(player.global_position,delta,player.mounted_vehicle==null,player.is_on_floor())
	optional.advance_time(delta)
	content_world.step(delta)
	heat_clock += delta
	if heat_clock > 10.0:
		heat_clock = 0
		heat = maxf(0.0, heat - 1.0)
	missions.scores["heat_level"] = int(ceil(heat))
	chapter_field.tick(delta)
	if get_tree().paused: return
	var active_target: String = missions.get_target_key()
	if missions.mission_index == 1 and missions.current_objective == 0:
		active_target = _approach_station(active_target)
	if chapter_two.running():
		targets["chapter_two"] = chapter_field.target_position()
		active_target = "chapter_two"
	if optional.status == "active":
		var optional_targets: Array[String] = optional.get_active_target_keys()
		if not optional_targets.is_empty(): active_target = optional_targets[0]
	if taiwan_life.status in ["active","returning"] and not taiwan_life.get_target_key().is_empty(): active_target = taiwan_life.get_target_key()
	if taiwan_activities.status=="active" and not taiwan_activities.get_target_key().is_empty(): active_target = taiwan_activities.get_target_key()
	if revisits and revisits.active >= 0:
		targets["chapter_revisit"] = revisits.target_position()
		active_target = "chapter_revisit"
	if street_state.has_waypoint:
		targets["custom_waypoint"] = Vector3(street_state.waypoint.x,0.1,street_state.waypoint.y)
		active_target = "custom_waypoint"
		if Vector2(player.position.x,player.position.z).distance_to(street_state.waypoint)<3:
			street_state.has_waypoint = false
			_notice("到了")
	if investigations and investigations.pending() >= 0:
		targets["investigation"] = investigations.target_position()
		active_target = "investigation"
	elif investigations and not investigations.street_result().is_empty() and not investigations.street_at_source:
		targets["investigation"] = investigations.result_position()
		active_target = "investigation"
	if crew.guided:
		active_target = _crew_target()
		if targets.has(active_target) and player.global_position.distance_to(targets[active_target]) < 2.65:
			if is_instance_valid(player.mounted_vehicle):
				if info_time <= 0.0: _notice("到了，先下車再查看。")
			else:
				crew.guided = false
				_notice("到了，靠近後點互動。" if touch_controls.enabled else "到了，按 E 查看。")
	targets["car"] = car.position
	targets["bicycle"] = bicycle.position
	for id: String in guards:
		targets[id] = guards[id].position
	hud.set_map_markers(Vector2(player.global_position.x, player.global_position.z), Vector2(targets[active_target].x, targets[active_target].z) if targets.has(active_target) else Vector2.INF)
	_update_guidance(active_target,delta)
	_update_interaction()
	_update_routes()
	var prompt := ""
	if nearest:
		var event_type: Variant = nearest.get("event_name")
		prompt = ("左鍵｜" if event_type in HITTABLE else "E｜") + _caption(nearest)
	elif nearest_vehicle:
		prompt = "F｜騎自行車" if nearest_vehicle == bicycle else "F｜上車"
	if nearest and nearest.get("verb") != null: prompt = "E｜%s｜%s" % [nearest.verb,nearest.caption]
	if player.get("mounted_vehicle") != null:
		prompt = "F 下車　Space 煞車　R 把車拉回來"
	hud.notice_active = info_time > 0
	if info_time > 0:
		if not hud.notice_waits(): info_time -= delta
		prompt = info_text
	if touch_controls.enabled:
		prompt = prompt.replace("左鍵｜","點攻擊｜").replace("E｜","點互動｜").replace("F｜","")
		if player.mounted_vehicle and not hud.notice_active: prompt = "搖桿往前是油門，往後是倒車"
		touch_controls.set_weapon(player.equipped_weapon)
		touch_controls.set_vehicle_context(("bicycle" if player.mounted_vehicle == bicycle else "car") if player.mounted_vehicle else "" if nearest_vehicle == null else "bicycle" if nearest_vehicle == bicycle else "car")
		var verb := ""
		if nearest: verb = "攻擊" if nearest.get("event_name") in HITTABLE else "交談" if nearest.get("event_name") == "talk_mei" else str(nearest.verb) if nearest.get("verb") != null else "互動"
		if nearest and nearest==objects.get("mei") and fraud_case.stage in [2,3]:verb="續核對"
		if nearest and nearest == objects.get("fake_sign") and _can_damage_object("fake_sign"): verb = "斷電"
		if nearest and not player.mounted_vehicle:
			# R11: the prompt names the same word the yellow action button shows.
			# 短提示和「點交談」上下兩行一起顯示；對話比較長，先讓它講完，黃鍵上仍寫著動作。
			var action := "點交談，跟美晴核對收據" if verb=="交談" and active_target=="mei" else touch_prompt(verb,_caption(nearest))
			if not hud.notice_active: prompt = action
			elif info_text.length() <= 30 and not info_text.contains("\n") and get_viewport().get_visible_rect().size.y >= 480: prompt = info_text+"\n"+action
		if revisits and revisits.is_near(player.global_position,player.mounted_vehicle == null):
			verb = "核對" if revisits.step == 1 else "記錄"
			if not hud.notice_active: prompt = "點右下黃鍵｜"+revisits.active_text()
		touch_controls.set_interaction_context(verb if verb != "攻擊" else "")
		touch_controls.set_action_context(not player.equipped_weapon.is_empty() and ((nearest != null and (nearest.get("event_name") in HITTABLE or nearest.get("event_name") in EITHER_WAY)) or not guards.values().filter(func(g: Node3D) -> bool: return g.visible and g.health > 0 and g.global_position.distance_to(player.global_position) < 8.0).is_empty() or chapter_field.fighting()),player.mounted_vehicle != null)
		if player.mounted_vehicle == car:
			touch_controls.show_parking_action(absf(car.speed_mps) > 2.8 or (car.parking and absf(car.speed_mps) > 0.1))
		if touch_controls._context_attack and not player.mounted_vehicle:
			var threat := false
			for enemy: Node3D in guards.values() + chapter_field.guards:
				if is_instance_valid(enemy) and enemy.global_position.distance_squared_to(player.global_position) < 5.3 and enemy.punch_winding_up():
					threat = true
					break
			touch_controls.combat_cue(player.step_ready(), player.can_counter(), threat, player.can_throw(), player.can_parry())
	if investigations and investigations.nearby(player.global_position,player.mounted_vehicle == null):
		prompt = "點留證｜"+investigations.definition().documents[investigations.pending()].place if touch_controls.enabled else "E｜收下這份文件"
		touch_controls.set_interaction_context("留證")
	if investigations.street_at_source and not investigations.street_result().is_empty():
		touch_controls.set_interaction_context("互動")
	var weapon_value: Variant = player.get("weapon_id")
	if weapon_value == null:
		weapon_value = player.get("equipped_weapon")
	var health_value: Variant = player.get("health")
	var vehicle_caption: String = ""
	if player.get("mounted_vehicle") == car:
		vehicle_caption = "car"
	elif player.get("mounted_vehicle") == bicycle:
		vehicle_caption = "bicycle"
	var street_cue := false
	if not hud.notice_active and touch_controls.enabled:
		if player.mounted_vehicle == car and expansion_complete:
			var road_note: String = city_life.junction.driver_hint(car)
			if not road_note.is_empty():
				street_cue = true
				prompt = road_note
		elif not player.mounted_vehicle and nearest and (nearest.get("event_name") == "street_hit" or (active_target == "mei" and nearest == objects.get("mei"))):
			street_cue = true
	hud.update_status(float(health_value if health_value != null else 100), String(weapon_value if weapon_value != null else "none"), int(ceil(heat)), vehicle_caption, prompt, street_cue)
	hud.update_survival(player.stamina,player.maximum_stamina,street_state.time_text(),touch_controls.enabled)
	hud.update_world_vehicles(Vector2(car.position.x,car.position.z),Vector2(bicycle.position.x,bicycle.position.z))
	if player.global_position.y < -12 or absf(player.global_position.x) > WORLD_RADIUS or absf(player.global_position.z) > WORLD_RADIUS:
		if player.mounted_vehicle: player.mounted_vehicle.reset()
		player.global_position = Vector3(-56, 0.2, 52)
		player.velocity = Vector3.ZERO
		_notice("走太遠了，先帶你回車店")

func _create_lighting() -> void:
	var world := WorldEnvironment.new()
	district_environment = world
	var env := Environment.new()
	var software: bool = _startup_progress != null and _startup_progress._software_renderer
	env.background_mode = Environment.BG_SKY
	env.background_color = Color("af927e")
	var sky := Sky.new()
	# The iOS Simulator uses Apple's software OpenGL renderer. The authored
	# panorama remains the background; mobile lighting already uses a color
	# ambient, so do not bake an unused full-size reflection cubemap on camera creation.
	if OS.has_feature("mobile") or software:
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = load("res://assets/art/r8/dusk-sky.webp")
	sky.sky_material = sky_material
	env.sky = sky
	# R1: sky-tinted ambient (mixed with a warm fill colour) instead of a flat
	# grey fill, mild glow for the guidance beacon/sparks and a gentle grade.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.30
	if OS.has_feature("mobile"): env.ambient_light_sky_contribution = 0.0
	env.ambient_light_color = Color(0.69, 0.78, 0.86)
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if software else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.10
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.96
	env.adjustment_contrast = 1.02
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.76, 0.80)
	env.fog_density = 0.0014
	if software:
		env.glow_enabled = false
		env.adjustment_enabled = false
		env.fog_enabled = false
		BootTraceScript.mark("software_3d_budget", {"resolution_scale":0.5,"materials":"unshaded_textured","sky":"panorama"})
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.set_meta("device_original_shadow",true)
	district_sun = sun
	sun.rotation_degrees = Vector3(-37, -32, 0)
	sun.light_color = Color(1.0, 0.86, 0.69)
	sun.light_energy = 0.75
	sun.shadow_enabled = false
	sun.shadow_bias = 0.055
	sun.shadow_normal_bias = 1.25
	sun.directional_shadow_fade_start = 0.72
	add_child(sun)
	# 燈掛在工作區的街道側，斜照美晴和工作檯。背後原有店燈仍打在玻璃上。
	_shop_key = SpotLight3D.new()
	_shop_key.name = "BenchLight"
	_shop_key.position = Vector3(-53.15, 2.95, 55.0)
	_shop_key.spot_range = 5.8
	_shop_key.spot_angle = 42.0
	_shop_key.spot_attenuation = 0.60
	_shop_key.light_specular = 0.18
	_shop_key.shadow_enabled = false
	add_child(_shop_key)
	_shop_key.look_at(Vector3(-52.0, 1.38, 57.2))
	_edge_light = DirectionalLight3D.new()
	_edge_light.name = "SkyBounce"
	_edge_light.shadow_enabled = false
	_edge_light.light_specular = 0.22
	add_child(_edge_light)

## 只讓太陽投影。手機用單張近景陰影，桌機高畫質才分兩段畫到遠處。
func _set_sun_budget() -> void:
	var wide: bool = street_state.quality == "quality" and bool(_device_settings.get("shadows", false))
	district_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if wide else DirectionalLight3D.SHADOW_ORTHOGONAL
	district_sun.directional_shadow_max_distance = 58.0 if wide else (31.0 if street_state.quality == "quality" else 22.0)
	district_sun.shadow_enabled = street_state.quality != "performance" and not _startup_progress._software_renderer

func _create_world() -> bool:
	if not _startup_progress.running(): return false
	_ground(Vector3(0, -0.16, 0), Vector3(300, 0.30, 300), Color(0.50, 0.50, 0.45))
	if not await _startup_progress.checkpoint(): return false
	var shop_model: Node3D = _building("urban_shopfront",Vector3(-54,0,65),Vector3(16,8,8))
	if shop_model: shop_model.rotation.y = PI
	if not await preload("res://scripts/world/opening_street.gd").dress(self): return false
	if not await _startup_progress.checkpoint(): return false
	# Narrow arcade paving and asphalt forecourt have distinct materials.
	_ground(Vector3(-55,0.034,47),Vector3(28,0.025,30),Color("57514a"),false)
	if not await _startup_progress.checkpoint(): return false
	for x: float in [-62.0,-58.8,-55.6,-52.4]:
		_ground(Vector3(x,0.061,35),Vector3(0.10,0.01,5.5),Color("e5d9af"),false)
		if not await _startup_progress.checkpoint(): return false
	_ground(Vector3(-57.2,0.061,32.25),Vector3(9.6,0.01,0.10),Color("e5d9af"),false)
	if not await _startup_progress.checkpoint(): return false
	_ground(Vector3(0, 0.005, 0), Vector3(300, 0.06, 15), Color(0.14, 0.17, 0.19))
	if not await _startup_progress.checkpoint(): return false
	_ground(Vector3(0, 0.005, 0), Vector3(15, 0.06, 300), Color(0.14, 0.17, 0.19))
	if not await _startup_progress.checkpoint(): return false
	for z: float in [-76.0, 76.0]:
		_ground(Vector3(0, 0.005, z), Vector3(160, 0.06, 12), Color(0.16, 0.19, 0.20))
		if not await _startup_progress.checkpoint(): return false
	for x: float in [-76.0, 76.0]:
		_ground(Vector3(x, 0.005, 0), Vector3(12, 0.06, 160), Color(0.16, 0.19, 0.20))
		if not await _startup_progress.checkpoint(): return false
	for i: int in range(-7, 8):
		_ground(Vector3(i * 18.0, 0.046, 0), Vector3(7, 0.01, 0.12), Color(0.95, 0.89, 0.65), false)
		if not await _startup_progress.checkpoint(): return false
		_ground(Vector3(0, 0.046, i * 18.0), Vector3(0.12, 0.01, 7), Color(0.95, 0.89, 0.65), false)
		if not await _startup_progress.checkpoint(): return false
	for x: float in [-20.0, 22.0, 60.0, -58.0, 104.0, -108.0]:
		for z: float in [-42.0, -112.0]:
			var which := "office_tower_a" if int(absf(x)) % 3 == 0 else "office_tower_b"
			_building(which, Vector3(x, 0, z), Vector3(18, 30 + absf(x) * 0.15, 19))
			if not await _startup_progress.checkpoint(): return false
	_building("office_tower_c", Vector3(-59, 0, 90), Vector3(24, 14, 19))
	if not await _startup_progress.checkpoint(): return false
	_building("office_tower_c", Vector3(58, 0, 95), Vector3(23, 22, 19))
	if not await _startup_progress.checkpoint(): return false
	_ground(Vector3(37, 0.055, 32), Vector3(49, 0.1, 43), Color(0.67, 0.67, 0.61))
	if not await _startup_progress.checkpoint(): return false
	_dress_office(_place("office_lobby", Vector3(38, 0.1, 28)))
	if not await _startup_progress.checkpoint(): return false
	for i: int in range(14):
		var z: float = -115.0 + float(i) * 17.0
		# 中央幹道和南北兩條環路的行穿線要留空，燈桿也得避開車道。
		if absf(z) < 10.0 or absf(absf(z) - 76.0) < 9.0: continue
		_street_tree(Vector3(11, 0.04, z))
		if not await _startup_progress.checkpoint(): return false
		_street_tree(Vector3(-11, 0.04, z))
		if not await _startup_progress.checkpoint(): return false
		if i % 2 == 0 and absf(z + 5.0) > 9.0 and absf(absf(z + 5.0) - 76.0) > 7.0:
			_place("streetlight", Vector3(10, 0.04, z + 5))
			if not await _startup_progress.checkpoint(): return false
	for p: Vector3 in [Vector3(-52, 0, 39), Vector3(21, 0, 20), Vector3(59, 0, 21), Vector3(-38, 0, -15)]:
		_place("planter", p)
		if not await _startup_progress.checkpoint(): return false
		_place("bench", p + Vector3(3, 0, 1))
		if not await _startup_progress.checkpoint(): return false
	_add_object("mei", "美晴車店｜交談", "talk_mei", "", Vector3(-52, 0.10, 57), Vector3(1.5, 1.0, 0.8))
	if not await _startup_progress.checkpoint(): return false
	_add_object("supply_shop", "美晴車店｜進店、換裝", "supply_menu", "", Vector3(-58,0.10,57),Vector3(1.5,1.0,0.8))
	PropsScript.place(self, "supply_cabinet", Vector3(-58.6, 0.13, 60.35), 180.0)
	if not await _startup_progress.checkpoint(): return false
	for marker: Array in [
		["crew_lane","麵攤後巷｜看取件單",Crew.POINTS[1],"delivery_table"],
		["crew_up","車店樓梯｜上樓",Crew.POINTS[2],"side_gate"],
		["crew_down","樓梯口｜下樓",Vector3(-60.5,8.02,65.2),"side_gate"],
		["crew_roof","頂樓｜收信",Vector3(-49.0,8.02,65.0),"park_table"]]:
		_add_object(marker[0],marker[1],"visit_crew","",marker[2],Vector3(0.92,0.85,0.64))
		PropsScript.dress_as(self,objects[marker[0]],marker[3],180.0)
		if not await _startup_progress.checkpoint(): return false
	# Keep the walk from the stairwell to the letter clear along z = 65.
	for furnishing: Array in [
		["street_planter",-47.5,67.6,25.0],
		["park_bench",-50.1,67.2,180.0],
		["street_planter",-59.3,62.1,12.0],
		["park_bench",-56.9,62.1,0.0],
		["street_planter",-55.1,62.0,-16.0],
		["wood_crate",-51.8,62.3,-8.0],
		["wood_crate",-50.9,62.1,4.0],
		["street_planter",-49.1,62.1,17.0]]:
		var prop := PropsScript.place(self,furnishing[0],Vector3(furnishing[1],8.0,furnishing[2]),furnishing[3])
		PropsScript._solid(prop,PropsScript._height(prop))
		if not await _startup_progress.checkpoint(): return false
	PropsScript.place(self,"water_case",Vector3(-51.8,8.36,62.3),-8.0)
	PropsScript.place(self,"meal_bag",Vector3(-50.9,8.36,62.1),4.0)
	_add_object("phone", "查看失聯訊息", "read_phone", "", Vector3(-54, 0.10, 59), Vector3(0.5, 1.0, 0.4))
	if not await _startup_progress.checkpoint(): return false
	_add_object("wrench", "借用扳手", "pickup_wrench", "", Vector3(-48, 0.25, 56), Vector3(0.7, 0.5, 0.4))
	if not await _startup_progress.checkpoint(): return false
	_add_object("practice_1", "練習用的輪胎堆", "practice_hit", "", Vector3(-44, 0.05, 53), Vector3(1, 1.1, 0.4), true)
	if not await _startup_progress.checkpoint(): return false
	_add_object("practice_2", "練習用的輪胎堆", "practice_hit", "", Vector3(-41, 0.05, 53), Vector3(1, 1.1, 0.4), true)
	if not await _startup_progress.checkpoint(): return false
	_add_object("service_gate", "側門｜從旁邊繞進去", "alternate_route", "", Vector3(-21, 0.1, -14), Vector3(1.4, 1.4, 0.3))
	if not await _startup_progress.checkpoint(): return false
	_add_object("fake_sign", "恆曜假客服招牌", "disable_sign", "", Vector3(-37, 0.1, -21), Vector3(2.6, 1.7, 0.5), true)
	if not await _startup_progress.checkpoint(): return false
	_add_object("pass", "前站通行證", "collect_pass", "", Vector3(-33, 0.15, -26), Vector3(0.6, 0.8, 0.5))
	if not await _startup_progress.checkpoint(): return false
	_add_object("summary", "保存留言摘要", "collect_evidence", "", Vector3(-40, 0.15, -26), Vector3(0.7, 0.8, 0.5))
	if not await _startup_progress.checkpoint(): return false
	_add_object("mei_shop", "車店集合點", "return_shop", "", Vector3(-56, 0.1, 43), Vector3(1.1, 1.2, 0.3))
	if not await _startup_progress.checkpoint(): return false
	_add_object("shift_note", "保存輪班便條", "collect_evidence", "", Vector3(27, 0.1, 31), Vector3(0.6, 1.0, 0.5))
	if not await _startup_progress.checkpoint(): return false
	_add_object("branch_console", "前站總開關｜決定怎麼動手", "branch_menu", "", Vector3(32, 0.1, 25), Vector3(0.8, 1.2, 0.5))
	if not await _startup_progress.checkpoint(): return false
	for i: int in range(1, 4):
		_add_object("equipment_%d" % i, ["詐騙主機", "電話桌", "群發簡訊機"][i - 1], "destroy_target", "", Vector3(37 + i * 3, 0.1, 23), Vector3(1.5, 1.6, 0.8), true)
		if not await _startup_progress.checkpoint(): return false
	_add_object("record_1", "名冊檔案袋", "collect_evidence", "", Vector3(28, 0.15, 19), Vector3(0.6, 0.9, 0.5), true)
	if not await _startup_progress.checkpoint(): return false
	_add_object("record_2", "帳務報表", "collect_evidence", "", Vector3(31, 0.15, 19), Vector3(0.6, 0.9, 0.5), true)
	if not await _startup_progress.checkpoint(): return false
	_add_object("console", "前站總電源｜拉下來", "disable_console", "", Vector3(47, 0.1, 18), Vector3(1.2, 1.6, 0.8))
	if not await _startup_progress.checkpoint(): return false
	_add_object("bat_pickup", "撿起球棒", "pickup_weapon", "", Vector3(-22, 0.15, 14), Vector3(0.7, 0.5, 0.4))
	if not await _startup_progress.checkpoint(): return false
	_add_object("pulse_pickup", "撿起電擊器", "pickup_weapon", "", Vector3(19, 0.15, 22), Vector3(0.7, 0.5, 0.4))
	if not await _startup_progress.checkpoint(): return false
	# 恆曜擺在街上的招生看板，拆滿八樣就完成街區挑戰。編號沿用舊存檔的寫法。
	for i: int in SCAM_BOARDS.size():
		var spot: Vector3 = SCAM_BOARDS[i]
		_add_object("sandbox_%d" % i, "恆曜招生看板", "scam_board", "", Vector3(spot.x, 0.1, spot.y), Vector3(1.0, 1.5, 0.5), true)
		if not await _startup_progress.checkpoint(): return false
	var routes: Array[Vector3] = [Vector3(-75, 0.1, 25), Vector3(-75, 0.1, -55), Vector3(-15, 0.1, -75)]
	for i: int in range(3):
		targets["route_%d" % (i + 1)] = routes[i]
		PropsScript.place(self, "route_cone", routes[i] + Vector3(1.6, -0.04, 0.6), 30.0 * i)
		if not await _startup_progress.checkpoint(): return false
	targets["safe_point"] = Vector3(-46, 0.1, 42)
	PropsScript.place(self, "safe_corner", targets["safe_point"] + Vector3(2.2, -0.04, 1.4), 200.0)
	if not await _startup_progress.checkpoint(): return false
	return _startup_progress.running()

func _street_tree(where: Vector3) -> void:
	var tree := _place("tree", where)
	if not tree: return
	tree.rotation.y = PropsScript.tree_yaw(where)
	tree.scale = Vector3.ONE*(0.94+0.05*float(posmod(int(where.z),4)))

func _create_vehicles() -> bool:
	car = VehicleScript.new()
	car.process_mode = Node.PROCESS_MODE_PAUSABLE
	car.name = "Car"
	car.type = "car"
	car.position = Vector3(-57, 0.12, 35)
	add_child(car)
	car.setup_visual(_model("car"))
	if not await _startup_progress.checkpoint(1,true): return false
	bicycle = VehicleScript.new()
	bicycle.process_mode = Node.PROCESS_MODE_PAUSABLE
	bicycle.name = "Bicycle"
	bicycle.type = "bike"
	bicycle.position = Vector3(-48, 0.12, 45)
	add_child(bicycle)
	bicycle.setup_visual(_model("bicycle"))
	targets["car"] = car.position
	targets["bicycle"] = bicycle.position
	for vehicle: CharacterBody3D in [car, bicycle]: vehicle.exit_blocked.connect(_notice)
	return true

func _create_guards() -> bool:
	for i: int in range(1, 3):
		var guard: CharacterBody3D = GuardScript.new()
		guard.process_mode = Node.PROCESS_MODE_PAUSABLE
		guard.name = "guard_%d" % i
		guard.position = Vector3(-33 + i * 4, 0.15, -19)
		add_child(guard)
		guard.target = player
		guard.visible = false; guard.process_mode = Node.PROCESS_MODE_DISABLED
		_deferred_actor_visuals.append({"node":guard,"model":guard.actor_key(),"guard":true})
		guard.add_child(ContactShadowScript.new())
		var patrol: Array[Vector3] = [guard.position, guard.position + Vector3(6, 0, 4)]
		guard.patrol_points = patrol
		guard.defeated.connect(func() -> void: _event("defeat_guard", guard.name))
		guards[guard.name] = guard
		targets[guard.name] = guard.position
		if not await _startup_progress.checkpoint(1,true): return false
	preload("res://scripts/combat/street_prop.gd").place_at_gate(self)
	return true

func _create_rescues() -> bool:
	var positions: Dictionary = {"rescue_A": Vector3(25, 0.15, 29), "rescue_B": Vector3(29, 0.15, 34), "extra_A": Vector3(44, 0.15, 31), "extra_B": Vector3(48, 0.15, 31)}
	for id: String in positions:
		var person: CharacterBody3D = RescueScript.new()
		person.process_mode = Node.PROCESS_MODE_PAUSABLE
		var characters: Dictionary = {"rescue_A":"civilian_human","rescue_B":"ch2_zhou","extra_A":"yuan_human","extra_B":"extra_uncle"}
		person.configure(id, null)
		person.visible = false; person.process_mode = Node.PROCESS_MODE_DISABLED
		_deferred_actor_visuals.append({"node":person,"model":characters[id],"guard":false})
		add_child(person)
		person.position = positions[id]
		person.add_child(ContactShadowScript.new())
		person.target = player
		person.safe_arrival.connect(_safe_arrival)
		people[id] = person
		targets[id] = person.position
		if not await _startup_progress.checkpoint(1,true): return false
	return true

func _add_object(id: String, caption: String, event: String, model_name: String, p: Vector3, size: Vector3, can_break: bool = false) -> void:
	var object: StaticBody3D = ObjectScript.new()
	object.configure(id, caption, event, _model(model_name) if not model_name.is_empty() else null, size, can_break)
	object.damage_gate = _can_damage_object
	add_child(object)
	object.position = p
	object.text_label.visibility_range_end = 24.0
	object.text_label.font_size = 26
	object.text_label.pixel_size = 0.007
	object.text_label.visible = false
	object.used.connect(_use_object)
	object.destroyed.connect(_destroyed_object)
	object.hit_received.connect(_hit_object)
	objects[id] = object
	targets[id] = p
	if id.begins_with("sandbox_"):
		var index := int(id.trim_prefix("sandbox_"))
		PropsScript.dress_as(self, object, ["scam_a", "scam_b", "scam_c"][index % 3], SCAM_BOARDS[index].z)
	elif PropsScript.SETS.has(id) and not id.begins_with("SIDE_") and not id.begins_with("ACT_") and id != "optional_board": PropsScript.dress(self, object)

func _ground(p: Vector3, size: Vector3, color: Color, solid: bool = true) -> void:
	var body := StaticBody3D.new()
	body.position = p
	var render := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	render.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	# R1: large surfaces get a subtle world-space paving/asphalt grain instead
	# of a flat fill; thin road markings stay crisp.
	if size.x * size.z >= 40.0:
		material.albedo_texture = _ground_grain()
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * 0.16
	render.material_override = material
	body.add_child(render)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
	add_child(body)

func _ground_grain() -> Texture2D:
	return load("res://assets/art/r7/street-asphalt.webp") as Texture2D

## 前站辦公室：地毯、木紋、漆牆和金屬各用真的材質，不再是整片素色。
func _dress_office(model: Node3D) -> void:
	if model == null: return
	var looks: Dictionary = {}
	for row: Array in [["carpet","res://assets/art/ch2/tex-carpet.webp",Color("5f6b78"),0.55,0.95,0.0],["wooddark","res://assets/art/ch2/tex-wood.webp",Color("8a6a4e"),0.7,0.55,0.0],
		["wood","res://assets/art/ch2/tex-wood.webp",Color("b59a78"),0.7,0.55,0.0],["metaldark","",Color("33383d"),1.0,0.42,0.5],["metalmedium","",Color("5b6468"),1.0,0.45,0.4],["metal","",Color("aab1b2"),1.0,0.5,0.15],["plant","",Color("35552f"),1.0,0.85,0.0]]:
		var look := StandardMaterial3D.new()
		look.albedo_color = row[2]
		if not str(row[1]).is_empty():
			look.albedo_texture = load(str(row[1]))
			look.uv1_triplanar = true
			look.uv1_world_triplanar = true
			look.uv1_scale = Vector3.ONE*float(row[3])
		look.roughness = row[4]
		look.metallic = row[5]
		looks[row[0]] = look
	for node: Node in model.find_children("*","MeshInstance3D",true,false):
		var mesh := node as MeshInstance3D
		for index: int in mesh.mesh.get_surface_count():
			var source: Material = mesh.mesh.surface_get_material(index)
			if source == null: continue
			var part := source.resource_name.to_lower()
			for key: String in looks:
				if part.begins_with(key):
					mesh.set_surface_override_material(index,looks[key])
					break

func _model(key: String) -> PackedScene:
	if key == "car" and CarsScript.ready(): return CarsScript.scene("van")
	if key == "civilian": key = "civilian_human"
	if PeopleScript.known(key): return PeopleScript.scene(key)
	var aliases: Dictionary = {"office_tower_a":"urban_tower_a","office_tower_b":"urban_tower_b","office_tower_c":"urban_tower_c"}
	aliases.merge(PropsScript.ALIAS)
	var upgraded: String = str(aliases.get(key,key))
	if ResourceLoader.exists("res://assets/models/%s.glb" % upgraded): key = upgraded
	var path := "res://assets/models/%s.glb" % key
	if ResourceLoader.exists(path):
		return _load_boot_model(path)
	return null

func _load_boot_model(path: String) -> PackedScene:
	var started := Time.get_ticks_msec()
	BootTraceScript.mark("resource_begin", {"path":path})
	var result := load(path) as PackedScene
	BootTraceScript.mark("resource_end", {"path":path,"duration_ms":Time.get_ticks_msec()-started,"loaded":result != null})
	return result

func _place(key: String, p: Vector3) -> Node3D:
	var packed := _model(key)
	if not packed:
		return null
	var model: Node3D = packed.instantiate() as Node3D
	model.position = p
	model.set_meta("street_kit",key)
	if key == "streetlight": model.add_to_group("street_lamps")
	add_child(model)
	return model

func _building(key: String, p: Vector3, size: Vector3) -> Node3D:
	var model := _place(key, p)
	if not model:
		return null
	var bounds := _visual_bounds(model)
	if bounds.size.x > 0.01 and bounds.size.y > 0.01 and bounds.size.z > 0.01:
		model.scale = size / bounds.size
	preload("res://scripts/world/street_art.gd").dress_building(model, key == "urban_shopfront")
	if key == "urban_shopfront": preload("res://scripts/world/street_art.gd").dress_shop(self)
	var body := StaticBody3D.new()
	body.position = p + Vector3(0, size.y * 0.5, 0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	base_obstacle_bounds.append(AABB(p - Vector3(size.x * 0.5, 0, size.z * 0.5), size))
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return model

func _visual_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var found: bool = false
	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var node: Node = queue.pop_back()
		if node is MeshInstance3D and node.mesh:
			var local: AABB = root.global_transform.affine_inverse() * node.global_transform * node.get_aabb()
			bounds = local if not found else bounds.merge(local)
			found = true
		for child in node.get_children():
			queue.append(child)
	return bounds

func _new_game() -> void:
	if not startup_complete: return
	_end_shop_shot()
	if play_started and not is_test_mode:
		Engine.set_meta("seven_district_autostart", true)
		Engine.set_meta("seven_district_preferences",street_state.to_dict())
		get_tree().reload_current_scene()
		return
	_load_waiting = false
	_title_settings.clear()
	BootTraceScript.mark("shader_warmup_begin", {"kind":"first_visible_world_frame"})
	if DisplayServer.get_name() != "headless": _startup_progress.prioritize_world_frame()
	_set_title_world_hidden(false)
	_resume()
	play_started = true
	seconds_played = 0
	heat = 0
	route_done.clear()
	for object: StaticBody3D in objects.values():
		object.restore({})
	optional.reset()
	if revisits: revisits.cancel()
	if fraud_case: fraud_case.reset()
	if investigations: investigations.reset()
	taiwan_life.reset()
	taiwan_activities.reset()
	district_systems.reset()
	crew.restore({})
	purse.reset()
	_refresh_system_stats()
	# 重新開始不會多出當天的廣告補給次數。
	if reward_ads and reward_ads.native:
		var earlier: Variant = SaveScript.load_state(_save_slot()).get("district_systems")
		if earlier is Dictionary: district_systems.keep_supply_day(earlier.get("supply"))
	street_state.hour = 17.25
	street_state.has_waypoint = false
	_apply_preferences()
	for person: CharacterBody3D in people.values(): person.set_progress(false, false)
	player.clear_inventory()
	player.restore_health()
	car.force_release()
	bicycle.force_release()
	car.reset()
	bicycle.reset()
	_feedback_mission = 0
	_feedback_objective = 0
	_entry_tip = false
	_fight_tip = false
	_route_side = false
	chapter_panel.dismiss()
	chapter_two.reset()
	chapter_field.stop()
	missions.start_campaign()
	_sync_sign()
	if hud: hud.set_chain_progress(0)
	if hit_feedback: hit_feedback.reset_combo()
	if music: music.play("street_day")
	# 美晴在 (-52,57)，新檔站在她面前的通行帶，第一步直接交談。
	# 載入既有存檔仍使用玩家自己的座標。
	player.global_position = Vector3(-53.40, 0.20, 55.45)
	player.reset_view(PI+atan2(1.40,1.55))
	player.velocity = Vector3.ZERO
	checkpoint_state = _snapshot(false)
	_announce_mission()
	_record_world_frame.call_deferred()

func _record_world_frame() -> void:
	if DisplayServer.get_name() == "headless":
		BootTraceScript.mark("shader_warmup_skipped", {"reason":"headless"})
		return
	while is_inside_tree():
		await RenderingServer.frame_post_draw
		if not is_inside_tree(): return
		await get_tree().process_frame # Do not resume construction from a renderer callback.
		if not is_inside_tree(): return
		var viewport := get_viewport()
		var camera := viewport.get_camera_3d()
		if is_instance_valid(story_intro) or viewport.disable_3d or not is_visible_in_tree(): continue
		if not is_instance_valid(camera) or not camera.is_current(): continue
		var draws := viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		if draws <= 0: continue
		BootTraceScript.mark("shader_warmup_end", {"frames_drawn":Engine.get_frames_drawn(),"draw_calls_3d":draws})
		_startup_progress.release_world_frame_priority()
		return

# 封存不會替玩家取得下一件證物。只有本人按下帶路才轉動鏡頭，保留手動移動和舊標記。
func _continue_case() -> void:
	if not play_started or not fraud_case or fraud_case.stage!=4 or hud.get_menu_mode()!="case":return
	_resume()
	if missions.chapter_complete or missions.mission_index!=0 or missions.get_target_key()!="phone" or player.mounted_vehicle:return
	_end_shop_shot()
	var point:Vector3=targets["phone"]
	var delta:=point-player.global_position
	if delta.length_squared()>.04:player.reset_view(PI+atan2(delta.x,delta.z))
	_update_guidance("phone")
	_notice("跟著箭頭找桌上的手機" if delta.length()>3. else "點右下查看手機")

func _case_changed() -> void:
	_save(false)
	if hud and fraud_case.stage == 4: _play_sfx("objective")

func _resume() -> void:
	if not startup_complete: return
	if investigation_panel: investigation_panel.dismiss()
	if hud and hud.has_method("hide_menus"):
		hud.hide_menus()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if OS.has_feature("web") or (touch_controls and touch_controls.enabled) else Input.MOUSE_MODE_CAPTURED

func _set_title_world_hidden(value: bool) -> void:
	if value != _title_world_hidden:
		if value:
			_title_viewport = get_viewport()
			_title_previous_disable_3d = _title_viewport.disable_3d
			_title_viewport.disable_3d = true
		else:
			if is_instance_valid(_title_viewport): _title_viewport.disable_3d = _title_previous_disable_3d
			_title_viewport = null
	_title_world_hidden = value
	visible = not value

# UIKit 旋轉後，螢幕尺寸可能還保留直向數字。畫面與碰觸只使用同一個視窗的比例。
static func mobile_view(pixels:Vector2i,dpi:float) -> Vector2i:
	var ratio:=160./maxf(160.,dpi)
	return Vector2i(maxi(1,roundi(pixels.x*ratio)),maxi(1,roundi(pixels.y*ratio)))

func _sync_mobile_view() -> void:
	var window:=get_window()
	if not window or window.size.x<1 or window.size.y<1:return
	var logical:=mobile_view(window.size,DisplayServer.screen_get_dpi())
	if window.content_scale_aspect!=Window.CONTENT_SCALE_ASPECT_EXPAND:
		window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	if window.content_scale_size==logical:return
	window.content_scale_size=logical
	if device_profiles and not _device_settings.is_empty():
		_device_changed(device_profiles.get_settings())

func _initialize_device() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var touch: bool = DisplayServer.is_touchscreen_available()
	var hint: String = OS.get_name().to_lower()
	var requested: String = "auto"
	if OS.has_feature("web"):
		var window = JavaScriptBridge.get_interface("window")
		var device = window.sevenDistrictDevice
		if device:
			touch = bool(device.pointer_touch)
			hint = str(device.device_hint)
			requested = str(device.requested_profile)
			viewport_size = Vector2(float(window.innerWidth),float(window.innerHeight))
	elif OS.has_feature("mobile"):
		_sync_mobile_view()
		var native_window:=get_window()
		if not native_window.size_changed.is_connected(_sync_mobile_view):
			native_window.size_changed.connect(_sync_mobile_view,CONNECT_DEFERRED)
		viewport_size=Vector2(native_window.content_scale_size)
		hint="phone" if minf(viewport_size.x,viewport_size.y)<600 else "tablet"
	device_profiles.initialize(viewport_size,touch,hint,not is_test_mode)
	if requested in ["phone","tablet","desktop"]: device_profiles.set_profile(requested,not is_test_mode)
	_device_changed(device_profiles.get_settings())

func _select_device(value: String) -> void:
	if device_profiles: device_profiles.set_profile(value,not is_test_mode)

func _device_changed(settings: Dictionary) -> void:
	_device_settings = settings.duplicate(true)
	# 移動端也保留大樓的投影資格，實際距離和開關統一由太陽控制。
	_device_settings["world_shadows"] = not _startup_progress._software_renderer
	if not expansion_complete and is_instance_valid(taiwan_expansion):
		taiwan_expansion.seed_streaming_profile(_device_settings)
	if not player or not hud or not touch_controls: return
	var cut := _cutouts()
	touch_controls.side_cutout = cut.x
	touch_controls.safe_insets = Vector4(0,cut.y,0,cut.z)
	hud.insets = Vector2(cut.x,cut.y)
	touch_controls.set_profile(settings)
	touch_controls.set_enabled(str(settings.get("input_mode","keyboard_mouse"))=="touch")
	hud.set_device_profile(settings)
	if expansion_complete:
		taiwan_world.apply_profile(settings)
		taiwan_expansion.apply_profile(_device_settings)
	device_profiles.apply_scene(self,player)
	_set_sun_budget()
	player.mouse_sensitivity = .003*float(settings.get("sensitivity",1))
	if settings.has("muted"): AudioServer.set_bus_mute(0,bool(settings["muted"]))
	_match_device_choices(settings)
	_emit_web_state()

## 聲音和視角速度跟著裝置走，設定頁上打勾的那一項要和實際一致。
func _match_device_choices(settings: Dictionary) -> void:
	street_state.muted = bool(settings.get("muted",false))
	street_state.sensitivity = clampf(float(settings.get("sensitivity",1)),0.7,1.4) # 存檔只收這個範圍

## 瀏海、動態島和底部手勢條佔掉的寬度，換算成畫面座標：x 是橫拿時的左右，y 是上方，z 是下方。
## 左右取大的那邊，翻轉 180 度也不用重排。
func _cutouts() -> Vector3:
	if not OS.has_feature("mobile"): return Vector3.ZERO
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if screen.x <= 0.0 or safe.size.x <= 0: return Vector3.ZERO
	var view := get_viewport().get_visible_rect().size
	var side := clampf(maxf(safe.position.x,screen.x-safe.end.x)/screen.x,0.0,0.12)*view.x
	var top := clampf(safe.position.y/screen.y,0.0,0.12)*view.y
	var bottom := clampf((screen.y-safe.end.y)/screen.y,0.0,0.08)*view.y
	return Vector3(side,top,bottom)

func _outer_world_loading_notice() -> void:
	var message := "外圍街區還在載入，等一下就能用。"
	_notice(message)
	if hud: hud.show_message(message)

func _open_life() -> void:
	if play_started: hud.show_book("now")

func _open_activities() -> void:
	if play_started: hud.show_book("play")

func _open_station_activity(id: String) -> void:
	if play_started and taiwan_activities.activities.has(id): activity_panel.show_activity(id)

func _start_activity(id: String) -> void:
	if not play_started: return
	if not expansion_complete:
		_outer_world_loading_notice()
		return
	taiwan_activities.set_paused(false)
	taiwan_activities.start(id,player.global_position,_activity_vehicle())
	activity_panel.show_activity(id)

func _activity_vehicle() -> String:
	var vehicle: String = _life_vehicle()
	return "foot" if vehicle=="on_foot" else vehicle

func _activity_input(action: String) -> void:
	if not play_started or hud._mode!="culture_activity": return
	taiwan_activities.set_paused(false)
	taiwan_activities.handle_input(action)

func _visit_activity_station(id: String) -> void:
	if not play_started: return
	taiwan_activities.set_paused(false)
	taiwan_activities.visit_station(id,player.global_position,_activity_vehicle())
	if not taiwan_activities.active_id.is_empty(): activity_panel.show_activity(taiwan_activities.active_id)

func _cancel_activity() -> void:
	taiwan_activities.cancel()
	hud.show_book("play")

func _resume_activity() -> void:
	if taiwan_activities.status=="active" and taiwan_activities.activities[taiwan_activities.active_id]["kind"]!="walk": taiwan_activities.cancel()
	_resume()

func _start_life_task(id: String) -> void:
	if not play_started: return
	if not expansion_complete:
		_outer_world_loading_notice()
		return
	if taiwan_life.start_task(id):
		_resume()
	else: hud.show_book("now")

func _choose_life_route(id: String) -> void:
	if taiwan_life.choose_route(id): _resume()
	else: hud.show_book("now")

func _cancel_life_task() -> void:
	taiwan_life.cancel_task()
	hud.show_book("now")

func _life_vehicle() -> String:
	return "bicycle" if player.mounted_vehicle==bicycle else "car" if player.mounted_vehicle==car else "on_foot"

func _act_life_station(id: String, item: String = "", code: String = "") -> void:
	if not play_started: return
	var step: Dictionary = taiwan_life.get_current_step()
	var was_paused: bool = taiwan_life.paused
	taiwan_life.set_paused(false)
	var accepted: bool = taiwan_life.handle_action(str(step.get("action","")),id,_life_vehicle(),player.global_position,item,code)
	taiwan_life.set_paused(was_paused)
	if accepted:
		if taiwan_life.status=="choosing": hud.show_book("now")
		else: _resume()
	else: hud.show_life_station(id)

func _mark_life_station(id: String) -> void:
	if not taiwan_life.stations.has(id): return
	var point: Array = taiwan_life.stations[id]["position"]
	_set_waypoint(Vector2(float(point[0]),float(point[1])))
	hud.show_district_map()

func _discover_life_station(id: String) -> void:
	if not play_started: return
	if taiwan_life.discover_station(id,player.global_position): _tell("這一站收進生活相簿了")
	elif taiwan_life.discovered_stations.has(id): _tell("這一站已經在相簿裡了")
	else: _tell("太遠了，走到這一站旁邊再記")

func _create_contact_people() -> bool:
	var entries: Array = [
		["mei_human",Vector3(-52,0.12,57),"美晴｜車店老闆"],
		["ch2_yuan",Vector3(-99,0.06,98),"許予安｜地方記者"],
		["ch2_zhou",Vector3(-48,0.06,40),"周成｜在這裡等人"]
	]
	for entry: Array in entries:
		var model: Node3D = _place(str(entry[0]),entry[1])
		if not model: continue
		model.process_mode = Node.PROCESS_MODE_PAUSABLE
		if str(entry[0])=="mei_human":
			model.rotation.y = PI + atan2(4.0,5.0)
			targets["mei"] = model.global_position
			PeopleScript.hold(model,"res://assets/models/r14/wrench.glb","MeiHeldWrench")
		model.add_child(ContactShadowScript.new())
		contact_people.append(model)
		var animations: Array[Node] = model.find_children("*","AnimationPlayer",true,false)
		if not animations.is_empty():
			var animation: AnimationPlayer = animations[0] as AnimationPlayer
			for name_value: StringName in animation.get_animation_list():
				if str(name_value)=="idle" or str(name_value).ends_with("/idle"):
					animation.get_animation(name_value).loop_mode = Animation.LOOP_LINEAR
					animation.play(name_value)
					break
		var label := Label3D.new()
		label.text = str(entry[2])
		label.position.y = 1.97
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font
		label.font_size = 28
		label.pixel_size = 0.012
		label.visible = str(entry[0]) == "mei_human"
		label.visibility_range_end = 18
		label.pixel_size = .006
		label.modulate = Color("dfd4ac")
		model.add_child(label)

		if not await _startup_progress.checkpoint(1,true): return false
	return true

func _is_near_supply_shop() -> bool:
	return play_started and player.global_position.distance_to(Vector3(-57,0.1,57))<=8.0 and player.mounted_vehicle==null

## 從店前上頂樓，室外地形沿用車店屋頂的碰撞。放棄帶路後恢復原本主線。
func at_crew_site(place: String) -> bool:
	if not play_started or is_instance_valid(player.mounted_vehicle): return false
	var p := player.global_position
	if place == "shop": return _is_near_supply_shop() and p.y < 2.5
	if place == "lane": return p.distance_to(targets["crew_lane"]) <= 3.15
	return place == "roof" and p.y > 7.5 and absf(p.x+54) < 8.1 and absf(p.z-65) < 4.1

func crew_stairs(up: bool) -> void:
	if not at_crew_site("shop" if up else "roof"):
		_notice("先走到美晴車店門口。")
		hud._resume()
		return
	_end_shop_shot()
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(-58.0,8.12,65.2) if up else Vector3(-59.6,0.18,55.4)
	player.reset_view(-PI*0.5 if up else PI)
	district_systems.reset_walk_sample()
	hud._resume()
	_notice("到右邊的桌子收信，回樓梯口能下樓。" if up else "回到車店了。")

func crew_changed() -> bool:
	_refresh_system_stats()
	_save(false)
	if save_error != OK: _tell("進度還沒存好，請在暫停選單再存一次。")
	return save_error == OK

func guide_crew() -> void:
	if not crew.dispatch.is_empty() or crew.decision != "": return
	crew.guided = true
	hud._resume()
	_notice(crew.task())

func stop_crew_guide() -> void:
	crew.guided = false
	hud._resume()
	_notice("回去追查前站。")

func _crew_target() -> String:
	if at_crew_site("roof"): return "crew_roof" if crew.found == 2 else "crew_down"
	if crew.found == 1: return "crew_lane"
	if crew.found == 2: return "crew_up"
	return "supply_shop"

func _after_defeat() -> void:
	if not play_started or player.health > 0: return
	_retry(true)
	hud.show_recovery(crew.tuned,func() -> void:
		crew.tuned = true
		_refresh_system_stats()
		player.set_stamina(player.maximum_stamina)
		_save(false)
		hud._resume()
		_notice("美晴幫你調好背帶。體力上限現在是 %d。" % int(player.maximum_stamina) if save_error == OK else SaveScript.last_message))


func _open_supplies() -> void:
	if not play_started: return
	if reward_ads and reward_ads.available and district_systems.settle_supply_day(): _save(false)
	hud.show_shop(_is_near_supply_shop(),player.health < player.maximum_health)

## 廣告看完的憑條：補給金和次數一起寫進存檔，讀回確認後才刪掉憑條。
## 還在標題畫面時先留著，進入遊戲後補上。
func _claim_supply(receipt: String) -> void:
	if not startup_complete or not play_started: return
	if district_systems.supply_receipt() != receipt:
		if not district_systems.grant_supply(receipt):
			reward_ads.settle(receipt)
			return
		_play_sfx("objective")
		reward_ads.message = ""
		hud.show_toast("補給金 +%d" % district_systems.SUPPLY_CREDITS)
		hud.refresh_ads()
	_save(false)
	var saved: Variant = SaveScript.load_state(_save_slot()).get("district_systems")
	if saved is Dictionary and saved.get("supply") is Dictionary and saved["supply"].get("last") == receipt:
		reward_ads.settle(receipt)

## 廣告有自己的聲音，播放時遊戲先靜音，結束後回到玩家原本的設定。
func _ads_changed() -> void:
	var playing: bool = reward_ads.state == reward_ads.SHOWING
	if playing == _ad_muted: return
	_ad_muted = playing
	var muted: bool = bool(device_profiles.get_settings().get("muted",false)) if device_profiles else street_state.muted
	AudioServer.set_bus_mute(0,playing or muted)

func _save_slot() -> int:
	return 98 if is_test_mode else 1

func _refresh_system_stats() -> void:
	if not district_systems or not player or not bicycle: return
	var stats: Dictionary = district_systems.get_stats()
	player.maximum_stamina = minf(120.0,float(stats["max_stamina"]) + (8.0 if crew.tuned else 0.0))
	player.stamina = minf(player.stamina,player.maximum_stamina)
	player.tool_damage_multiplier = float(stats["tool_damage_multiplier"])
	bicycle.acceleration_multiplier = float(stats["bike_accel_multiplier"])

func _optional_rewarded(reward: Dictionary) -> void:
	if not freeze_events and reward.get("first_completion",false):
		var task_id: String = str(reward.get("task_id",""))
		district_systems.record_action("side_completed",task_id,"optional:"+task_id)
	_notice("街坊委託記下來了")

func _set_waypoint(point: Vector2) -> void:
	if not play_started or not point.is_finite(): return
	if not expansion_complete and (absf(point.x)>=150 or absf(point.y)>=150):
		_outer_world_loading_notice()
		return
	var desired := Vector3(point.x,0.12,point.y)
	var safe_position: Vector3 = content_world._safe_location(desired) if absf(point.x)<150 and absf(point.y)<150 else _safe_expansion_point(desired)
	if street_state.set_waypoint(Vector2(safe_position.x,safe_position.z)):
		_notice("標好了，跟著箭頭走")

func _safe_expansion_point(point: Vector3) -> Vector3:
	for offset: Vector3 in [Vector3.ZERO,Vector3(6,0,0),Vector3(-6,0,0),Vector3(0,0,6),Vector3(0,0,-6),Vector3(12,0,0),Vector3(-12,0,0),Vector3(0,0,12),Vector3(0,0,-12),Vector3(24,0,0),Vector3(-24,0,0)]:
		var candidate: Vector3 = point+offset
		if taiwan_expansion.is_walkable(candidate,.8): return candidate
	return Vector3(clampf(point.x,-395,395),.12,clampf(point.z,-395,395))

func _safe_saved_position(point: Vector3) -> Vector3:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.85
	for offset: Vector3 in [Vector3.ZERO,Vector3(0,0,-6),Vector3(6,0,-6),Vector3(-6,0,-6),Vector3(0,0,6),Vector3(10,0,0),Vector3(-10,0,0)]:
		var candidate: Vector3 = content_world._safe_location(point+offset)
		candidate.y = maxf(candidate.y,0.08)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.transform = Transform3D(Basis.IDENTITY,candidate+Vector3.UP*0.98)
		query.collision_mask = 3
		query.exclude = [player.get_rid()]
		if preload("res://scripts/world/opening_street.gd").overlaps_market(self,candidate): continue
		if get_world_3d().direct_space_state.intersect_shape(query,4).is_empty(): return candidate
	return Vector3(-56,0.2,52)

func _setting_changed(key: String, value: String) -> void:
	if not play_started and key in ["quality","difficulty","cycle","weather"]: _title_settings[key] = value
	match key:
		"quality":
			if value in StreetScript.QUALITIES: street_state.quality = value
		"difficulty":
			if value in StreetScript.DIFFICULTIES: street_state.difficulty = value
		"sensitivity":
			if value in ["0.7","1.0","1.4"]:
				street_state.sensitivity = float(value)
				if device_profiles: device_profiles.set_preference("sensitivity",float(value),not is_test_mode)
		"muted":
			if value in ["off","on"]:
				street_state.muted = value=="on"
				if device_profiles: device_profiles.set_preference("muted",street_state.muted,not is_test_mode)
		"cycle":
			if value in ["off","on"]: street_state.cycle_enabled = value=="on"
		"hour":
			if value in ["10.0","17.5","21.0"]: street_state.hour = float(value)
		"weather":
			if value in StreetScript.WEATHERS: street_state.weather = value
	_apply_preferences()

func _apply_preferences(apply_device_scene: bool = true) -> void:
	if not player or not district_sun: return
	player.mouse_sensitivity = 0.003 * street_state.sensitivity
	player.incoming_damage_multiplier = 0.65 if street_state.difficulty=="relaxed" else 1.0
	for guard: CharacterBody3D in guards.values():
		guard.detection_range = 11.0 if street_state.difficulty=="relaxed" else 14.0
		guard.chase_speed = 2.5 if street_state.difficulty=="relaxed" else 3.2
	_entry_alert()
	_apply_urban_material_quality()
	AudioServer.set_bus_mute(0,street_state.muted)
	if device_profiles:
		var settings: Dictionary = device_profiles.get_settings()
		player.mouse_sensitivity = .003*float(settings.get("sensitivity",1))
		AudioServer.set_bus_mute(0,bool(settings.get("muted",false)))
		_match_device_choices(settings)
		if apply_device_scene: device_profiles.apply_scene(self,player)
	_set_sun_budget()
	_update_daylight(1.0)
	if night: night.refresh(true)

func _apply_urban_material_quality() -> void:
	PropsScript.set_quality(street_state.quality)
	if night: night.set_quality(street_state.quality)
	if not urban_detail: return
	for material: StandardMaterial3D in urban_detail._materials.values():
		material.normal_enabled = street_state.quality!="performance" and material.normal_texture!=null
		material.ao_enabled = street_state.quality!="performance" and material.ao_texture!=null

var _last_lit_hour := INF
var _last_lit_quality := ""

func _update_daylight(delta: float) -> void:
	_light_clock += delta
	if _light_clock < 0.2 or not district_environment: return
	_light_clock = 0
	var daylight: float = street_state.daylight()
	if expansion_complete: taiwan_expansion.set_hour(street_state.hour)
	# A paused clock or fixed-hour setting should not resend identical sky and
	# lighting resources. The normal day/night cycle still updates at 5 Hz.
	var rain: float = street_state.rain()
	if is_equal_approx(_lit_rain,rain) and is_equal_approx(_last_lit_hour,street_state.hour) and _last_lit_quality == street_state.quality and is_equal_approx(_lit_interior,chapter_field.interior): return
	_lit_rain = rain
	_lit_interior = chapter_field.interior
	_last_lit_hour = street_state.hour
	_last_lit_quality = street_state.quality
	var dusk: float = (1.0-smoothstep(0.25,2.5,absf(street_state.hour-17.5)))*(1.0-0.64*rain)
	var blue: float = 1.0-smoothstep(0.0,0.39,daylight)
	var indoors: float = 1.0-_lit_interior
	var env: Environment = district_environment.environment
	# 早上從車店右側斜入，傍晚移到左側。壓低晴天的漫射底色，讓騎樓進深可見。
	var clear_day := smoothstep(0.12, 0.65, daylight) * (1.0 - rain * 0.86) * indoors
	var bearing := lerpf(103.0, -76.0, clampf((street_state.hour - 6.0) / 12.0, 0.0, 1.0))
	district_sun.rotation_degrees = Vector3(-maxf(9.0, daylight * 52.0), bearing, 0)
	if daylight<=0.01: district_sun.rotation_degrees = Vector3(-45,35,0)
	district_sun.shadow_opacity = (0.40 + 0.45 * smoothstep(0.08, 0.50, daylight)) * (1.0 - 0.60 * rain)
	district_sun.light_energy = lerpf(0.22,0.97,daylight)+dusk*0.35*(1.0-daylight)
	district_sun.light_specular = 0.78 - clear_day * 0.32
	district_sun.light_color = Color(0.75,0.82,1.0).lerp(Color(1.0,0.94,0.85),daylight).lerp(Color(1.0,0.61,0.35),dusk*0.6)
	env.ambient_light_energy = lerpf(0.52,0.62,daylight) + dusk*0.20 - clear_day*0.14
	env.ambient_light_color = Color("7f93bd").lerp(Color("c0d7ed"),daylight).lerp(Color("e0b48c"),dusk*0.3)
	env.fog_light_color = Color("2e394e").lerp(Color("93aabd"),daylight).lerp(Color("d49d72"),dusk*0.3)
	# 陣雨會遮住陽光，室外保留天光與有色反射。固定時刻切換天氣也要即時重算。
	district_sun.light_energy *= 1.0-0.48*rain
	district_sun.light_color = district_sun.light_color.lerp(Color("98bce1"),rain*0.54)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("89aac6"),rain*0.54)
	env.ambient_light_energy += 0.09*rain
	env.fog_light_color = env.fog_light_color.lerp(Color("8aafbd"),rain*0.42).lerp(Color("253d5b"),blue*0.68)
	env.fog_density = (0.0027 + 0.0018*dusk + 0.005*rain - clear_day*0.0008) * (1.0-0.9*_lit_interior)
	env.fog_light_energy = 1.0 - clear_day*0.26
	env.adjustment_contrast = 1.0 + dusk*0.025 - clear_day*0.008
	env.adjustment_saturation = 1.0 + dusk*0.045 - rain*0.07
	env.tonemap_exposure = 1.0 + blue*0.10 + rain*0.05 - clear_day*0.07
	_shop_key.light_color = Color("ffdaac").lerp(Color("ffefe2"), clear_day)
	_shop_key.light_energy = (0.90 + 0.28*maxf(dusk,blue) + 0.18*rain)*indoors
	_edge_light.visible = street_state.quality != "performance" and not _startup_progress._software_renderer
	_edge_light.rotation_degrees = Vector3(-23,district_sun.rotation_degrees.y+155,0)
	_edge_light.light_color = Color("deedff").lerp(Color("8bbdf1"),maxf(dusk,blue))
	_edge_light.light_energy = indoors*(0.15+0.15*dusk+0.07*blue+0.16*clear_day)
	if not env.sky:
		var clear := Color("78b8de").lerp(Color("f2a461"),dusk).lerp(Color("243b60"),blue)
		env.fog_light_color = clear.lerp(Color("91a8b4").lerp(Color("22374d"),blue),rain*0.72)

	if env.sky:
		var sky_material := env.sky.sky_material as PanoramaSkyMaterial
		if sky_material: sky_material.energy_multiplier = lerpf(0.20,2.1,daylight)
	else:
		env.background_color = env.fog_light_color
	env.fog_sky_affect = 0.0
	# 檔案層有天花板：進去後太陽退掉，靠烘焙的燈光與環境光。
	if _lit_interior > 0.0:
		district_sun.light_energy *= 1.0-0.88*_lit_interior
		env.ambient_light_energy = lerpf(env.ambient_light_energy,0.52,_lit_interior)
		env.ambient_light_color = env.ambient_light_color.lerp(Color("cfdde2"),_lit_interior)

func _start_optional(id: String) -> void:
	if not play_started:
		_notice("先開始新遊戲，再選街坊委託")
		return
	if optional.start_task(id):
		content_world.prepare_task(id)
		_resume()
	else:
		hud.show_book("ask")

func _setup_web_bridge() -> void:
	if not OS.has_feature("web"):
		return
	_web_window = JavaScriptBridge.get_interface("window")
	_web_callback_ref = JavaScriptBridge.create_callback(_web_command)
	_web_window.sevenDistrictCommand = _web_callback_ref
	_emit_web_state()

func _web_command(arguments: Array) -> void:
	if arguments.is_empty(): return
	var command: String = String(arguments[0])
	match command:
		"new_game": _start_story()
		"pause":
			if play_started: hud.show_pause()
		"phone":
			if play_started: hud.show_book("ask")
		"revisits":
			if play_started: hud.show_revisits()
		"case":
			if play_started: hud.show_fraud_case()
		"investigations":
			if play_started: hud.show_investigations()
		"map":
			if play_started: hud.show_district_map()
		"supplies": _open_supplies()
		"settings": hud.show_settings()
		"jobs": _open_life()
		"profile_auto": _select_device("auto")
		"profile_phone": _select_device("phone")
		"profile_tablet": _select_device("tablet")
		"profile_desktop": _select_device("desktop")
		"resume":
			if play_started: _resume()
		"save": _save()
		"load": _load()
		"touch_toggle":
			touch_controls.set_enabled(not touch_controls.enabled)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"camera_left": player.nudge_camera(-0.3)
		"camera_right": player.nudge_camera(0.3)
	_emit_web_state()

func _update_web_bridge(delta: float) -> void:
	if not OS.has_feature("web") or _web_window == null: return
	_web_clock += delta
	if _web_clock < 0.35: return
	_web_clock = 0
	var ratio: float = clampf(float(_web_window.devicePixelRatio),1.0,2.0)
	var device = _web_window.sevenDistrictDevice
	if device: ratio = clampf(float(device.pixel_ratio),1.0,2.0)
	var logical_size := Vector2i(roundi(get_window().size.x / ratio), roundi(get_window().size.y / ratio))
	if logical_size.x > 0 and logical_size.y > 0 and get_window().content_scale_size != logical_size:
		get_window().content_scale_size = logical_size
	_emit_web_state()

func _emit_web_state() -> void:
	if _web_window == null or not hud or not optional: return
	var state = JavaScriptBridge.create_object("Object")
	state.phase = "title" if not play_started else ("menu" if get_tree().paused else "playing")
	state.play_started = play_started
	state.version = str(ProjectSettings.get_setting("application/config/version",""))
	state.device_profile = device_profiles.get_profile() if device_profiles else "desktop"
	state.requested_profile = device_profiles.get_requested_profile() if device_profiles else "auto"
	state.resolution_scale = get_viewport().scaling_3d_scale
	state.camera_distance = player.get_camera().far
	state.touch_controls = touch_controls.enabled
	state.visible_citizens = 0
	state.visible_traffic = 0
	for actor: Node3D in get_tree().get_nodes_in_group("ambient_citizens"):
		if actor.visible: state.visible_citizens = int(state.visible_citizens)+1
	for actor: Node3D in get_tree().get_nodes_in_group("ambient_traffic"):
		if actor.visible: state.visible_traffic = int(state.visible_traffic)+1
	state.draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	state.render_primitives = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	state.process_ms = float(Performance.get_monitor(Performance.TIME_PROCESS))*1000.0
	state.physics_ms = float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))*1000.0
	state.frame_fps = int(Performance.get_monitor(Performance.TIME_FPS))
	state.life_title = taiwan_life.get_active_title() if taiwan_life else ""
	state.life_objective = taiwan_life.get_active_text() if taiwan_life else ""
	state.cargo_count = taiwan_life.cargo.size() if taiwan_life else 0
	state.culture_activity = taiwan_activities.active_id if taiwan_activities else ""
	state.culture_badges = taiwan_activities.badges.size() if taiwan_activities else 0
	state.stamina = player.stamina
	state.max_stamina = player.maximum_stamina
	state.credits = purse.balance()
	state.rank = str(district_systems.get_status()["rank_name"])
	state.time = street_state.time_text()
	state.navigation = "自己標的地點" if street_state.has_waypoint else "任務導引"
	state.main_title = hud._player_mission_title()
	state.revisit = revisits.active_text() if revisits else ""
	state.notebook_pages = revisits.records.size() if revisits else 0
	state.case_stage = fraud_case.stage if fraud_case else 0
	if investigations:
		var actions: Array = []
		for button: Button in touch_controls._action_buttons:
			if not button.is_visible_in_tree(): continue
			var rect: Rect2 = button.get_global_rect()
			actions.append({"action":touch_controls._action_buttons[button],"text":button.text,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
		var menu_buttons: Array = []
		for button: Node in hud._modal_box.find_children("*","Button",true,false):
			if not button.is_visible_in_tree(): continue
			var rect: Rect2 = button.get_global_rect()
			menu_buttons.append({"text":button.text,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
		var stick: Rect2 = touch_controls.joystick.get_global_rect()
		state.investigations = JavaScriptBridge.get_interface("JSON").parse(JSON.stringify({"progress":investigations.to_dict(),"ui":investigation_panel.diagnostics(),"field":{"nearby":investigations.nearby(player.global_position,player.mounted_vehicle == null),"source":investigations.definition().documents[investigations.pending()].place if investigations.pending() >= 0 else "","actions":actions,"joystick_rect":[stick.position.x,stick.position.y,stick.size.x,stick.size.y],"objective":hud.objective_text()},"hud_buttons":menu_buttons,"save_path":ProjectSettings.globalize_path("user://save1.json")}))
		state.investigations.street_result = JavaScriptBridge.get_interface("JSON").parse(JSON.stringify(investigations.street_result()))
		state.investigations.street_objects = JavaScriptBridge.get_interface("JSON").parse(JSON.stringify(get_node("InvestigationField").result_diagnostics()))
	state.layout = JavaScriptBridge.get_interface("JSON").parse(JSON.stringify(hud.layout_diagnostics()))
	state.menu = hud.get_menu_mode()
	state.world_ready = expansion_complete
	var camera: Camera3D = player.get_camera()
	var hero_feet: Vector2 = camera.unproject_position(player.global_position)
	var hero_head: Vector2 = camera.unproject_position(player.global_position + Vector3.UP * 1.78)
	var mei_position: Vector3 = contact_people[0].global_position if not contact_people.is_empty() else Vector3(-50.3,0.06,56.4)
	var mei_feet: Vector2 = camera.unproject_position(mei_position)
	var mei_head: Vector2 = camera.unproject_position(mei_position + Vector3.UP * 1.70)
	state.art = JavaScriptBridge.get_interface("JSON").parse(JSON.stringify({
		"hero_height_px":absf(hero_feet.y-hero_head.y),"mei_height_px":absf(mei_feet.y-mei_head.y),
		"hud_coverage":hud.hud_coverage(),"hero_feet":[hero_feet.x,hero_feet.y],"hero_head":[hero_head.x,hero_head.y],
		"mei_feet":[mei_feet.x,mei_feet.y],"mei_head":[mei_head.x,mei_head.y],
		"seal_visible":hud._mode == "case" and fraud_case.stage == 4,
		"details":_art_details()}))
	state.notice = info_text
	state.objective = hud.objective_text()
	state.optional_title = optional.get_active_title()
	state.optional_text = optional.get_active_text()
	var sides: int = 0
	var activities: int = 0
	for entry: Dictionary in optional.get_menu_entries():
		if entry["completed"]:
			if entry["type"] == "side": sides += 1
			else: activities += 1
	state.completed_sides = sides
	state.completed_activities = activities
	state.coins = purse.balance()
	state.touch = touch_controls.enabled
	state.player_x = player.global_position.x
	state.player_z = player.global_position.z
	_web_window.sevenDistrictGame = state
	var options = JavaScriptBridge.create_object("Object")
	options.detail = state
	var event = JavaScriptBridge.create_object("CustomEvent", "seven-district-state", options)
	_web_window.dispatchEvent(event)

func _update_interaction() -> void:
	nearest = null
	nearest_vehicle = null
	var best: float = 3.0
	for object: Node3D in objects.values():
		if object.collected or (object == objects.get("fake_sign") and not object._sign_lit):
			continue
		if object.event_name == "street_hit" and (object.broken or player.equipped_weapon.is_empty()):
			continue
		if String(object.object_id).begins_with("SIDE_") or String(object.object_id).begins_with("ACT_"):
			if object.object_id not in optional.get_active_target_keys(): continue
		var distance: float = player.global_position.distance_to(object.global_position)
		if distance < best and _line_visible(object):
			best = distance
			nearest = object
	for person: Node3D in people.values():
		if person.arrived:
			continue
		var distance: float = player.global_position.distance_to(person.global_position)
		if distance < best and _line_visible(person):
			best = distance
			nearest = person
	for spot: Node3D in chapter_field.interactables():
		var distance: float = player.global_position.distance_to(spot.global_position)
		if distance < minf(best,spot.reach) and _line_visible(spot):
			best = distance
			nearest = spot
	# 兩台停在一起時選近的那台；以前一律選到自行車。
	var vehicle_distance := 4.0
	for vehicle: CharacterBody3D in [car, bicycle]:
		var gap: float = player.global_position.distance_to(vehicle.global_position)
		if gap < vehicle_distance:
			vehicle_distance = gap
			nearest_vehicle = vehicle
	if _near_glow == null: _near_glow = GlowScript.new(Color(0.95,0.80,0.52))
	var lit: Node3D = _subject_at(nearest.global_position) if nearest else null
	if lit == objective_beacon.subject: lit = null # 已經亮著，不重複打光
	_near_glow.show_on(lit)
	# A legible nearby caption replaces distant overlapping yellow text.
	for object: Node3D in objects.values():
		object.text_label.visible = object == nearest and not object.collected and object.object_id != "mei" and investigations.pending() < 0
	for person: Node3D in contact_people:
		for child: Node in person.get_children():
			# The fixed interaction caption already carries the person's identity.
			if child is Label3D: child.visible = not investigations.active.is_empty() and person == contact_people[0] and person.global_position.distance_to(player.global_position) < 8

static func touch_prompt(verb: String, caption: String) -> String:
	if verb == "攻擊": return "點攻擊｜"+caption
	if verb.is_empty() or verb == "互動": return "點互動｜"+caption
	if caption.ends_with("｜"+verb): caption = caption.trim_suffix("｜"+verb)
	return "點"+verb+"｜"+caption

func _caption(node: Node3D) -> String:
	if node.get("caption") != null:
		return node.caption
	return "幫受困者離開"

func _line_visible(node: Node3D) -> bool:
	var start := player.global_position + Vector3.UP * 1.0
	var finish := node.global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(start, finish, 1, [player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == node

func _safe_arrival(id: String) -> void:
	if not _event("escort_safe", id):
		# A person can arrive before the second captive is released. Keep retrying
		# the safe-point event once the escort objective becomes active.
		people[id].arrived = false
		people[id].following = true
		people[id].label.text = "受困者｜在集合點等候"

func _interact() -> void:
	if play_started and not get_tree().paused and investigations and investigations.street_at_source and investigations.entry().complete:
		get_node("InvestigationField").revisit_archive()
		touch_controls.confirm_interaction()
		return
	if play_started and not get_tree().paused and investigations:
		var found: int = investigations.collect(player.global_position,player.mounted_vehicle == null)
		if found >= 0:
			touch_controls.confirm_interaction()
			_play_sfx("objective")
			investigation_panel.collected(found)
			return
	if play_started and not get_tree().paused and revisits and revisits.is_near(player.global_position,player.mounted_vehicle == null):
		var result: String = revisits.interact_at(player.global_position)
		if not result.is_empty():
			touch_controls.confirm_interaction()
			_play_sfx("objective")
			if result == "question": hud.show_revisit_question()
			return
	if not nearest or not play_started:
		return
	touch_controls.confirm_interaction()
	if nearest.has_method("interact"):
		nearest.interact()
	elif nearest.get("person_id") != null:
		var person: CharacterBody3D = nearest
		var event: String = "free_rescue" if person.person_id.begins_with("rescue") else "escort_safe"
		if event == "escort_safe":
			if missions.mission_index == 4 and missions.branch == "rescue":
				person.following = true
				person.label.text = "受困者｜正在跟隨"
		else:
			if _event(event, person.person_id):
				person.following = true
				person.label.text = "受困者｜正在跟隨"

func _entry_alert() -> void:
	if not missions or not street_state or not objects.has("service_gate"): return
	var quiet: bool = missions.used_side_gate() and missions.mission_index == 1
	var gate: Node = objects["service_gate"]
	gate.set_collected(missions.used_side_gate())
	for guard: CharacterBody3D in guards.values():
		if quiet:
			guard.stand_down()
			guard.detection_range = 1.8
		elif missions.mission_index == 1 and missions.current_objective == 0:
			# 從騎樓走到維修門，保全守正面，留一條能走的側路。
			guard.detection_range = 5.5 if street_state.difficulty == "relaxed" else 7.0
		else:
			guard.detection_range = 11.0 if street_state.difficulty == "relaxed" else 14.0

func _sync_sign() -> void:
	if not objects.has("fake_sign"): return
	var switched_off: bool = missions.mission_index > 1 or (missions.mission_index == 1 and missions.current_objective >= 2)
	objects["fake_sign"].switch_power(not switched_off)


func _use_object(id: String) -> void:
	if taiwan_world and taiwan_world.station_ids.has(id):
		hud.show_life_station(str(taiwan_world.station_ids[id]))
		return
	if id in ["crew_lane","crew_roof"]:
		hud.show_crew("lane" if id == "crew_lane" else "roof")
		return
	if id in ["crew_up","crew_down"]:
		crew_stairs(id == "crew_up")
		return
	if id=="supply_shop":
		_open_supplies()
		return
	var object: StaticBody3D = objects[id]
	if id=="mei" and play_started and fraud_case.stage in [2,3] and player.mounted_vehicle==null and player.global_position.distance_to(object.global_position)<3.:
		hud.show_fraud_case()
		return
	if content_world.use_object(id):
		return
	if object.event_name in HITTABLE:
		_notice("點右下「攻擊」敲下去" if touch_controls.enabled else "按滑鼠左鍵敲下去")
		return
	if id == "branch_console":
		if missions.mission_index != 4 or missions.chapter_complete:
			_notice("先照左上角的任務走，現在還不用動總開關。")
			return
		hud.show_phone()
		return
	if object.event_name == "pickup_weapon":
		var weapon := "bat" if id == "bat_pickup" else "pulse"
		if player.grant_weapon(weapon):
			player.equip_weapon(weapon)
			object.set_collected(true)
			_notice("拿到了｜點「換工具」切換" if touch_controls.enabled else "拿到了｜按 Q 切換")
		return
	if id == "wrench":
		if _event("pickup_wrench", id):
			player.grant_weapon("wrench")
			player.equip_weapon("wrench")
			object.set_collected(true)
		else: _notice("先把手上的任務目標做完")
		return
	if _event(object.event_name, id):
		if id == "service_gate":
			_entry_alert()
			_save(false)
			_notice("門開了。貼著牆走，別靠近保全。")
		elif id == "phone": _open_phone_story()
		elif id == "fake_sign":
			object.switch_power(false)
			_play_sfx("objective")
			_notice("拔掉插頭了。櫃子裡還有一份留言。")
		if id in ["pass", "record_1", "record_2", "summary", "shift_note"]:
			object.set_collected(true)
	else:
		_notice("先把手上的任務目標做完")
	# A receipt is available only after preserving the message and meeting Mei
	# on foot at the actual desk. The original mission event remains unchanged.
	if id == "mei" and play_started and fraud_case.stage == 1 and player.mounted_vehicle == null and player.global_position.distance_to(object.global_position) < 3.0:
		if fraud_case.meet_witness(): hud.show_fraud_case()

func _start_revisit(index: int) -> void:
	if not play_started or not revisits.start(index): return
	street_state.has_waypoint = false
	_resume()
	_notice("接下回訪了，跟著箭頭走")

func _hit_object(id: String) -> void:
	# Impact audio/FX come from HitFeedback via SevenPlayer.hit_landed.
	if id.begins_with("practice"):
		_event("practice_hit", id)

func _can_damage_object(id: String) -> bool:
	if not play_started or objects[id].collected:
		return false
	if id.begins_with("sandbox"):
		return true
	if id.begins_with("SIDE_") or id.begins_with("ACT_"):
		return content_world.can_damage(id)
	var objective: Dictionary = missions.get_current_objective()
	if id.begins_with("practice"):
		return missions.mission_index == 0 and "practice_hit" in objective.get("events", [])
	if id.begins_with("equipment"):
		return missions.mission_index == 4 and missions.branch == "smash" and "destroy_target" in objective.get("events", [])
	if id == "fake_sign":
		return missions.mission_index == 1 and "disable_sign" in objective.get("events", [])
	if id.begins_with("record"):
		return missions.mission_index == 4
	return true

func _destroyed_object(id: String) -> void:
	if objects.has(id) and objects[id].falls and not freeze_events and not get_tree().paused:
		var prop: StaticBody3D = objects[id]
		for guard: Node3D in get_tree().get_nodes_in_group("guards"):
			if guard.global_position.distance_to(prop.global_position) > 3.6 or guard.get("health") == null or guard.health <= 0: continue
			if not guard.has_method("stumble_from_prop") or not guard._has_line_of_sight(prop): continue
			guard.stumble_from_prop(prop.global_position)
			hud.show_toast("趁他沒站穩，快走！", Color("ffdf89"))
	if not freeze_events and not get_tree().paused and objects.has(id) and objects[id].broken:
		district_systems.record_action("destroy",id,"destroy:"+id)
	heat = minf(5, heat + 1)
	if id.begins_with("SIDE_"):
		content_world.accept("disable_sign", id)
		return
	if id == "fake_sign":
		objects[id].switch_power(false)
		_event("disable_sign", id)
	elif id.begins_with("equipment"):
		_event("destroy_target", id)
	elif id.begins_with("record"):
		_event("evidence_destroyed", id)
	else:
		_notice("敲壞了")

func _mount() -> void:
	var mounted: Variant = player.get("mounted_vehicle")
	if mounted != null:
		if mounted.exit() and mounted == car: _play_sfx("door_close")
		return
	if not nearest_vehicle:
		return
	if nearest_vehicle.enter(player):
		_play_sfx("bell" if nearest_vehicle == bicycle else "door_open")
		if nearest_vehicle == car: get_tree().create_timer(0.7,false).timeout.connect(_play_sfx.bind("car_start"))
		if nearest_vehicle == bicycle:
			_event("mount_bicycle", "bicycle")
		elif missions.mission_index >= 2:
			_event("unlock_car", "car")

func _update_routes() -> void:
	if missions.mission_index != 2:
		return
	for id: String in ["route_1", "route_2", "route_3"]:
		if not route_done.has(id) and player.global_position.distance_to(targets[id]) < 7.0:
			if _event("route_checkpoint", id):
				route_done[id] = true

func _event(event_name: String, target_id: String) -> bool:
	if freeze_events:
		return false
	return missions.handle_event(event_name, target_id)

func _on_mission_updated() -> void:
	if freeze_events:
		return
	_mission_feedback()
	if missions.mission_index != mission_state:
		_entry_alert()
		mission_state = missions.mission_index
		checkpoint_state = _snapshot(false)
	if missions.mission_index == 2 and missions.get_target_key() == "car" and player.global_position.distance_to(car.global_position) < 4:
		_event("unlock_car", "car")

## 任務完成的訊號比檢查點更新早。等這一格跑完再存，存檔裡的檢查點才是新的這一段；
## 以前存到的是上一段開頭，讀檔後重試，上一段已經拿走、敲壞的東西又會全部冒出來。
func _on_mission_completed(_id: String) -> void:
	_notice("任務完成")
	_save_mission.call_deferred()

func _save_mission() -> void:
	if not is_inside_tree(): return
	_save(false)
	_notice("任務完成｜進度存好了" if save_error == OK else "任務完成｜"+SaveScript.last_message)

func _on_chapter_complete(branch: String) -> void:
	hud.set_chain_progress(5)
	_play_sfx("mission")
	chapter_two.begin(missions)
	hud.show_chapter_complete(branch, _record_run(branch))

## 第一章結束頁或讀檔後都從這裡進第二章。
func _enter_chapter_two() -> void:
	if not chapter_two.active: chapter_two.begin(missions)
	if not expansion_complete:
		_resume()
		_notice("外圍街區還在載入，好了就能出發")
		return
	hud.hide_menus()
	chapter_field.sync()
	chapter_panel.card(func() -> void: hud.set_chain_progress(5); chapter_field.announce())

func _on_chapter_mission(index: int) -> void:
	hud.set_chain_progress(6+index)
	hud.show_toast("任務完成｜補給金 +%d" % int(ChapterTwoScript.definition()["missions"][index]["vouchers"]), Color("ffd36b"))
	_play_sfx("mission")
	_save.call_deferred(false)

func chapter_two_finished() -> void:
	chapter_field.stop()
	hud._refresh_mission()
	_notice("第二章完成｜街坊案件和街區活動可以繼續")
	_save(false)

## 新地點蓋好後，補上地圖區塊、障礙與裝置的可見距離設定。
func chapter_map_ready(sites: Node3D) -> void:
	hud._world_regions.append_array(sites.regions())
	hud._world_blocks.append_array(sites.bounds)
	if night: night.adopt(sites)
	if street_route: street_route.build(hud._world_blocks,WORLD_RADIUS)
	if not _device_settings.is_empty(): device_profiles.apply_scene(self,player)

func _on_health(current: float, _maximum: float) -> void:
	if current <= 0 and play_started:
		_after_defeat.call_deferred()

func _on_attack(_weapon: String) -> void:
	heat_clock = 0
	_play_sfx("swing", randf_range(0.92, 1.1))

func _notice(text: String) -> void:
	info_text = text
	info_time = clampf(1.6 + text.length() * 0.1, 4.0, 9.0) # 兩個人的對話要讀得完。

func _snapshot(include_checkpoint: bool = true) -> Dictionary:
	var world_objects: Dictionary = {}
	for id: String in objects:
		world_objects[id] = objects[id].state()
	var rescue_states: Dictionary = {}
	for id: String in people:
		var person: CharacterBody3D = people[id]
		rescue_states[id] = {"position": _vec(person.position), "following": person.following, "arrived": person.arrived}
	var saved_vehicle: String = "car" if player.get("mounted_vehicle") == car else ("bicycle" if player.get("mounted_vehicle") == bicycle else "")
	var guard_states: Dictionary = {}
	for id: String in guards:
		guard_states[id] = guards[id].get_state()
	var result: Dictionary = {"schema_version": 1, "missions": missions.to_dict(), "player": {"position": _vec(player.position), "health": player.get("health"), "inventory": player.get("inventory"), "weapon": player.get("equipped_weapon"), "pulse_energy": player.get("pulse_energy"), "vehicle": saved_vehicle},
		"objects": world_objects, "rescues": rescue_states, "vehicles": {"car": _vec(car.position), "bicycle": _vec(bicycle.position)}, "route_done": route_done.duplicate(), "heat": heat, "seconds_played": seconds_played}
	result["guards"] = guard_states
	result["optional"] = optional.to_dict()
	result["city_life"] = city_life.to_dict()
	result["district_systems"] = district_systems.to_dict()
	result["street_state"] = street_state.to_dict()
	result["player"]["stamina"] = player.stamina
	result["player"]["camera_yaw"] = player.get_view_yaw()
	result["taiwan_life"] = taiwan_life.to_dict()
	result["taiwan_activities"] = taiwan_activities.to_dict()
	if fraud_case:
		result["fraud_case"] = fraud_case.to_dict()
		if include_checkpoint and not _interrupted_case.is_empty():
			result["fraud_case"]["reading"]=_interrupted_case
	result["chapter_two"] = chapter_two.to_dict()
	result["purse"] = purse.to_dict()
	result["crew"] = crew.to_dict()
	if investigations: result["investigations"] = investigations.to_dict()
	if include_checkpoint:
		result["checkpoint"] = checkpoint_state.duplicate(true)
	return result

func _vec(p: Vector3) -> Array[float]:
	return [p.x, p.y, p.z]

func _from_vec(data: Variant, fallback: Vector3) -> Vector3:
	if data is Array and data.size() == 3:
		return Vector3(float(data[0]), float(data[1]), float(data[2]))
	return fallback

func _save(show_notice: bool = true) -> void:
	if not startup_complete: return
	# 倒下到重試之間不寫入零生命。補發憑條仍由廣告系統重查。
	if player.health <= 0.0:
		save_error = ERR_BUSY
		return
	if not play_started:
		return
	if not expansion_complete and (absf(player.position.x)>=150 or absf(player.position.z)>=150):
		save_error = ERR_BUSY
		_outer_world_loading_notice()
		return
	save_error = SaveScript.save_state(_snapshot(), _save_slot())
	if show_notice: _tell("進度存好了" if save_error == OK else SaveScript.last_message)
	elif save_error != OK: _notice(SaveScript.last_message)

## 選單開著時會蓋住街上的提示框，同一句話也寫在選單上，按了才看得到反應。
func _tell(text: String) -> void:
	_notice(text)
	if hud.is_menu_open(): hud.show_message(text)

func _load(slot: int = 0) -> void:
	if not startup_complete: return
	if slot < 1: slot = _save_slot()
	if not expansion_complete:
		# 標題畫面比外圍街區早出來。先記著，蓋好了就自動接上，不用玩家一直按。
		if play_started: _tell("外圍街區還在載入，等一下再讀。")
		else:
			_load_waiting = SaveScript.has_save(slot)
			_tell("街區還在準備，好了就接上次的進度" if _load_waiting else "還沒有存檔可以讀。")
		return
	_load_waiting = false
	var data: Dictionary = SaveScript.load_state(slot)
	if data.is_empty():
		_tell(SaveScript.last_message)
		return
	var words := "進度讀好了"
	if not _valid_world_save(data) or not _restore(data):
		data = SaveScript.load_backup(slot)
		if data.is_empty() or not _restore(data):
			_tell("這份存檔讀不完整，檔案和現在的進度都沒動到")
			return
		words = "最新那份讀不完整，先接上一份"
	if data.get("checkpoint") is Dictionary and _valid_world_save(data["checkpoint"]):
		checkpoint_state = data["checkpoint"].duplicate(true)
	else:
		# Backward-compatible recovery for alpha saves created before checkpoints.
		checkpoint_state = _snapshot(false)
		var reset_objects: Dictionary = checkpoint_state["objects"]
		if missions.mission_index == 0:
			reset_objects["wrench"] = {"health": 35.0, "broken": false, "collected": false}
			reset_objects["practice_1"] = {"health": 35.0, "broken": false, "collected": false}
			reset_objects["practice_2"] = {"health": 35.0, "broken": false, "collected": false}
	play_started = true
	for key: String in _title_settings: _setting_changed(key,_title_settings[key])
	_title_settings.clear()
	_set_title_world_hidden(false)
	_resume()
	_notice(words+"。原本的位置有新攤位或店面，已移到安全處" if _relocated_save else words)
	var merged: String = purse.merge_words()
	if not merged.is_empty():
		purse.told = true
		_notice(merged)
		_save(false)
	else: purse.told = true
	# 只恢復玩家中斷時正在看的那一頁；不重發交談、任務或獎勵事件。
	var reading:Variant=data.get("fraud_case",{}).get("reading","")
	if fraud_case.stage in [2,3,4] and reading is String and reading in ["case","receipt","message"]:
		hud.show_fraud_case()
		if reading!="case":hud.fraud_panel.inspect(reading=="receipt")

# ---------------------------------------------------------------- 換手機
func _export_code() -> String:
	var data: Dictionary = _snapshot() if play_started else SaveScript.load_state(_save_slot())
	if data.is_empty(): return ""
	return TransferScript.pack(data,{"revisits":revisits.records.duplicate(true),"runs":run_records.export_records()})

## 收下別支手機的進度：先在遊戲裡讀得起來，才留一份舊的、寫進存檔；中間任何一步不對就放回原本的。
func _accept_code(box: Dictionary) -> String:
	var data: Dictionary = box["data"]
	if not _valid_world_save(data): return "這份進度的內容對不起來，沒有匯入。現在的進度沒動到。"
	if not expansion_complete: return "街區還在準備，等一下再按一次。"
	var before: Dictionary = _snapshot() if play_started else {}
	var stored: Dictionary = SaveScript.load_state(_save_slot())
	var problem := ""
	if not _restore(data): problem = "這份進度讀到一半不對，已經放回原本的。"
	else:
		if not stored.is_empty(): SaveScript.keep_copy(stored,_save_slot())
		if SaveScript.save_state(data,_save_slot()) != OK: problem = SaveScript.last_message
	if not problem.is_empty():
		if not before.is_empty(): _restore(before)
		return problem
	revisits.merge_records(box.get("extra",{}).get("revisits",{}))
	run_records.merge_records(box.get("extra",{}).get("runs",{}))
	_load()
	return ""

# ---------------------------------------------------------------- 離開 App 與返回鍵
func _notification(what: int) -> void:
	if not startup_complete: return
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST: _go_back()
		NOTIFICATION_APPLICATION_PAUSED:
			# 切到背景後系統隨時可能把 App 關掉，先存再說。
			if play_started:
				if hud.get_menu_mode()=="case" and fraud_case.stage in [2,3,4]:
					var photo:Control=hud._root.get_node_or_null("EvidenceInspector")
					_interrupted_case="case"
					if is_instance_valid(photo) and not photo.is_queued_for_deletion() and photo.is_visible_in_tree():
						_interrupted_case="receipt" if photo.receipt else "message"
				_save(false)
				_interrupted_case=""
			_hold_play()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile"): _hold_play()

## 來電、拉下通知或切走時停在暫停頁，回來不會已經被保全打倒。
func _hold_play() -> void:
	if play_started and is_inside_tree() and not get_tree().paused: hud.show_pause()

## Android 返回鍵：有開東西就收起來，走在街上就暫停，回到標題才離開 App。
func _go_back() -> void:
	var inspector: Node = hud._root.get_node_or_null("EvidenceInspector")
	if is_instance_valid(story_intro): story_intro.finish(true)
	elif chapter_panel.is_open(): chapter_panel.cancel()
	elif inspector: inspector.queue_free()
	elif is_instance_valid(investigation_panel.surface): investigation_panel.close()
	elif not hud.is_menu_open():
		if play_started: hud.show_pause()
	elif hud.get_menu_mode() == "title":
		if OS.has_feature("android"): get_tree().quit()
	else: hud._menu_back()

func _valid_world_save(data: Dictionary) -> bool:
	if data.has("investigations") and not investigations.valid(data["investigations"]): return false
	if data.has("fraud_case") and not FraudCaseScript.valid(data["fraud_case"]): return false
	if data.has("chapter_two") and not ChapterTwoScript.valid(data["chapter_two"]): return false
	if data.has("crew") and not Crew.valid(data.crew): return false
	if data.has("purse") and not PurseScript.valid(data["purse"]): return false
	if data.get("schema_version") != 1:
		return false
	for key: String in ["missions", "player", "objects", "rescues", "vehicles", "route_done"]:
		if not data.get(key) is Dictionary:
			return false
	var player_data: Dictionary = data["player"]
	if player_data.has("stamina") and not _valid_number(player_data["stamina"],0,120): return false
	if player_data.has("camera_yaw") and not _valid_number(player_data["camera_yaw"],-10000,10000): return false
	if not _valid_vector_data(player_data.get("position")) or not _valid_number(player_data.get("health"), 0, 100):
		return false
	if not _valid_number(player_data.get("pulse_energy", 12), 0, 12):
		return false
	if not player_data.get("inventory", {}) is Dictionary:
		return false
	var inventory: Dictionary = player_data.get("inventory", {})
	for category: String in inventory:
		if category not in ["melee", "ranged"] or not inventory[category] is Array:
			return false
		var allowed: Array = ["wrench", "bat"] if category == "melee" else ["pulse"]
		if inventory[category].size() > allowed.size():
			return false
		var found: Dictionary = {}
		for item: Variant in inventory[category]:
			if not item is String or item not in allowed or found.has(item):
				return false
			found[item] = true
	if not player_data.get("weapon", "") is String or player_data.get("weapon", "") not in ["", "wrench", "bat", "pulse"]:
		return false
	if player_data.get("vehicle", "") not in ["", "car", "bicycle"]:
		return false
	for dictionary_key: String in ["objects", "rescues"]:
		for key: String in data[dictionary_key]:
			if not data[dictionary_key][key] is Dictionary:
				return false
	for key: String in data["objects"]:
		var object_state: Dictionary = data["objects"][key]
		if not _valid_number(object_state.get("health", 35), 0, 35):
			return false
		if not object_state.get("broken", false) is bool or not object_state.get("collected", false) is bool:
			return false
	for key: String in data["rescues"]:
		var rescue_state: Dictionary = data["rescues"][key]
		if not _valid_vector_data(rescue_state.get("position")):
			return false
		if not rescue_state.get("following", false) is bool or not rescue_state.get("arrived", false) is bool:
			return false
	for key: String in data["vehicles"]:
		if key not in ["car", "bicycle"] or not _valid_vector_data(data["vehicles"][key]):
			return false
	if data.has("guards"):
		if not data["guards"] is Dictionary:
			return false
		for key: String in data["guards"]:
			var state: Variant = data["guards"][key]
			if not state is Dictionary or not _valid_number(state.get("health"), 0, 75) or not _valid_vector_data(state.get("position")):
				return false
	if not _valid_number(data.get("heat", 0), 0, 5) or not _valid_number(data.get("seconds_played", 0), 0, 10000000):
		return false
	if data.has("optional"):
		if not data["optional"] is Dictionary:
			return false
		var probe := OptionalScript.new()
		var valid: bool = probe.from_dict(data["optional"])
		probe.free()
		if not valid: return false
	if data.has("city_life"):
		if not data["city_life"] is Dictionary or not _valid_number(data["city_life"].get("clock", 0), 0, 100000000): return false
	if data.has("district_systems"):
		if not data["district_systems"] is Dictionary: return false
		var system_probe := SystemsScript.new()
		var system_valid: bool = system_probe.from_dict(data["district_systems"])
		system_probe.free()
		if not system_valid: return false
	if data.has("street_state"):
		if not data["street_state"] is Dictionary: return false
		var street_probe := StreetScript.new()
		street_probe.world_radius = WORLD_RADIUS-5.0
		if not street_probe.from_dict(data["street_state"]): return false
	if data.has("taiwan_life"):
		if not data["taiwan_life"] is Dictionary: return false
		var life_probe := TaiwanLifeScript.new()
		var life_valid: bool = life_probe.from_dict(data["taiwan_life"])
		life_probe.free()
		if not life_valid: return false
	if data.has("taiwan_activities"):
		if not data["taiwan_activities"] is Dictionary: return false
		var activity_probe := TaiwanActivitiesScript.new()
		var activity_valid: bool = activity_probe.from_dict(data["taiwan_activities"])
		activity_probe.free()
		if not activity_valid: return false
	return true

func _valid_number(value: Variant, minimum: float, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= minimum and float(value) <= maximum

func _valid_vector_data(value: Variant) -> bool:
	if not value is Array or value.size() != 3:
		return false
	for component: Variant in value:
		if not _valid_number(component, -1000, 1000):
			return false
	return true

func _restore(data: Dictionary) -> bool:
	_end_shop_shot()
	if not _valid_world_save(data):
		return false
	freeze_events = true
	if not missions.from_dict(data.get("missions", {})):
		freeze_events = false
		return false
	if fraud_case:
		if data.has("fraud_case"): fraud_case.from_dict(data["fraud_case"])
		else: fraud_case.reset()
	if investigations:
		if data.has("investigations"): investigations.from_dict(data["investigations"])
		else: investigations.reset()
	# 0.40.0 以前的存檔沒有第二章欄位；第一章做完的直接接上去。
	if data.has("chapter_two") and (missions.chapter_complete or not data["chapter_two"]["active"]): chapter_two.from_dict(data["chapter_two"])
	else: chapter_two.reset()
	if missions.chapter_complete and not chapter_two.active: chapter_two.begin(missions)
	mission_state = missions.mission_index
	car.force_release()
	bicycle.force_release()
	var p_data: Dictionary = data.get("player", {})
	player.position = _from_vec(p_data.get("position"), Vector3(-56, 0.2, 52))
	_relocated_save = false
	var shop_bounds := AABB(Vector3(-62,0,61),Vector3(16,8,8)).grow(0.5)
	var street := preload("res://scripts/world/opening_street.gd")
	if p_data.get("vehicle","")=="" and (shop_bounds.has_point(player.position+Vector3.UP) or street.overlaps_market(self, player.position)):
		player.position = _safe_saved_position(player.position)
		_relocated_save = true
	player.velocity = Vector3.ZERO
	player.reset_view(float(p_data.get("camera_yaw",PI+atan2(4.0,5.0))))
	var loaded_health := float(p_data.get("health", 100))
	player.set("health", loaded_health if loaded_health > 0 else player.maximum_health)
	var inventory_data: Dictionary = p_data.get("inventory", {})
	player.clear_inventory()
	for category: String in inventory_data:
		for weapon: String in inventory_data[category]:
			player.grant_weapon(weapon)
	var equipped: String = String(p_data.get("weapon", "wrench"))
	player.equip_weapon(equipped)
	player.set("pulse_energy", int(p_data.get("pulse_energy", 12)))
	var o_data: Dictionary = data.get("objects", {})
	for id: String in objects:
		objects[id].restore(o_data.get(id, {}))
	var r_data: Dictionary = data.get("rescues", {})
	for id: String in people:
		var person: CharacterBody3D = people[id]
		var state: Dictionary = r_data.get(id, {})
		person.position = _from_vec(state.get("position"), targets[id])
		if street.overlaps_market(self, person.position): person.position = _safe_saved_position(person.position)
		person.set_progress(bool(state.get("following", false)), bool(state.get("arrived", false)))
	_sync_sign()
	_entry_tip = false
	_fight_tip = false
	_route_side = false
	var v_data: Dictionary = data.get("vehicles", {})
	car.position = _from_vec(v_data.get("car"), targets["car"])
	bicycle.position = _from_vec(v_data.get("bicycle"), targets["bicycle"])
	car.velocity = Vector3.ZERO
	bicycle.velocity = Vector3.ZERO
	var g_data: Dictionary = data.get("guards", {})
	for id: String in guards:
		if g_data.has(id):
			guards[id].restore_state(g_data[id])
			# A save can land between a lethal hit and the end of the knockdown.
			# Replay only the entrance event. The mission deduplicates by guard ID.
			if missions.mission_index == 1 and missions.current_objective == 0 and guards[id].health <= 0:
				missions.handle_event("defeat_guard", id)
	var vehicle_id: String = String(p_data.get("vehicle", ""))
	for ride: CharacterBody3D in [car, bicycle]:
		if street.overlaps_market(self, ride.position, 2.1 if ride == car else 1.0):
			ride.reset()
			if vehicle_id == ("car" if ride == car else "bicycle"):
				player.position = ride.position
				_relocated_save = true
	if vehicle_id in ["car", "bicycle"]:
		var restored_vehicle: CharacterBody3D = car if vehicle_id == "car" else bicycle
		if not restored_vehicle.enter(player):
			player.position = restored_vehicle.position + Vector3(3, 0.1, 0)
	route_done = data.get("route_done", {}).duplicate()
	heat = float(data.get("heat", 0))
	seconds_played = float(data.get("seconds_played", 0))
	if data.has("optional"): optional.from_dict(data["optional"])
	else: optional.reset()
	if data.has("city_life"): city_life.from_dict(data["city_life"])
	if data.has("district_systems"): district_systems.from_dict(data["district_systems"])
	else: district_systems.reset()
	if data.has("street_state"): street_state.from_dict(data["street_state"])
	else: street_state.reset()
	if data.has("taiwan_life"): taiwan_life.from_dict(data["taiwan_life"])
	else: taiwan_life.reset()
	if data.has("taiwan_activities"): taiwan_activities.from_dict(data["taiwan_activities"])
	else: taiwan_activities.reset()
	crew.restore(data.get("crew",{}))
	if data.has("purse"): purse.from_dict(data["purse"])
	else: purse.from_old_save()
	_refresh_system_stats()
	player.set_stamina(float(p_data.get("stamina",player.maximum_stamina)))
	district_systems.reset_walk_sample()
	_apply_preferences()
	freeze_events = false
	# Loaded/rolled-back progress is not a fresh completion: resync R1 feedback.
	_feedback_mission = missions.mission_index
	_feedback_objective = missions.current_objective
	if hud: hud.set_chain_progress(5+chapter_two.mission if missions.chapter_complete else missions.mission_index)
	chapter_panel.dismiss()
	if chapter_two.running(): chapter_field.resumed()
	else: chapter_field.stop()
	return true

func _retry(after_defeat: bool = false) -> void:
	if not startup_complete: return
	_resume()
	if chapter_two.running():
		player.restore_health()
		chapter_field.retry()
		return
	if missions.chapter_complete:
		# 兩章都做完就沒有「這一段開頭」可以退。以前會整份倒回第二章剛開始。
		car.force_release()
		bicycle.force_release()
		player.restore_health()
		player.position = Vector3(-56, 0.2, 52)
		player.velocity = Vector3.ZERO
		district_systems.reset_walk_sample()
		_notice("先回車店喘口氣，進度都在")
		return
	var keep_case: Dictionary = fraud_case.to_dict()
	var keep_investigations: Dictionary = investigations.to_dict()
	var keep_optional: Dictionary = optional.to_dict()
	var keep_systems: Dictionary = district_systems.to_dict()
	var keep_purse: Dictionary = purse.to_dict()
	var keep_street: Dictionary = street_state.to_dict()
	var keep_life: Dictionary = taiwan_life.to_dict()
	var keep_activities: Dictionary = taiwan_activities.to_dict()
	var keep_optional_objects: Dictionary = {}
	for id: String in objects:
		if id.begins_with("SIDE_") or id.begins_with("ACT_"):
			keep_optional_objects[id] = objects[id].state()
	var keep_gate: bool = after_defeat and missions.mission_index == 1 and missions.used_side_gate()
	var elapsed := seconds_played
	if not keep_gate: missions.restart_current()
	if not checkpoint_state.is_empty() and not keep_gate:
		var rollback := checkpoint_state.duplicate(true)
		rollback["missions"] = missions.to_dict()
		# 舊進度可能沒有任務起點，當前存檔中的招牌已倒、通行證也可能已收走。
		if missions.mission_index == 1:
			for id: String in ["fake_sign","pass","summary"]: rollback["objects"][id] = {}
		rollback["fraud_case"] = keep_case
		rollback["investigations"] = keep_investigations
		rollback["optional"] = keep_optional
		rollback["district_systems"] = keep_systems
		rollback["purse"] = keep_purse
		rollback["crew"] = crew.to_dict()
		rollback["street_state"] = keep_street
		rollback["taiwan_life"] = keep_life
		rollback["taiwan_activities"] = keep_activities
		for id: String in keep_optional_objects: rollback["objects"][id] = keep_optional_objects[id]
		_restore(rollback)
	car.force_release()
	bicycle.force_release()
	player.restore_health()
	seconds_played = elapsed
	_entry_alert()
	var retry_position := Vector3(-56, 0.2, 52) if missions.mission_index < 3 else Vector3(21, 0.2, 25)
	if keep_gate: retry_position = Vector3(-19.4,0.15,-13.3)
	if missions.mission_index == 2 and missions.current_objective >= 2:
		var previous_route: int = mini(missions.current_objective - 1, 3)
		retry_position = targets["route_%d" % previous_route] + Vector3(1, 0.1, 0)
		bicycle.position = retry_position + Vector3(1, 0, 0)
	player.position = retry_position
	player.velocity = Vector3.ZERO
	district_systems.reset_walk_sample()
	_notice("側門還開著，已經拿到的證物都還在。" if keep_gate else "回到這一段的開頭了，再來一次")

# ---------------------------------------------------------------- R1 fun/polish
func _setup_fun_layer() -> void:
	sounds = SoundsScript.new()
	add_child(sounds)
	hit_feedback = HitFeedbackScript.new()
	hit_feedback.name = "HitFeedback"
	add_child(hit_feedback)
	hit_feedback.setup(player, sounds)
	if player.motion and player.motion.lock: player.motion.lock.stepped.connect(_on_step)
	player.hit_landed.connect(hit_feedback.on_hit)
	player.opening_found.connect(func() -> void:
		_play_sfx("swing", 1.3)
		if player.can_counter(): hud.show_toast("閃過了，快反擊！", Color("ffdf89")))
	player.parried.connect(func() -> void: hud.show_toast("架開了，再點一次抓摔！", Color("ffdf89")))
	player.throw_landed.connect(func() -> void: hud.show_toast("摔倒了，趁現在！", Color("ffcf77")))
	player.counter_landed.connect(func() -> void: hud.show_toast("反擊！", Color("ffcf77")))
	hit_feedback.combo_changed.connect(hud.set_combo)
	objective_beacon = BeaconScript.new()
	add_child(objective_beacon)
	objective_beacon.setup(player)
	run_records = RunRecordsScript.new()
	music = MusicScript.new()
	music.name = "MusicDirector"
	add_child(music)
	hud.ui_sound.connect(_play_sfx)
	hud.story_start_requested.connect(_start_story)

func _play_sfx(key: String, pitch: float = 1.0) -> void:
	if sounds: sounds.play(key, pitch)

func _on_step(_foot: int) -> void:
	var pace := Vector2(player.velocity.x,player.velocity.z).length()
	if pace < 0.6: return
	sounds.play("step_wet" if night and night.wet > 0.35 else "step", 1.0, clampf(pace-4.4,-3.0,3.0)*1.4)

## 現在該放哪一首、環境聲多大。半秒看一次就夠。
func _update_sound(delta: float) -> void:
	if not sounds: return
	var car_speed := absf(float(car.speed_mps)) if player.mounted_vehicle == car else 0.0
	var driving: bool = player.mounted_vehicle == car
	# 沒有行駛聲的檔案時，怠速聲自己跟著車速升高。
	var going := smoothstep(1.0,5.0,car_speed) if sounds.has_loop("engine_run") else 0.0
	sounds.loop("engine", 0.8*(1.0-going) if driving else 0.0, 1.0+car_speed*0.05)
	sounds.loop("engine_run", going*(0.55+0.45*clampf(car_speed/16.0,0.0,1.0)) if driving else 0.0, 0.62+car_speed*0.045+0.022*sin(seconds_played*0.83)+0.014*sin(seconds_played*2.17))
	# 輪胎聲自己一條，長度跟引擎不一樣，兩條疊起來不會同時回到開頭。
	sounds.loop("road", clampf((car_speed-3.0)/14.0,0.0,1.0) if driving else 0.0, 0.8+car_speed*0.02)
	var rolling := absf(float(bicycle.speed_mps)) if player.mounted_vehicle == bicycle else 0.0
	sounds.loop("bike_roll", clampf(rolling/7.0,0.0,1.0), 0.8+rolling*0.05)
	# 急煞：一格之內掉的速度夠多、而且原本開得快，輪胎才會叫。
	if driving and _last_car_speed > 7.0 and (_last_car_speed-car_speed)/maxf(delta,0.001) > 9.0 and _skid_wait <= 0.0:
		sounds.play("skid", 1.0, clampf(_last_car_speed-14.0,-6.0,2.0))
		_skid_wait = 1.8
	if rolling > 1.0 and _last_bike_speed > 3.0 and (_last_bike_speed-rolling)/maxf(delta,0.001) > 8.0 and _skid_wait <= 0.0:
		sounds.play("bike_brake")
		_skid_wait = 1.8
	_last_bike_speed = rolling
	_skid_wait -= delta
	_last_car_speed = car_speed
	_pass_wait -= delta
	if _pass_wait <= 0.0:
		_pass_wait = 0.4
		for vehicle: Dictionary in city_life.traffic:
			var near: float = (vehicle["model"] as Node3D).global_position.distance_to(player.global_position)
			if near < 16.0 and float(vehicle["speed"]) > 3.0:
				sounds.play("pass", 1.0, -near*0.5)
				_pass_wait = 9.0
				break
	_music_clock -= delta
	if _music_clock > 0.0: return
	_music_clock = 0.5
	var inside: float = chapter_field.interior
	var dark: float = night.night if night else 0.0
	sounds.loop("rain", (night.rain if night else 0.0)*(1.0-0.75*inside))
	sounds.loop("city", (0.35+0.35*dark)*(1.0-0.7*inside))
	if not music or Time.get_ticks_msec()*0.001 < _win_until: return
	var angry := false
	for guard: Node in guards.values()+chapter_field.guards:
		if is_instance_valid(guard) and guard.visible and guard.health > 0.0 and guard.state in ["chase","attack","hit"] and guard.global_position.distance_to(player.global_position) < 22.0: angry = true
	var sneaking: bool = chapter_two.running() and chapter_two.key() in ["gather","secure"] or inside > 0.5
	music.play("fight" if angry else "stealth" if sneaking else "street_night" if dark > 0.45 else "street_day")

func _play_win() -> void:
	_play_sfx("mission")
	if music and music.has_track("win"):
		music.play("win")
		_win_until = Time.get_ticks_msec()*0.001+6.0

## 開始：直接站在車店門口。阿遠手機裡的對話，走到店裡看手機時才打開。
func _start_story() -> void:
	if not startup_complete: return
	_new_game()
	if not play_started or not is_inside_tree(): return
	fraud_case.preserve_message()
	# 標題由 _new_game 播一次。第一個提示留給手勢與車店的黃鍵。
	info_time = 0.0
	_shop_greeting()


## 美晴在車店門口叫住阿遠。這段不鎖操作，推搖桿、轉頭或開選單隨時切回肩後。
func _shop_greeting() -> void:
	if contact_people.is_empty() or _shop_camera: return
	var mei: Node3D = contact_people[0]
	var forward := mei.global_basis.z.normalized()
	var right := mei.global_basis.x.normalized()
	_shop_camera = Camera3D.new()
	_shop_camera.name = "ShopGreeting"
	_shop_camera.fov = 44.0
	add_child(_shop_camera)
	_shop_camera.global_position = mei.global_position + forward * 1.66 + right * 0.34 + Vector3.UP * 1.57
	_shop_camera.look_at(mei.global_position + Vector3.UP * 1.4 - right * 0.28)
	_shop_camera.current = true
	objective_beacon.clear_target()
	var clips := mei.find_children("*", "AnimationPlayer", true, false)
	if clips.is_empty(): return
	var anim: AnimationPlayer = clips[0]
	for clip: StringName in anim.get_animation_list():
		if str(clip).get_slice("/", str(clip).get_slice_count("/") - 1) == "talk":
			anim.play(clip, 0.12)
			break


func _end_shop_shot() -> void:
	if not _shop_camera: return
	player.get_camera().current = true
	_shop_camera.queue_free()
	_shop_camera = null
	if contact_people.is_empty(): return
	for anim: AnimationPlayer in contact_people[0].find_children("*", "AnimationPlayer", true, false):
		for clip: StringName in anim.get_animation_list():
			if str(clip).get_slice("/", str(clip).get_slice_count("/") - 1) == "idle":
				anim.play(clip, 0.18)
				break


## 第一次看車店那支手機：把跟「客服」的對話從頭翻一遍。
func _open_phone_story() -> void:
	if is_test_mode or not is_inside_tree() or is_instance_valid(story_intro): return
	story_intro = StoryIntroScript.new()
	story_intro.finished.connect(_on_story_finished)
	add_child(story_intro)
	get_tree().paused = true

func _on_story_finished(_skipped: bool) -> void:
	story_intro = null
	_resume()

func _announce_mission() -> void:
	if not hud or not missions or missions.chapter_complete: return
	var mission: Dictionary = missions.get_current_mission()
	if mission.is_empty(): return
	hud.set_chain_progress(missions.mission_index)
	hud.show_banner("斷鏈行動｜第 %d／5 環" % [missions.mission_index + 1], str(mission.get("title", "")), str(mission.get("dialogue", "")))

## Objective/mission completion feedback driven by the mission manager state.
func _mission_feedback() -> void:
	if not hud or not missions.started: return
	var index: int = missions.mission_index
	var objective: int = missions.current_objective
	if missions.chapter_complete:
		_feedback_mission = index
		_feedback_objective = objective
		return
	if index == _feedback_mission + 1:
		var finished: Dictionary = missions.missions[_feedback_mission] if _feedback_mission >= 0 and _feedback_mission < missions.missions.size() else {}
		hud.show_toast("任務完成｜補給金 +%d" % int(finished.get("parts_vouchers", 0)), Color("ffd36b"))
		_play_sfx("chain")
		_play_win()
		_announce_mission()
	elif index == _feedback_mission and objective == _feedback_objective + 1:
		var next := str(missions.get_current_objective().get("key", ""))
		match next:
			"read_message": hud.show_toast("收據留好了")
			"borrow_wrench": hud.show_toast("找到接待站的地址了")
			"practice": hud.show_toast("揮到一半再點一次，接著打")
			"close_facade": hud.show_toast("拔電源，或砸倒招牌")
			"get_pass": hud.show_toast("招牌熄了，通行證在裡面")
			"route_1": hud.show_toast("穿過巷子，騎回車店")
			"route_2", "route_3": hud.show_toast("還有兩個路口" if next == "route_2" else "最後一個路口")
			"deliver_pass": hud.show_toast("美晴在店門口等你")
			_: hud.show_toast("完成了")
		_play_sfx("objective")
	_feedback_mission = index
	_feedback_objective = objective

## 從車店走向前站時，玩家沿街選路，箭頭隨之換到側門或正門，不強制開選單。
func _approach_station(default_target: String) -> String:
	var p := player.global_position
	var gate: Vector3 = targets["service_gate"]
	if not _entry_tip and p.distance_to(gate) < 32.0:
		_entry_tip = true
		_notice("美晴：看到右手邊那道門了嗎？我送零件都從那裡進去。")
	if not _fight_tip:
		for guard: CharacterBody3D in guards.values():
			if guard.health > 0 and guard.global_position.distance_to(p) < 8.0:
				_fight_tip = true
				_notice("他出拳就點「架開」，再點「抓摔」。也能閃身反擊。" if touch_controls.enabled else "出拳時按 V 架開，再按 V 抓摔。也能按 C 閃身再按左鍵反擊。")
				break
	if p.x > gate.x - 3.5: _route_side = true
	elif p.x < gate.x - 6.0: _route_side = false
	return "service_gate" if _route_side else default_target


func _update_guidance(active_target: String, delta: float = 0.0) -> void:
	if not objective_beacon or _shop_camera: return
	if targets.has(active_target) and (not missions.chapter_complete or active_target != missions.get_target_key()):
		var point: Vector3 = targets[active_target]
		if active_target == "mei" and not contact_people.is_empty(): point = contact_people[0].global_position
		objective_beacon.set_target(point,_subject_at(point))
		var toward := point
		var meters := Vector2(player.global_position.x - point.x, player.global_position.z - point.z).length()
		if street_route and not at_crew_site("roof"):
			toward = street_route.next_point(player.global_position,point,delta)
			meters = street_route.length
			hud.route_points = street_route.path()
		hud.map_facing = PI-player._visual_root.rotation.y if is_instance_valid(player._visual_root) else 0.0
		hud.aim_guide(get_viewport().get_camera_3d(),player.global_position,toward,meters)
		hud.set_target_distance(meters)
	else:
		objective_beacon.clear_target()
		hud.route_points = PackedVector2Array()
		hud.set_target_distance(-1.0)
	hud.set_controls_hint_visible(seconds_played < 45.0)
	_update_sound(delta)

## 目標那裡站著誰、擺著什麼：讓那個人或那件東西自己亮起來。
func _subject_at(point: Vector3) -> Node3D:
	var best := 2.7
	var found: Node3D = null
	var rows: Array = contact_people+people.values()+guards.values()+chapter_field.actors.values()+chapter_field.evacuees.values()+chapter_field.trucks.values()+[car,bicycle]
	if taiwan_world:
		for actor: Dictionary in taiwan_world.actors: rows.append(actor["node"])
	for id: String in objects:
		if not objects[id].collected and not objects[id].put_away: rows.append(objects[id])
	for node: Variant in rows:
		if not is_instance_valid(node) or not node is Node3D or not node.visible: continue
		var gap := Vector2(node.global_position.x-point.x,node.global_position.z-point.z).length()
		if gap < best:
			best = gap
			found = node
	return found

func _record_run(branch: String) -> Dictionary:
	var result: Dictionary = missions.scores.duplicate(true)
	result["seconds"] = seconds_played
	result["branch"] = branch
	if run_records == null: return {}
	run_records.persist = not is_test_mode
	var outcome: Dictionary = run_records.record(branch, result)
	outcome["time_text"] = "%d:%02d" % [floori(seconds_played / 60.0), int(seconds_played) % 60]
	outcome["progress"] = run_records.progress_text(branch)
	return outcome

func _polish_characters() -> void:
	if player: _apply_character_rim(player)
	for guard: Node in guards.values(): _apply_character_rim(guard)
	for person: Node in people.values(): _apply_character_rim(person)

## Rim light lifts dark clothing off the street and makes 64px silhouettes read.
func _apply_character_rim(root: Node) -> void:
	if _startup_progress != null and _startup_progress._software_renderer:
		SoftwareBudgetScript.apply_subtree(root)
		return
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or mesh_node.get_script() != null: continue
		for surface: int in mesh_node.mesh.get_surface_count():
			var material := mesh_node.get_active_material(surface) as BaseMaterial3D
			if material == null or material.rim_enabled: continue
			var polished := material.duplicate() as BaseMaterial3D
			polished.rim_enabled = true
			polished.rim = 0.55
			polished.rim_tint = 0.35
			mesh_node.set_surface_override_material(surface, polished)

func _exit_tree() -> void:
	if _title_world_hidden and is_instance_valid(_title_viewport):
		_title_viewport.disable_3d = _title_previous_disable_3d
	if _startup_progress != null: _startup_progress.cancel()


func _art_details() -> Dictionary:
	var result := {"hour":street_state.hour,"photos":[],"touch":[],"inspection":false,"seal":{},"case_labels":[]}
	if hud._mode == "case":
		for label: Node in hud._modal_box.find_children("*","Label",true,false):
			if not label.is_visible_in_tree(): continue
			var label_rect: Rect2 = label.get_global_rect()
			result.case_labels.append({"text":label.text,"rect":[label_rect.position.x,label_rect.position.y,label_rect.size.x,label_rect.size.y]})
	for name_value: String in ["InspectMessage","InspectReceipt"]:
		var b := hud._modal_box.find_child(name_value,true,false) as Button
		if b and b.is_visible_in_tree():
			var rect := b.get_global_rect()
			result.photos.append({"name":name_value,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
	var inspector: Node = hud._root.get_node_or_null("EvidenceInspector")
	if inspector:
		var rect: Rect2 = inspector._close.get_global_rect()
		var labels: Array = []
		for label: Node in inspector.find_children("*","Label",true,false):
			if not label.is_visible_in_tree(): continue
			var r: Rect2 = label.get_global_rect()
			labels.append({"text":label.text,"rect":[r.position.x,r.position.y,r.size.x,r.size.y]})
		var paper_rect: Rect2 = inspector._paper.get_global_rect()
		var marks: Array = []
		for marker: Node in inspector.find_children("*","PanelContainer",true,false):
			if marker is EvidenceInspectorScript.MarkedField:
				var marker_rect: Rect2 = marker.get_global_rect()
				marks.append({"text":marker.get_child(0).text,"circled":marker.circled,"rect":[marker_rect.position.x,marker_rect.position.y,marker_rect.size.x,marker_rect.size.y]})
		result.inspection = {"receipt":inspector.receipt,"close":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"paper":[paper_rect.position.x,paper_rect.position.y,paper_rect.size.x,paper_rect.size.y],"labels":labels,"marks":marks}
	for b: Button in touch_controls._action_buttons:
		if b.is_visible_in_tree(): result.touch.append({"action":touch_controls._action_buttons[b],"text":b.text})
	var seal := hud._modal_box.get_node_or_null("ArchiveSeal") as TextureRect
	if seal:
		var tape := hud._modal_box.get_node_or_null("ArchiveAdhesive") as Control
		var paper := hud._modal_panel.get_node_or_null("PaperImpact") as Control
		result.seal = {"scale":seal.scale.x,"paper_rotation":paper.rotation if paper else 0.0,"tape_alpha":tape.modulate.a if tape else 0.0,"applicator":seal.has_node("StampApplicator")}
	return result
