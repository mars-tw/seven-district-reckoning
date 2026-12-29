class_name TitleScreen
extends FullPage
## 首頁：一張街景、一個標題、一顆最亮的「繼續」。能按的只有四個。

var saved := false
var card: Dictionary = {}
var start_button: Button


func rebuild() -> void:
	clear()
	backdrop(Art.texture("title-street"))
	var area := safe()
	var tall := portrait()
	var width := minf(area.size.x, 560.0) if tall else clampf(area.size.x * 0.44, 300.0, 520.0)
	# 街景右邊是巷子，字排在那一側，不擋車店。
	var left := area.get_center().x - width * 0.5 if tall else area.end.x - width
	var shade := TextureRect.new()
	shade.texture = Art.ui("title_shade_v" if tall else "title_shade")
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var logo := picture(Art.ui("logo"), 0)
	add_child(logo)
	var logo_height := width * 0.36
	var stack := points(60) + points(48) + points(16) + (points(46) if saved else points(30)) + 26.0
	var top := area.position.y + (area.size.y * 0.10 if tall else maxf(4.0, (area.size.y - logo_height - stack) * 0.42))
	logo.position = Vector2(left, top)
	logo.size = Vector2(width, logo_height)
	if not TranslationServer.get_locale().begins_with("zh_TW"):
		var title := text("七期：斷鏈行動",15,Art.PAPER,false)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_outline(title)
		add_child(title)
		var band := points(23)
		logo.size.y = maxf(1.0,logo_height-band)
		title.position = Vector2(left,top+logo.size.y)
		title.size = Vector2(width,band)
	var box := column(roundi(8 * scale_up()))
	add_child(box)
	box.position = Vector2(left, area.end.y - stack - area.size.y * 0.06 if tall else top + logo_height + 6.0)
	box.custom_minimum_size.x = width
	box.size = Vector2(width, stack)
	if saved and not card.is_empty():
		var where := text(str(card.get("where", "")), 17, Art.PAPER)
		_outline(where)
		box.add_child(where)
		var played := text(str(card.get("note", "")), 14, Color("e2d3b4"))
		_outline(played)
		box.add_child(played)
	else:
		var line := text("三十八萬，一個晚上就沒了。去把它查清楚。", 17, Art.PAPER)
		_outline(line)
		box.add_child(line)
	start_button = button("繼續" if saved else "開始", hud._on_title_start, true)
	start_button.name = "TitleStart"
	start_button.custom_minimum_size.y = points(60)
	start_button.add_theme_font_size_override("font_size", points(24))
	box.add_child(start_button)
	var small_row := row(8)
	box.add_child(small_row)
	for item: Array in ([["重新開始", hud.show_restart], ["換手機", hud.show_saves], ["設定", hud.show_settings]] if saved else [["換手機", hud.show_saves], ["設定", hud.show_settings]]):
		var small_button := button(str(item[0]), item[1])
		small_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		small_button.add_theme_font_size_override("font_size", points(16))
		small_row.add_child(small_button)
	if hud.quit_allowed():
		var leave := button("離開", func() -> void: hud.quit_requested.emit())
		leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		leave.add_theme_font_size_override("font_size", points(16))
		small_row.add_child(leave)
	var foot := text("人物、公司、地點都是虛構的。真的遇到投資詐騙，請打 165。", 12, Color("d8cbb0"), false)
	_outline(foot)
	add_child(foot)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.size.x = area.size.x - 4.0
	foot.position = Vector2(area.position.x + 2.0, area.end.y - maxf(points(18),foot.get_minimum_size().y))
	hud._title_start_button = start_button # 轉向會重排整頁，舊的那顆已經不在了
	start_button.grab_focus()


func _outline(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.9))
	label.add_theme_constant_override("outline_size", 5)


func back() -> bool:
	return true
