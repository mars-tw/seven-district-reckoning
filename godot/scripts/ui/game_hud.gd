class_name GameHUD
extends CanvasLayer
## Container-driven Traditional Chinese HUD and modals. Root owns gameplay actions.

signal resume_requested
signal case_continue_requested
signal save_requested
signal load_requested
signal retry_requested
signal new_game_requested
signal quit_requested
signal branch_selected(branch: String)
signal optional_selected(id: String)
signal optional_cancelled
signal supplies_requested
signal purchase_requested(id: String)
signal setting_changed(key: String, value: String)
signal waypoint_selected(point: Vector2)
signal waypoint_cleared
signal life_requested
signal device_selected(profile_name: String)
## R1: title CTA asks root to play the cold-open story before MAIN-001.
signal story_start_requested
signal menu_opened
signal ui_sound(key: String)
signal camera_requested(amount: float)

## R1 signature HUD element: one chain link per main mission (five in chapter one, four more in chapter two). Each
## completed mission snaps a link, echoing the title 斷鏈行動.
class ChainLinks extends Control:
	var whole: Texture2D = Art.ui("link_off")
	var cut: Texture2D = Art.ui("link_on")
	var total: int = 5
	var broken: int = 0
	var expanded: bool = false
	var flash: float = 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(150, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_broken(value: int) -> void:
		total = 9 if value >= 5 and expanded else 5
		value = clampi(value, 0, total)
		if value > broken: flash = 1.0
		broken = value
		queue_redraw()
	func _process(delta: float) -> void:
		if flash > 0.0:
			flash = maxf(0.0, flash - delta * 1.5)
			queue_redraw()
	func _draw() -> void:
		var side := minf(size.y, 22.0)
		var step := minf(size.x / float(total), side * 0.66)
		for index: int in total:
			var done := index < broken
			var tone := Color(1, 1, 1, 1.0 if done else 0.62)
			if done and index == broken - 1 and flash > 0.0: tone = Color(1.0 + flash, 1.0 + flash, 1.0 + flash)
			draw_texture_rect(cut if done else whole, Rect2(step * index, (size.y - side) * 0.5, side, side), false, tone)

const MapScript = preload("res://scripts/ui/district_map.gd")
const LifePanelScript = preload("res://scripts/ui/taiwan_life_panel.gd")
const Art = preload("res://scripts/ui/art_theme.gd")
const Wrap = preload("res://scripts/ui/cjk_wrap.gd")
const ArrowScript = preload("res://scripts/ui/guide_arrow.gd")
const MeterScript = preload("res://scripts/ui/meter.gd")
const TitleScript = preload("res://scripts/ui/title_screen.gd")
const BookScript = preload("res://scripts/ui/commission_book.gd")
const ShopScript = preload("res://scripts/ui/shop_page.gd")
const SaveScriptPage = preload("res://scripts/ui/save_page.gd")

const DARK := Color("16181d")
const INK := Color("f1e8d5")
const ACCENT := Color("ffb800")
const MUTED := Color("c6bdad")

## 整頁的畫面（首頁、委託簿、車店、存檔），一次只有一張。
var page: Control
var guide: Control
var touch: CanvasLayer
var purse: RefCounted
var crew_host: Node
var _down_at := Vector2.INF
var _last_down := -10000
var _avoid_at := Vector2.INF
var _until := 0
var _block_serial := 0
var _ignored_finger := -999

var shop_changed := Callable()
var commissions: RefCounted
var wardrobe: Node
var heal := Callable()
var export_code := Callable()
var accept_code := Callable()
var can_restore := Callable()
var save_card := Callable()
var insets := Vector2.ZERO # 橫拿時左右、直拿時上方被瀏海佔掉的寬度
var _scrim: TextureRect
var _banner_portrait: TextureRect

var _manager: Node
var _root: Control
var _hud: Control
var _overlay: Control
var _modal_box: VBoxContainer
var _modal_scroll: ScrollContainer
var _modal_content: VBoxContainer
var _title_start_button: Button
var _mission_label: Label
var _objective_label: Label
var _status_label: Label
var _prompt_label: Label
var _notice_label: Label
var _map_player := Vector2.ZERO
var _map_target := Vector2.ZERO
var _has_map_target := false
var _mode: String = ""
var _cached_notice: String = ""
var _notice_until := 0
var _optional: Node
var _life: Node
var _activities: Node
var _optional_label: Label
var _modal_panel: Control
var _modal_outer: MarginContainer
var _modal_margin: MarginContainer
var _hud_margin: MarginContainer
var _prompt_panel: PanelContainer
var _controls_hint: Label
var _systems: Node
var _ads: Node
var _street: RefCounted
var _world_regions: Array[Dictionary] = []
var _world_blocks: Array[AABB] = []
var _world_points: Dictionary = {}
var _large_map: Control
var _stamina_bar: Control
## 從標題畫面打開的頁面，返回時要回標題，不能掉進還沒開始的街上。
var _from_title: bool = false
## 由主程式接上：有沒有可以接著玩的進度。
var has_save := Callable()
var _menu_note: PanelContainer
var _menu_note_label: Label
var _menu_note_tween: Tween
var life_panel: RefCounted
var device_profile: String = "desktop"
var _world_radius: float = 150.0
var _navigation_roads: Array[Dictionary] = []
var _mission_panel: PanelContainer
var _health_bar: Control
var _chain: ChainLinks
var _banner: VBoxContainer
var _banner_kicker: Label
var _banner_title: Label
var _banner_line: Label
var _toast: Label
var _combo_label: Label
var _title_hid_hud: bool = false
var _dim: ColorRect
var _hurt_until := 0.0
var _stamina_full := true
var _banner_tween: Tween
var _compact_landscape_touch: bool = false
var _toast_tween: Tween
var banner_text: String = ""
var dialogue_text: String = ""
var notice_active := false # 有人在講話或系統提示；手機橫向平常收起提示框，這時要打開。
var toast_text: String = ""
var _return_footer: HBoxContainer
var _revisits: Node
var _start_revisit: Callable
var fraud_panel: RefCounted
var investigation_panel: CanvasLayer
var investigations: RefCounted
var chapter: RefCounted
var _enter_chapter: Callable

func bind_chapter(state: RefCounted, enter: Callable) -> void:
	chapter = state
	_enter_chapter = enter

func _in_chapter_two() -> bool:
	return chapter != null and chapter.active

func show_investigations() -> void:
	if investigation_panel: investigation_panel.open_hub()
var modal_resize_count := 0
var modal_sort_count := 0
var modal_sort_peak := 0
var _modal_sort_frame := -1
var _modal_sorts_in_frame := 0
var _banner_card: PanelContainer

func _trace_modal_sort() -> void:
	modal_sort_count += 1
	if _mode != "case": return
	var frame := Engine.get_process_frames()
	if frame != _modal_sort_frame:
		_modal_sort_frame = frame
		_modal_sorts_in_frame = 0
	_modal_sorts_in_frame += 1
	modal_sort_peak = maxi(modal_sort_peak, _modal_sorts_in_frame)

func layout_diagnostics() -> Dictionary:
	var panel := _modal_panel.get_global_rect()
	return {"resize_calls":modal_resize_count,"container_sorts":modal_sort_count,"peak_sorts_per_frame":modal_sort_peak,
		"panel":[panel.position.x,panel.position.y,panel.size.x,panel.size.y],
		"case_gutter_reserved":_modal_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_ALWAYS}

func bind_fraud_case(data: RefCounted) -> void:
	fraud_panel = preload("res://scripts/ui/fraud_case_panel.gd").new()
	fraud_panel.setup(self,data)

func show_fraud_case() -> void:
	if fraud_panel: fraud_panel.show_page()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_ui()
	_refresh_mission()


func bind_missions(manager: Node) -> void:
	if is_instance_valid(_manager) and _manager.updated.is_connected(_refresh_mission):
		_manager.updated.disconnect(_refresh_mission)
	_manager = manager
	if is_instance_valid(_manager):
		_manager.updated.connect(_refresh_mission)
	_refresh_mission()

func bind_optional(manager: Node) -> void:
	_optional = manager
	_optional.updated.connect(_refresh_optional)
	_refresh_optional()

func _refresh_optional() -> void:
	if not _optional or not _optional_label: return
	_optional_label.text = side_text()


## 手上那件委託現在要做什麼；沒有就空白，不佔畫面。
func side_text() -> String:
	if _activities and _activities.status=="active": return "%s｜%s" % [_activities.get_active_title(),_activities.get_active_text()]
	if _life and _life.status in ["active","choosing","returning","failed"]: return "%s｜%s" % [str(_life.get_active_title()).replace("第一章：","").replace("第二章：",""),_life.get_active_text()]
	if _optional and _optional.status in ["active","failed"]: return "%s｜%s" % [str(_optional.get_task(_optional.active_id).get("title","")),_worded(_optional.get_active_text())]
	return ""


func bind_systems(manager: Node, street: RefCounted) -> void:
	_systems = manager
	_street = street

func bind_ads(ads: Node) -> void:
	_ads = ads
	_ads.changed.connect(refresh_ads)

func refresh_ads() -> void:
	if _mode == "shop" and page is ShopPage: page.rebuild()


func setup_district_map(regions: Array[Dictionary], blocks: Array[AABB], points: Dictionary) -> void:
	_world_regions = regions.duplicate(true)
	_world_blocks = blocks.duplicate()
	_world_points = points.duplicate(true)

func bind_life(manager: Node, callbacks: Dictionary) -> void:
	_life = manager
	_life.updated.connect(_refresh_optional)
	life_panel = LifePanelScript.new()
	life_panel.setup(self,manager,callbacks)
	life_panel.set_profile(device_profile)
	_refresh_optional()

func bind_activities(manager: Node) -> void:
	_activities = manager
	_activities.updated.connect(_refresh_optional)
	_refresh_optional()

func set_device_profile(settings: Dictionary) -> void:
	device_profile = str(settings.get("profile","desktop"))
	if life_panel: life_panel.set_profile(device_profile)
	_resize_modal()
	_refresh_optional()
	_refresh_mission()

func objective_text() -> String:
	if investigation_panel and is_instance_valid(investigation_panel.surface) and investigation_panel.page == "fieldnote" and investigation_panel.document < investigations.definition().get("documents",[]).size():
		return "正在訪談｜"+investigations.definition().documents[investigation_panel.document].place+"\n讀原話，保留這位街坊提供的文件。"
	if investigations and investigations.pending() >= 0:
		var source: Dictionary = investigations.definition().documents[investigations.pending()]
		return "查證 %d／%d｜" % [investigations.entry().collected.size()+1,investigations.definition().documents.size()]+source.place+"\n"+source.title+"・靠近後互動留證"
	if investigations and not investigations.active.is_empty() and not investigations.entry().complete and investigations.ready_to_solve():
		var next_step := "原件已齊，開查證簿核對。"
		if investigations.active == "second_help":
			var count := int(investigations.entry().citations.get("0",-1) == 2)+int(investigations.entry().citations.get("1",-1) == 2)
			next_step = "已標兩句，去決定處置。" if count == 2 else "已標 %d／2，去原件找收費句。" % count
		elif investigations.active == "before_night": next_step = "揭時 %d／3，去核對收據。" % investigations.entry().reveal_steps.count(3)
		else: next_step = "已釘 %d／3，去核對三人的原話。" % investigations.entry().pins.size()
		return investigations.definition().title+"\n"+next_step+"\n委託簿 → 查證"
	if investigations and not investigations.street_result().is_empty():
		var result: Dictionary = investigations.street_result()
		if not investigations.street_at_source: return "回去看看｜"+result.place+"\n看看後來怎麼處理的。"
		return result.heading+"｜"+result.place+"\n"+result.payment+"；留存 %d 份原件。" % result.count+"\n"+result.line
	if not is_instance_valid(_manager): return ""
	if _in_chapter_two(): return chapter.objective()
	var text: String = _manager.get_objective_text()
	if device_profile in ["phone","tablet"]:
		text = touch_words(text)
	return text

## 手機、平板沒有鍵盤：文字裡的按鍵一律換成畫面上的黃鍵。
static func touch_words(text: String) -> String:
	return text.replace("按 E 交談","靠近後點黃鍵交談").replace("按 E","點黃鍵").replace("（Tab）","")

func _worded(text: String) -> String:
	return touch_words(text) if device_profile in ["phone","tablet"] else text

func set_expanded_map(radius: float, roads: Array[Dictionary]) -> void:
	_world_radius = radius
	_navigation_roads = roads.duplicate(true)

func show_life_phone(_category: String = "", _page: int = 0) -> void:
	show_book("now")


func show_life_station(id: String) -> void:
	if life_panel: life_panel.show_station(id)

func update_world_vehicles(car_position: Vector2, bike_position: Vector2) -> void:
	_world_points["car"] = car_position
	_world_points["bicycle"] = bike_position

func update_survival(stamina_value: float, maximum: float, _time_value: String, touch_enabled: bool) -> void:
	_stamina_bar.set_ratio(stamina_value/maxf(1.0,maximum))
	var compact: bool = get_viewport().get_visible_rect().size.x < 750 or get_viewport().get_visible_rect().size.y < 480
	_prompt_label.add_theme_font_size_override("font_size", 15 if compact and touch_enabled else 19)
	_prompt_label.max_lines_visible = 2 if compact and touch_enabled and not notice_active else -1


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var theme := Theme.new()
	var font_path := "res://assets/fonts/SevenDistrictSansTC-Regular.otf"
	if ResourceLoader.exists(font_path):
		theme.default_font = load(font_path)
	else:
		var system_font := SystemFont.new()
		system_font.font_names = PackedStringArray(["Microsoft JhengHei", "Noto Sans CJK TC", "sans-serif"])
		theme.default_font = system_font
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", ACCENT)
	theme.set_color("font_focus_color", "Button", ACCENT)
	theme.set_stylebox("normal", "Button", Art.button_style())
	theme.set_stylebox("hover", "Button", Art.button_style(true))
	theme.set_stylebox("pressed", "Button", Art.button_style(true))
	theme.set_stylebox("focus", "Button", Art.button_style(true))
	theme.set_color("font_hover_color", "Button", DARK)
	theme.set_color("font_pressed_color", "Button", DARK)
	theme.set_color("font_focus_color", "Button", DARK)
	_root.theme = theme
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	var margin := MarginContainer.new()
	_hud_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	_scrim = TextureRect.new()
	_scrim.name = "TaskScrim"
	_scrim.texture = Art.ui("scrim")
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_scrim)
	_hud.move_child(_scrim,0)
	var mission_panel := PanelContainer.new()
	_mission_panel = mission_panel
	mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mission_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	top.add_child(mission_panel)
	var mission_column := _padded_column(mission_panel, 2)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	mission_column.add_child(header)
	_mission_label = _label("", 21, ACCENT)
	_mission_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_mission_label)
	_chain = ChainLinks.new()
	_chain.tooltip_text = "斷鏈進度"
	_chain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_chain)
	_objective_label = _label("", 18)
	mission_column.add_child(_objective_label)
	_optional_label = _label("", 15, Color("ffd98f"))
	mission_column.add_child(_optional_label)
	for words: Label in [_mission_label,_objective_label,_optional_label]:
		words.add_theme_color_override("font_outline_color",Color(0.02,0.02,0.03,0.85))
		words.add_theme_constant_override("outline_size",4)
	# 安全值和體力平常收起來，受傷或在跑才出現。
	_health_bar = MeterScript.make("bar_red",168)
	_health_bar.name = "HealthBar"
	_health_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mission_column.add_child(_health_bar)
	_stamina_bar = MeterScript.make("bar_amber",120)
	_stamina_bar.name = "StaminaBar"
	_stamina_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mission_column.add_child(_stamina_bar)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	_notice_label = _label("", 16, ACCENT)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.05, 0.9))
	_notice_label.add_theme_constant_override("outline_size", 6)
	column.add_child(_notice_label)
	var prompt_panel := _panel()
	_prompt_panel = prompt_panel
	prompt_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt_panel.custom_minimum_size.x = 560
	column.add_child(prompt_panel)
	var prompt_column := _padded_column(prompt_panel, 4)
	_prompt_label = _label("靠近後按 E。", 19)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_column.add_child(_prompt_label)
	_status_label = _label("", 16, MUTED)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_column.add_child(_status_label)
	_controls_hint = _label("WASD 移動　左鍵攻擊　E 互動　F 上下車　Q 換工具　Tab 任務　Esc 暫停", 15, MUTED)
	if OS.has_feature("web"):
		_controls_hint.text = "WASD 移動　右鍵拖曳視角　左鍵攻擊　E 互動　F 上下車　Tab 任務"
	_controls_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_column.add_child(_controls_hint)
	guide = ArrowScript.new()
	guide.obstacles = _guide_obstacles
	_hud.add_child(guide)
	_build_feedback_layer()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_overlay)
	var dim := ColorRect.new()
	_dim = dim
	dim.color = Color(0.025, 0.045, 0.065, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var outer := MarginContainer.new()
	_modal_outer = outer
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 24)
	_overlay.add_child(outer)
	var center := CenterContainer.new()
	outer.add_child(center)
	var modal_panel := _panel()
	_modal_panel = modal_panel
	modal_panel.custom_minimum_size = Vector2(700, 0)
	center.add_child(modal_panel)
	var modal_margin := MarginContainer.new()
	_modal_margin = modal_margin
	for side: String in ["left", "right", "top", "bottom"]:
		modal_margin.add_theme_constant_override("margin_" + side, 20)
	modal_panel.add_child(modal_margin)
	_modal_content = VBoxContainer.new()
	_modal_content.add_theme_constant_override("separation", 8)
	_modal_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_margin.add_child(_modal_content)
	_modal_scroll = ScrollContainer.new()
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_scroll.follow_focus = true
	_modal_scroll.custom_minimum_size = Vector2(660, 400)
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_content.add_child(_modal_scroll)
	_modal_box = VBoxContainer.new()
	_modal_box.add_theme_constant_override("separation", 12)
	_modal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_scroll.add_child(_modal_box)
	_modal_box.sort_children.connect(_trace_modal_sort)
	_return_footer = HBoxContainer.new()
	_return_footer.add_theme_constant_override("separation",8)
	_modal_content.add_child(_return_footer)
	_button("返回",_menu_back,_return_footer).name = "AlwaysBack"
	_button("回到街上",_resume,_return_footer).name = "AlwaysResume"
	_menu_note = _panel()
	_menu_note.name = "MenuNote"
	_menu_note.add_theme_stylebox_override("panel",_card_style())
	_menu_note.visible = false
	_menu_note_label = _label("",16,ACCENT)
	_menu_note_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_menu_note_label.autowrap_mode = TextServer.AUTOWRAP_OFF # 自己斷行，框才會剛好包住字。
	_menu_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_note.add_child(_menu_note_label)
	_overlay.add_child(_menu_note)
	_overlay.hide()
	get_viewport().size_changed.connect(_resize_modal)
	_resize_modal()


