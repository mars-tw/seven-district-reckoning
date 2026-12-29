class_name ChapterTwo
extends RefCounted
## 第二章進度（MAIN-006～009）。只管規則與存檔，不碰場景。
## 第一章的管理器維持原樣；這裡在它完成後接手，分數從它的結果往上加。

signal updated
signal mission_completed(index: int)
signal finished

const DATA_PATH := "res://data/chapter_two.json"
const STEPS := [["meet", "board", "travel", "surong", "bag"], ["travel", "convoy", "cargo"], ["travel", "plan", "gather", "leave"], ["travel", "secure", "exit", "deliver"]]
## 進行到一半離開的段落，讀檔後從該段開頭重來。
const RESUME := {"cargo": "convoy", "leave": "gather", "exit": "secure"}
const TRUCKS := ["07", "31"]
const PEOPLE := ["xia", "fu", "hao"]
const NPC_IDS := {"xia": "NPC-M008-01", "fu": "NPC-M008-02", "hao": "NPC-M008-03"}
const BRANCHES := ["smash", "evidence", "rescue"]
const EMPTY_BOARD := [[-1, -1], [-1, -1], [-1, -1], [-1, -1]]

static var _definition: Dictionary = {}

var active := false
var mission := 0
var step := 0
var branch := ""
var evidence := 0
var trust := 50
var rescued := 0
var vouchers := 0
var kept := {"summary": false, "shift": false}
var board: Array = EMPTY_BOARD.duplicate(true)
var fixed: Array = []
var tries := 0
var oral := false
var hint := ""
var bag: Array = []
var trucks: Dictionary = {}
var wrong: Array = []
var plan := {"xia": "walk", "fu": "walk", "hao": "walk", "box": false}
var box_saved := false
var saved: Array = []
var backup := false
var jiang := false
var _start := {}


static func definition() -> Dictionary:
	if _definition.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary: _definition = parsed
	return _definition


func reset() -> void:
	active = false
	mission = 0
	step = 0
	branch = ""
	evidence = 0
	trust = 50
	rescued = 0
	vouchers = 0
	kept = {"summary": false, "shift": false}
	trucks = {}
	wrong = []
	saved = []
	plan = {"xia": "walk", "fu": "walk", "hao": "walk", "box": false}
	box_saved = false
	backup = false
	jiang = false
	oral = false
	_clear_board()
	bag = []
	_mark()
	updated.emit()


func _clear_board() -> void:
	board = EMPTY_BOARD.duplicate(true)
	fixed = []
	tries = 0
	hint = ""


## 第一章做完就開始；第一章的分數、選法和留下的紙本都帶過來。
func begin(first: Node) -> bool:
	if active or not first.chapter_complete or not BRANCHES.has(str(first.branch)): return false
	reset()
	active = true
	branch = str(first.branch)
	evidence = int(first.scores["evidence_score"])
	trust = int(first.scores["community_trust"])
	rescued = int(first.scores["rescued_count"])
	var optional: Dictionary = first.to_dict()["optional_saved"]
	kept = {"summary": optional.has("MAIN-002"), "shift": optional.has("MAIN-004")}
	_mark()
	updated.emit()
	return true


func complete() -> bool:
	return active and mission >= STEPS.size()


func running() -> bool:
	return active and mission < STEPS.size()


func key() -> String:
	return STEPS[mission][step] if running() else ""


func info() -> Dictionary:
	return definition()["missions"][mission] if running() else {}


func title() -> String:
	if complete(): return "第二章完成"
	return "第 %d 環｜%s" % [mission + 6, info().get("title", "")] if running() else ""


func objective() -> String:
	if complete(): return str(definition()["after"])
	if not running(): return ""
	var name := key()
	if name == "secure" and backup: name = "backup"
	return str(info()["objectives"][name])


func influence(index: int = -1) -> String:
	var at := mission if index < 0 else index
	return str(definition()["influence"][branch]["MAIN-%03d" % (at + 6)]) if BRANCHES.has(branch) and at < STEPS.size() else ""


