extends SkeletonModifier3D
## 只在原動作上補肩頸、換氣與承重。掛在腳掌鎖定之前，離開走路或待機就交回原動畫。

var _actor: Node3D
var _player: AnimationPlayer
var _bones := {}
var _age := 0.0
var _left_mid := 0.25
var _stride := 0.0
var _pace := 1.0
var _side := 1.0
var _mei := false


func _ready() -> void:
	_actor = owner as Node3D
	var skeleton := get_skeleton()
	if not _actor or not skeleton: return
	var players := _actor.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty(): return
	for key: String in ["pelvis", "spine_01", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r", "upperarm_l", "lowerarm_l", "lowerarm_r", "hand.l", "hand.r"]:
		var id := skeleton.find_bone(key)
		if id < 0: return
		_bones[key] = id
	var kind := str(_actor.get_meta("body", "hero_human"))
	var seed_value := kind.hash()
	_mei = kind == "mei_human"
	_side = -1.0 if seed_value % 2 == 0 else 1.0
	_age = float(seed_value % 71) * 0.087
	_pace = 0.88 + float(seed_value % 11) * 0.021
	_left_mid = Gait.new(kind).left_mid("walk")
	_player = players[0] as AnimationPlayer


func _turn(skeleton: Skeleton3D, bone: String, pitch: float, yaw: float, roll: float) -> void:
	var id: int = _bones[bone]
	var pose := skeleton.get_bone_global_pose(id)
	pose.basis = Basis.from_euler(Vector3(pitch, yaw, roll)) * pose.basis
	skeleton.set_bone_global_pose(id, pose)


func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.active or not _actor.is_visible_in_tree(): return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(_actor.global_position) > 24.0 * 24.0: return
	var clip := _player.current_animation.get_file()
	if clip not in ["idle", "walk", "talk"]: return
	var skeleton := get_skeleton()
	var fitting := _actor.has_meta("fitting")
	_age += clampf(delta, 0.0, 0.08) * _pace * minf(1.0, absf(_player.get_playing_speed()))
	# 吸氣短、吐氣長，肩胛在胸廓之後才抬起。每個人錯開呼吸與左右換重心的節奏。
	var phase := _age * TAU / 3.9
	var breath := sin(phase + 0.18 * sin(phase))
	var shoulders := sin(phase - 0.34)
	var rest := _side * (0.34 + 0.66 * sin(_age * 0.88))
	var look := fposmod(_age, 8.7)
	var glance := _side * (smoothstep(1.5, 2.1, look) - smoothstep(3.2, 3.95, look))
	glance -= _side * 0.6 * (smoothstep(5.9, 6.4, look) - smoothstep(6.8, 7.45, look))
	# 以各角色實際左腳支撐中點為準。換步時骨盆先移，胸口逆向轉，視線保持穩定。
	_stride = move_toward(_stride, 1.0 if clip == "walk" else 0.0, delta * 6.0)
	var cycle := TAU * (_player.current_animation_position / maxf(0.01, _player.current_animation_length) - _left_mid)
	var support := cos(cycle) * _stride
	var swing := sin(cycle) * _stride
	var sway := lerpf(rest, 0.0, _stride)
	# 只有帶腳掌鎖定的角色能動骨盆。站在店門口直接播動畫的角色只調上半身。
	var lock := skeleton.get_node_or_null("FootLock") as FootLock
	if lock and lock.active and lock.grounded:
		var pelvis: int = _bones.pelvis
		var weight := skeleton.get_bone_pose_position(pelvis)
		weight.x += sway * 0.016 + support * 0.014
		skeleton.set_bone_pose_position(pelvis, weight)
	var still := 1.0 - _stride
	_turn(skeleton, "spine_01", -0.043 * still, 0.045 * sway, -0.045 * sway - 0.039 * support)
	_turn(skeleton, "spine_03", -0.024 * breath, 0.036 * glance - 0.057 * swing, 0.022 * sway + 0.026 * support)
	_turn(skeleton, "clavicle_l", 0.0, -0.014 * breath, 0.024 * shoulders - 0.046 * sway)
	_turn(skeleton, "clavicle_r", 0.0, 0.014 * breath, -0.024 * shoulders - 0.036 * sway)
	var yaw := 0.23 * glance + 0.045 * swing
	if fitting: yaw = -0.135 + 0.10 * glance
	elif _mei and clip == "talk": yaw = 0.185 + 0.07 * glance
	_turn(skeleton, "neck_01", -0.061 * still + 0.012 * breath, yaw * 0.38, 0.021 * sway)
	_turn(skeleton, "head", -0.086 * still + 0.012 * breath + 0.019 * absf(glance), yaw * 0.62, -0.025 * glance)
	if clip == "idle":
		# 外送包在左腰，左肘稍向外讓出空間，雙手的彎曲角度錯開。
		_turn(skeleton, "upperarm_l", -0.037, 0.0, 0.069 if fitting else 0.027)
		_turn(skeleton, "lowerarm_l", (-0.28 if fitting else -0.12) - 0.04 * breath, 0.0, 0.0)
		_turn(skeleton, "lowerarm_r", -0.092 + 0.03 * shoulders, 0.0, 0.0)
		if str(_actor.get_meta("body", "")) == "hero_human":
			# 放鬆手腕，從試穿鏡頭能看見指間的空隙。拿工具或出招使用原本的握姿。
			_turn(skeleton, "hand.l", 0.045, -0.66 if fitting else -0.40, 0.12)
			_turn(skeleton, "hand.r", 0.018, 0.39 if fitting else 0.28, -0.08)
