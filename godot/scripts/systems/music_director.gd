class_name MusicDirector
extends Node
## 配樂照情況換：首頁、白天、夜晚、潛行、打架、任務完成。
## 檔案放在 assets/audio/music/，名稱就是下面這些。還沒有的那首先用相近的代替，都沒有就安靜。

const DIR := "res://assets/audio/music/"
const MODES := ["title", "street_day", "street_night", "stealth", "fight", "win"]
const INSTEAD := {"street_day": ["street_night"], "street_night": ["street_day"], "stealth": ["street_night", "street_day"], "fight": ["stealth", "street_night"]}
const BASE_DB := {"title": -8.0, "street_day": -14.0, "street_night": -13.0, "stealth": -12.0, "fight": -10.0, "win": -7.0}
const DUCK_DB := -9.0
const SILENT_DB := -60.0

var mode: String = ""
var ducked: bool = false
var missing: Array[String] = []
var _players: Dictionary = {}
var _fades: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key: String in MODES:
		var path := ""
		for ending: String in [".ogg", ".mp3"]:
			if path.is_empty() and ResourceLoader.exists(DIR + key + ending): path = DIR + key + ending
		if path.is_empty():
			missing.append(key)
		if path.is_empty() or not ResourceLoader.exists(path): continue
		var stream := load(path) as AudioStream
		if key != "win": stream.set("loop", true)
		var player := AudioStreamPlayer.new()
		player.name = "Music_" + key
		player.stream = stream
		player.volume_db = SILENT_DB
		add_child(player)
		_players[key] = player


## The headless/dummy driver never mixes, so started playbacks would never be
## released; tests still observe mode/ducking without creating them.
static func audio_live() -> bool:
	return AudioServer.get_driver_name().to_lower() != "dummy"


func has_track(key: String) -> bool:
	return _players.has(key)


## 這個情況實際會放哪一首。
func track_for(key: String) -> String:
	if _players.has(key): return key
	for other: String in INSTEAD.get(key, []):
		if _players.has(other): return other
	return ""


func play(key: String) -> void:
	if key == mode: return
	var before := track_for(mode)
	mode = key
	var now := track_for(key)
	if now == before: return
	# 速度一樣的曲子接在同一拍上；進打架要快，出來要慢。
	var at := 0.0
	if not before.is_empty() and (_players[before] as AudioStreamPlayer).playing and before != "title": at = (_players[before] as AudioStreamPlayer).get_playback_position()
	for other: String in _players:
		var player: AudioStreamPlayer = _players[other]
		if other == now:
			if not player.playing and audio_live(): player.play(fposmod(at, maxf(0.1, player.stream.get_length())) if key != "win" else 0.0)
			_fade(other, _target_db(other), 0.35 if key == "fight" else 1.4)
		elif player.playing: _fade(other, SILENT_DB, 0.5 if key == "fight" else 1.6, true)


func _fade(key: String, to: float, seconds: float, then_stop: bool = false) -> void:
	if _fades.has(key) and (_fades[key] as Tween).is_valid(): (_fades[key] as Tween).kill()
	var tween := create_tween()
	_fades[key] = tween
	tween.tween_property(_players[key], "volume_db", to, seconds)
	if then_stop: tween.tween_callback((_players[key] as AudioStreamPlayer).stop)


func set_ducked(value: bool) -> void:
	if value == ducked: return
	ducked = value
	var now := track_for(mode)
	if now.is_empty() or not (_players[now] as AudioStreamPlayer).playing: return
	_fade(now, _target_db(now), 0.35)


func _target_db(key: String) -> float:
	return float(BASE_DB.get(key, -12.0)) + (DUCK_DB if ducked and key != "title" else 0.0)


func _exit_tree() -> void:
	for player: AudioStreamPlayer in _players.values():
		if is_instance_valid(player): player.stop()
