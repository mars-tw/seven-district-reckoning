class_name ArcadeVehicle
extends CharacterBody3D

signal occupancy_changed(is_occupied: bool)
signal exit_blocked(reason: String)

@export_enum("car", "bike") var type: String = "car"
@export var visual_scale: Vector3 = Vector3.ONE
@export var seat_offset: Vector3 = Vector3.ZERO

var occupied: bool = false
var driver: SevenPlayer = null
var speed_mps: float = 0.0
var acceleration_multiplier: float = 1.0
var last_exit_error: String = ""

var _visual_scene: PackedScene = null
var _visual: Node3D = null
var _spawn_transform: Transform3D
var _spawn_saved: bool = false
var _gravity: float = 20.0
var _wheels: Array[Node3D] = []
var _wheel_rotations: Dictionary = {}
var _wheel_spin: float = 0.0
var _crank: Node3D = null
var _crank_rotation: Vector3 = Vector3.ZERO
var _steer := 0.0
var _drive := 0.0
var _reverse_wait := 0.0

## 搖桿靠近中線時保留修正空間。放開把手會回正，推到底仍能在窄巷掉頭。
## 車速過快時按上下車鍵會先煞停。放開搖桿後可以重新起步，不會自動開門。
var parking := false

func _drive_input(delta: float) -> void:
	var bike := type == "bike"
	var turn := Input.get_axis("move_left", "move_right")
	var demand := Input.get_axis("move_back", "move_forward")
	var brake := Input.is_action_pressed("jump") or (InputMap.has_action("brake") and Input.is_action_pressed("brake"))
	if parking:
		brake = true
		if is_zero_approx(speed_mps) and absf(demand) < 0.05: parking = false
	var cap := (25.0 if bike else 60.0) / 3.6
	var steer_goal := turn * (0.53 + 0.47 * absf(turn))
	var rate := (9.0 if bike else 7.0) if absf(steer_goal) > absf(_steer) else 13.0
	_steer = move_toward(_steer, steer_goal, delta * rate)
	# 換方向先煞到停。再持續往後推才倒車，短暫收油不會倒退。
	if brake or absf(demand) < 0.05:
		_drive = 0.0
		_reverse_wait = 0.0
		speed_mps = move_toward(speed_mps, 0.0, (12.0 if brake else 0.7 if bike else 0.9) * delta)
	elif demand * speed_mps < 0.0:
		_drive = 0.0
		speed_mps = move_toward(speed_mps, 0.0, (6.0 + 3.0 * absf(demand)) * delta)
		if speed_mps == 0.0 and demand < 0.0: _reverse_wait = 0.16
	elif demand < 0.0 and _reverse_wait > 0.0:
		_reverse_wait = maxf(0.0, _reverse_wait - delta)
	else:
		_reverse_wait = 0.0
		_drive = move_toward(_drive, demand, delta * (8.0 if bike else 6.0))
		var acceleration := (3.0 if bike else 5.4) * acceleration_multiplier
		speed_mps = clampf(speed_mps + _drive * acceleration * delta, -cap * 0.30, cap)
	var fraction := clampf(absf(speed_mps) / cap, 0.0, 1.0)
	var turning := (1.9 if bike else 1.5) * lerpf(1.0, 0.55, fraction)
	var steering_gain := clampf(speed_mps / 2.4, -1.0, 1.0)
	# 低速單車可用腳撐著轉車頭，抵住停車時不必先倒退。換向與煞車時保持原本轉向。
	if bike and not brake and speed_mps >= 0.0 and demand >= 0.0 and absf(turn) > 0.16:
		steering_gain = maxf(steering_gain, 0.56)
	rotation.y -= _steer * turning * steering_gain * delta

func _reset_controls() -> void:
	parking = false
	_steer = 0.0
	_drive = 0.0
	_reverse_wait = 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(42.0)
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 20.0))
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "VehicleCollision"
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.55, 1.05, 1.75) if type == "bike" else Vector3(1.65, 1.30, 3.55)
	collision.shape = shape
	# 車輪最低點與車身原點同高。用碰撞盒半高落地，單車才不會沉入路面 7.5 公分。
	collision.position.y = shape.size.y * .5
	add_child(collision)
	call_deferred("capture_spawn")
	add_to_group("vehicles")
	if _visual_scene != null:
		_build_visual()

func setup_visual(scene: PackedScene) -> void:
	if scene == null:
		return
	_visual_scene = scene
	if is_inside_tree():
		_build_visual()

