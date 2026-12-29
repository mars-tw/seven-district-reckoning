class_name HitFeedback
extends Node3D
## 打擊感：命中的瞬間兩邊都停一下、火花炸開照亮旁邊、鏡頭往打擊方向頂、對方往後退，聲音照打到什麼換。
## 不改傷害、不改命中判定，也不動 Engine.time_scale。

signal combo_changed(count: int)

const COMBO_WINDOW := 1.6
const FLASH_TIME := 0.09
const SPARK_TIME := 0.34

var combo: int = 0
var spawned_effects: int = 0
var last_sound := ""
var _combo_clock: float = 0.0
var _flash_material: StandardMaterial3D
var _player: Node3D
var _sounds: Node
var _rng := RandomNumberGenerator.new()
var _flashes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []


func setup(player: Node3D, sounds: Node = null) -> void:
	_player = player
	_sounds = sounds
	if player.has_signal("parried") and not player.is_connected("parried", _on_parry):
		player.connect("parried", _on_parry)
		player.connect("prop_struck", _on_prop_struck)
		player.connect("prop_landed", _on_prop_landed)
		player.connect("floor_impact", _on_floor_impact)
		player.connect("blow_received", _on_blow_received)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.seed = 7
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(1.0, 0.93, 0.78, 0.45)


func _on_parry() -> void:
	if _sounds: _sounds.play("hit_metal", 1.18, -4.0)
	_spawn_spark(_player.global_position + _player._facing * 0.40 + Vector3.UP * 1.38, false, true)


func _on_prop_struck(prop: Node3D) -> void:
	var street := prop.has_method("impact_point")
	var point: Vector3 = prop.impact_point() if street else prop.global_position + Vector3.UP * 0.88
	_spawn_spark(point, true, false)
	if _sounds: _sounds.play(prop.impact_sound() if street else "break" if prop.broken else "hit_metal", 0.88)


func _on_prop_landed(point: Vector3, material_sound: String) -> void:
	if _player.global_position.distance_squared_to(point) > 100.0: return
	if _sounds: _sounds.play(material_sound, 0.76, -5.0)
	if material_sound != "hit_metal": _player.add_camera_shake(0.11)


func _on_floor_impact(point: Vector3) -> void:
	if _player.global_position.distance_squared_to(point) > 9.0 * 9.0: return
	_player.punch_camera(Vector3.DOWN, 0.16)
	_player.add_camera_shake(0.15)
	if _sounds: _sounds.play("hit_body", 0.73, -3.0)


func _on_blow_received(direction: Vector3, power: float) -> void:
	reset_combo()
	_spawn_spark(_player.global_position + Vector3.UP * 1.26 - direction * 0.3, power >= 16.0, true)
	if _sounds: _sounds.play("hurt", 0.92 if power >= 16.0 else 1.0, -2.0)


func on_hit(target: Node3D, damage: float) -> void:
	if not is_instance_valid(target): return
	var way := Vector3.FORWARD
	if is_instance_valid(_player):
		way = target.global_position - _player.global_position
		way.y = 0.0
		way = way.normalized() if way.length_squared() > 0.01 else Vector3.FORWARD
	var person := target.has_method("take_impact")
	var down: bool = target.get("health") != null and float(target.get("health")) <= 0.0
	var heavy := damage >= 30.0 or (person and down)
	var slam: bool = person and target.has_method("on_ground") and target.on_ground()
	var point := target.global_position + Vector3.UP * (0.23 if slam else 1.25 if person else 0.95)
	if target.has_method("impact_point"): point = target.impact_point()
	elif person: point += way * (0.32 if slam else -0.35)
	_spawn_spark(point, heavy, person)
	_flash(target)
	var pause := 0.13 if slam or (person and down) else 0.10 if heavy else 0.066
	if person: target.call("take_impact", way, 4.9 if heavy else 2.8, pause)
	if is_instance_valid(_player):
		if _player.has_method("add_camera_shake"): _player.call("add_camera_shake", 0.17 if not heavy else 0.25)
		if _player.has_method("punch_camera"): _player.call("punch_camera", Vector3.DOWN if slam else way, 0.24 if slam else 0.10 if not heavy else 0.17)
		if _player.has_method("hit_pause"): _player.call("hit_pause", pause)
	last_sound = "hit_body" if person else "break" if down else "hit_metal" if str(target.name).begins_with("equipment") or str(target.name).contains("truck") else "hit_wood"
	if target.has_method("impact_sound"): last_sound = target.impact_sound()
	if _sounds: _sounds.play(last_sound, 0.78 if slam else 0.92 if heavy else 1.0)
	combo += 1
	_combo_clock = COMBO_WINDOW
	combo_changed.emit(combo)


