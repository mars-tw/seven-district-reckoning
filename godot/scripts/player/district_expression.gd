extends SkeletonModifier3D
## 在姿勢和原動作之後動眉眼與嘴角。眼神以實際頭部座標計算，身體轉向和腳步仍由原控制器負責。

const FACES := &"district_face_targets"
const RANGE_SQ := 7.0 * 7.0
const DETAIL_SQ := 16.0 * 16.0
const SPEECH := Vector4(1, 0, 0, 0)
const SURPRISE := Vector4(0, 1, 0, 0)
const ANGER := Vector4(0, 0, 1, 0)
const SMILE := Vector4(0, 0, 0, 1)
const MOODS := {"idle":Vector4.ZERO, "talk":SPEECH, "surprise":SURPRISE, "angry":ANGER, "smile":SMILE, "blink":Vector4.ZERO}

var _actor: Node3D
var _anim: AnimationPlayer
var _game
var _role := ""
var _head := -1
var _ids := {}
var _rest := {}
var _clock := 0.0
var _mood := Vector4.ZERO
var _look := Vector2.ZERO
var _other: Node3D
var _scan := 0.0
var _receipt := -1
var _reaction := 0.0
var _speaking_line := -1
var _elapsed := 0.0
var _saved := {}
var _fixed := false
var _blink := 0.0


func _ready() -> void:
	set_process(false)
	_actor = owner as Node3D
	var sk := get_skeleton()
	if not _actor or not sk: return
	var players := _actor.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty(): return
	_head = sk.find_bone("head")
	if _head < 0: return
	for bone: String in ["FaceLids","FaceBrowL","FaceBrowR","FaceJaw","FaceFocus","FaceSmileL","FaceSmileR","FaceLash"]:
		var id := sk.find_bone(bone)
		if id < 0: return
		_ids[bone] = id
		_rest[bone] = sk.get_bone_rest(id)
	_anim = players[0] as AnimationPlayer
	_actor.add_to_group(FACES)
	_clock = float(_actor.get_instance_id() % 41) * 0.107
	var kind := str(_actor.get_meta("body",""))
	if _actor.has_meta("passer") or _actor.has_meta("fitting"): return
	if str(_actor.get_parent().name).begins_with("Evacuee_"):
		_role = str(_actor.get_parent().name).trim_prefix("Evacuee_")
	elif kind.begins_with("ch2_"): _role = kind.trim_prefix("ch2_")
	elif kind in ["hero_human", "mei_human"]: _role = kind.trim_suffix("_human")
	if _role.is_empty(): return
	_game = _actor.get_parent()
	while _game and not _game.has_method("_case_changed"): _game = _game.get_parent()
	# 對話頁會暫停物理與主動畫。只讓對話中的臉繼續說話。
	if _game:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process(true)


func _save_face(sk: Skeleton3D) -> void:
	if _saved.is_empty():
		for id: int in _ids.values(): _saved[id] = sk.get_bone_pose(id)


func _restore_face(sk: Skeleton3D) -> void:
	for id: int in _saved: sk.set_bone_pose(id, _saved[id])
	_saved.clear()


## 定格時固定情緒與視線。局部正 X 指向角色左側，正 Y 抬眼。可在樹暫停時使用。
func pose(mood: String, strength: float = 1.0, gaze: Vector2 = Vector2.ZERO) -> void:
	if not _anim or not MOODS.has(mood): return
	var sk := get_skeleton()
	_save_face(sk)
	_fixed = true
	_mood = MOODS[mood] * clampf(strength,0.0,1.0)
	_look = gaze.clampf(-1.0,1.0)
	_blink = clampf(strength,0.0,1.0) if mood == "blink" else 0.0
	_write(sk, _mood.x, _blink, true)


func clear_pose() -> void:
	if not _fixed: return
	_fixed = false
	_mood = Vector4.ZERO
	_look = Vector2.ZERO
	_restore_face(get_skeleton())


