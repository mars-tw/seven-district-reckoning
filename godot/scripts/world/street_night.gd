class_name StreetNight
extends Node3D
## 夜晚、下雨和濕地：招牌、路燈、窗戶照時間亮起來，路面把它們倒映出來，雨照時間下。
## 全部用現成的位置算，不多畫一次場景。省電畫質只留最近四盞倒影，也不下雨絲以外的特效。

const SKY := preload("res://assets/shaders/street_sky.gdshader")
const GROUND := preload("res://assets/shaders/wet_ground.gdshader")
const SIGN := preload("res://assets/shaders/shop_sign.gdshader")
const WINDOW := preload("res://assets/shaders/window_lights.gdshader")
const RAIN := preload("res://assets/shaders/rain.gdshader")
const Arcade := preload("res://scripts/world/opening_street.gd")
const ART := "res://assets/art/r16/"
const SLOTS := 8
## 招牌在圖集裡的位置（畫素，圖集 2048 × 1408）和平均顏色。
const SIGNS := {
	"price": [Rect2(99, 0, 320, 450), Color(0.75, 0.88, 1), 0.43],
	"tools": [Rect2(1276, 0, 425, 284), Color(1.0, 0.63, 0.32), 0.68],
	"stock": [Rect2(0, 478, 426, 284), Color(1.0, 0.62, 0.34), 0.65],
	"flyers": [Rect2(430, 478, 189, 284), Color(1.0, 0.72, 0.56), 0.19],
	"toys": [Rect2(623, 478, 190, 284), Color(1.0, 0.41, 0.84), 0.83],
	"menu": [Rect2(892, 478, 768, 256), Color(1.0, 0.72, 0.29), 0.66],
	"hire": [Rect2(1461, 766, 94, 123), Color(1.0, 0.70, 0.46), 0.25],
	"road": [Rect2(573, 1058, 379, 94), Color(0.23, 1.0, 0.72), 0.4],
	"parking": [Rect2(1849, 1243, 118, 74), Color(1.0, 0.4, 0.22), 0.21],
	"hotel": [Rect2(0, 0, 94, 473), Color(0.34, 0.55, 1.0), 1.0], "cram": [Rect2(423, 0, 94, 426), Color(0.73, 0.71, 1.0), 1.0], "tyre": [Rect2(521, 0, 94, 379), Color(1.0, 0.23, 0.18), 1.1],
	"noodle": [Rect2(620, 0, 94, 379), Color(1.0, 0.30, 0.04), 1.15], "clinic": [Rect2(718, 0, 94, 379), Color(0.63, 1.0, 0.85), 1.0], "clock": [Rect2(1077, 0, 94, 331), Color(0.4, 1.0, 0.56), 0.95],
	"herb": [Rect2(1175, 0, 94, 331), Color(1.0, 0.18, 0.07), 0.9], "key": [Rect2(817, 478, 71, 283), Color(1.0, 0.65, 0.06), 1.05],
	"mei": [Rect2(0, 959, 758, 94), Color(1.0, 0.66, 0.63), 1.0], "surong": [Rect2(762, 959, 758, 94), Color(1.0, 0.46, 0.09), 1.1], "claw": [Rect2(0, 1058, 568, 94), Color(1.0, 0.18, 0.64), 1.25],
	"hardware": [Rect2(956, 1058, 568, 82), Color(0.29, 0.54, 1.0), 0.9], "grocery": [Rect2(0, 1156, 568, 82), Color(1.0, 0.13, 0.05), 0.9], "pharmacy": [Rect2(573, 1156, 568, 82), Color(0.71, 1.0, 0.81), 1.0],
	"tailor": [Rect2(0, 1243, 473, 82), Color(1.0, 0.74, 0.77), 0.9], "ice": [Rect2(478, 1243, 473, 82), Color(0.43, 0.72, 1.0), 0.95], "barber": [Rect2(955, 1243, 379, 82), Color(1.0, 0.57, 0.72), 0.95],
	"led": [Rect2(164, 1330, 512, 48), Color(1.0, 0.13, 0.01), 1.8]}
