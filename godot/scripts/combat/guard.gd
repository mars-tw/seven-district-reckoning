class_name SevenGuard
extends CharacterBody3D

signal defeated
signal health_changed(current: float, maximum: float)

@export var maximum_health: float = 75.0
@export var detection_range: float = 14.0
@export var chase_speed: float = 3.2
@export var patrol_speed: float = 1.6
@export var visual_scale: Vector3 = Vector3.ONE

var health: float = 75.0
var target: SevenPlayer = null
var patrol_points: Array[Vector3] = []
var state: String = "patrol"
var animations_missing: Array[String] = []

var _visual_scene: PackedScene = null
var _visual: Node3D = null
var _animation_player: AnimationPlayer = null
var motion: PeopleMotion = null
var _shove := Vector3.ZERO
var _hit_pause: float = 0.0
var _gravity: float = 20.0
var _patrol_index: int = 0
var _home: Vector3 = Vector3.ZERO
var _received_hits: Dictionary = {}
var _attack_sequence: int = 0
var _attack_clock: float = -1.0
var _attack_connected: bool = false
var _attack_visual: bool = false
var _cooldown: float = 0.0
var _stagger: float = 0.0
var _knockdown_clock: float = 0.0
var _defeated_emitted: bool = false
var _pusher: SevenPlayer
var _push_id := ""
var _fall_clock := -1.0
var _floor_damage := 0.0
const LAND_AT := 0.32 # knockback 第 10 格，骨盆落地。
const Stance = preload("res://scripts/combat/fighter_pose.gd")
# 保留章節、巡邏與存檔編號。兩個入口對手和每條第二章路線都能遇到不同招式。
const ROSTER := {
	"guard_1": "collector", "guard_2": "runner", "Chapter_a": "brute", "Chapter_b": "rider",
	"Chapter_plaza": "rider", "Chapter_lane": "runner", "Chapter_east": "brute",
	"Chapter_hall": "collector", "Chapter_corridor": "brute", "Chapter_archive": "boss",
	"Chapter_server": "rider", "Chapter_shift_a": "runner", "Chapter_shift_b": "collector"
}
# 起始格、拳頭伸到身前的格數依原始 30 fps 骨架量測。attack 取迴身後的橫掃段。
const MOVES := {
	"collector": {"size": Vector3(1.03,1.0,1.02), "clip":"attack", "from":12, "frame":25, "wind":0.30,
		"power":13.0, "reach":1.43, "cone":0.4, "step":0.66, "rest":0.51},
	"runner": {"size": Vector3(0.93,0.944,0.95), "clip":"punch", "from":0, "frame":9, "wind":0.245,
		"power":9.0, "reach":1.29, "cone":0.73, "step":0.7, "rest":0.36},
	"brute": {"size": Vector3(1.13,1.09,1.08), "clip":"hook", "from":0, "frame":10, "wind":0.5,
		"power":18.0, "reach":1.87, "cone":0.48, "step":0.22, "rest":0.60},
	"rider": {"size": Vector3(0.99,0.978,1.0), "clip":"punch", "from":0, "frame":9, "wind":0.34,
		"power":12.0, "reach":1.32, "cone":0.80, "step":1.20, "rest":0.60},
	"boss": {"size": Vector3(1.04,1.04,1.04), "clip":"attack", "from":12, "frame":25, "wind":0.56,
		"power":16.0, "reach":1.5, "cone":0.47, "step":0.79, "rest":0.46},
}
var style := "collector"
var _contact_at := 0.30
var _recover_at := 0.92
var _attack_forward := Vector3.FORWARD
var _floor_notified := false


func actor_key() -> String:
	return ROSTER.get(str(name), "collector")

func _ready() -> void:
	style = actor_key()
	health = maximum_health
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.25
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 20.0))
	_home = global_position
	var collision: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.80
	collision.shape = capsule
	collision.position.y = 0.90
	add_child(collision)
	add_to_group("damageable")
	add_to_group("guards")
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
	_visual.name = "GuardVisual"
	_visual.scale = visual_scale * MOVES[style].size
	add_child(_visual)
	var model: Node = _visual_scene.instantiate()
	_visual.add_child(model)
	_animation_player = _find_animation_player(model)
	animations_missing.clear()
	model.set_meta("stride_scale", MOVES[style].size.z)
	motion = PeopleMotion.attach(model, self, "guard_human")
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty(): Stance.new().attach(rigs[0], self, style)
	# 讀檔可能比背景角色載入早。此時保持地上的姿勢，不再把已打倒的人立起來。
	if health <= 0.0:
		_hold_down()
	elif motion:
		motion.move(0.0, calm_pose)

