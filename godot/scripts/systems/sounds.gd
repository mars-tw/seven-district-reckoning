class_name Sounds
extends Node
## 音效：同一種聲音有好幾個版本輪流放，音高再差一點，連著聽不會像機關槍。
## 循環的：引擎怠速和行駛跟著車速換、腳踏車的輪子、雨聲跟著雨、遠處車流跟著時間。

const DIR := "res://assets/audio/sfx/"
const COUNTS := {"step": 5, "step_wet": 5, "swing": 4, "hit_body": 4, "hit_metal": 4, "hit_wood": 4, "break": 3, "hurt": 3, "ui": 3, "paper": 3}
const LEVEL := {"step": -17.0, "step_wet": -15.0, "swing": -9.0, "hit_body": -3.0, "hit_metal": -5.0, "hit_wood": -5.0, "break": -4.0, "hurt": -5.0, "ui": -8.0, "paper": -8.0,
	"objective": -5.0, "mission": -4.0, "chain": -5.0, "spotted": -4.0, "door_open": -8.0, "door_close": -6.0, "bell": -8.0, "car_start": -7.0, "skid": -8.0, "bike_brake": -12.0, "pass": -10.0}
## 循環音在檔案裡已經調過平均音量，這裡是混在一起時再加減多少。
const LOOPS := {"engine": -2.0, "engine_run": -3.0, "road": -2.0, "bike_roll": -5.0, "rain": 0.0, "city": 0.0}

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _loops: Dictionary = {}
var _last: Dictionary = {}
var _next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Sounds"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key: String in LEVEL:
		var files: Array = []
		for index: int in COUNTS.get(key, 1):
			var path := DIR + (key + "_%d" % (index + 1) if COUNTS.has(key) else key) + ".ogg"
			if ResourceLoader.exists(path): files.append(load(path))
		_streams[key] = files
	for index: int in 10:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	for key: String in LOOPS:
		var path := DIR + key + ".ogg"
		if not ResourceLoader.exists(path): continue
		var stream := load(path) as AudioStreamOggVorbis
		stream.loop = true
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -60.0
		add_child(player)
		_loops[key] = player


func has(key: String) -> bool:
	return not (_streams.get(key, []) as Array).is_empty()


func has_loop(key: String) -> bool:
	return _loops.has(key)


func play(key: String, pitch: float = 1.0, offset_db: float = 0.0) -> void:
	if not has(key) or not MusicDirector.audio_live(): return
	var files: Array = _streams[key]
	var pick := _rng.randi_range(0, files.size() - 1)
	if files.size() > 1 and pick == int(_last.get(key, -1)): pick = (pick + 1) % files.size()
	_last[key] = pick
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stream = files[pick]
	voice.volume_db = float(LEVEL[key]) + offset_db
	voice.pitch_scale = pitch * (_rng.randf_range(0.94, 1.06) if files.size() > 1 else 1.0)
	voice.play()


## level 0 到 1；0 會停掉，不佔手機的運算。
func loop(key: String, level: float, pitch: float = 1.0) -> void:
	if not _loops.has(key) or not MusicDirector.audio_live(): return
	var player: AudioStreamPlayer = _loops[key]
	if level <= 0.01:
		if player.playing: player.stop()
		return
	if not player.playing: player.play()
	player.volume_db = linear_to_db(level) + float(LOOPS[key])
	player.pitch_scale = pitch


func quiet() -> void:
	for player: AudioStreamPlayer in _loops.values(): player.stop()


func _exit_tree() -> void:
	quiet()
	for voice: AudioStreamPlayer in _voices: voice.stop()
