extends RefCounted
## 街上每一個人用哪個模型、右手哪裡拿東西、衣服怎麼換色。

const DIR := "res://assets/models/r16/"
const DYE := preload("res://assets/shaders/dye.gdshader")
const JACKET := preload("res://assets/shaders/hero_jacket.gdshader")
const TEXTILES := preload("res://assets/shaders/cast_textiles.gdshader")
const SWATCHES := preload("res://assets/art/u8/swatches.png")
const RIPSTOP := preload("res://assets/art/u8/ripstop.png")
## 每具身體衣服上兩塊主要布料原本的樣子：[色相, 範圍, 最低彩度, 平均亮度]
const CLOTH := {
	"hero": [Vector4(0.625, 0.07, 0.42, 0.0385), Vector4(0.03, 0.05, 0.60, 0.178)],
	"guard": [Vector4(0.625, 0.08, 0.40, 0.026), Vector4(0.05, 0.05, 0.60, 0.20)],
	"mei": [Vector4(0.02, 0.045, 0.60, 0.068), Vector4(0.19, 0.07, 0.22, 0.072)],
	"xu": [Vector4(0.19, 0.07, 0.36, 0.076), Vector4(0.99, 0.05, 0.55, 0.12)],
	"zhou": [Vector4(0.58, 0.05, 0.42, 0.103), Vector4(0.075, 0.05, 0.40, 0.098)],
	"surong": [Vector4(0.09, 0.05, 0.62, 0.30), Vector4(0.425, 0.07, 0.40, 0.058)],
	"uncle": [Vector4(0.55, 0.07, 0.28, 0.081), Vector4(0.09, 0.05, 0.34, 0.20)],
	"girl": [Vector4(0.80, 0.14, 0.05, 0.42), Vector4(0.625, 0.06, 0.45, 0.10)]}
## 下一批人物用的對照。名字 → [身體, 第一塊布的顏色, 第二塊布的顏色, 頭髮, 身高比例]；空字串就是原本的樣子。
const CAST := {
	"collector": ["guard", "", "", "", 1.0], "runner": ["guard", "", "", "", 1.0],
	"brute": ["guard", "", "", "", 1.0], "rider": ["guard", "", "", "", 1.0], "boss": ["guard", "", "", "", 1.0],
	"hero": ["hero", "", "", "", 1.0], "mei_human": ["mei", "", "", "", 1.0],
	"guard": ["guard", "2b2e35", "b9bcc2", "", 0.985], "ch2_jiang": ["guard", "", "", "", 1.0], "ch2_liao": ["guard", "8a1c1f", "3a1012", "3a3a40", 0.97],
	"ch2_yuan": ["xu", "", "", "", 1.0], "ch2_zhou": ["zhou", "", "", "", 1.0], "zhou_human": ["zhou", "", "", "", 1.0], "ch2_surong": ["surong", "", "", "", 1.0],
	"civilian_human": ["girl", "", "", "", 1.0], "yuan_human": ["girl", "3f8f8a", "4a4038", "6b4a34", 1.03],
	"extra_uncle": ["uncle", "7a5a34", "", "", 0.99],
	"tw_person_lin": ["surong", "2f8f86", "8c4a3a", "4a3328", 0.99], "tw_person_ya": ["mei", "2d6b78", "d9c49a", "7a4a2c", 0.98], "tw_person_ting": ["zhou", "c9682a", "3d4a5c", "", 1.0],
	"tw_person_an": ["girl", "d08a3a", "3c4a3c", "", 1.02], "tw_person_juan": ["surong", "a8475f", "4a5f8a", "d8d4cc", 0.97], "tw_person_wei": ["hero", "3f6b4a", "4a4a50", "", 0.99],
	"tw_person_chun": ["uncle", "8c3b2e", "", "c9c6c0", 0.96], "tw_person_yun": ["xu", "7a4f8c", "e0b04a", "5a3a2a", 0.98],
	"evac_xia": ["surong", "2c8c8c", "2c8c8c", "2a2220", 1.0], "evac_fu": ["uncle", "8a8378", "", "d6d3cd", 0.96], "evac_hao": ["zhou", "e2a81e", "3a4a7a", "", 0.98],
	"street_a": ["uncle", "3f6f5a", "", "", 1.0], "street_b": ["girl", "b8574a", "3a3f4a", "8a5a38", 0.98], "street_c": ["zhou", "5a7a3a", "6a6258", "", 1.0], "street_d": ["xu", "38506e", "c9a24a", "", 1.0],
	"street_e": ["mei", "4a6a4a", "8a8a90", "", 1.0], "street_f": ["surong", "6a7a9a", "7a4a5a", "a8a29a", 0.98]}

