class_name ObjectiveBeacon
extends Node3D
## 目標自己會亮，不在地上畫圈、不在頭上放箭頭。
## 有人或有東西：頭上像有一盞路燈照著他，輪廓留一條細邊。只是一個路口：擺一支夜間施工警示燈，遠遠看得到在閃。

const Glow = preload("res://scripts/world/target_glow.gd")
const LAMP := "res://assets/models/r14/route_cone.glb"

var target_position := Vector3.ZERO
var has_target: bool = false
var distance_to_player: float = INF
var subject: Node3D
var _player: Node3D
var _clock: float = 0.0
var _glow: RefCounted
var _light: OmniLight3D
var _spot: SpotLight3D
var _lamp: Node3D
var _flare: MeshInstance3D


func setup(player: Node3D) -> void:
	_player = player
	name = "ObjectiveBeacon"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_glow = Glow.new()
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.24)
	_light.omni_range = 5.5
	_light.omni_attenuation = 1.3
	_light.light_specular = 0.6
	_light.shadow_enabled = false
	_light.position.y = 1.7
	add_child(_light)
	_spot = SpotLight3D.new()
	_spot.light_color = Color(1.0, 0.84, 0.58)
	_spot.position = Vector3(0.5, 4.6, 0.7)
	_spot.rotation = Vector3(-PI * 0.5 + 0.14, 0.62, 0.0)
	_spot.spot_range = 6.5
	_spot.spot_angle = 27.0
	_spot.spot_angle_attenuation = 1.6
	_spot.light_specular = 0.35
	_spot.shadow_enabled = false
	add_child(_spot)
	if ResourceLoader.exists(LAMP):
		_lamp = (load(LAMP) as PackedScene).instantiate() as Node3D
		add_child(_lamp)
		for mesh: Node in _lamp.find_children("*", "MeshInstance3D", true, false): mesh.set_meta("device_keep_visible", true)
	_flare = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.7, 1.7)
	_flare.mesh = quad
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shine.disable_fog = true
	shine.albedo_texture = load("res://assets/art/r16/flare.webp") as Texture2D
	_flare.material_override = shine
	_flare.position.y = 0.92
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare.set_meta("device_keep_visible", true)
	add_child(_flare)
	visible = false


## node 是那裡的人或東西；沒有就傳 null。
func set_target(point: Vector3, node: Node3D = null) -> void:
	has_target = point.is_finite()
	if not has_target: return
	target_position = Vector3(point.x, 0.0, point.z)
	subject = node
	_glow.show_on(node)


func clear_target() -> void:
	has_target = false
	subject = null
	if _glow: _glow.clear()


func _process(delta: float) -> void:
	_clock += delta
	visible = has_target and is_instance_valid(_player)
	if not visible: return
	global_position = Vector3(target_position.x, 0.05, target_position.z)
	distance_to_player = Vector2(_player.global_position.x - target_position.x, _player.global_position.z - target_position.z).length()
	var alone := not is_instance_valid(subject)
	if _lamp: _lamp.visible = alone
	# 警示燈一秒閃一下，亮得快、暗得慢。
	var beat := pow(1.0 - fposmod(_clock * 0.9, 1.0), 2.4) if alone else 0.75 + 0.25 * sin(_clock * 3.1)
	_flare.visible = alone
	(_flare.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.60, 0.20, 0.15 + 0.85 * beat)
	_light.visible = alone
	_light.light_energy = 0.35 + 1.5 * beat
	_spot.visible = not alone
	_spot.light_energy = 2.6
	_glow.set_strength(1.0)


func _exit_tree() -> void:
	if _glow: _glow.clear()