func _card_style() -> StyleBox:
	return Art.plate("dark",Vector2(16,9),11.0)


func _build_feedback_layer() -> void:
	# A solid caption card sits above the lower controls, clear of world labels.
	_banner_card = _panel()
	_banner_card.name = "MissionCaption"
	_banner_card.add_theme_stylebox_override("panel",Art.plate("dark",Vector2(18,10),13.0))
	_hud.add_child(_banner_card)
	_banner = VBoxContainer.new()
	_banner.name = "MissionBanner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.add_theme_constant_override("separation", 4)
	_banner_card.modulate.a = 0.0
	_banner_card.add_child(_banner)
	# 字還沒照寬度折行之前，高度會被算成好幾倍；折好以後要縮回來，不然整塊鐵牌會蓋住畫面。
	_banner_card.minimum_size_changed.connect(_fit_banner,CONNECT_DEFERRED)
	_banner_kicker = _label("", 16, ACCENT)
	_banner_title = _label("", 40, INK)
	_banner_line = _label("", 19, Color("d8e4e6"))
	for label: Label in [_banner_kicker, _banner_title]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.05, 0.92))
		label.add_theme_constant_override("outline_size", 0)
		_banner.add_child(label)
	var dialogue := HBoxContainer.new()
	dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_theme_constant_override("separation", 12)
	_banner.add_child(dialogue)
	_banner_portrait = Art.image("meiqing-portrait", 52)
	_banner_portrait.custom_minimum_size.x = 52
	_banner_portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dialogue.add_child(_banner_portrait)
	_banner_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_line.add_theme_color_override("font_outline_color", DARK)
	_banner_line.add_theme_constant_override("outline_size", 0)
	dialogue.add_child(_banner_line)
	_toast = _label("", 24, Color("9fe0b0"))
	_toast.name = "ObjectiveToast"
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.03, 0.92))
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 0.40
	_toast.anchor_bottom = 0.40
	_toast.modulate.a = 0.0
	_hud.add_child(_toast)
	_combo_label = _label("", 24, Color("ffb35c"))
	_combo_label.name = "ComboCounter"
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.0, 0.92))
	_combo_label.add_theme_constant_override("outline_size", 8)
	_combo_label.anchor_left = 0.55
	_combo_label.anchor_right = 1.0
	_combo_label.anchor_top = 0.33
	_combo_label.anchor_bottom = 0.33
	_combo_label.offset_right = -150 # 右邊留給「跑」和攻擊鍵
	_combo_label.modulate.a = 0.0
	_hud.add_child(_combo_label)


