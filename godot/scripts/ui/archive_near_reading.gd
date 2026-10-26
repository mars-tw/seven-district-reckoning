extends Control
## Automatic close reading of the nearby physical board. No extra input surface.
const Art = preload("res://scripts/ui/art_theme.gd")
var signature := ""
func _draw() -> void:
	draw_style_box(Art.paper(),Rect2(Vector2.ZERO,size))
func refresh(result: Dictionary, case_id: String, viewport_size: Vector2) -> void:
	position = Vector2(12,80 if viewport_size.y >= 700 else 72)
	size = Vector2(minf(viewport_size.x-24,520),252 if case_id == "second_help" else 204)
	var key := case_id+str(result)+str(viewport_size)
	if key == signature: return
	signature = key
	for child: Node in get_children(): remove_child(child); child.queue_free()
	var frame := Art.paper(); frame.content_margin_left = 12; frame.content_margin_right = 12
	frame.content_margin_top = 10; frame.content_margin_bottom = 10
	add_theme_stylebox_override("panel",frame)
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation",4); add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 12; column.offset_right = -12; column.offset_top = 10; column.offset_bottom = -10
	var heading := Label.new(); heading.text = ("付款回放\n封存不變" if int(result.get("choice",0)) == 1 else "單件回放\n封存不變") if result.get("replay",false) else "公告欄\n停付留證" if case_id == "second_help" else "公告欄\n留存原件"
	heading.custom_minimum_size.y = 44
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_color_override("font_color",Art.RED if int(result.get("choice",0)) == 1 else Art.CHARCOAL)
	heading.add_theme_font_size_override("font_size",16); column.add_child(heading)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation",10); column.add_child(row)
	for i: int in int(result.count):
		var sheet := PanelContainer.new(); sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var paper := Art.paper(); paper.content_margin_left = 6; paper.content_margin_right = 6
		paper.content_margin_top = 8; paper.content_margin_bottom = 8; sheet.add_theme_stylebox_override("panel",paper)
		row.add_child(sheet)
		var ink := Label.new(); ink.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ink.text = (["甲：不收預付費\n服務承諾","乙：先付代辦費\n同案補充通知"][0 if result.papers[i] == "甲" else 1] if case_id == "second_help" else ["甲：車店收據\n17：42","乙：交接摘要\n17：55","丙：輪值資料\n18：00"][i] if case_id == "before_night" else ["首筆：17：50\n林秀蘭記收件","末筆：18：10\n陳奕廷記收件"][i])
		ink.add_theme_font_size_override("font_size",14); ink.add_theme_color_override("font_color",Art.CHARCOAL); sheet.add_child(ink)
	var status := Label.new()
	status.text = "付款已送出｜待撤回" if int(result.get("choice",0)) == 1 else "缺甲待補｜僅留乙件" if int(result.get("choice",0)) == 2 else "停付留證｜兩件齊全" if case_id == "second_help" else "留存 %d 份｜可回看完整原件" % int(result.count)
	if case_id == "second_help" and int(result.get("choice",0)) == 1 and int(result.get("payment_reviewed",0)) == 2:
		status.text = "已核對兩件｜撤回結果未知"
	status.add_theme_font_size_override("font_size",15)
	var mark := StyleBoxFlat.new(); mark.bg_color = Art.RED if int(result.get("choice",0)) == 1 else Art.CHARCOAL
	mark.content_margin_top = 5; mark.content_margin_bottom = 5; mark.content_margin_left = 8
	status.add_theme_stylebox_override("normal",mark); status.add_theme_color_override("font_color",Art.PAPER); column.add_child(status)
	var response := Label.new(); response.text = "美晴｜車店主理人" if case_id == "second_help" and viewport_size.x < 360 else result.line.get_slice("\n",0)
	response.add_theme_font_size_override("font_size",13); response.add_theme_color_override("font_color",Art.CHARCOAL)
	if case_id == "second_help":
		var speaker := HBoxContainer.new(); speaker.add_theme_constant_override("separation",10); column.add_child(speaker)
		var portrait := TextureRect.new(); portrait.name = "MeiqingArchivePortrait"
		var head := AtlasTexture.new(); head.atlas = Art.texture("meiqing-portrait"); head.region = Rect2(140,4,300,310)
		portrait.texture = head; portrait.custom_minimum_size = Vector2(64,64)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; speaker.add_child(portrait)
		response.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; response.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		response.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; speaker.add_child(response)
	else: column.add_child(response)
	queue_redraw()

func diagnostics() -> Dictionary:
	var labels: Array = []
	if not is_visible_in_tree(): return {"labels":labels,"portrait_rect":[]}
	for ink: Label in find_children("*","Label",true,false):
		var rect := ink.get_global_rect()
		labels.append({"text":ink.text,"rendered_text":ink.text,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
	var portrait := find_child("MeiqingArchivePortrait",true,false) as TextureRect
	var rect: Rect2 = portrait.get_global_rect() if portrait else Rect2()
	return {"labels":labels,"portrait_rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y] if portrait else []}
