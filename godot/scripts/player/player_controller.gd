class_name SevenPlayer
extends CharacterBody3D

signal health_changed(current: float, maximum: float)
signal attacked(weapon_id: String)
signal opening_found
signal counter_landed
signal parried
signal throw_landed
signal prop_struck(prop: Node3D)
signal prop_landed(point: Vector3, material_sound: String)
signal floor_impact(point: Vector3)
signal blow_received(direction: Vector3, power: float)
signal weapon_changed(weapon_id: String)
signal interaction_requested
signal mount_requested
signal defeated
## R1: emitted once per landed hit so presentation layers can add impact.
signal hit_landed(target: Node3D, damage: float)

## 搖桿推一點點是散步，推滿是小跑，按「跑」是衝。
@export var stroll_speed: float = 1.7
@export var walk_speed: float = 4.4
@export var sprint_speed: float = 7.2
@export var jump_speed: float = 5.3
@export var maximum_health: float = 100.0
@export var mouse_sensitivity: float = 0.003
@export var visual_scale: Vector3 = Vector3.ONE

var health: float = 100.0
var inventory: Dictionary = {"melee": [], "ranged": []}
var equipped_weapon: String = ""
var pulse_energy: int = 12
var stamina: float = 100.0
var maximum_stamina: float = 100.0
var tool_damage_multiplier: float = 1.0
var incoming_damage_multiplier: float = 1.0
var stamina_exhausted: bool = false
var _sprint_cooldown: float = 0.0
var controls_enabled: bool = true
var mounted_vehicle: Node3D = null
var animations_missing: Array[String] = []
var weapons_missing: Array[String] = []
var weapon_visual_available: bool = false
var last_attack_had_visual: bool = false

const WEAPONS: Dictionary = {
	"wrench": {"kind": "melee", "damage": 24.0, "reach": 2.1, "duration": 0.60, "start": 0.18, "end": 0.36, "cone": 0.45},
	"bat": {"kind": "melee", "damage": 36.0, "reach": 2.8, "duration": 0.82, "start": 0.25, "end": 0.49, "cone": 0.30},
	"pulse": {"kind": "ranged", "damage": 45.0, "reach": 20.0, "duration": 0.70, "start": 0.23, "end": 0.28, "cone": 0.97}
}
const ContactShadowScript = preload("res://scripts/world/contact_shadow.gd")

var _visual_root: Node3D = null
var _animation_player: AnimationPlayer = null
var motion: PeopleMotion = null
var _collision: CollisionShape3D = null
var _camera_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null
var _weapon_mount: Node3D = null
var _weapon_visual: Node3D = null
var _weapon_rest_transform: Transform3D = Transform3D.IDENTITY
var _visual_scene: PackedScene = null
var _facing: Vector3 = Vector3.FORWARD
var _pitch: float = -0.06
var _attack_clock: float = -1.0
var _attack_sequence: int = 0
var _attack_hits: Dictionary = {}
var _contact_made := false
var _received_hits: Dictionary = {}
var _attack_weapon: String = ""
var _hit_reaction: float = 0.0
var _mounted_seat: Vector3 = Vector3.ZERO
var _riding: bool = false
var _gravity: float = 20.0
# 近戰只保留一次預輸入。閃身不能穿過人或牆，無敵只針對保全的那次出拳。
const STEP_SECONDS := 0.26
const EVADE_SECONDS := 0.19
const STEP_COST := 18.0
const HoldPose = preload("res://scripts/combat/hold_pose.gd")
const PARRY_COST := 12.0
const PARRY_WINDOW := 0.26
const GRAB_RELEASE := 0.32
var _hold: HoldPose
var _brace_left := 0.0
var _brace_wait := 0.0
var _open_left := 0.0
var _open_guard: Node3D
var _grab_clock := -1.0
var _step_left := 0.0
var _step_wait := 0.0
var _step_dir := Vector3.ZERO
var _step_from := Vector3.ZERO
var _counter_left := 0.0
var _counter_target: Node3D
var _riposte := false
var _buffered := false
var _follow := false
var _combo: int = 0
var _combo_clock: float = 0.0
var _lean: float = 0.0
var _kick := Vector3.ZERO
var _zoom: float = 0.0
var _contact_shadow: MeshInstance3D
var _shake: float = 0.0
var _hit_pause: float = 0.0
var _shake_rng := RandomNumberGenerator.new()
var _look_hold := 0.0 # 玩家自己轉視角後，先不要自動跟車。
var _look_finger := -1
var _look_start := Vector2.ZERO
var _looking := false
var _camera_sweep := PhysicsShapeQueryParameters3D.new()
var _pivot_height := 1.45
var _wall_lift := 0.0

