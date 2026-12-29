extends SkeletonModifier3D
## 保留原動作的腿、腰及手指。前臂先合在胸前架開來拳，再扣住對方上臂，放手後接回收勢。

var opponent: Node3D
var facing := Vector3.FORWARD
var clasp := false
var _chains: Array[PackedInt32Array] = []

func fit(skeleton: Skeleton3D) -> bool:
	for side: String in ["l", "r"]:
		var chain := PackedInt32Array([skeleton.find_bone("upperarm_" + side),
			skeleton.find_bone("lowerarm_" + side), skeleton.find_bone("hand." + side)])
		if chain.has(-1): return false
		_chains.append(chain)
	active = false
	skeleton.add_child(self)
	return true

func reach(direction: Vector3, person: Node3D, weight: float) -> void:
	facing = direction
	opponent = person
	clasp = is_instance_valid(person)
	influence = clampf(weight, 0.0, 1.0)
	active = influence > 0.001

func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	if not is_instance_valid(rig) or (clasp and not is_instance_valid(opponent)): return
	var across := Vector3.UP.cross(facing)
	var inverse := rig.global_transform.affine_inverse()
	for i: int in 2:
		var chain := _chains[i]
		var side := across if i == 0 else -across
		var shoulder := rig.get_bone_global_pose(chain[0])
		var from := rig.global_transform * shoulder.origin
		var goal := from + facing * 0.34 - side * 0.18 + Vector3.UP * (0.16 if i == 0 else 0.015)
		if clasp:
			goal = opponent.global_position - facing * 0.18 + side * 0.19 + Vector3.UP * (1.18 if i == 0 else 1.26)
		bend_arm(rig, chain, inverse * goal, inverse.basis * (side * 0.60 + Vector3.DOWN))


## 同一套雙節解算也供對手護臉。輸入與輸出都在骨架座標，保留每具模型的臂長。
static func bend_arm(rig: Skeleton3D, chain: PackedInt32Array, goal: Vector3, guide: Vector3) -> void:
	var shoulder := rig.get_bone_global_pose(chain[0])
	var elbow := rig.get_bone_global_pose(chain[1])
	var wrist := rig.get_bone_global_pose(chain[2])
	var upper := shoulder.origin.distance_to(elbow.origin)
	var lower := elbow.origin.distance_to(wrist.origin)
	var offset := goal - shoulder.origin
	if offset.length_squared() < 0.0001: return
	var distance := clampf(offset.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
	var way := offset.normalized()
	var pole := guide.slide(way).normalized()
	if pole.length_squared() < 0.0001: return
	var along := (upper * upper + distance * distance - lower * lower) / (2.0 * distance)
	var joint := shoulder.origin + way * along + pole * sqrt(maxf(0.0, upper * upper - along * along))
	var end := shoulder.origin + way * distance
	var turn := Basis(Quaternion((wrist.origin - elbow.origin).normalized(), (end - joint).normalized()))
	shoulder.basis = Basis(Quaternion((elbow.origin - shoulder.origin).normalized(), (joint - shoulder.origin).normalized())) * shoulder.basis
	elbow.basis = turn * elbow.basis
	elbow.origin = joint
	wrist.basis = turn * wrist.basis
	wrist.origin = end
	rig.set_bone_global_pose(chain[0], shoulder)
	rig.set_bone_global_pose(chain[1], elbow)
	rig.set_bone_global_pose(chain[2], wrist)
