extends SkeletonModifier3D
## 根據肩、肘和腕的實際長度架手。衝刺與倒地用原動作，近身才做上半身修正。
const Arm = preload("res://scripts/combat/hold_pose.gd")
# 身體前傾、左右轉向、肩線高低，左腕與右腕相對第三節脊椎的位置。
const POSES := {
	"collector": [Vector3(0.05,-0.35,-0.04), Vector3(0.16,0.14,0.54), Vector3(-0.28,-0.11,0.18)],
	"runner": [Vector3(0.22,0.21,0.11), Vector3(0.22,0.16,0.32), Vector3(-0.12,0.25,0.43)],
	"brute": [Vector3(-0.07,0.02,0.0), Vector3(0.41,-0.12,0.31), Vector3(-0.41,-0.12,0.31)],
	"rider": [Vector3(0.26,-0.13,-0.14), Vector3(0.31,0.0,0.48), Vector3(-0.25,0.04,0.52)],
	"boss": [Vector3(-0.05,0.32,0.03), Vector3(-0.02,0.05,0.30), Vector3(-0.11,0.31,0.23)],
}
var fighter: Node3D
var style: String
var _arms: Array[PackedInt32Array] = []
var _chest := -1
var _neck := -1
var _weight := 1.0


func attach(rig: Skeleton3D, actor: Node3D, key: String) -> void:
	fighter = actor
	style = key
	_chest = rig.find_bone("spine_03")
	_neck = rig.find_bone("neck_01")
	for side: String in ["l", "r"]:
		var chain := PackedInt32Array([rig.find_bone("upperarm_" + side),
			rig.find_bone("lowerarm_" + side), rig.find_bone("hand." + side)])
		if chain.has(-1) or _chest < 0 or _neck < 0 or not POSES.has(key):
			queue_free()
			return
		_arms.append(chain)
	rig.add_child(self)


func _turn(rig: Skeleton3D, bone: int, angles: Vector3) -> void:
	var joint := rig.get_bone_global_pose(bone)
	joint.basis = Basis.from_euler(angles) * joint.basis
	rig.set_bone_global_pose(bone, joint)


func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(fighter) or not fighter.is_visible_in_tree() or not fighter.motion: return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(fighter.global_position) > 24.0 * 24.0: return
	var rig := get_skeleton()
	var clip: String = fighter.motion.current
	if clip in ["hit", "hit_head"]:
		# 命中時肩與頭分兩拍回彈，架開扣臂時仍由原本的動作接手。
		if fighter._stagger > 0.52: return
		var t := clampf(fighter._stagger / 0.42, 0.0, 1.0)
		var kick: float = t * sin((1.0 - t) * 5.4 + 0.65)
		var side := 1.0 if clip == "hit" else -1.0
		_turn(rig, _chest, Vector3(-0.21, side * 0.32, side * 0.12) * kick)
		_turn(rig, _neck, Vector3(-0.19, side * 0.3, side * 0.12) * kick)
		return
	if clip not in ["idle", "walk", "torch", "run", "punch", "attack", "hook"]: return
	var desired := 0.68 if clip == "walk" else 0.32 if clip == "run" else 1.0
	var pose: Array = POSES[style]
	var lean: Vector3 = pose[0]
	var fake := 0.0
	if fighter._attack_clock >= 0.0:
		var phase: float = fighter._attack_clock / fighter._contact_at
		if style == "rider":
			# 先壓肩，再跟著跨步向前頂。
			var rush := smoothstep(0.25, 0.85, phase) * (1.0 - smoothstep(1.0, 1.65, phase))
			_turn(rig, _chest, Vector3(0.36, -0.22, -0.14) * rush)
			_turn(rig, _neck, Vector3(-0.23, 0.15, 0.11) * rush)
		if style == "boss":
			# 左手先探一下，後手才是有傷害的那一下。
			fake = smoothstep(0.0, 0.29, phase) * (1.0 - smoothstep(0.29, 0.58, phase))
			lean.y -= fake * 0.47
		desired = 1.0 - smoothstep(0.43 if style == "boss" else 0.0, 0.78, phase)
		_weight = desired
	else:
		_weight = move_toward(_weight, desired, 7.0 * delta)
	if _weight <= 0.001: return
	_turn(rig, _chest, lean * _weight)
	_turn(rig, _neck, -lean * 0.68 * _weight)
	var chest := rig.get_bone_global_pose(_chest).origin
	for i: int in 2:
		var arm := _arms[i]
		var goal: Vector3 = chest + pose[i + 1]
		if i == 0: goal += Vector3(0.09,0.16,0.30) * fake
		var from := rig.get_bone_global_pose(arm[2]).origin
		Arm.bend_arm(rig, arm, from.lerp(goal, _weight), Vector3(0.52 if i == 0 else -0.52, -1, -0.16))