func _ready() -> void:
	health = maximum_health
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.25
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 20.0))
	_collision = CollisionShape3D.new()
	_collision.name = "PlayerCapsule"
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.80
	_collision.shape = capsule
	_collision.position.y = 0.90
	add_child(_collision)
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraOrbit"
	_camera_pivot.position.y = 1.45
	add_child(_camera_pivot)
	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraCollisionArm"
	# Shoulder framing separates the objective person from the courier silhouette.
	_spring_arm.position.x = 0.72
	_spring_arm.spring_length = 5.4
	# 車和行人都在第二層。把他們算成牆會讓鏡頭在上車、擦身時忽然貼緊背後。
	var lens := SphereShape3D.new()
	lens.radius = 0.19
	_spring_arm.margin = 0.06
	_spring_arm.collision_mask = 1
	_spring_arm.shape = lens
	_camera_sweep.shape = lens
	_camera_sweep.collision_mask = 1
	_spring_arm.rotation.x = _pitch
	# R1: menus pause the tree; the arm keeps resolving its length so the title
	# backdrop and pause screen do not render from inside the hero's head.
	_spring_arm.process_mode = Node.PROCESS_MODE_ALWAYS
	_camera_pivot.add_child(_spring_arm)
	_camera = Camera3D.new()
	_camera.name = "ThirdPersonCamera"
	_camera.fov = 58.0
	_camera.near = 0.08
	_camera.current = true
	_spring_arm.add_child(_camera)
	# R1 character fill: a soft, shadowless light riding with the camera keeps
	# the dark delivery jacket readable against the street (brightness gate).
	var fill := OmniLight3D.new()
	fill.name = "CharacterFillLight"
	fill.light_color = Color(1.0, 0.93, 0.84)
	fill.light_energy = 1.20
	fill.omni_range = 11.0
	fill.omni_attenuation = 0.7
	fill.shadow_enabled = false
	fill.light_specular = 0.2
	fill.position = Vector3(0.6, 0.8, 0.0)
	_camera.add_child(fill)
	_facing = -_camera.global_basis.z
	_facing.y = 0.0
	_facing = _facing.normalized()
	add_to_group("player")
	if _visual_scene != null:
		_build_visual()
	health_changed.emit(health, maximum_health)
	_contact_shadow = ContactShadowScript.new()
	add_child(_contact_shadow)

func setup_visual(scene: PackedScene) -> void:
	if scene == null:
		return
	_visual_scene = scene
	if is_inside_tree():
		_build_visual()

func _build_visual() -> void:
	if is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	_visual_root.name = "HeroVisual"
	_visual_root.scale = visual_scale
	_visual_root.rotation.y = atan2(_facing.x, _facing.z)
	add_child(_visual_root)
	var model: Node = _visual_scene.instantiate()
	_visual_root.add_child(model)
	_animation_player = _find_animation_player(model)
	animations_missing.clear()
	motion = PeopleMotion.attach(model, self)
	var skeleton := _find_skeleton(model)
	if skeleton:
		_hold = HoldPose.new()
		if not _hold.fit(skeleton):
			_hold.free()
			_hold = null
	_weapon_mount = Node3D.new()
	_weapon_mount.name = "WeaponSwing"
	# 右手的道具掛點跟著手腕和握拳走，揮起來刀背、扳手頭都朝對的方向。
	var holder: Node3D = preload("res://scripts/world/people.gd").hand(model)
	if holder != null:
		holder.get_parent().name = "RightHandToolAttachment"
		holder.add_child(_weapon_mount)
	else:
		_weapon_mount.position = Vector3(0.45, 1.00, 0.28)
		_visual_root.add_child(_weapon_mount)
	_weapon_rest_transform = _weapon_mount.transform
	_update_weapon_visual()
	_play_animation("idle")

func get_camera() -> Camera3D:
	return _camera

## 騎車時骨盆要坐在座墊上：動作檔把骨盆放在站著的高度。
func get_seat_hip_offset() -> Vector3:
	var skeleton: Skeleton3D = _find_skeleton(_visual_root) if is_instance_valid(_visual_root) else null
	if skeleton != null and skeleton.find_bone("pelvis") >= 0:
		return Vector3(0.0, skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin.y - 0.045, 0.03)
	return Vector3(0.0, 0.94, 0.0)

func _input(event: InputEvent) -> void:
	# 放開時即使碰到 UI，也要把原先的手指還回去。
	if event is InputEventScreenTouch and event.index == _look_finger:
		_look_finger = -1

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED]:
		_look_finger = -1

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or not is_instance_valid(_camera_pivot): return
	var orbit_mouse: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (OS.has_feature("web") and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if event is InputEventMouseMotion and orbit_mouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_look_hold = 1.6
		_camera_pivot.rotation.y -= motion.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, -0.95, 0.30)
		_spring_arm.rotation.x = _pitch
	elif event is InputEventScreenTouch and event.pressed and not event.canceled and _look_finger == -1:
		if event.position.x <= get_viewport().get_visible_rect().size.x * 0.45: return
		_look_finger = event.index
		_look_start = event.position
		_looking = false
	elif event is InputEventScreenDrag and event.index == _look_finger:
		var swipe: Vector2 = event.relative if _looking else event.position - _look_start
		if not _looking and swipe.length_squared() < 9.0: return
		_looking = true
		_look_hold = 1.6
		swipe = swipe.limit_length(84.0)
		_camera_pivot.rotation.y = wrapf(_camera_pivot.rotation.y - swipe.x * mouse_sensitivity, -PI, PI)
		_pitch = clampf(_pitch - swipe.y * mouse_sensitivity * 0.75, -0.95, 0.30)
		_spring_arm.rotation.x = _pitch

