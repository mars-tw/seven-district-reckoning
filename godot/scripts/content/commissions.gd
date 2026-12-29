class_name Commissions
extends RefCounted
## 委託簿的目錄：把街坊委託、街坊故事、跑腿、查證、回訪、街頭活動和相簿全部整理成同一種格式。
## 規則、進度和存檔都還在原本的系統裡，這裡只負責「有哪些、現在能不能做、按下去做什麼」。

const GROUPS := [["now", "手上的"], ["ask", "街坊託的"], ["run", "跑腿"], ["case", "查證"], ["play", "街頭"]]
const PEOPLE := {"SIDE-001": ["mei", "美晴"], "SIDE-004": ["yuan", "許予安"], "SIDE-007": ["zhou", "周成"], "SIDE-010": ["mei", "美晴"], "SIDE-011": ["surong", "吳素蓉"], "SIDE-012": ["surong", "吳素蓉"],
	"ACT-001": ["mei", "美晴"], "ACT-002": ["mei", "美晴"], "ACT-005": ["yuan", "許予安"], "ACT-006": ["surong", "吳素蓉"]}
const REVISIT_PEOPLE := [["mei", "美晴"], ["yuan", "許予安"], ["zhou", "周成"]]
const KIND_ICON := {"food": "food", "convenience": "shop", "parcel": "parcel"}

var world: Node3D


func setup(host: Node3D) -> void:
	world = host


func _point(station: String) -> Vector2:
	var place: Array = world.taiwan_life.stations[station]["position"]
	return Vector2(float(place[0]), float(place[1]))


## 全部項目。state：active 進行中、open 可以接、again 可以再做、locked 還沒開、done 做完了。
func all() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append_array(_side())
	rows.append_array(_stories())
	rows.append_array(_revisits())
	rows.append_array(_errands())
	rows.append_array(_cases())
	rows.append_array(_street())
	return rows


func find(key: String) -> Dictionary:
	for row: Dictionary in all():
		if row["key"] == key: return row
	return {}


func in_group(group: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in all():
		if group == "now":
			if row["state"] == "active": rows.append(row)
		elif row["group"] == group: rows.append(row)
	if group == "now" and rows.size() < 4: rows.append_array(nearby(4 - rows.size()))
	var order := {"active": 0, "open": 1, "again": 2, "locked": 3, "done": 4}
	for index: int in rows.size(): rows[index]["_at"] = index
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["_at"] < b["_at"] if order[a["state"]] == order[b["state"]] else order[a["state"]] < order[b["state"]])
	return rows


## 手上沒事時，推薦最近而且現在就能接的。
func nearby(count: int) -> Array[Dictionary]:
	var here := Vector2(world.player.global_position.x, world.player.global_position.z)
	var rows: Array[Dictionary] = []
	for row: Dictionary in all():
		if row["state"] == "open" and row["place"] is Vector2: rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return here.distance_squared_to(a["place"]) < here.distance_squared_to(b["place"]))
	return rows.slice(0, count)


func counts() -> Vector2i:
	var finished := 0
	var rows := all()
	for row: Dictionary in rows: finished += int(bool(row["finished"]))
	return Vector2i(finished, rows.size())


## 現在有沒有接著一件事：同時只做一件，才不會兩邊的方向打架。
func busy() -> Dictionary:
	for row: Dictionary in all():
		if row["state"] == "active": return row
	return {}


func _row(key: String, group: String, title: String, face: String, who: String, words: String, place: Variant, pay: String, state: String, finished: bool, more: Dictionary = {}) -> Dictionary:
	var row := {"key": key, "group": group, "title": title, "face": face, "who": who, "words": words, "place": place, "pay": pay, "state": state, "finished": finished, "now": "", "choices": [], "drop": false, "go": "接下", "where": ""}
	row.merge(more, true)
	return row


# ---- 街坊委託 6 ＋ 街頭活動 4 ----
func _optional_row(task: Dictionary, group: String) -> Dictionary:
	var id: String = task["id"]
	var optional: Node = world.optional
	var done: bool = optional._completed_tasks.has(id)
	var active: bool = optional.active_id == id and optional.status == "active"
	var state := "active" if active else "done" if done and not bool(task["repeatable"]) else "again" if done else "open"
	var first: String = task["objectives"][0]["targets"][0]
	var spot: Vector3 = world.targets.get(first, Vector3.ZERO)
	var pay := int(task["reward"]["parts_vouchers"])
	if id == "ACT-005": pay = 160
	var more := {"now": optional.get_active_text() if active else "", "drop": active, "go": "再挑戰一次" if state == "again" else "接下"}
	if done and optional.best_times.has(id): more["record"] = "最快 %.1f 秒" % float(optional.best_times[id])
	if id == "ACT-005": more["record"] = "拍了 %d／8 張" % optional.collected_points.size()
	return _row(id, group, str(task["title"]), PEOPLE[id][0], PEOPLE[id][1], str(task["summary"]) + "\n" + str(task["dialogue"]), Vector2(spot.x, spot.z), "補給金 %d" % pay if not done else "", state, done, more)


