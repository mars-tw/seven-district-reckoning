class_name Purse
extends RefCounted
## 只有一種錢：補給金。
## 以前分成補給金、生活金、零件券三種，後兩種沒有地方花。各系統自己的帳照舊記，
## 這裡把它們加總成一個數字，所以舊存檔讀幾次都是同一個結果，不會重複換。

signal changed
const DATA := "res://data/shop_looks.json"

static var _catalog: Dictionary = {}
var spent := 0
var owned: Array[String] = []
var worn: Dictionary = {}
## 舊存檔第一次打開時，要跟玩家說清楚換成多少，說過就不再說。
var told := true
## 各來源目前的數量：{"supply":…, "life":…, "vouchers":…}
var sources := Callable()


static func catalog() -> Dictionary:
	if _catalog.is_empty(): _catalog = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _catalog


static func item(id: String) -> Dictionary:
	for row: Dictionary in catalog()["items"]:
		if row["id"] == id: return row
	return {}


static func slot(id: String) -> Dictionary:
	for row: Dictionary in catalog()["slots"]:
		if row["id"] == id: return row
	return {}


func _init() -> void:
	reset(false)


## 重新開始遊戲：錢歸零，買過的外觀留著。
func reset(keep_looks: bool = true) -> void:
	spent = 0
	told = true
	if not keep_looks:
		owned.clear()
		worn.clear()
	for row: Dictionary in catalog()["items"]:
		if int(row["cost"]) > 0: continue
		if not owned.has(row["id"]): owned.append(row["id"])
		if not worn.has(row["slot"]): worn[row["slot"]] = row["id"]
	changed.emit()


func earned() -> int:
	if not sources.is_valid(): return 0
	var total := 0
	for value: Variant in (sources.call() as Dictionary).values(): total += int(value)
	return total


func balance() -> int:
	return maxi(0, earned() - spent)


func has(id: String) -> bool:
	return owned.has(id)


func wearing(id: String) -> bool:
	var row := item(id)
	return not row.is_empty() and (worn.get(row["slot"]) == id if bool(slot(row["slot"])["one"]) else owned.has(id))


## 回傳空字串代表買到了，否則是要跟玩家說的話。
func buy(id: String) -> String:
	var row := item(id)
	if row.is_empty(): return "這個現在沒有賣。"
	if owned.has(id): return "這個已經有了。"
	if balance() < int(row["cost"]): return "還差 %d 補給金。" % (int(row["cost"]) - balance())
	spent += int(row["cost"])
	owned.append(id)
	wear(id)
	return ""


func wear(id: String) -> bool:
	var row := item(id)
	if row.is_empty() or not owned.has(id): return false
	if bool(slot(row["slot"])["one"]): worn[row["slot"]] = id
	changed.emit()
	return true


func color(slot_id: String) -> String:
	return str(item(str(worn.get(slot_id, ""))).get("color", ""))


func to_dict() -> Dictionary:
	return {"version": 1, "spent": spent, "owned": owned.duplicate(), "worn": worn.duplicate(), "told": told}


static func valid(data: Variant) -> bool:
	if not data is Dictionary or int(data.get("version", 0)) != 1: return false
	var paid: Variant = data.get("spent")
	if not (paid is int or paid is float) or not is_finite(float(paid)) or float(paid) != floorf(float(paid)) or paid < 0 or paid > 10000000: return false
	if not data.get("told") is bool or not data.get("owned") is Array or not data.get("worn") is Dictionary: return false
	var seen := {}
	for id: Variant in data["owned"]:
		if not id is String or item(id).is_empty() or seen.has(id): return false
		seen[id] = true
	for key: Variant in data["worn"]:
		if not key is String or not data["worn"][key] is String or not seen.has(data["worn"][key]) or item(data["worn"][key])["slot"] != key: return false
	return true


func from_dict(data: Dictionary) -> bool:
	if not valid(data): return false
	owned.assign(data["owned"])
	worn = data["worn"].duplicate()
	reset(true)
	spent = int(data["spent"])
	told = data["told"]
	changed.emit()
	return true


## 1.1.0 以前的存檔沒有這一份：外觀都是原本的樣子，生活金和零件券直接算進補給金。
func from_old_save() -> void:
	reset(false)
	told = false


## 舊玩家第一次打開時說的那句話；沒有舊錢可換就不說。
func merge_words() -> String:
	if told or not sources.is_valid(): return ""
	var row: Dictionary = sources.call()
	var parts: Array[String] = []
	if int(row.get("life", 0)) > 0: parts.append("生活金 %d" % int(row["life"]))
	if int(row.get("vouchers", 0)) > 0: parts.append("零件券 %d" % int(row["vouchers"]))
	if parts.is_empty(): return ""
	return "%s，都換成補給金了，一比一。現在有 %d，到美晴車店挑外套、車漆和店面佈置。" % ["、".join(parts), balance()]