func advance(expected: String = "") -> bool:
	if not running() or (not expected.is_empty() and key() != expected): return false
	step += 1
	if step >= STEPS[mission].size(): _complete()
	updated.emit()
	return true


func _complete() -> void:
	var done := mission
	var row: Dictionary = definition()["missions"][done]
	vouchers += int(row["vouchers"])
	match done:
		0: evidence += board_reward()
		2:
			trust += 7
			rescued += saved.size()
		3: evidence += ledger_reward()
	evidence = clampi(evidence, 0, 100)
	trust = clampi(trust, 0, 100)
	mission += 1
	step = 0
	_mark()
	mission_completed.emit(done)
	if complete(): finished.emit()


func _mark() -> void:
	_start = {"trust": trust}


## 回到這個任務的開頭；已完成的任務與獎勵不變，也不會重發。
func retry() -> bool:
	if not running(): return false
	trust = int(_start.get("trust", trust))
	step = 0
	match mission:
		0:
			_clear_board()
			oral = false
			bag = []
		1:
			trucks = {}
			wrong = []
		2:
			saved = []
			box_saved = false
			plan = {"xia": "walk", "fu": "walk", "hao": "walk", "box": false}
		3:
			backup = false
			jiang = false
	# 已經到過現場就不用再走一趟。
	if mission > 0: step = 1
	updated.emit()
	return true


# ---- MAIN-006 名單比對 ----
func records() -> Array[String]:
	return ["summary" if kept["summary"] else "summary_oral", "shift" if kept["shift"] else "shift_oral", "front_" + branch]


func originals() -> int:
	return int(kept["summary"]) + int(kept["shift"]) + int(branch == "evidence")


func board_reward() -> int:
	return 12 if originals() >= 2 and not oral else 6


func set_cell(row: int, column: int, value: int) -> bool:
	if key() != "board" or row < 0 or row > 3 or column < 0 or column > 1 or value < -1 or value > 3 or fixed.has(row): return false
	board[row][column] = value
	updated.emit()
	return true


func matched() -> int:
	var count := 0
	var answer: Array = definition()["board"]["answer"]
	for row: int in 4:
		for column: int in 2:
			if int(board[row][column]) == int(answer[row][column]): count += 1
	return count


## 只回報幾格對得上，不說是哪一格。三次沒對完，許予安先確定一列。
func check_board() -> Dictionary:
	if key() != "board": return {"ok": false, "count": 0}
	var count := matched()
	for row: Array in board:
		if row.has(-1): return {"ok": false, "count": count, "blank": true}
	if count == 8:
		advance("board")
		return {"ok": true, "count": 8}
	tries += 1
	hint = str(definition()["board"]["hints"][(tries - 1) % 3])
	var helped := -1
	if tries % 3 == 0 and fixed.size() < 3:
		oral = true
		var answer: Array = definition()["board"]["answer"]
		for row: int in 4:
			if not fixed.has(row) and (int(board[row][0]) != int(answer[row][0]) or int(board[row][1]) != int(answer[row][1])):
				helped = row
				break
		if helped >= 0:
			fixed.append(helped)
			board[helped] = [int(answer[helped][0]), int(answer[helped][1])]
	updated.emit()
	return {"ok": false, "count": count, "helped": helped}


## 不對名單，直接聽周成說。可以往下走，證據收益較低。
func ask_zhou() -> bool:
	if key() != "board": return false
	oral = true
	board = definition()["board"]["answer"].map(func(row: Array) -> Array: return [int(row[0]), int(row[1])])
	advance("board")
	return true


func exhibit(id: String) -> Dictionary:
	for row: Dictionary in definition()["exhibits"]:
		if row["id"] == id: return row
	return {}