func _side() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for task: Dictionary in world.optional.tasks:
		if task["type"] == "side": rows.append(_optional_row(task, "ask"))
	return rows


# ---- 街坊故事 16 ----
func _stories() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var life: Node = world.taiwan_life
	for person: Dictionary in life.get_character_rows():
		for id: String in person.get("mission_ids", []):
			var task: Dictionary = life.tasks[id]
			var done: bool = life.records.has(id)
			var active: bool = life.active_id == id and life.status in ["active", "choosing", "returning"]
			var state := "active" if active else "done" if done else "open" if life.is_unlocked(id) else "locked"
			var talk: Array = person.get("arc_dialogue", [])
			var words := str(talk[mini(int(person["completed_episodes"]), talk.size() - 1)]) if not talk.is_empty() else str(task.get("dialogue", ""))
			var steps: Array = task.get("steps", [])
			var title := str(task["title"]).replace("第一章：", "").replace("第二章：", "")
			var more := {"now": life.get_active_text() if active else "", "drop": active and life.status in ["active", "choosing"], "where": str(life.stations[person["home_station"]]["title"])}
			if state == "locked": more["why"] = "先做完%s的上一件事" % person["name"]
			if active and life.status == "choosing": more["choices"] = life.get_choices()
			rows.append(_row(id, "ask", title, "life_" + str(person["id"]).to_lower(), str(person["name"]), words, _point(str(steps[0]["target"]) if not steps.is_empty() and life.stations.has(str(steps[0].get("target", ""))) else str(person["home_station"])), "補給金 %d" % int(task.get("reward", {}).get("cash", 0)) if not done else "", state, done, more))
	return rows


# ---- 回訪 3 ----
func _revisits() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var book: Node = world.revisits
	for index: int in book.ROUTES.size():
		var route: Dictionary = book.ROUTES[index]
		var record: Dictionary = book.records.get(route["id"], {})
		var active: bool = book.active == index
		var state := "active" if active else "again" if not record.is_empty() else "open" if book.unlocked(index) else "locked"
		var more := {"now": book.active_text() if active else "", "drop": active, "go": "再走一趟" if state == "again" else "接下"}
		if not record.is_empty():
			more["record"] = "走過 %d 趟，最快 %d 秒" % [int(record["runs"]), ceili(float(record["best_seconds"]))]
			more["note"] = str(route["note"])
		if state == "locked": more["why"] = "先走完「%s」" % book.ROUTES[index - 1]["title"]
		rows.append(_row("revisit:%d" % index, "ask", str(route["title"]), REVISIT_PEOPLE[index][0], REVISIT_PEOPLE[index][1], str(route["brief"]), Vector2(route["stops"][0].x, route["stops"][0].z), "一頁後記" if record.is_empty() else "", state, not record.is_empty(), more))
	return rows


# ---- 跑腿 18 ----
func _errands() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var life: Node = world.taiwan_life
	for entry: Dictionary in life.get_entries():
		if not bool(entry["repeatable"]): continue
		var id: String = entry["id"]
		var task: Dictionary = life.tasks[id]
		var active: bool = life.active_id == id and life.status in ["active", "choosing", "returning"]
		var wait := maxf(0.0, float(life.cooldowns.get(id, 0)) - life.clock)
		var state := "active" if active else "locked" if wait > 0.0 else "again" if bool(entry["completed"]) else "open"
		var first: Dictionary = task["steps"][0]
		var more := {"now": life.get_active_text() if active else "", "drop": active and life.status == "active", "go": "接這一單", "where": str(life.stations[first["target"]]["title"])}
		if wait > 0.0: more["why"] = "店家還在備貨，%d 秒後再來" % ceili(wait)
		if float(task.get("limit_seconds", 0)) > 0.0: more["record"] = "限時 %d 分鐘" % ceili(float(task["limit_seconds"]) / 60.0)
		rows.append(_row(id, "run", str(task["title"]).split("：")[-1], KIND_ICON[str(entry["category"])], str(task["title"]).split("：")[0], str(task.get("dialogue", "")), _point(str(first["target"])), "補給金 %d" % int(task["reward"]["cash"]), state, bool(entry["completed"]), more))
	return rows