func _physics_process(delta: float) -> void:
	if _hit_pause > 0.0:
		_hit_pause -= delta
		if _hit_pause <= 0.0 and motion: motion.freeze(false)
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if health <= 0.0:
		_update_knockdown(delta)
	elif _fall_clock >= 0.0:
		_update_fall(delta)
	elif _stagger > 0.0:
		_stagger -= delta
		velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)
	elif _attack_clock >= 0.0:
		_update_attack(delta)
	else:
		_update_ai(delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	# 被打中會往後退一步，力道很快收掉。
	# 推力是速度，不能每格再加回追逐速度，否則連打第二下時人早已滑出射程。
	var planar := Vector2(velocity.x, velocity.z)
	velocity += _shove
	move_and_slide()
	if not _push_id.is_empty(): _check_prop_contact()
	if _shove.length_squared() > 0.0001:
		velocity.x = planar.x
		velocity.z = planar.y
	_shove = _shove.lerp(Vector3.ZERO, 1.0 - exp(-delta * 9.0))
	if motion and motion.lock: motion.lock.grounded = is_on_floor()
	if _locomotion and motion and health > 0.0 and _stagger <= 0.0 and _attack_clock < 0.0:
		var real := get_real_velocity()
		motion.move(Vector2(real.x, real.z).length(), calm_pose)
	_locomotion = false

## 站著的樣子：一般站著，或舉著手電筒看。
var calm_pose := "idle"
var _locomotion := false

func _update_ai(delta: float) -> void:
	if not is_instance_valid(target):
		var possible: Node = get_tree().get_first_node_in_group("player")
		target = possible as SevenPlayer
	var pursuing: bool = is_instance_valid(target) and target.health > 0.0 and not is_instance_valid(target.mounted_vehicle)
	if pursuing:
		pursuing = global_position.distance_to(target.global_position) <= detection_range and absf(target.global_position.y - global_position.y) < 3.0
	var destination: Vector3 = _home
	var speed: float = patrol_speed
	if pursuing:
		state = "chase"
		destination = target.global_position
		speed = chase_speed
		var close := 2.06 if style == "rider" else 1.65
		if global_position.distance_to(destination) < close and _has_line_of_sight(target):
			velocity.x = 0.0
			velocity.z = 0.0
			if _cooldown <= 0.0:
				_start_attack()
			elif is_instance_valid(_visual):
				var face := destination - global_position
				_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(face.x, face.z), minf(1.0, 12.0 * delta))
				_play_animation("idle")
			return
	else:
		state = "patrol"
		if not patrol_points.is_empty():
			destination = patrol_points[_patrol_index]
			if global_position.distance_to(destination) < 0.6:
				_patrol_index = (_patrol_index + 1) % patrol_points.size()
				destination = patrol_points[_patrol_index]
	var direction: Vector3 = destination - global_position
	direction.y = 0.0
	if direction.length() < 0.45:
		velocity.x = move_toward(velocity.x, 0.0, delta * 12.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 12.0)
		_play_animation("idle")
		return
	direction = _avoid_wall(direction.normalized())
	velocity.x = move_toward(velocity.x, direction.x * speed, 12.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, 12.0 * delta)
	if is_instance_valid(_visual):
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(direction.x, direction.z), minf(1.0, 10.0 * delta))
	_play_animation("run" if pursuing else "walk")

func _avoid_wall(direction: Vector3) -> Vector3:
	var origin: Vector3 = global_position + Vector3.UP * 0.8
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.0)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	var obstruction: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if obstruction.is_empty():
		return direction
	var normal: Vector3 = obstruction["normal"]
	var slide: Vector3 = direction.slide(normal)
	slide.y = 0.0
	if slide.length_squared() < 0.05:
		slide = Vector3(-direction.z, 0.0, direction.x)
	return slide.normalized()

