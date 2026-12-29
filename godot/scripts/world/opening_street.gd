extends RefCounted
const Props = preload("res://scripts/world/street_props.gd")
const Shadow = preload("res://scripts/world/contact_shadow.gd")
const MarketDay = preload("res://scripts/world/market_day.gd")

## 路口留給練習輪胎、車店委託桌與自己的裝飾。攤車正面朝街，後面留出站人的位置。
const NOODLES := Vector3(-42.8, 0.13, 59.0)
const BREAKFAST := Vector3(-69.6, 0.13, 59.75)
const FRUIT := Vector3(-33.8, 0.13, 59.47)
const CORNER := Vector3(-23.5, 0.0, 54.8)
## 地面投影範圍，順序為 x 最小、z 最小、x 最大、z 最大。供雨絲和積水共用。
const EAVES := Vector4(-29.05, 38.4, -26.10, 60.2)
const MARKET := [
	["tw_arcade_shop", CORNER, Vector3(1.08, 1.0, 1.0), -90.0],
	["tw_arcade_shop", Vector3(-23.5, 0, 43.8), Vector3(1.08, 1.09, 1.0), -90.0],
	["tw_food_stall", NOODLES, Vector3.ONE, 180.0],
	["tw_breakfast_stall", BREAKFAST, Vector3.ONE, 180.0],
	["tw_market_stall", FRUIT, Vector3.ONE, 180.0],
	["tw_market_stall", Vector3(-81.6, 0.13, 59.2), Vector3.ONE, 180.0],
]
const PARKING := [
	[Vector3(-38.9, 0.13, 58.95), 23.0], [Vector3(-37.7, 0.13, 59.1), 26.0],
	[Vector3(-36.55, 0.13, 59.15), 18.0],
	[Vector3(-30.5, 0.13, 47.8), 71.0], [Vector3(-30.4, 0.13, 46.7), 76.0],
	[Vector3(-30.4, 0.13, 45.58), 69.0], [Vector3(-30.32, 0.13, 44.43), 77.0],
	[Vector3(-30.36, 0.13, 43.28), 72.0], [Vector3(-30.50, 0.13, 42.15), 74.0],
	[Vector3(-30.42, 0.13, 41.02), 78.0],
]
## R6 assembles existing CC0 Blender assets. No replacement collision geometry.
static func fit(host: Node3D, key: String, p: Vector3, size_value: Vector3, yaw: float = 0.0) -> Node3D:
	var model: Node3D = host._place(key,p)
	if not model: return null
	var bounds: AABB = host._visual_bounds(model)
	model.scale = size_value / bounds.size
	model.rotation.y = yaw
	model.set_meta("r6_opening_scenery",true)
	for mesh: Node in model.find_children("*","MeshInstance3D",true,false):
		mesh.set_meta("device_keep_visible",true)
		if key == "tw_scooter": mesh.set_surface_override_material(0,Props.scooter_coat(p))
	if key in ["tw_arcade_shop","tw_rowhouse"]:
		load("res://scripts/world/street_art.gd").dress_front(model, posmod(int(absf(p.x)/8.0), 3))
	return model

