class_name Wardrobe
extends Node
## 把車店買到的東西穿到人身上、噴到車上、擺到店門口，並負責店裡看樣子的鏡頭。

const People = preload("res://scripts/world/people.gd")
const Props = preload("res://scripts/world/street_props.gd")
const DEFAULTS := {"jacket": Color("24385c"), "bag": Color("d8701e"), "car": Color("b8442c"), "bike": Color("2f7fd0"), "glow": Color("5c5c60"), "decor": Color("caa46a")}
## 佈置擺在哪：[模型, 位置, 面向]
const DECOR := {
	"decor_planters": [["street_planter", Vector3(-62.6, 0.1, 58.0), 0.0], ["street_planter", Vector3(-64.4, 0.1, 58.3), 40.0], ["street_planter", Vector3(-46.1, 0.1, 59.9), 12.0]],
	"decor_bench": [["park_bench", Vector3(-63.4, 0.1, 55.6), 90.0]],
	"decor_tea": [["park_table", Vector3(-65.8, 0.1, 57.2), 20.0]],
	"decor_crates": [["wood_crate", Vector3(-50.2, 0.1, 59.8), 8.0], ["wood_crate", Vector3(-49.3, 0.1, 60.0), -14.0], ["wood_crate", Vector3(-49.8, 0.46, 59.9), 30.0], ["parts_bulb", Vector3(-49.8, 0.82, 59.9), 10.0]]}

var host: Node3D
var purse: RefCounted
var _placed: Dictionary = {}
var _glow_light: OmniLight3D
var _glow_pool: MeshInstance3D
var _camera: Camera3D
var _fill: OmniLight3D
var _fitting: Node3D
var _hidden_visual: Node3D


func setup(world: Node3D, money: RefCounted) -> void:
	host = world
	purse = money
	name = "Wardrobe"
	process_mode = Node.PROCESS_MODE_ALWAYS
	purse.changed.connect(apply)


static func default_color(slot: String) -> Color:
	return DEFAULTS.get(slot, Color.WHITE)


func apply() -> void:
	if not is_instance_valid(host) or not is_instance_valid(host.player): return
	_dye(host.player._visual_root, purse.color("jacket"), purse.color("bag"))
	if is_instance_valid(_fitting): _dye(_fitting, purse.color("jacket"), purse.color("bag"))
	if is_instance_valid(host.car): _paint(host.car, purse.color("car"), preload("res://scripts/world/street_cars.gd").PAINT)
	if is_instance_valid(host.bicycle): _paint(host.bicycle, purse.color("bike"), Vector4(0.58, 0.08, 0.45, 0.19))
	_underglow(purse.color("glow"))
	_decorate()


## 外套是一塊布料材質，背包是帆布和背帶兩塊，各自換色；沒選顏色就是原本的樣子。
func _dye_part(mesh: MeshInstance3D, index: int, source: BaseMaterial3D, jacket: String, bag: String) -> void:
	if source.resource_name.ends_with("_Fabric"):
		var cloth := mesh.get_surface_override_material(index) as ShaderMaterial
		if cloth:
			cloth.set_shader_parameter("dye", People.paint(jacket))
			if source.resource_name == "U11hero_Fabric": return
			# 芥末黃和原來的琥珀袖標太接近。亮布配深靛，深布沿用琥珀。
			var light := not jacket.is_empty() and Color(jacket).get_luminance() >= 0.47
			cloth.set_shader_parameter("sleeve_color", Color("18344e") if light else Color("fac433"))
	elif source.resource_name == "U11Armband":
		var band := source.duplicate() as BaseMaterial3D
		band.albedo_color = Color("18344e") if not jacket.is_empty() and Color(jacket).get_luminance() >= 0.47 else Color("ffb236")
		mesh.set_surface_override_material(index, band)
	elif source.resource_name.contains("WashedCanvas") or source.resource_name.contains("ContinuousSling"):
		var strap := source.duplicate() as BaseMaterial3D
		if not bag.is_empty(): strap.albedo_color = Color(bag)
		elif source.resource_name.contains("WashedCanvas"): strap.albedo_color = default_color("bag")
		mesh.set_surface_override_material(index, strap)


