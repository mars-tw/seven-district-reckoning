extends AnimatableBody3D
## 轉運中心的廂車。沿路線開；柵欄或玩家的車擋在前面就停，停下來才上得了輪擋。

signal stopped(plate: String, how: String)
signal escaped(plate: String)

const Sites = preload("res://scripts/chapter2/sites.gd")
const SPEED := 7.6

class HitZone extends Node3D:
	var truck: Node
	var health: float:
		get: return truck.health if is_instance_valid(truck) else 0.0
	func apply_hit(hit_id: String, source: String, damage: float) -> void:
		truck.apply_hit(hit_id, source, damage)

var plate := ""
var wanted := false
var state := "parked" # parked, driving, blocked, gate, sealed, smashed, escaped
var health := 110.0
var route: PackedVector3Array = []
var gate_at := -1.0
var gate_closed := false
var depart_at := 0.0
var obstacle: Node3D
var walker: Node3D
var travelled := 0.0
var speed := 0.0
var label: Label3D
var _length := 0.0
var _side := 0.0
var _patience := 0.0
var _wheels: Array[Node3D] = []
var _hits: Dictionary = {}
var _clamp: Node3D
var _visual: Node3D


func setup(number: String, is_wanted: bool, path: PackedVector3Array, start: float, font: Font) -> void:
	plate = number
	wanted = is_wanted
	route = path
	depart_at = start
	name = "Truck_" + number
	collision_layer = 3 # 擋得住保全的視線，可以躲在車後。
	collision_mask = 0
	sync_to_physics = false
	for index: int in route.size() - 1: _length += route[index].distance_to(route[index + 1])
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.5, 5.9)
	shape.shape = box
	shape.position = Vector3(0, 1.45, 0.15)
	add_child(shape)
	_visual = Sites.model("truck_body")
	add_child(_visual)
	for spot: Vector3 in [Vector3(0.86, 0.38, 1.95), Vector3(-0.86, 0.38, 1.95), Vector3(0.86, 0.38, -1.75), Vector3(-0.86, 0.38, -1.75)]:
		var wheel := Sites.model("truck_wheel")
		wheel.position = spot
		if spot.x < 0: wheel.rotation.y = PI
		_visual.add_child(wheel)
		_wheels.append(wheel)
	for spot: Vector3 in [Vector3(1.4, 0, 2.2), Vector3(-1.4, 0, 2.2), Vector3(1.4, 0, 0), Vector3(-1.4, 0, 0), Vector3(1.4, 0, -1.9), Vector3(-1.4, 0, -1.9), Vector3(0, 0, 3.5), Vector3(0, 0, -3.2)]:
		var zone := HitZone.new()
		zone.truck = self
		zone.position = spot
		zone.add_to_group("damageable")
		add_child(zone)
	for side: float in [-1.0, 1.0]:
		var number_label := Label3D.new()
		number_label.text = number
		number_label.font = font
		number_label.font_size = 40
		number_label.pixel_size = 0.005
		number_label.modulate = Color("1c2a30")
		number_label.outline_size = 0
		number_label.double_sided = false
		number_label.position = Vector3(0, 0.44, -2.78) if side < 0 else Vector3(0, 0.92, 3.07)
		number_label.rotation.y = PI if side < 0 else 0.0
		if side > 0: number_label.modulate = Color("f2ead2")
		add_child(number_label)
	label = Label3D.new()
	label.font = font
	label.font_size = 34
	label.pixel_size = 0.011
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0, 3.35, 0)
	label.visibility_range_end = 60.0
	add_child(label)
	_place()


func still() -> bool:
	return state in ["parked", "blocked", "gate"]


func still_blocked() -> bool:
	return state == "blocked"


func done() -> bool:
	return state in ["sealed", "smashed", "escaped"]


func seal() -> void:
	if done(): return
	state = "sealed"
	speed = 0.0
	_clamp = Sites.model("wheel_clamp")
	_clamp.position = Vector3(1.10, 0.0, -1.75)
	add_child(_clamp)
	stopped.emit(plate, "sealed")


func apply_hit(hit_id: String, _source: String, damage: float) -> void:
	if done() or _hits.has(hit_id): return
	_hits[hit_id] = true
	health = maxf(0.0, health - damage)
	_visual.rotation.z = 0.03 if _hits.size() % 2 else -0.03
	if health <= 0.0:
		state = "smashed"
		speed = 0.0
		_visual.rotation = Vector3(0.035, 0, 0.05)
		_visual.position.y = -0.09
		stopped.emit(plate, "smashed")


func advance(clock: float, delta: float) -> void:
	if done(): return
	if state == "parked":
		if clock < depart_at: return
		state = "driving"
	var goal := SPEED
	if gate_closed and gate_at > travelled and gate_at - travelled < 5.5: goal = 0.0
	var reason := "gate" if goal == 0.0 else "driving"
	# 車頭前方有玩家的車就停；人站著只擋得住一下子，之後會繞過去。
	if is_instance_valid(obstacle) and _ahead(obstacle.global_position, 8.5, 2.3):
		goal = 0.0
		reason = "blocked"
	elif is_instance_valid(walker) and _ahead(walker.global_position, 5.5, 1.7):
		_patience += delta
		if _patience < 3.0:
			goal = 0.0
			reason = "blocked"
		else: _side = 2.7
	else:
		_patience = maxf(0.0, _patience - delta * 0.5)
		if _patience <= 0.0: _side = 0.0
	speed = move_toward(speed, goal, (9.0 if goal < speed else 3.4) * delta)
	state = reason if speed < 0.3 else "driving"
	travelled += speed * delta
	for wheel: Node3D in _wheels: wheel.rotation.x += speed * delta / 0.38 * (1.0 if wheel.position.x > 0 else -1.0)
	if travelled >= _length:
		state = "escaped"
		visible = false
		collision_layer = 0
		escaped.emit(plate)
		return
	_place(delta)


func _ahead(point: Vector3, reach: float, half_width: float) -> bool:
	var local := to_local(point)
	return local.z > 1.0 and local.z < reach and absf(local.x) < half_width


func _place(delta: float = 0.0) -> void:
	var remain := travelled
	for index: int in route.size() - 1:
		var from := route[index]
		var to := route[index + 1]
		var length := from.distance_to(to)
		if remain <= length or index == route.size() - 2:
			var direction := (to - from).normalized()
			var yaw := atan2(direction.x, direction.z)
			rotation.y = yaw if delta == 0.0 else lerp_angle(rotation.y, yaw, minf(1.0, delta * 3.2))
			var spot := from + direction * minf(remain, length) + Vector3(direction.z, 0, -direction.x) * _side
			global_position = spot if delta == 0.0 else global_position.lerp(spot, minf(1.0, delta * 6.0))
			return
		remain -= length


func remaining() -> float:
	return maxf(0.0, _length - travelled)