const WIDE := ["grocery", "hardware", "claw", "pharmacy", "tailor", "ice", "barber"]
const TALL := ["noodle", "hotel", "clinic", "cram", "clock", "herb", "key"]
## 0 為整晚亮燈，其餘三組對應早餐、一般店舖、宵夜。燈箱和地上的倒影共用同一組值。
const HOURS := {"menu": 1, "surong": 1, "hire": 1, "mei": 2, "price": 2, "tyre": 2, "tools": 2, "led": 2, "hardware": 2, "clock": 2, "tailor": 2, "barber": 2, "clinic": 2, "cram": 2, "noodle": 3, "ice": 3}
## 街屋正面：招牌掛在哪。[正面高度, 正面深度, 側招高度, 側招深度]
const FRONTS := {"tw_arcade_shop": [3.52, 5.76, 5.55, 3.25], "tw_rowhouse": [3.62, 6.38, 7.35, 5.72]}
const GROUND_TEXTURES := ["street-asphalt", "forecourt-asphalt", "arcade-tile", "urban_asphalt", "urban_pavers", "tw_asphalt", "tw_pavers", "tex-yard"]

var host: Node3D
var level := 8
var wet := 0.0
var rain := 0.0
var night := 0.0
var lights: Array[Dictionary] = []
var _grounds: Dictionary = {}
var _slots: Array[Dictionary] = []
var _sign_material: ShaderMaterial
var _window_material: ShaderMaterial
var _sky: ShaderMaterial
var _sky_hour := -1.0
var _sky_rain := -1.0
var _pools: MultiMeshInstance3D
var _halos: MultiMeshInstance3D
var _omni: Array[OmniLight3D] = []
var _rain_node: Node3D
var _clock := 0.0
var _pick := 0.0
var _sign_count := 0
var _open := Vector4.ONE
var _front_ready := false
var _built := false
var _dirty := true
var _interior := -1.0
var _sounds: Dictionary = {}


func setup(world: Node3D) -> void:
	host = world
	name = "StreetNight"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sign_material = ShaderMaterial.new()
	_sign_material.shader = SIGN
	_sign_material.set_shader_parameter("art", load(ART + "signs.webp"))
	_sign_material.set_shader_parameter("brush", preload("res://assets/art/u10/gouache.png"))
	_window_material = ShaderMaterial.new()
	_window_material.shader = WINDOW
	_window_material.set_shader_parameter("glass", Color("33747b"))
	_window_material.set_shader_parameter("noise_map", load(ART + "noise.webp"))
	_window_material.set_shader_parameter("interiors", load(ART + "signs.webp"))
	_build_sky()


## 先讓出生點可見的店面和地面跟上時間。第一幀不用掃整張地圖。
func open_frontage() -> void:
	if _front_ready: return
	_front_ready = true
	for label: String in ["GarageForecourtAsphalt", "R6_ForecourtRoad", "ShopArcadeSidewalk", "MarketArcadePavement"]:
		var draw := host.get_node_or_null(NodePath(label)) as MeshInstance3D
		if not draw or not draw.material_override is StandardMaterial3D: continue
		var ground := _street_material(draw.material_override as StandardMaterial3D)
		if ground: draw.material_override = ground
	_hang_workshop_signs()
	_build_rain()
	for index: int in 3:
		var light := OmniLight3D.new()
		light.name = "NearLamp%d" % index
		light.omni_range = 11.0
		light.omni_attenuation = 1.2
		light.light_specular = 0.7
		light.shadow_enabled = false
		light.light_energy = 0.0
		add_child(light)
		_omni.append(light)
	for index: int in SLOTS: _slots.append({"at": -1, "weight": 0.0})
	refresh(true)


## 外圈街區都蓋好之後再收集其他路面、招牌和路燈。
func build() -> void:
	if _built: return
	_built = true
	open_frontage()
	_dress_streets(host)
	_hang_signs()
	_collect_lamps()
	_build_light_meshes()
	refresh(true)


# ---- 天空 ----
func _build_sky() -> void:
	if _sky != null: return
	var env: Environment = host.district_environment.environment
	if env.background_mode != Environment.BG_SKY or env.sky == null: return
	_sky = ShaderMaterial.new()
	_sky.shader = SKY
	_sky.set_shader_parameter("dusk", load("res://assets/art/r8/dusk-sky.webp"))
	_sky.set_shader_parameter("evening", load("res://assets/art/u14/moon-city.webp"))
	env.sky.sky_material = _sky
	# 暫停選單開著時不會進 _process，先同步當下天色。
	_light_sky()


