class_name DistrictSystems
extends Node
## Local, grant-once progression. Main and optional mission ledgers are independent.
## Only verified world callbacks may record commission completion or destruction.

signal updated
signal notice(text: String)
signal rewarded(reward: Dictionary)

const DATA_PATH := "res://data/district_systems.json"
const MAX_JOURNAL := 30
const MAX_WALK_SPEED := 10.0
const MAX_SAMPLE_DELTA := 0.25
## 自選廣告補給：看完一支領一份，每天最多三份。累計、當日次數和補給金都在這份
## 帳本裡，隨同一次存檔寫入。前三份各加 2% 工具傷害，舊檔依已領份數換算。
const SUPPLY_CREDITS := 40
const SUPPLY_DAILY := 3
const SUPPLY_MAX := 99999
const TUNE_STEP := 2
const TUNE_LIMIT := 6
const RECEIPT_WINDOW := 12

var credits: int = 120
var xp: int = 0
var rank: int = 1
var paused: bool = false
var walking_distance: float = 0.0
var last_notice: String = ""
var _definition: Dictionary = {}
var _purchases: Dictionary = {}
var _commissions: Dictionary = {}
var _destroyed: Dictionary = {}
var _rewarded: Array = []
var _journal: Array = []
var _journal_sequence: int = 0
var _supply: Dictionary = {"total": 0, "day": 0, "count": 0, "last": ""}
var _walk_sample: Vector3 = Vector3.ZERO
var _has_walk_sample: bool = false


func _ready() -> void:
	_load_definition()


func _load_definition() -> void:
	if not _definition.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary and parsed.get("schema", 0) == 1:
		_definition = parsed
	else:
		push_error("Invalid district systems definition")


func reset() -> void:
	_load_definition()
	credits = int(_definition.get("starting_credits", 120))
	xp = 0
	rank = 1
	walking_distance = 0.0
	_purchases.clear()
	_commissions.clear()
	_destroyed.clear()
	_rewarded.clear()
	_journal.clear()
	_journal_sequence = 0
	_supply = {"total": 0, "day": 0, "count": 0, "last": ""}
	_has_walk_sample = false
	last_notice = ""
	updated.emit()


func set_paused(value: bool) -> void:
	paused = value
	# A resume, vehicle exit or respawn starts a new sample instead of adding a jump.
	_has_walk_sample = false


func reset_walk_sample() -> void:
	_has_walk_sample = false


func get_status() -> Dictionary:
	_load_definition()
	var ranks: Array = _definition.get("ranks", [])
	var rank_name: String = str(ranks[rank - 1]["name"]) if rank >= 1 and rank <= ranks.size() else ""
	return {"credits": credits, "xp": xp, "rank": rank, "rank_name": rank_name, "completed_challenges": _rewarded.size(), "max_rank": ranks.size()}


## 能力只跟著街區等級走，不賣。舊存檔買過的照樣算數。
func has_training(id: String) -> bool:
	_load_definition()
	return _purchases.has(id) or id != "healing" and not _offer(id).is_empty() and rank >= int(_offer(id)["unlock_rank"])


func tune_percent() -> int:
	return mini(TUNE_LIMIT, supply_total() * TUNE_STEP)


func get_stats() -> Dictionary:
	return {
		"max_stamina": 120.0 if has_training("stamina") else 100.0,
		"tool_damage_multiplier": (1.2 if has_training("tool_power") else 1.0) * (1.0 + tune_percent() / 100.0),
		"bike_accel_multiplier": 1.15 if has_training("vehicle_service") else 1.0
	}


func get_offers() -> Array[Dictionary]:
	_load_definition()
	var result: Array[Dictionary] = []
	for offer: Dictionary in _definition.get("offers", []):
		var row: Dictionary = offer.duplicate(true)
		var count: int = int(_purchases.get(offer["id"], 0))
		row["purchased"] = count
		row["unlocked"] = rank >= int(offer["unlock_rank"])
		row["sold_out"] = count >= _offer_limit(offer)
		row["affordable"] = credits >= int(offer["cost"])
		row["available"] = row["unlocked"] and not row["sold_out"] and row["affordable"]
		result.append(row)
	return result