## 先看右肩到牆的空間，再從收好肩的位置往後量。牆角當下收進來，離開後慢慢退回。
func _clear_camera(delta: float) -> void:
	var mounted := is_instance_valid(mounted_vehicle)
	var response := 1.0 - exp(-delta * 7.0)
	# 麵包車的車頂會擋住行穿線。起步後逐漸提高視點，保留玩家原本的仰角。
	var driving := mounted and not _riding
	var cruise := smoothstep(1.5, 11.5, absf(float(mounted_vehicle.speed_mps))) if driving else 0.0
	_pivot_height = lerpf(_pivot_height, 2.13 + 0.48 * cruise if driving else 1.45, response)
	_camera_pivot.position.y = _pivot_height
	var shoulder := 0.26 if mounted else 0.72
	var space := get_world_3d().direct_space_state
	_camera_sweep.transform = Transform3D(Basis.IDENTITY, _camera_pivot.global_position)
	_camera_sweep.motion = _camera_pivot.global_basis.x * shoulder
	var side := shoulder * space.cast_motion(_camera_sweep)[0]
	_spring_arm.position.x = minf(side, lerpf(_spring_arm.position.x, shoulder, response))
	var reach := 6.8 + cruise * 0.72 if driving else 5.4
	_camera_sweep.transform = Transform3D(Basis.IDENTITY, _spring_arm.global_position)
	_camera_sweep.motion = _spring_arm.global_basis.z * reach
	var length := reach * space.cast_motion(_camera_sweep)[0]
	# 背後只剩幾公分時，不強行拉長相機臂穿牆。先確認天花板高度，從頭頂看出去。
	# 每次仍從肩高量牆距，避免鏡頭升過矮牆就反覆升降。
	var lift := 0.66 * (1.0 - smoothstep(0.18, 1.05, length))
	_wall_lift = maxf(lift, _wall_lift - delta * 2.8)
	if _wall_lift > 0.0:
		_camera_sweep.motion = Vector3.UP * _wall_lift
		_wall_lift *= space.cast_motion(_camera_sweep)[0]
		_camera_pivot.position.y += _wall_lift
	_spring_arm.spring_length = minf(length, move_toward(_spring_arm.spring_length, reach, delta * 6.0))

func nudge_camera(amount: float) -> void:
	_look_hold = 1.6
	if is_instance_valid(_camera_pivot):
		_camera_pivot.rotation.y += amount

func reset_view(yaw: float) -> void:
	if not is_instance_valid(_camera_pivot) or not is_finite(yaw): return
	_look_finger = -1
	_look_hold = 0.0
	_wall_lift = 0.0
	_camera_pivot.rotation.y = yaw
	_facing = -_camera.global_basis.z
	_facing.y = 0.0
	_facing = _facing.normalized()
	if is_instance_valid(_visual_root): _visual_root.rotation.y = atan2(_facing.x,_facing.z)

func get_view_yaw() -> float:
	return _camera_pivot.rotation.y if is_instance_valid(_camera_pivot) else 0.0

## R1 camera shake: offsets only the lens, never the aim basis or facing.
func add_camera_shake(amount: float) -> void:
	if is_finite(amount) and amount > 0.0: _shake = clampf(maxf(_shake, amount), 0.0, 0.4)

## 停住骨架和攻擊時計。一次揮到多人只取最大的停頓，不累加。
func hit_pause(duration: float) -> void:
	if not is_finite(duration) or duration <= 0.0 or is_instance_valid(mounted_vehicle): return
	_hit_pause = maxf(_hit_pause, clampf(duration, 0.0, 0.15))
	if motion: motion.freeze(true)

func receive_blow(direction: Vector3, power: float, pause: float) -> void:
	if health <= 0.0 or is_instance_valid(mounted_vehicle): return
	var impulse := direction.slide(Vector3.UP).normalized() * clampf(power * 0.28, 2.7, 5.0)
	velocity.x = impulse.x
	velocity.z = impulse.z
	if motion and motion.current in ["hit", "hit_head"]: motion.animator.seek(0.067, true)
	hit_pause(pause)
	punch_camera(direction + Vector3.DOWN * 0.38, 0.21 if power >= 16.0 else 0.13)
	blow_received.emit(direction, power)

func is_hit_paused() -> bool:
	return _hit_pause > 0.0

## 命中時鏡頭往打擊方向頂一下、視角縮一點，再彈回來。只動鏡頭，不動瞄準和面向。
func punch_camera(direction: Vector3, amount: float) -> void:
	if not direction.is_finite() or not is_finite(amount): return
	_kick = direction.normalized() * clampf(amount, 0.0, 0.3)
	_zoom = clampf(amount * 26.0, 0.0, 6.0)

func _update_impact(delta: float) -> void:
	if _hit_pause > 0.0:
		_hit_pause = maxf(0.0, _hit_pause - delta)
		if _hit_pause <= 0.0 and motion: motion.freeze(false)
	if not is_instance_valid(_camera): return
	var offset := Vector2.ZERO
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 1.6)
		var power: float = _shake * _shake
		offset = Vector2(_shake_rng.randf_range(-1.0, 1.0), _shake_rng.randf_range(-1.0, 1.0)) * power
	_kick = _kick.lerp(Vector3.ZERO, 1.0 - exp(-delta * 11.0))
	_zoom = lerpf(_zoom, 0.0, 1.0 - exp(-delta * 8.0))
	if _kick.length_squared() < 0.000001: _kick = Vector3.ZERO
	var shake_offset := (offset + Vector2(_camera.global_basis.x.dot(_kick), _camera.global_basis.y.dot(_kick))).limit_length(0.09)
	_camera.h_offset = shake_offset.x
	_camera.v_offset = shake_offset.y
	var moving := Vector2(velocity.x, velocity.z).length() if not is_instance_valid(mounted_vehicle) else float(mounted_vehicle.get("speed_mps"))*0.75
	_camera.fov = lerpf(_camera.fov, 58.0 + clampf(moving - walk_speed, 0.0, 9.0) * 1.1 - _zoom, 1.0 - exp(-delta * 9.0))

func clear_combat() -> void:
	_finish_hold()
	_brace_wait = 0.0
	_contact_made = false
	_step_left = 0.0
	_step_wait = 0.0
	_counter_left = 0.0
	_counter_target = null
	_riposte = false
	_buffered = false
	_combo = 0
	_combo_clock = 0.0
	_attack_clock = -1.0
	_hit_reaction = 0.0
	_hit_pause = 0.0
	_kick = Vector3.ZERO
	_zoom = 0.0
	_shake = 0.0
	if motion: motion.freeze(false)