# ---- 路面與窗戶 ----
func _dress_streets(root: Node) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if node == self or is_ancestor_of(node): continue
		var draw := node as GeometryInstance3D
		if draw.material_override is StandardMaterial3D:
			var fresh := _street_material(draw.material_override as StandardMaterial3D)
			if fresh: draw.material_override = fresh
			continue
		var mesh: Mesh = null
		if draw is MeshInstance3D: mesh = (draw as MeshInstance3D).mesh
		elif draw is MultiMeshInstance3D and (draw as MultiMeshInstance3D).multimesh: mesh = (draw as MultiMeshInstance3D).multimesh.mesh
		if mesh == null: continue
		for index: int in mesh.get_surface_count():
			var old: Material = (draw as MeshInstance3D).get_active_material(index) if draw is MeshInstance3D else mesh.surface_get_material(index)
			if not old is StandardMaterial3D: continue
			var label := (old as StandardMaterial3D).resource_name
			# 外圍街區用合批模型，沿用同一組色票。燈籠等原有的發光材質不覆寫。
			if (old as StandardMaterial3D).emission_enabled: continue
			var replacement: ShaderMaterial = _window_material if label.contains("Glazing") else preload("res://scripts/world/street_art.gd").enamel(label)
			if not replacement: continue
			if draw is MeshInstance3D: (draw as MeshInstance3D).set_surface_override_material(index, replacement)
			else: mesh.surface_set_material(index, replacement)


func _street_material(old: StandardMaterial3D) -> ShaderMaterial:
	if _grounds.has(old): return _grounds[old]
	var texture := old.albedo_texture
	if texture == null or texture.resource_path.is_empty(): return null
	var name_part := texture.resource_path.get_file().get_basename()
	if not GROUND_TEXTURES.any(func(key: String) -> bool: return name_part.begins_with(key)): return null
	var paved := name_part.contains("tile") or name_part.contains("paver")
	var fresh := ShaderMaterial.new()
	fresh.shader = GROUND
	fresh.set_shader_parameter("albedo_map", load(ART + "paver_col.webp") if paved else texture)
	fresh.set_shader_parameter("normal_map", load(ART + ("paver_nrm.webp" if paved else "asphalt_nrm.webp")))
	fresh.set_shader_parameter("noise_map", load(ART + "noise.webp"))
	fresh.set_shader_parameter("sky_map", load(ART + "night_sky.webp"))
	fresh.set_shader_parameter("sign_map", _sign_material.get_shader_parameter("art"))
	# 柏油反射天光時仍保留骨料。車店前原來的加亮倍數讓淺色通道超過 1。
	fresh.set_shader_parameter("tint", Color("b39577") if paved else old.albedo_color * Color("9fb7c9"))
	fresh.set_shader_parameter("dry_rough", 0.76 if paved else 0.81)
	fresh.set_shader_parameter("bump", 0.23 if paved else 0.27)
	fresh.set_shader_parameter("dry_gloss", 0.38 if paved else 0.23)
	fresh.set_shader_parameter("detail", level > 4)
	fresh.set_shader_parameter("tile", 0.30 if paved else 0.16)
	fresh.set_shader_parameter("puddles", 0.55 if paved else 1.0)
	fresh.set_shader_parameter("asphalt", not paved)
	fresh.set_shader_parameter("eaves", Arcade.EAVES)
	_grounds[old] = fresh
	_dirty = true
	return fresh


# ---- 招牌 ----
## 每一棟街屋掛一塊正招牌、一到兩塊側招；同一帶不會連著兩塊一樣的。
func _hang_signs() -> void:
	var tools: Dictionary = {} # 區塊 → SurfaceTool
	var order := 0
	for row: Array in _shop_fronts():
		var key: String = row[0]
		var place: Transform3D = row[1]
		var spec: Array = FRONTS[key]
		var origin := place.origin
		# 車店附近的店招和攤位固定配對，不因別區增加街屋而輪換。
		var wide: String = WIDE[order % WIDE.size()]
		var tall: String = TALL[(order * 3 + 1) % TALL.size()]
		if origin.is_equal_approx(Arcade.CORNER):
			wide = "grocery"
			tall = "key"
			_board(tools, place, "stock", Vector3(-2.5, 1.44, 2.86), 2.58, false, 0.0)
			_board(tools, place, "flyers", Vector3(2.0, 1.5, 2.86), 1.18, false, 0.0)
			_board(tools, place, "road", Vector3(4.15, 2.28, 4.98), 0.35, false, 0.0)
		elif origin.is_equal_approx(Arcade.CORNER + Vector3(0, 0, -11)):
			wide = "claw"
			tall = "hotel"
			for offset: float in [-3.46, -1.6]:
				_board(tools, place, "toys", Vector3(offset, 1.46, 2.86), 2.7, false, 0.0)
		elif origin.is_equal_approx(Vector3(-72, 0, 65)):
			wide = "surong"
			tall = "clock"
			_board(tools, place, "hire", Vector3(4.6, 1.55, 4.97), 0.67, false, 0.0)
		elif origin.is_equal_approx(Vector3(-32, 0, 65)):
			wide = "ice"
			tall = "noodle"
		elif origin.is_equal_approx(Vector3(-88, 0, 65)):
			wide = "hardware"
			tall = "herb"
		_board(tools, place, wide, Vector3(0, spec[0], spec[1]), 0.92 if key == "tw_arcade_shop" else 0.78, false, 0.0 if order % 7 != 3 else 0.6)
		_board(tools, place, tall, Vector3(4.62 if order % 2 == 0 else -4.62, spec[2], spec[3]), 3.3 if key == "tw_arcade_shop" else 4.1, true, 0.9 if order % 5 == 2 else 0.0)
		if order % 3 == 0 and key == "tw_rowhouse": _board(tools, place, TALL[(order * 5 + 4) % TALL.size()], Vector3(-4.62 if order % 2 == 0 else 4.62, spec[2] + 0.5, spec[3]), 2.9, true, 0.0)
		order += 1
	_attach_boards(tools)