func take(id: String) -> String:
	if key() != "bag" or exhibit(id).is_empty(): return ""
	if bag.has(id):
		bag.erase(id)
		updated.emit()
		return "removed"
	if bag.size() >= 3: return "full"
	bag.append(id)
	updated.emit()
	return "added"


## 封袋：不能佐證的退回去，留下對的。
func seal_bag() -> Dictionary:
	if key() != "bag": return {"ok": false, "returned": []}
	var returned: Array = bag.filter(func(id: String) -> bool: return not bool(exhibit(id)["good"]))
	for id: String in returned: bag.erase(id)
	if bag.size() == 3:
		advance("bag")
		return {"ok": true, "returned": []}
	updated.emit()
	return {"ok": false, "returned": returned}


# ---- MAIN-007 車隊 ----
func stop_truck(plate: String, how: String) -> bool:
	if key() != "convoy" or how not in ["sealed", "smashed"]: return false
	if not TRUCKS.has(plate):
		if wrong.has(plate): return false
		wrong.append(plate)
		trust = clampi(trust - 2, 0, 100)
		updated.emit()
		return false
	if trucks.has(plate): return false
	trucks[plate] = how
	if trucks.size() == TRUCKS.size(): advance("convoy")
	else: updated.emit()
	return true


# ---- MAIN-008 座位與撤離 ----
func seats() -> int:
	return 3 if branch == "rescue" else 2


func seats_used() -> int:
	var used := int(bool(plan["box"]))
	for id: String in PEOPLE: used += int(plan[id] == "ride")
	return used


func assign(id: String, riding: bool) -> bool:
	if key() != "plan" or not plan.has(id): return false
	var value: Variant = riding if id == "box" else ("ride" if riding else "walk")
	if plan[id] == value: return true
	if riding and seats_used() >= seats(): return false
	plan[id] = value
	updated.emit()
	return true


func save_person(id: String) -> bool:
	if key() not in ["gather", "leave"] or not PEOPLE.has(id) or saved.has(id): return false
	saved.append(id)
	updated.emit()
	return true


# ---- MAIN-009 帳冊 ----
func lose_main() -> void:
	if key() != "secure" or backup: return
	backup = true
	updated.emit()


func ledger_reward() -> int:
	return 12 if not backup else (9 if box_saved else 6)


func can_persuade() -> bool:
	return evidence >= 35


func neighbours_help() -> bool:
	return trust >= 55


func ending() -> Dictionary:
	var data := definition()
	var row: Dictionary = data["endings"][branch]
	var lines: Dictionary = data["ending_lines"]
	var result: Array[String] = [str(lines["main" if not backup else ("backup_box" if box_saved else "backup")])]
	result.append(str(lines["smashed" if trucks.values().has("smashed") else "sealed"]))
	result.append(str(lines["trust_high" if trust >= 60 else "trust_low"]))
	result.append(str(lines["liao"]))
	return {"title": row["title"], "scene": row["scene"], "text": row["text"], "lines": result}


# ---- 存檔 ----
func to_dict() -> Dictionary:
	return {"version": 1, "active": active, "mission": mission, "step": step, "branch": branch, "evidence": evidence, "trust": trust, "rescued": rescued, "vouchers": vouchers,
		"kept": kept.duplicate(), "board": board.duplicate(true), "fixed": fixed.duplicate(), "tries": tries, "oral": oral, "bag": bag.duplicate(), "trucks": trucks.duplicate(), "wrong": wrong.duplicate(),
		"plan": plan.duplicate(), "box_saved": box_saved, "saved": saved.duplicate(), "backup": backup, "jiang": jiang, "start_trust": int(_start.get("trust", trust))}


static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and is_finite(value) and value == floorf(value))) and value >= low and value <= high


static func _subset(value: Variant, allowed: Array, maximum: int) -> bool:
	if not value is Array or value.size() > maximum: return false
	var seen := {}
	for item: Variant in value:
		if not allowed.has(item) or seen.has(item): return false
		seen[item] = true
	return true