func get_challenges() -> Array[Dictionary]:
	_load_definition()
	var result: Array[Dictionary] = []
	for challenge: Dictionary in _definition.get("challenges", []):
		var row: Dictionary = challenge.duplicate(true)
		row["progress"] = minf(_progress_for(str(row["id"])), float(row["goal"]))
		row["completed"] = _rewarded.has(row["id"])
		result.append(row)
	return result


func get_journal() -> Array:
	return _journal.duplicate(true)


func purchase(id: String, current_health: float = 100.0) -> Dictionary:
	_load_definition()
	# A shop menu pauses world activity, but an explicit purchase remains available.
	if not is_finite(current_health) or current_health < 0.0 or current_health > 100.0:
		return _purchase_error("invalid_health", "安全值讀不出來，這次沒有扣錢。")
	var offer := _offer(id)
	if offer.is_empty():
		return _purchase_error("unknown_item", "這個現在沒有賣。")
	if rank < int(offer["unlock_rank"]):
		return _purchase_error("locked", "完成街區挑戰，提升等級後就能購買。")
	if int(_purchases.get(id, 0)) >= _offer_limit(offer):
		return _purchase_error("sold_out", "這項整備已完成，或補給已領完。")
	if id == "healing" and current_health >= 100.0:
		return _purchase_error("full_health", "安全值已經滿了，先不用急救補給。")
	if credits < int(offer["cost"]):
		return _purchase_error("insufficient_credits", "補給金不夠，完成街區挑戰後再來。")
	credits -= int(offer["cost"])
	_purchases[id] = int(_purchases.get(id, 0)) + 1
	var effects: Dictionary = offer["effect"].duplicate(true)
	if id == "healing":
		effects["healing"] = minf(float(effects["healing"]), 100.0 - current_health)
		effects["health_after"] = current_health + float(effects["healing"])
	_record_journal("purchase", id, "購買「%s」，支出 %d 補給金。" % [offer["title"], offer["cost"]])
	_announce("%s已完成，剩下 %d 補給金。" % [offer["title"], credits])
	updated.emit()
	return {"ok": true, "reason": "", "id": id, "cost": int(offer["cost"]), "credits": credits, "effects": effects, "stats": get_stats()}


## 以裝置所在時區換算的日序，跨日比較只用整數。
static func today_index() -> int:
	return floori((Time.get_unix_time_from_system() + float(Time.get_time_zone_from_system()["bias"]) * 60.0) / 86400.0)


## 今天還能領幾份。day 晚於今天表示時鐘往回調，沿用已記下的次數；
## 差到兩天以上時今天不再發，由 settle_supply_day() 改記今天，隔天恢復正常。
func supply_left(today: int = -1) -> int:
	if today < 0:
		today = today_index()
	var day: int = int(_supply["day"])
	if today > day:
		return SUPPLY_DAILY
	return 0 if today < day - 1 else SUPPLY_DAILY - int(_supply["count"])


## 時鐘曾經調到很後面再調回來，就把日期改記為今天並視為領滿。有更動時回傳 true。
func settle_supply_day(today: int = -1) -> bool:
	if today < 0:
		today = today_index()
	if today >= int(_supply["day"]) - 1:
		return false
	_supply["day"] = today
	_supply["count"] = SUPPLY_DAILY
	updated.emit()
	return true


func supply_total() -> int:
	return int(_supply["total"])


func supply_receipt() -> String:
	return str(_supply["last"])