## 主角的外套和背包。
func _dye(root: Node, jacket: String, bag: String) -> void:
	if not is_instance_valid(root): return
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or mesh.get_script() != null: continue
		for index: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if source and People.old_cast():
				_dye_part(mesh, index, source, jacket, bag)
				continue
			if source == null or not source.resource_name.begins_with("outfit"): continue
			var paint := People.dyed(mesh, index, source)
			paint.set_shader_parameter("to_a", People.paint(jacket))
			paint.set_shader_parameter("to_b", People.paint(bag))


func _paint(vehicle: Node, color: String, source_hue: Vector4) -> void:
	for node: Node in vehicle.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or mesh.get_script() != null: continue
		for index: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if source == null or source.albedo_texture == null: continue
			if vehicle == host.car and source is ORMMaterial3D:
				if source.resource_name in ["R14_van", "R14_truck"] and not mesh.name.to_lower().contains("wheel"):
					preload("res://scripts/world/street_cars.gd").respray(mesh, index, source, color)
				continue
			var paint := People.dyed(mesh, index, source)
			paint.set_shader_parameter("from_a", source_hue)
			paint.set_shader_parameter("to_a", People.paint(color))
			paint.set_shader_parameter("rough", 0.42 if vehicle == host.car else 0.6)


## 車底燈：一盞跟著車的燈，加上地上那一灘光。濕的路面會更亮。
func _underglow(color: String) -> void:
	if not is_instance_valid(host.car): return
	if color.is_empty():
		if is_instance_valid(_glow_light): _glow_light.visible = false
		if is_instance_valid(_glow_pool): _glow_pool.visible = false
		return
	if not is_instance_valid(_glow_light):
		_glow_light = OmniLight3D.new()
		_glow_light.name = "Underglow"
		_glow_light.position = Vector3(0, 0.25, 0)
		_glow_light.omni_range = 4.6
		_glow_light.light_energy = 1.6
		_glow_light.light_specular = 1.0
		_glow_light.shadow_enabled = false
		host.car.add_child(_glow_light)
		_glow_pool = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(4.4, 6.6)
		_glow_pool.mesh = plane
		_glow_pool.position = Vector3(0, 0.07, 0)
		_glow_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		light.albedo_texture = load("res://assets/art/r16/pool.webp") as Texture2D
		_glow_pool.material_override = light
		host.car.add_child(_glow_pool)
	_glow_light.visible = true
	_glow_pool.visible = true
	_glow_light.light_color = Color(color)
	(_glow_pool.material_override as StandardMaterial3D).albedo_color = Color(Color(color), 0.62)


func _decorate() -> void:
	for id: String in DECOR.keys() + ["decor_neon", "decor_lanterns"]:
		var wanted: bool = purse.has(id)
		if _placed.has(id):
			for node: Node3D in _placed[id]: node.visible = wanted
			continue
		if not wanted: continue
		_placed[id] = []
		if DECOR.has(id):
			for row: Array in DECOR[id]: _placed[id].append(Props.place(host, row[0], row[1], row[2]))
		elif is_instance_valid(host.night): _placed[id] = host.night.shop_decor(id)


