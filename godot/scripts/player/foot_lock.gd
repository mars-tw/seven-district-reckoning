class_name FootLock
extends SkeletonModifier3D
signal stepped(foot: int)
## 腳踩到地上就釘住，直到抬起來為止。
## 動作檔的步伐速度和人實際走的速度不可能每一刻都一樣，轉彎、煞停時差最多，腳就會在地上滑。
## 這裡在動作播完之後，把踩著地的那隻腳掌留在原地，腿再用兩段反向運算接回去。

const LEGS := [["thigh_l", "calf_l", "foot_l", "ball_l"], ["thigh_r", "calf_r", "foot_r", "ball_r"]]
## 腳掌離地多少以內算踩著。
const TOUCH := 0.030
## 拉太遠就放掉重踩，不會把腿拉直。
const REACH := 0.34
## 補一步要幾秒。
const STEP := 0.19
## 一格之內移動超過這麼遠，就是被瞬間移走的，不是走過去的。
const JUMP := 1.2

var body: Node3D
## 人在不在地上；下階梯那種一瞬間的離地不算。
var grounded := true:
	set(value):
		if value: _air = 0.0
		grounded = value or _air < 0.12
var _air := 0.0
## 量測用：每隻腳現在踩著嗎、在世界的哪裡。
var planted := [false, false]
var shown := [Vector3.ZERO, Vector3.ZERO]
var _bones: Array = []
var _rest_height := [0.04, 0.04]
var _lock := [Vector3.ZERO, Vector3.ZERO]
var _offset := [Vector3.ZERO, Vector3.ZERO]
var _held := [0.0, 0.0]
var _step := [-1.0, -1.0]
var _from := [Vector3.ZERO, Vector3.ZERO]
## 人站定了：腳要踩回站姿的位置。
var settled := false
var _at := Vector3.INF


static func attach(model: Node, owner_body: Node3D) -> FootLock:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty(): return null
	var skeleton := skeletons[0] as Skeleton3D
	for leg: Array in LEGS:
		for bone: String in leg:
			if skeleton.find_bone(bone) < 0: return null
	var lock := FootLock.new()
	lock.name = "FootLock"
	lock.body = owner_body
	skeleton.add_child(lock)
	return lock


func reset() -> void:
	planted = [false, false]
	_offset = [Vector3.ZERO, Vector3.ZERO]
	_step = [-1.0, -1.0]


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or not is_instance_valid(body): return
	if _bones.is_empty():
		for index: int in 2:
			var row: Array[int] = []
			for bone: String in LEGS[index]: row.append(skeleton.find_bone(bone))
			_bones.append(row)
			_rest_height[index] = (skeleton.global_transform * skeleton.get_bone_global_rest(row[3]).origin).y - body.global_position.y
	var world := skeleton.global_transform
	var inverse := world.affine_inverse()
	var floor_height := body.global_position.y
	# 被帶到別的地方：舊的落腳點作廢，不然腿會被拉平。
	if _at.distance_to(body.global_position) > JUMP: reset()
	_at = body.global_position
	_air += delta
	for index: int in 2:
		var row: Array[int] = _bones[index]
		var ball := world * skeleton.get_bone_global_pose(row[3]).origin
		var low := ball.y - floor_height < float(_rest_height[index]) + TOUCH
		if _step[index] >= 0.0:
			# 換一步：腳抬起來，走一小段弧線，放到動作要它在的地方。
			_step[index] += delta / STEP
			var t := clampf(_step[index], 0.0, 1.0)
			_offset[index] = _from[index] * (1.0 - smoothstep(0.0, 1.0, t))
			# 離地快、落地也快，中間都懸著，不會貼著地拖過去。
			_offset[index].y = (1.0 - pow(absf(t * 2.0 - 1.0), 7.0)) * clampf(0.045 + _from[index].length() * 0.18, 0.045, 0.12) + maxf(0.0, floor_height + float(_rest_height[index]) - ball.y)
			if t >= 1.0:
				_step[index] = -1.0
				_offset[index] = Vector3.ZERO
				planted[index] = grounded and low
				_lock[index] = ball
				_held[index] = 0.0
		elif grounded and low:
			if not planted[index]:
				planted[index] = true
				_held[index] = 0.0
				_lock[index] = ball + _offset[index] # 從現在畫面上的位置釘住，不會跳一下
				stepped.emit(index)
			_held[index] += delta
			var pull: Vector3 = _lock[index] - ball
			pull.y = 0.0
			_offset[index] = pull
			var other: bool = _step[1 - index] >= 0.0
			# 拉太遠，或人已經站定、腳卻不在該站的位置：抬腳踩過去，不是用拖的。
			if pull.length() > REACH or not other and (pull.length() > 0.20 or settled and pull.length() > 0.045 and _held[index] > 0.10 + 0.16 * index):
				_step[index] = 0.0
				_from[index] = pull
				planted[index] = false
		else:
			planted[index] = false
			_offset[index] *= exp(-delta * 13.0)
		var shift: Vector3 = _offset[index]
		if shift.length_squared() > 0.000004: _solve(skeleton, row, inverse.basis * shift)
		shown[index] = world * skeleton.get_bone_global_pose(row[3]).origin


## 把腳踝搬 shift 這麼遠，膝蓋維持原本彎的方向，腳掌角度不變。
func _solve(skeleton: Skeleton3D, row: Array[int], shift: Vector3) -> void:
	var thigh := skeleton.get_bone_global_pose(row[0])
	var calf := skeleton.get_bone_global_pose(row[1])
	var foot := skeleton.get_bone_global_pose(row[2])
	var hip := thigh.origin
	var knee := calf.origin
	var upper := hip.distance_to(knee)
	var lower := knee.distance_to(foot.origin)
	var way := foot.origin + shift - hip
	var reach := clampf(way.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.999)
	var toward := way.normalized()
	var bend := knee - hip
	bend -= toward * bend.dot(toward)
	if bend.length_squared() < 0.00001: bend = skeleton.global_transform.basis.inverse() * body.global_basis.z
	bend = bend.normalized()
	var along := (upper * upper + reach * reach - lower * lower) / (2.0 * reach)
	var new_knee := hip + toward * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
	var ankle := hip + toward * reach
	thigh.basis = Basis(Quaternion((knee - hip).normalized(), (new_knee - hip).normalized())) * thigh.basis
	calf.basis = Basis(Quaternion((foot.origin - knee).normalized(), (ankle - new_knee).normalized())) * calf.basis
	calf.origin = new_knee
	foot.origin = ankle
	skeleton.set_bone_global_pose(row[0], thigh)
	skeleton.set_bone_global_pose(row[1], calf)
	skeleton.set_bone_global_pose(row[2], foot)