static func valid(data: Variant) -> bool:
	if not data is Dictionary or not _whole(data.get("version"), 1, 1): return false
	for name: String in ["active", "oral", "box_saved", "backup", "jiang"]:
		if not data.get(name) is bool: return false
	if not _whole(data.get("mission"), 0, STEPS.size()): return false
	var at := int(data["mission"])
	if not _whole(data.get("step"), 0, STEPS[at].size() - 1 if at < STEPS.size() else 0): return false
	if not data.get("branch") is String or (data["active"] and not BRANCHES.has(data["branch"])) or (not data["active"] and (data["branch"] != "" or at != 0 or int(data["step"]) != 0)): return false
	for name: String in ["evidence", "trust", "start_trust"]:
		if not _whole(data.get(name), 0, 100): return false
	if not _whole(data.get("rescued"), 0, 7) or not _whole(data.get("tries"), 0, 100000): return false
	var earned := 0
	for index: int in at: earned += int(definition()["missions"][index]["vouchers"])
	if not _whole(data.get("vouchers"), earned, earned): return false
	if not data.get("kept") is Dictionary or data["kept"].size() != 2 or not data["kept"].get("summary") is bool or not data["kept"].get("shift") is bool: return false
	if not data.get("board") is Array or data["board"].size() != 4: return false
	for row: Variant in data["board"]:
		if not row is Array or row.size() != 2 or not _whole(row[0], -1, 3) or not _whole(row[1], -1, 3): return false
	if not data.get("fixed") is Array or data["fixed"].size() > 3: return false
	for row: Variant in data["fixed"]:
		if not _whole(row, 0, 3): return false
	var ids: Array = definition()["exhibits"].map(func(row: Dictionary) -> String: return row["id"])
	if not _subset(data.get("bag"), ids, 3) or not _subset(data.get("wrong"), ["22", "64"], 2) or not _subset(data.get("saved"), PEOPLE, 3): return false
	if not data.get("trucks") is Dictionary: return false
	for plate: Variant in data["trucks"]:
		if not TRUCKS.has(plate) or data["trucks"][plate] not in ["sealed", "smashed"]: return false
	if at > 1 and data["trucks"].size() != 2: return false
	if at > 2 and data["saved"].size() != 3: return false
	if not data.get("plan") is Dictionary or data["plan"].size() != 4 or not data["plan"].get("box") is bool: return false
	var used := int(data["plan"]["box"])
	for id: String in PEOPLE:
		if data["plan"].get(id) not in ["ride", "walk"]: return false
		used += int(data["plan"][id] == "ride")
	return used <= (3 if data["branch"] == "rescue" else 2)


func from_dict(data: Variant) -> bool:
	if not valid(data): return false
	active = data["active"]
	mission = int(data["mission"])
	step = int(data["step"])
	branch = data["branch"]
	evidence = int(data["evidence"])
	trust = int(data["trust"])
	rescued = int(data["rescued"])
	vouchers = int(data["vouchers"])
	kept = data["kept"].duplicate()
	board = data["board"].map(func(row: Array) -> Array: return [int(row[0]), int(row[1])])
	fixed = data["fixed"].map(func(row: Variant) -> int: return int(row))
	tries = int(data["tries"])
	oral = data["oral"]
	hint = ""
	bag = data["bag"].duplicate()
	trucks = data["trucks"].duplicate()
	wrong = data["wrong"].duplicate()
	plan = data["plan"].duplicate()
	box_saved = data["box_saved"]
	saved = data["saved"].duplicate()
	backup = data["backup"]
	jiang = data["jiang"]
	_start = {"trust": int(data["start_trust"])}
	# 車隊、撤離、潛入都是即時段落：讀檔後從該段開頭來，不留半套狀態。
	if running():
		var name: String = RESUME.get(key(), key())
		step = STEPS[mission].find(name)
		if name == "convoy": trucks = {}
		elif name == "gather":
			saved = []
			box_saved = false
		elif name == "secure": backup = false
	updated.emit()
	return true
