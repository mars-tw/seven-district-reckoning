extends Node3D
## 第二章三處地點：模型由 tools/blender/build_chapter2_sites.py 產生，碰撞盒來自同一份資料。

const MODELS := "res://assets/models/ch2/"
const ART := "res://assets/art/ch2/"
const PROPS := "res://assets/models/r14/"
## 證物、帳冊、硬碟和貨車用有材質的新模型；建築、柵欄和輪擋維持原本那批。
const DETAILED := ["ev_phone", "ev_clipboard", "ev_badge", "ev_lunch", "ev_trophy", "ev_posters", "ledger", "name_box", "hard_disk", "cctv_dvr", "truck_body", "truck_wheel"]
const DATA_PATH := "res://data/chapter_two_sites.json"
const ORIGIN := {"reception": Vector3(-190, 0, 123), "yard": Vector3(200, 0, 130), "mirror": Vector3(126, 0, -202)}
const REGIONS := {
	"reception": {"id": "ch2_reception", "name": "河堤路 26 號", "size": Vector2(48, 44), "color": "b8584a"},
	"yard": {"id": "ch2_yard", "name": "橘河轉運中心", "size": Vector2(92, 112), "color": "c56f35"},
	"mirror": {"id": "ch2_mirror", "name": "鏡城商辦", "size": Vector2(100, 104), "color": "5d8f9c"}}
## 名稱 → [貼圖, 底色, 粗糙度, 金屬]
const SURFACES := {
	"C2_Yard": ["tex-yard", "cfc6b6", 0.93, 0.0], "C2_Pavers": ["", "c9b896", 0.90, 0.0], "C2_Shutter": ["tex-shutter", "e6ece4", 0.62, 0.15],
	"C2_Corrugated": ["tex-corrugated", "e8d6c6", 0.78, 0.10], "C2_Carpet": ["tex-carpet", "e8f2f0", 0.97, 0.0], "C2_Curtain": ["tex-curtain", "f0f2f6", 0.32, 0.20],
	"C2_Wood": ["tex-wood", "f0dcc4", 0.70, 0.0], "C2_Cardboard": ["tex-cardboard", "f6ead8", 0.92, 0.0], "C2_Plaster": ["", "dcc7a2", 0.94, 0.0],
	"C2_Tile": ["", "cdc4ac", 0.55, 0.0], "C2_Trim": ["", "4a433c", 0.70, 0.10], "C2_Steel": ["", "93989a", 0.48, 0.35], "C2_Dark": ["", "26272b", 0.60, 0.10],
	"C2_Orange": ["", "d9702a", 0.62, 0.0], "C2_Teal": ["", "2d7c7c", 0.66, 0.0], "C2_Cream": ["", "ead9b4", 0.80, 0.0], "C2_Leaf": ["", "6c8a3c", 0.90, 0.0],
	"C2_Stone": ["", "8d857a", 0.88, 0.0], "C2_White": ["", "e6e4da", 0.74, 0.0], "C2_Red": ["", "b0362a", 0.66, 0.0], "C2_Gold": ["", "dba63c", 0.42, 0.40],
	"C2_Glass": ["", "8fb4bc", 0.12, 0.20], "C2_GlowWarm": ["", "ffd18a", 1.0, 0.0], "C2_GlowCool": ["", "cdf2ff", 1.0, 0.0], "C2_Paper": ["", "f2ead2", 0.95, 0.0],
	"C2_Yellow": ["", "eeb322", 0.66, 0.0], "C2_TruckPaint": ["", "ecebe2", 0.38, 0.05], "C2_TruckGlass": ["", "2c4149", 0.14, 0.30],
	"C2_ArtReception": ["sign-reception", "ffffff", 1.0, 0.0], "C2_ArtYard": ["sign-yard", "ffffff", 1.0, 0.0], "C2_ArtMirror": ["sign-mirror", "ffffff", 1.0, 0.0],
	"C2_ArtArchive": ["sign-archive", "ffffff", 1.0, 0.0], "C2_ArtCourse": ["sign-course", "ffffff", 1.0, 0.0], "C2_ArtNotice": ["sign-notice", "ffffff", 1.0, 0.0],
	"C2_ArtTruck": ["sign-truck", "ffffff", 0.45, 0.0]}

