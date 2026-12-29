extends CanvasLayer
## 第二章的對話、名單比對、座位表與結尾。每一頁都有返回鈕；版面依橫向、直向與平板重排。

signal closed(page: String)

const Art = preload("res://scripts/ui/art_theme.gd")
const Desk = preload("res://scripts/ui/case_desk.gd")
const Wrap = preload("res://scripts/ui/cjk_wrap.gd")
const PORTRAITS := "res://assets/art/ch2/portrait-%s.webp"

var state: RefCounted
var hud: CanvasLayer
var page := ""
var surface: Control
var lines: Array = []
var line := 0
var record := 0
var ending_page := 0
var notice := ""
var primary: Button
var _after: Callable
var _built_for := Vector2.ZERO


func setup(owner_hud: CanvasLayer, chapter: RefCounted) -> void:
	hud = owner_hud
	state = chapter
	layer = 46
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "ChapterTwoPanel"
	get_viewport().size_changed.connect(_resized)


func is_open() -> bool:
	return not page.is_empty()


func _resized() -> void:
	if is_open() and get_viewport().get_visible_rect().size != _built_for: _show.call_deferred()


func _open(next: String, after: Callable = Callable()) -> void:
	page = next
	_after = after
	notice = ""
	hud.menu_opened.emit()
	hud._hud.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show()


func dismiss() -> void:
	if not is_open(): return
	page = ""
	if is_instance_valid(surface):
		remove_child(surface)
		surface.queue_free()
	surface = null
	primary = null
	hud._hud.visible = true


func _close() -> void:
	var finished := page
	var after := _after
	dismiss()
	_after = Callable()
	hud._resume()
	closed.emit(finished)
	if after.is_valid(): after.call()


## ESC、返回鍵：對話直接看完，其他頁收起來，進度都留著。
func cancel() -> void:
	if page == "ending" and ending_page < 2: _next_ending()
	else: _close()


func _input(event: InputEvent) -> void:
	if not is_open(): return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		cancel()
	elif page in ["talk", "card"] and event.is_action_pressed("interact") and is_instance_valid(primary):
		get_viewport().set_input_as_handled()
		primary.pressed.emit()


# ---- 共用元件 ----
func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _wide() -> bool:
	return _size().x >= _size().y


func _short() -> bool:
	return _size().y < 480


func _scale() -> float:
	return 1.0 if minf(_size().x, _size().y) < 600 else 1.25


func _font(value: int) -> int:
	return roundi(value * _scale())


