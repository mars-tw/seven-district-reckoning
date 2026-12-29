extends RefCounted
## Entirely fictional, offline evidence. Never accepts personal or banking data.
signal changed

const CLAIMS := ["受款帳戶是恆曜公司專戶", "補繳保證金即可出金", "名額只剩最後三位"]
const PROOFS := ["戶名：林○翔（個人）", "轉帳時間：上週五 14：32", "轉帳金額：三十八萬元"]
const REASONS := ["公司專戶的說詞與個人戶名矛盾", "轉帳在下午，所以一定是詐騙", "金額很大，所以保證能出金"]
const CONCLUSION := "客服說收款的是公司專戶，收據上卻是個人戶名，兩邊對不起來。這足以質疑他的說詞，但不能證明收款人就是幕後主嫌。先不要再轉帳，對話跟收據都留著，再找人幫忙。"
var stage := 0
var selected_claim := -1
var feedback := ""

func reset() -> void:
	stage = 0
	selected_claim = -1
	feedback = ""

func preserve_message() -> bool:
	if stage != 0: return false
	stage = 1
	changed.emit()
	return true

func meet_witness() -> bool:
	if stage != 1: return false
	stage = 2
	feedback = "美晴：先對戶名。客服掛的保證，在我店裡連一顆螺絲都換不到。"
	changed.emit()
	return true

func select_claim(index: int) -> bool:
	if stage != 2 or index < 0 or index >= CLAIMS.size(): return false
	selected_claim = index
	feedback = ""
	changed.emit()
	return true

func clear_claim() -> void:
	if stage == 2 and selected_claim >= 0:
		selected_claim = -1
		changed.emit()

func link_proof(index: int) -> bool:
	if stage != 2 or selected_claim < 0 or index < 0 or index >= PROOFS.size(): return false
	if selected_claim != 0 or index != 0:
		feedback = "時間跟金額可以留證，但光靠這兩項，推翻不了公司專戶的說詞。再看一次戶名。"
		clear_claim()
		return false
	stage = 3
	feedback = "兩張證物連起來了。它們能支持哪一項判斷？"
	changed.emit()
	return true

func conclude(index: int) -> bool:
	if stage != 3 or index < 0 or index >= REASONS.size(): return false
	if index != 0:
		feedback = "證據只能指出說詞對不上，不能看時間或金額就猜人家有罪。再選一次。"
		return false
	stage = 4
	feedback = "案卷已封存｜可從暫停的「反詐案卷」重讀。"
	changed.emit()
	return true

func to_dict() -> Dictionary:
	var record := {"schema":1,"stage":stage}
	if stage == 2 and selected_claim >= 0: record.claim = selected_claim
	return record

static func valid(data: Variant) -> bool:
	return data is Dictionary and data.get("schema") == 1 and (data.get("stage") is int or data.get("stage") is float) and is_finite(float(data["stage"])) and float(data["stage"]) == floorf(float(data["stage"])) and int(data["stage"]) >= 0 and int(data["stage"]) <= 4

func from_dict(data: Dictionary) -> bool:
	if not valid(data): return false
	stage = int(data["stage"])
	selected_claim = -1
	feedback = ""
	var pick:Variant=data.get("claim",-1)
	if stage==2 and (pick is int or pick is float) and is_finite(float(pick)) and pick>=0 and pick<CLAIMS.size() and floorf(float(pick))==pick:
		selected_claim=int(pick)
		feedback="上次圈好了說詞，接著選收據上的欄位。"
	return true
