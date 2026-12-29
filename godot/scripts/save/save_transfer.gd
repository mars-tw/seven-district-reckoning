class_name SaveTransfer
extends RefCounted
## 換手機用的進度碼：匯出、讀碼、預覽。這裡只處理文字，要不要蓋掉現在的進度由主程式決定。
## 讀錯碼時只回傳原因，不碰任何存檔。

const HEAD := "SD7"
const VERSION := 1
const LIMIT := 60000 # 正常的碼大約三千字；再長的不是我們的。
const UNPACKED := 4 * 1024 * 1024
const MISSIONS := ["賠掉的存款", "假客服的門面", "兩個輪子的捷徑", "玻璃後面的人", "前站斷電"]
const CHAPTER_TWO := ["同一張名單", "空殼車隊", "換班之前", "沒有署名的帳冊"]


static func pack(data: Dictionary, extra: Dictionary = {}) -> String:
	var raw := JSON.stringify({"v": VERSION, "at": Time.get_date_string_from_system(), "data": data, "extra": extra}).to_utf8_buffer()
	var squeezed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var words := Marshalls.raw_to_base64(squeezed).replace("+", "-").replace("/", "_").replace("=", "")
	return "%s.%d.%d.%s.%s" % [HEAD, VERSION, raw.size(), check(words), words]


## 八碼檢查碼：少貼一段、多一個字都認得出來。
static func check(words: String) -> String:
	return words.sha256_text().left(8)


## {"ok":true,"data":…,"extra":…,"at":…} 或 {"ok":false,"why":"給玩家看的原因"}
static func unpack(code: String) -> Dictionary:
	var clean := ""
	for line: String in code.split("\n"): clean += line.strip_edges()
	clean = clean.replace(" ", "").replace("\t", "").replace("\r", "").replace("\u200b", "").replace("\ufeff", "")
	var start := clean.find(HEAD + ".")
	if clean.is_empty(): return _no("還沒有貼上進度碼。")
	if start < 0: return _no("這不是七期的進度碼。開頭要是 %s。" % HEAD)
	clean = clean.substr(start)
	if clean.length() > LIMIT: return _no("這段文字太長了，不像是進度碼。")
	var parts := clean.split(".")
	if parts.size() != 5: return _no("進度碼不完整，請從頭到尾整段複製。")
	if not parts[1].is_valid_int() or int(parts[1]) > VERSION: return _no("這份進度碼是比較新的版本做的，請先更新遊戲。")
	if not parts[2].is_valid_int() or int(parts[2]) < 20 or int(parts[2]) > UNPACKED: return _no("進度碼不完整，請從頭到尾整段複製。")
	if check(parts[4]) != parts[3]: return _no("進度碼少了一段或有字打錯，請重新整段複製。")
	var words := parts[4].replace("-", "+").replace("_", "/")
	while words.length() % 4 != 0: words += "="
	var squeezed := Marshalls.base64_to_raw(words)
	if squeezed.is_empty(): return _no("進度碼不完整，請從頭到尾整段複製。")
	var raw := squeezed.decompress(int(parts[2]), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(parts[2]): return _no("進度碼不完整，請從頭到尾整段複製。")
	var parser := JSON.new()
	if parser.parse(raw.get_string_from_utf8()) != OK or not parser.data is Dictionary: return _no("進度碼的內容讀不出來。")
	var box: Dictionary = parser.data
	if not box.get("data") is Dictionary or not box.get("extra", {}) is Dictionary: return _no("進度碼的內容讀不出來。")
	return {"ok": true, "data": box["data"], "extra": box.get("extra", {}), "at": str(box.get("at", ""))}


static func _no(why: String) -> Dictionary:
	return {"ok": false, "why": why}


## 一份進度的簡介：玩到哪、玩多久、有多少錢。首頁和匯入前的預覽共用。
static func card(data: Dictionary) -> Dictionary:
	if data.is_empty() or not data.get("missions") is Dictionary: return {}
	var main: Dictionary = data["missions"]
	var where := ""
	var chapter: Variant = data.get("chapter_two", {})
	var second: bool = chapter is Dictionary and bool(chapter.get("active", false))
	if bool(main.get("chapter_complete", false)) or second:
		var at := int(chapter.get("mission", 0)) if second else 0
		where = "第二章｜%s" % CHAPTER_TWO[at] if at < CHAPTER_TWO.size() else "兩章都完成了"
	else: where = "第一章｜%s" % MISSIONS[clampi(int(main.get("mission_index", 0)), 0, MISSIONS.size() - 1)]
	var minutes := floori(float(data.get("seconds_played", 0)) / 60.0)
	var played := "玩了 %d 分鐘" % minutes if minutes < 60 else "玩了 %d 小時 %d 分" % [minutes / 60, minutes % 60]
	return {"where": where, "note": "%s　補給金 %d" % [played, money(data)], "played": played, "money": money(data), "done": done(data)}


static func money(data: Dictionary) -> int:
	var total := 0
	for row: Array in [["district_systems", "credits"], ["taiwan_life", "cash"], ["optional", "wallet"], ["missions", "parts_vouchers"], ["chapter_two", "vouchers"]]:
		var part: Variant = data.get(row[0])
		if part is Dictionary and (part.get(row[1]) is int or part.get(row[1]) is float): total += int(part[row[1]])
	var crew_type := preload("res://scripts/systems/crew.gd")
	if crew_type.valid(data.get("crew")):
		var work := crew_type.new()
		work.restore(data.crew)
		total += work.earnings()
	var purse: Variant = data.get("purse")
	if purse is Dictionary and (purse.get("spent") is int or purse.get("spent") is float): total -= int(purse["spent"])
	return maxi(0, total)


## 委託簿裡做完幾件。
static func done(data: Dictionary) -> int:
	var count := 0
	for row: Array in [["taiwan_life", "records"], ["optional", "completed_tasks"]]:
		var part: Variant = data.get(row[0])
		if part is Dictionary and part.get(row[1]) is Dictionary: count += (part[row[1]] as Dictionary).size()
	return count