func _label(value: String, size: int, color: Color = Art.PAPER) -> Label:
	var label := Label.new()
	label.text = value
	if value.length() > 12: Wrap.attach(label)
	label.add_theme_font_size_override("font_size", _font(size))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _button(value: String, callback: Callable, main: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.clip_text = true
	button.custom_minimum_size = Vector2(88, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", _font(16))
	Art.skin_button(button, main)
	button.pressed.connect(callback)
	if main: primary = button
	return button


func _panel(paper: bool = false) -> PanelContainer:
	var panel := PanelContainer.new()
	var style: StyleBox = Art.paper()
	if not paper:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.086, 0.094, 0.114, 0.95)
		flat.border_color = Art.KRAFT
		flat.set_border_width_all(1)
		flat.border_width_left = 4
		flat.set_corner_radius_all(3)
		flat.content_margin_left = 14
		flat.content_margin_right = 14
		flat.content_margin_top = 10
		flat.content_margin_bottom = 10
		style = flat
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _row(gap: int = 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


func _column(gap: int = 6) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return box


func _picture(path: String) -> TextureRect:
	var view := TextureRect.new()
	view.texture = load(path) as Texture2D
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


func _portrait(who: String) -> Texture2D:
	if who == "hero": return Art.texture("ayuan-portrait")
	if who == "mei": return Art.texture("meiqing-portrait")
	return load(PORTRAITS % who) as Texture2D


## 安全範圍：瀏海與圓角各留邊。
func _frame(maximum: Vector2) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var screen := _size()
	var inset := Vector4(10, 8, 10, 8)
	var touch: Node = hud.get_parent().get("touch_controls") if hud.get_parent() else null
	if touch and touch.get("safe_insets") is Vector4:
		var safe: Vector4 = touch.get("safe_insets")
		inset = Vector4(maxf(inset.x, safe.x), maxf(inset.y, safe.y), maxf(inset.z, safe.z), maxf(inset.w, safe.w))
	var side := maxf(0.0, (screen.x - maximum.x) * 0.5)
	var tall := maxf(0.0, (screen.y - maximum.y) * 0.5)
	margin.add_theme_constant_override("margin_left", roundi(maxf(inset.x, side)))
	margin.add_theme_constant_override("margin_right", roundi(maxf(inset.z, side)))
	margin.add_theme_constant_override("margin_top", roundi(maxf(inset.y, tall)))
	margin.add_theme_constant_override("margin_bottom", roundi(maxf(inset.w, tall)))
	surface.add_child(margin)
	return margin


func _show() -> void:
	if not is_open(): return
	if is_instance_valid(surface):
		remove_child(surface)
		surface.queue_free()
	_built_for = _size()
	primary = null
	surface = Control.new()
	surface.name = "Surface"
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.mouse_filter = Control.MOUSE_FILTER_STOP
	surface.theme = hud._root.theme
	add_child(surface)
	if page in ["board", "plan", "ending"]:
		Desk.lay_out(surface)
	else:
		var dim := ColorRect.new()
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.05, 0.06, 0.08, 0.34 if page == "talk" else 0.93)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		surface.add_child(dim)
	match page:
		"talk": _talk_page()
		"card": _card_page()
		"board": _board_page()
		"plan": _plan_page()
		"ending": _ending_page()
	_focus_primary.call_deferred()


func _focus_primary() -> void:
	if is_instance_valid(primary) and primary.is_inside_tree(): primary.grab_focus()


# ---- 對話 ----
func talk(ids: Array, after: Callable = Callable()) -> void:
	lines = []
	for id: String in ids: lines.append_array(state.definition()["talk"].get(id, []))
	line = 0
	if lines.is_empty():
		if after.is_valid(): after.call()
		return
	_open("talk", after)


func say(rows: Array, after: Callable = Callable()) -> void:
	lines = rows
	line = 0
	_open("talk", after)


func _talk_page() -> void:
	var entry: Array = lines[line]
	var who: Dictionary = state.definition()["speakers"][entry[0]]
	var screen := _size()
	var wide := _wide()
	var tall := minf(screen.y * (0.80 if wide else 0.44), 560.0)
	var view := _picture("res://assets/art/ch2/portrait-yuan.webp")
	view.texture = _portrait(who["portrait"])
	view.name = "SpeakerPortrait"
	var ratio := float(view.texture.get_width()) / view.texture.get_height()
	var panel_height := 166.0 if _short() else 206.0 if _scale() <= 1.0 else 178.0 * _scale()
	view.size = Vector2(tall * ratio, tall)
	view.position = Vector2(screen.x * (0.05 if wide else 0.02), screen.y - tall - (0.0 if wide else panel_height - 6.0))
	surface.add_child(view)
	var panel := _panel()
	panel.name = "TalkPanel"
	var left := view.position.x + view.size.x * 0.92 if wide else 10.0
	panel.position = Vector2(left, screen.y - panel_height - 12.0)
	panel.size = Vector2(minf(screen.x - left - 14.0, 900.0), panel_height)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN # 台詞比較長時往上長，下面的按鈕才不會被擠出畫面。
	surface.add_child(panel)
	var column := _column(4)
	panel.add_child(column)
	var heading := _row(10)
	column.add_child(heading)
	var name_label := _label(who["name"], 20, Art.AMBER)
	name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	heading.add_child(name_label)
	var role := _label(who["role"], 13, Color("c6bdad"))
	role.size_flags_vertical = Control.SIZE_SHRINK_END
	heading.add_child(role)
	var count := _label("%d／%d" % [line + 1, lines.size()], 13, Color("c6bdad"))
	count.size_flags_horizontal = Control.SIZE_SHRINK_END
	heading.add_child(count)
	var words := _label(entry[1], 18)
	words.name = "TalkWords"
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(words)
	var actions := _row()
	column.add_child(actions)
	if lines.size() > 1 and line < lines.size() - 1: actions.add_child(_button("略過", _close))
	actions.add_child(_button("繼續" if line < lines.size() - 1 else "好", _next_line, true))


func _next_line() -> void:
	line += 1
	if line >= lines.size(): _close()
	else: _show()


# ---- 章節卡 ----
func card(after: Callable = Callable()) -> void:
	_open("card", after)


func _card_page() -> void:
	var art := _picture("res://assets/art/ch2/scene-chapter.webp")
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	surface.add_child(art)
	var margin := _frame(Vector2(1100, 2000))
	var column := _column(8)
	column.alignment = BoxContainer.ALIGNMENT_END
	margin.add_child(column)
	var panel := _panel()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if _wide() else Control.SIZE_FILL
	panel.custom_minimum_size.x = minf(_size().x - 24.0, 520.0)
	column.add_child(panel)
	var inner := _column(6)
	panel.add_child(inner)
	inner.add_child(_label("第二章", 15, Art.AMBER))
	inner.add_child(_label(state.definition()["title"], 30))
	inner.add_child(_label("前站是停了，可是名單上的人還在別的地方。隔天傍晚，許予安抱著三份紀錄來到美晴車店。", 16))
	inner.add_child(_label(state.influence(0), 14, Color("ffd9a0")))
	inner.add_child(_button("去車店", _close, true))


# ---- 名單比對 ----
## 桌上留一張完整的案卷，矮螢幕要把高度留給比對鈕。
func _folio(maximum: Vector2, gap: int) -> VBoxContainer:
	if _wide() and _size().x >= 760 and _short():
		maximum.x = minf(maximum.x, _size().x * 0.88)
	var frame := _frame(maximum)
	var sheet := PanelContainer.new()
	var paper := Art.paper()
	paper.set_content_margin_all(0 if _short() else 10 if _size().x >= 700 else 5)
	sheet.add_theme_stylebox_override("panel", paper)
	frame.add_child(sheet)
	Desk.bind_sheet(sheet)
	var column := _column(gap)
	sheet.add_child(column)
	return column


func open_board(after: Callable = Callable()) -> void:
	record = 0
	_open("board", after)


func _board_page() -> void:
	var data: Dictionary = state.definition()["board"]
	var column := _folio(Vector2(1180, 760), 6)
	var heading := _row(12)
	column.add_child(heading)
	var title := _label("同一張名單", 20)
	Desk.title(title)
	heading.add_child(title)
	var kept := _label("原件 %d／3" % state.originals(), 14, Desk.INK)
	kept.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kept.add_theme_stylebox_override("normal",Desk.tape(true))
	kept.size_flags_horizontal = Control.SIZE_SHRINK_END
	heading.add_child(kept)
	var body: BoxContainer = _row(10) if _wide() else _column(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	# 紀錄：一次看一份，點分頁切換。
	var paper := _panel(true)
	var record_stock := Art.paper()
	record_stock.modulate_color = Color(1.06,1.06,1.08)
	paper.add_theme_stylebox_override("panel",record_stock)
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	paper.size_flags_stretch_ratio = 0.92
	body.add_child(paper)
	var tight := _size().y < 372.0 # 特別矮的橫向畫面
	var sheet := _column(2 if tight else 5)
	paper.add_child(sheet)
	var ids: Array[String] = state.records()
	# 夠高的畫面三份攤開一起看；手機一次看一份，點分頁切換。
	var spread := _wide() and _size().y >= 700
	var tabs := _row(6)
	if not spread: sheet.add_child(tabs)
	else: tabs.free()
	for index: int in 0 if spread else 3:
		var tab := _button("紀錄 %s" % ["甲", "乙", "丙"][index], func() -> void: record = index; _show())
		tab.custom_minimum_size = Vector2(60, 44)
		tab.name = "Record_%d" % index
		if index == record: Art.skin_button(tab, true)
		tabs.add_child(tab)
	for index: int in 3:
		if not spread and index != record: continue
		var row: Dictionary = data["records"][ids[index]]
		sheet.add_child(_label("%s%s｜%s" % ["甲乙丙"[index] + "　" if spread else "", row["title"], row["kind"]], 16, Color("5a2416")))
		if not _short(): sheet.add_child(_label(row["from"], 12, Color("6b5b48")))
		for text: String in row["text"]: sheet.add_child(_label(text, 13 if tight else 14 if spread else 15, Art.CHARCOAL))
		if spread and index < 2: sheet.add_child(HSeparator.new())
	# 名單：點格子換選項。
	var table := _column(3 if tight else 6)
	table.size_flags_stretch_ratio = 1.0
	body.add_child(table)
	for index: int in 4:
		var line_box := _row(6)
		table.add_child(line_box)
		line_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var who := _label(data["names"][index], 16, Desk.INK)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		who.custom_minimum_size.x = 78 * _scale()
		who.size_flags_horizontal = Control.SIZE_FILL
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line_box.add_child(who)
		for part: int in 2:
			var value := int(state.board[index][part])
			var choices: Array = data["places" if part == 0 else "lines"]
			var caption := ("地點？" if part == 0 else "分機？") if value < 0 else (str(choices[value]) if part == 0 else "分機 " + str(choices[value]))
			var cell := _button(caption, _cycle.bind(index, part))
			cell.name = "Cell_%d_%d" % [index, part]
			cell.size_flags_stretch_ratio = 1.5 if part == 0 else 1.0
			cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cell.add_theme_font_size_override("font_size", _font(14))
			cell.disabled = state.fixed.has(index)
			var twice: int = state.board.filter(func(other: Array) -> bool: return int(other[part]) == value).size()
			# 空格用便條紙，填入答案才上黃標。重複選項用朱紅字。
			for key: String in ["normal","hover","pressed","focus","disabled"]:
				cell.add_theme_stylebox_override(key,Art.slip(value >= 0 or key == "pressed",Vector2(2,4)))
			for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
				cell.add_theme_color_override(key,Desk.VERMILION if value >= 0 and twice > 1 else Desk.INK)
			line_box.add_child(cell)
	var hint: String = notice if not notice.is_empty() else state.hint if not state.hint.is_empty() else "點格子換答案。四個人各在不同地方，分機也都不同。"
	var hint_label := _label(hint, 13, Desk.INK)
	if tight:
		# 提示放到標題旁邊，兩行也不會把下面的按鈕擠出去。
		hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(heading.get_child(0) as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		heading.add_child(hint_label)
		heading.move_child(hint_label, 1)
	else: table.add_child(hint_label)
	var actions := _row()
	column.add_child(actions)
	actions.add_child(_button("先離開", _close))
	actions.add_child(_button("直接問周成", _ask_zhou))
	actions.add_child(_button("核對", _check, true))


func _cycle(row: int, part: int) -> void:
	notice = ""
	state.set_cell(row, part, (int(state.board[row][part]) + 1) % 4)
	_show()


func _check() -> void:
	var result: Dictionary = state.check_board()
	if result["ok"]:
		_close()
		return
	if result.get("blank", false): notice = "還有空格喔。每個人都要填地點和分機。"
	elif int(result.get("helped", -1)) >= 0: notice = "許予安先幫你確定了「%s」這一列。這份改算口述，證據會少拿一點。" % state.definition()["board"]["names"][result["helped"]]
	else: notice = "八格對得上 %d 格。%s" % [result["count"], state.hint]
	_show()


func _ask_zhou() -> void:
	if notice != "周成講得出來，但那算口述，證據只加 6。再按一次，就用他的說法。":
		notice = "周成講得出來，但那算口述，證據只加 6。再按一次，就用他的說法。"
		_show()
		return
	state.ask_zhou()
	_close()


# ---- 座位表 ----
func open_plan(after: Callable = Callable()) -> void:
	_open("plan", after)


func _plan_page() -> void:
	var data: Dictionary = state.definition()
	var column := _folio(Vector2(1120, 700), 8)
	var heading := _row(12)
	column.add_child(heading)
	var title := _label("誰坐車，誰跟你走", 16 if _size().x < 360 else 20)
	Desk.title(title)
	heading.add_child(title)
	var seat := _label("座位 %d／%d" % [state.seats_used(), state.seats()], 18, Desk.VERMILION if state.seats_used() >= state.seats() else Desk.INK)
	seat.name = "SeatCount"
	seat.size_flags_horizontal = Control.SIZE_SHRINK_END
	heading.add_child(seat)
	var wide := _wide()
	var cards: BoxContainer = _row(8) if wide else _column(8)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(cards)
	var rows: Array = data["people"].duplicate()
	rows.append({"id": "box", "need": data["box"]["need"]})
	for row: Dictionary in rows:
		var id: String = row["id"]
		var riding: bool = bool(state.plan["box"]) if id == "box" else state.plan[id] == "ride"
		var card := _panel(true)
		var stock := Art.paper()
		stock.modulate_color = Color(1.06,1.06,1.08) if riding else Color(0.91,0.88,0.85)
		card.add_theme_stylebox_override("panel",stock)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cards.add_child(card)
		var inner: BoxContainer = _column(4) if wide else _row(8)
		card.add_child(inner)
		var view := _picture(PORTRAITS % id if id != "box" else "res://assets/art/ch2/portrait-box.webp")
		view.custom_minimum_size = Vector2(64, clampf(_size().y - 292.0, 44.0, 96.0) if _short() else 150 * _scale()) if wide else Vector2(88, 88)
		if id != "box":
			# 卡片矮，只取臉和肩膀，不會切到額頭。
			var face := AtlasTexture.new()
			face.atlas = view.texture
			var full := view.texture.get_size()
			face.region = Rect2(0, 0, full.x, full.y * (0.52 if _short() or not wide else 0.80))
			view.texture = face
		view.clip_contents = true
		if wide: view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(view)
		var words := _column(2)
		inner.add_child(words)
		var name_text: String = data["box"]["name"] if id == "box" else data["speakers"][id]["name"]
		words.add_child(_label(name_text, 17, Desk.VERMILION))
		words.add_child(_label(row["need"], 13, Desk.INK))
		var caption := ("帶走" if riding else "留下") if id == "box" else ("坐車" if riding else "走路")
		var toggle := _button(caption, _toggle_seat.bind(id, not riding), false)
		toggle.name = "Seat_" + id
		if riding: Art.skin_button(toggle, true)
		inner.add_child(toggle)
	column.add_child(_label(notice if not notice.is_empty() else "點人名下面的按鈕換方式。走路的人要跟著你避開保全。", 14, Desk.INK))
	var actions := _row()
	column.add_child(actions)
	actions.add_child(_button("再想一下", _close))
	actions.add_child(_button("就這樣排", _confirm_plan, true))


func _toggle_seat(id: String, riding: bool) -> void:
	notice = "" if state.assign(id, riding) else "坐不下了。先讓一個人改走路，或把箱子留下。"
	_show()


func _confirm_plan() -> void:
	state.advance("plan")
	_close()


# ---- 結尾 ----
func open_ending(after: Callable = Callable()) -> void:
	ending_page = 0
	_open("ending", after)


func _next_ending() -> void:
	ending_page += 1
	if ending_page > 2: _close()
	else: _show()


func _ending_page() -> void:
	var data: Dictionary = state.ending()
	var column := _folio(Vector2(1180, 760), 8)
	if ending_page == 0:
		var body: BoxContainer = _row(14) if _wide() else _column(8)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(body)
		var art := _picture("res://assets/art/ch2/%s.webp" % data["scene"])
		art.name = "EndingArt"
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents = true
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art.size_flags_stretch_ratio = 1.15
		art.custom_minimum_size = Vector2(160, 160)
		body.add_child(art)
		var text := _column(8)
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		body.add_child(text)
		text.add_child(_label("第二章完成", 14, Desk.VERMILION))
		text.add_child(_label(data["title"], 26, Desk.INK))
		for value: String in data["text"]: text.add_child(_label(value, 14 if _short() else 17, Desk.INK))
	elif ending_page == 1:
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := _label("留下來的東西", 22)
		Desk.title(title)
		column.add_child(title)
		for value: String in data["lines"]: column.add_child(_label(value, 15 if _short() else 18, Desk.INK))
		var names := {"smash": "破壞", "evidence": "蒐證", "rescue": "救援"}
		column.add_child(_label("第一章選法：%s" % names.get(state.branch, ""), 15, Desk.VERMILION))
		column.add_child(_label("證據 %d／100　街坊信任 %d／100　帶出 %d 人" % [state.evidence, state.trust, state.rescued], 16, Desk.VERMILION))
	else:
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var help: Dictionary = state.definition()["help"]
		column.add_child(_label(help["title"], 20, Desk.VERMILION))
		for value: String in help["text"]: column.add_child(_label(value, 15 if _short() else 18, Desk.INK))
		column.add_child(_label("第二章到這裡收工。街坊案件、配送和街區活動都還在。", 14, Desk.INK))
	var actions := _row()
	column.add_child(actions)
	if ending_page == 2:
		actions.add_child(_button("換一種第一章選法", _restart))
		actions.add_child(_button("回街區", _close, true))
	else: actions.add_child(_button("下一頁", _next_ending, true))


func _restart() -> void:
	# 先照常收尾，問完不想重來也能直接回街區。
	var after := _after
	_after = Callable()
	dismiss()
	if after.is_valid(): after.call()
	hud.show_restart()
