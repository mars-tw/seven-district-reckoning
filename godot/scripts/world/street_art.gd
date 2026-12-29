extends RefCounted
## R5 surface treatment of the existing licensed Blender kit. No collision/mesh replacement.
const PATH := "res://assets/art/r5/"
const WASH := preload("res://assets/shaders/u10_market/wash.gdshader")
const BRUSH := preload("res://assets/art/u10/gouache.png")
const PLASTER := preload("res://assets/art/r7/warm-plaster.webp")
const CERAMIC := preload("res://assets/art/r5/ceramic-tile.webp")
# 原模型部位 → 色票、反光強度。沿用貼圖，不在每個 instance 重建材質。
const FINISHES := {
	"PaintedCream": ["f2ca88", 0.14], "TiledMasonry": ["d6b585", 0.21],
	"UrbanPaleConcrete": ["c0c5b9", 0.13], "UrbanStone": ["dec39a", 0.28],
	"UrbanAnodizedMetal": ["346370", 0.55], "UrbanRecess": ["28404d", 0.19],
	"WovenAwning": ["ce5434", 0.13], "FictionalShopAccent": ["237679", 0.29],
	"LeafAndProduce": ["b1bb38", 0.25], "GalvanizedMetal": ["527a80", 0.49],
	"CharcoalRecess": ["303849", 0.19], "Workshop_Gunmetal": ["286068", 0.51],
	"Workshop_WarmOak": ["d2884a", 0.24], "Workshop_Ochre": ["ecac42", 0.34],
	"Tool_BrushedSteel": ["a4bab0", 0.57], "Tool_Vermilion": ["cc4931", 0.37],
	"R8_Terracotta": ["b75332", 0.16], "R8_OliveLeaves": ["769443", 0.14]
}
static var _paints: Dictionary = {}


static func enamel(part: String, palette: int = 0) -> ShaderMaterial:
	if not FINISHES.has(part): return null
	var swatch: Array = FINISHES[part]
	var pigment := Color(swatch[0])
	if part == "WovenAwning":
		pigment = [Color("c94c34"), Color("16767c"), Color("de8d34")][palette]
	elif part == "FictionalShopAccent":
		pigment = [Color("20696d"), Color("ae3e2e"), Color("cf7332")][palette]
	elif part == "TiledMasonry":
		pigment = [Color("d6b585"), Color("99b6ad"), Color("e0ad83")][palette]
	var code := part + pigment.to_html(false)
	if _paints.has(code): return _paints[code]
	var look := ShaderMaterial.new()
	look.shader = WASH
	look.resource_name = "Wash_" + part
	look.set_shader_parameter("pigment", pigment)
	look.set_shader_parameter("gloss", float(swatch[1]))
	look.set_shader_parameter("brush", BRUSH)
	var tiles := part == "UrbanStone" or part == "TiledMasonry"
	look.set_shader_parameter("surface", CERAMIC if tiles else PLASTER)
	look.set_shader_parameter("tex_scale", 0.13 if tiles else 0.22)
	look.set_shader_parameter("grain", 0.78 if tiles else 0.32)
	_paints[code] = look
	return look


static func dress_front(model: Node3D, palette: int = 0) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh: continue
		for i: int in mesh.mesh.get_surface_count():
			var old := mesh.get_active_material(i)
			if not old: continue
			var color := enamel(old.resource_name, palette)
			if color: mesh.set_surface_override_material(i, color)