## R1: mission-start banner with the mission's own speaker line.
func show_banner(kicker: String, title: String, line: String = "", seconds: float = 2.8) -> void:
	if _banner == null: return
	banner_text = title
	dialogue_text = line
	_banner_kicker.text = kicker
	_banner_title.text = title
	_banner_line.visible = not line.is_empty()
	_banner_portrait.visible = not line.is_empty() and line.begins_with("美晴") and get_viewport().get_visible_rect().size.y >= 500
	var compact: bool = get_viewport().get_visible_rect().size.x < 750
	# 手機橫拿高度很珍貴：第幾環左上角已經有了，字幕只留標題和台詞。
	var low: bool = get_viewport().get_visible_rect().size.y < 480
	_banner_kicker.visible = not low
	compact = compact or low
	_banner_title.add_theme_font_size_override("font_size", 18 if compact else 24)
	_banner_kicker.add_theme_font_size_override("font_size", 13 if compact else 16)
	_banner_line.add_theme_font_size_override("font_size", 14 if compact else 18)
	Wrap.write(_banner_line, line)
	_fit_banner()
	_banner_words = [kicker, title, line, seconds]
	if _banner_tween and _banner_tween.is_valid(): _banner_tween.kill()
	var tween := _banner_card.create_tween()
	_banner_tween = tween
	_banner.scale = Vector2.ONE
	_banner_card.modulate.a = 0.0
	# 浮字還在就等它收掉再出標題，兩者不會同時在畫面上。
	var waiting := _toast_remaining()
	if waiting > 0.0: tween.tween_interval(waiting)
	tween.tween_property(_banner_card, "modulate:a", 1.0, 0.2)
	# 台詞越長停越久，讀得完再收。
	tween.tween_interval(maxf(seconds, 1.4 + line.length() * 0.075))
	tween.tween_property(_banner_card, "modulate:a", 0.0, 0.3)