func punch_winding_up() -> bool:
	return _attack_visual and _attack_clock >= maxf(0.025, _contact_at - 0.235) and _attack_clock < _contact_at and not _attack_connected


## 走側門或切斷招牌電源，收回已經揮出去的拳頭。保留生命、碰撞與任務的擊倒判定。
func stand_down() -> void:
	if health <= 0.0: return
	_attack_clock = -1.0
	_attack_visual = false
	_attack_connected = false
	_cooldown = maxf(_cooldown, 1.25)
	velocity.x = 0.0
	velocity.z = 0.0
	if _fall_clock >= 0.0 or _stagger > 0.0: return
	state = "patrol"
	if motion: motion.move(0.0, calm_pose)


func _start_attack() -> void:
	state = "attack"
	_attack_clock = 0.0
	_attack_sequence += 1
	_attack_connected = false
	var spec: Dictionary = MOVES[style]
	_contact_at = spec.wind
	_locomotion = false
	var from: float = spec.from / 30.0
	var rate: float = (spec.frame / 30.0 - from) / _contact_at
	_attack_visual = motion != null and motion.act(spec.clip, rate, 0.085)
	if _attack_visual:
		if from > 0: motion.animator.seek(from, true)
		_recover_at = (motion.length(spec.clip) - from) / rate
	if is_instance_valid(_visual) and is_instance_valid(target):
		var direction: Vector3 = target.global_position - global_position
		_visual.rotation.y = atan2(direction.x, direction.z)
		_attack_forward = _visual.global_basis.z.normalized()

func _update_attack(delta: float) -> void:
	_attack_clock += delta
	var spec: Dictionary = MOVES[style]
	velocity.x = 0.0
	velocity.z = 0.0
	if _attack_visual and _attack_clock < _contact_at:
		# 起手後鎖定方向，不會追著閃身的玩家轉。墊步走實際的牆壁與人體碰撞。
		var phase := _attack_clock / _contact_at
		var shift := _attack_forward * (float(spec.step) / _contact_at) * sin(PI * phase) * PI * 0.5
		velocity.x = shift.x
		velocity.z = shift.z
	elif _attack_visual and not _attack_connected:
		_attack_connected = true
		motion.animator.seek(float(spec.frame) / 30.0, true)
		_try_contact(spec)
	elif style == "runner" and _attack_visual and _attack_clock < _contact_at + 0.34:
		# 車手出完直拳斜撤，不留在原地對打。
		var across := Vector3.UP.cross(_attack_forward) * (1.0 if _attack_sequence % 2 else -1.0)
		var step := (across - _attack_forward) * 1.7 * sin(PI * (_attack_clock - _contact_at) / 0.34)
		velocity.x = step.x
		velocity.z = step.z
	if _attack_clock >= _recover_at:
		_attack_clock = -1.0
		_cooldown = spec.rest
		_play_animation("idle")


func _try_contact(spec: Dictionary) -> void:
	if not is_instance_valid(target) or target.health <= 0 or is_instance_valid(target.mounted_vehicle): return
	var difference := target.global_position - global_position
	if absf(difference.y) > 1.15 or not _has_line_of_sight(target): return
	difference.y = 0.0
	if target.evades_punch(self, _attack_forward, spec.reach, spec.cone): return
	if difference.length() > float(spec.reach) or _attack_forward.dot(difference.normalized()) < float(spec.cone): return
	if target.parries_punch(self):
		clinch()
		return
	var before := target.health
	target.apply_hit("guard:%s:%s" % [get_instance_id(), _attack_sequence], str(get_instance_id()), spec.power)
	if target.health < before:
		_hit_pause = 0.105 if spec.power >= 16.0 else 0.065
		motion.freeze(true)
		target.receive_blow(_attack_forward, spec.power, _hit_pause)

func _has_line_of_sight(target_node: Node3D) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, target_node.global_position + Vector3.UP * 0.9)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.get("collider") == target_node