## 只在廣告看完後呼叫。receipt 是原生端給的單次編號，同一張不重複入帳。
func grant_supply(receipt: String, today: int = -1) -> bool:
	if not _valid_source(receipt) or receipt == _supply["last"] or receipt in _supply.get("recent", []) or int(_supply["total"]) >= SUPPLY_MAX:
		return false
	if today < 0:
		today = today_index()
	settle_supply_day(today)
	var used: int = SUPPLY_DAILY - supply_left(today)
	if used >= SUPPLY_DAILY: return false
	# 原生橋接同一時間只有一張待領憑條。也擋住跨日或延遲重播的近期編號。
	var recent: Array = _supply.get("recent", []).duplicate()
	if recent.is_empty() and _supply["last"] != "": recent.append(_supply["last"])
	recent.append(receipt)
	if recent.size() > RECEIPT_WINDOW: recent.pop_front()
	_supply["recent"] = recent
	_supply["day"] = maxi(int(_supply["day"]), today)
	_supply["count"] = mini(used + 1, SUPPLY_DAILY)
	_supply["total"] = int(_supply["total"]) + 1
	_supply["last"] = receipt
	credits += SUPPLY_CREDITS
	_announce("收到一份補給，補給金多了 %d，現在有 %d。" % [SUPPLY_CREDITS, credits])
	updated.emit()
	return true


## 重新開始會清空補給金，當天領過的次數仍然算數。
func keep_supply_day(saved: Variant) -> void:
	if saved is Dictionary and _valid_supply(saved):
		_supply["day"] = int(saved["day"])
		_supply["count"] = int(saved["count"])
		_supply["last"] = saved["last"]
		if saved.has("recent"): _supply["recent"] = saved["recent"].duplicate()
		updated.emit()


func _offer_limit(offer: Dictionary) -> int:
	return int(offer["max_purchases"]) + (int(_supply["total"]) if offer["id"] == "healing" else 0)


func _valid_supply(value: Dictionary) -> bool:
	if not _whole(value.get("total"), 0, SUPPLY_MAX) or not _whole(value.get("day"), 0, 9999999) or not _whole(value.get("count"), 0, SUPPLY_DAILY):
		return false
	if not value.get("last") is String or (value["last"] != "" and not _valid_source(value["last"])): return false
	if value.has("recent"):
		var ids: Variant = value["recent"]
		if not ids is Array or ids.is_empty() or ids.size() > RECEIPT_WINDOW: return false
		for id: Variant in ids:
			if not id is String or not _valid_source(id) or ids.count(id) != 1: return false
		if ids.back() != value["last"]: return false
	return true


func _purchase_error(reason: String, message: String) -> Dictionary:
	_announce(message)
	return {"ok": false, "reason": reason, "credits": credits, "effects": {}}


func record_walk(position_value: Vector3, delta: float, on_foot: bool, grounded: bool = true) -> float:
	_load_definition()
	if paused or not on_foot or not grounded or not _valid_position(position_value) or not is_finite(delta) or delta <= 0.0 or delta > MAX_SAMPLE_DELTA:
		_has_walk_sample = false
		return 0.0
	if not _has_walk_sample:
		_walk_sample = position_value
		_has_walk_sample = true
		return 0.0
	var difference: Vector3 = position_value - _walk_sample
	_walk_sample = position_value
	var distance: float = Vector2(difference.x, difference.z).length()
	# Reject a teleport instead of clamping it into a plausible walking reward.
	if absf(difference.y) > 1.25 or distance > MAX_WALK_SPEED * delta + 0.05:
		return 0.0
	var previous: int = floori(walking_distance)
	var added: float = minf(distance, maxf(0.0, _goal("walk") - walking_distance))
	walking_distance += added
	_check_challenges()
	if floori(walking_distance) != previous:
		updated.emit()
	return added


func record_action(event_name: String, target_key: String, source_uuid: String) -> bool:
	_load_definition()
	if paused or not _valid_source(source_uuid) or _has_source(source_uuid):
		return false
	var records: Dictionary
	if event_name == "side_completed" and target_key in _definition.get("commission_targets", []):
		records = _commissions
	elif event_name == "destroy" and target_key in _definition.get("tool_targets", []):
		records = _destroyed
	else:
		return false
	if records.has(target_key):
		return false
	records[target_key] = source_uuid
	_check_challenges()
	updated.emit()
	return true


