extends CharacterBody3D
## 要帶走的人。跟著玩家走，被保全看到會慌；安全值歸零算失散，不呈現傷亡。

signal lost(id: String)
signal boarded(id: String)
signal arrived(id: String)

var id := ""
var speed := 3.0
var riding := false
var following := false
var waiting := false
var done := false
var nerve := 100.0
var seen := false
var leader: Node3D
var car: Node3D
var goal := Vector3.INF
var companion := false
var tired := false
var label: Label3D
var visual: Node3D
var motion: PeopleMotion
var note := ""
var _crumbs: Array[Vector3] = [] # 帶路的人走過的腳印；跟著腳印走，不會直線撞進花台或牆角。


func setup(row: Dictionary, model: Node3D, font: Font, name_text: String) -> void:
	id = row["id"]
	speed = float(row["speed"])
	name = "Evacuee_" + id
	collision_layer = 0
	collision_mask = 1
	add_to_group("rescue_npcs")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.65
	shape.shape = capsule
	shape.position.y = 0.84
	add_child(shape)
	visual = model
	add_child(visual)
	motion = PeopleMotion.attach(visual, self)
	label = Label3D.new()
	label.font = font
	label.font_size = 30
	label.pixel_size = 0.009
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 2.15
	label.text = name_text
	label.modulate = Color("bff2cf")
	add_child(label)


func follow(player: Node3D) -> void:
	leader = player
	_crumbs.clear()
	following = true
	waiting = false


func toggle_wait() -> void:
	waiting = not waiting


func _physics_process(delta: float) -> void:
	if not is_on_floor(): velocity.y -= 18.0 * delta
	else: velocity.y = minf(velocity.y, 0.0)
	var move := Vector3.ZERO
	note = ""
	if following and not done and is_instance_valid(leader):
		_drop_crumb()
		if riding and is_instance_valid(car) and global_position.distance_to(car.global_position) < 6.5 and car.get_speed_kmh() < 6.0:
			move = car.global_position - global_position
			note = "上車"
			if move.length() < 2.6:
				_finish()
				boarded.emit(id)
				return
		elif not riding and goal.is_finite() and Vector2(global_position.x - goal.x, global_position.z - goal.z).length() < 4.5:
			_finish()
			arrived.emit(id)
			return
		elif not waiting:
			move = leader.global_position - global_position
			var gap := Vector2(move.x, move.z).length()
			if gap < 2.2:
				move = Vector3.ZERO
				_crumbs.clear()
			elif not _crumbs.is_empty() and not _clear_path(leader.global_position): move = _crumbs[0] - global_position
			elif id == "hao" and not companion and gap > 9.0:
				move = Vector3.ZERO
				note = "不敢一個人走"
	move.y = 0.0
	if move.length() > 0.1:
		move = _around(move.normalized())
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(move.x, move.z), minf(1.0, delta * 9.0))
	velocity.x = move.x * speed
	velocity.z = move.z * speed
	move_and_slide()
	if following and not done:
		if seen: nerve -= (11.0 if companion and id == "hao" else 15.0) * delta
		elif tired: nerve = maxf(20.0, nerve - 1.4 * delta)
		else: nerve = minf(100.0, nerve + 7.0 * delta)
		if nerve <= 0.0:
			nerve = 0.0
			following = false
			done = true
			lost.emit(id)
	if motion:
		var real := get_real_velocity()
		motion.move(Vector2(real.x, real.z).length())


func _drop_crumb() -> void:
	var here := leader.global_position
	if _crumbs.is_empty() or _crumbs[-1].distance_to(here) > 0.8: _crumbs.append(here)
	if _crumbs.size() > 240: _crumbs.pop_front()
	while not _crumbs.is_empty() and Vector2(_crumbs[0].x - global_position.x, _crumbs[0].z - global_position.z).length() < 0.75: _crumbs.pop_front()


## 身體兩側都通才算直線走得過去。
func _clear_path(to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var direction := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
	var side := Vector3(direction.z, 0, -direction.x).normalized() * 0.34
	for offset: Vector3 in [side, -side]:
		var start := global_position + Vector3.UP * 0.4 + offset
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + direction, 1)).is_empty(): return false
	return true


func _finish() -> void:
	done = true
	following = false
	seen = false


func _around(direction: Vector3) -> Vector3:
	var start := global_position + Vector3.UP * 0.6
	var space := get_world_3d().direct_space_state
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
		var turned := direction.rotated(Vector3.UP, angle)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + turned * 1.5, 1)).is_empty(): return turned
	return direction