func _hang_workshop_signs() -> void:
	var tools: Dictionary = {}
	# 美晴車店自己的招牌：正面一塊、轉角一塊「補胎打氣」。
	var shop := Transform3D(Basis(Vector3.UP, PI), Vector3(-54, 0, 65))
	_board(tools, shop, "mei", Vector3(3.0, 4.75, 4.24), 0.95, false, 0.0)
	_board(tools, shop, "tyre", Vector3(-7.4, 5.4, 4.75), 3.0, true, 0.0)
	_board(tools, shop, "led", Vector3(3.0, 4.05, 4.22), 0.34, false, 0.0)
	_board(tools, shop, "price", Vector3(-3.5, 1.67, 4.28), 1.64, false, 0.0)
	_board(tools, shop, "tools", Vector3(0.92, 2.1, 4.28), 1.83, false, 0.0)
	_board(tools, shop, "parking", Vector3(-7.2, 1.30, 4.42), 0.56, false, 0.0)
	var cart := Transform3D(Basis(Vector3.UP, PI), Arcade.BREAKFAST)
	_board(tools, cart, "menu", Vector3(0, 0.59, 1.28), 0.96, false, 0.0)
	_board(tools, cart, "surong", Vector3(0, 2.28, 1.48), 0.37, false, 0.0)
	cart.origin = Arcade.NOODLES
	_board(tools, cart, "noodle", Vector3(1.52, 1.48, 1.32), 2.03, false, 0.0)
	_attach_boards(tools)


func _attach_boards(tools: Dictionary) -> void:
	for block: Vector2i in tools:
		var draw := MeshInstance3D.new()
		draw.name = "Signs_%d_%d" % [block.x, block.y]
		draw.mesh = (tools[block] as SurfaceTool).commit()
		draw.material_override = _sign_material
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.set_meta("device_keep_visible", true)
		draw.visibility_range_end = 210.0
		add_child(draw)


func _shop_fronts() -> Array:
	var rows: Array = []
	for child: Node in host.get_children()+host.city_life.get_children():
		if not child is Node3D or not child.has_meta("street_kit") or child.has_meta("backdrop"): continue
		var node := child as Node3D
		if FRONTS.has(node.get_meta("street_kit")): rows.append([node.get_meta("street_kit"), node.global_transform])
	for key: String in FRONTS:
		for place: Transform3D in host.taiwan_expansion.kit_places.get(key, []): rows.append([key, place])
	return rows