func step_ready() -> bool:
	return _brace_left <= 0.0 and _grab_clock < 0.0 and _step_wait <= 0.0 and stamina >= STEP_COST and _hit_reaction <= 0.0 and (_attack_clock < 0.0 or _attack_clock > float(WEAPONS[_attack_weapon]["end"]))


func begin_step() -> bool:
	if not controls_enabled or not is_on_floor() or health <= 0 or is_instance_valid(mounted_vehicle) or not step_ready(): return false
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var way := _camera_pivot.global_basis * Vector3(stick.x, 0, stick.y)
	# 沒推搖桿時向右側閃，右邊貼牆就換左側。
	if way.length_squared() < 0.04:
		way = _camera_pivot.global_basis.x
		if test_move(global_transform, way * 0.90): way = -way
	way = way.normalized()
	if test_move(global_transform, way * 0.18): return false
	if not motion or not motion.act("crouch_walk", 2.15, 0.04): return false
	_finish_hold()
	_step_dir = way
	_step_from = global_position
	_step_left = STEP_SECONDS
	_step_wait = 0.78
	_attack_clock = -1.0
	_buffered = false
	_counter_left = 0.0
	_counter_target = null
	_combo_clock = 0.0
	stamina -= STEP_COST
	_sprint_cooldown = 0.65
	if stamina < 0.01: stamina_exhausted = true
	_kick = -way * 0.14
	_zoom = -3.8
	return true


## 出拳進入命中幀時，核對閃身前的位置也在拳路內。可閃過多人，反擊只追第一人。
func evades_punch(attacker: Node3D, forward: Vector3, reach: float = 1.9, cone: float = 0.5) -> bool:
	if _step_left <= STEP_SECONDS - EVADE_SECONDS: return false
	var from := _step_from - attacker.global_position
	if absf(from.y) > 1.5: return false
	from.y = 0.0
	if from.length() > reach or forward.dot(from.normalized()) < cone: return false
	if not is_instance_valid(_counter_target):
		_counter_target = attacker
		_counter_left = 0.94
		_zoom = 5.0
		opening_found.emit()
	return true


func can_counter() -> bool:
	return _counter_left > 0.0 and is_instance_valid(_counter_target) and _counter_target.is_in_group("damageable") and equipped_weapon in ["bat","wrench"] and global_position.distance_squared_to(_counter_target.global_position) <= 3.1 * 3.1


func _finish_hold() -> void:
	_brace_left = 0.0
	_open_left = 0.0
	_open_guard = null
	_grab_clock = -1.0
	if is_instance_valid(_hold): _hold.reach(_facing, null, 0.0)
	if is_instance_valid(_weapon_mount): _weapon_mount.visible = not is_instance_valid(mounted_vehicle)


func can_parry() -> bool:
	return controls_enabled and health > 0.0 and is_on_floor() and not is_instance_valid(mounted_vehicle) \
		and is_instance_valid(_hold) and _brace_wait <= 0.0 and _grab_clock < 0.0 and _hit_reaction <= 0.0 \
		and _attack_clock < 0.0 and _step_left <= 0.0 and stamina >= PARRY_COST and not equipped_weapon.is_empty()


func can_throw() -> bool:
	return _open_left > 0.0 and is_instance_valid(_open_guard) and _open_guard.is_in_group("damageable") \
		and _open_guard.is_inside_tree() and _open_guard.can_process() and global_position.distance_squared_to(_open_guard.global_position) <= 3.61 \
		and _has_line_of_sight(_open_guard)


func _begin_defense() -> void:
	if can_throw():
		if not motion.act("carry", 1.3, 0.055): return
		_facing = global_position.direction_to(_open_guard.global_position).slide(Vector3.UP).normalized()
		_visual_root.rotation.y = atan2(_facing.x, _facing.z)
		_open_guard.clinch()
		_grab_clock = 0.0
		_open_left = 0.0
		_brace_left = 0.0
		_weapon_mount.visible = false
	elif can_parry() and motion and motion.act("interact", 1.75, 0.04):
		_finish_hold()
		_counter_left = 0.0
		_counter_target = null
		_combo_clock = 0.0
		_brace_left = PARRY_WINDOW
		_brace_wait = 0.68
		_visual_root.rotation.y = atan2(_facing.x, _facing.z)


## 由保全的實際命中幀呼叫。只能接正面的一拳，按空不扣體力。
func parries_punch(attacker: Node3D) -> bool:
	if _brace_left <= 0.0 or stamina < PARRY_COST or not attacker.has_method("clinch"): return false
	var way := attacker.global_position - global_position
	if absf(way.y) > 0.6 or _facing.dot(way.normalized()) < 0.30: return false
	_facing = way.slide(Vector3.UP).normalized()
	_visual_root.rotation.y = atan2(_facing.x, _facing.z)
	_hold.reach(_facing, null, 1.0)
	_brace_left = 0.0
	_open_guard = attacker
	_open_left = 0.88
	stamina = maxf(0.0, stamina - PARRY_COST)
	_sprint_cooldown = 0.61
	if stamina <= 0.01: stamina_exhausted = true
	hit_pause(0.065)
	punch_camera(-_facing, 0.13)
	parried.emit()
	return true


