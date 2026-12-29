class_name GuideArrow
extends Control
## 方向指引：畫面邊緣一支小燈箱箭頭，加上還有多遠。箭頭是算好的圖，不在路上畫線。
## 往前走就在上緣，在左邊就靠左緣，走過頭就跑到下面。快到了就淡掉，換成要找的東西自己亮起來。

const Art = preload("res://scripts/ui/art_theme.gd")
const SIDE := 46.0
const NEAR := 5.0

var camera: Camera3D
var active := false
## 任務字幕在畫面上時先收起來，兩樣東西不搶同一塊地方。
var hushed := false
var meters := 0.0
var bearing := 0.0
## 不能壓到的東西：任務文字、按鍵、搖桿。
var obstacles := Callable()
var _arrow: Texture2D = Art.ui("arrow")
var _font: Font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")
var _place := Vector2.ZERO
var _alpha := 0.0
var _fresh := true
var _clock := 0.0


func _init() -> void:
	name = "GuideArrow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## from、to 是地上的位置；length 是照路走還有多遠。
func aim(view: Camera3D, from: Vector3, to: Vector3, length: float) -> void:
	camera = view
	active = is_instance_valid(view)
	meters = length
	if not active: return
	var forward := -view.global_basis.z
	forward.y = 0.0
	var offset := to - from
	offset.y = 0.0
	if forward.length_squared() < 0.0001 or offset.length_squared() < 0.0001: return
	bearing = wrapf(atan2(offset.x, -offset.z) - atan2(forward.x, -forward.z), -PI, PI)


func stop() -> void:
	active = false


static func distance_text(value: float) -> String:
	return "%d 公尺" % roundi(value) if value < 1000.0 else "%.1f 公里" % (value / 1000.0)


func _process(delta: float) -> void:
	_clock += delta
	var wanted := 1.0 if active and meters > NEAR and not hushed else 0.0
	_alpha = move_toward(_alpha, wanted, delta * 4.0)
	if _alpha <= 0.01:
		_fresh = true
		if visible: visible = false
		return
	visible = true
	var goal := place_for(bearing)
	_place = goal if _fresh else _place.lerp(goal, 1.0 - exp(-delta * 9.0))
	_fresh = false
	queue_redraw()


## 沿著橢圓找位置，碰到按鍵或任務文字就往中間縮。
func place_for(angle: float) -> Vector2:
	var screen := size
	var center := screen * Vector2(0.5, 0.5)
	var reach := screen * 0.5 - Vector2(52, 46)
	var blocked: Array = obstacles.call() if obstacles.is_valid() else []
	var way := Vector2(sin(angle), -cos(angle))
	for step: int in 15:
		var spot := center + way * reach * (1.0 - step * 0.055)
		var clear := true
		for rect: Rect2 in blocked:
			if rect.grow(4.0).intersects(footprint(spot)):
				clear = false
				break
		if clear: return spot
	return center + way * reach * 0.20


## 箭頭加上底下那行距離佔掉的範圍。
static func footprint(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(34, 25), Vector2(68, 66))


func _draw() -> void:
	if _arrow == null: return
	var beat := 1.0 + 0.045 * sin(_clock * 3.4)
	var tone := Color(1, 1, 1, _alpha)
	draw_set_transform(_place, bearing, Vector2.ONE * beat)
	draw_texture_rect(_arrow, Rect2(-Vector2.ONE * SIDE * 0.5, Vector2.ONE * SIDE), false, tone)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var words := tr(distance_text(meters))
	var width := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var from := _place + Vector2(-width * 0.5, SIDE * 0.5 + 15.0)
	draw_string_outline(_font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(0.02, 0.02, 0.03, 0.88 * _alpha))
	draw_string(_font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Art.PAPER, _alpha))
