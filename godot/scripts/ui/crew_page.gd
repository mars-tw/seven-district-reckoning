extends FullPage
## 實景走到據點才能直接採證。暫停選單可調度夥伴、查看已收的信。
const CENTERS := {"shop":Vector2(0.45,0.62),"lane":Vector2(0.32,0.61),"roof":Vector2(0.57,0.44)}
const TITLES := {"shop":"美晴車店","lane":"麵攤後巷","roof":"車店頂樓"}
var game: Node
var crew: RefCounted
var location := "shop"
var note := ""
var picture_box: TextureRect
var searching := false
var _page := "desk"
var _words: Label
var _result := ""

func _ready() -> void:
	crew = game.crew
	super._ready()

func back() -> bool:
	if _page != "desk":
		_page = "desk"
		note = ""
		rebuild()
	else:
		hud._resume()
	return true

func _choose(value: String) -> void:
	_page = value
	note = ""
	rebuild()

func _action(group: Container, title: String, callback: Callable, main: bool = false) -> Button:
	var b := button(title,callback,main)
	b.add_theme_font_size_override("font_size", points(15))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(b)
	return b

func rebuild() -> void:
	if not is_inside_tree() or not crew: return
	clear()
	hud.guard_transition()
	var area := safe()
	var tall := portrait()
	var w := floorf(area.size.x*0.43)
	var h := floorf(area.size.y*0.40)
	var art := Rect2(Vector2.ZERO,Vector2(area.position.x+w,screen().y))
	var panel := Rect2(area.position+Vector2(w,0),Vector2(area.size.x-w,area.size.y))
	if tall:
		art.size = Vector2(screen().x,area.position.y+h)
		panel = Rect2(area.position+Vector2(0,h),Vector2(area.size.x,area.size.y-h))
	picture_box = TextureRect.new()
	picture_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture_box.texture = load("res://assets/art/u8/"+location+".webp")
	picture_box.position = art.position
	picture_box.size = art.size
	picture_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture_box.mouse_filter = Control.MOUSE_FILTER_STOP
	picture_box.gui_input.connect(_photo)
	add_child(picture_box)
	leather(panel)
	var box := paper(panel.grow(-points(7)))
	var header := row(6)
	box.add_child(header)
	var leave := _action(header,"回街上" if _page == "desk" else "返回",back)
	leave.name = "CrewBack"
	leave.custom_minimum_size.x = points(74)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var title := text(TITLES[location],16 if small() else 19,ink,false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(title)
	header.add_child(text("%d／3 封" % crew.found,14,Color("894215"),false))
	var scroll := scroller()
	box.add_child(scroll)
	var body_text := column(4)
	body_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body_text)
	searching = _page == "desk" and crew.found < 3 and location == crew.next_stop() and game.at_crew_site(location)
	var content := _story()
	if _page == "team":
		content = "讓夥伴代收下一封，你可以繼續查案。阿維熟後巷，予安有頂樓鑰匙。等人回來才能再派。"
		if game.purse.has("decor_tea"): content += "\n店裡有泡茶桌，少跑六秒。"
	if _page == "finish": content = "三張單都蓋了同一顆章。直接還給麵攤，領 60 補給金。留份影本給予安，領 30。她能幫你認出櫃子，第二章拿帳冊就快兩秒。"
	if _page == "read": content = _letters()
	_words = text(content,16,ink)
	body_text.add_child(_words)
	var hint: String = note if not note.is_empty() else crew.hint(game.purse) if searching else crew.task()
	body_text.add_child(text(hint,14,Color("8c3616")))
	var actions := row(8)
	box.add_child(actions)
	if _page == "team":
		for who: String in ["wei","an"]:
			_action(actions,"阿維跑腿" if who == "wei" else "予安查單",_dispatch.bind(who),who == ("wei" if crew.found == 1 else "an"))
		return
	if _page == "finish":
		_action(actions,"交還原件",_settle.bind("return"))
		_action(actions,"留份影本",_settle.bind("copy"),true)
		return
	if _page == "read":
		_action(actions,"回去看案子",_choose.bind("desk"),true)
		return
	if crew.decision != "":
		_action(actions,"重讀三封信",_choose.bind("read"),true)
	elif crew.found == 3 and game.at_crew_site("shop") and location == "shop":
		_action(actions,"決定怎麼交件",_choose.bind("finish"),true)
	elif searching:
		_action(actions,"找不到信封",_help,true)
	elif crew.dispatch != "":
		_action(actions,"回街上等消息",hud._resume,true)
	else:
		_action(actions,"帶我去"+("車店" if crew.found == 3 else crew.NAMES[crew.stage()]),game.guide_crew,true)
	if crew.can_send(): _action(actions,"派夥伴",_choose.bind("team"))
	var lower := row(8)
	box.add_child(lower)
	if location == "shop":
		_action(lower,"換裝補給",game._open_supplies)
		if game.at_crew_site("shop"): _action(lower,"上頂樓",game.crew_stairs.bind(true))
	elif location == "roof": _action(lower,"下樓",game.crew_stairs.bind(false))
	else: _action(lower,"回到巷口",hud._resume)
	if crew.guided: _action(lower,"取消帶路",game.stop_crew_guide)