## 現在用的這一批，動作由 tools/build_people_moves.py 換算上去。
## 下一批人物做好、看過說好才換：模型放回 models/r16，專案設定 seven_district/people 改成 "new"，全部一次換過去。
const OLD := {"hero": "r10/hero_human", "mei_human": "r9/mei_human", "guard": "guard_human", "civilian_human": "civilian_human", "yuan_human": "yuan_human", "zhou_human": "zhou_human",
	"collector": "u14/collector", "runner": "u14/runner", "brute": "u14/brute", "rider": "u14/rider", "boss": "u14/boss",
	"ch2_jiang": "ch2/ch2_jiang", "ch2_liao": "ch2/ch2_liao", "ch2_yuan": "ch2/ch2_yuan", "ch2_zhou": "ch2/ch2_zhou", "ch2_surong": "ch2/ch2_surong", "extra_uncle": "civilian_human",
	"evac_xia": "tw_person_lin", "evac_fu": "tw_person_chun", "evac_hao": "tw_person_ting",
	"street_a": "tw_person_chun", "street_b": "tw_person_an", "street_c": "zhou_human", "street_d": "tw_person_yun", "street_e": "tw_person_ya", "street_f": "tw_person_juan"}

static var _scenes: Dictionary = {}

# 僅套在路上行走的實例。十二套現有剪裁各有自己的身高、頭型與下襬，
# 再調肩寬和前後厚度。保留原本腳底高度、任務人物和共用場景。
const STREET_FIT := {
	"street_a": Vector2(1.08, 1.05), "street_b": Vector2(0.96, 0.95),
	"street_c": Vector2(1.03, 0.98), "street_d": Vector2(0.92, 0.94),
	"street_e": Vector2(0.98, 1.02), "street_f": Vector2(1.10, 1.06),
	"civilian_human": Vector2(0.95, 0.97), "tw_person_lin": Vector2(1.06, 1.03),
	"tw_person_ting": Vector2(0.93, 0.96), "tw_person_wei": Vector2(1.12, 1.08),
	"yuan_human": Vector2(1.01, 0.96), "ch2_surong": Vector2(1.04, 1.06)
}


static func fit_passer(model: Node3D, key: String) -> void:
	var cut: Vector2 = STREET_FIT[key]
	model.scale *= Vector3(cut.x, 1.0, cut.y)
	model.set_meta("passer", key)
	model.set_meta("stride_scale", cut.y)


static func old_cast() -> bool:
	return str(ProjectSettings.get_setting("seven_district/people", "old")) != "new" or not ResourceLoader.exists(DIR + "hero.glb")


static func _old_scene(key: String) -> PackedScene:
	var file := str(OLD.get(key, key))
	var base := load("res://assets/models/%s.glb" % file) as PackedScene
	if base == null: return null
	var model := base.instantiate() as Node3D
	model.set_meta("body", file.get_file())
	_finish_materials(model, key == "hero")
	# 車店老闆與街口聯絡人直接播片段，和由 PeopleMotion 驅動的角色共用這層動作。
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var posture := preload("res://scripts/player/district_posture.gd").new()
		posture.name = "DistrictPosture"
		skeletons[0].add_child(posture)
		posture.owner = model
		var expression := preload("res://scripts/player/district_expression.gd").new()
		expression.name = "DistrictExpression"
		skeletons[0].add_child(expression)
		expression.owner = model
	var packed := PackedScene.new()
	packed.pack(model)
	model.free()
	return packed


