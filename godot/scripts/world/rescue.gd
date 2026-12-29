extends CharacterBody3D
class_name RescuePerson

signal safe_arrival(person_id: String)

var person_id: String
var target: Node3D
var safe_point := Vector3(-46, 0, 42)
var following: bool = false
var arrived: bool = false
var visual: Node3D
var label: Label3D
var motion: PeopleMotion

func configure(id: String, model: PackedScene) -> void:
	person_id = id
	name = id
	collision_layer = 2
	collision_mask = 1
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.75
	collision.shape = capsule
	collision.position.y = 0.88
	add_child(collision)
	attach_visual(model)
	label = Label3D.new()
	label.text = "受困者"
	label.position.y = 2.3
	label.font_size = 32
	label.pixel_size = 0.01
	label.modulate = Color(0.55, 1.0, 0.75)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if ResourceLoader.exists("res://assets/fonts/SevenDistrictSansTC-Regular.otf"):
		label.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font
	add_child(label)
	add_to_group("rescue_people")

## 讀檔、重試和重新開始都走這裡，頭上的字才會跟著狀態換。
func set_progress(is_following: bool, has_arrived: bool) -> void:
	following = is_following
	arrived = has_arrived
	label.text = "已安全抵達" if arrived else "受困者｜正在跟隨" if following else "受困者"

func attach_visual(model: PackedScene) -> void:
	if model == null or is_instance_valid(visual): return
	visual = model.instantiate() as Node3D
	add_child(visual)
	motion = PeopleMotion.attach(visual, self)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	var direction := Vector3.ZERO
	if following and target and not arrived:
		var offset: Vector3 = target.global_position - global_position
		offset.y = 0
		if offset.length() > 2.5:
			direction = offset.normalized()
		if global_position.distance_to(safe_point) < 4.5:
			arrived = true
			following = false
			label.text = "已安全抵達"
			safe_arrival.emit(person_id)
	velocity.x = direction.x * 4.0
	velocity.z = direction.z * 4.0
	if visual and direction.length() > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 9.0))
	move_and_slide()
	if motion:
		var real := get_real_velocity()
		motion.move(Vector2(real.x, real.z).length())
