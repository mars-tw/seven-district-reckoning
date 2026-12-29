extends RefCounted
## 街上的車：車店的小廂型車和配送小貨車。車身、四個輪子、車燈光暈組成一個場景，玩家開的和路上跑的共用。

const People = preload("res://scripts/world/people.gd")
const DIR := "res://assets/models/r14/"
const LAMP := preload("res://assets/shaders/vehicle_lamp.gdshader")
const FINISH := preload("res://assets/shaders/u10_market/vehicle_finish.gdshader")
## 廂型車原本那塊烤漆的顏色：[色相, 範圍, 最低彩度, 平均亮度]
const PAINT := Vector4(0.02, 0.06, 0.45, 0.13)
const FLEET := ["van:efd5a3", "truck", "van:287e83", "van:436981", "van:b34932", "truck", "van:d99536"]
const KINDS := {
	"van": {"body": "van_body", "wheel": "van_wheel", "at": Vector3(0.715, 0.29, 1.255), "back": -1.185, "lamp": Vector3(0.562, 0.77, 1.99), "tail": Vector3(0.69, 0.98, -1.96)},
	"truck": {"body": "truck_body", "wheel": "truck_wheel", "at": Vector3(0.86, 0.38, 1.95), "back": -1.75, "lamp": Vector3(0.68, 0.90, 3.06), "tail": Vector3(0.85, 0.66, -2.77)}}
static var _scenes: Dictionary = {}


static func ready() -> bool:
	return ResourceLoader.exists(DIR + "van_body.glb")


static func pick(index: int) -> PackedScene:
	return scene(FLEET[posmod(index, FLEET.size())]) if ready() else load("res://assets/models/car.glb") as PackedScene


## look 寫成「種類」或「種類:顏色」。
static func scene(look: String) -> PackedScene:
	if _scenes.has(look): return _scenes[look]
	var kind := look.get_slice(":", 0)
	var row: Dictionary = KINDS[kind]
	var root := Node3D.new()
	root.name = kind.capitalize()
	var body := (load(DIR + str(row["body"]) + ".glb") as PackedScene).instantiate() as Node3D
	root.add_child(body)
	paint(body, look.get_slice(":", 1) if look.contains(":") else "")
	var at: Vector3 = row["at"]
	for name_text: String in ["front-left", "front-right", "back-left", "back-right"]:
		var side := 1.0 if name_text.ends_with("left") else -1.0
		var wheel := Node3D.new()
		wheel.name = "wheel-" + name_text
		wheel.position = Vector3(at.x * side, at.y, at.z if name_text.begins_with("front") else float(row["back"]))
		var tyre := (load(DIR + str(row["wheel"]) + ".glb") as PackedScene).instantiate() as Node3D
		tyre.scale.x = side
		wheel.add_child(tyre)
		root.add_child(wheel)
	for side: float in [-1.0, 1.0]:
		root.add_child(_lamp(row["lamp"] * Vector3(side, 1, 1), 0.0, Color(1.0, 0.90, 0.70), 1.25, 1.1))
		root.add_child(_lamp(row["tail"] * Vector3(side, 1, 1), PI, Color(1.0, 0.16, 0.08), 0.62, 0.9))
	var seat := Marker3D.new()
	seat.name = "DriverSeat"
	seat.position = Vector3(0.36, 0.98, 0.72)
	root.add_child(seat)
	for exit_row: Array in [["ExitLeft", Vector3(1.35, 0.1, 0.6)], ["ExitRight", Vector3(-1.35, 0.1, 0.6)]]:
		var exit := Marker3D.new()
		exit.name = exit_row[0]
		exit.position = exit_row[1]
		root.add_child(exit)
	_own(root, root)
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	_scenes[look] = packed
	return packed


static func paint(body: Node, color: String) -> void:
	for node: Node in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for index: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if source == null: continue
			if source is ORMMaterial3D:
				respray(mesh, index, source, color)


## 車店只更新實例的顏色，不改停在路邊的同款車，也不替輪胎上漆。
static func respray(mesh: MeshInstance3D, index: int, source: ORMMaterial3D, color: String) -> void:
	var coat := mesh.get_surface_override_material(index) as ShaderMaterial
	if not coat or coat.shader != FINISH or not coat.resource_local_to_scene:
		coat = finish(source)
		coat.resource_local_to_scene = true
		mesh.set_surface_override_material(index, coat)
	coat.set_shader_parameter("to_a", People.paint(color))


static func finish(source: ORMMaterial3D, tone: Color = Color.WHITE, scooter: bool = false) -> ShaderMaterial:
	var coat := ShaderMaterial.new()
	coat.shader = FINISH
	coat.resource_name = source.resource_name + "_Lacquer"
	coat.set_shader_parameter("albedo_map", source.albedo_texture)
	coat.set_shader_parameter("normal_map", source.normal_texture)
	coat.set_shader_parameter("orm_map", source.orm_texture)
	coat.set_shader_parameter("brush", preload("res://assets/art/u10/gouache.png"))
	coat.set_shader_parameter("tint", tone)
	coat.set_shader_parameter("from_a", PAINT)
	coat.set_shader_parameter("motorbike", scooter)
	coat.set_shader_parameter("roof", 1.25 if scooter else (2.76 if "truck" in source.resource_name else 1.85))
	return coat


static func _lamp(at: Vector3, turn: float, tone: Color, wide: float, power: float) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	draw.name = "Lamp"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide
	draw.mesh = quad
	var look := ShaderMaterial.new()
	look.shader = LAMP
	look.set_shader_parameter("glow", load("res://assets/art/r16/flare.webp"))
	look.set_shader_parameter("tone", tone)
	look.set_shader_parameter("power", power)
	draw.material_override = look
	draw.position = at
	draw.rotation.y = turn
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return draw


static func _own(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		if child.owner == null: child.owner = root
		if child.scene_file_path.is_empty(): _own(child, root)