## 任務標題還在、對話框又長到會碰到它：對話先等，標題收掉再出來。
func notice_waits() -> bool:
	return notice_active and _banner_card != null and _banner_card.modulate.a > 0.0 and _prompt_panel.visible and _prompt_panel.get_global_rect().intersects(_banner_card.get_global_rect())


const TOAST_SECONDS := 2.08
var _banner_words: Array = []

func _toast_remaining() -> float:
	if _toast == null or _toast.modulate.a <= 0.0 or _toast_tween == null or not _toast_tween.is_valid() or not _toast_tween.is_running(): return 0.0
	return maxf(0.0, TOAST_SECONDS - _toast_tween.get_total_elapsed_time())


## R1: objective-complete pop.
func show_toast(text: String, color: Color = Color("9fe0b0")) -> void:
	if _toast == null: return
	# 標題還沒淡入就又跳浮字：浮字先走，標題重新排隊。
	var queued: bool = _banner_card != null and _banner_card.modulate.a <= 0.0 and _banner_tween != null and _banner_tween.is_valid() and _banner_tween.is_running()
	# 標題已經在畫面上就先收掉，換浮字。
	if _banner_card and _banner_card.modulate.a > 0.0:
		if _banner_tween and _banner_tween.is_valid(): _banner_tween.kill()
		_banner_card.modulate.a = 0.0
	toast_text = text
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2.ONE * 0.7
	_toast.modulate.a = 1.0
	if _toast_tween and _toast_tween.is_valid(): _toast_tween.kill()
	var tween := _toast.create_tween()
	_toast_tween = tween
	tween.tween_property(_toast, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.4)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	if queued: show_banner(_banner_words[0], _banner_words[1], _banner_words[2], _banner_words[3])


func set_combo(count: int) -> void:
	if _combo_label == null: return
	if count < 2:
		if _combo_label.modulate.a > 0.0: _combo_label.create_tween().tween_property(_combo_label, "modulate:a", 0.0, 0.3)
		return
	_combo_label.text = "連擊 ×%d" % count
	_combo_label.modulate.a = 1.0
	_combo_label.pivot_offset = Vector2(_combo_label.size.x, _combo_label.size.y * 0.5)
	_combo_label.scale = Vector2.ONE * 1.35
	_combo_label.create_tween().tween_property(_combo_label, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT)


func set_chain_progress(broken: int) -> void:
	if _chain:
		_chain.expanded = _in_chapter_two()
		_chain.set_broken(broken)


func get_chain_progress() -> int:
	return _chain.broken if _chain else 0


## 還有多遠：數字跟著方向箭頭走，小於零代表現在沒有要去的地方。
func set_target_distance(meters: float) -> void:
	if guide and (not is_finite(meters) or meters < 0.0): guide.stop()
	if device_profile in ["phone","tablet"]: _objective_label.text = objective_text()


## 箭頭的方向：view 是現在的鏡頭，toward 是照路走的下一個轉彎。
func aim_guide(view: Camera3D, from: Vector3, toward: Vector3, meters: float) -> void:
	if guide:
		guide.hushed = _banner_card != null and _banner_card.modulate.a > 0.05
		guide.aim(view,from,toward,meters)


## 箭頭不能壓到的東西。
var countdown: Control

func _guide_obstacles() -> Array:
	var rects: Array = []
	if _mission_panel and _mission_panel.is_visible_in_tree(): rects.append(_mission_panel.get_global_rect())
	if _prompt_panel and _prompt_panel.is_visible_in_tree() and _prompt_panel.modulate.a > 0.1: rects.append(_prompt_panel.get_global_rect())
	if is_instance_valid(touch) and touch.has_method("occupied"): rects.append_array(touch.occupied())
	# 第二章的倒數和數量也在上緣，箭頭要讓開，不然會被蓋住。
	if is_instance_valid(countdown) and countdown.is_visible_in_tree(): rects.append(countdown.get_global_rect())
	return rects


func side_cutout() -> float: return insets.x
func top_cutout() -> float: return insets.y


func set_controls_hint_visible(value: bool) -> void:
	# 手機和平板用觸控操作，不顯示鍵盤說明。
	value = value and device_profile not in ["phone","tablet"]
	if _controls_hint and _controls_hint.visible != value and not (get_viewport().get_visible_rect().size.x < 750 or get_viewport().get_visible_rect().size.y < 480):
		_controls_hint.visible = value


## Approximate HUD coverage of the play view (0..1) for evidence reports.
func hud_coverage() -> float:
	var screen := get_viewport().get_visible_rect()
	var area: float = 0.0
	for panel: Control in [_mission_panel, _prompt_panel]:
		if panel and panel.is_visible_in_tree(): area += panel.get_global_rect().intersection(screen).get_area()
	return area / maxf(1.0, screen.get_area())