func apply_hit(hit_id: String, _source_id: String, damage: float) -> void:
	if health <= 0.0 or _received_hits.has(hit_id) or damage <= 0.0:
		return
	if _fall_clock >= 0.0 and _fall_clock < LAND_AT: return
	_received_hits[hit_id] = true
	if _received_hits.size() > 128:
		_received_hits.erase(_received_hits.keys()[0])
	health = maxf(0.0, health - damage)
	_attack_clock = -1.0
	velocity.x = 0.0
	velocity.z = 0.0
	_stagger = 0.42
	state = "hit"
	if motion and health > 0.0 and _fall_clock < 0.0:
		motion.act("hit_head" if (damage >= 30.0 or _received_hits.size() % 2 == 0) and motion.has("hit_head") else "hit", 1.15, 0.035)
		motion.animator.seek(0.066, true)
	health_changed.emit(health, maximum_health)
	if health <= 0.0:
		state = "knockdown"
		remove_from_group("damageable")
		_knockdown_clock = 0.0
		collision_layer = 0
		collision_mask = 1
		_floor_notified = _fall_clock >= LAND_AT
		if motion and motion.lock: motion.lock.active = false
		if _fall_clock < 0.0 and motion:
			# 骨盆在第 30 格落地。縮短跪下的時間，保留落地後的回彈與最後一格。
			motion.act("knockdown", 1.68, 0.065)
			motion.animator.advance(0.0)
		elif motion:
			motion.act("knockback", 1.0, 0.0)
			motion.animator.seek(LAND_AT, true)


func clinch() -> void:
	_attack_clock = -1.0
	_stagger = 0.98
	velocity = Vector3.ZERO
	_shove = Vector3.ZERO
	_push_id = ""
	state = "hit"
	if motion: motion.act("hit", 0.56, 0.035)


func drive_back(source: SevenPlayer, way: Vector3, sequence: int) -> void:
	_pusher = source
	_push_id = "slam:%s:%s" % [get_instance_id(), sequence]
	_shove = way * (10.5 if _fall_clock >= 0.0 else 7.6)


func throw_back(source: SevenPlayer, way: Vector3, sequence: int, damage: float) -> bool:
	if health <= 0.0 or not motion or not motion.has("knockdown") or not motion.act("knockback", 1.0, 0.055): return false
	_fall_clock = 0.0
	if motion.lock: motion.lock.active = false
	_floor_damage = damage
	_attack_sequence += 1
	_visual.rotation.y = atan2(-way.x, -way.z)
	velocity = Vector3.ZERO
	drive_back(source, way, sequence)
	return true


## 腳下用實體碰撞，手離開時先不結算。落地才扣血，沒倒下的保全會撐回站姿。
func _update_fall(delta: float) -> void:
	var before := _fall_clock
	_fall_clock += delta
	if before < LAND_AT and _fall_clock >= LAND_AT:
		if _floor_damage <= 0.0:
			if is_instance_valid(target): target.floor_impact.emit(global_position)
			return
		var id := "land:%s:%s" % [get_instance_id(), _attack_sequence]
		var hp := health
		apply_hit(id, str(_pusher.get_instance_id()) if is_instance_valid(_pusher) else "", _floor_damage)
		if health < hp and is_instance_valid(_pusher):
			_pusher.hit_landed.emit(self, _floor_damage)
			_pusher.throw_landed.emit()
	if _fall_clock >= 1.18:
		_fall_clock = -1.0
		if motion.lock: motion.lock.reset()
		_cooldown = 0.28
		_stagger = 0.0
		motion.move(0.0)
	elif _fall_clock > 0.68:
		# 無混合地切到同樣躺姿，倒著取落地前半段。定格中的混合不會
		# 往前走，若使用預設淡入，軀幹會一直趴著，直到切回走路才彈起。
		if before <= 0.68: motion.act("knockdown", 0.0, 0.0)
		motion.animator.seek((1.18 - _fall_clock) * 2.2, true)


## 只讓真正被撞到的招牌與機架吃到一次撞擊，仍經過原任務的破壞條件。名冊不受波及。
func _check_prop_contact() -> void:
	if _shove.length_squared() < 0.36 or not is_instance_valid(_pusher):
		_push_id = ""
		return
	for index: int in get_slide_collision_count():
		var hit := get_slide_collision(index)
		if hit.get_normal().dot(_shove) >= -0.2: continue
		var prop := hit.get_collider() as DistrictObject
		if not prop or not prop.falls or not prop.destructible or prop.broken or prop.collected: continue
		var hp := prop.health
		var token := _push_id
		_push_id = ""
		prop.apply_hit(token, str(_pusher.get_instance_id()), 38.0)
		if prop.health < hp: _pusher.prop_struck.emit(prop)
		return

