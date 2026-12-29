extends RefCounted
## 三種網格都有自己的裁切範圍。只改近景，沒有額外的處理迴圈或動態燈。
const Props := preload("res://scripts/world/street_props.gd")
const Shadow := preload("res://scripts/world/contact_shadow.gd")
const TREES := [
	Vector3(-45.28, 0.13, 58.82), Vector3(-59.75, 0.11, 56.42),
	Vector3(-39.97, 0.13, 58.03), Vector3(-30.0, 0.13, 50.36),
	Vector3(-73.60, 0.10, 57.18), Vector3(-84.84, 0.10, 57.38),
	Vector3(-91.18, 0.10, 57.94), Vector3(-61.35, 0.11, 49.0)
]
const BOXES := [Vector3(-32.10,0.13,57.99), Vector3(-55.87,0.13,58.40)]


static func tree(host: Node3D, at: Vector3) -> void:
	var plane: Node3D = host._place("tree", at)
	plane.rotation.y = Props.tree_yaw(at)
	var scale_factor := 0.87 + 0.07 * posmod(roundi(at.x), 4)
	plane.scale = Vector3(scale_factor,scale_factor*1.07,scale_factor)
	for mesh: MeshInstance3D in plane.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = 82.0
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(i) as StandardMaterial3D
			if source and source.resource_name == "R14_leaf":
				var crown := source.duplicate() as StandardMaterial3D
				crown.albedo_color = Color("cce795") if roundi(at.x) % 2 else Color("9bdfba")
				crown.rim_enabled = true
				crown.rim = 0.21
				mesh.set_surface_override_material(i, crown)


static func model(host: Node3D, asset: String, at: Vector3, yaw: float, look: Material, distance: float) -> Node3D:
	var scene := load("res://assets/models/u10_market/" + asset + ".glb") as PackedScene
	var prop := scene.instantiate() as Node3D
	prop.position = at
	prop.rotation.y = deg_to_rad(yaw)
	host.add_child(prop)
	var meshes := prop.find_children("*","MeshInstance3D",true,false)
	if prop is MeshInstance3D: meshes.append(prop)
	for draw: MeshInstance3D in meshes:
		draw.material_override = look
		draw.visibility_range_end = distance
		draw.extra_cull_margin = 0.15
	return prop


static func cat(host: Node3D, index: int) -> void:
	var at: Vector3 = BOXES[index]
	Props.place(host, "wood_crate", at, 0.0)
	var fur := ShaderMaterial.new()
	fur.shader = preload("res://assets/shaders/u10_market/tabby.gdshader")
	fur.set_shader_parameter("fur", preload("res://assets/art/u10_market/tabby.jpg"))
	fur.set_shader_parameter("brush", preload("res://assets/art/u10/gouache.png"))
	fur.set_shader_parameter("coat", Color("ffae64") if index == 0 else Color("abb3c2"))
	fur.set_shader_parameter("phase", float(index)*2.17)
	var animal := model(host,"tabby",at+Vector3.UP*0.36,205.0 if index == 0 else 155.0,fur,31.0)
	animal.scale = Vector3.ONE * (1.02 if index == 0 else 0.88)
	var shade := Shadow.new()
	animal.add_child(shade)
	shade.position.y = 0.006
	shade.scale = Vector3(0.36,1.0,0.40)
	shade.visibility_range_end = 24.0


static func laundry(host: Node3D, at: Vector3, variant: int) -> void:
	var linen := ShaderMaterial.new()
	linen.shader = preload("res://assets/shaders/u10_market/laundry.gdshader")
	linen.set_shader_parameter("swatches", preload("res://assets/art/u8/swatches.png"))
	linen.set_shader_parameter("phase", float(variant) * 1.8)
	var tones := ["d84d32","378b82","edaf47","315276","f8e9c7"]
	var parts := ["red","teal","ochre","denim","cream"]
	for i: int in parts.size():
		linen.set_shader_parameter(parts[i], Color(tones[(i+variant)%tones.size()]))
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color("735740")
	wire.roughness = 0.59
	model(host,"clothes",at,180.0,linen,46.0)
	model(host,"clothesline",at,180.0,wire,46.0)