func _resize_modal() -> void:
	modal_resize_count += 1
	if _modal_scroll == null: return
	var screen := get_viewport().get_visible_rect().size
	var phone_layout: bool = device_profile=="phone" or screen.x<600 or screen.y<480
	for side: String in ["left","right","top","bottom"]:
		_modal_outer.add_theme_constant_override("margin_"+side,8 if phone_layout else 24)
		_modal_margin.add_theme_constant_override("margin_"+side,12 if phone_layout else 20)
	if insets.x > 8.0 and screen.x > screen.y:
		for side: String in ["left","right"]: _modal_outer.add_theme_constant_override("margin_"+side,roundi(insets.x))
	var map_layout: bool = _mode=="map" and screen.y>=350
	_modal_scroll.custom_minimum_size.y = clampf(screen.y - (130.0 if map_layout else 150.0),80.0,650.0 if map_layout else 460.0)
	# 捲動區外面固定留一排返回鍵。
	var compact_play: bool = _mode in ["map","culture_activity"]
	_modal_scroll.custom_minimum_size.y = minf(_modal_scroll.custom_minimum_size.y,maxf(60,screen.y-(118 if compact_play and phone_layout else 176 if compact_play else 210)))
	if _mode in ["revisit_question","restart"]: _modal_scroll.custom_minimum_size.y = minf(310,maxf(80,screen.y-138))
	if _mode == "pause": _modal_scroll.custom_minimum_size.y = minf(286 if phone_layout else 340,maxf(80,screen.y-128))
	if _mode == "case": _modal_scroll.custom_minimum_size.y = minf(650,maxf(80,screen.y-116))
	if _mode == "case" and screen.y >= 600:
		_modal_scroll.custom_minimum_size.y = minf(650,maxf(80,screen.y-170))
	_modal_box.add_theme_constant_override("separation",6 if screen.y < 500 else 10)
	_modal_scroll.custom_minimum_size.x = clampf(screen.x - 132.0, 180.0, 660.0)
	_modal_panel.custom_minimum_size.x = clampf(screen.x - 64.0, 230.0, 700.0)
	if device_profile in ["tablet","desktop"] and _mode == "life_station":
		var width: float = clampf(screen.x-90.0,250.0,980.0 if device_profile=="tablet" else 1100.0)
		_modal_panel.custom_minimum_size.x = width
		_modal_scroll.custom_minimum_size.x = maxf(180,width-50)
	elif device_profile=="phone":
		_modal_panel.custom_minimum_size.x = clampf(screen.x-16-insets.x*2.0,180,680)
		_modal_scroll.custom_minimum_size.x = clampf(screen.x-64-insets.x*2.0,132,632)
	if device_profile == "tablet" and _mode == "case" and screen.x >= 700 and screen.y >= 600:
		var width := minf(screen.x * 0.88, 1180.0)
		_modal_panel.custom_minimum_size.x = width
		_modal_scroll.custom_minimum_size.x = width - 80.0
		_modal_scroll.custom_minimum_size.y = minf(screen.y - 180.0, 620.0)
	if _mode == "case":
		# Binding owns its margin; words and controls never overlap it.
		_modal_scroll.custom_minimum_size.x = maxf(120,_modal_panel.custom_minimum_size.x-104)
		var reason: Node = _modal_content.get_node_or_null("CaseGateReason")
		if reason and reason.visible:
			_modal_scroll.custom_minimum_size.y = maxf(60,_modal_scroll.custom_minimum_size.y-28)
	var compact: bool = screen.x < 750 or screen.y < 480
	var touch_layout: bool = device_profile in ["phone","tablet"]
	var portrait := screen.y > screen.x
	_chain.custom_minimum_size = Vector2(92,18) if compact else Vector2(132,24)
	_prompt_panel.visible = not (touch_layout and screen.y<480)
	_status_label.visible = not touch_layout
	_controls_hint.visible = not compact and not touch_layout
	_compact_landscape_touch = touch_layout and compact and not portrait
	# 任務文字直接壓在畫面上，後面只有一層淡淡的暗角。左邊讓開瀏海。
	var commands := 0.0
	if touch_layout and is_instance_valid(touch) and touch.panels.size() == 3: commands = touch.panels[2].size.x + 16.0
	var left := maxf(16.0,insets.x if not portrait else 0.0)
	_hud_margin.add_theme_constant_override("margin_left",roundi(left))
	_mission_panel.custom_minimum_size.x = clampf(screen.x*0.36,250.0,470.0)
	if touch_layout: _mission_panel.custom_minimum_size.x = clampf(screen.x-32.0,240.0,470.0) if portrait else clampf(screen.x*0.42,250.0,minf(440.0,screen.x-left-commands-110.0))
	_scrim.size = Vector2(left+_mission_panel.custom_minimum_size.x*1.35,190 if compact else 230)
	# 平板橫向靠右排，讓開左下的搖桿和跑步鍵。
	_prompt_panel.size_flags_horizontal = Control.SIZE_SHRINK_END if touch_layout and not portrait else Control.SIZE_SHRINK_CENTER
	_prompt_panel.custom_minimum_size.x = clampf(screen.x * 0.46, 280.0, 620.0) if not (touch_layout and portrait) else clampf(screen.x - 32.0, 240.0, 620.0)
	if touch_layout and device_profile == "phone" and not portrait: _prompt_panel.custom_minimum_size.x = clampf(screen.x-150.0-270.0-insets.x*2.0,200.0,420.0)
	var phone_pads: bool = device_profile == "phone"
	_hud_margin.add_theme_constant_override("margin_top", roundi((74.0 if phone_pads else 100.0)+insets.y) if touch_layout and portrait else 12)
	_hud_margin.add_theme_constant_override("margin_bottom", (236 if phone_pads else 300) if touch_layout and portrait else 34 if touch_layout else 16)
	_hud_margin.add_theme_constant_override("margin_right", roundi(insets.x)+(270 if phone_pads else 330) if touch_layout and not portrait else 16)
	_mission_label.add_theme_font_size_override("font_size", 14 if compact else 18)
	_objective_label.add_theme_font_size_override("font_size", 17 if compact else 20)
	_optional_label.add_theme_font_size_override("font_size", 14 if compact else 16)
	_fit_banner()


func _fit_banner() -> void:
	if not _banner_card: return
	var screen := get_viewport().get_visible_rect().size
	var touch := device_profile in ["phone","tablet"]
	var portrait := screen.y > screen.x
	var short := touch and not portrait and screen.y < 480
	var tall := 64.0 if short else 142.0
	var clearance := (312.0 if device_profile == "phone" else 382.0) if touch and portrait else 93.0 if short else 158.0 if touch else 100.0
	# 觸控橫向時從搖桿右邊開始排，台詞不會壓在搖桿下面。
	var stick := (150.0 if device_profile == "phone" else 230.0) if touch and not portrait else 0.0
	var width := minf(screen.x - (232.0 + stick if touch and not portrait else 32.0), 840.0)
	_banner_card.position = Vector2(16 + stick if touch and not portrait else (screen.x - width) * 0.5, screen.y - clearance - tall)
	_banner_card.grow_vertical = Control.GROW_DIRECTION_BEGIN # 台詞兩行時往上長，不往下蓋到按鈕。
	_banner_card.size = Vector2(width, tall)
	_banner_card.position.y = screen.y - clearance - _banner_card.size.y


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Art.plate("dark",Vector2(12,9),14.0))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


func _padded_column(parent: Control, padding: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, padding)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	return column


func _label(text: String, font_size: int = 18, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, callback: Callable, parent: Node = null) -> Button:
	var button := Button.new()
	button.text = text
	button.clip_text = true
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.tooltip_text = text
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func() -> void: ui_sound.emit("ui"))
	button.pressed.connect(callback)
	(parent if parent != null else _modal_box).add_child(button)
	return button


func _saved_game() -> bool:
	return has_save.is_valid() and bool(has_save.call())


func _on_title_start() -> void:
	# 有進度時，最大顆的按鈕是接著玩；要從頭來得按「重新開始」再確認一次。
	if _saved_game(): load_requested.emit()
	else: _start_from_title()


func _start_from_title() -> void:
	hide_menus()
	# Root shows the cold-open story when it listens; standalone HUDs start directly.
	if story_start_requested.get_connections().is_empty(): new_game_requested.emit()
	else: story_start_requested.emit()


## 換成整頁畫面。原本的小卡收起來，返回鍵和暫停規則都一樣。
# 記住換頁手指放的位置，從新頁第一幀計時。同一個地方連點才擋。
func guard_transition() -> void:
	if Time.get_ticks_msec() - _last_down > 2200 or not _down_at.is_finite(): return
	_avoid_at = _down_at
	_block_serial += 1
	_until = Time.get_ticks_msec()+5000
	var serial := _block_serial
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if serial == _block_serial: _until = Time.get_ticks_msec()+550

func _input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch and not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT): return
	var finger: int = event.index if event is InputEventScreenTouch else -1
	if not event.pressed:
		if finger == _ignored_finger:
			_ignored_finger = -999
			get_viewport().set_input_as_handled()
		return
	var pos: Vector2 = event.position
	if _mode in ["shop","crew","recovery"] and Time.get_ticks_msec() < _until and pos.distance_to(_avoid_at) < 33.0:
		_ignored_finger = finger
		get_viewport().set_input_as_handled()
		return
	_down_at = pos
	_last_down = Time.get_ticks_msec()

func _open_page(mode: String, control: Control) -> void:
	_open(mode,"","")
	_modal_outer.visible = false
	page = control
	control.setup(self)
	_overlay.add_child(control)
	_overlay.move_child(control,1)


func _close_page() -> void:
	if is_instance_valid(page):
		page.get_parent().remove_child(page)
		page.queue_free()
	page = null
	if _modal_outer: _modal_outer.visible = true