## 一塊有厚度的燈箱。side 為真是掛在牆邊、跟馬路垂直的側招，兩面都看得到。
func _board(tools: Dictionary, house: Transform3D, art: String, at: Vector3, tall: float, side: bool, flicker: float) -> void:
	var row: Array = SIGNS[art]
	var region: Rect2 = row[0]
	var size := Vector2(tall * region.size.x / region.size.y, tall)
	# 街屋會被拉長縮放，招牌要維持自己的比例。
	var turn := house.basis.orthonormalized()
	var place := house * at
	if side: turn = turn * Basis(Vector3.UP, PI * 0.5)
	var block := Vector2i(floori(place.x / 100.0), floori(place.z / 100.0))
	if not tools.has(block):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[block] = fresh
	var tool: SurfaceTool = tools[block]
	var half := Vector3(size.x * 0.5, size.y * 0.5, 0.11)
	var atlas := Vector2(2048, 1408)
	var low := (region.position + Vector2(1.5, 1.5)) / atlas
	var high := (region.end - Vector2(1.5, 1.5)) / atlas
	var hours := int(HOURS.get(art, 0))
	var tone := Color(float(row[2]), flicker, 0, float(hours) / 3.0)
	_face(tool, turn, place, half, Vector3.BACK, low, high, tone)
	if side: _face(tool, turn, place, half, Vector3.FORWARD, low, high, tone)
	# 外框用圖集裡最暗的一角，四邊補起來才有厚度。
	var dark := Vector2(1700, 60) / atlas
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]: _face(tool, turn, place, half * 1.0, way, dark, dark + Vector2(0.001, 0.001), Color(0.05, 0, 0, 1))
	_sign_count += 1
	# 倒影和實燈跟燈箱共用中心、方向和圖集裁切。側招兩面都有燈。
	lights.append({
		"at": place, "tone": row[1], "hours": hours, "sign": true,
		"power": 0.62 * float(row[2]) * clampf(size.x * size.y / 2.4, 0.7, 1.7),
		"tall": half.y, "wide": half.x,
		"plane": Vector4(turn.x.x, turn.x.z, half.x, 2.0 if side else 1.0),
		"region": Vector4(low.x, low.y, high.x, high.y),
		"spill": place + turn.z * (0.0 if side else 0.84) - Vector3.UP * minf(half.y, 0.55),
		"casts": art != "led" and float(row[2]) >= 0.65
	})


func _face(tool: SurfaceTool, turn: Basis, center: Vector3, half: Vector3, way: Vector3, low: Vector2, high: Vector2, tone: Color) -> void:
	var up := Vector3.UP if absf(way.y) < 0.5 else Vector3.BACK
	var right := up.cross(way)
	var corners: Array = []
	for pair: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var local := way + right * pair.x + up * pair.y
		corners.append([center + turn * (local * half), Vector2(lerpf(low.x, high.x, pair.x * 0.5 + 0.5), lerpf(high.y, low.y, pair.y * 0.5 + 0.5))])
	for index: int in [0, 2, 1, 0, 3, 2]:
		tool.set_color(tone)
		tool.set_normal(turn * way)
		tool.set_uv(corners[index][1])
		tool.add_vertex(corners[index][0])


# ---- 路燈 ----
func _collect_lamps() -> void:
	# 攤車內側暖燈，沿用最近三盞實燈的預算。
	lights.append({"at": Arcade.NOODLES + Vector3(0, 2.18, 0), "tone": Color("ffd293"), "power": 0.75, "tall": 0.38, "wide": 0.92, "hours": 3})
	lights.append({"at": Arcade.BREAKFAST + Vector3(0, 2.18, 0), "tone": Color("ffdfb0"), "power": 0.65, "tall": 0.38, "wide": 0.92, "hours": 1})
	for node: Node in get_tree().get_nodes_in_group("street_lamps"):
		var pole := node as Node3D
		if pole and pole.is_visible_in_tree(): _lamp(pole.global_transform)
	for place: Transform3D in host.taiwan_expansion.kit_places.get("streetlight", []): _lamp(place)
	# 室內外的作業燈（第二章三處）和騎樓底下的日光燈，也照得到地上。
	for shop: Array in _shop_fronts():
		var at: Vector3 = (shop[1] as Transform3D) * Vector3(0, 2.7, 4.6)
		lights.append({"at": at, "tone": Color(1.0, 0.80, 0.52), "power": 0.30, "tall": 0.35, "wide": 1.3, "pool": 5.2})


func _lamp(place: Transform3D) -> void:
	var head := place * Vector3(0, 5.02, -0.72)
	lights.append({"at": head, "tone": Color(1.0, 0.74, 0.42), "power": 0.95, "tall": 0.35, "wide": 0.35, "pool": 9.5, "halo": 2.3})


func _build_light_meshes() -> void:
	var pools: Array = lights.filter(func(row: Dictionary) -> bool: return row.has("pool"))
	var halos: Array = lights.filter(func(row: Dictionary) -> bool: return row.has("halo"))
	_pools = _sprites("LampPools", pools, "pool.webp", false)
	_halos = _sprites("LampHalos", halos, "flare.webp", true)


