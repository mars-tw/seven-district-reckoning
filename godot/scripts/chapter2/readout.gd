extends CanvasLayer
## 第二章的即時資訊：倒數、攔車數、同行的人，以及按住不動的進度圈。

const Art = preload("res://scripts/ui/art_theme.gd")
var hud: CanvasLayer
var touch: Node
var strip: PanelContainer
var text: Label
var ring: Control
var progress := -1.0
var ring_text := ""


class Ring extends Control:
	var owner_layer: Node
	var under: Texture2D = Art.ui("gauge_under")
	var fill: Texture2D = Art.ui("gauge_fill")
	## 按住時的進度：錶框裡一圈燈慢慢亮滿。圖沿著中心切成扇形，不另外畫弧線。
	func _draw() -> void:
		var value: float = owner_layer.progress
		if value < 0.0: return
		var area := Rect2(Vector2.ZERO, size)
		draw_texture_rect(under, area, false)
		if value <= 0.004: return
		var points := PackedVector2Array([size * 0.5])
		var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
		var steps := maxi(2, ceili(value * 40.0))
		for index: int in steps + 1:
			var angle := -PI * 0.5 + TAU * value * index / steps
			var way := Vector2(cos(angle), sin(angle)) * 0.5
			points.append(size * 0.5 + way * size)
			uvs.append(Vector2(0.5, 0.5) + way)
		draw_colored_polygon(points, Color.WHITE, uvs, fill)


func setup(owner_hud: CanvasLayer, controls: Node) -> void:
	hud = owner_hud
	touch = controls
	layer = 31
	strip = PanelContainer.new()
	strip.name = "ChapterStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", Art.plate("dark", Vector2(12, 6), 9.0))
	add_child(strip)
	text = Label.new()
	text.add_theme_font_override("font", load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font)
	text.add_theme_color_override("font_color", Art.PAPER)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(text)
	hud.countdown = strip
	ring = Ring.new()
	ring.owner_layer = self
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


## 選單、對話打開時收起來，不蓋在頁面上。
func _process(_delta: float) -> void:
	if visible and get_tree().paused: visible = false


func refresh(value: String) -> void:
	visible = not get_tree().paused and (not value.is_empty() or progress >= 0.0)
	if not visible: return
	var screen := get_viewport().get_visible_rect().size
	var small := screen.x < 750 or screen.y < 480
	strip.visible = not value.is_empty()
	text.text = value
	text.add_theme_font_size_override("font_size", 13 if small else 17)
	# 卡在任務卡與右上指令鈕之間；直向放在任務卡下面。
	var card: Rect2 = hud._mission_panel.get_global_rect() if hud._mission_panel.is_visible_in_tree() else Rect2(16, 16, 0, 0)
	var place := Rect2(maxf(card.end.x + 8.0, (screen.x - 360.0) * 0.5), 14, 360, 0)
	if touch and touch.enabled and touch.panels.size() == 3 and screen.x > screen.y:
		place = Rect2(card.end.x + 8.0, 10, maxf(150.0, touch.panels[2].get_global_rect().position.x - card.end.x - 16.0), 0)
	elif screen.y >= screen.x: place = Rect2(card.position.x, card.end.y + 6.0, card.size.x, 0)
	strip.position = place.position
	strip.custom_minimum_size = Vector2(minf(place.size.x, 420.0), 0)
	strip.size = Vector2(minf(place.size.x, 420.0), 0)
	ring.size = Vector2(80, 80)
	ring.position = Vector2(screen.x * 0.5 - 40, screen.y * 0.62 - 40)
	# 按住時剛好跳出標題（例如全館廣播），進度圈讓到標題旁邊，不壓在字上。
	if hud._banner_card.is_visible_in_tree() and hud._banner_card.modulate.a > 0.0:
		var title: Rect2 = hud._banner_card.get_global_rect()
		ring.position = Vector2(title.end.x + 6.0, title.get_center().y - 40.0) if screen.x > screen.y else Vector2(title.get_center().x - 40.0, title.position.y - 86.0)
	ring.queue_redraw()
