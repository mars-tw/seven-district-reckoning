class_name ShopPage
extends FullPage
## 美晴車店：補給金只有這裡花，買的全部是看得到的東西。左半邊直接看穿上去、噴上去的樣子。

var purse: RefCounted
var wardrobe: Node
var systems: Node
var ads: Node
## 在補給台旁邊才能請美晴包紮。
var near := false
var hurt := false
var heal := Callable()
var slot := "jacket"
var note := ""
var _list: ScrollContainer
var _scroll := 0
var pending := ""
var _ad_panel := false
var in_car := false


func open() -> void:
	note = ""
	in_car = is_instance_valid(hud.crew_host) and hud.crew_host.player.mounted_vehicle == hud.crew_host.car
	if in_car: slot = "car"
	rebuild()


func rebuild() -> void:
	if purse == null or not is_inside_tree(): return
	if is_instance_valid(_list): _scroll = _list.scroll_vertical
	clear()
	hud.guard_transition()
	wardrobe.preview(slot, portrait())
	var area := safe()
	var place := Rect2(area.position + Vector2(area.size.x * 0.46, 0), Vector2(area.size.x * 0.54, area.size.y))
	if portrait(): place = Rect2(area.position + Vector2(0, area.size.y * 0.36), Vector2(area.size.x, area.size.y * 0.64))
	leather(place)
	var compact := small() and not portrait()
	var box := paper(place.grow(-roundi((6 if compact else 11) * scale_up())))
	if compact: box.add_theme_constant_override("separation",3)
	var head := row(6)
	box.add_child(head)
	var leave := button("返回", func() -> void: hud._menu_back())
	leave.name = "PageBack"
	leave.custom_minimum_size.x = points(60 if compact else 74)
	head.add_child(leave)
	var title := button("車店據點",func() -> void: hud.show_crew())
	title.name = "EnterGarage"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size",points(15))
	head.add_child(title)
	var money := text("補給金 %d" % purse.balance(), 14 if compact else 16, Color("8a3b12"), false)
	money.name = "Balance"
	head.add_child(money)
	if not pending.is_empty():
		var offer: Dictionary = purse.item(pending)
		box.add_child(text("換「%s」要 %d 補給金，換好就會用上。\n%s" % [offer.title,offer.cost,offer.line],16))
		var confirm := row(8)
		box.add_child(confirm)
		var yes := button("確定兌換",func() -> void: _buy(pending,int(offer.cost)),true)
		yes.name = "ConfirmLook"
		yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		confirm.add_child(yes)
		var no := button("先不用",func() -> void: pending = ""; rebuild())
		no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		confirm.add_child(no)
		return
	var tabs := GridContainer.new()
	var single := place.size.x >= points(346)
	tabs.columns = 6 if single else 3
	tabs.add_theme_constant_override("h_separation", 4)
	tabs.add_theme_constant_override("v_separation", 4)
	box.add_child(tabs)
	var short := {"jacket":"外套","bag":"背包","car":"車漆","bike":"單車","glow":"底燈","decor":"佈置"}
	for info: Dictionary in purse.catalog()["slots"]:
		var on: bool = slot == info["id"]
		var tab := button(short[info.id] if single else str(info["title"]), func() -> void:
			slot = str(info["id"])
			_scroll = 0
			note = ""
			if is_instance_valid(_list): _list.scroll_vertical = 0
			rebuild(), on)
		tab.name = "Slot_" + str(info["id"])
		tab.disabled = in_car and info.id in ["jacket","bag"]
		tab.custom_minimum_size = Vector2(points(44),points(44) if small() else points(48))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", points(13 if single else 15))
		tabs.add_child(tab)
	_list = scroller()
	box.add_child(_list)
	var stack := column(2)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_child(stack)
	if in_car: stack.add_child(text("下車後就能試穿外套、換背包。", 14, soft))
	if not note.is_empty(): stack.add_child(text(note, 15, Color("a8321f")))
	if near and hurt:
		stack.add_child(button("請美晴包紮一下（免費）", func() -> void:
			heal.call()
			hurt = false
			note = "美晴：手給我。……好了，下次先跑，不要逞強。"
			rebuild(), true))
	var grid := GridContainer.new()
	grid.columns = 2 if compact and place.size.x >= points(394) else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 5 if small() else points(10))
	if not small(): grid.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.add_child(grid)
	for info: Dictionary in purse.catalog()["items"]:
		if info["slot"] == slot: grid.add_child(_line(info,grid.columns == 2))
	_list.set_deferred("scroll_vertical", _scroll)
	if ads and ads.available:
		if compact and ads.state == ads.IDLE and not _ad_panel:
			var more := button("補給說明｜看廣告拿 40 補給金",func() -> void: _ad_panel = true; rebuild())
			more.name = "SupplyInfo"
			more.add_theme_font_size_override("font_size",14)
			box.add_child(more)
			return
		if _ad_panel:
			tabs.hide()
			_list.hide()
			box.add_child(button("回去挑款式",func() -> void: _ad_panel = false; ads.cancel(); rebuild()))
		_ad(box)
		# 紙張大小不變，在底框內保留空白，清單自行吸收高度差。
		var inset := Control.new()
		inset.custom_minimum_size.y = points(4 if small() else 10)
		inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(inset)