static func surface(id: String, scale_value: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = "R5_" + id
	mat.albedo_texture = load(PATH + id + ".webp") as Texture2D
	mat.roughness = 0.86
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if scale_value > 0.0:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * scale_value
	return mat

static func dress_building(model: Node3D, shop: bool) -> void:
	dress_front(model)
	var glass: ShaderMaterial
	if shop:
		glass = ShaderMaterial.new()
		glass.shader = preload("res://assets/art/r5/workshop_glass.gdshader")
		glass.set_shader_parameter("window_texture",load(PATH + "workshop-window.webp"))
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var old := mesh.get_active_material(i) as StandardMaterial3D
			if not old: continue
			var key := old.resource_name
			if shop and "Glazing" in key:
				mesh.set_surface_override_material(i, glass)
			elif "Glazing" in key:
				var muted := old.duplicate() as StandardMaterial3D
				muted.albedo_color = Color("869394")
				muted.roughness = 0.52
				muted.metallic = 0.16
				mesh.set_surface_override_material(i, muted)

static func decal(host: Node3D, id: String, position_value: Vector3, size_value: Vector2) -> MeshInstance3D:
	var draw := MeshInstance3D.new()
	draw.name = "R5_" + id.replace("-", "_")
	var plane := QuadMesh.new()
	plane.size = size_value
	draw.mesh = plane
	draw.material_override = surface(id)
	draw.position = position_value
	draw.rotation.y = PI
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.set_meta("device_keep_visible", true)
	host.add_child(draw)
	return draw

static func dress_shop(host: Node3D) -> void:
	var court := MeshInstance3D.new()
	court.name = "GarageForecourtAsphalt"
	var ground := PlaneMesh.new()
	ground.size = Vector2(28,30)
	court.mesh = ground
	court.position = Vector3(-55,0.11,47)
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_texture = load("res://assets/art/r10/forecourt-asphalt.webp")
	asphalt.albedo_color = Color("e5dcd0")
	asphalt.roughness = 0.88
	asphalt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	court.material_override = asphalt
	court.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.set_meta("device_keep_visible",true)
	host.add_child(court)
	var drainage := (load("res://assets/models/r10/forecourt-detail.glb") as PackedScene).instantiate() as Node3D
	drainage.name = "GarageCurbAndDrain"
	drainage.position = Vector3(-55,0.11,60.2)
	host.add_child(drainage)
	for mesh: Node in drainage.find_children("*","MeshInstance3D",true,false): mesh.set_meta("device_keep_visible",true)
	var fixtures := (load("res://assets/models/r8/garage-life.glb") as PackedScene).instantiate() as Node3D
	fixtures.name = "GarageLifeFixtures"
	fixtures.position = Vector3(-51,0.12,61.0)
	for mesh: Node in fixtures.find_children("*","MeshInstance3D",true,false): mesh.set_meta("device_keep_visible",true)
	host.add_child(fixtures)
	dress_front(fixtures)
	# Artwork attached to the existing frontage; not a new 3D asset.
	decal(host, "shop-sign", Vector3(-49.4, 3.72, 60.94), Vector2(5.2, 1.73))
	decal(host, "rolling-shutter", Vector3(-46.7, 2.35, 60.75), Vector2(3.4, 4.5))
	var lamp := OmniLight3D.new()
	lamp.name = "R5_WorkshopPractical"
	lamp.position = Vector3(-52, 3.0, 58.8)
	lamp.light_color = Color("ffcb85")
	lamp.light_energy = 0.72
	lamp.omni_range = 7.0
	lamp.shadow_enabled = false
	host.add_child(lamp)
	var workbench := (load("res://assets/models/r10/mei-workbench.glb") as PackedScene).instantiate() as Node3D
	workbench.name = "MeiToolWorkbench"
	workbench.position = Vector3(-54,0.06,58.5)
	workbench.rotation.y = PI
	for mesh: Node in workbench.find_children("*","MeshInstance3D",true,false): mesh.set_meta("device_keep_visible",true)
	host.add_child(workbench)
	dress_front(workbench)
	var bench_shadow := preload("res://scripts/world/contact_shadow.gd").new()
	bench_shadow.name = "WorkbenchContactShadow"
	bench_shadow.position = Vector3(-54,0.17,58.5)
	bench_shadow.scale = Vector3(2.4,1,1.25)
	host.add_child(bench_shadow)
	for spec: Array in [[Vector3(-54,0,58.5),Vector3(2.4,1,1.25)],[Vector3(-49,0,60.6),Vector3(5.8,1,.75)],[Vector3(-58,0,60.6),Vector3(5.8,1,.75)]]:
		var contact := preload("res://scripts/world/contact_shadow.gd").new()
		contact.name = "GarageBaseContact"
		contact.position = spec[0]
		contact.scale = spec[1]
		host.add_child(contact)
	preload("res://scripts/world/opening_street.gd").fit(host,"bicycle",Vector3(-52.7,0.10,59.2),Vector3(1.7,1.05,0.48),PI*0.5)