static func _has_color(mesh: Mesh, surface: int) -> bool:
	return mesh is ArrayMesh and ((mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0


const PORTRAIT := preload("res://assets/shaders/portrait.gdshader")
const ATELIER := preload("res://assets/shaders/atelier.gdshader")
const BRUSH := preload("res://assets/art/u10/gouache.png")


static func _finish_materials(model: Node3D, hero: bool) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for index: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if source == null: continue
			var skin := source.resource_name.ends_with("_Skin")
			var strands := source.resource_name.ends_with("_Hair") or source.resource_name == "Mei_ChinLengthBob"
			if source.resource_name.begins_with("U11Paint") or source.resource_name in ["U11hero_Fabric","U11Workwear"]:
				var portrait := ShaderMaterial.new()
				portrait.shader = ATELIER
				portrait.set_shader_parameter("is_jacket", source.resource_name == "U11hero_Fabric")
				portrait.set_shader_parameter("workwear", source.resource_name == "U11Workwear")
				portrait.set_shader_parameter("glaze", source.resource_name == "U11Paint_Sculpt")
				portrait.set_shader_parameter("brushed_hair", source.resource_name == "U11Paint_Hair")
				portrait.set_shader_parameter("yuan_skin", hero and (source.resource_name == "U11Paint_Sculpt" or mesh.name.begins_with("Pinna")))
				portrait.set_shader_parameter("paint_map", source.albedo_texture)
				mesh.set_surface_override_material(index, portrait)
			elif source.resource_name in ["U14Gasket", "U14Enamel", "U14TintedGlass"]:
				# 帽殼和面鏡用各自的漆色。只有橡膠封邊的頂點有額外染色。
				var finish := source.duplicate() as BaseMaterial3D
				finish.vertex_color_use_as_albedo = source.resource_name == "U14Gasket"
				finish.albedo_color = Color("21a7ae") if source.resource_name == "U14Enamel" else Color("172942") if source.resource_name == "U14TintedGlass" else Color.WHITE
				finish.metallic_specular = 0.22
				finish.roughness = 0.35 if source.resource_name == "U14TintedGlass" else 0.54
				mesh.set_surface_override_material(index, finish)
			elif source.resource_name == "U11Armband":
				var band := source.duplicate() as BaseMaterial3D
				band.albedo_color = Color("ffb236")
				mesh.set_surface_override_material(index, band)
			elif (skin or strands) and _has_color(mesh.mesh, index):
				var face := ShaderMaterial.new()
				face.shader = PORTRAIT
				face.set_shader_parameter("brush", BRUSH)
				face.set_shader_parameter("surface", 0 if skin else 1)
				mesh.set_surface_override_material(index, face)
			elif source.resource_name in ["BrushedLocks","DistrictTwill"] or source.resource_name == "Mei_VermilionCanvas" or (
					(source.resource_name.ends_with("_Trousers") or (not hero and source.resource_name.ends_with("_Fabric")))
					and mesh.mesh is ArrayMesh and ((mesh.mesh as ArrayMesh).surface_get_format(index) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0):
				var textile := ShaderMaterial.new()
				textile.shader = TEXTILES
				textile.set_shader_parameter("brush", BRUSH)
				textile.set_shader_parameter("swatches", SWATCHES)
				var panel := 0
				if source.resource_name == "DistrictTwill":
					panel = 1
				elif source.resource_name == "BrushedLocks":
					panel = 2
				elif source.resource_name == "Mei_VermilionCanvas":
					panel = 1 if _has_color(mesh.mesh, index) else 4
					textile.set_shader_parameter("thread", Color("b55334"))
				elif source.resource_name.ends_with("_Trousers"):
					panel = 3
				textile.set_shader_parameter("panel", panel)
				textile.set_shader_parameter("fabric_texture", source.albedo_texture if source.albedo_texture else SWATCHES)
				mesh.set_surface_override_material(index, textile)
			elif source.resource_name.ends_with("_Details"):
				# 眼白和反光織帶共用材質，壓低冷色高光，保留橘色對比。
				var details := source.duplicate() as BaseMaterial3D
				details.vertex_color_use_as_albedo = _has_color(mesh.mesh, index)
				details.albedo_color = Color("9b9086") if source.resource_name.begins_with("mei_human") else Color.WHITE
				details.roughness = 0.86
				details.metallic_specular = 0.12
				mesh.set_surface_override_material(index, details)
			elif hero and source.resource_name.ends_with("_Fabric"):
				var cloth := ShaderMaterial.new()
				cloth.shader = JACKET
				cloth.set_shader_parameter("brush", BRUSH)
				cloth.set_shader_parameter("fabric_texture", source.albedo_texture)
				cloth.set_shader_parameter("shell", RIPSTOP)
				cloth.set_shader_parameter("swatches", SWATCHES)
				mesh.set_surface_override_material(index, cloth)
			elif hero and source.resource_name.ends_with("_Shoes"):
				var shoes := source.duplicate() as BaseMaterial3D
				shoes.albedo_color = Color("696867")
				shoes.albedo_texture = null
				mesh.set_surface_override_material(index, shoes)


## 右手拿東西的位置。新身體有專用的掛點，舊身體照模型上的記號換算。
static func hand(model: Node3D) -> Node3D:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty(): return null
	var skeleton := skeletons[0] as Skeleton3D
	var bone := skeleton.find_bone("prop_r")
	var mark := model.find_child("HandToolSocket", true, false) as Node3D
	if bone < 0:
		for index: int in skeleton.get_bone_count():
			if skeleton.get_bone_name(index).to_lower() in ["hand_r", "hand.r", "right_hand", "righthand", "arm-right"]: bone = index
	if bone < 0: return null
	var socket := BoneAttachment3D.new()
	socket.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(socket)
	var holder := Node3D.new()
	socket.add_child(holder)
	if mark and skeleton.find_bone("prop_r") < 0: holder.transform = (_within(skeleton, model) * skeleton.get_bone_global_rest(bone)).affine_inverse() * _within(mark, model)
	return holder


static func _within(node: Node3D, top: Node3D) -> Transform3D:
	var result := node.transform
	var parent := node.get_parent()
	while parent is Node3D and parent != top:
		result = (parent as Node3D).transform * result
		parent = parent.get_parent()
	return result


static func known(key: String) -> bool:
	return CAST.has(key)


static func body_of(key: String) -> String:
	return str(CAST[key][0]) if CAST.has(key) else "hero"


static func paint(color: String) -> Color:
	return Color(1, 1, 1, 0) if color.is_empty() else Color(Color(color), 1.0)


## 換好衣服的人，可以重複拿來用。
static func scene(key: String) -> PackedScene:
	if _scenes.has(key): return _scenes[key]
	if not CAST.has(key): return null
	if old_cast() or str(OLD.get(key, "")).begins_with("u14/"):
		_scenes[key] = _old_scene(key)
		return _scenes[key]
	var row: Array = CAST[key]
	var base := load(DIR + str(row[0]) + ".glb") as PackedScene
	if base == null: return null
	var model := base.instantiate() as Node3D
	model.set_meta("body", row[0])
	model.scale = Vector3.ONE * float(row[4])
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for index: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if source == null: continue
			var part := source.resource_name
			if part.begins_with("outfit"):
				var cloth := dyed(mesh, index, source, str(row[0]))
				cloth.set_shader_parameter("to_a", paint(str(row[1])))
				cloth.set_shader_parameter("to_b", paint(str(row[2])))
			elif part.begins_with("hair"):
				var hair := source.duplicate() as BaseMaterial3D
				hair.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				hair.alpha_scissor_threshold = 0.42
				hair.cull_mode = BaseMaterial3D.CULL_DISABLED
				hair.metallic_specular = 0.35
				hair.roughness = 0.55
				if not str(row[3]).is_empty(): hair.albedo_color = Color(str(row[3])) * 3.2 if Color(str(row[3])).get_luminance() < 0.5 else Color(2.6, 2.55, 2.45)
				mesh.set_surface_override_material(index, hair)
			elif part.begins_with("skin"):
				var skin := source.duplicate() as BaseMaterial3D
				skin.roughness = 0.62
				skin.metallic_specular = 0.32
				skin.rim_enabled = true
				skin.rim = 0.30
				skin.rim_tint = 0.6
				mesh.set_surface_override_material(index, skin)
	var packed := PackedScene.new()
	packed.pack(model)
	model.free()
	_scenes[key] = packed
	return packed


## 工具裝上後才覆寫手指。腕骨以上仍由說話、招呼、待機等原動作帶動。
class WrenchGrip extends SkeletonModifier3D:
	# 各節相對於休息姿勢的局部旋轉向量（度），從掌指關節到指尖。
	const CURL := {
		"index": [Vector3(22, 1, -6), Vector3(38, 0, -5), Vector3(37, 0, -8)],
		"middle": [Vector3(28, -1, -4), Vector3(54, 0, -2), Vector3(46, 0, -1)],
		"ring": [Vector3(36, -3, -5), Vector3(41, 1, 0), Vector3(39, 0, -2)],
		"pinky": [Vector3(28, -5, -7), Vector3(24, 1, 3), Vector3(28, 0, 3)],
		"thumb": [Vector3(11, 1, 6), Vector3(9, -4, -9), Vector3(32, 0, 4)],
	}
	var _joints := PackedInt32Array()
	var _closed: Array[Quaternion] = []
	var _wrench: Node3D

	func fit(sk: Skeleton3D, wrench: Node3D) -> void:
		for finger: String in CURL:
			for segment: int in 3:
				var index := sk.find_bone("%s_0%d_r" % [finger, segment + 1])
				if index < 0:
					queue_free()
					return
				var turn: Vector3 = CURL[finger][segment]
				var rest := sk.get_bone_rest(index).basis.get_rotation_quaternion()
				_joints.append(index)
				_closed.append(rest * Quaternion(turn.normalized(), deg_to_rad(turn.length())))
		_wrench = wrench
		sk.add_child(self)

	func _process_modification_with_delta(_delta: float) -> void:
		if not is_instance_valid(_wrench) or not _wrench.is_inside_tree(): return
		var sk := get_skeleton()
		for i: int in _joints.size():
			sk.set_bone_pose_rotation(_joints[i], _closed[i])


## 讓人右手拿著東西（美晴的扳手）。
static func hold(model: Node3D, path: String, node_name: String) -> Node3D:
	var holder := hand(model)
	if holder == null: return null
	var tool := (load(path) as PackedScene).instantiate() as Node3D
	tool.name = node_name
	if node_name == "MeiHeldWrench" and model.get_meta("street_kit", "") == "mei_human" and path == "res://assets/models/r14/wrench.glb":
		# 手柄順著掌紋斜靠在四指和拇指之間，避開小指下方的金屬環。
		var palm := Vector3(-0.02953094, 0.08623661, 0.00883761)
		var across := Vector3(0.78133055, -0.26254779, -0.56620777)
		var shaft := Vector3(0.62383890, 0.35563690, 0.69595073)
		var grip := Basis(across, shaft, across.cross(shaft)).orthonormalized().scaled(Vector3.ONE * 0.46)
		holder.transform = Transform3D(grip, palm - grip * Vector3(0.0, 0.214, 0.0))
		WrenchGrip.new().fit(holder.get_parent().get_parent() as Skeleton3D, tool)
	holder.add_child(tool)
	return tool


static func dyed(mesh: MeshInstance3D, index: int, source: BaseMaterial3D, body: String = "hero") -> ShaderMaterial:
	var old := mesh.get_surface_override_material(index) as ShaderMaterial
	if old and old.shader == DYE: return old
	var cloth := ShaderMaterial.new()
	cloth.shader = DYE
	cloth.resource_name = source.resource_name
	cloth.set_shader_parameter("albedo_map", source.albedo_texture)
	cloth.set_shader_parameter("tint", source.albedo_color)
	if source.normal_enabled and source.normal_texture: cloth.set_shader_parameter("normal_map", source.normal_texture)
	else: cloth.set_shader_parameter("normal_depth", 0.0)
	var orm: Texture2D = (source as ORMMaterial3D).orm_texture if source is ORMMaterial3D else source.roughness_texture
	if orm: cloth.set_shader_parameter("orm_map", orm)
	else:
		cloth.set_shader_parameter("rough", source.roughness)
		cloth.set_shader_parameter("metal", 0.0)
	if source.emission_enabled and source.emission_texture: cloth.set_shader_parameter("glow_map", source.emission_texture)
	cloth.set_shader_parameter("from_a", CLOTH[body][0])
	cloth.set_shader_parameter("from_b", CLOTH[body][1])
	mesh.set_surface_override_material(index, cloth)
	return cloth
