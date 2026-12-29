class_name FullPage
extends Control
## 整頁畫面共用的骨架：底圖、左上返回、標題、內容區。委託簿、車店、存檔頁都用這一套，位置才會一樣。

signal closed
const Art = preload("res://scripts/ui/art_theme.gd")
const Wrap = preload("res://scripts/ui/cjk_wrap.gd")

var hud: CanvasLayer
var ink := Art.CHARCOAL
var soft := Color("5a4d40")
var body: Control
var _header: Label
var _back: Button
var _backdrop: TextureRect
var _shade: ColorRect
var _built := false


func setup(owner_hud: CanvasLayer) -> void:
	hud = owner_hud
	theme = hud._root.theme
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	resized.connect(_changed)
	_changed.call_deferred()


func _changed() -> void:
	if is_inside_tree(): rebuild()


## 子頁自己畫內容；轉向或換大小時整頁重排。
func rebuild() -> void:
	pass


## 手機返回鍵或左上返回；子頁有下一層時回傳 true 表示已經處理。
func back() -> bool:
	return false


# ---- 尺寸 ----
func screen() -> Vector2:
	return size if size.x > 10.0 else get_viewport_rect().size


func portrait() -> bool:
	return screen().y > screen().x


func small() -> bool:
	return minf(screen().x, screen().y) < 600.0


func scale_up() -> float:
	return 1.0 if small() else clampf(minf(screen().x, screen().y) / 720.0, 1.12, 1.45)


## 主要文字 17、說明 14、最小 12；平板照比例放大。
func points(value: int) -> int:
	return roundi(value * scale_up())


func safe() -> Rect2:
	var cut: float = hud.side_cutout() if hud and hud.has_method("side_cutout") else 0.0
	var top: float = hud.top_cutout() if hud and hud.has_method("top_cutout") else 0.0
	var side := maxf(14.0, cut) if not portrait() else 12.0
	return Rect2(side, maxf(8.0, top if portrait() else 0.0), screen().x - side * 2.0, screen().y - maxf(8.0, top if portrait() else 0.0) - 8.0)


# ---- 零件 ----
func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func backdrop(texture: Texture2D, dark: float = 0.0) -> void:
	_backdrop = TextureRect.new()
	_backdrop.texture = texture
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	if dark > 0.0:
		_shade = ColorRect.new()
		_shade.color = Color(0.03, 0.03, 0.045, dark)
		_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_shade)


## 左上返回鍵：圖示加字，位置每一頁都一樣。
func back_button(text: String = "返回") -> Button:
	var area := safe()
	_back = button(text, func() -> void: hud._menu_back())
	_back.name = "PageBack"
	add_child(_back)
	_back.position = area.position
	_back.size = Vector2(points(82), points(48))
	return _back


func text(value: String, size_value: int = 17, color: Color = ink, wrap: bool = true) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", points(size_value))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Wrap.attach(label)
	return label


func button(value: String, callback: Callable, main: bool = false) -> Button:
	var item := Button.new()
	item.text = value
	item.tooltip_text = value
	item.clip_text = true
	item.focus_mode = Control.FOCUS_ALL
	item.custom_minimum_size = Vector2(0, points(48))
	item.add_theme_font_size_override("font_size", points(17))
	Art.skin_button(item, main)
	item.pressed.connect(func() -> void: hud.ui_sound.emit("paper" if self is CommissionBook else "ui"))
	item.pressed.connect(callback)
	return item


func picture(texture: Texture2D, side: float) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2.ONE * side
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


func column(gap: int = 6) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func row(gap: int = 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func scroller() -> ScrollContainer:
	var view := ScrollContainer.new()
	view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.scroll_deadzone = 12
	view.follow_focus = true
	return view


## 筆記本的牛皮外殼。
func leather(area: Rect2) -> void:
	var cover := Panel.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_theme_stylebox_override("panel", Art.Plate.make(Art.ui("cover"), 30.0 * scale_up(), Vector2.ZERO, 60.0))
	add_child(cover)
	cover.position = area.position
	cover.size = area.size


## 一張紙，回傳紙上可以寫字的欄位。
func paper(place: Rect2) -> VBoxContainer:
	var sheet := PanelContainer.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := roundi(16 * scale_up())
	sheet.add_theme_stylebox_override("panel", Art.Plate.make(Art.ui("page"), 22.0 * scale_up(), Vector2(pad, pad * 0.72), 40.0))
	add_child(sheet)
	sheet.position = place.position
	sheet.size = place.size
	var box := column(roundi(5 * scale_up()))
	sheet.add_child(box)
	return box
