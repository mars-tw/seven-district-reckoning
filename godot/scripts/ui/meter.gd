class_name Meter
extends Control
## 一條計量：鐵槽和發亮的燈管都是圖，長度隨數值變。滿的時候可以收起來。

const Art = preload("res://scripts/ui/art_theme.gd")
var under: Texture2D = Art.ui("bar_under")
var fill: Texture2D
var value := 1.0
var shown := 1.0
var _shown_alpha := 0.0
## 滿格時不顯示。
var hide_full := true
var wanted := false


static func make(art: String, wide: float) -> Meter:
	var bar := Meter.new()
	bar.fill = Art.ui(art)
	bar.custom_minimum_size = Vector2(wide, 13)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


func set_ratio(ratio: float) -> void:
	value = clampf(ratio, 0.0, 1.0)


func _process(delta: float) -> void:
	shown = move_toward(shown, value, delta * 1.6)
	var target := 1.0 if wanted or not hide_full or value < 0.995 else 0.0
	_shown_alpha = move_toward(_shown_alpha, target, delta * 3.0)
	modulate.a = _shown_alpha
	if _shown_alpha > 0.01: queue_redraw()


func _draw() -> void:
	_strip(under, Rect2(Vector2.ZERO, size))
	var room := size - Vector2(size.y * 0.55, size.y * 0.42)
	if shown > 0.01 and fill: _strip(fill, Rect2(Vector2(size.y * 0.275, size.y * 0.21), Vector2(maxf(room.y, room.x * shown), room.y)))


## 頭尾照原比例，中間拉長。
func _strip(texture: Texture2D, place: Rect2) -> void:
	if texture == null: return
	var full := texture.get_size()
	var cap := full.y * 0.5
	var edge := minf(place.size.y * 0.5, place.size.x * 0.5)
	draw_texture_rect_region(texture, Rect2(place.position, Vector2(edge, place.size.y)), Rect2(0, 0, cap, full.y))
	draw_texture_rect_region(texture, Rect2(place.position + Vector2(edge, 0), Vector2(place.size.x - edge * 2.0, place.size.y)), Rect2(cap, 0, full.x - cap * 2.0, full.y))
	draw_texture_rect_region(texture, Rect2(place.position + Vector2(place.size.x - edge, 0), Vector2(edge, place.size.y)), Rect2(full.x - cap, 0, cap, full.y))
