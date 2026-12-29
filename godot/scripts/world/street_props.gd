extends RefCounted
## 任務和街坊委託用的真物件：每個目標配自己的造型、擺法和底下的桌櫃。
## 目標的編號、位置、互動距離和碰撞都沒有動，舊存檔照樣讀得進來。
const DIR := "res://assets/models/r14/"
const MATERIALS := "res://assets/materials/r14/"
const GROUPS := ["shop", "base", "spots", "items", "street", "truck", "van", "bark"]
## 舊的街景名稱對到新模型；其他程式照原本的名字拿。
const ALIAS := {"tree": "r14/street_tree", "bench": "r14/park_bench", "urban_bench": "r14/park_bench", "planter": "r14/street_planter", "tw_scooter": "r14/scooter", "bat": "r14/bat", "wrench": "r14/wrench", "pulse": "r14/pulse"}
## 只在委託進行中才拿出來的東西；平常街上不會多一個沒人要的包裹。
const ON_DEMAND := ["evidence", "item", "bike_item", "bike_start", "car_start", "bike_checkpoint", "car_checkpoint", "parking", "delivery_start", "delivery", "bike_contact", "photo"]
## 編號 → [模型, 面向(度), 位移, 底座模型, 底座碰撞高]
const SETS := {
	"optional_board": ["notice_board", 78.0],
	"phone": ["phone_item", 180.0, Vector3(-0.62, 1.05, -0.82)],
	"wrench": ["wrench", 118.0, Vector3(0.04, 0.725, -0.02), "tool_cart"],
	"practice_1": ["tire_stack", -112.0], "practice_2": ["tire_stack", -124.0],
	"service_gate": ["side_gate", 0.0],
	"fake_sign": ["fake_sign", 8.0],
	"pass": ["pass_item", 10.0, Vector3(0.04, 0.72, 0.05), "reception_table", 0.70],
	"summary": ["message_pad", 0.0, Vector3(-0.16, 0.86, 0.02), "file_cabinet", 0.70],
	"mei_shop": ["shop_aframe", 164.0],
	"shift_note": ["shift_note_item", 180.0, Vector3(-0.28, 1.02, -0.02), "whiteboard", 0.70],
	"branch_console": ["switch_cabinet", 200.0],
	"equipment_1": ["server_rack", 180.0], "equipment_2": ["call_desk", 180.0], "equipment_3": ["sms_rack", 180.0],
	"record_1": ["name_folder", 186.0, Vector3(0.0, 0.70, 0.0), "reception_table", 0.68],
	"record_2": ["report_stack", 172.0, Vector3(0.0, 0.70, 0.0), "reception_table", 0.68],
	"console": ["main_switch", 180.0],
	"bat_pickup": ["bat", 76.0, Vector3(0.0, 0.36, 0.0), "wood_crate"], "pulse_pickup": ["pulse", 64.0, Vector3(0.0, 0.36, 0.0), "wood_crate"],
	"SIDE_001_sign_1": ["scam_a", 90.0], "SIDE_001_sign_2": ["scam_b", 90.0], "SIDE_001_sign_3": ["scam_c", 60.0],
	"SIDE_001_mei": ["intake_desk", 180.0], "SIDE_010_workbench": ["repair_bench", 180.0],
	"SIDE_004_yuan": ["park_table", 0.0], "SIDE_007_safe": ["delivery_table", 180.0], "SIDE_011_surong": ["delivery_table", 90.0],
	"SIDE_007_backpack": ["backpack", 20.0, Vector3(0, 0.36, 0), "wood_crate"], "SIDE_007_water": ["water_case", 0.0, Vector3(0, 0.36, 0), "wood_crate"],
	"SIDE_010_part_1": ["parts_brake", 0.0, Vector3(0, 0.36, 0), "wood_crate"], "SIDE_010_part_2": ["parts_bearing", 0.0, Vector3(0, 0.36, 0), "wood_crate"], "SIDE_010_part_3": ["parts_bulb", 90.0, Vector3(0, 0.36, 0), "wood_crate"],
	"SIDE_011_meals": ["meal_bag", 90.0, Vector3(0, 0.36, 0), "wood_crate"],
	"SIDE_012_breakfast_sign": ["breakfast_sign", 90.0], "SIDE_012_aid_box": ["aid_box", 0.0], "SIDE_012_safe_corner": ["safe_corner", 0.0],
	"ACT_006_start": ["delivery_table", 90.0]}
const KINDS := {"evidence": ["letter_item", 0.0, Vector3(0, 0.36, 0), "wood_crate"], "photo": ["photo_spot", 0.0], "bike_start": ["start_flag", 0.0], "car_start": ["start_flag", 0.0], "bike_checkpoint": ["route_cone", 0.0], "car_checkpoint": ["route_cone", 0.0], "parking": ["parking_sign", 180.0, Vector3(0, 0, 4.3)], "delivery": ["doorstep", 0.0], "bike_contact": ["doorstep", 0.0]}
## 敲壞以後怎麼倒：整片往後躺，或歪一邊。
const LYING := {"wrench": 0.63, "bat": 0.88, "pulse": 0.60}
const FALLS := ["fake_sign", "scam_a", "scam_b", "scam_c", "server_rack", "sms_rack", "notice_board"]


static func path(key: String) -> String:
	return "res://assets/models/%s.glb" % str(ALIAS.get(key, key))


static func scene(key: String) -> PackedScene:
	return load(DIR + key + ".glb") as PackedScene


