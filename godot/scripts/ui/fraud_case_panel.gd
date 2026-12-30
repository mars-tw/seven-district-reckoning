extends RefCounted
## Case-file typography and red evidence stamps, specific to this story.
const INK := Color("16181d")
const RED := Color("c4271c")
const Art = preload("res://scripts/ui/art_theme.gd")
const Desk = preload("res://scripts/ui/case_desk.gd")
var hud: CanvasLayer
var case: RefCounted
var compact := false
var tablet := false
var _choice_row: HBoxContainer
const Inspector = preload("res://scripts/ui/evidence_inspector.gd")
var _desk: TextureRect
var _cover: Control

class DossierBinding extends Control:
	func _draw() -> void:
		# 保留四十點的裝訂邊，依紙長分配實際的金屬環。
		var rings := maxi(3, roundi(size.y / 114.0))
		for index: int in rings:
			var y := size.y * (index + 0.5) / rings
			draw_texture_rect(Art.ui("ring"), Rect2(-44, y - 6, 36, 12), false)

func inspect(receipt: bool) -> void:
	var old: Node = hud._root.get_node_or_null("EvidenceInspector")
	if old:
		hud._root.remove_child(old)
		old.queue_free()
	var view := Inspector.new()
	view.receipt = receipt
	view.flip.connect(inspect)
	view.tree_exited.connect(hud._focus_first_button)
	hud._root.add_child(view)

func photos() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	hud._modal_box.add_child(row)
	for i: int in 2:
		var photo: Button = hud._button("甲・客服訊息" if i == 0 else "乙・轉帳收據",inspect.bind(i == 1),row)
		photo.name = "InspectMessage" if i == 0 else "InspectReceipt"
		photo.icon = Art.texture("icon-phone" if i == 0 else "icon-receipt")
		photo.focus_mode = Control.FOCUS_CLICK
		photo.set_meta("evidence_photo",true)
		photo.expand_icon = true
		photo.add_theme_constant_override("icon_max_width",56)
		photo.add_theme_font_size_override("font_size",13 if compact else 16)
		photo.custom_minimum_size.y = 48 if compact else 76
		Art.skin_button(photo)
		photo.tooltip_text = "點擊放大核對證物"

func setup(owner_hud: CanvasLayer, data: RefCounted) -> void:
	hud = owner_hud
	case = data
	hud.menu_opened.connect(_sync_desk)

## 案卷和暫停共用同一個視窗。離開時把桌面、封皮和「已選說詞」條件一起收掉。
func _sync_desk() -> void:
	var active: bool = hud.get_menu_mode() == "case"
	# 固定列跨頁共用。重開案卷或切頁時，先收掉上一頁的帶路鍵。
	var previous: Button = hud._return_footer.get_node_or_null("NextEvidence")
	if previous:
		hud._return_footer.remove_child(previous)
		previous.queue_free()
	if active and not is_instance_valid(_desk):
		_desk = Desk.lay_out(hud._dim)
		_cover = Desk.bind_sheet(hud._modal_panel)
	if is_instance_valid(_desk):
		if not active and _desk.visible: hud._return_footer.get_child(1).disabled = false
		_desk.visible = active
		_cover.visible = active

func line(text: String, accent: bool = false) -> void:
	var label: Label = hud._label(text,13 if compact else 22 if tablet else 17,INK)
	if accent:
		label.add_theme_color_override("font_color", RED if text.begins_with("已封存") or text.begins_with("七期留證簿") else Color("65502c"))
	if text.begins_with("核對完成") or text.begins_with("戶名已核對"):
		label.add_theme_color_override("font_color",RED if case.stage == 4 else Color("6f6b62"))
	if text.begins_with("七期留證簿"):
		Desk.title(label)
		label.add_theme_font_size_override("font_size",15 if compact else 24)
	elif text.begins_with("核對說詞"):
		label.add_theme_stylebox_override("normal",Desk.tape(true))
	hud._modal_box.add_child(label)