func _build_visual() -> void:
	if is_instance_valid(_visual):
		_visual.queue_free()
	_visual = Node3D.new()
	_visual.name = "VehicleVisual"
	_visual.scale = visual_scale
	add_child(_visual)
	_visual.add_child(_visual_scene.instantiate())
	_wheels.clear()
	_wheel_rotations.clear()
	_find_wheels(_visual)
	_crank = _find_named_node(_visual, "Crank")
	if _crank != null:
		_crank_rotation = _crank.rotation

func _find_wheels(node: Node) -> void:
	var has_geometry: bool = node is MeshInstance3D or not node.find_children("*", "MeshInstance3D", true, false).is_empty()
	if node is Node3D and str(node.name).to_lower().contains("wheel") and has_geometry:
		var wheel: Node3D = node as Node3D
		_wheels.append(wheel)
		_wheel_rotations[wheel.get_instance_id()] = wheel.rotation
		return
	for child: Node in node.get_children():
		_find_wheels(child)

func _physics_process(delta: float) -> void:
	if occupied and not is_instance_valid(driver):
		occupied = false
		driver = null
		occupancy_changed.emit(false)
	if occupied:
		_drive_input(delta)
		if InputMap.has_action("reset_vehicle") and Input.is_action_just_pressed("reset_vehicle"):
			reset()
	else:
		_reset_controls()
		speed_mps = move_toward(speed_mps, 0.0, 5.0 * delta)
	var forward: Vector3 = global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var grip := 1.0 - exp(-(18.0 if type == "bike" else 13.0) * delta)
	velocity.x = lerpf(velocity.x, forward.x * speed_mps, grip)
	velocity.z = lerpf(velocity.z, forward.z * speed_mps, grip)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = minf(velocity.y, 0.0)
	_climb_curb(delta)
	move_and_slide()
	var impact := 0.0
	for index: int in get_slide_collision_count():
		var collision: KinematicCollision3D = get_slide_collision(index)
		if absf(collision.get_normal().y) < 0.5:
			impact = maxf(impact, -forward.dot(collision.get_normal()) * signf(speed_mps))
	# 車側擦過圍牆時沿牆走，正面碰撞才煞停。由碰撞法線取一次最大值，避免逐面重複減速。
	if impact > 0.12:
		speed_mps *= 1.0 - smoothstep(0.12, 0.95, impact)
		if impact > 0.75: _drive = 0.0
	_animate_wheels(delta, _steer)
	if is_instance_valid(_visual) and type == "bike":
		_visual.rotation.z = lerpf(_visual.rotation.z, _steer * clampf(speed_mps / 6.0, -1.0, 1.0) * 0.22, 1.0 - exp(-delta * 8.0))
	if global_position.y < -20.0:
		reset()

