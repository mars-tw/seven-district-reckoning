class_name SavePage
extends FullPage
## 存檔與換手機：存、讀、把進度變成一段文字帶走、在新手機貼回來。
## 貼上以後先給看是哪一份進度，按下「換成這一份」才會動到現在的進度。

const Transfer = preload("res://scripts/save/save_transfer.gd")
## 主程式接上的動作。export 回傳進度碼；accept 收下整份內容，回傳空字串代表成功。
var export_code := Callable()
var accept := Callable()
var current := Callable()
var playing := false
var mode := "home" # home、out、in、check
var note := ""
var code := ""
var pasted := ""
var incoming: Dictionary = {}
var _edit: TextEdit


func open(to_mode: String = "home") -> void:
	mode = to_mode
	note = ""
	pasted = ""
	incoming = {}
	rebuild()


func back() -> bool:
	if mode == "home": return false
	mode = "in" if mode == "check" else "home"
	note = ""
	rebuild()
	return true


func rebuild() -> void:
	if not is_inside_tree(): return
	if is_instance_valid(_edit) and mode == "in": pasted = _edit.text
	clear()
	backdrop(load("res://assets/art/content-r1/investigation-desk.webp") as Texture2D, 0.50)
	var area := safe()
	var width := minf(area.size.x, 760.0 * scale_up())
	var place := Rect2(area.get_center().x - width * 0.5, area.position.y, width, area.size.y)
	leather(place)
	var box := paper(place.grow(-roundi(12 * scale_up())))
	var head := row(6)
	box.add_child(head)
	var leave := button("返回", func() -> void: hud._menu_back())
	leave.name = "PageBack"
	leave.custom_minimum_size.x = points(74)
	head.add_child(leave)
	var title := text({"home": "存檔與換手機", "out": "帶走進度", "in": "帶回進度", "check": "是這一份嗎？"}[mode], 20, ink, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size.x = points(74)
	head.add_child(gap)
	match mode:
		"home": _home(box)
		"out": _out(box)
		"in": _in(box)
		"check": _check(box)


func _say(box: VBoxContainer) -> void:
	if note.is_empty(): return
	var line := text(note, 15, Color("a8321f"))
	line.name = "SaveNote"
	box.add_child(line)


func _home(box: VBoxContainer) -> void:
	var view := scroller()
	box.add_child(view)
	var stack := column(8)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.add_child(stack)
	var now: Dictionary = current.call() if current.is_valid() else {}
	stack.add_child(text("%s\n%s" % [now["where"], now["note"]] if not now.is_empty() else "這支手機還沒有進度。", 16))
	_say(stack)
	if playing:
		var pair := row(8)
		stack.add_child(pair)
		for item: Array in [["存現在的進度", func() -> void: hud.save_requested.emit()], ["讀回上次存的", func() -> void: hud.load_requested.emit()]]:
			var act := button(str(item[0]), item[1])
			act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pair.add_child(act)
	if not now.is_empty():
		var out := button("帶走進度（做成一段文字）", func() -> void:
			code = export_code.call()
			mode = "out"
			note = "" if not code.is_empty() else "進度碼做不出來，先存一次再試。"
			rebuild(), true)
		out.name = "ExportCode"
		stack.add_child(out)
	var bring := button("帶回進度（貼上那段文字）", func() -> void:
		mode = "in"
		note = ""
		rebuild(), now.is_empty())
	bring.name = "ImportCode"
	stack.add_child(bring)
	stack.add_child(text("進度只存在這支手機裡，沒有上傳到任何地方。換手機、刪掉遊戲之前，先帶走進度。", 14, soft))
	if playing: stack.add_child(button("從第一章重新開始", hud.show_restart))


func _box_edit(value: String, editable: bool) -> TextEdit:
	var edit := TextEdit.new()
	edit.text = value
	edit.editable = editable
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size.y = points(70)
	edit.add_theme_font_size_override("font_size", points(13))
	edit.add_theme_color_override("font_color", ink)
	edit.add_theme_color_override("font_readonly_color", ink)
	edit.add_theme_color_override("font_placeholder_color", soft)
	for state: String in ["normal", "focus", "read_only"]: edit.add_theme_stylebox_override(state, Art.Plate.make(Art.ui("slip"), 8.0, Vector2(10, 8), 12.0))
	return edit


func _out(box: VBoxContainer) -> void:
	box.add_child(text("按「複製」，傳給自己，像是貼到 LINE 的記事本或備忘錄。新手機打開遊戲，選「換手機」貼回來就接得上。", 15))
	_edit = _box_edit(code, false)
	_edit.name = "CodeOut"
	box.add_child(_edit)
	_say(box)
	var copy := button("複製（%d 個字）" % code.length(), func() -> void:
		DisplayServer.clipboard_set(code)
		note = "複製好了，去貼到你找得到的地方。"
		rebuild(), true)
	copy.name = "CopyCode"
	box.add_child(copy)


func _in(box: VBoxContainer) -> void:
	box.add_child(text("把舊手機帶出來的那段文字整段貼上。貼錯不會動到現在的進度。", 15))
	_edit = _box_edit(pasted, true)
	_edit.name = "CodeIn"
	_edit.placeholder_text = "SD7.1.……"
	box.add_child(_edit)
	_say(box)
	var line := row(8)
	box.add_child(line)
	var paste := button("貼上", func() -> void:
		_edit.text = DisplayServer.clipboard_get()
		pasted = _edit.text
		_read())
	paste.name = "PasteCode"
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(paste)
	var look := button("看看是哪一份", _read, true)
	look.name = "ReadCode"
	look.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(look)


func _read() -> void:
	if is_instance_valid(_edit): pasted = _edit.text
	incoming = Transfer.unpack(pasted)
	note = ""
	if not incoming["ok"]: note = str(incoming["why"])
	elif not hud.can_restore.call(incoming["data"]):
		note = "這份進度的內容對不起來，沒有匯入。現在的進度沒動到。"
		incoming = {}
	else: mode = "check"
	rebuild()


func _check(box: VBoxContainer) -> void:
	var view := scroller()
	box.add_child(view)
	var stack := column(8)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.add_child(stack)
	var next: Dictionary = Transfer.card(incoming["data"])
	stack.add_child(text("要帶進來的（%s 做的）" % incoming["at"], 14, soft))
	stack.add_child(text("%s\n%s　委託辦好 %d 件" % [next["where"], next["note"], next["done"]], 17))
	var now: Dictionary = current.call() if current.is_valid() else {}
	if not now.is_empty():
		stack.add_child(text("這支手機現在的，會被換掉", 14, soft))
		stack.add_child(text("%s\n%s　委託辦好 %d 件" % [now["where"], now["note"], now["done"]], 17))
	_say(stack)
	var line := row(8)
	box.add_child(line)
	var cancel := button("先不要", func() -> void: open("home"))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(cancel)
	var yes := button("換成這一份", func() -> void:
		var problem: String = accept.call(incoming)
		if not problem.is_empty():
			note = problem
			rebuild(), true)
	yes.name = "AcceptCode"
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(yes)