func contradiction() -> void:
	var strip := PanelContainer.new()
	strip.name = "EvidenceContradiction"
	strip.add_theme_stylebox_override("panel",Art.slip(false,Vector2(12,6)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	strip.add_child(row)
	for i: int in 3:
		if i == 1:
			var chain := Art.image("icon-chain",36)
			chain.custom_minimum_size.x = 36
			chain.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			row.add_child(chain)
		else:
			var label: Label = hud._label("選取證據\n公司專戶" if i == 0 else "矛盾結論\n個人戶名",13 if compact else 16,Desk.INK if i == 0 else Desk.VERMILION)
			if i == 0: label.add_theme_stylebox_override("normal",Desk.tape(true))
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(label)
	hud._modal_box.add_child(strip)
	strip.modulate.a = 0.45
	strip.create_tween().tween_property(strip,"modulate:a",1.0,0.24)

func button(text: String, action: Callable) -> Button:
	var b: Button = hud._button(text,action,_choice_row)
	if tablet:
		b.custom_minimum_size.y = 60
		b.add_theme_font_size_override("font_size",20)
	if compact:
		b.custom_minimum_size.y = 64 if _choice_row else 48
		b.add_theme_font_size_override("font_size",14)
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_color_override("font_focus_color",INK)
	b.add_theme_stylebox_override("normal",Art.slip())
	for state: String in ["hover","pressed","focus"]:
		b.add_theme_stylebox_override(state,Art.slip(state == "pressed"))
	return b

func choices_row() -> void:
	if hud.get_viewport().get_visible_rect().size.y >= 500: return
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation",6)
	hud._modal_box.add_child(_choice_row)

func proof_list() -> void:
	# Document cells are labels; only the separate compare tab is a button.
	var very_short := hud.get_viewport().get_visible_rect().size.y < 350
	var list: BoxContainer = HBoxContainer.new() if very_short else VBoxContainer.new()
	list.name = "EvidenceFactList"
	list.add_theme_constant_override("separation",4)
	hud._modal_box.add_child(list)
	for i: int in case.PROOFS.size():
		var row: BoxContainer = VBoxContainer.new() if very_short else HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation",8)
		list.add_child(row)
		var parts: PackedStringArray = case.PROOFS[i].split("：",true,1)
		var caption: Label = hud._label(parts[0],13 if compact else 16,Color("65502c"))
		caption.custom_minimum_size.x = 0 if very_short else 54 if compact else 68
		row.add_child(caption)
		var value: Label = hud._label(parts[1],13 if compact else 18,RED if i == 0 else INK)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)
		var action: Button = hud._button(case.PROOFS[i],choose_proof.bind(i),row)
		action.name = "CompareProof%d" % i
		action.clip_text = true
		action.autowrap_mode = TextServer.AUTOWRAP_OFF
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		action.size_flags_horizontal = Control.SIZE_SHRINK_END
		action.custom_minimum_size = Vector2(48,48)
		Art.skin_button(action)
		for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			action.add_theme_color_override(state,Color.TRANSPARENT)
		var tag: Label = hud._label("比對",13,Art.PAPER)
		tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		action.add_child(tag)
		if i < case.PROOFS.size()-1: list.add_child(VSeparator.new() if very_short else HSeparator.new())

func show_page() -> void:
	hud._modal_box.rotation = 0.0
	hud._open("case","","")
	var screen: Vector2 = hud.get_viewport().get_visible_rect().size
	compact = screen.y < 500 or screen.x < 360
	tablet = hud.device_profile == "tablet" and screen.x >= 700 and screen.y >= 600
	_choice_row = null
	var resume: Button = hud._return_footer.get_child(1)
	resume.disabled = false
	resume.visible = case.stage != 4
	hud._return_footer.get_child(0).visible = case.stage != 4
	var gate: Label = hud._modal_content.get_node_or_null("CaseGateReason")
	if not gate:
		gate = hud._label("",13,INK)
		gate.name = "CaseGateReason"
		hud._modal_content.add_child(gate)
		hud._modal_content.move_child(gate,hud._return_footer.get_index())
	gate.visible = case.stage == 2 and case.selected_claim < 0
	gate.text = "尚缺：選說詞，再比對收據戶名。" if case.selected_claim < 0 else "已選說詞；請比對收據欄位。"
	hud._modal_box.add_theme_constant_override("separation",3 if compact else 10)
	hud._modal_panel.add_theme_stylebox_override("panel",Art.paper(true))
	var binding: Control = hud._modal_panel.get_node_or_null("DossierBinding")
	if not binding:
		binding = DossierBinding.new()
		binding.name = "DossierBinding"
		binding.mouse_filter = Control.MOUSE_FILTER_IGNORE
		binding.resized.connect(binding.queue_redraw)
		hud._modal_panel.add_child(binding)
	binding.show()
	line("七期留證簿｜案卷 01・出金保證金",true)
	if case.stage in [2,3]: photos()
	match case.stage:
		0:
			line("證物甲｜恆曜客服對話・上週五")
			line("「哥放心，受款帳戶是恆曜公司專戶。先補繳四萬八千元解凍保證金，才能出金喔。」")
			line("阿遠：我轉了三十八萬。……這則訊息先留著，去車店找美晴對。")
			Art.skin_button(button("保存這則訊息",func() -> void: case.preserve_message(); show_page()),true)
		1:
			line("甲已留存 → 乙待核對 → 連結矛盾 → 封存",true)
			line("美晴在車店工作台旁邊，紅圍裙、手上拿扳手那個。走過去跟她講話。")
			line("左邊拖著走路，右邊滑著看四周。美晴會陪你對手機裡的轉帳收據。")
			Art.skin_button(button("收起案卷，去找美晴",hud._resume),true)
		2:
			if not compact:
				line("甲｜客服聲稱「公司專戶」")
				line("乙｜戶名記載「林○翔（個人）」")
			if case.selected_claim < 0:
				line("先選一句要核對的說詞",true)
				choices_row()
				for i: int in case.CLAIMS.size(): button(case.CLAIMS[i],choose_claim.bind(i))
			else:
				line("核對說詞：「%s」" % case.CLAIMS[case.selected_claim])
				if screen.y >= 750: contradiction()
				proof_list()
		3:
			if screen.y >= 600: contradiction()
			else: line("甲「公司專戶」對上 乙「個人戶名」",true)
			line("戶名已核對・連結完成。選擇證物支持的判斷。")
			choices_row()
			for i: int in case.REASONS.size(): button(case.REASONS[i],choose_reason.bind(i))
		4:
			if screen.y >= 600:
				var seal := Art.image("archive-seal",144 if screen.y >= 750 else 120)
				hud._modal_box.add_child(seal)
				seal.name = "ArchiveSeal"
				seal.modulate.a = 0.0
				seal.self_modulate.a = 0.0
				seal.scale = Vector2.ONE * 1.5
				var tween := seal.create_tween().set_parallel(true)
				tween.tween_property(seal,"modulate:a",1.0,0.12)
				tween.tween_property(seal,"scale",Vector2.ONE,0.30).from(Vector2.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tween.tween_property(seal,"self_modulate:a",1.0,0.01).set_delay(0.27)
				# The applicator is an absolute overlay inside a fixed impression slot.
				# It never changes container minima or paints a second paper over text.
				var applicator := TextureRect.new()
				applicator.name = "StampApplicator"
				# Moving impression and settled impression use the exact same asset.
				applicator.texture = seal.texture
				applicator.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				applicator.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				applicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
				applicator.size = Vector2(110,110)
				seal.add_child(applicator)
				# Evaluate the settled slot size each frame. Absolute positions set
				# before container layout used to send the stamp through the title.
				var place_stamp := func(offset: Vector2) -> void:
					applicator.size = Vector2.ONE*seal.size.y
					applicator.position = (seal.size-applicator.size)*0.5+offset
				place_stamp.call(Vector2(18,-8))
				var press := applicator.create_tween()
				press.tween_method(place_stamp,Vector2(18,-8),Vector2.ZERO,0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				press.tween_interval(0.09)
				press.tween_method(place_stamp,Vector2.ZERO,Vector2.ZERO,0.28)
				press.parallel().tween_property(applicator,"modulate:a",0.0,0.28)
				press.tween_callback(applicator.queue_free)
			if screen.y >= 750: line("公司專戶，其實是個人戶名",true)
			line(case.CONCLUSION)
			line("核對完成 4／4・證物甲乙可隨時重讀。",true)
			photos()
			var fresh:bool=hud._manager and not hud._manager.chapter_complete and hud._manager.mission_index==0 and hud._manager.get_target_key()=="phone"
			var next := button("帶我找桌上的手機" if fresh else "回到街區",func() -> void: hud.case_continue_requested.emit())
			next.name="NextEvidence"
			# 直向長文與矮螢幕都不必先捲到收據底部才能返回。
			next.reparent(hud._return_footer,false)
			# Preserve the established action while rendering it as secondary in
			# every state, including keyboard focus after a completed case.
			for state: String in ["normal","hover","pressed","focus"]:
				next.add_theme_stylebox_override(state,Art.button_style(false,false))
			for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
				next.add_theme_color_override(state,Art.PAPER)
	if not case.feedback.is_empty():
		hud._modal_box.add_child(hud._label(case.feedback,13,Color("65502c")))
	if not compact and case.stage != 4:
		var progress := PanelContainer.new()
		progress.name = "CaseEvidenceProgress"
		progress.add_theme_stylebox_override("panel",Art.slip(false,Vector2(12,6)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		progress.add_child(row)
		var icon := Art.image("icon-receipt",36)
		icon.custom_minimum_size.x = 36
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var progress_label: Label = hud._label(["尚未留證・先保存訊息","留證 1／4・前往車店","核對 2／4・點按證物放大核對","連結 3／4・選出證物支持的判斷"][case.stage],14,Desk.INK)
		progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(progress_label)
		hud._modal_box.add_child(progress)
		line("紙緣翻閱 ↓" if screen.y < 750 else "留證 → 核對 → 連結 → 封存",true)
	if not compact: hud._modal_box.add_child(hud._label("全部證物均為虛構；未連接銀行或通訊軟體。",13,Color("65502c")))
	hud._focus_first_button()
	hud._resize_modal.call_deferred()

func choose_claim(index: int) -> void:
	case.select_claim(index)
	show_page()

func choose_proof(index: int) -> void:
	case.link_proof(index)
	show_page()

func choose_reason(index: int) -> void:
	if case.conclude(index): hud.show_toast("第一份反詐案卷完成")
	show_page()
