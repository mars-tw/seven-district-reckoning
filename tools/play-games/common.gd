extends Node

const GAME := "@GAME@"
const MAX_BYTES := 2500000
var bridge
var best := 0
var open_scene: WeakRef
var original := ""

func _ready() -> void:
	if Engine.has_singleton("MarsPlayPlugin"):
		bridge = Engine.get_singleton("MarsPlayPlugin")
		bridge.connect("restore_save", _receive, CONNECT_DEFERRED)

func available() -> bool:
	return bridge != null

func score(value: int) -> void:
	if available() and value > best:
		best = value
		bridge.report(value)

func race_score(profile: Dictionary) -> void:
	var wins: Variant = profile.get("wins")
	if wins is Dictionary:
		var done := 0
		for n in wins.values():
			if numeric(n) and n > 0: done += 1
		score(done)

func district_score(missions: Dictionary) -> void:
	if numeric(missions.get("mission_index")):
		score(5 if missions.get("chapter_complete") == true else clampi(int(missions.mission_index), 0, 4))

func numeric(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) and value >= 0 and value <= 2147483647 and value == int(value)

func parse(text: String) -> Dictionary:
	if text.is_empty() or text.to_utf8_buffer().size() > MAX_BYTES: return {}
	var parser := JSON.new()
	if parser.parse(text) != OK or not parser.data is Dictionary: return {}
	return parser.data

func package_save(save: String) -> String:
	if save.is_empty(): return ""
	var record := JSON.stringify({"game":GAME, "format":1, "save":save, "digest":save.sha256_text()})
	return record if record.to_utf8_buffer().size() <= MAX_BYTES else ""

func decode_save(record: String) -> String:
	var box := parse(record)
	if box.get("game") != GAME or box.get("format") != 1 or not box.get("save") is String: return ""
	var save: String = box.save
	return save if save.sha256_text() == box.get("digest") else ""

func open() -> void:
	if not available(): return
	var g = get_tree().current_scene
	if g == null: return
	open_scene = weakref(g)
	original = local_stamp(g)
	bridge.menu(package_save(snapshot(g)))

func _receive(record: String) -> void:
	var g = get_tree().current_scene
	var save := decode_save(record)
	if g != null and open_scene != null and open_scene.get_ref() == g and not save.is_empty() and original == local_stamp(g):
		open_scene = null
		if restore(g, save): return
	bridge.notifyResult("Play Games · Restore unavailable")

func read_file(path: String) -> String:
	if not FileAccess.file_exists(path): return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES: return ""
	return f.get_as_text()

func replace_file(path: String, text: String) -> bool:
	if text.is_empty(): return false
	var temp := path + ".pgs-new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file: return false
	file.store_string(text)
	file.flush()
	file.close()
	return read_file(temp) == text and DirAccess.rename_absolute(temp, path) == OK

func success() -> void:
	bridge.notifyResult("Play Games · Progress restored")

