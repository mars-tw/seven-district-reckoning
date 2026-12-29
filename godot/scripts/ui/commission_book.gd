class_name CommissionBook
extends FullPage
## 街坊委託簿：桌上一本攤開的筆記本。左頁是清單，右頁是選到的那一件。
## 以前分成八個選單的東西都在這一本，入口只有一個。

const FACE_ICONS := {"food": "icon_food", "shop": "icon_shop", "parcel": "icon_parcel", "badge": "icon_badge", "goal": "icon_goal", "album": "icon_album"}
const STATE_WORDS := {"active": "進行中", "open": "", "again": "可再做", "locked": "還沒到", "done": "辦好了"}

var catalog: RefCounted
var group := "now"
var chosen := ""
var note := ""
var _list: ScrollContainer
var _reading := false # 直向手機一次只看一頁
var _scroll := 0


func open(to_group: String = "", key: String = "") -> void:
	if not to_group.is_empty(): group = to_group
	chosen = key
	_reading = not key.is_empty()
	note = ""
	rebuild()


func back() -> bool:
	if portrait() and _reading:
		_reading = false
		rebuild()
		return true
	return false


func rebuild() -> void:
	if catalog == null or not is_inside_tree(): return
	if is_instance_valid(_list): _scroll = _list.scroll_vertical
	clear()
	backdrop(load("res://assets/art/content-r1/investigation-desk.webp") as Texture2D, 0.50)
	var area := safe()
	leather(area)
	var inner := area.grow(-roundi(13 * scale_up()))
	var rows := _rows()
	if chosen.is_empty() and not rows.is_empty() and not portrait(): chosen = str(rows[0]["key"])
	if portrait():
		if _reading and not chosen.is_empty(): _detail(paper(inner))
		else: _index(paper(inner), rows)
		return
	var fold := 9.0 * scale_up()
	var left := Rect2(inner.position, Vector2(inner.size.x * 0.50 - fold, inner.size.y))
	var right := Rect2(inner.position + Vector2(inner.size.x * 0.50 + fold, 0), Vector2(inner.size.x * 0.50 - fold, inner.size.y))
	_index(paper(left), rows)
	_detail(paper(right))
	var rings := maxi(5, floori(inner.size.y / (46.0 * scale_up())))
	for index: int in rings:
		var ring := picture(Art.ui("ring"), 0)
		add_child(ring)
		var wide := 46.0 * scale_up()
		ring.size = Vector2(wide, wide * 0.32)
		ring.position = Vector2(inner.get_center().x - wide * 0.5, inner.position.y + inner.size.y * (index + 0.5) / rings - wide * 0.16)


func _rows() -> Array[Dictionary]:
	return catalog.in_group(group)


# ---- 左頁 ----
func _index(box: VBoxContainer, rows: Array[Dictionary]) -> void:
	var head := row(6)
	box.add_child(head)
	var leave := button("返回", func() -> void: hud._menu_back())
	leave.name = "PageBack"
	leave.custom_minimum_size.x = points(74)
	head.add_child(leave)
	var title := text("委託簿", 21, ink, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var tally: Vector2i = catalog.counts()
	head.add_child(text("辦好 %d／%d" % [tally.x, tally.y], 14, soft, false))
	var tabs := row(roundi(4 * scale_up()))
	box.add_child(tabs)
	for item: Array in catalog.GROUPS:
		var tab := Button.new()
		tab.name = "Tab_" + str(item[0])
		tab.text = str(item[1])
		tab.tooltip_text = str(item[1])
		tab.clip_text = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = points(48)
		tab.add_theme_font_size_override("font_size", points(14 if portrait() and str(item[1]).length() > 3 else 15))
		var on: bool = group == item[0]
		for state: String in ["normal", "hover", "focus", "pressed"]: tab.add_theme_stylebox_override(state, Art.plate("hot" if on else "dark", Vector2(1, 6), 9.0))
		for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]: tab.add_theme_color_override(state, Art.CHARCOAL if on else Art.PAPER)
		tab.pressed.connect(func() -> void:
			group = str(item[0])
			chosen = ""
			_scroll = 0
			note = ""
			if is_instance_valid(_list): _list.scroll_vertical = 0
			rebuild())
		tabs.add_child(tab)
	_list = scroller()
	box.add_child(_list)
	var stack := column(2)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(stack)
	if group == "now" and (rows.is_empty() or rows[0]["state"] != "active"): stack.add_child(text("手上沒有委託。附近有人在找幫手：", 14, soft))
	for info: Dictionary in rows: stack.add_child(_line(info))
	_list.set_deferred("scroll_vertical", _scroll)


func _line(info: Dictionary) -> Button:
	var item := Button.new()
	item.name = "Row_" + str(info["key"]).replace(":", "_")
	item.tooltip_text = str(info["title"])
	item.custom_minimum_size.y = points(56)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.mouse_filter = Control.MOUSE_FILTER_PASS
	var on: bool = chosen == info["key"] and not portrait()
	var strip := StyleBoxTexture.new()
	strip.texture = Art.ui("tape")
	strip.modulate_color = Color(1.0, 0.86, 0.45, 0.62)
	for state: String in ["normal", "hover", "focus", "pressed"]: item.add_theme_stylebox_override(state, strip if on or state == "pressed" else StyleBoxEmpty.new())
	var faded: bool = info["state"] in ["locked", "done"]
	var side := float(points(46))
	var face := picture(_face(str(info["face"])), side)
	item.add_child(face)
	face.position = Vector2(4, (item.custom_minimum_size.y - side) * 0.5)
	face.size = Vector2.ONE * side
	if faded: face.modulate = Color(1, 1, 1, 0.55)
	var words := Control.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left = side + 12.0
	words.offset_right = -float(points(58))
	words.clip_contents = true
	item.add_child(words)
	var title := text(str(info["title"]), 17, ink if not faded else soft, false)
	title.position = Vector2(0, item.custom_minimum_size.y * 0.5 - points(23))
	words.add_child(title)
	var under := text(_subtitle(info), 13, soft, false)
	under.position = Vector2(0, item.custom_minimum_size.y * 0.5 + 1.0)
	words.add_child(under)
	var state_words := str(STATE_WORDS[info["state"]])
	if not state_words.is_empty():
		var tag := text(state_words, 13, Color("a8321f") if info["state"] in ["active", "done"] else soft, false)
		tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		tag.offset_right = -6
		item.add_child(tag)
	item.pressed.connect(func() -> void:
		chosen = str(info["key"])
		note = ""
		_reading = true
		rebuild())
	return item