## 每處三盞補光，不開陰影：入夜後月台、大廳和門口看得清楚。[位置, 顏色, 範圍, 強度]
const LIGHTS := {
	"reception": [[Vector3(3.6, 3.3, 0), "ffd9a0", 13.0, 1.5], [Vector3(-5.6, 3.3, 0), "d6f0ff", 12.0, 1.2], [Vector3(12.5, 4.2, 1), "ffc882", 16.0, 1.6]],
	"yard": [[Vector3(-18, 6.4, 20), "ffd29a", 27.0, 2.2], [Vector3(18, 6.4, 20), "ffd29a", 27.0, 2.2], [Vector3(0, 7.0, -34), "ffe0b4", 32.0, 2.0]],
	"mirror": [[Vector3(-17, 4.2, -14), "ffd09a", 22.0, 2.0], [Vector3(4, 7.0, 14), "ffdcb0", 38.0, 2.0], [Vector3(20, 3.4, -9), "ffd6a4", 13.0, 1.5], [Vector3(29, 3.6, -20), "dcf2ff", 17.0, 0.9], [Vector3(20, 3.6, -32), "ffe6c4", 15.0, 0.9], [Vector3(40, 3.6, -34), "dcf2ff", 16.0, 0.9]]}

static var _materials: Dictionary = {}
var built := false
var bounds: Array[AABB] = []


static func material(name: String) -> StandardMaterial3D:
	if _materials.has(name): return _materials[name]
	var row: Array = SURFACES.get(name, ["", "b0aaa0", 0.8, 0.0])
	var result := StandardMaterial3D.new()
	result.resource_name = name
	result.albedo_color = Color(str(row[1]))
	result.roughness = row[2]
	result.metallic = row[3]
	result.vertex_color_use_as_albedo = true
	if not str(row[0]).is_empty():
		result.albedo_texture = load(ART + str(row[0]) + ".webp") as Texture2D
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if name == "C2_Pavers" or name == "C2_Tile" or name == "C2_Plaster":
		result.albedo_texture = _joints(name)
		result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if name.contains("Glow") or (name.contains("Art") and name != "C2_ArtTruck"):
		# 招牌是燈箱，燈片自己發光；入夜一樣看得清楚。
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		result.vertex_color_use_as_albedo = false
		if name.contains("Art"): result.albedo_color = Color(0.92, 0.90, 0.86)
	if name == "C2_Glass":
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.albedo_color.a = 0.34
		result.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[name] = result
	return result


