extends RefCounted
## R4: original investigation art; layout and gameplay remain in their owners.
const PATH := "res://assets/art/r4/"
const CHARCOAL := Color("16181d")
const PAPER := Color("f1e8d5")
const RED := Color("c4271c")
const AMBER := Color("ffb800")
const KRAFT := Color("9a7443")
const Plate = preload("res://scripts/ui/plate_box.gd")

## 第十六輪的介面零件：立體模型打光算出來的圖。
static func ui(id: String) -> Texture2D:
	return held("res://assets/art/r16/%s.webp" % id)

## 直接畫到畫面上的圖要有人留著：畫圖指令只記編號，圖一被釋放就變成白塊。
static var _held: Dictionary = {}
static func held(path: String) -> Texture2D:
	if not _held.has(path): _held[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _held[path]

## 鐵牌底：深色、琥珀色（最該按的那顆）、按下去、不能按。
static func plate(id: String, padding := Vector2(10, 6), corner := 11.0) -> StyleBox:
	return Plate.make(ui("plate_" + id), corner, padding)

## 紙條底：可以按的選項、證物卡。picked 是現在選到的那張，底色帶一點螢光筆的黃。
static func slip(picked: bool = false, padding := Vector2(12, 8)) -> StyleBox:
	var box: PlateBox = Plate.make(ui("slip"), 8.0, padding, 14.0)
	box.tint = Color(1.0, 0.86, 0.46) if picked else Color.WHITE
	return box

## 紙上的筆畫：一張真的毛筆刷痕，照兩點之間的距離鋪過去。canvas 是正在畫的那個控制項。
static func ink(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float = 2.0) -> void:
	var span := to - from
	if span.length_squared() < 1.0: return
	canvas.draw_set_transform(from, span.angle(), Vector2.ONE)
	canvas.draw_texture_rect(ui("stroke"), Rect2(-1.0, -width * 1.5, span.length() + 2.0, width * 3.0), false, color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func ink_box(canvas: CanvasItem, box: Rect2, color: Color, width: float = 2.0) -> void:
	ink(canvas, box.position, Vector2(box.end.x, box.position.y), color, width)
	ink(canvas, Vector2(box.end.x, box.position.y), box.end, color, width)
	ink(canvas, box.end, Vector2(box.position.x, box.end.y), color, width)
	ink(canvas, Vector2(box.position.x, box.end.y), box.position, color, width)

## 畫一個釘在紙上的東西，center 是正中間。
static func mark(canvas: CanvasItem, id: String, center: Vector2, side: float, color: Color = Color.WHITE) -> void:
	var art := ui(id)
	if art: canvas.draw_texture_rect(art, Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, color)

static func texture(id: String) -> Texture2D:
	if id == "meiqing-portrait": return held("res://assets/art/r9/meiqing-waist.png")
	if id == "ayuan-portrait": return held("res://assets/art/r9/ayuan-waist.png")
	if id in ["title-street","title-logo","app-icon"]: return held("res://assets/art/r7/"+id+".webp")
	if id in ["receipt-paper","case-paper"]: return held("res://assets/art/r8/clean-paper.webp")
	if id in ["ayuan-portrait","meiqing-portrait","icon-chain","icon-phone","icon-receipt","case-panel"]: return held("res://assets/art/r7/"+id+".png")
	if id == "archive-seal": return held("res://assets/art/r5/archive-seal.png")
	var path := PATH + id + (".png" if id in ["ayuan-portrait","meiqing-portrait","title-logo","app-icon","icon-chain","icon-phone","icon-receipt","icon-folder"] else ".webp")
	return held(path)

static func image(id: String, height: float) -> TextureRect:
	var view := TextureRect.new()
	view.name = "Art_" + id.replace("-", "_")
	view.texture = texture(id)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size.y = height
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

static func paper(bound: bool = false) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture("case-paper")
	box.texture_margin_left = 28
	box.texture_margin_right = 18
	box.texture_margin_top = 18
	box.texture_margin_bottom = 18
	box.content_margin_left = 40 if bound else 12
	box.content_margin_right = 16 if bound else 12
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box

static func button_style(active: bool = false, primary: bool = false) -> StyleBox:
	return plate("hot" if primary or active else "dark")

static func skin_button(button: Button, primary: bool = false) -> void:
	button.add_theme_stylebox_override("normal", plate("hot" if primary else "dark"))
	button.add_theme_stylebox_override("hover", plate("hot" if primary else "dark"))
	button.add_theme_stylebox_override("focus", plate("hot" if primary else "dark"))
	button.add_theme_stylebox_override("pressed", plate("press"))
	button.add_theme_stylebox_override("disabled", plate("off"))
	for state: String in ["font_color","font_hover_color","font_focus_color"]:
		button.add_theme_color_override(state, CHARCOAL if primary else PAPER)
	button.add_theme_color_override("font_pressed_color", CHARCOAL)
	button.add_theme_color_override("font_disabled_color", Color("8f8a80"))
	button.add_theme_constant_override("outline_size", 0)