func _subtitle(info: Dictionary) -> String:
	var parts: Array[String] = [str(info["who"])]
	if info["place"] is Vector2 and info["state"] in ["open", "again", "active"]: parts.append(GuideArrow.distance_text(Vector2(catalog.world.player.global_position.x, catalog.world.player.global_position.z).distance_to(info["place"])))
	if not str(info["pay"]).is_empty(): parts.append(str(info["pay"]))
	elif info.has("record") and not str(info["record"]).is_empty(): parts.append(str(info["record"]))
	return "・".join(parts)


func _face(key: String) -> Texture2D:
	if FACE_ICONS.has(key): return Art.ui(FACE_ICONS[key])
	var found := Art.ui("face_" + key)
	return found if found else Art.ui("icon_book")


# ---- 右頁 ----
func _detail(box: VBoxContainer) -> void:
	var info: Dictionary = catalog.find(chosen)
	if portrait():
		var head := row(6)
		box.add_child(head)
		var leave := button("返回", func() -> void: hud._menu_back())
		leave.name = "PageBack"
		leave.custom_minimum_size.x = points(74)
		leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		head.add_child(leave)
	if info.is_empty():
		box.add_child(text("從左邊挑一件。", 17, soft))
		return
	var view := scroller()
	box.add_child(view)
	var stack := column(roundi(7 * scale_up()))
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.add_child(stack)
	var top := row(10)
	stack.add_child(top)
	top.add_child(picture(_face(str(info["face"])), points(62)))
	var names := column(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(names)
	names.add_child(text(str(info["title"]), 20))
	names.add_child(text(str(info["who"]) + ("・" + str(info["where"]) if not str(info["where"]).is_empty() else ""), 14, soft))
	if info["finished"]: top.add_child(_seal())
	stack.add_child(text(str(info["words"]), 16))
	if not str(info["now"]).is_empty(): stack.add_child(text("現在：" + str(info["now"]), 16, Color("a8321f")))
	if info.has("why"): stack.add_child(text(str(info["why"]), 15, Color("a8321f")))
	if info.has("note"): stack.add_child(text(str(info["note"]), 15, soft))
	var facts: Array[String] = []
	if not str(info["pay"]).is_empty(): facts.append("做完拿到：" + str(info["pay"]))
	if info.has("record") and not str(info["record"]).is_empty(): facts.append(str(info["record"]))
	if not facts.is_empty(): stack.add_child(text("　".join(facts), 15, soft))
	if info.has("album"): _album(stack)
	if not note.is_empty(): stack.add_child(text(note, 15, Color("a8321f")))
	_actions(box, info)


## 最下面固定一排：左邊是最該按的，右邊是帶我去或先放下。
func _actions(box: VBoxContainer, info: Dictionary) -> void:
	var key := str(info["key"])
	if not (info["choices"] as Array).is_empty():
		for option: Dictionary in info["choices"]:
			box.add_child(button(str(option["label"]), func() -> void: catalog.choose(str(option["id"])), true))
		return
	var line := row(8)
	box.add_child(line)
	if info["state"] == "active" and not info.has("opens"):
		var carry := button("繼續做", func() -> void: hud._resume(), true)
		carry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(carry)
		if info["drop"]:
			var put := button("先放下", func() -> void:
				catalog.drop(key)
				note = "先放下了，之後可以再接。"
				rebuild())
			put.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(put)
		return
	var words := str(info["go"])
	var usable: bool = info["state"] in ["open", "again"] or info.has("opens")
	if not words.is_empty() and usable:
		var go := button(words, func() -> void:
			var problem: String = catalog.start(key)
			if not problem.is_empty():
				note = problem
				rebuild(), true)
		go.name = "BookGo"
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(go)
	if info["place"] is Vector2 and info["state"] in ["open", "again"] and not info.has("opens"):
		var guide := button("只標地點", func() -> void: catalog.guide(info))
		guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(guide)


func _seal() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2.ONE * points(58)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.rotation = -0.18
	var mark := picture(Art.ui("stamp_done"), points(58))
	mark.size = Vector2.ONE * points(58)
	holder.add_child(mark)
	var words := text("辦妥", 17, Color("b3261a"), false)
	words.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	words.grow_horizontal = Control.GROW_DIRECTION_BOTH
	words.grow_vertical = Control.GROW_DIRECTION_BOTH
	holder.add_child(words)
	return holder


func _album(stack: VBoxContainer) -> void:
	var life: Node = catalog.world.taiwan_life
	var found: Array = life.get_discovery_rows()
	if found.is_empty(): stack.add_child(text("還沒有收進任何一站。走到市場或夜市的站點旁邊，互動一下。", 15, soft))
	for place: Dictionary in found:
		stack.add_child(text(str(place["title"]), 16))
		if place.has("culture_note"): stack.add_child(text(str(place["culture_note"]), 14, soft))
