class_name DistrictMap
extends Control

signal waypoint_selected(position_value: Vector2)
var districts: Array[Dictionary] = []
var blocks: Array[AABB] = []
var markers: Dictionary = {}
var player_position: Vector2 = Vector2.ZERO
var target_position: Vector2 = Vector2.ZERO
var waypoint_position: Vector2 = Vector2.ZERO
var has_target: bool = false
var has_waypoint: bool = false
var map_font: Font
var world_radius: float = 150.0
var navigation_roads: Array[Dictionary] = []
## 照路走的路線，畫成一排圖釘頭。
var route := PackedVector2Array()
const Art = preload("res://scripts/ui/art_theme.gd")
## 由遊戲裡的街區從正上方拍下來、再處理成紙本地圖的底圖，涵蓋 800 × 800 公尺。
const BASE := "res://assets/art/r14/district-map.webp"
var base_map: Texture2D
const PLACES := {"mei_shop": "美晴車店", "safe_point": "安全集合點"}

func _ready() -> void:
	custom_minimum_size = Vector2(maxf(180,custom_minimum_size.x),maxf(180,custom_minimum_size.y))
	map_font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font
	if ResourceLoader.exists(BASE): base_map = load(BASE) as Texture2D
	tooltip_text = "點一下地圖，就會標出要去的地方。"
	resized.connect(queue_redraw)

func setup(region_data: Array[Dictionary], building_bounds: Array[AABB], points: Dictionary) -> void:
	districts = region_data.duplicate(true)
	blocks = building_bounds.duplicate()
	markers = points.duplicate(true)
	queue_redraw()

func _area() -> Rect2:
	var length: float = maxf(20, minf(size.x,size.y)-16)
	return Rect2((size-Vector2.ONE*length)*0.5,Vector2.ONE*length)

func world_to_map(point: Vector2) -> Vector2:
	var area: Rect2 = _area()
	return area.position + (point + Vector2.ONE*world_radius) / (world_radius*2.0) * area.size

func map_to_world(point: Vector2) -> Vector2:
	var area: Rect2 = _area()
	return (point-area.position) / area.size * (world_radius*2.0) - Vector2.ONE*world_radius

func _gui_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	pressed = pressed or (event is InputEventScreenTouch and event.pressed)
	if pressed and _area().has_point(event.position):
		var limit: float = world_radius-5
		var point: Vector2 = map_to_world(event.position).clamp(Vector2.ONE*-limit,Vector2.ONE*limit)
		waypoint_selected.emit(point)
		accept_event()

func _draw() -> void:
	var area: Rect2 = _area()
	draw_texture_rect(Art.ui("page"),area.grow(area.size.x*0.045),false)
	draw_texture_rect(base_map if base_map else Art.texture("case-paper"),area,false)
	for region: Dictionary in districts:
		var value: Variant = region.get("marker",[])
		if not value is Array or value.size()!=2: continue
		if map_font and area.size.x > 250:
			_name(world_to_map(Vector2(float(value[0]),float(value[1]))),str(region.get("name",region.get("title","街區"))),area.size.x*0.030)
	for key: String in markers:
		if key in ["car","bicycle"] or PLACES.has(key): continue
		_stamp("swatch",world_to_map(markers[key]),8.0,Color("e8c46a"))
	var stride := 0.0
	for index: int in range(1,route.size()):
		stride += route[index].distance_to(route[index-1])
		if stride < world_radius*0.035: continue
		stride = 0.0
		_stamp("swatch",world_to_map(route[index]),7.0,Color("d4472c"))
	for key: String in PLACES:
		if markers.has(key): _pin(world_to_map(markers[key]),"pin_amber",20.0)
	if markers.has("bicycle"): _stamp("icon_bike",world_to_map(markers["bicycle"]),30.0)
	if markers.has("car"): _stamp("icon_car",world_to_map(markers["car"]),26.0)
	if has_target: _pin(world_to_map(target_position),"pin_red",27.0)
	if has_waypoint: _pin(world_to_map(waypoint_position),"pin_teal",27.0)
	draw_set_transform(world_to_map(player_position),facing,Vector2.ONE)
	draw_texture_rect(Art.ui("me"),Rect2(-14,-14,28,28),false)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

## 人面向哪邊，羅盤針就轉哪邊。北在上。
var facing := 0.0

func _stamp(id: String, at: Vector2, side: float, tone: Color = Color.WHITE) -> void:
	draw_texture_rect(Art.ui(id),Rect2(at-Vector2.ONE*side*0.5,Vector2.ONE*side),false,tone)

## 圖釘：針尖就是目的地。
func _pin(at: Vector2, id: String, wide: float) -> void:
	var art := Art.ui(id)
	var tall := wide*art.get_height()/art.get_width()
	draw_texture_rect(art,Rect2(at-Vector2(wide*0.5,tall),Vector2(wide,tall)),false)

func _name(at: Vector2, text: String, size_value: float) -> void:
	text = tr(text)
	var font_size := clampi(roundi(size_value),12,17)
	var width := map_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var base := at+Vector2(-width*0.5,-9)
	base.x = clampf(base.x,_area().position.x+3,_area().end.x-width-3)
	draw_string_outline(map_font,base,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,5,Color("fbf1da",0.92))
	draw_string(map_font,base,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("3a2416"))