## 幹道比旁邊的地面高四公分多，箱形碰撞會整台卡在邊緣。矮於 16 公分的邊直接開上去。
func _climb_curb(delta: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.004 or not is_on_floor() or not test_move(global_transform, motion): return
	if test_move(global_transform, Vector3.UP * 0.16): return
	var raised := global_transform.translated(Vector3.UP * 0.16)
	if test_move(raised, motion): return
	var ground := KinematicCollision3D.new()
	if test_move(raised.translated(motion), Vector3.DOWN * 0.16, ground) and ground.get_normal().y > 0.70:
		global_position.y += maxf(0.0, 0.16 + ground.get_travel().y)

func _animate_wheels(delta: float, steer: float) -> void:
	_wheel_spin += speed_mps * delta / (0.34 if type == "bike" else 0.31)
	if is_instance_valid(_crank):
		_crank.rotation.x = _crank_rotation.x + _wheel_spin * 0.6
	for wheel: Node3D in _wheels:
		if not is_instance_valid(wheel):
			continue
		var original: Vector3 = _wheel_rotations[wheel.get_instance_id()]
		wheel.rotation.x = original.x + _wheel_spin
		var wheel_name: String = str(wheel.name).to_lower()
		if wheel_name.contains("front") or wheel_name.ends_with("fl") or wheel_name.ends_with("fr"):
			wheel.rotation.y = original.y - steer * 0.35

## 踏板轉到第幾圈的哪裡（0 到 1），騎的人腳跟著踩。
func crank_phase() -> float:
	return fposmod((_wheel_spin * 0.6) / TAU, 1.0)

func lean() -> float:
	return _visual.rotation.z if is_instance_valid(_visual) else 0.0

func enter(player: SevenPlayer) -> bool:
	if occupied or not is_instance_valid(player) or is_instance_valid(player.mounted_vehicle) or player.health <= 0.0:
		return false
	if player.global_position.distance_to(global_position) > 4.0:
		return false
	driver = player
	occupied = true
	var seat: Vector3 = Vector3(0.0, 0.45, -0.15) if type == "bike" else Vector3(-0.38, 0.45, 0.2)
	if seat_offset != Vector3.ZERO:
		seat = seat_offset
	elif is_instance_valid(_visual):
		var seat_node: Node3D = _find_named_node(_visual, "RiderSeat" if type == "bike" else "DriverSeat")
		if seat_node != null:
			seat = to_local(seat_node.global_position) - player.get_seat_hip_offset()
	driver.set_mounted(self, seat, type == "bike")
	occupancy_changed.emit(true)
	return true

func exit() -> bool:
	if not occupied or not is_instance_valid(driver):
		return false
	if type == "car" and (absf(speed_mps) > 2.8 or (parking and absf(speed_mps) > 0.1)):
		parking = true
		return false
	if absf(speed_mps) > 2.8:
		last_exit_error = "先煞車，停好再下車。"
		exit_blocked.emit(last_exit_error)
		return false
	var exit_position: Vector3 = _find_safe_exit()
	if not exit_position.is_finite():
		last_exit_error = "兩邊車門都被擋住了，換個地方停。"
		exit_blocked.emit(last_exit_error)
		return false
	force_release(exit_position)
	last_exit_error = ""
	return true

func force_release(exit_position: Vector3 = Vector3(INF, INF, INF)) -> void:
	# Reserved for a validated saved position or mission checkpoint teleport.
	var former_driver: SevenPlayer = driver
	var was_occupied: bool = occupied
	driver = null
	occupied = false
	speed_mps = 0.0
	_reset_controls()
	last_exit_error = ""
	velocity = Vector3.ZERO
	if is_instance_valid(former_driver):
		former_driver.clear_mounted(exit_position if exit_position.is_finite() else former_driver.global_position)
	if was_occupied:
		occupancy_changed.emit(false)

func _find_safe_exit() -> Vector3:
	var side: float = 1.2 if type == "bike" else 1.5
	var offsets: Array[Vector3] = [Vector3(side, 0.0, 0.0), Vector3(-side, 0.0, 0.0), Vector3(side, 0.0, -1.3), Vector3(-side, 0.0, -1.3), Vector3(0.0, 0.0, -2.8)]
	var excluded: Array[RID] = [get_rid(), driver.get_rid()]
	for offset: Vector3 in offsets:
		var candidate: Vector3 = to_global(offset)
		var ground_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 2.0, candidate - Vector3.UP * 3.0)
		ground_query.collision_mask = 1
		ground_query.exclude = excluded
		var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(ground_query)
		if ground.is_empty():
			continue
		var normal: Vector3 = ground["normal"]
		if normal.y < 0.65:
			continue
		var foot: Vector3 = ground["position"]
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.40
		capsule.height = 1.85
		var body_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		body_query.shape = capsule
		body_query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.975)
		body_query.collision_mask = 3
		body_query.exclude = excluded
		var blockers: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(body_query, 4)
		if not blockers.is_empty():
			continue
		# Prevent stepping through a wall into an otherwise empty capsule position.
		var path_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, foot + Vector3.UP * 1.0)
		path_query.collision_mask = 3
		path_query.exclude = excluded
		if get_world_3d().direct_space_state.intersect_ray(path_query).is_empty():
			return foot + Vector3.UP * 0.05
	return Vector3(INF, INF, INF)

func capture_spawn() -> void:
	_spawn_transform = global_transform
	_spawn_saved = true

func reset() -> void:
	_reset_controls()
	if _spawn_saved:
		global_transform = _spawn_transform
	speed_mps = 0.0
	velocity = Vector3.ZERO
	if is_instance_valid(_visual):
		_visual.rotation.z = 0.0

func _find_named_node(node: Node, requested: String) -> Node3D:
	if node is Node3D and str(node.name) == requested:
		return node as Node3D
	for child: Node in node.get_children():
		var found: Node3D = _find_named_node(child, requested)
		if found != null:
			return found
	return null

func get_speed_kmh() -> float:
	return absf(speed_mps) * 3.6
