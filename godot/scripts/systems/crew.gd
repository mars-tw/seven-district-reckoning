extends RefCounted
## 補給金只從已封存的委託結果推算。重看照片、讀檔或重試不會再次加錢。
const PLACES := ["shop", "lane", "roof"]
const NAMES := ["車店", "後巷", "頂樓"]
const POINTS := [Vector3(-58.0,0.10,57.0),Vector3(-34.3,0.10,52.0),Vector3(-60.6,0.10,59.6)]
const HANDS := ["wei","an"]
var found := 0
var partner := "wei"
var dispatch := ""
var left := 0.0
var decision := ""
var tuned := false
var guided := false

func stage() -> int:
	return mini(found,2)

func next_stop() -> String:
	return PLACES[stage()]

func task() -> String:
	if dispatch != "":
		return "%s在%s，還要 %d 秒" % [helper(),NAMES[stage()],ceili(left)]
	if found == 3:
		return "回車店決定怎麼交件" if decision.is_empty() else "送完了，回店裡聽聽後續"
	return ["到車店找外送包裡的信","去後巷，找紅車上的信","上車店頂樓，收下最後一封信"][found]

func helper() -> String:
	return "阿維" if partner == "wei" else "予安"

func send(purse: RefCounted) -> bool:
	if not can_send(): return false
	dispatch = partner
	left = float(duration(purse))
	return true

func can_send() -> bool:
	return found in [1,2] and dispatch.is_empty()

func duration(purse: RefCounted) -> int:
	var match_job := (found == 1 and partner == "wei") or (found == 2 and partner == "an")
	return (18 if match_job else 32) - (6 if purse.has("decor_tea") else 0)

func tick(delta: float) -> bool:
	if dispatch.is_empty(): return false
	left = maxf(0.0,left-delta)
	if left > 0.0: return false
	return collect(next_stop())

func collect(place: String) -> bool:
	if found >= 3 or next_stop() != place: return false
	dispatch = ""
	left = 0.0
	found += 1
	guided = false
	return true

func resolve(choice: String) -> bool:
	if found != 3 or not decision.is_empty() or choice not in ["return","copy"]: return false
	decision = choice
	guided = false
	return true

func earnings() -> int:
	return [0,30,80,140][found] + (60 if decision == "return" else 30 if decision == "copy" else 0)

func hint(purse: RefCounted) -> String:
	var jacket := str(purse.worn.get("jacket","jacket_navy"))
	if found == 3: return "泡茶桌讓夥伴每趟少跑六秒。"
	if found == 0: return "美晴說信就在橘色背帶中間。"
	if found == 1 and jacket in ["jacket_moss","jacket_char"]: return "你的外套不顯眼，靠近才看清楚。看雨衣右邊的行李架。"
	if found == 2 and jacket in ["jacket_brick","jacket_mustard"]: return "素蓉一眼就認出你，往橘色衣夾指了指。"
	return "找黃雨衣旁邊的牛皮紙袋。" if found == 1 else "信封跟衣服一起曬太陽。"

func to_dict() -> Dictionary:
	return {"found":found,"partner":partner,"dispatch":dispatch,"left":left,"decision":decision,"tuned":tuned,"guided":guided}

static func valid(d: Variant) -> bool:
	if not d is Dictionary or d.size() != 7: return false
	var n: Variant = d.get("found")
	var sec: Variant = d.get("left")
	if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > 3 or floorf(n) != n: return false
	if not (sec is int or sec is float) or not is_finite(float(sec)) or sec < 0 or sec > 32: return false
	if not d.get("tuned") is bool or not d.get("guided") is bool: return false
	if d.get("partner") not in HANDS or d.get("decision") not in ["","return","copy"]: return false
	if d.decision != "" and (n != 3 or d.guided): return false
	if d.get("dispatch") == "": return sec == 0
	return d.get("dispatch") == d.partner and (n == 1 or n == 2) and sec > 0 and not d.guided

func restore(d: Dictionary) -> void:
	found = int(d.get("found",0))
	partner = str(d.get("partner","wei"))
	dispatch = str(d.get("dispatch",""))
	left = float(d.get("left",0.0))
	decision = str(d.get("decision",""))
	tuned = bool(d.get("tuned",false))
	guided = bool(d.get("guided",false))