func _open(mode: String, heading: String, subtitle: String) -> void:
	if _overlay == null: return
	_close_page()
	_from_title = mode == "title" or (_from_title and mode in ["settings","restart","saves"])
	_mode = mode
	if mode in ["shop","crew","recovery"]: guard_transition()
	# 離開車店就取消還在準備的廣告，不會在別的畫面突然播放。
	if _ads and mode != "shop": _ads.cancel()
	# Auto scrollbars change the wrapping width. Near a page-height threshold,
	# Godot 4.7 can alternate between both widths in the same message-queue flush.
	# Reserve a constant gutter before adding any case text or artwork.
	_modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if mode == "case" else ScrollContainer.SCROLL_MODE_AUTO
	# Keep the stable gutter required by R4.1 while suppressing system chrome.
	_modal_scroll.get_v_scroll_bar().self_modulate = Color.TRANSPARENT if mode == "case" else Color.WHITE
	_return_footer.visible = mode != "pause" # 暫停頁最上面那顆就是回去，不放第二顆
	_return_footer.get_child(0).visible = true
	var gate: Node = _modal_content.get_node_or_null("CaseGateReason")
	if gate: gate.visible = false
	_return_footer.get_child(1).visible = not _from_title and mode != "pause"
	var whole := mode in ["title","book","shop","saves","case","crew"]
	_title_hid_hud = whole
	_hud.visible = not whole
	if _dim: _dim.color = Color.TRANSPARENT if mode in ["title","shop","book","saves","crew"] else Color("16181d") if mode == "case" else Color(0.03, 0.03, 0.045, 0.72)
	var binding: Node = _modal_panel.get_node_or_null("DossierBinding")
	if binding: binding.visible = mode == "case"
	_modal_panel.add_theme_stylebox_override("panel", Art.plate("dark",Vector2(12,9),16.0))
	_resize_modal()
	for child: Node in _modal_box.get_children():
		_modal_box.remove_child(child)
		child.queue_free()
	if not heading.is_empty(): _modal_box.add_child(_label(heading, 22 if get_viewport().get_visible_rect().size.y < 500 else 28, ACCENT))
	# Existing life/activity panels address the subtitle at child 1, even when empty.
	if not subtitle.is_empty() or mode not in ["pause","case"]: _modal_box.add_child(_label(subtitle, 16))
	_overlay.show()
	get_tree().paused = true
	menu_opened.emit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_modal_scroll.scroll_vertical = 0


func hide_menus() -> void:
	_close_page()
	_mode = ""
	_from_title = false
	if _menu_note: _menu_note.visible = false
	if _ads: _ads.cancel()
	_title_hid_hud = false
	if _hud: _hud.visible = true
	if _overlay != null: _overlay.hide()
	get_tree().paused = false


func _resume() -> void:
	hide_menus()
	resume_requested.emit()


func is_menu_open() -> bool:
	return _overlay != null and _overlay.visible


func get_menu_mode() -> String:
	return _mode


## R11: iOS apps must not offer their own quit, and a Web tab cannot be closed
## by the game; only desktop builds keep the quit buttons.
static func quit_allowed(features: Array = []) -> bool:
	var active: Array = features.duplicate()
	if active.is_empty():
		for feature: String in ["ios","android","mobile","web"]:
			if OS.has_feature(feature): active.append(feature)
	for feature: Variant in active:
		if str(feature) in ["ios","android","mobile","web"]: return false
	return true

func show_title() -> void:
	var title: Control = TitleScript.new()
	title.saved = _saved_game()
	if save_card.is_valid(): title.card = save_card.call()
	_open_page("title",title)
	title.rebuild()
	_title_start_button = title.start_button


## 暫停：八個以內，最亮的是回到街上。每件事只在這裡有一個入口。
func show_pause(_page: int = 0) -> void:
	if investigation_panel: investigation_panel.dismiss()
	_open("pause", "暫停", "")
	var back_to_street := _button("繼續",_resume)
	Art.skin_button(back_to_street,true)
	back_to_street.custom_minimum_size.y = 56
	back_to_street.add_theme_font_size_override("font_size",21)
	var grid := GridContainer.new()
	grid.columns = 3 if get_viewport().get_visible_rect().size.x >= 620 else 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	_modal_box.add_child(grid)
	_button("委託簿",show_book,grid)
	_button("地圖",show_district_map,grid)
	_button("美晴車店",func() -> void: supplies_requested.emit(),grid)
	_button("這一段重來",func() -> void: hide_menus(); retry_requested.emit(),grid)
	_button("存檔與換手機",show_saves,grid)
	_button("設定",show_settings,grid)
	if crew_host: _button("車店據點",show_crew,grid).name = "CrewDesk"
	if quit_allowed(): _button("離開遊戲",func() -> void: quit_requested.emit(),grid)
	back_to_street.grab_focus()


## 街坊委託簿：所有支線只有這一個入口。
func show_book(group: String = "", key: String = "") -> void:
	if commissions == null: return
	var book: Control = BookScript.new()
	book.catalog = commissions
	_open_page("book",book)
	book.open(group,key)


func show_crew(location: String = "shop") -> void:
	if not is_instance_valid(crew_host): return
	var desk := preload("res://scripts/ui/crew_page.gd").new()
	desk.game = crew_host
	desk.location = location
	_open_page("crew",desk)


func show_recovery(tuned: bool, adjust: Callable) -> void:
	_open("recovery","先喘口氣","體力已恢復。等對方揮拳再架開，趁他失去平衡抓摔。")
	var retry := _button("再試一次",_resume)
	Art.skin_button(retry,true)
	if not tuned and crew_host.player.maximum_stamina < 120.0:
		_button("免費調整背帶，增加體力",adjust).name = "Refit"
	_button("去車店整備",func() -> void: supplies_requested.emit())
	retry.grab_focus()


func show_shop(near: bool = false, hurt: bool = false) -> void:
	if purse == null: return
	var shop: Control = ShopScript.new()
	shop.purse = purse
	shop.wardrobe = wardrobe
	shop.systems = _systems
	shop.ads = _ads
	shop.near = near
	shop.hurt = hurt
	shop.heal = heal
	_open_page("shop",shop)
	shop.open()


func show_saves(mode: String = "home") -> void:
	var saves: Control = SaveScriptPage.new()
	saves.export_code = export_code
	saves.accept = accept_code
	saves.current = save_card
	saves.playing = not _from_title
	_open_page("saves",saves)
	saves.open(mode)


## 只有一份存檔，重新開始會蓋掉它，所以一定先問。
func show_restart() -> void:
	_open("restart","重新開始？","會從第一章開頭重新玩，現在這份進度會被新的蓋掉。買過的外觀、三種解法的最佳評價和回訪後記會留著。")
	_button("從第一章重新玩",func() -> void:
		if _from_title: _start_from_title()
		else:
			hide_menus()
			new_game_requested.emit())
	_button("先不要",_menu_back)


func _menu_back() -> void:
	if is_instance_valid(page) and page.back(): return
	if _mode == "case" and fraud_panel and fraud_panel.case.stage == 2 and fraud_panel.case.selected_claim >= 0:
		fraud_panel.case.clear_claim()
		show_fraud_case()
	elif _from_title: show_title()
	elif _mode == "pause": _resume()
	elif _mode in ["case","revisit_question"]: show_book("case" if _mode == "case" else "ask")
	else: show_pause()


func bind_revisits(manager: Node, start_callback: Callable) -> void:
	_revisits = manager
	_start_revisit = start_callback
	_revisits.updated.connect(_refresh_mission)

func show_revisits(_page: int = -1) -> void:
	show_book("ask","revisit:%d" % (_revisits.active if _revisits and _revisits.active >= 0 else maxi(0,_page)))


