class_name RewardAds
extends Node
## 玩家自選獎勵廣告的遊戲端。原生 App 透過 user:// 下的三個小檔案回應：
##   sdr_ads_req.json     遊戲 → 原生：config、load、show、privacy
##   sdr_ads_out.json     原生 → 遊戲：config、ready、unavailable、closed、note
##   sdr_ads_reward.json  原生 → 遊戲：看完廣告的憑條，存檔成功後才刪除
## 網頁版、桌機版和沒有回應的原生版一律 available=false，畫面不會出現廣告入口。

signal changed
## 有一張還沒入帳的憑條。主程式入帳並存檔後呼叫 settle()。
signal reward_waiting(receipt: String)
signal note(text: String)

enum {IDLE, LOADING, SHOWING}
const REQUEST := "user://sdr_ads_req.json"
const EVENTS := "user://sdr_ads_out.json"
const REWARD := "user://sdr_ads_reward.json"
const POLICY_URL := "https://mars-tw.github.io/taiwan-train-math/games/seven-district-reckoning/privacy.html"
const POLL_SECONDS := 0.2
const LOAD_SECONDS := 30.0
const SHOW_SECONDS := 120.0
const RETRY_SECONDS := 5.0
const NO_AD := "現在沒有廣告可以播。確認網路後再試一次，今天的次數不會扣。"
const NOT_FINISHED := "廣告沒有看完，這次領不到補給，今天的次數也不會扣。"
const NOTES := {
	"privacy_not_required": "你所在的地區不需要另外設定廣告隱私。",
	"privacy_offline": "請先連上網路，再打開廣告隱私選項。",
	"privacy_failed": "暫時打不開廣告隱私選項，請稍後再試。",
}

var native := false
var available := false
var state := IDLE
## 補給頁上顯示的最近一則結果。
var message := ""
var _outbox: Array[Dictionary] = []
var _poll := 0.0
var _clock := 0.0
var _retry := 0.0


static func is_native() -> bool:
	# The public offline app has no ad provider or reward bridge.
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	native = is_native()
	set_process(native)
	if native: _send({"op": "config"})


func busy() -> bool:
	return state != IDLE


func start() -> bool:
	if not available or state != IDLE: return false
	if FileAccess.file_exists(REWARD):
		_finish("上一份補給還沒存好，稍等一下再試。")
		return false
	message = ""
	_enter(LOADING)
	_send({"op": "load"})
	return true


## 還在準備時可以反悔。廣告開始播放後由播放畫面自己的關閉鈕處理。
func cancel() -> void:
	if state == LOADING: _enter(IDLE)


func open_privacy() -> void:
	if available and state == IDLE: _send({"op": "privacy"})


func settle(receipt: String) -> void:
	if _read(REWARD).get("receipt", "") == receipt:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(REWARD))
		_retry = 0.0


func _process(delta: float) -> void:
	# 播放廣告時主程式會暫停，回來的第一格不能把整段時間一次算進逾時。
	var step := minf(delta, 0.25)
	if state != IDLE:
		_clock += step
		if _clock > (LOAD_SECONDS if state == LOADING else SHOW_SECONDS): _finish(NO_AD)
	_retry -= step
	_poll += step
	if _poll < POLL_SECONDS: return
	_poll = 0.0
	_flush()
	if FileAccess.file_exists(EVENTS):
		var event := _read(EVENTS)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(EVENTS))
		_receive(event)
	# 存檔失敗時憑條會留著，隔幾秒再試。
	if _retry <= 0.0 and FileAccess.file_exists(REWARD):
		_retry = RETRY_SECONDS
		var receipt: Variant = _read(REWARD).get("receipt", "")
		if receipt is String and not receipt.is_empty(): reward_waiting.emit(receipt)


func _receive(event: Dictionary) -> void:
	match event.get("type", ""):
		"config":
			available = event.get("ads", false) == true
			changed.emit()
		"ready":
			if state == LOADING:
				_enter(SHOWING)
				_send({"op": "show"})
		"unavailable":
			if state != IDLE: _finish(NO_AD)
		"closed":
			# 看完時由憑條入帳並顯示結果。
			if event.get("earned", false) == true: _finish("")
			else: _finish(NOT_FINISHED)
		"note":
			var text: String = NOTES.get(event.get("code", ""), "")
			if not text.is_empty(): note.emit(text)


func _finish(text: String) -> void:
	message = text
	_enter(IDLE)


func _enter(value: int) -> void:
	state = value
	_clock = 0.0
	changed.emit()


func _send(packet: Dictionary) -> void:
	_outbox.append(packet)
	_flush()


## 原生端讀走前一個要求後，才放下一個。先寫暫存檔再改名，不會被讀到一半。
func _flush() -> void:
	if _outbox.is_empty() or FileAccess.file_exists(REQUEST): return
	var file := FileAccess.open(REQUEST + ".tmp", FileAccess.WRITE)
	if file == null: return
	file.store_string(JSON.stringify(_outbox[0]))
	file.close()
	if DirAccess.rename_absolute(REQUEST + ".tmp", REQUEST) == OK: _outbox.pop_front()


static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 4096: return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}