## 鋪面、磁磚與灰泥：有接縫、每塊明暗略有不同，不是單一色塊。
static func _joints(name: String) -> ImageTexture:
	var size := 256
	var image := Image.create(size, size, true, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = name.hash() % 1000
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	var random := RandomNumberGenerator.new()
	random.seed = name.hash()
	var tone: Array[float] = []
	for index: int in 64: tone.append(random.randf_range(-0.07, 0.05))
	for y: int in size:
		for x: int in size:
			var value := 0.93 + 0.05 * noise.get_noise_2d(x, y)
			if name == "C2_Pavers":
				var row: int = y / 32
				var column: int = posmod(x + (row % 2) * 32, size) / 64
				value += tone[(row * 4 + column) % 64]
				if y % 32 < 2 or posmod(x + (row % 2) * 32, 64) < 2: value = 0.62
			elif name == "C2_Tile":
				value += tone[((y / 64) * 4 + x / 64) % 64] * 0.6
				if y % 64 < 2 or x % 64 < 2: value = 0.70
			else:
				value = 0.95 + 0.045 * noise.get_noise_2d(x * 0.8, y * 0.9) + 0.03 * noise.get_noise_2d(x * 5.0, y * 5.0)
			image.set_pixel(x, y, Color(value, value * 0.995, value * 0.98))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func dress(root: Node, keep: bool = false) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var draw := node as MeshInstance3D
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if keep: draw.set_meta("device_keep_visible", true)
		for index: int in draw.mesh.get_surface_count():
			var old := draw.mesh.surface_get_material(index)
			var name := str(old.resource_name) if old else ""
			if name.begins_with("C2_"): draw.set_surface_override_material(index, material(name))


static func model(name: String, keep: bool = true) -> Node3D:
	var node := (load((PROPS if name in DETAILED else MODELS) + name + ".glb") as PackedScene).instantiate() as Node3D
	dress(node, keep)
	return node


## 第一章結束後才建置；第一章的載入時間與記憶體不受影響。
func build() -> void:
	if built: return
	built = true
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	for name: String in ORIGIN:
		var site := model("site_" + name, true)
		site.name = "Site_" + name
		site.position = ORIGIN[name]
		add_child(site)
		# 離遠了整區不畫，三處不會同時佔用繪製額度。
		for draw: Node in site.find_children("*", "MeshInstance3D", true, false):
			(draw as MeshInstance3D).visibility_range_end = 190.0
			(draw as MeshInstance3D).visibility_range_end_margin = 12.0
		for row: Array in LIGHTS[name]:
			var light := OmniLight3D.new()
			light.position = row[0]
			light.light_color = Color(str(row[1]))
			light.omni_range = row[2]
			light.light_energy = row[3]
			light.omni_attenuation = 1.1
			light.light_specular = 0.15
			light.shadow_enabled = false
			light.distance_fade_enabled = true
			light.distance_fade_begin = 90.0
			light.distance_fade_length = 20.0
			site.add_child(light)
		var body := StaticBody3D.new()
		body.name = "Solids_" + name
		body.position = ORIGIN[name]
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		for row: Array in data["sites"][name]:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(row[1][0], row[1][1], row[1][2])
			shape.shape = box
			shape.position = Vector3(row[0][0], row[0][1], row[0][2])
			body.add_child(shape)
			if box.size.y > 1.0 and shape.position.y < 3.5: bounds.append(AABB(ORIGIN[name] + shape.position - box.size * 0.5, box.size))


	# 廣場花台裡的樹，沿用街區既有的樹種。
	for spot: Vector3 in [Vector3(6.5, 0.4, -5.2), Vector3(7.8, 0.4, -1.6), Vector3(-34, 0.5, 6), Vector3(34, 0.4, 34)]:
		var tree := (load("res://assets/models/r14/street_tree.glb") as PackedScene).instantiate() as Node3D
		add_child(tree)
		tree.position = ORIGIN["mirror"] + spot
		tree.scale = Vector3.ONE * 0.95


## 核心街區外圍有一圈只有外觀的建物；新地點落在它們的位置時，那一段就讓出來當通道。
func open_streets(game: Node3D) -> int:
	var opened := 0
	for child: Node in game.get_children():
		if not child is Node3D or not child.has_meta("backdrop"): continue
		var block: Rect2 = child.get_meta("backdrop")
		for name: String in ORIGIN:
			var size: Vector2 = REGIONS[name]["size"]
			var lot := Rect2(Vector2(ORIGIN[name].x, ORIGIN[name].z) - size * 0.5 + Vector2(3, 3), size - Vector2(6, 6))
			if child.visible and block.intersects(lot):
				child.visible = false
				opened += 1
	return opened


func regions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for name: String in REGIONS:
		var row: Dictionary = REGIONS[name]
		var center := Vector2(ORIGIN[name].x, ORIGIN[name].z)
		var half: Vector2 = row["size"] * 0.5
		result.append({"id": row["id"], "name": row["name"], "bounds": [center.x - half.x, center.y - half.y, center.x + half.x, center.y + half.y], "marker": [center.x, center.y], "color": row["color"], "kind": "chapter"})
	return result