# ---- 店裡看樣子 ----
## 進店時可能正在跑步甚至出拳。只讓同一套衣服與骨架繼續動，保留遊戲暫停時的原姿勢和計時。
func _fit(enabled: bool) -> void:
	if not enabled:
		if is_instance_valid(_hidden_visual): _hidden_visual.show()
		_hidden_visual = null
		if is_instance_valid(_fitting):
			_fitting.hide()
			_fitting.queue_free()
		_fitting = null
		return
	if is_instance_valid(_fitting) or is_instance_valid(host.player.mounted_vehicle): return
	var visual: Node3D = host.player._visual_root
	if not is_instance_valid(visual) or not visual.visible: return
	var model := People.scene("hero").instantiate() as Node3D
	model.name = "FittingHero"
	model.set_meta("fitting", true)
	model.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(model)
	model.global_position = host.player.global_position
	model.rotation.y = atan2(host.player._facing.x, host.player._facing.z)
	model.scale *= visual.scale
	var motion := PeopleMotion.attach(model, model)
	if not motion or not motion.has("idle"):
		model.hide()
		model.queue_free()
		return
	motion.move(0.0)
	_dye(model, purse.color("jacket"), purse.color("bag"))
	_hidden_visual = visual
	_hidden_visual.hide()
	_fitting = model


## 鏡頭轉到正在挑的那一樣：衣服看人，車漆看車，佈置看店門口。人偏一邊，清單在另一邊。
func preview(slot: String, portrait: bool) -> void:
	_fit(slot in ["jacket", "bag"])
	if not is_instance_valid(_camera):
		_camera = Camera3D.new()
		_camera.name = "ShopCamera"
		_camera.fov = 40.0
		_camera.far = host.player.get_camera().far
		host.add_child(_camera)
	var from := Vector3.ZERO
	var look := Vector3.ZERO
	match slot:
		"car", "glow":
			var car: Node3D = host.car
			look = car.global_position + Vector3.UP * 0.7
			from = look + car.global_basis * Vector3(3.6, 0.9, 4.9)
		"bike":
			look = host.bicycle.global_position + Vector3.UP * 0.6
			from = look + host.bicycle.global_basis * Vector3(3.1, 0.6, 0.8)
		"decor":
			look = Vector3(-55.5, 1.9, 60.0)
			from = Vector3(-55.5, 3.0, 45.0)
		_:
			var way: Vector3 = host.player._facing
			look = host.player.global_position + Vector3.UP * 0.93
			from = look + (way * 2.7 + way.cross(Vector3.UP) * 0.9) + Vector3.UP * 0.25
			if slot == "bag": from = look - way * 2.6 - way.cross(Vector3.UP) * 1.05 + Vector3.UP * 0.3
	# 直拿時畫面只剩上面三分之一，鏡頭放寬一點，頭才不會被切掉。
	_camera.fov = 62.0 if portrait else 40.0
	if portrait: from = look+(from-look)*1.3
	from = _clear_view(look, from)
	_camera.global_position = from
	_camera.look_at(look)
	# 清單佔右半邊（直拿時佔下半邊），主角往空的那邊移。
	var far := from.distance_to(look)
	if portrait: _camera.v_offset = -far * 0.40
	else: _camera.h_offset = far * 0.30
	if portrait: _camera.h_offset = 0.0
	else: _camera.v_offset = 0.0
	_camera.make_current()
	# 開店時路燈可能還沒載入。柔光只跟著試穿鏡頭，不改街上的光源。
	if not is_instance_valid(_fill):
		_fill = OmniLight3D.new()
		_fill.name = "FittingLight"
		_fill.omni_range = 3.5
		_fill.light_specular = 0.12
		_fill.light_color = Color("fff3e6")
		_camera.add_child(_fill)
	_fill.visible = slot in ["jacket", "bag"]
	if _fill.visible:
		_fill.light_energy = lerpf(0.92, 0.42, host.street_state.daylight())
		_fill.global_position = look + (from - look).normalized() * 1.4 + Vector3.UP * 0.85


## 後面是牆的話，鏡頭往前靠。
func _clear_view(look: Vector3, from: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(look, from, 1)
	query.exclude = [host.player.get_rid(), host.car.get_rid(), host.bicycle.get_rid()]
	var hit: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(query)
	return from if hit.is_empty() else look.lerp(hit["position"], 0.9)


func end_preview() -> void:
	_fit(false)
	if not is_instance_valid(_camera): return
	_camera.queue_free()
	_camera = null
	_fill = null
	if is_instance_valid(host) and is_instance_valid(host.player): host.player.get_camera().make_current()