func _has_source(source_uuid: String) -> bool:
	return source_uuid in _commissions.values() or source_uuid in _destroyed.values()


func _offer(id: String) -> Dictionary:
	for offer: Dictionary in _definition.get("offers", []):
		if str(offer["id"]) == id:
			return offer
	return {}


func _goal(id: String) -> float:
	for challenge: Dictionary in _definition.get("challenges", []):
		if str(challenge["id"]) == id:
			return float(challenge["goal"])
	return 0.0


func _progress_for(id: String) -> float:
	if id == "walk":
		return walking_distance
	if id == "commissions":
		return float(_commissions.size())
	if id == "tools":
		return float(_destroyed.size())
	return 0.0


func _check_challenges() -> void:
	for challenge: Dictionary in _definition.get("challenges", []):
		var id: String = str(challenge["id"])
		if not _rewarded.has(id) and _progress_for(id) >= float(challenge["goal"]):
			_rewarded.append(id)
			credits += int(challenge["reward_credits"])
			xp += int(challenge["reward_xp"])
			var before := rank
			rank = _rank_for(xp)
			var learned: Array[String] = []
			for offer: Dictionary in _definition.get("offers", []):
				if offer["id"] != "healing" and int(offer["unlock_rank"]) > before and int(offer["unlock_rank"]) <= rank and not _purchases.has(offer["id"]): learned.append(str(offer["description"]).trim_suffix("。"))
			_record_journal("reward", id, "完成「%s」，獲得 %d 補給金與 %d 經驗。" % [challenge["title"], challenge["reward_credits"], challenge["reward_xp"]])
			_announce("%s完成！獲得 %d 補給金，等級 %d。%s" % [challenge["title"], challenge["reward_credits"], rank, "" if learned.is_empty() else "、".join(learned) + "。"])
			rewarded.emit({"id": id, "credits": int(challenge["reward_credits"]), "xp": int(challenge["reward_xp"]), "rank": rank})
			updated.emit()


func _rank_for(value: int) -> int:
	var result: int = 1
	for entry: Dictionary in _definition.get("ranks", []):
		if value >= int(entry["xp"]):
			result = int(entry["rank"])
	return result


func _record_journal(event_name: String, id: String, message: String) -> void:
	_journal_sequence += 1
	_journal.append({"sequence": _journal_sequence, "event": event_name, "id": id, "text": message, "credits": credits, "xp": xp, "supply": int(_supply["total"])})
	while _journal.size() > MAX_JOURNAL:
		_journal.pop_front()


func _announce(message: String) -> void:
	last_notice = message
	notice.emit(message)


func to_dict() -> Dictionary:
	return {"schema": 1, "credits": credits, "xp": xp, "rank": rank, "walking_distance": walking_distance, "purchases": _purchases.duplicate(true), "commissions": _commissions.duplicate(true), "destroyed": _destroyed.duplicate(true), "rewarded": _rewarded.duplicate(), "journal": _journal.duplicate(true), "journal_sequence": _journal_sequence, "supply": _supply.duplicate(true)}


func from_dict(data: Dictionary) -> bool:
	_load_definition()
	if not _valid_state(data):
		return false
	credits = int(data["credits"])
	xp = int(data["xp"])
	rank = int(data["rank"])
	walking_distance = float(data["walking_distance"])
	_purchases = data["purchases"].duplicate(true)
	for id: String in _purchases:
		_purchases[id] = int(_purchases[id])
	_commissions = data["commissions"].duplicate(true)
	_destroyed = data["destroyed"].duplicate(true)
	_rewarded = data["rewarded"].duplicate()
	_journal = data["journal"].duplicate(true)
	for entry: Dictionary in _journal:
		for key: String in ["sequence", "credits", "xp"]:
			entry[key] = int(entry[key])
		# 1.0.0 的存檔沒有這一欄。
		entry["supply"] = int(entry.get("supply", 0))
	_journal_sequence = int(data["journal_sequence"])
	_supply = {"total": 0, "day": 0, "count": 0, "last": ""}
	if data.has("supply"):
		_supply = {"total": int(data["supply"]["total"]), "day": int(data["supply"]["day"]), "count": int(data["supply"]["count"]), "last": data["supply"]["last"]}
		if data["supply"].has("recent"): _supply["recent"] = data["supply"]["recent"].duplicate()
	_has_walk_sample = false
	last_notice = ""
	updated.emit()
	return true


