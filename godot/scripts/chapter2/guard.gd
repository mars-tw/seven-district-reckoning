extends SevenGuard
## 會被看見的視線：沒進到範圍內就不會追。看得到的範圍就是他手電筒照到的地方，光被牆擋住就停。

signal spotted(who: Node3D)

const RAYS := 15
var sight := 9.5
var half_angle := deg_to_rad(33.0)
var alert := 0.0
var suspicion := 0.0
var watching: Array[Node3D] = []
var calm := false
var _cone: MeshInstance3D
var _mesh: ArrayMesh
var _material: ShaderMaterial
var _lamp: OmniLight3D
var _clock := 0.0


func _ready() -> void:
	super._ready()
	detection_range = 0.0
	_mesh = ArrayMesh.new()
	_cone = MeshInstance3D.new()
	_cone.name = "SightCone"
	_cone.mesh = _mesh
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.set_meta("device_keep_visible", true)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://assets/shaders/torch_light.gdshader")
	_material.set_shader_parameter("noise_map", load("res://assets/art/r16/noise.webp"))
	_cone.material_override = _material
	add_child(_cone)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.90, 0.68)
	_lamp.omni_range = 5.0
	_lamp.light_energy = 0.0
	_lamp.shadow_enabled = false
	add_child(_lamp)
	calm_pose = "torch"


func facing() -> Vector3:
	var forward: Vector3 = _visual.global_basis.z if is_instance_valid(_visual) else global_basis.z
	forward.y = 0.0
	return forward.normalized()


func sees(who: Node3D) -> bool:
	if calm or health <= 0.0 or not is_instance_valid(who): return false
	var offset := who.global_position - global_position
	if absf(offset.y) > 2.5: return false
	offset.y = 0.0
	var distance := offset.length()
	if distance > sight: return false
	if distance > 1.1 and facing().dot(offset / distance) < cos(half_angle): return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.55, who.global_position + Vector3.UP * 1.25, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## 接近時看得到自己被注意：0.7 秒內離開範圍就沒事。
func _update_ai(delta: float) -> void:
	alert = maxf(0.0, alert - delta)
	var player_seen: bool = is_instance_valid(target) and target.health > 0.0 and not is_instance_valid(target.mounted_vehicle) and sees(target)
	if player_seen:
		suspicion = minf(1.0, suspicion + delta / 0.7)
		if suspicion >= 1.0:
			if alert <= 0.0: spotted.emit(target)
			alert = 8.0
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.8)
	detection_range = 16.0 if alert > 0.0 else 0.0
	if suspicion > 0.15 and alert <= 0.0:
		# 停下來看，不是繼續走；玩家有時間反應。
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		_play_animation("idle")
	else:
		super._update_ai(delta)


func apply_hit(hit_id: String, source_id: String, damage: float) -> void:
	super.apply_hit(hit_id, source_id, damage)
	if health > 0.0:
		alert = 8.0
		suspicion = 1.0
	elif _cone: _cone.visible = false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_clock += delta
	if _clock < 0.1 or not _cone: return
	_clock = 0.0
	_cone.visible = health > 0.0 and not calm and is_instance_valid(target) and target.global_position.distance_squared_to(global_position) < 1600.0
	_lamp.light_energy = 0.9 if _cone.visible else 0.0
	_lamp.position = facing() * 3.2 + Vector3.UP * 0.8
	if _cone.visible: _draw_cone()


func _draw_cone() -> void:
	var space := get_world_3d().direct_space_state
	var forward := facing()
	var base := atan2(forward.x, forward.z)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	# 起疑的時候手電筒打亮、直直照過來。
	_material.set_shader_parameter("power", 1.0 + 1.1 * (1.0 if alert > 0.0 else suspicion))
	var rim: Array[Vector3] = []
	for index: int in RAYS + 1:
		var angle := base - half_angle + half_angle * 2.0 * index / RAYS
		var direction := Vector3(sin(angle), 0, cos(angle))
		var start := global_position + Vector3.UP * 1.3
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + direction * sight, 1))
		var length: float = sight if hit.is_empty() else start.distance_to(hit["position"])
		rim.append(direction * length)
	for index: int in RAYS:
		points.append_array([Vector3(0, 0.17, 0), rim[index] + Vector3.UP * 0.17, rim[index + 1] + Vector3.UP * 0.17])
		uvs.append_array([Vector2(0, (index + 0.5) / RAYS), Vector2(rim[index].length() / sight, float(index) / RAYS), Vector2(rim[index + 1].length() / sight, float(index + 1) / RAYS)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cone.global_rotation = Vector3.ZERO