func _update_defense(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _grab_clock < 0.0:
		_brace_left = maxf(0.0, _brace_left - delta)
		var age := PARRY_WINDOW - _brace_left
		_hold.reach(_facing, null, smoothstep(0.0, 0.052, age) * smoothstep(0.0, 0.042, _brace_left))
		return
	var before := _grab_clock
	_grab_clock += delta
	if before < GRAB_RELEASE:
		if not is_instance_valid(_open_guard) or not _open_guard.is_in_group("damageable") or not _open_guard.can_process() or not _has_line_of_sight(_open_guard):
			_finish_hold()
			return
		var gap := global_position.distance_to(_open_guard.global_position)
		# 用人物原本的碰撞膠囊墊步，不傳送，也不把牆後的人拉出來。
		var approach := _facing * clampf((gap - 0.715) / maxf(delta, 0.001), 0.0, 5.8)
		velocity.x = approach.x
		velocity.z = approach.z
		_hold.reach(_facing, _open_guard, smoothstep(0.0, 0.12, _grab_clock))
		if _grab_clock >= GRAB_RELEASE:
			_attack_sequence += 1
			if gap > 0.88 or not _open_guard.throw_back(self, _facing, _attack_sequence, 38.0 * tool_damage_multiplier):
				_finish_hold()
				return
			motion.act("smash", 1.7, 0.085)
	elif _grab_clock < GRAB_RELEASE + 0.13 and is_instance_valid(_open_guard):
		_hold.reach(_facing, _open_guard, 1.0 - smoothstep(GRAB_RELEASE, GRAB_RELEASE + 0.13, _grab_clock))
	elif _grab_clock < 0.89:
		_hold.reach(_facing, null, 0.0)
	else:
		_finish_hold()


func _physics_process(delta: float) -> void:
	if _contact_shadow: _contact_shadow.visible = not is_instance_valid(mounted_vehicle)
	if not is_instance_valid(_camera):
		return
	_update_impact(delta)
	if _hit_pause > 0.0 and (_attack_clock >= 0.0 or _hit_reaction > 0.0):
		# 近戰停格也收下一次連段輸入。架開成功後的抓摔仍可立即按。
		if controls_enabled and _attack_clock >= 0 and _attack_weapon != "pulse" and Input.is_action_just_pressed("attack"):
			_buffered = true
		return
	_look_hold = maxf(0.0, _look_hold - delta)
	if Input.is_action_just_pressed("interact") and controls_enabled and health > 0.0:
		interaction_requested.emit()
	if Input.is_action_just_pressed("mount") and controls_enabled and health > 0.0:
		mount_requested.emit()
	if is_instance_valid(mounted_vehicle):
		_recover_stamina(delta)
		global_position = mounted_vehicle.to_global(_mounted_seat)
		velocity = Vector3.ZERO
		# 開起來之後鏡頭慢慢轉到車後，左右方向才和畫面一致。
		# 倒車時從原角度看，煞停和換方向都不會強制掉頭。
		if _look_hold <= 0.0 and _look_finger == -1 and float(mounted_vehicle.get("speed_mps")) > 1.65:
			var diff := angle_difference(_camera_pivot.rotation.y, PI + mounted_vehicle.global_rotation.y)
			var follow := diff * (1.0 - exp(-delta * 3.8))
			_camera_pivot.rotation.y = wrapf(_camera_pivot.rotation.y + clampf(follow, -2.1 * delta, 2.1 * delta), -PI, PI)
		_clear_camera(delta)
		if is_instance_valid(_visual_root):
			_visual_root.rotation.y = mounted_vehicle.rotation.y
		if _riding and motion and mounted_vehicle.has_method("crank_phase"):
			motion.pose("pedal", float(mounted_vehicle.call("crank_phase")))
			if is_instance_valid(_visual_root): _visual_root.rotation.z = float(mounted_vehicle.call("lean"))
		return
	if mounted_vehicle != null:
		clear_mounted(global_position)
	if controls_enabled and health > 0.0:
		_step_wait = maxf(0.0, _step_wait - delta)
		_counter_left = maxf(0.0, _counter_left - delta)
		_brace_wait = maxf(0.0, _brace_wait - delta)
		if _open_left > 0.0:
			_open_left = maxf(0.0, _open_left - delta)
			_hold.reach(_facing, null, smoothstep(0.67, 0.79, _open_left))
		if InputMap.has_action("parry") and Input.is_action_just_pressed("parry"): _begin_defense()
		if Input.is_action_just_pressed("cycle_weapon") and _step_left <= 0.0 and _grab_clock < 0.0: _cycle_weapon()
		if InputMap.has_action("dodge") and Input.is_action_just_pressed("dodge"): begin_step()
		if Input.is_action_just_pressed("attack"):
			if _step_left > 0.0:
				_buffered = can_counter()
			elif _attack_clock >= 0.0:
				if _attack_weapon != "pulse" and _attack_clock >= float(WEAPONS[_attack_weapon]["start"]): _buffered = true
			else:
				begin_attack()
		if _brace_left > 0.0 or _grab_clock >= 0.0:
			_update_defense(delta)
		elif _step_left > 0.0:
			var phase := _step_left / STEP_SECONDS
			velocity.x = _step_dir.x * (1.4 + 6.6 * phase)
			velocity.z = _step_dir.z * (1.4 + 6.6 * phase)
			_step_left = maxf(0.0, _step_left - delta)
			_lean = -_step_dir.dot(_camera_pivot.global_basis.x) * phase * 0.16
			if _step_left <= 0.0 and _buffered:
				_buffered = false
				begin_attack()
		else:
			_update_movement(delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_step_up(delta)
	move_and_slide()
	_clear_camera(delta)
	_update_attack(delta)
	_hit_reaction = maxf(0.0, _hit_reaction - delta)
	_combo_clock = maxf(0.0, _combo_clock - delta)
	if motion == null: return
	if motion.lock: motion.lock.grounded = is_on_floor()
	if health <= 0.0:
		if motion.current != "knockdown": _play_animation("knockdown", true)
	elif _attack_clock < 0.0 and _hit_reaction <= 0.0 and _step_left <= 0.0 and _brace_left <= 0.0 and _grab_clock < 0.0:
		var planar := get_real_velocity() if is_on_floor() else velocity
		motion.move(Vector2(planar.x, planar.z).length())
	# 轉彎時身體往內側傾，跑越快傾越多。
	if is_instance_valid(_visual_root) and _attack_clock < 0.0:
		_visual_root.rotation.z = lerpf(_visual_root.rotation.z, clampf(_lean, -0.16, 0.16), minf(1.0, delta * 9.0))

const STEP_HEIGHT := 0.22

## 辦公室廣場比馬路高十一公分，圓底的碰撞會整個人卡在邊緣；電腦版可以跳上去，
## 手機走路時沒有跳躍鈕，主線第四環就過不去。矮於 22 公分的邊直接踩上去。
func _step_up(delta: float) -> void:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length() < 0.004 or not is_on_floor(): return
	var ahead := motion.normalized() * maxf(motion.length(), 0.08)
	if not test_move(global_transform, ahead) or test_move(global_transform, Vector3.UP * STEP_HEIGHT): return
	var lifted := global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if test_move(lifted, ahead): return
	var landing := KinematicCollision3D.new()
	if not test_move(lifted.translated(ahead), Vector3.DOWN * STEP_HEIGHT, landing) or landing.get_normal().y < 0.7: return
	var rise := STEP_HEIGHT + landing.get_travel().y
	if rise > 0.01: global_position.y += rise + 0.01

func _update_movement(delta: float) -> void:
	var movement: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var camera_forward: Vector3 = -_camera.global_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()
	var camera_right: Vector3 = _camera.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()
	var direction: Vector3 = (camera_right * movement.x - camera_forward * movement.y).normalized()
	var tilt: float = clampf(movement.length(), 0.0, 1.0)
	var sprinting: bool = Input.is_action_pressed("sprint") and direction.length_squared() > 0.01 and not stamina_exhausted and stamina > 0.0
	var speed: float = sprint_speed if sprinting else stroll_speed if tilt < 0.55 else walk_speed
	if sprinting:
		stamina = maxf(0.0, stamina - 18.0 * delta)
		_sprint_cooldown = 0.7
		if stamina <= 0.01: stamina_exhausted = true
	else:
		_recover_stamina(delta)
	if _attack_clock >= 0.0:
		speed *= 0.35
	# 起步和煞車都要一點時間，腳步才跟得上；用向量變化，轉彎時不會斜著滑。
	var goal := Vector2(direction.x, direction.z) * speed
	if _attack_clock >= 0.0 and _attack_weapon != "pulse" and _attack_clock < float(WEAPONS[_attack_weapon]["start"]):
		if _riposte and is_instance_valid(_counter_target):
			# 只在起手時墊步，仍受碰撞和真正的武器距離限制。
			if global_position.distance_to(_counter_target.global_position) > 1.35: goal = Vector2(_facing.x, _facing.z) * 5.8
		elif _follow: goal += Vector2(_facing.x, _facing.z) * 1.65
	var now := Vector2(velocity.x, velocity.z)
	now = now.move_toward(goal, (40.0 if _riposte and _attack_clock >= 0.0 else 17.0 if goal.length_squared() > 0.01 else 15.0) * delta)
	velocity.x = now.x
	velocity.z = now.y
	_lean = 0.0
	if direction.length_squared() > 0.01 and _attack_clock < 0.0:
		_facing = direction
		if is_instance_valid(_visual_root):
			var before: float = _visual_root.rotation.y
			_visual_root.rotation.y = lerp_angle(before, atan2(direction.x, direction.z), 1.0 - exp(-11.0 * delta))
			_lean = -wrapf(_visual_root.rotation.y - before, -PI, PI) / maxf(delta, 0.001) * now.length() * 0.0075
	if Input.is_action_just_pressed("jump") and is_on_floor() and _attack_clock < 0.0:
		velocity.y = jump_speed

func _recover_stamina(delta: float) -> void:
	_sprint_cooldown = maxf(0.0, _sprint_cooldown - delta)
	if _sprint_cooldown <= 0:
		stamina = minf(maximum_stamina, stamina + 24.0 * delta)
	if stamina >= maximum_stamina * 0.2:
		stamina_exhausted = false

func heal(amount: float) -> void:
	if amount <= 0 or not is_finite(amount): return
	health = minf(maximum_health, health + amount)
	health_changed.emit(health, maximum_health)

func set_stamina(value: float) -> void:
	stamina = clampf(value,0.0,maximum_stamina)
	stamina_exhausted = stamina <= 0.01
	_sprint_cooldown = 0.7 if stamina_exhausted else 0.0

func _canonical_weapon(weapon_name: String) -> String:
	match weapon_name.to_lower():
		"wrench", "wpn-002", "扳手": return "wrench"
		"bat", "baseball_bat", "wpn-001", "球棒": return "bat"
		"pulse", "pulse_tool", "wpn-003", "電擊器": return "pulse"
	return ""

func grant_weapon(weapon_name: String) -> bool:
	var weapon: String = _canonical_weapon(weapon_name)
	if weapon.is_empty():
		return false
	var specification: Dictionary = WEAPONS[weapon]
	var kind: String = str(specification["kind"])
	var slot: Array = inventory[kind]
	if slot.has(weapon):
		return equip_weapon(weapon)
	var capacity: int = 2 if kind == "melee" else 1
	if slot.size() >= capacity:
		return false
	slot.append(weapon)
	inventory[kind] = slot
	return equip_weapon(weapon)

func clear_inventory() -> void:
	clear_combat()
	if is_instance_valid(_weapon_mount):
		_weapon_mount.transform = _weapon_rest_transform
	if is_instance_valid(_visual_root):
		_visual_root.rotation.z = 0.0
	inventory = {"melee": [], "ranged": []}
	equipped_weapon = ""
	pulse_energy = 12
	_update_weapon_visual()
	weapon_changed.emit("")

func equip_weapon(weapon_name: String) -> bool:
	var weapon: String = _canonical_weapon(weapon_name)
	if weapon.is_empty() or _attack_clock >= 0.0:
		return false
	var specification: Dictionary = WEAPONS[weapon]
	var slot: Array = inventory[str(specification["kind"])]
	if not slot.has(weapon):
		return false
	equipped_weapon = weapon
	_update_weapon_visual()
	weapon_changed.emit(weapon)
	return true

func _cycle_weapon() -> void:
	var available: Array = []
	available.append_array(inventory["melee"])
	available.append_array(inventory["ranged"])
	if available.is_empty():
		return
	var index: int = available.find(equipped_weapon)
	equip_weapon(str(available[(index + 1) % available.size()]))

func _update_weapon_visual() -> void:
	if not is_instance_valid(_weapon_mount):
		return
	if is_instance_valid(_weapon_visual):
		_weapon_visual.queue_free()
	_weapon_visual = null
	weapon_visual_available = false
	if equipped_weapon.is_empty():
		return
	var path: String = preload("res://scripts/world/street_props.gd").path(equipped_weapon)
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path) as PackedScene
		if scene != null:
			_weapon_visual = scene.instantiate() as Node3D
			if _weapon_visual != null:
				_weapon_mount.add_child(_weapon_visual)
				var grip_socket: Node3D = _find_named_node(_weapon_visual, "GripSocket")
				if grip_socket != null:
					_weapon_visual.position = -_weapon_visual.to_local(grip_socket.global_position)
				weapon_visual_available = true
				weapons_missing.erase(equipped_weapon)
	if not weapon_visual_available and not weapons_missing.has(equipped_weapon):
		weapons_missing.append(equipped_weapon)

func begin_attack() -> bool:
	if _brace_left > 0.0 or _grab_clock >= 0.0 or _hit_reaction > 0.19: return false
	if not controls_enabled or health <= 0.0 or is_instance_valid(mounted_vehicle) or _step_left > 0.0 or _attack_clock >= 0.0 or equipped_weapon.is_empty():
		return false
	if equipped_weapon == "pulse" and pulse_energy <= 0:
		return false
	if not weapon_visual_available:
		return false
	_finish_hold()
	_riposte = can_counter() and _has_line_of_sight(_counter_target)
	# 碰到任務尚未開放的物件會留下查重紀錄，但沒有實際命中，不能拿它墊連段。
	_follow = _combo_clock > 0.0 and _contact_made and _attack_weapon == equipped_weapon and _combo % 3 != 0
	_contact_made = false
	if _riposte:
		var to_guard := _counter_target.global_position - global_position
		to_guard.y = 0.0
		_facing = to_guard.normalized()
		_counter_left = 0.0
	_attack_weapon = equipped_weapon
	_attack_sequence += 1
	_attack_clock = 0.0
	_attack_hits.clear()
	last_attack_had_visual = _swing()
	if not last_attack_had_visual:
		_attack_clock = -1.0
		return false
	if is_instance_valid(_visual_root):
		_visual_root.rotation.y = atan2(_facing.x, _facing.z)
	if _attack_weapon == "pulse":
		pulse_energy -= 1
		var aim: Vector3 = -_camera.global_basis.z
		aim.y = 0.0
		if aim.length_squared() > 0.01:
			_facing = aim.normalized()
			_visual_root.rotation.y = atan2(_facing.x, _facing.z)
	attacked.emit(_attack_weapon)
	return true

## 依正式骨架的手部掛點量到，武器第一次橫過身前的時間和胸口轉得最快的時間不同。
## 以第一次接觸對齊命中窗開頭，才能在武器碰到目標的姿勢停住，第三擊保留迴身收招。
const CONTACT_FRAME := {"attack": 16.0, "attack2": 17.0, "attack3": 15.0, "smash": 28.0}

func _swing() -> bool:
	if motion == null: return false
	var specification: Dictionary = WEAPONS[_attack_weapon]
	if not _follow: _combo = 0
	var clip: String = "shoot" if _attack_weapon == "pulse" else ["attack", "attack2", "attack3"][_combo % 3]
	if _riposte: clip = "smash"
	if not motion.has(clip): clip = "attack"
	_combo += 1
	_combo_clock = 1.4
	if not CONTACT_FRAME.has(clip): return motion.act(clip)
	var contact: float = float(CONTACT_FRAME[clip]) / 60.0
	return motion.act(clip, clampf(contact / float(specification["start"]), 0.70, 2.65))

func _update_attack(delta: float) -> void:
	if _attack_clock < 0.0:
		return
	var specification: Dictionary = WEAPONS[_attack_weapon]
	var previous_clock: float = _attack_clock
	_attack_clock += delta
	var duration: float = float(specification["duration"])
	if _attack_clock >= float(specification["start"]) and previous_clock <= float(specification["end"]):
		_check_attack_targets(specification)
	if _attack_clock >= duration:
		_attack_clock = -1.0
		if _buffered:
			_buffered = false
			begin_attack()

func _check_attack_targets(specification: Dictionary) -> void:
	var candidates: Array[Node] = get_tree().get_nodes_in_group("damageable")
	var best_pulse_target: Node3D = null
	var best_distance: float = INF
	for candidate: Node in candidates:
		if candidate == self or not candidate is Node3D or not candidate.has_method("apply_hit"):
			continue
		var target_node: Node3D = candidate as Node3D
		var target_health: Variant = target_node.get("health")
		if target_health != null and float(target_health) <= 0.0:
			continue
		var identifier: int = target_node.get_instance_id()
		if _attack_hits.has(identifier):
			continue
		var difference: Vector3 = target_node.global_position - global_position
		var distance: float = difference.length()
		if distance > float(specification["reach"]) or absf(difference.y) > 2.0:
			continue
		difference.y = 0.0
		if difference.length_squared() > 0.01 and _facing.dot(difference.normalized()) < float(specification["cone"]):
			continue
		if not _has_line_of_sight(target_node):
			continue
		if _attack_weapon == "pulse":
			if distance < best_distance:
				best_distance = distance
				best_pulse_target = target_node
		else:
			_deliver_hit(target_node, float(specification["damage"]))
	if best_pulse_target != null and _attack_hits.is_empty():
		_deliver_hit(best_pulse_target, float(specification["damage"]))

func _has_line_of_sight(target_node: Node3D) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.1, target_node.global_position + Vector3.UP * 0.8)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return true
	var collider: Object = result.get("collider") as Object
	return collider == target_node or (collider is Node and target_node.is_ancestor_of(collider as Node))