func show_revisit_question() -> void:
	if not _revisits or not _revisits.awaiting_answer: return
	var route: Dictionary = _revisits.ROUTES[_revisits.active]
	_open("revisit_question",route["question"],route["clue"])
	for index: int in 2:
		_button(route["choices"][index],_answer_revisit.bind(index))

func _answer_revisit(choice: int) -> void:
	if _revisits.answer(choice):
		show_toast("核對完成｜回集合點交回紀錄")
		_resume()
	else:
		show_toast("再讀一次線索，可以重選")


## 前站總開關：這一環怎麼動手，三選一。平常沒有要選的，就打開委託簿。
func show_phone() -> void:
	if not is_instance_valid(_manager) or int(_manager.mission_index) != 4 or bool(_manager.chapter_complete):
		show_book()
		return
	_open("phone","怎麼動手？",str(_manager.get_current_mission().get("dialogue","")))
	var captions := {"smash":"砸設備｜少一隊巡邏，貨車會提早開走", "evidence":"留證｜收兩份紀錄再斷電，能認出目標貨車", "rescue":"救人｜多救兩人再斷電，能走西側小門"}
	for choice: String in ["smash", "evidence", "rescue"]:
		var option := _button(captions[choice], _select_branch.bind(choice))
		option.custom_minimum_size.y = 56
		if _manager.branch == choice: Art.skin_button(option,true)
	_modal_box.add_child(_label("動手前還能改。開始後，想換得重來這一段。",14,MUTED))
	_focus_first_button()


func show_optional_phone(category: String = "", _page: int = 0) -> void:
	show_book("play" if category == "activity" else "ask" if category == "side" else "")


func show_systems(near_shop: bool = false) -> void:
	show_shop(near_shop)


var route_points := PackedVector2Array()
var map_facing := 0.0

func show_district_map() -> void:
	_open("map","地圖","")
	var short: bool = get_viewport().get_visible_rect().size.y < 480
	var holder: BoxContainer = HBoxContainer.new() if short else VBoxContainer.new()
	holder.add_theme_constant_override("separation",12)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_box.get_child(1).visible = false
	if short: _modal_box.get_child(0).visible = false
	_modal_box.add_child(holder)
	_large_map = MapScript.new()
	_large_map.world_radius = _world_radius
	_large_map.navigation_roads = _navigation_roads.duplicate(true)
	var room := get_viewport().get_visible_rect().size
	var side := clampf(room.y-132.0,200.0,300.0) if short else minf(room.x-70.0,clampf(room.y-330.0,220.0,560.0))
	_large_map.custom_minimum_size = Vector2(side,side)
	_large_map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(_large_map)
	_large_map.setup(_world_regions,_world_blocks,_world_points)
	_large_map.player_position = _map_player
	_large_map.target_position = _map_target
	_large_map.has_target = _has_map_target
	_large_map.route = route_points
	_large_map.facing = map_facing
	_large_map.has_waypoint = _street.has_waypoint if _street else false
	_large_map.waypoint_position = _street.waypoint if _street else Vector2.ZERO
	_large_map.waypoint_selected.connect(func(value: Vector2) -> void:
		waypoint_selected.emit(value)
		_large_map.waypoint_position = _street.waypoint
		_large_map.has_waypoint = _street.has_waypoint
		_large_map.queue_redraw()
	)
	var beside := VBoxContainer.new()
	beside.add_theme_constant_override("separation",8)
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(beside)
	if short: beside.add_child(_label("地圖",20,ACCENT))
	beside.add_child(_label("紅圖釘是現在要去的地方，青圖釘是你自己標的。點一下地圖就能標。",15,INK))
	_button("去美晴車店",func() -> void: waypoint_selected.emit(Vector2(-58,57)); show_district_map(),beside)
	_button("拿掉我標的",func() -> void:
		var marked: bool = _street != null and _street.has_waypoint
		waypoint_cleared.emit()
		show_district_map()
		_show_menu_note("拿掉了，箭頭改指任務" if marked else "你還沒有標地點。點一下地圖就能標"),beside)


func _switch_language() -> void:
	get_node("/root/GameLanguage").next_language()
	show_settings()


func show_settings() -> void:
	if not _street: return
	_open("settings","設定","")
	_modal_box.get_child(1).visible = false
	var language := get_node("/root/GameLanguage")
	var pick := _button(language.caption(),_switch_language)
	pick.name = "LanguageChoice"
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_choice("聲音",[["on","開"],["off","關"]],"off" if _street.muted else "on",func(value: String) -> void: setting_changed.emit("muted","on" if value=="off" else "off"))
	_choice("畫質",[["performance","省電"],["balanced","一般"],["quality","精細"]],_street.quality,func(value: String) -> void: setting_changed.emit("quality",value))
	_choice("難度",[["standard","一般"],["relaxed","輕鬆"]],_street.difficulty,func(value: String) -> void: setting_changed.emit("difficulty",value))
	_modal_box.add_child(_label("輕鬆：比較不痛，保全也追得慢。拿到的一樣多。",14,MUTED))
	_choice("轉視角",[["0.7","慢"],["1.0","一般"],["1.4","快"]],"0.7" if _street.sensitivity < 0.85 else "1.4" if _street.sensitivity > 1.2 else "1.0",func(value: String) -> void: setting_changed.emit("sensitivity",value))
	_choice("天色",[["flow","照時間走"],["10.0","白天"],["17.5","傍晚"],["21.0","晚上"]],"flow" if _street.cycle_enabled else str({10.0:"10.0",17.5:"17.5",21.0:"21.0"}.get(_street.hour,"")),func(value: String) -> void:
		setting_changed.emit("cycle","on" if value=="flow" else "off")
		if value != "flow": setting_changed.emit("hour",value))
	_choice("天氣",[["auto","看老天"],["dry","不下雨"],["rain","下雨"]],str(_street.weather),func(value: String) -> void: setting_changed.emit("weather",value))
	if OS.has_feature("web"): _choice("操作",[["auto","自動"],["phone","手機"],["tablet","平板"],["desktop","電腦"]],device_profile,func(value: String) -> void: device_selected.emit(value))
	if _ads and _ads.available:
		_modal_box.add_child(_label("看廣告、調整廣告隱私選項或開啟隱私權政策時需要網路。廣告由 Google AdMob 提供，遊戲不使用廣告 ID。",14,MUTED))
		var privacy_row := HBoxContainer.new()
		privacy_row.add_theme_constant_override("separation",8)
		_modal_box.add_child(privacy_row)
		_button("廣告隱私選項",_ads.open_privacy,privacy_row)
		_button("隱私權政策",_open_policy,privacy_row)
	_focus_first_button()


func _open_policy() -> void:
	if DisplayServer.get_name() == "headless" or "--self-test" in OS.get_cmdline_user_args() or "--test" in OS.get_cmdline_user_args():
		print(_ads.POLICY_URL)
		return
	OS.shell_open(_ads.POLICY_URL)


## 設定的一列：左邊是什麼，右邊直接選。亮的是現在用的。
func _choice(title: String, options: Array, now: String, change: Callable) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",6)
	_modal_box.add_child(line)
	var name_label := _label(title,17)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.custom_minimum_size.x = 64
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(name_label)
	for option: Array in options:
		var pick := _button(str(option[1]),func() -> void: change.call(str(option[0])); show_settings(),line)
		pick.name = "Set_%s_%s" % [title,str(option[0]).replace(".","_")]
		if str(option[0]) == now: Art.skin_button(pick,true)


func _select_branch(choice: String) -> void:
	branch_selected.emit(choice)
	# Root applies the choice synchronously. Accepted choices return to the street.
	if is_instance_valid(_manager) and str(_manager.branch) == choice:
		if is_menu_open():
			_resume()
	else:
		show_phone()