func _sprites(label: String, rows: Array, art: String, facing: bool) -> MultiMeshInstance3D:
	var quad: PrimitiveMesh = QuadMesh.new() if facing else PlaneMesh.new()
	quad.set("size", Vector2.ONE)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = load(ART + art) as Texture2D
	look.disable_fog = true
	if facing:
		look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		look.billboard_keep_scale = true
	quad.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = quad
	many.instance_count = rows.size()
	for index: int in rows.size():
		var row: Dictionary = rows[index]
		var at: Vector3 = row["at"]
		var size: float = row["halo"] if facing else row["pool"]
		var basis := Basis.from_scale(Vector3(size, size, size))
		many.set_instance_transform(index, Transform3D(basis, at if facing else Vector3(at.x, 0.135, at.z)))
		many.set_instance_color(index, Color(row["tone"], 0.85 if facing else 0.50 * clampf(float(row["power"]) * 1.3, 0.3, 1.0)))
	var draw := MultiMeshInstance3D.new()
	draw.name = label
	draw.multimesh = many
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.set_meta("device_keep_visible", true)
	add_child(draw)
	return draw


# ---- 雨 ----
func start_rain(world: Node3D) -> void:
	host = world
	name = "StreetNight"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# 低負載模式只保留天空和雨，不啟用額外光源或招牌反射。
	_build_sky()
	_build_rain()


func _build_rain() -> void:
	if is_instance_valid(_rain_node): return
	_rain_node = Node3D.new()
	_rain_node.name = "Rain"
	add_child(_rain_node)
	for index: int in 3:
		var pipe := CylinderMesh.new()
		pipe.top_radius = [2.2, 4.6, 9.0][index]
		pipe.bottom_radius = pipe.top_radius
		pipe.height = [7.0, 11.0, 17.0][index]
		pipe.cap_top = false
		pipe.cap_bottom = false
		pipe.radial_segments = 20
		pipe.rings = 1
		var look := ShaderMaterial.new()
		look.shader = RAIN
		look.set_shader_parameter("streaks", load(ART + "rain.webp"))
		look.set_shader_parameter("eaves", Arcade.EAVES)
		look.set_shader_parameter("speed", [1.5, 1.15, 0.9][index])
		look.set_shader_parameter("repeat", [Vector2(5, 1.3), Vector2(7, 1.6), Vector2(10, 1.9)][index])
		var draw := MeshInstance3D.new()
		draw.mesh = pipe
		draw.material_override = look
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.set_meta("device_keep_visible", true)
		_rain_node.add_child(draw)
	_rain_node.visible = false


# ---- 每一格 ----
func _process(delta: float) -> void:
	_light_sky()
	if not is_instance_valid(_rain_node): return
	_clock += delta
	if _clock >= 0.2:
		_clock = 0.0
		if _front_ready:
			refresh()
		else:
			# 完整燈光尚未載入，或裝置只畫基本街景時，照樣依室內外更新降雨。
			var amount: float = host.street_state.rain() * (1.0 - host.chapter_field.interior)
			if not is_equal_approx(rain, amount):
				rain = amount
				RenderingServer.global_shader_parameter_set("street_rain", rain)
				_rain_node.visible = rain > 0.02
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	if _rain_node.visible: _rain_node.global_position = camera.global_position + Vector3(0, 0.6, 0)
	if not _front_ready: return
	_pick -= delta
	if _pick <= 0.0:
		_pick = 0.25
		_choose(camera)
	_blend(delta)


## 天色只看時間，街區還在蓋的時候也要對，不然讀取晚上的存檔會先看到夕陽。
func _light_sky() -> void:
	if _sky == null: return
	var hour: float = host.street_state.hour
	var rainy: float = host.street_state.rain()
	if is_equal_approx(hour, _sky_hour) and is_equal_approx(rainy, _sky_rain): return
	_sky_hour = hour
	_sky_rain = rainy
	# 太陽下山後半小時是藍調時刻，再半小時才全黑；清晨反過來。
	var after := smoothstep(17.9, 19.3, hour) if hour > 12.0 else 1.0 - smoothstep(4.7, 6.1, hour)
	var noon := smoothstep(6.4, 8.2, hour) * (1.0 - smoothstep(15.6, 17.0, hour))
	_sky.set_shader_parameter("day", noon)
	_sky.set_shader_parameter("glow", 0.94 + 0.12 * (1.0-noon) * (1.0-after))
	_sky.set_shader_parameter("night", after)
	_sky.set_shader_parameter("rain", rainy)