func _deliver_hit(target_node: Node3D, damage: float) -> void:
	_attack_hits[target_node.get_instance_id()] = true
	var hit_id: String = "%s:%s" % [get_instance_id(), _attack_sequence]
	var health_before: Variant = target_node.get("health")
	var counter := _riposte and target_node == _counter_target
	var finisher := _attack_weapon != "pulse" and _follow and _combo == 3
	if counter: damage *= 1.50
	elif finisher: damage *= 1.30
	target_node.call("apply_hit", hit_id, str(get_instance_id()), damage * tool_damage_multiplier)
	# Only report impacts the target actually accepted (gates may refuse a hit).
	var health_after: Variant = target_node.get("health")
	if health_before == null or health_after == null or float(health_after) < float(health_before):
		if not _contact_made and motion and CONTACT_FRAME.has(motion.current) and _attack_clock < float(WEAPONS[_attack_weapon].start) + 0.025:
			motion.animator.seek(float(CONTACT_FRAME[motion.current]) / 60.0, true)
		_contact_made = true
		hit_landed.emit(target_node, damage * tool_damage_multiplier)
		if counter:
			punch_camera(_facing, 0.26)
			counter_landed.emit()
		elif finisher:
			punch_camera(_facing, 0.21)
			if target_node.has_method("drive_back"): target_node.drive_back(self, _facing, _attack_sequence)

