class_name PlateBox
extends StyleBox
## 屬性要 @export，這樣別處用 duplicate() 複製時圖才會跟著過去。
## 九宮格底圖：四角照指定大小畫，和貼圖本身的像素無關，高解析度的圖縮小後螺絲和倒角還是清楚的。

@export var texture: Texture2D
## 貼圖四角佔多少像素。
@export var corner := 34.0
## 畫在畫面上時四角多大。
@export var size := 12.0
@export var tint := Color.WHITE
## 往外多畫一點，給陰影用。
@export var spread := 0.0


static func make(art: Texture2D, drawn: float, padding: Vector2, source_corner: float = 34.0) -> PlateBox:
	var box := PlateBox.new()
	box.texture = art
	box.size = drawn
	box.corner = source_corner
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	return box


func _draw(item: RID, rect: Rect2) -> void:
	if texture == null or rect.size.x < 1.0 or rect.size.y < 1.0: return
	var area := rect.grow(spread)
	var full := texture.get_size()
	var edge := minf(size, minf(area.size.x, area.size.y) * 0.5)
	var from_x := [0.0, corner, full.x - corner, full.x]
	var from_y := [0.0, corner, full.y - corner, full.y]
	var to_x := [area.position.x, area.position.x + edge, area.end.x - edge, area.end.x]
	var to_y := [area.position.y, area.position.y + edge, area.end.y - edge, area.end.y]
	for row: int in 3:
		for column: int in 3:
			var place := Rect2(to_x[column], to_y[row], to_x[column + 1] - to_x[column], to_y[row + 1] - to_y[row])
			if place.size.x <= 0.0 or place.size.y <= 0.0: continue
			var source := Rect2(from_x[column], from_y[row], from_x[column + 1] - from_x[column], from_y[row + 1] - from_y[row])
			RenderingServer.canvas_item_add_texture_rect_region(item, place, texture.get_rid(), source, tint)