static func dress(host: Node3D) -> bool:
	if not await _market(host): return false
	# Continuous arcade frontage replaces the visible empty west edge of the shop.
	for spec: Array in [
		["tw_arcade_shop",Vector3(-72,0,65),Vector3(16,9,8),PI],
		["tw_rowhouse",Vector3(-88,0,65),Vector3(16,12,8),PI],
		["tw_arcade_shop",Vector3(-104,0,65),Vector3(16,9,8),PI],
		["tw_rowhouse",Vector3(-32,0,65),Vector3(18,12,8),PI],
		["tw_arcade_shop",Vector3(-15,0,65),Vector3(16,9,8),PI],
		["tw_scooter",Vector3(-66,0.10,55),Vector3(0.71,1.28,1.85),0.35],
		["tw_scooter",Vector3(-47.8,0.10,57.3),Vector3(0.71,1.28,1.85),0.35],
		["tw_scooter",Vector3(-46.5,0.10,58.2),Vector3(0.71,1.28,1.85),0.35],
		["tw_scooter",Vector3(-69,0.10,54.8),Vector3(0.71,1.28,1.85),0.35],
		["tw_scooter",Vector3(-72,0.10,54.8),Vector3(0.71,1.28,1.85),0.35]]:
		fit(host,spec[0],spec[1],spec[2],spec[3])
		if not await host._startup_progress.checkpoint(): return false
	# Distant building belt: real licensed geometry, not a horizon illustration.
	for side: int in 4:
		for slot: int in 6:
			var angle: float = float(side)*PI*0.5
			var p := Vector3(-125.0+float(slot)*50.0,0,165).rotated(Vector3.UP,angle)
			var belt: Node3D = fit(host,"tw_rowhouse",p,Vector3(51,18+float(slot%3)*3,14),PI+angle)
			# 只有外觀的遠景建物；第二章的新地點蓋好後，擋在路上的那幾棟會讓開。
			if belt: belt.set_meta("backdrop",Rect2(p.x-(25.5 if side%2==0 else 7.0),p.z-(7.0 if side%2==0 else 25.5),51.0 if side%2==0 else 14.0,14.0 if side%2==0 else 51.0))
			if not await host._startup_progress.checkpoint(): return false
	# Existing asphalt and authored road-marking primitives are reused as road surfaces.
	var road := MeshInstance3D.new()
	road.name = "R6_ForecourtRoad"
	var plane := PlaneMesh.new()
	plane.size = Vector2(54,10)
	road.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/art/r7/street-asphalt.webp")
	mat.uv1_scale = Vector3(4,1,1)
	mat.albedo_color = Color("a6a09c")
	mat.roughness = 0.94
	road.material_override = mat
	road.position = Vector3(-56,0.09,39)
	host.add_child(road)
	var sidewalk := MeshInstance3D.new()
	sidewalk.name = "ShopArcadeSidewalk"
	var pavement := PlaneMesh.new()
	pavement.size = Vector2(59,3.6)
	sidewalk.mesh = pavement
	var brick := StandardMaterial3D.new()
	brick.albedo_texture = load("res://assets/art/r4/arcade-tile.webp")
	brick.uv1_scale = Vector3(4,1,1)
	brick.albedo_color = Color("b0a08a")
	brick.roughness = 0.95
	sidewalk.material_override = brick
	sidewalk.position = Vector3(-55,0.13,59.8)
	host.add_child(sidewalk)
	var corner := MeshInstance3D.new()
	corner.name = "MarketArcadePavement"
	var corner_floor := PlaneMesh.new()
	corner_floor.size = Vector2(6.8, 19.6)
	corner.mesh = corner_floor
	corner.material_override = brick
	corner.position = Vector3(-29.1, 0.13, 48.2)
	host.add_child(corner)
	for i: int in 7:
		host._ground(Vector3(-64+float(i)*1.05,0.105,39),Vector3(0.58,0.01,6),Color("ddd2b6"),false)
	# Drain grates sit along the curb rather than floating props in the play lane.
	for i: int in 18:
		host._ground(Vector3(-79+float(i)*2.4,0.10,44.1),Vector3(1.9,0.01,0.19),Color("434645"),false)
		for j: int in 5:
			host._ground(Vector3(-79.7+float(i)*2.4+float(j)*0.34,0.112,44.1),Vector3(0.035,0.01,0.18),Color("a39b86"),false)
	return true