func show_chapter_complete(chosen_branch: String, run: Dictionary = {}) -> void:
	var names := {"smash":"破壞", "evidence":"蒐證", "rescue":"救援"}
	var outcomes := {"smash":"前站的主機跟電話全停了。美晴在店裡等你，第一句話是：扳手記得掛回工具架。", "evidence":"兩份紀錄都留下來了，前站也停了。予安接過文件，說還有好幾個名字要一個一個查清楚。", "rescue":"多帶出來的兩個人也到安全點了，前站停了。周成看到大家都上車，才把一直握著的手鬆開。"}
	_open("complete", "第一章完成", "本次選法：" + str(names.get(chosen_branch, "未選擇")))
	if run.has("grade"):
		# R1 replay hook: a visible grade, the best per branch and a next target.
		var grade_colors := {"S":Color("ffd36b"), "A":Color("9fe0b0"), "B":Color("9cc8ff"), "C":Color("c9c9c9")}
		var grade_row := HBoxContainer.new()
		grade_row.add_theme_constant_override("separation", 16)
		_modal_box.add_child(grade_row)
		var grade_label := _label(str(run["grade"]), 64, grade_colors.get(str(run["grade"]), INK))
		grade_label.name = "RunGrade"
		grade_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		grade_row.add_child(grade_label)
		var detail := _label("本局評價｜%d 分　用時 %s%s" % [int(run.get("score", 0)), str(run.get("time_text", "")), "
新紀錄！" if bool(run.get("new_best", false)) else ""], 18, INK)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grade_row.add_child(detail)
		_modal_box.add_child(_label(str(run.get("progress", "")), 17, ACCENT))
	_modal_box.add_child(_label(str(outcomes.get(chosen_branch, "你已回到美晴車店。")), 19))
	_modal_box.add_child(_label(_score_text(), 20, ACCENT))
	_modal_box.add_child(_label("第一章的五環主線到這裡告一段落。你怎麼選、留下什麼證據、帶出哪些人，第二章都算數。", 16, MUTED))
	if _in_chapter_two():
		# 放在標題下面，手機橫向不用捲動就按得到。
		var enter := _button("進入第二章", func() -> void: _enter_chapter.call())
		Art.skin_button(enter, true)
		_modal_box.move_child(enter, 2)
	_button("儲存這次成果", func() -> void: save_requested.emit())
	_button("重新開始，試另一種解法", show_restart)
	_button("返回街區看看", _resume)
	if quit_allowed(): _button("離開遊戲", func() -> void: quit_requested.emit())
	_focus_first_button()


func show_message(message: String) -> void:
	_cached_notice = message
	_notice_until = Time.get_ticks_msec()+1500
	_notice_label.modulate.a = 1
	var expiration := _notice_until
	get_tree().create_timer(1.5,true).timeout.connect(func() -> void:
		if _notice_until == expiration:
			_notice_until = 0
			_notice_label.text = ""
	)
	if _notice_label != null:
		_notice_label.text = message
	if is_menu_open(): _show_menu_note(message)


## 選單上方的一行回應。以前每按一次就在選單最底下多加一行字，手機上根本看不到。
func _show_menu_note(message: String) -> void:
	var screen := get_viewport().get_visible_rect().size
	var font := _menu_note_label.get_theme_font("font")
	var fit := func(value: String) -> float: return font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	_menu_note_label.text = Wrap.break_lines(tr(message),minf(screen.x-60.0,480.0),fit)
	_menu_note.reset_size()
	_menu_note.position = Vector2((screen.x-_menu_note.size.x)*0.5,12.0)
	_menu_note.modulate.a = 1.0
	_menu_note.visible = true
	if _menu_note_tween and _menu_note_tween.is_valid(): _menu_note_tween.kill()
	_menu_note_tween = _menu_note.create_tween()
	_menu_note_tween.tween_interval(2.0+message.length()*0.06)
	_menu_note_tween.tween_property(_menu_note,"modulate:a",0.0,0.3)
	_menu_note_tween.tween_callback(func() -> void: _menu_note.visible = false)


func _focus_first_button() -> void:
	if _mode == "case":
		var next: Button = _return_footer.get_node_or_null("NextEvidence")
		if next and next.is_visible_in_tree():
			next.grab_focus()
			return
	for child: Node in _modal_box.get_children():
		# 看廣告一定要玩家自己選，不預先停在那顆按鈕上。
		if child is Button and child.name != &"SupplyAd":
			child.grab_focus()
			return
	# Short landscape choices are a row; inspection thumbnails must not steal
	# the primary decision focus when entering or returning to the case.
	for child: Node in _modal_box.find_children("*","Button",true,false):
		if not child.has_meta("evidence_photo"):
			(child as Button).grab_focus()
			return


func _score_text() -> String:
	if not is_instance_valid(_manager):
		return ""
	var state: Dictionary = _manager.scores
	if _in_chapter_two(): state = {"evidence_score":chapter.evidence,"community_trust":chapter.trust,"rescued_count":chapter.rescued}
	return "證據 %d／100　街坊信任 %d／100　救出 %d 人　補給金 %d" % [int(state.get("evidence_score", 0)), int(state.get("community_trust", 50)), int(state.get("rescued_count", 0)), purse.balance() if purse else 0]


func _refresh_mission() -> void:
	if _mission_label == null or not is_instance_valid(_manager):
		return
	_mission_label.text = _player_mission_title()
	_objective_label.text = objective_text()
	if _revisits and _revisits.active >= 0:
		_mission_label.text = _revisits.ROUTES[_revisits.active]["title"]
		_objective_label.text = _revisits.active_text()
	_notice_label.text = _cached_notice if Time.get_ticks_msec() < _notice_until else ""


func _player_mission_title() -> String:
	if _in_chapter_two(): return chapter.title()
	if _manager.chapter_complete: return "第一章完成"
	return "第 %d 環｜%s" % [int(_manager.mission_index)+1,str(_manager.get_current_mission().get("title","準備開始"))]


func update_status(hp: float, weapon: String, heat: int, vehicle: String, prompt: String, street_cue: bool = false) -> void:
	if _status_label == null:
		return
	var weapon_names := {"wrench":"扳手", "bat":"球棒", "pulse":"電擊器", "none":"空手", "":"空手"}
	var vehicle_names := {"bicycle":"自行車", "car":"小客車", "":"步行"}
	_health_bar.set_ratio(clampf(hp, 0.0, 100.0)/100.0)
	_status_label.text = "安全值 %d／100　工具：%s　警戒 %d／5　%s" % [clampi(int(hp), 0, 100), str(weapon_names.get(weapon, weapon)), clampi(heat, 0, 5), str(vehicle_names.get(vehicle, vehicle))]
	var shown: String = prompt if not prompt.is_empty() else "靠近亮起來的人和東西，點右下的黃鍵。" if device_profile in ["phone","tablet"] else "靠近亮起來的人和東西，按 E。"
	if investigations and investigations.street_at_source and not investigations.street_result().is_empty():
		shown = ("點互動｜" if device_profile in ["phone","tablet"] else "E｜")+investigations.street_result().place+"｜互動"
	Wrap.write(_prompt_label, shown)
	if device_profile in ["phone","tablet"]: _prompt_panel.visible = not prompt.is_empty() and (notice_active or street_cue or get_viewport().get_visible_rect().size.y >= 480) and not (investigations and investigations.street_at_source and investigations.entry().complete)
	_prompt_panel.modulate.a = 0.0 if notice_waits() else 1.0


func set_map_markers(player_xz: Vector2, target_xz: Vector2) -> void:
	_map_player = player_xz
	_map_target = target_xz
	_has_map_target = target_xz.is_finite()