func _story() -> String:
	if _result != "": return _result
	if crew.decision == "return": return "老闆把原件釘回菜單。「誰再說沒點三碗，我就請他看單子。」\n交還原件，三封信共領 200 補給金。"
	if crew.decision == "copy": return "予安把影本上的章跟倉庫照片一對，認出了二號櫃。老闆也拿回原件了。\n三封信共領 170 補給金。"
	if crew.found == 3: return "阿維說他只送一碗麵，同一張單怎麼收了三次錢？帶三張單子回車店，請美晴一起核對。"
	if crew.dispatch != "": return "夥伴已經出門了。你也能搶先找到信，回店只算一份。"
	if searching:
		return ["美晴：「外送包借放一下。你那碗麵，老闆說你吃了三次。」\n點照片裡的信封，看看哪裡不對。","阿維：「雨衣借你，麵別泡到湯。」「那是湯麵。」「喔，那沒事。」\n點照片，找第二張取件單。","予安：「我說把單子晾乾，阿維連信封都曬上去了。」\n點照片，收下最後一封。"][crew.found]
	return ["美晴在修車，外送包裡留了一張取件單。親自到店裡看看。","同一碗麵，送到同個門牌，卻開了三張單。阿維最後一次停車在麵攤後巷。","雨停了。予安說，第三張單子被拿到車店頂樓晾了。"][crew.found]

func _letters() -> String:
	return "車店　「十二點，老闆出餐。」\n後巷　「十二點十分，阿維取餐。」\n頂樓　「十二點半，春伯簽收。」\n三張存根，三次請款。春伯說他連湯都只喝了一次。"


func _photo(event: InputEvent) -> void:
	if not searching: return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) and not (event is InputEventScreenTouch and event.pressed): return
	picture_box.accept_event()
	var tex := picture_box.texture.get_size()
	var bounds := picture_box.size
	var drawn := tex * maxf(bounds.x/tex.x,bounds.y/tex.y)
	var center: Vector2 = (bounds-drawn)*0.5 + CENTERS[location]*drawn
	var fits := {"shop":["jacket_navy"],"lane":["jacket_moss","jacket_char"],"roof":["jacket_mustard","jacket_brick"]}
	var forgiving: bool = game.purse.worn.get("jacket","") in fits[location]
	var radius := maxf(28.0,drawn.x*0.115)*(1.55 if forgiving else 1.0)
	if center.distance_to(event.position) > radius:
		_help()
		return
	if not crew.collect(location): return
	game.crew_changed()
	game._play_sfx("objective")
	searching = false
	_result = ["車店這張是出餐存根。老闆說阿維還留了一份。\n收下第一封，補給金 +30。","車架上的是取餐存根，時間差十分鐘，菜色和單號都一樣。\n收下第二封，補給金 +50。","曬衣繩上夾的是簽收聯。三張存根全到齊了。\n收下第三封，補給金 +60。"][crew.found-1]
	note = ""
	rebuild()

func _help() -> void:
	_words.text = {"shop":"打開的藍色外送包，裡面那個牛皮紙袋。","lane":"看腳踏車後座，黃色雨衣露出來的那一角。","roof":"橘色曬衣夾底下，信封就在半空中。"}[location]

func _dispatch(who: String) -> void:
	if not crew.can_send(): return
	crew.partner = who
	crew.guided = false
	if not crew.send(game.purse): return
	game.crew_changed()
	hud._resume()
	game._notice("%s出門了，在街上活動 %d 秒後回報。" % [crew.helper(),ceili(crew.left)] if game.save_error == OK else "進度還沒存好，請在暫停選單再存一次。")

func _settle(choice: String) -> void:
	if not crew.resolve(choice): return
	game.crew_changed()
	game._play_sfx("chain")
	_result = ""
	_choose("desk")
