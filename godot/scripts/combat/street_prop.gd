class_name SevenStreetProp
extends DistrictObject
## 前站外的長椅、安全帽和活動招牌。能被工具打翻，也能接住撞過來的人。
## 使用既有 objects 存檔，跟任務物件各自結算。翻倒後不再攔路或提供連擊。
const ITEMS := {
	"street_bench": ["推翻長椅", "r14/park_bench", Vector3(-30.5,0.05,-17.35), Vector3(1.62,0.87,0.54), 24.0],
	"street_helmet": ["打飛安全帽", "u14/helmet", Vector3(-27.6,0.05,-16.2), Vector3(0.31,0.34,0.37), 12.0],
	"street_sign": ["打翻立招牌", "r14/scam_c", Vector3(-24.7,0.05,-17.55), Vector3(0.77,1.29,0.59), 18.0],
}
var _player: SevenPlayer
var _clock := 0.0
var _direction := Vector3.FORWARD
var _previous_tip := Vector3.ZERO
var _stopped_at := INF
var _landed := false
var _hit_guard := false
var _pivot := Vector3.ZERO
var _half_width := 0.0
var _time_to_land := 0.0


static func place_at_gate(game: Node3D) -> void:
	for id: String in ITEMS:
		var row: Array = ITEMS[id]
		var prop := SevenStreetProp.new()
		var scene := load("res://assets/models/%s.glb" % row[1]) as PackedScene
		prop.configure(id, row[0], "street_hit", scene, row[3], true)
		prop.position = row[2]
		if id == "street_helmet":
			preload("res://scripts/world/people.gd")._finish_materials(prop.visual, false)
			prop.visual.rotation.y = -0.72
		prop._player = game.player
		prop.falls = true
		prop.initial_health = row[4]
		prop.health = row[4]
		prop.non_solid = id == "street_helmet"
		prop.collision.disabled = prop.non_solid
		prop.text_label.visible = false
		prop.text_label.font_size = 26
		prop.text_label.pixel_size = 0.007
		prop._time_to_land = 0.76 if prop.non_solid else 0.42 if id == "street_bench" else 0.33
		prop._pivot = Vector3.UP * row[3].y * 0.5
		prop._half_width = row[3].x * 0.5
		prop.process_mode = Node.PROCESS_MODE_PAUSABLE
		game.add_child(prop)
		prop.set_physics_process(false)
		game.objects[id] = prop
		game.targets[id] = prop.position


func impact_sound() -> String:
	match object_id:
		"street_bench": return "hit_wood"
		"street_helmet": return "hit_metal"
	return "break"


func impact_point() -> Vector3:
	return visual.to_global(_pivot)


func interact() -> void:
	if not broken and not collected and is_instance_valid(_player): _player.begin_attack()


func apply_hit(hit_id: String, source_id: String, damage: float) -> void:
	if broken or collected or damage <= 0 or consumed_hits.has(hit_id): return
	if not is_instance_valid(_player) or source_id != str(_player.get_instance_id()): return
	consumed_hits[hit_id] = true
	health = maxf(0.0, health - damage)
	hit_received.emit(object_id)
	if health > 0.0: return
	broken = true
	collision.set_deferred("disabled", true)
	text_label.visible = false
	_direction = (global_position - _player.global_position).slide(Vector3.UP).normalized()
	if _direction.is_zero_approx(): _direction = _player._facing
	_clock = 0.0
	_previous_tip = impact_point()
	set_physics_process(true)
	destroyed.emit(object_id)


func _physics_process(delta: float) -> void:
	if not broken: return
	_clock += delta
	var elapsed := maxf(_clock - 0.066, 0.0)
	var t := minf(elapsed / _time_to_land, 1.0)
	var rebound := clampf((elapsed - _time_to_land) / (0.24 if non_solid else 0.15), 0.0, 1.0)
	var lift := 4.0 * rebound * (1.0 - rebound)
	var travel := 0.0
	if non_solid:
		# 帽殼沿著敲擊方向翻滾，落地後再短跳一次。
		travel = 3.25 * t + 0.43 * rebound
		var spin := Basis(Vector3.UP.cross(_direction), TAU * t + PI * 0.50 * rebound)
		var height := 4.905 * elapsed * maxf(_time_to_land - elapsed, 0.0) + 0.105 * lift
		visual.transform = Transform3D(spin, _direction * minf(travel, _stopped_at) + _pivot - spin * _pivot + Vector3.UP * height)
	else:
		# 椅腳或招牌底沿撐地，倒下時繞底邊轉，落地後反彈。椅身較重，平移較短。
		var extent := _half_width * absf(_direction.x) + float(ITEMS[object_id][3].z) * 0.5 * absf(_direction.z)
		var angle := (PI * 0.5 - 0.045) * (t * 0.25 + t * t * 0.75) - 0.13 * lift
		var turn := Basis(Vector3.UP.cross(_direction), angle)
		travel = (0.24 if object_id == "street_bench" else 0.42) * (1.0 - (1.0 - t) * (1.0 - t))
		var bottom := _direction * extent
		visual.transform = Transform3D(turn, bottom - turn * bottom + _direction * minf(travel, _stopped_at))
	if t > 0.0 and not _hit_guard and _stopped_at == INF:
		_sweep(impact_point() if non_solid else visual.to_global(_pivot * 1.76), travel)
	if t >= 1.0 and not _landed:
		_landed = true
		if is_instance_valid(_player): _player.prop_landed.emit(impact_point(), impact_sound())
	if rebound >= 1.0: set_physics_process(false)


func _sweep(tip: Vector3, travel: float) -> void:
	# 掃過實際移動區段。先遇到牆就停，不能隔牆絆倒人，也不會撞到路人就扣血。
	var query := PhysicsRayQueryParameters3D.create(_previous_tip, tip, 3, [get_rid(), _player.get_rid()])
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	_previous_tip = tip
	if result.is_empty(): return
	_stopped_at = travel
	var guard := result.get("collider") as SevenGuard
	if not guard or guard.health <= 0.0 or not guard.visible: return
	_hit_guard = true
	guard.stumble_from_prop(global_position)


func restore(data: Dictionary) -> void:
	set_physics_process(false)
	_clock = 0.0
	_landed = false
	_hit_guard = false
	_stopped_at = INF
	super.restore(data)
	text_label.visible = false


func _pose_broken() -> void:
	# 舊存檔不需要任何新欄位。重新進場只保留倒地結果，不重播碰撞與聲音。
	var turn := Basis(Vector3.RIGHT, -1.50)
	var height := 0.19 if non_solid else float(ITEMS[object_id][3].z) * 0.5
	visual.transform = Transform3D(turn, Vector3(0,height,-0.3))
