class_name Gait
extends RefCounted
## 走、跑、衝刺：照實際移動速度挑動作，再把播放速度調到腳步剛好跟得上。
## 每個動作的自然速度在 people_moves.json，是從動作檔的腳掌量出來的。

const DATA := "res://data/people_moves.json"
static var _table: Dictionary = {}
var body := ""
var clip := "idle"
var rate := 1.0


static func table() -> Dictionary:
	if _table.is_empty() and FileAccess.file_exists(DATA): _table = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _table


func _init(model: String = "hero") -> void:
	body = model


func natural(name_value: String) -> float:
	return float(table().get(body, table().get("hero", {})).get(name_value, {}).get("ground_speed", 0.0))


func left_mid(name_value: String) -> float:
	return float(table().get(body, table().get("hero", {})).get(name_value, {}).get("left_mid", 0.0))


## speed 是水平速度（公尺／秒）。換檔的門檻留一點重疊，不會在邊界來回跳。
func update(speed: float) -> void:
	var up := 2.7 if clip in ["idle", "walk"] else 2.3
	var fast := 6.1 if clip != "sprint" else 5.6
	var next := "idle" if speed < 0.12 else "walk" if speed < up else "run" if speed < fast else "sprint"
	clip = next
	var pace := natural(next)
	rate = 1.0 if pace <= 0.0 else clampf(speed / pace, 0.35, 2.4)


## 換動作時接在同一隻腳的同一個位置。phase 是舊動作播到哪（0 到 1）。
func matched_phase(old: String, phase: float, next: String) -> float:
	if old == next or natural(old) <= 0.0 or natural(next) <= 0.0: return 0.0
	return fposmod(phase - left_mid(old) + left_mid(next), 1.0)


## 揮到最快的那一刻在動作的第幾秒。
func strike(name_value: String) -> float:
	return float(table().get(body, table().get("hero", {})).get(name_value, {}).get("strike", 0.0))