static func look(id: String, kind: String = "") -> Array:
	return SETS.get(id, KINDS.get(kind, []))


## 把造型放進目標物件。底座是另外擺的，東西拿走後桌子還在。
static func dress(host: Node3D, object: StaticBody3D, kind: String = "") -> void:
	_apply(host, object, look(object.object_id, kind))


static func dress_as(host: Node3D, object: StaticBody3D, key: String, yaw: float) -> void:
	_apply(host, object, [key, yaw])


static func _apply(host: Node3D, object: StaticBody3D, row: Array) -> void:
	if row.is_empty(): return
	var pivot := Node3D.new()
	pivot.name = "Look_" + str(row[0])
	var holder := Node3D.new()
	holder.rotation.y = deg_to_rad(float(row[1]))
	if row.size() > 2: holder.position = row[2]
	pivot.add_child(holder)
	var model := scene(str(row[0])).instantiate() as Node3D
	holder.add_child(model)
	if LYING.has(row[0]): # 手上的工具平時是立著的，放在桌上要躺平。
		model.rotation.x = -PI * 0.5
		model.position.z = float(LYING[row[0]]) * 0.5
	if is_instance_valid(object.visual): object.visual.queue_free()
	object.visual = pivot
	object.add_child(pivot)
	object.falls = str(row[0]) in FALLS
	object.text_label.position.y = clampf(_height(pivot) + 0.32, 1.0, 2.7)
	if row.size() > 3:
		var stand := scene(str(row[3])).instantiate() as Node3D
		stand.name = "Stand_" + object.object_id
		host.add_child(stand)
		stand.position = object.position
		stand.position.y = 0.1
		stand.rotation.y = deg_to_rad(float(row[1]))
		object.stand = stand
		if row.size() > 4: _solid(stand, float(row[4]))
	for owner_node: Node3D in [object, object.stand]:
		if not is_instance_valid(owner_node): continue
		var shadow := preload("res://scripts/world/contact_shadow.gd").new()
		owner_node.add_child(shadow)
		shadow.position.y = 0.035
		var box := _box(owner_node)
		shadow.scale = Vector3(clampf(box.size.x, 0.35, 3.2) * 0.98, 1, clampf(box.size.z, 0.35, 2.4) * 1.45)
		if owner_node == object and is_instance_valid(object.stand): shadow.queue_free()


static func _solid(stand: Node3D, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var bounds := _box(stand)
	box.size = Vector3(bounds.size.x * 0.86, height, bounds.size.z * 0.86)
	shape.shape = box
	shape.position.y = height * 0.5
	body.add_child(shape)
	stand.add_child(body)


static func _box(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null: continue
		var local := Transform3D.IDENTITY
		var step: Node = mesh
		while step != root and step is Node3D:
			local = (step as Node3D).transform * local
			step = step.get_parent()
		var bounds := local * mesh.get_aabb()
		result = bounds if first else result.merge(bounds)
		first = false
	return result


static func _height(root: Node3D) -> float:
	var bounds := _box(root)
	return bounds.position.y + bounds.size.y


## 只擺著看的店面物件，不參與任務。
static func place(host: Node3D, key: String, where: Vector3, yaw: float) -> Node3D:
	var model := scene(key).instantiate() as Node3D
	model.position = where
	model.rotation.y = deg_to_rad(yaw)
	host.add_child(model)
	return model


## 白、芥黃、海青、薄荷、陶紅和靛藍。輪胎和坐墊本來就深，乘上去幾乎不變。
const PAINTS := [Color("fff4dc"), Color("ffb74f"), Color("56aaba"), Color("82c6a9"), Color("f16346"), Color("7293c5")]
static var _variants: Dictionary = {}
static var _enamel: Dictionary = {}


static func scooter_coat(where: Vector3) -> ShaderMaterial:
	var paint := paint_index(where)
	if not _enamel.has(paint):
		var source := load(MATERIALS + "street.tres") as ORMMaterial3D
		_enamel[paint] = preload("res://scripts/world/street_cars.gd").finish(source, PAINTS[paint], true)
	return _enamel[paint]


static func paint_index(where: Vector3) -> int:
	return posmod(int(absf(where.x) * 3.0) + int(absf(where.z) * 1.7), PAINTS.size())


## 同一套貼圖、只換整體色調的材質；畫質切換時一起開關。
static func variant(group: String, tone: Color, by_instance: bool = false) -> BaseMaterial3D:
	var key := "%s:%s:%s" % [group, tone.to_html(), by_instance]
	if not _variants.has(key):
		var material := (load(MATERIALS + group + ".tres") as BaseMaterial3D).duplicate() as BaseMaterial3D
		material.albedo_color = tone
		material.vertex_color_use_as_albedo = by_instance
		_variants[key] = material
	return _variants[key]


## 每棵樹轉個方向、高矮差一點，成排種才不會一模一樣。
static func tree_yaw(where: Vector3) -> float:
	return fposmod(where.x * 1.73 + where.z * 0.91, TAU)


## 省電畫質關掉凹凸和遮蔽貼圖，跟街景其他材質一致。
static func set_quality(quality: String) -> void:
	var materials: Array = _variants.values()
	for group: String in GROUPS: materials.append(load(MATERIALS + group + ".tres"))
	for material: BaseMaterial3D in materials:
		material.normal_enabled = quality != "performance" and material.normal_texture != null
		material.ao_enabled = quality != "performance" and material is ORMMaterial3D
