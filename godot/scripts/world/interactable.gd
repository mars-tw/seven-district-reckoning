extends StaticBody3D
class_name DistrictObject

signal used(object_id: String)
signal destroyed(object_id: String)
signal hit_received(object_id: String)

var object_id: String = ""
var event_name: String = ""
var caption: String = ""
var destructible: bool = false
var health: float = 35.0
var initial_health: float = 35.0
var broken: bool = false
var collected: bool = false
var visual: Node3D
var text_label: Label3D
var consumed_hits: Dictionary = {}
var collision: CollisionShape3D
var initial_transform: Transform3D
var damage_gate: Callable
var non_solid: bool = false
## 敲壞後整片往後倒（招牌、機架），其他東西歪向一邊；不再把模型壓扁。
var falls: bool = false
var _settling: Tween
var _sign_light: OmniLight3D
var _sign_lit := false
## 東西底下的桌櫃，拿走東西後還在。
var stand: Node3D
## 委託沒開始前先收起來，連碰撞一起。
var put_away: bool = false


## 真正把接待站的招牌熄掉，原來的貼圖仍留在原處，讀檔時依任務重建。
func switch_power(on: bool) -> void:
	if not visual or object_id != "fake_sign": return
	if not _sign_light:
		_sign_light = OmniLight3D.new()
		_sign_light.name = "StationLight"
		_sign_light.light_color = Color("ff914c")
		_sign_light.omni_range = 5.8
		_sign_light.light_energy = 2.3
		_sign_light.position = Vector3(0, 1.55, 1.1)
		add_child(_sign_light)
	_sign_lit = on and not broken
	_sign_light.visible = _sign_lit
	for node: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		for slot: int in node.mesh.get_surface_count():
			var source := node.mesh.surface_get_material(slot) as BaseMaterial3D
			if not source or node.get_script() != null: continue
			var mat := source.duplicate() as BaseMaterial3D
			if _sign_lit:
				mat.emission_enabled = true
				mat.emission_texture = source.albedo_texture
				mat.emission = Color("ffd1a1")
				mat.emission_energy_multiplier = 0.52
			else:
				mat.emission_enabled = false
				mat.albedo_color = source.albedo_color * Color(0.43,0.45,0.5)
			node.set_surface_override_material(slot, mat)


func configure(id: String, text: String, event: String, model: PackedScene, size: Vector3, can_break: bool = false) -> void:
	object_id = id
	caption = text
	event_name = event
	destructible = can_break
	name = id
	collision_layer = 1
	collision_mask = 0
	collision = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position.y = size.y * 0.5
	add_child(collision)
	if model:
		visual = model.instantiate() as Node3D
		add_child(visual)
	text_label = Label3D.new()
	text_label.text = text
	text_label.font_size = 36
	text_label.pixel_size = 0.012
	text_label.outline_size = 6
	text_label.modulate = Color(1.0, 0.86, 0.40)
	text_label.position = Vector3(0, size.y + 0.45, 0)
	text_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text_label.no_depth_test = true
	if ResourceLoader.exists("res://assets/fonts/SevenDistrictSansTC-Regular.otf"):
		text_label.font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font
	add_child(text_label)
	add_to_group("interactables")
	if destructible:
		add_to_group("damageable")
	initial_transform = transform

func interact() -> void:
	if not collected:
		used.emit(object_id)

func apply_hit(hit_id: String, _source_id: String, damage: float) -> void:
	if not destructible or broken or consumed_hits.has(hit_id):
		return
	if damage_gate.is_valid() and not damage_gate.call(object_id):
		return
	consumed_hits[hit_id] = true
	health = maxf(0.0, health - damage)
	hit_received.emit(object_id)
	if visual:
		if _settling: _settling.kill()
		_settling = create_tween().bind_node(self)
		_settling.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		if health > 0:
			_settling.tween_property(visual, "rotation:z", -0.105, 0.06)
			_settling.tween_property(visual, "rotation:z", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			var landing := Vector3(-1.42, 0, 0.03) if falls else Vector3(0.05, 0, 0.30)
			_settling.tween_property(visual, "rotation", landing, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_settling.parallel().tween_property(visual, "position:y", 0.10 if falls else -0.03, 0.34)
			_settling.tween_property(visual, "rotation:x", landing.x + 0.085, 0.07)
			_settling.tween_property(visual, "rotation:x", landing.x, 0.09)
	if health <= 0:
		broken = true
		collision.set_deferred("disabled", true)
		text_label.text = caption + "｜壞了"
		text_label.modulate = Color(0.8, 0.8, 0.75)
		destroyed.emit(object_id)

func _pose_broken() -> void:
	if not visual: return
	visual.rotation = Vector3(-1.42, 0, 0.03) if falls else Vector3(0.05, 0, 0.30)
	visual.position.y = 0.10 if falls else -0.03

func put_out(value: bool) -> void:
	put_away = not value
	if visual: visual.visible = value
	if is_instance_valid(stand): stand.visible = value
	if collision: collision.set_deferred("disabled", put_away or broken or collected or non_solid)

func set_collected(value: bool) -> void:
	collected = value
	visible = not value
	if collision:
		collision.set_deferred("disabled", value or broken or non_solid or put_away)

func restore(data: Dictionary) -> void:
	if _settling: _settling.kill()
	health = float(data.get("health", initial_health))
	broken = bool(data.get("broken", false))
	collected = bool(data.get("collected", false))
	consumed_hits.clear()
	if collision:
		collision.set_deferred("disabled", broken or collected or non_solid or put_away)
	visible = not collected
	if visual:
		visual.scale = Vector3.ONE
		visual.rotation = Vector3.ZERO
		visual.position.y = 0.0
		if broken: _pose_broken()
	text_label.text = caption + ("｜壞了" if broken else "")

func state() -> Dictionary:
	return {"health": health, "broken": broken, "collected": collected}