static func _market(host: Node3D) -> bool:
	# 和外圍街區讀同一份 Blender 碰撞資料。牆身、兩根柱子分開，騎樓下面可以走。
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/taiwan_asset_manifest.json"))
	var boxes := {}
	for entry: Dictionary in source["assets"]: boxes[entry["name"]] = entry["collision_boxes"]
	host.set_meta("market_bounds", [])
	for spec: Array in MARKET:
		var key := str(spec[0])
		var model: Node3D = host._place(key, spec[1])
		var angle := deg_to_rad(float(spec[3]))
		var stretch: Vector3 = spec[2]
		model.transform = Transform3D(Basis(Vector3.UP, angle) * Basis.from_scale(stretch), spec[1])
		load("res://scripts/world/street_art.gd").dress_front(model, 1 if key == "tw_food_stall" else (2 if key == "tw_breakfast_stall" else 0))
		for shape: Array in boxes[key]:
			var center := Vector3(shape[0][0], shape[0][1], shape[0][2])
			var size := Vector3(shape[1][0], shape[1][1], shape[1][2])
			_block(host, model.transform * center, size * stretch, angle)
		if key.ends_with("_stall"): _shade(model, Vector3(3.8, 1, 3.2))
		if not await host._startup_progress.checkpoint(): return false
	for bike: Array in PARKING:
		var spot: Vector3 = bike[0]
		var angle := deg_to_rad(float(bike[1]))
		var scooter: Node3D = host._place("tw_scooter", spot)
		scooter.rotation.y = angle
		for mesh: MeshInstance3D in scooter.find_children("*", "MeshInstance3D", true, false):
			mesh.set_surface_override_material(0, Props.scooter_coat(spot))
		_block(host, spot + Vector3.UP * 0.5, Vector3(0.55, 1, 1.64), angle)
		_shade(scooter, Vector3(0.85, 1, 2.65))
		if not await host._startup_progress.checkpoint(): return false
	# 煮麵攤的外帶餐、備用飲料與騎樓巷口的植栽，均為原有烘焙模型。
	Props.place(host, "meal_bag", NOODLES + Vector3(-1.13, 1.24, -0.68), 156.0)
	Props.place(host, "meal_bag", NOODLES + Vector3(-0.78, 1.24, -0.76), -168.0)
	Props.place(host, "wood_crate", Vector3(-40.6, 0.13, 59.4), 12.0)
	Props.place(host, "water_case", Vector3(-40.6, 0.495, 59.4), 12.0)
	_block(host, Vector3(-40.6, 0.46, 59.4), Vector3(0.6, 0.66, 0.46), deg_to_rad(12.0))
	for spot: Vector3 in [Vector3(-31, 0.13, 59.4), Vector3(-28.7, 0.13, 49.4), Vector3(-73, 0.13, 59.2)]:
		var pot := Props.place(host, "street_planter", spot, spot.x * 30.0)
		_shade(pot, Vector3(1.2, 1, 1.5))
		_block(host, spot + Vector3.UP * 0.4, Vector3(0.65, 0.8, 0.65), 0.0)
	for spot: Vector3 in MarketDay.TREES:
		MarketDay.tree(host, spot)
		_block(host, spot + Vector3.UP*1.12, Vector3(0.36,2.24,0.36), 0.0)
		if not await host._startup_progress.checkpoint(): return false
	for i: int in MarketDay.BOXES.size():
		var spot: Vector3 = MarketDay.BOXES[i]
		MarketDay.cat(host, i)
		_block(host, spot + Vector3.UP*0.18, Vector3(0.60,0.36,0.46), 0.0)
		if not await host._startup_progress.checkpoint(): return false
	# 兩排老公寓的內側陽台，保留一樓店招和兩端直立燈箱。
	var lines := [Vector3(-34.78,5.99,60.46), Vector3(-28.84,9.44,60.46), Vector3(-87.53,5.99,60.46)]
	for i: int in lines.size():
		MarketDay.laundry(host, lines[i], i)
		if not await host._startup_progress.checkpoint(): return false
	return true


static func _shade(model: Node3D, size: Vector3) -> void:
	var shadow := Shadow.new()
	model.add_child(shadow)
	shadow.position.y = 0.008
	shadow.scale = size
	shadow.visibility_range_end = 38.0


static func _block(host: Node3D, center: Vector3, size: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = center
	body.rotation.y = yaw
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	host.add_child(body)
	var bounds := body.transform * AABB(-0.5 * size, size)
	host.base_obstacle_bounds.append(bounds)
	host.get_meta("market_bounds").append(bounds)


## 僅檢查這版新增的攤位和街屋，接舊存檔時不移動原本安全的玩家。
static func overlaps_market(host: Node3D, p: Vector3, margin: float = 0.5) -> bool:
	for box: AABB in host.get_meta("market_bounds", []):
		if box.grow(margin).has_point(p + Vector3.UP * 0.5): return true
	return false