func apply_hit(hit_id: String, _source_id: String, damage: float) -> void:
	if health <= 0.0 or _received_hits.has(hit_id) or damage <= 0.0:
		return
	_received_hits[hit_id] = true
	if _received_hits.size() > 128:
		_received_hits.erase(_received_hits.keys()[0])
	clear_combat()
	health = maxf(0.0, health - damage * incoming_damage_multiplier)
	_attack_clock = -1.0
	if is_instance_valid(_weapon_mount):
		_weapon_mount.transform = _weapon_rest_transform
	_hit_reaction = 0.34
	add_camera_shake(0.30)
	if motion: motion.act("hit_head" if _received_hits.size() % 2 == 0 and motion.has("hit_head") else "hit", 1.25, 0.05)
	health_changed.emit(health, maximum_health)
	if health <= 0.0:
		_attack_clock = -1.0
		defeated.emit()

func restore_health() -> void:
	clear_combat()
	health = maximum_health
	set_stamina(maximum_stamina)
	_received_hits.clear()
	controls_enabled = true
	if is_instance_valid(_visual_root):
		_visual_root.rotation.x = 0.0
		_visual_root.rotation.z = 0.0
	health_changed.emit(health, maximum_health)

func set_mounted(vehicle: Node3D, seat_position: Vector3, riding: bool = false) -> void:
	clear_combat()
	mounted_vehicle = vehicle
	_mounted_seat = seat_position
	_riding = riding
	_attack_clock = -1.0
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_collision):
		_collision.set_deferred("disabled", true)
	if is_instance_valid(_visual_root):
		_visual_root.visible = riding
		_visual_root.rotation.z = 0.0
		_weapon_mount.visible = false