func _valid_state(data: Dictionary) -> bool:
	if not _whole(data.get("schema"), 1, 1) or _definition.is_empty():
		return false
	var supply: Variant = data.get("supply", {"total": 0, "day": 0, "count": 0, "last": ""})
	if not supply is Dictionary or not _valid_supply(supply):
		return false
	var supplies: int = int(supply["total"])
	if not _whole(data.get("credits"), 0, 430 + supplies * SUPPLY_CREDITS) or not _whole(data.get("xp"), 0, 280) or not _whole(data.get("rank"), 1, 4):
		return false
	if not _number(data.get("walking_distance"), 0.0, _goal("walk")):
		return false
	for key: String in ["purchases", "commissions", "destroyed"]:
		if not data.get(key) is Dictionary:
			return false
	var sources: Array = []
	if not _valid_records(data["commissions"], _definition["commission_targets"], sources) or not _valid_records(data["destroyed"], _definition["tool_targets"], sources):
		return false
	if not data.get("rewarded") is Array or data["rewarded"].size() > 3:
		return false
	var expected_rewards: Array = []
	var expected_xp: int = 0
	var expected_credits: int = int(_definition["starting_credits"]) + supplies * SUPPLY_CREDITS
	for challenge: Dictionary in _definition["challenges"]:
		var progress: float = float(data["walking_distance"])
		if challenge["id"] == "commissions":
			progress = float(data["commissions"].size())
		elif challenge["id"] == "tools":
			progress = float(data["destroyed"].size())
		if progress >= float(challenge["goal"]):
			expected_rewards.append(challenge["id"])
			expected_xp += int(challenge["reward_xp"])
			expected_credits += int(challenge["reward_credits"])
	var observed: Array = []
	for reward_id: Variant in data["rewarded"]:
		if not reward_id is String or reward_id not in expected_rewards or reward_id in observed:
			return false
		observed.append(reward_id)
	if observed.size() != expected_rewards.size() or int(data["xp"]) != expected_xp or int(data["rank"]) != _rank_for(expected_xp):
		return false
	var purchase_count: int = 0
	for id: Variant in data["purchases"]:
		if not id is String:
			return false
		var offer: Dictionary = _offer(id)
		var count: Variant = data["purchases"][id]
		if offer.is_empty() or not _whole(count, 1, int(offer["max_purchases"]) + (supplies if id == "healing" else 0)) or int(data["rank"]) < int(offer["unlock_rank"]):
			return false
		expected_credits -= int(count) * int(offer["cost"])
		purchase_count += int(count)
	if int(data["credits"]) != expected_credits or expected_credits < 0:
		return false
	return _valid_journal(data, purchase_count + expected_rewards.size(), supplies)


func _valid_records(records: Dictionary, allowed: Array, sources: Array) -> bool:
	if records.size() > allowed.size():
		return false
	for id: Variant in records:
		if not id is String or id not in allowed or not records[id] is String or not _valid_source(records[id]) or records[id] in sources:
			return false
		sources.append(records[id])
	return true


