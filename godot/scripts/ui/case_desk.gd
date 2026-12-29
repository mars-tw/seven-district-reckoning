extends RefCounted
## 四處查案共用美晴的工作桌。紙張、封皮和紙膠帶都是原有貼圖。
const Art = preload("res://scripts/ui/art_theme.gd")
const DESK_PATH := "res://assets/art/r17/case_desk.webp"
const INK := Color("352419")
const VERMILION := Color("8d271d")


static func lay_out(parent: Control) -> TextureRect:
	var desk := TextureRect.new()
	desk.name = "CaseDesk"
	desk.texture = Art.held(DESK_PATH)
	desk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	desk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(desk)
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return desk


## 封面往外多留一圈縫線。跟著紙頁移動，不占內文或觸控的空間。
class Binding extends Control:
	func _draw() -> void:
		var sheet := get_parent() as Control
		var edge := minf(12.0, minf(sheet.size.x, sheet.size.y) * 0.023)
		var binding := Art.Plate.make(Art.ui("cover"), edge * 1.55, Vector2.ZERO, 60.0)
		draw_style_box(binding, Rect2(-position, sheet.size).grow(edge))


static func bind_sheet(sheet: PanelContainer) -> Control:
	var backing := Binding.new()
	backing.name = "CaseBinding"
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.show_behind_parent = true
	sheet.add_child(backing)
	sheet.resized.connect(backing.queue_redraw)
	return backing


static func tape(highlight := false, inset := 8) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = Art.ui("tape")
	style.texture_margin_left = 18
	style.texture_margin_right = 18
	style.content_margin_left = inset
	style.content_margin_right = inset
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	if highlight: style.modulate_color = Color(1.2, 1.02, 0.51)
	return style


static func title(label: Label) -> void:
	label.add_theme_color_override("font_color", VERMILION)
	label.add_theme_stylebox_override("normal", tape(false, 22))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pin := TextureRect.new()
	pin.texture = Art.ui("pin_red")
	pin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_child(pin)
	pin.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	pin.position.x = 4
	pin.offset_top = -9
	pin.offset_bottom = 9
	pin.offset_right = 20