func clear_mounted(exit_position: Vector3) -> void:
	mounted_vehicle = null
	_riding = false
	global_position = exit_position
	velocity = Vector3.ZERO
	collision_layer = 2
	collision_mask = 3
	if motion and motion.lock: motion.lock.reset()
	if is_instance_valid(_collision):
		_collision.set_deferred("disabled", false)
	if is_instance_valid(_visual_root):
		_visual_root.visible = true
		_visual_root.rotation.z = 0.0
		_weapon_mount.visible = true
	_play_animation("idle", true)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null

func _find_named_node(node: Node, requested: String) -> Node3D:
	if node is Node3D and str(node.name) == requested:
		return node as Node3D
	for child: Node in node.get_children():
		var found: Node3D = _find_named_node(child, requested)
		if found != null:
			return found
	return null

func _animation_name(requested: String) -> StringName:
	if not is_instance_valid(_animation_player):
		return &""
	for name_value: StringName in _animation_player.get_animation_list():
		var name_text: String = str(name_value).to_lower()
		if name_text == requested or name_text.ends_with("/" + requested) or name_text.ends_with("_" + requested):
			return name_value
	return &""

func _play_animation(requested: String, restart: bool = false) -> bool:
	if motion == null or not motion.has(requested):
		if not animations_missing.has(requested): animations_missing.append(requested)
		return false
	if requested == "idle": motion.move(0.0)
	elif restart or motion.current != requested: motion.act(requested)
	return true

