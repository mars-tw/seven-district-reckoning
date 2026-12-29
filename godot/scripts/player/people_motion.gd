class_name PeopleMotion
extends RefCounted
## 一個人的動作：給它現在走多快，它挑動作、調腳步、接對腳，並把踩地的腳釘住。
## 主角、保全、被救的人和路人都用同一套。

const NEAR := 24.0 # 比這更遠看不出腳滑，省下來
var animator: AnimationPlayer
var body: Node3D
var gait: Gait
var lock: FootLock
var current := ""
var _names: Dictionary = {}
var _rate := 1.0
var _frozen := false
var _stride_scale := 1.0


static func attach(visual: Node, owner_body: Node3D, kind: String = "") -> PeopleMotion:
	var players := visual.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty(): return null
	var motion := PeopleMotion.new()
	motion.animator = players[0]
	motion.body = owner_body
	motion._stride_scale = float(visual.get_meta("stride_scale", 1.0))
	motion.gait = Gait.new(kind if not kind.is_empty() else str(visual.get_meta("body", "hero")))
	for clip: StringName in motion.animator.get_animation_list():
		var key := str(clip).get_slice("/", str(clip).get_slice_count("/") - 1).to_lower()
		motion._names[key] = clip
		if key in ["idle", "walk", "run", "sprint", "carry", "crouch_walk", "talk", "torch", "pedal", "drive"]: motion.animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	motion.lock = FootLock.attach(visual, owner_body)
	return motion


func has(clip: String) -> bool:
	return _names.has(clip)


## speed 是現在水平走多快；idle 換成 calm 指定的站姿。
func move(speed: float, calm: String = "idle") -> void:
	gait.update(speed)
	var clip := gait.clip if gait.clip != "idle" else calm
	if not has(clip): clip = "run" if clip == "sprint" else "idle"
	# 人物前後比例也會改變跨步距離。只補償移動速度，站姿及出手時機不變。
	var rate := gait.rate if gait.clip == "idle" else clampf(gait.rate / _stride_scale, 0.35, 2.4)
	_play(clip, rate, 0.16)
	if lock:
		var camera := body.get_viewport().get_camera_3d() if body.is_inside_tree() else null
		lock.settled = gait.clip == "idle"
		lock.active = camera == null or camera.global_position.distance_squared_to(body.global_position) < NEAR * NEAR


## 播一次的動作：攻擊、受擊、倒地。rate 是播放速度。
func act(clip: String, rate: float = 1.0, blend: float = 0.08) -> bool:
	if not has(clip): return false
	if lock: lock.reset()
	animator.stop(true)
	_rate = rate
	animator.play(_names[clip], blend)
	animator.speed_scale = 0.0 if _frozen else rate
	current = clip
	return true


## 命中停頓：姿勢定住，放開以後照原本的速度走。
func freeze(value: bool) -> void:
	_frozen = value
	animator.speed_scale = 0.0 if value else _rate


func length(clip: String) -> float:
	return animator.get_animation(_names[clip]).length if has(clip) else 0.0


## 直接指定播到哪（騎車時踏板轉到哪，腳就在哪）。
func pose(clip: String, phase: float) -> void:
	if not has(clip): return
	if current != clip:
		current = clip
		animator.play(_names[clip], 0.15)
	_rate = 0.0
	animator.speed_scale = 0.0
	animator.seek(fposmod(phase, 1.0) * length(clip), true)


func _play(clip: String, rate: float, blend: float) -> void:
	_rate = rate
	if current != clip:
		var first := current.is_empty()
		var phase := 0.0
		if animator.is_playing() and not current.is_empty() and has(current): phase = animator.current_animation_position / maxf(0.01, animator.current_animation_length)
		var start := gait.matched_phase(current, phase, clip)
		animator.play(_names[clip], 0.0 if first else blend)
		# 骨架第一次更新可能早於動畫。先擺好第一格，別把綁定姿勢的寬站距釘到地上。
		if first and animator.is_inside_tree():
			animator.advance(0.0)
			if lock: lock.reset()
		if start > 0.0: animator.seek(start * length(clip), false)
		current = clip
	animator.speed_scale = 0.0 if _frozen else rate