# ---- 查證 1 ＋ 3 ----
func _cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var fraud: RefCounted = world.fraud_case
	var talks := ["先把客服的訊息留下來。", "到美晴車店，跟她對收據。", "客服的說詞，跟收據對不起來的是哪一句？", "兩張證物連起來了，能說明什麼？", "已經封存，隨時可以重看。"]
	rows.append(_row("fraud", "case", "三十八萬的收據", "mei", "美晴", "客服說錢匯進公司專戶。收據上寫的是誰？", Vector2(-52, 57), "", "done" if fraud.stage == 4 else "open", fraud.stage == 4, {"now": talks[fraud.stage], "go": "打開案卷", "opens": true}))
	var cases: RefCounted = world.investigations
	for info: Dictionary in cases.definitions:
		var id: String = info["id"]
		var record: Dictionary = cases.records[id]
		var active: bool = cases.active == id and not record["complete"]
		var state := "done" if record["complete"] else "active" if active else "open"
		var documents: Array = info["documents"]
		var more := {"go": "重看案卷" if record["complete"] else "打開案卷", "opens": true, "record": "找到 %d／%d 份原件" % [(record["collected"] as Array).size(), documents.size()]}
		if active and not documents.is_empty(): more["now"] = "找到 %d／%d 份原件" % [(record["collected"] as Array).size(), documents.size()]
		var point: Array = documents[0]["position"]
		rows.append(_row("case:" + id, "case", str(info["title"]), "yuan", "許予安", str(info.get("brief", info.get("summary", info.get("question", "")))), Vector2(float(point[0]), float(point[1])), "", state, bool(record["complete"]), more))
	return rows


# ---- 街頭：活動 4 ＋ 文化 4 ＋ 街區挑戰 3 ＋ 相簿 1 ----
func _street() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for task: Dictionary in world.optional.tasks:
		if task["type"] != "side": rows.append(_optional_row(task, "play"))
	var fun: Node = world.taiwan_activities
	for info: Dictionary in fun.get_rows():
		var id: String = info["id"]
		var active: bool = fun.active_id == id and fun.status == "active"
		var done: bool = bool(info["has_badge"])
		rows.append(_row(id, "play", str(info["title"]), "badge", str(fun.stations[info["station_id"]]["title"]), str(info["instruction"]), _point(str(info["station_id"])), "" if done else "徽章「%s」" % info["badge"], "active" if active else "again" if done else "open", done,
			{"now": fun.get_active_text() if active else "", "go": "去現場玩" if not _near(str(info["station_id"])) else "開始", "record": "最佳 %d 分" % int(info["best"]) if int(info["best"]) > 0 else "", "drop": active}))
	for goal: Dictionary in world.district_systems.get_challenges():
		var done: bool = goal["completed"]
		rows.append(_row("goal:" + str(goal["id"]), "play", str(goal["title"]), "goal", "平常做就會累積", str(goal["description"]), null, "" if done else "補給金 %d" % int(goal["reward_credits"]), "done" if done else "open", done, {"go": "", "record": "%d／%d %s" % [floori(float(goal["progress"])), int(goal["goal"]), goal["unit"]]}))
	var life: Node = world.taiwan_life
	rows.append(_row("album", "play", "街坊相簿", "album", "走到就收進來", "市場、夜市、河岸、老街和文創聚落。走到站點旁邊互動一下，這一站就收進相簿。", null, "", "done" if life.discovered_stations.size() == life.stations.size() else "open", life.discovered_stations.size() == life.stations.size(), {"go": "", "record": "收了 %d／%d 站" % [life.discovered_stations.size(), life.stations.size()], "album": true}))
	return rows


func _near(station: String) -> bool:
	return Vector2(world.player.global_position.x, world.player.global_position.z).distance_to(_point(station)) <= 4.5


# ---- 按下去 ----
## 回傳要跟玩家說的話；空字串表示已經照著做了。
func start(key: String) -> String:
	var row := find(key)
	if row.is_empty(): return "這一件找不到了。"
	if not row.has("opens"):
		var other := busy()
		if not other.is_empty() and other["key"] != key and not other.has("opens"): return "手上還有「%s」，先做完或先放下。" % other["title"]
		if not world.expansion_complete: return "外圍的街還在準備，再等一下就能出發。"
	if key == "fraud":
		world.hud.show_fraud_case()
		return ""
	if key.begins_with("case:"):
		world.hud.hide_menus()
		world.investigation_panel.open_case(key.trim_prefix("case:"))
		return ""
	if key.begins_with("revisit:"):
		world._start_revisit(int(key.trim_prefix("revisit:")))
		return ""
	if key.begins_with("SIDE") or key.begins_with("ACT-"):
		world._start_optional(key)
		return "" if world.optional.active_id == key else world.optional.last_notice
	if key.begins_with("TW-ACT"):
		var station := str(world.taiwan_activities.activities[key]["station_id"])
		if _near(station):
			world._start_activity(key)
			return ""
		guide(row)
		return ""
	if world.taiwan_life.tasks.has(key):
		world._start_life_task(key)
		return "" if world.taiwan_life.active_id == key else world.taiwan_life.last_notice
	return ""


func drop(key: String) -> void:
	if key.begins_with("revisit:"): world.revisits.cancel()
	elif key.begins_with("SIDE") or key.begins_with("ACT-"): world.optional.cancel_task()
	elif key.begins_with("TW-ACT"): world.taiwan_activities.cancel()
	elif world.taiwan_life.tasks.has(key): world.taiwan_life.cancel_task()


func choose(route: String) -> void:
	world._choose_life_route(route)


## 帶我去：箭頭改指這個地方。
func guide(row: Dictionary) -> void:
	if not row.get("place") is Vector2: return
	world._set_waypoint(row["place"])
	world._resume()