func stumble_from_prop(origin: Vector3) -> void:
	if health <= 0.0 or _fall_clock >= 0.0 or not can_process(): return
	_attack_clock = -1.0
	_stagger = 1.05
	state = "hit"
	take_impact(global_position - origin, 5.0, 0.07)
	if motion and motion.has("knockdown") and motion.act("knockback", 1.0, 0.06):
		# 只絆倒，不灌傷害、任務或連擊數。借用抓摔的落地與起身。
		if motion.lock: motion.lock.active = false
		_floor_damage = 0.0
		_fall_clock = 0.0
		velocity = Vector3.ZERO
	elif motion:
		motion.act("hit", 0.9)


func get_state() -> Dictionary:
	return {"health": health, "position": [global_position.x, global_position.y, global_position.z], "state": state}

func restore_state(data: Dictionary) -> bool:
	var saved_health: Variant = data.get("health", maximum_health)
	if not (saved_health is int or saved_health is float):
		return false
	var new_health: float = float(saved_health)
	if not is_finite(new_health) or new_health < 0.0 or new_health > maximum_health:
		return false
	var saved_position: Variant = data.get("position", [global_position.x, global_position.y, global_position.z])
	if not saved_position is Array or saved_position.size() != 3:
		return false
	for coordinate: Variant in saved_position:
		if not (coordinate is int or coordinate is float) or not is_finite(float(coordinate)):
			return false
	var new_position: Vector3 = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
	health = new_health
	global_position = new_position
	velocity = Vector3.ZERO
	_received_hits.clear()
	_fall_clock = -1.0
	_floor_damage = 0.0
	_pusher = null
	_push_id = ""
	_shove = Vector3.ZERO
	_hit_pause = 0.0
	if motion: motion.freeze(false)
	_attack_clock = -1.0
	_attack_connected = false
	_attack_visual = false
	_floor_notified = health <= 0.0
	_cooldown = 0.0
	_stagger = 0.0
	_patrol_index = 0
	_defeated_emitted = health <= 0.0
	if is_instance_valid(_visual):
		_visual.rotation.x = 0.0
		_visual.rotation.z = 0.0
		_visual.position.y = 0.0
	if health > 0.0:
		state = "patrol"
		_knockdown_clock = 0.0
		collision_layer = 2
		collision_mask = 3
		if not is_in_group("damageable"):
			add_to_group("damageable")
		if motion: motion.move(0.0, calm_pose)
	else:
		state = "defeated"
		_knockdown_clock = 0.75
		collision_layer = 0
		collision_mask = 1
		remove_from_group("damageable")
		_hold_down()
	health_changed.emit(health, maximum_health)
	return true

func _hold_down() -> void:
	if not motion: return
	if motion.lock: motion.lock.active = false
	if _play_animation("knockdown", true):
		_animation_player.seek(motion.length("knockdown"), true)
		_animation_player.pause()

func _update_knockdown(delta: float) -> void:
	_knockdown_clock += delta
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	if not _floor_notified and _knockdown_clock >= 1.0 / 1.68:
		_floor_notified = true
		if is_instance_valid(target): target.floor_impact.emit(global_position)
	if _knockdown_clock >= 0.75 and not _defeated_emitted:
		_defeated_emitted = true
		state = "defeated"
		defeated.emit()

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null

func _play_animation(requested: String, restart: bool = false) -> bool:
	if motion == null or not motion.has(requested):
		if not animations_missing.has(requested): animations_missing.append(requested)
		return false
	if requested in ["idle", "walk", "run"]: _locomotion = true
	elif restart or motion.current != requested: motion.act(requested)
	return true

## 打中時人也停一下，再往後頂。
func take_impact(direction: Vector3, strength: float, pause: float) -> void:
	if _fall_clock < 0.0:
		_shove = Vector3(direction.x, 0.0, direction.z).normalized() * strength
		_push_id = ""
	_hit_pause = maxf(_hit_pause, pause)
	if motion and _hit_pause > 0: motion.freeze(true)

func on_ground() -> bool:
	return _fall_clock >= LAND_AT

