class_name TargetGlow
extends RefCounted
## 讓一個人或一件東西的輪廓亮起來。離開或換目標時，原本的樣子要完整還回去。

const SHADER := preload("res://assets/shaders/target_glow.gdshader")
var _material: ShaderMaterial
var _meshes: Array[MeshInstance3D] = []
var subject: Node3D


func _init(tone: Color = Color(1.0, 0.56, 0.14)) -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("tone", tone)


func material() -> ShaderMaterial:
	return _material


func show_on(node: Node3D) -> void:
	if node == subject and is_instance_valid(node): return
	clear()
	subject = node
	if not is_instance_valid(node): return
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := found as MeshInstance3D
		# 腳下的影子、碰撞用的板子不用亮。
		if mesh.mesh == null or mesh.get_script() != null or mesh.material_overlay != null: continue
		mesh.material_overlay = _material
		_meshes.append(mesh)


func set_strength(value: float) -> void:
	_material.set_shader_parameter("strength", value)


func clear() -> void:
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == _material: mesh.material_overlay = null
	_meshes.clear()
	subject = null