func _choose(head: Transform3D) -> void:
	var best := INF
	var previous := _other
	_other = null
	for candidate: Node3D in get_tree().get_nodes_in_group(FACES):
		if candidate == _actor or not candidate.is_visible_in_tree(): continue
		var offset := candidate.global_position - _actor.global_position
		var d := offset.length_squared()
		if d < 0.05 or d > RANGE_SQ or absf(offset.y) > 1.8: continue
		var alignment := head.basis.z.normalized().dot(offset.normalized())
		if alignment < 0.24: continue
		# 對話時優先看對方，避免被剛好跨過鏡頭的路人帶走視線。
		var score := d / (0.4 + alignment)
		if candidate == previous: score *= 0.65
		if candidate.get_meta("body","") == "hero_human" and not candidate.has_meta("passer"): score *= 0.25
		if score < best:
			best = score
			_other = candidate


func _track(sk: Skeleton3D, dt: float) -> void:
	var head := sk.global_transform * sk.get_bone_global_pose(_head)
	_scan -= dt
	if _scan <= 0.0:
		_choose(head)
		_scan = 0.19
	var eyes := head * (_rest.FaceLids as Transform3D).origin
	var aim := Vector2.ZERO
	var point := Vector3.ZERO
	var looking := false
	if _actor.has_meta("fitting") and get_viewport().get_camera_3d():
		point = get_viewport().get_camera_3d().global_position
		looking = true
	elif is_instance_valid(_other) and _other.is_visible_in_tree():
		point = _other.to_global(Vector3.UP * 1.57)
		looking = true
	if looking:
		var axis := head.basis.orthonormalized().inverse() * (point - eyes).normalized()
		if axis.z > 0.12: aim = Vector2(axis.x * 1.95, axis.y * 2.25).clampf(-1.0,1.0)
	_look = _look.lerp(aim,1.0-exp(-dt*19.0))


func _expression(clip: String, dt: float) -> Vector4:
	if _actor.has_meta("fitting"): return SMILE * 0.65
	if _role in ["hero","mei"] and _game and _game.fraud_case:
		var stage: int = _game.fraud_case.stage
		if stage == 4 and _receipt >= 0 and _receipt < 4: _reaction = 1.42
		_receipt = stage
		_reaction = maxf(0.0,_reaction-dt)
	if clip.begins_with("attack") or clip in ["punch","hook","smash","shoot"]: return ANGER
	if clip in ["hit","hit_head","knockback"]: return SURPRISE
	if clip == "knockdown": return Vector4.ZERO
	if _reaction > 0.0:
		if _role == "mei": return SPEECH * 0.72 + SMILE * 0.76
		return SURPRISE if _reaction > 0.64 else ANGER * 0.74
	if clip == "talk": return SPEECH + SMILE * (0.55 if _role == "mei" else 0.13)
	if _role in ["jiang","liao"] and is_instance_valid(_other): return ANGER * 0.62
	return Vector4.ZERO


func _syllable() -> float:
	# 讓開口有重讀、輕讀和換氣，避免每個音節都張一樣大。
	var beat := 0.5 + 0.5 * sin(_clock*27.0 + 0.8*sin(_clock*9.1))
	return beat * (0.75 + 0.25*sin(_clock*11.0)) * smoothstep(-0.98,-0.64,cos(_clock*4.75))


func _process_modification_with_delta(delta: float) -> void:
	if not _anim or not _actor.is_visible_in_tree(): return
	var sk := get_skeleton()
	if _fixed:
		_write(sk,_mood.x,_blink,true)
		return
	if not _saved.is_empty() or not _anim.active: return
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(_actor.global_position) > DETAIL_SQ: return
	var dt := clampf(delta,0.0,0.08) * minf(1.0,absf(_anim.get_playing_speed()))
	_clock += dt
	_track(sk,dt)
	var clip := _anim.current_animation.get_file()
	_mood = _mood.lerp(_expression(clip,dt),1.0-exp(-dt*15.0))
	_write(sk, _mood.x * _syllable(), 0.0, false)