func _line(info: Dictionary, paired: bool = false) -> Control:
	var id := str(info["id"])
	var line := row(5 if paired else 8)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not small(): line.size_flags_vertical=Control.SIZE_EXPAND_FILL
	line.custom_minimum_size.y = points(48 if paired else 53 if small() else 72)
	var dot := picture(Art.ui("swatch"), points(26 if paired else 40 if small() else 53))
	dot.modulate = Color(str(info["color"])) if not str(info["color"]).is_empty() else wardrobe.default_color(slot)
	line.add_child(dot)
	var words := column(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	words.add_child(text(str(info["title"]), 15 if paired else 17 if small() else 20))
	if not paired: words.add_child(text(str(info["line"]), 13 if small() else 16, soft))
	var worn: bool = purse.wearing(id)
	var act: Button
	if worn:
		act = button("已擺" if paired and slot == "decor" else "已擺出來" if slot == "decor" else "用著", func() -> void: pass)
		act.disabled = true
	elif purse.has(id): act = button("換上", func() -> void:
		purse.wear(id)
		note = ""
		if hud.shop_changed.is_valid() and hud.shop_changed.call() == false: note = "換好了，請再存一次進度。"
		rebuild())
	else: act = button("%d" % int(info["cost"]), func() -> void: _review(id), purse.balance() >= int(info["cost"]))
	act.name = "Buy_" + id
	act.custom_minimum_size.x = points(59 if paired else 70 if small() else 92)
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(act)
	return line


func back() -> bool:
	if pending.is_empty() and not _ad_panel: return false
	pending = ""
	_ad_panel = false
	if ads: ads.cancel()
	rebuild()
	return true

func _review(id: String) -> void:
	var cost: int = int(purse.item(id).cost)
	if cost > purse.balance(): note = "還差 %d 補給金。" % (cost-purse.balance())
	else: pending = id
	rebuild()

func _buy(id: String, cost: int) -> void:
	if id != pending or pending.is_empty(): return
	pending = ""
	var problem: String = purse.buy(id)
	note = problem if not problem.is_empty() else "花了 %d 補給金，還有 %d。" % [cost, purse.balance()]
	if problem.is_empty() and hud.shop_changed.is_valid() and hud.shop_changed.call() == false:
		note = "已兌換，進度還沒存好。請回暫停選單再存一次。"
		_scroll = 0
		_list = null
	rebuild()


## 廣告只有玩家自己按才會播；額外的工具加成與外觀購買無關。
func _ad(box: VBoxContainer) -> void:
	var left: int = systems.supply_left()
	if ads.state == ads.LOADING:
		var line := row(8)
		box.add_child(line)
		line.add_child(text("正在準備廣告…", 15, soft))
		line.add_child(button("先不看了", ads.cancel))
		return
	if ads.state == ads.SHOWING:
		box.add_child(text("廣告播放中…", 15, soft))
		return
	var words := "看廣告，拿 %d 補給金｜今天還有 %d 次" % [systems.SUPPLY_CREDITS, left] if left > 0 else "今天的廣告看完了，明天再來"
	var watch := button(words, ads.start)
	watch.name = "SupplyAd"
	watch.disabled = left <= 0
	watch.add_theme_font_size_override("font_size", points(15))
	box.add_child(watch)
	var power: int = systems.tune_percent()
	var detail := "工具傷害已加 %d%%，之後只領補給金。" % power if power >= systems.TUNE_LIMIT else "工具傷害再加 %d%%，目前累計 %d%%，上限 %d%%。" % [systems.TUNE_STEP, power, systems.TUNE_LIMIT]
	box.add_child(text(detail + "\n補給金可換外觀和佈置，不能換成錢。", 13, soft))
	if not str(ads.message).is_empty(): box.add_child(text(str(ads.message), 14, Color("a8321f")))


func _exit_tree() -> void:
	if is_instance_valid(wardrobe): wardrobe.end_preview()