## 照現在的時間和天氣更新整條街。
func refresh(force: bool = false) -> void:
	if not _front_ready: return
	_light_sky()
	var street: RefCounted = host.street_state
	var hour: float = street.hour
	# 招牌陸續收燈。美晴九點打烊，宵夜攤賣到隔天一點。全天店家留下路口的方向感。
	var schedule := Vector4(1.0,
		smoothstep(5.4, 5.8, hour) * (1.0 - smoothstep(11.5, 12.0, hour)),
		smoothstep(8.1, 8.5, hour) * (1.0 - smoothstep(20.9, 21.1, hour)),
		maxf(smoothstep(16.2, 16.8, hour), 1.0 - smoothstep(0.9, 1.1, hour)))
	if force or not schedule.is_equal_approx(_open):
		_open = schedule
		_sign_material.set_shader_parameter("business", _open)
		_pick = 0.0
		_dirty = true
	var inside: float = host.chapter_field.interior
	var daylight: float = street.daylight()
	var dark := 1.0 - smoothstep(0.02, 0.42, daylight)
	# 傍晚五點半天還亮，招牌先亮起來一半。
	var early := smoothstep(16.6, 17.6, street.hour) * (1.0 - smoothstep(23.5, 24.0, street.hour)) * 0.62
	var next_night := maxf(dark, early)
	var next_wet: float = street.wetness()
	var next_rain: float = street.rain() * (1.0 - inside)
	if not force and is_equal_approx(night, next_night) and is_equal_approx(wet, next_wet) and is_equal_approx(rain, next_rain) and is_equal_approx(_interior, inside): return
	_dirty = true
	_interior = inside
	night = next_night
	wet = next_wet
	rain = next_rain
	RenderingServer.global_shader_parameter_set("street_night", night)
	RenderingServer.global_shader_parameter_set("street_wet", wet)
	RenderingServer.global_shader_parameter_set("street_rain", rain)
	var heaven := Color(0.94, 1.06, 1.21).lerp(Color(1.35, 1.25, 1.18), early).lerp(Color(0.85, 0.92, 1.15), dark)
	RenderingServer.global_shader_parameter_set("street_sky", Vector4(heaven.r, heaven.g, heaven.b, lerpf(0.95, 0.42, dark) * (1.0 - 0.35 * rain)))
	_rain_node.visible = rain > 0.02
	if not _pools: return
	var strength := night * (1.0 - inside)
	(_pools.multimesh.mesh as PrimitiveMesh).material.albedo_color = Color(1, 1, 1, strength)
	(_halos.multimesh.mesh as PrimitiveMesh).material.albedo_color = Color(1, 1, 1, strength * (1.0 + 0.42 * rain))
	_pools.visible = strength > 0.02
	_halos.visible = strength > 0.02


## 挑鏡頭前面最有用的幾盞燈給倒影用；換燈時慢慢淡入，不會一格一格跳。
func _choose(camera: Camera3D) -> void:
	var here := camera.global_position
	var ahead := -camera.global_basis.z
	var scored: Array = []
	var near: Array = []
	var nearest_sign := -1
	var best_sign := 0.0
	var actor: Vector3 = host.player.global_position + Vector3.UP
	for index: int in lights.size():
		var row: Dictionary = lights[index]
		var power := float(row["power"]) * _open[int(row.get("hours", 0))]
		if power < 0.01: continue
		var distance_sq := (row.get("spill", row["at"]) as Vector3).distance_squared_to(actor)
		if row.has("sign"):
			var rank := power / (4.0 + distance_sq)
			if distance_sq < 100.0 and row["casts"] and rank > best_sign:
				best_sign = rank
				nearest_sign = index
		elif distance_sq < 225.0 and night > 0.01:
			near.append([distance_sq, index])
		if not row.has("sign") and night <= 0.01: continue
		var offset: Vector3 = row["at"] - here
		var gap := offset.length()
		if gap > 85.0: continue
		var front := offset.dot(ahead) / maxf(gap, 0.01)
		if front < -0.25 and gap > 9.0: continue
		scored.append([power * (0.55 + maxf(0.0, front)) / (6.0 + gap), index])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var wanted: Array = []
	for row: Array in scored.slice(0, level): wanted.append(row[1])
	var used: Dictionary = {}
	for slot: Dictionary in _slots:
		slot["keep"] = slot["at"] in wanted
		if slot["keep"]: used[slot["at"]] = true
	for index: int in wanted:
		if used.has(index): continue
		for slot: Dictionary in _slots:
			if not slot["keep"] and slot["weight"] <= 0.01:
				slot["at"] = index
				slot["keep"] = true
				used[index] = true
				break
	# 從原有的三盞中留一盞給離人物近且營業中的燈箱。先退光再換位置。
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if nearest_sign >= 0: near.push_front([0.0, nearest_sign])
	for index: int in _omni.size():
		if index >= near.size():
			_omni[index].set_meta("goal", 0.0)
			continue
		var row: Dictionary = lights[near[index][1]]
		var target: Vector3 = row.get("spill", row["at"])
		if _omni[index].light_energy < 0.05 or _omni[index].global_position.distance_to(target) < 0.1:
			_omni[index].global_position = target
			_omni[index].omni_range = 7.5 if row.has("sign") else 11.0
			_omni[index].light_color = (row["tone"] as Color).lerp(Color.WHITE, 0.15 if row.has("sign") else 0.0)
			_omni[index].set_meta("is_sign", row.has("sign"))
			_omni[index].set_meta("goal", 1.6 * float(row["power"]) * _open[int(row.get("hours", 0))])
		else: _omni[index].set_meta("goal", 0.0)