func reset_combo() -> void:
	if combo == 0: return
	combo = 0
	_combo_clock = 0.0
	combo_changed.emit(0)


func _process(delta: float) -> void:
	for index: int in range(_flashes.size() - 1, -1, -1):
		_flashes[index]["time"] = float(_flashes[index]["time"]) - delta
		if float(_flashes[index]["time"]) <= 0.0:
			_clear_flash(_flashes[index])
			_flashes.remove_at(index)
	for index: int in range(_sparks.size() - 1, -1, -1):
		var row: Dictionary = _sparks[index]
		row["time"] = float(row["time"]) + delta
		var t: float = float(row["time"]) / SPARK_TIME
		if t >= 1.0:
			(row["node"] as Node3D).queue_free()
			_sparks.remove_at(index)
			continue
		var frame := mini(15, int(t * 16.0))
		(row["look"] as StandardMaterial3D).uv1_offset = Vector3((frame % 4) * 0.25, (frame / 4) * 0.25, 0)
		(row["light"] as OmniLight3D).light_energy = float(row["power"]) * pow(1.0 - t, 3.0)
	if combo > 0:
		_combo_clock -= delta
		if _combo_clock <= 0.0: reset_combo()


## 火花是一格一格算好的圖，旁邊帶一盞很快熄掉的燈。
func _spawn_spark(point: Vector3, heavy: bool, person: bool) -> void:
	var holder := Node3D.new()
	holder.name = "HitSparks"
	add_child(holder)
	holder.global_position = point
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.no_depth_test = true
	look.disable_fog = true
	look.albedo_texture = load("res://assets/art/r16/hit.webp") as Texture2D
	look.albedo_color = Color(1, 1, 1, 0.55 if person else 1.0)
	look.uv1_scale = Vector3(0.25, 0.25, 1)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * ((1.5 if heavy else 1.15) * (0.75 if person else 1.0))
	var draw := MeshInstance3D.new()
	draw.mesh = quad
	draw.material_override = look
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.set_meta("device_keep_visible", true)
	holder.add_child(draw)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.36)
	light.omni_range = 4.0
	light.shadow_enabled = false
	holder.add_child(light)
	_sparks.append({"node": holder, "look": look, "light": light, "time": 0.0, "power": 1.4 if person else 3.0})
	spawned_effects += 1


func _flash(target: Node3D) -> void:
	var flashed: Array[Dictionary] = []
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_overlay == _flash_material or mesh.get_script() != null: continue
		flashed.append({"mesh": mesh, "old": mesh.material_overlay})
		mesh.material_overlay = _flash_material
	if not flashed.is_empty(): _flashes.append({"meshes": flashed, "time": FLASH_TIME})


## 本來就亮著的目標，閃完要把輪廓光還回去。
func _clear_flash(entry: Dictionary) -> void:
	for row: Dictionary in entry["meshes"]:
		if is_instance_valid(row["mesh"]) and (row["mesh"] as MeshInstance3D).material_overlay == _flash_material: (row["mesh"] as MeshInstance3D).material_overlay = row["old"]


func _exit_tree() -> void:
	for entry: Dictionary in _flashes: _clear_flash(entry)
	_flashes.clear()
	_sparks.clear()