func _process(delta: float) -> void:
	if _fixed or not is_instance_valid(_game) or not _anim: return
	var panel = _game.chapter_panel
	var speaking: bool = get_tree().paused and panel and panel.page == "talk" and panel.line < panel.lines.size() and panel.lines[panel.line][0] == _role and _actor.is_visible_in_tree()
	var sk := get_skeleton()
	if not speaking:
		if not _saved.is_empty(): _restore_face(sk)
		_speaking_line = -1
		return
	if panel.line != _speaking_line:
		_elapsed = 0.0
		_speaking_line = panel.line
	var length := clampf(float(str(panel.lines[panel.line][1]).length()) / 5.6, 0.6, 6.0)
	var dt := minf(delta,0.08)
	_save_face(sk)
	_elapsed += dt
	_clock += dt
	_track(sk,dt)
	var emphasis := ANGER * 0.7 if _role in ["jiang","liao"] else SMILE * 0.28 if _role in ["mei","yuan"] else Vector4.ZERO
	_mood = _mood.lerp(emphasis + SPEECH * (1.0 - smoothstep(length-0.20,length,_elapsed)),1.0-exp(-dt*16.0))
	var blink := 1.0-smoothstep(0.022,0.096,absf(fposmod(_clock,3.7)-2.8))
	_write(sk,_mood.x*_syllable(),blink,true)


func _write(sk: Skeleton3D, syllable: float, blink: float, absolute: bool) -> void:
	var surprise := _mood.y
	var angry := _mood.z
	var smile := _mood.w
	# 保留原片段上下眼皮閉合與縮入眼窩的軌跡，虹膜沿眼皮同時收起。
	var rest: Transform3D = _rest.FaceLids
	var aperture := 1.0 + 0.26*surprise - 0.22*angry - 0.19*smile
	var scale := rest.basis.get_scale() if absolute else sk.get_bone_pose_scale(_ids.FaceLids)
	scale.y *= aperture * (1.0 - 0.985*blink)
	sk.set_bone_pose_scale(_ids.FaceLids,scale)
	if absolute:
		sk.set_bone_pose_position(_ids.FaceLids,rest.origin - rest.basis.z*0.023*blink)
	# 閉眼時只把睫毛沿眼球弧度拉下，保留深色邊線。
	var lash: Transform3D = _rest.FaceLash
	var close := 1.0-smoothstep(0.025,0.80,scale.y)
	var margin := maxf(0.46,scale.y)
	sk.set_bone_pose_scale(_ids.FaceLash,Vector3(1.0,margin,1.0))
	sk.set_bone_pose_position(_ids.FaceLash,lash.origin + lash.basis * Vector3(0,-0.0054*close,-0.0019*close))
	var focus: Transform3D = _rest.FaceFocus
	sk.set_bone_pose_position(_ids.FaceFocus,focus.origin + Vector3(0.004*_look.x,0.002*_look.y,0))
	for side: float in [1.0,-1.0]:
		var brow := "FaceBrowL" if side > 0.0 else "FaceBrowR"
		var corner := "FaceSmileL" if side > 0.0 else "FaceSmileR"
		var lift := 0.009*surprise - 0.004*angry + 0.0022*smile + 0.002*syllable
		var angle := 0.27*angry - 0.13*surprise - 0.065*smile
		rest = _rest[brow]
		var frame := rest if absolute else sk.get_bone_pose(_ids[brow])
		sk.set_bone_pose_position(_ids[brow],frame.origin + Vector3(-side*0.002*angry, lift, 0))
		sk.set_bone_pose_rotation(_ids[brow],frame.basis.get_rotation_quaternion()*Quaternion(Vector3.BACK,side*angle))
		rest = _rest[corner]
		var rise := (0.0115 + side*0.0005)*smile - 0.003*angry
		sk.set_bone_pose_position(_ids[corner],rest.origin + Vector3(side*0.004*(smile-0.5*surprise),rise,0))
	rest = _rest.FaceJaw
	var jaw := rest.basis.get_rotation_quaternion() if absolute else sk.get_bone_pose_rotation(_ids.FaceJaw)
	var opening := 0.165*surprise + 0.023*angry + 0.014*smile + 0.105*syllable
	sk.set_bone_pose_rotation(_ids.FaceJaw,jaw * Quaternion(Vector3.RIGHT,opening))