func _blend(delta: float) -> void:
	var outside := (1.0 + 0.18*rain) * (1.0 - float(host.chapter_field.interior))
	var strength := night * outside
	var sign_light := lerpf(0.46, 1.0, night) * outside
	for light: OmniLight3D in _omni:
		var scale_light := sign_light if light.get_meta("is_sign", false) else strength
		light.light_energy = move_toward(light.light_energy, float(light.get_meta("goal", 0.0)) * scale_light, delta * 4.0)
	# 晴天沒有水窪，仍要留下磨亮的路面和磁磚反光。穩定後不逐幀重送燈表。
	for slot: Dictionary in _slots:
		var target := 1.0 if slot.get("keep", false) else 0.0
		if slot["weight"] != target:
			slot["weight"] = move_toward(float(slot["weight"]), target, delta * 2.6)
			_dirty = true
	if not _dirty: return
	_dirty = false
	var at := PackedVector4Array()
	var tone := PackedVector4Array()
	var planes := PackedVector4Array()
	var regions := PackedVector4Array()
	for slot: Dictionary in _slots:
		if int(slot["at"]) < 0 or float(slot["weight"]) <= 0.0:
			at.append(Vector4.ZERO)
			tone.append(Vector4.ZERO)
			planes.append(Vector4.ZERO)
			regions.append(Vector4.ZERO)
			continue
		var row: Dictionary = lights[slot["at"]]
		var place: Vector3 = row["at"]
		var gain := sign_light if row.has("sign") else strength
		at.append(Vector4(place.x, place.y, place.z, float(row["power"]) * _open[int(row.get("hours", 0))] * float(slot["weight"]) * gain * 2.1))
		tone.append(Vector4(row["tone"].r, row["tone"].g, row["tone"].b, row["tall"]))
		planes.append(row.get("plane", Vector4(0.0, 0.0, row["wide"], 0.0)))
		regions.append(row.get("region", Vector4.ZERO))
	for material: ShaderMaterial in _grounds.values():
		material.set_shader_parameter("lamp_at", at)
		material.set_shader_parameter("lamp_tone", tone)
		material.set_shader_parameter("lamp_plane", planes)
		material.set_shader_parameter("lamp_uv", regions)


func set_quality(quality: String) -> void:
	level = 4 if quality == "performance" else 6 if quality == "balanced" else 8
	for material: ShaderMaterial in _grounds.values():
		material.set_shader_parameter("detail", level > 4)
	_pick = 0.0
	_dirty = true


## 後來才蓋好的地方（第二章三處）也換成一樣的路面和窗戶。
func adopt(root: Node) -> void:
	if _built: _dress_streets(root)


func counts() -> Dictionary:
	return {"signs": _sign_count, "lights": lights.size(), "grounds": _grounds.size(), "night": night, "wet": wet, "rain": rain}


## 車店買的霓虹招牌和燈串。
func shop_decor(id: String) -> Array:
	var made: Array = []
	if id == "decor_neon":
		var tools: Dictionary = {}
		_board(tools, Transform3D(Basis(Vector3.UP, PI), Vector3(-54, 0, 65)), "tyre", Vector3(7.7, 5.2, 4.9), 3.8, true, 0.0)
		for block: Vector2i in tools:
			var draw := MeshInstance3D.new()
			draw.mesh = (tools[block] as SurfaceTool).commit()
			draw.material_override = _sign_material
			draw.set_meta("device_keep_visible", true)
			add_child(draw)
			made.append(draw)
	elif id == "decor_lanterns":
		var rows: Array = []
		for index: int in 13: rows.append({"at": Vector3(-61.5 + index * 1.25, 3.15 - 0.22 * sin(PI * index / 12.0 * 3.0) * sin(PI * index / 12.0 * 3.0), 60.35), "tone": Color(1.0, 0.72, 0.36), "power": 0.5, "halo": 0.55, "pool": 1.0})
		made.append(_sprites("ShopLanterns", rows, "flare.webp", true))
	return made