func _valid_journal(data: Dictionary, count: int, supplies: int) -> bool:
	if not data.get("journal") is Array or not _whole(data.get("journal_sequence"), 0, 18 + supplies) or int(data["journal_sequence"]) != count:
		return false
	var entries: Array = data["journal"]
	if entries.size() != mini(count, MAX_JOURNAL):
		return false
	var previous: int = maxi(0, count - MAX_JOURNAL)
	var ceiling: int = 430 + supplies * SUPPLY_CREDITS
	var purchase_tally: Dictionary = {}
	var reward_tally: Array = []
	for entry: Variant in entries:
		if not entry is Dictionary or not _whole(entry.get("sequence"), previous + 1, previous + 1) or not _whole(entry.get("credits"), 0, ceiling) or not _whole(entry.get("xp"), 0, 280) or not entry.get("text") is String or entry["text"].length() > 300:
			return false
		if not entry.get("id") is String or not _whole(entry.get("supply", 0), 0, supplies):
			return false
		previous += 1
		if entry.get("event") == "purchase":
			purchase_tally[entry["id"]] = int(purchase_tally.get(entry["id"], 0)) + 1
		elif entry.get("event") == "reward":
			reward_tally.append(entry["id"])
		else:
			return false
	# 帳本只留最近 30 筆。先推回第一筆之前的餘額，再逐筆重算，被截掉的部分也對得起來。
	var earlier: int = data["rewarded"].size() - reward_tally.size()
	if earlier < 0 or data["rewarded"].slice(earlier) != reward_tally:
		return false
	var seen_credits: int = int(_definition["starting_credits"])
	var seen_xp: int = 0
	for challenge: Dictionary in _definition["challenges"]:
		if data["rewarded"].slice(0, earlier).has(challenge["id"]):
			seen_credits += int(challenge["reward_credits"])
			seen_xp += int(challenge["reward_xp"])
	var dropped: int = 0
	for id: String in data["purchases"]:
		var remaining: int = int(data["purchases"][id]) - int(purchase_tally.get(id, 0))
		if remaining < 0:
			return false
		dropped += remaining
		seen_credits -= remaining * int(_offer(id)["cost"])
	for id: String in purchase_tally:
		if not data["purchases"].has(id):
			return false
	if dropped + earlier + entries.size() != count:
		return false
	var seen_supply: int = 0
	for entry: Dictionary in entries:
		var id: String = entry["id"]
		if entry["event"] == "purchase":
			var offer: Dictionary = _offer(id)
			if offer.is_empty() or _rank_for(seen_xp) < int(offer["unlock_rank"]):
				return false
			seen_credits -= int(offer["cost"])
			if entry["text"] != "購買「%s」，支出 %d 補給金。" % [offer["title"], offer["cost"]]:
				return false
		else:
			var found: bool = false
			for challenge: Dictionary in _definition["challenges"]:
				if challenge["id"] == id:
					found = true
					seen_credits += int(challenge["reward_credits"])
					seen_xp += int(challenge["reward_xp"])
					# 挑戰改過名字：舊存檔裡用舊名字記的那一筆照樣算數。
					var names: Array = [challenge["title"]]
					names.append_array(challenge.get("former_titles", []))
					if not names.any(func(title: String) -> bool: return entry["text"] == "完成「%s」，獲得 %d 補給金與 %d 經驗。" % [title, challenge["reward_credits"], challenge["reward_xp"]]):
						return false
			if not found:
				return false
		if int(entry.get("supply", 0)) < seen_supply:
			return false
		seen_supply = int(entry.get("supply", 0))
		var balance: int = seen_credits + seen_supply * SUPPLY_CREDITS
		if int(entry["credits"]) != balance or int(entry["xp"]) != seen_xp or balance < 0:
			return false
	return seen_credits + supplies * SUPPLY_CREDITS == int(data["credits"]) and seen_xp == int(data["xp"])


func _valid_source(value: String) -> bool:
	if value.is_empty() or value.length() > 96:
		return false
	for index: int in value.length():
		var character: int = value.unicode_at(index)
		if not ((character >= 48 and character <= 57) or (character >= 65 and character <= 90) or (character >= 97 and character <= 122) or character in [45, 46, 58, 95]):
			return false
	return true


func _valid_position(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z) and absf(value.x) <= 200.0 and absf(value.y) <= 50.0 and absf(value.z) <= 200.0


func _number(value: Variant, minimum: float, maximum: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= minimum and float(value) <= maximum


func _whole(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value, float(minimum), float(maximum)) and float(value) == floor(float(value))
