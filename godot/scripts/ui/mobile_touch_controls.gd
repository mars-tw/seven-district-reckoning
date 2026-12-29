extends "res://scripts/ui/touch_controls.gd"
## 手機與平板的操作鍵。只有用得到的才出現，位置不會因為換任務而跑掉。
const Art = preload("res://scripts/ui/art_theme.gd")
const ICONS := {"wrench": "icon_wrench", "bat": "icon_bat", "pulse": "icon_pulse"}
## 右下角的排法，單位是手機的點；平板照按鈕大小等比放大。中心點從右下角往左、往上量。
const PLACES := {"dodge": [Vector2(201, 124), 58.0], "parry": [Vector2(124, 138), 60.0],
	"interact": [Vector2(62, 62), 78.0], "attack": [Vector2(148, 54), 66.0], "sprint": [Vector2(50, 146), 56.0], "mount": [Vector2(122, 138), 56.0],
	"cycle_weapon": [Vector2(217, 42), 50.0], "jump": [Vector2(148, 54), 66.0], "reset_vehicle": [Vector2(217, 42), 50.0]}
const TOP := {"委託簿": "icon_book", "地圖": "icon_map", "暫停": "icon_pause"}

var _canceled_fingers: Dictionary = {}
var _coach: Label
var _has_moved := false
var _has_interacted := false
var _context_attack := false
var _context_mounted := false
var _context_vehicle := ""
var _verb := ""
var _weapon := ""


class CaseJoystick extends TouchControls.JoystickVisual:
	var base: Texture2D = Art.ui("stick_base")
	var knob: Texture2D = Art.ui("stick_knob")
	func _draw() -> void:
		var middle := size * 0.5
		draw_texture_rect(base, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.66 + 0.2 * minf(1.0, vector.length())))
		var grip := size * 0.52
		draw_texture_rect(knob, Rect2(middle + vector * size.x * 0.27 - grip * 0.5, grip), false, Color(1, 1, 1, 0.95))


## 一顆鍵：底、圖示、字都是圖和字，按下去會縮一點、亮一點。
class Pad extends Control:
	var plate: Texture2D
	var icon: Texture2D
	var caption := ""
	var dark_text := false
	var pressed := false
	var bare := false
	var font: Font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf")
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED: queue_redraw()
	func _draw() -> void:
		var area := Rect2(Vector2.ZERO, size)
		if pressed: area = area.grow(-size.x * 0.045)
		var light := Color(1.28, 1.22, 1.12) if pressed else Color.WHITE
		if plate: draw_texture_rect(plate, area, false, Color(light, 0.94))
		if bare:
			var side := minf(size.x, size.y - 15.0) + 4.0
			if icon: draw_texture_rect(icon, Rect2((size.x - side) * 0.5, -2, side, side), false, light)
			_text(caption, 12, Vector2(size.x * 0.5, size.y - 3.0), Art.PAPER, 5)
			return
		if icon:
			var large := caption.is_empty()
			var width := area.size.x * (0.62 if large else 0.44)
			draw_texture_rect(icon, Rect2(area.get_center() - Vector2(width * 0.5, width * (0.5 if large else 0.80)), Vector2.ONE * width), false, light)
			if not large: _text(caption, 12, area.get_center() + Vector2(0, area.size.y * 0.31), Art.PAPER, 4)
		elif not caption.is_empty():
			var points := clampi(roundi(size.x * (0.235 if caption.length() <= 2 else 0.19)), 12, 24)
			_text(caption, points, area.get_center() + Vector2(0, points * 0.36), Art.CHARCOAL if dark_text else Art.PAPER, 0 if dark_text else 3)
	func _text(value: String, points: int, at: Vector2, color: Color, rim: int) -> void:
		value = tr(value)
		var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		while width > size.x-3 and points > 10:
			points -= 1
			width = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var from := at - Vector2(width * 0.5, 0)
		if rim > 0: draw_string_outline(font, from, value, HORIZONTAL_ALIGNMENT_LEFT, -1, points, rim, Color(0.02, 0.02, 0.03, 0.85))
		draw_string(font, from, value, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


func _ready() -> void:
	super._ready()
	var old_joystick := joystick
	joystick = CaseJoystick.new()
	joystick.name = "CaseJoystick"
	joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(joystick)
	old_joystick.queue_free()
	# 桌機版的格子排法不適用，改成自己擺位置。
	for index: int in [1, 2]:
		var holder := Control.new()
		holder.name = "ActionArc" if index == 1 else "CommandRow"
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		controls.add_child(holder)
		for child: Node in panels[index].get_children():
			panels[index].remove_child(child)
			holder.add_child(child)
		panels[index].queue_free()
		panels[index] = holder
	_floating_sprint.reparent(controls)
	_action_button(panels[1], "閃身", "dodge")
	_action_button(panels[1], "架開", "parry")
	for button: Node in controls.find_children("*", "Button", true, false): _dress(button as Button)
	_pad("jump").caption = "煞車"
	_coach = Label.new()
	_coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coach.add_theme_font_size_override("font_size", 14)
	_coach.add_theme_color_override("font_color", Art.PAPER)
	_coach.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_coach.add_theme_constant_override("outline_size", 5)
	_use_font(_coach)
	controls.add_child(_coach)
	set_interaction_context("")
	_layout()


## 按鈕本身留著負責觸控範圍，畫面全部交給 Pad。
func _dress(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]: button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_outline_color"]: button.add_theme_color_override(state, Color.TRANSPARENT)
	button.clip_text = true
	var pad := Pad.new()
	pad.name = "Pad"
	var action := str(_action_buttons.get(button, ""))
	pad.caption = button.text
	if TOP.has(button.text):
		pad.bare = true
		pad.icon = Art.ui(TOP[button.text])
	elif action == "interact":
		pad.plate = Art.ui("pad_hot")
		pad.dark_text = true
	elif action == "attack": pad.plate = Art.ui("pad_red")
	else: pad.plate = Art.ui("pad")
	button.tooltip_text = button.text
	button.add_child(pad)
	button.button_down.connect(_sync_pressed_feedback)
	button.button_up.connect(_sync_pressed_feedback)


func _pad(action: String) -> Pad:
	for button: Button in _action_buttons:
		if _action_buttons[button] == action: return button.get_node_or_null("Pad") as Pad
	return null


func _press_action(action: String, owner: String, strength: float = 1.0, minimum_ms: int = 0) -> void:
	# 第一指已放開，保留時間還沒過就再點，仍算第二次按下。另一指還按著則維持同一次。
	if action in ["parry", "attack", "interact"] and held.has(action) and not held[action]:
		Input.action_release(action)
	super._press_action(action, owner, strength, minimum_ms)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed: _canceled_fingers.erase(event.index)
	if event is InputEventScreenTouch and not event.pressed:
		if _canceled_fingers.has(event.index):
			_canceled_fingers.erase(event.index)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenDrag:
		if _canceled_fingers.has(event.index):
			get_viewport().set_input_as_handled()
			return
		var was_owned := _touch_owners.has(event.index)
		super._input(event)
		if was_owned and not _touch_owners.has(event.index): _canceled_fingers[event.index] = true
	else:
		super._input(event)
	_sync_pressed_feedback()


func _sync_pressed_feedback() -> void:
	if not controls: return
	var down: Array = []
	for owner: Dictionary in _touch_owners.values(): down.append(owner.get("button"))
	for button: Node in controls.find_children("*", "Button", true, false):
		var pad := button.get_node_or_null("Pad") as Pad
		if pad == null: continue
		var value: bool = button in down or (button as Button).button_pressed
		button.set_meta("touch_pressed", value)
		if pad.pressed != value:
			pad.pressed = value
			pad.queue_redraw()


## 走到能互動的東西旁邊才冒出來，鍵上寫的就是會做的事。
func set_interaction_context(caption: String) -> void:
	var words := caption if not caption.is_empty() else "互動"
	if _verb == caption and _pad("interact") and _pad("interact").caption == words: return
	_verb = caption
	for button: Button in _action_buttons:
		if _action_buttons[button] != "interact": continue
		button.text = words
		var pad := button.get_node_or_null("Pad") as Pad
		if pad:
			pad.caption = words
			pad.queue_redraw()
	_layout_actions()


func confirm_interaction() -> void:
	_has_interacted = true


func set_action_context(attack_available: bool, mounted: bool) -> void:
	if _context_attack == attack_available and _context_mounted == mounted: return
	_context_attack = attack_available
	_context_mounted = mounted
	_update_ride_pad()
	_layout_actions()


## 旁邊有車可以上，或人在車上時才給上下車的鍵。
func set_vehicle_context(kind: String) -> void:
	if _context_vehicle == kind: return
	_context_vehicle = kind
	_update_ride_pad()
	_layout_actions()

func _update_ride_pad() -> void:
	var pad := _pad("mount")
	if pad:
		pad.icon = Art.ui("icon_bike" if _context_vehicle == "bicycle" else "icon_car") if not _context_vehicle.is_empty() else null
		pad.caption = "下車" if _context_mounted else "騎車" if _context_vehicle == "bicycle" else "上車"
		pad.queue_redraw()


func show_parking_action(stopping: bool) -> void:
	var pad := _pad("mount")
	if not pad or not _context_mounted or _context_vehicle != "car": return
	var text := "停車" if stopping else "下車"
	if pad.caption != text:
		pad.caption = text
		pad.queue_redraw()

func set_weapon(id: String) -> void:
	if _weapon == id: return
	_weapon = id
	for action: String in ["attack", "cycle_weapon"]:
		var pad := _pad(action)
		if pad == null: continue
		pad.icon = Art.ui(ICONS[id]) if action == "attack" and ICONS.has(id) else null
		pad.caption = "" if pad.icon else "攻擊" if action == "attack" else "換"
		pad.queue_redraw()


func combat_cue(ready: bool, counter: bool, threat: bool, grab: bool = false, brace: bool = true) -> void:
	if not _context_attack: return
	var block := _pad("parry")
	if block:
		var active := grab or (threat and brace)
		var words := "抓摔" if grab else "架開"
		block.modulate.a = 1.0 if grab or brace else 0.47
		if block.dark_text != active or block.caption != words:
			block.caption = words
			block.dark_text = active
			block.plate = Art.ui("pad_hot" if active else "pad")
			block.queue_redraw()
	var step := _pad("dodge")
	if step:
		step.modulate.a = 1.0 if ready else 0.47
		var alert := ready and threat
		if step.dark_text != alert:
			step.caption = "閃！" if alert else "閃身"
			step.dark_text = alert
			step.plate = Art.ui("pad_hot" if alert else "pad")
			step.queue_redraw()
	var strike := _pad("attack")
	if not strike or (strike.caption == "反擊") == counter: return
	strike.caption = "反擊" if counter else ""
	strike.plate = Art.ui("pad_hot" if counter else "pad_red")
	strike.queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	if joystick_vector.length() > .2: _has_moved = true
	if _coach:
		_coach.visible = profile != "desktop" and not (_has_moved and _has_interacted)
		if _verb=="續核對":
			_coach.visible=profile!="desktop" and get_viewport().get_visible_rect().size.y<480.
			_coach.text="點續核對，接著比收據"
		elif not _has_interacted and _verb=="交談":
			# 平板的 HUD 已說明交談，短螢幕使用底部這一行。
			_coach.visible = _coach.visible and get_viewport().get_visible_rect().size.y<480.
			_coach.text = "點右下「交談」找美晴"
		else:
			_coach.text = "拖左邊搖桿走路" if not _has_moved else "靠近後點右下黃鍵"


func _toggle_sprint() -> void:
	super._toggle_sprint()
	var pad := _floating_sprint.get_node_or_null("Pad") as Pad
	if pad:
		pad.caption = _floating_sprint.text
		pad.plate = Art.ui("pad_hot" if sprint_toggle else "pad")
		pad.dark_text = sprint_toggle
		pad.queue_redraw()


func release_all() -> void:
	# Retain canceled ownership until lift: a paused/rotated finger cannot become a camera drag.
	for index: int in _touch_owners: _canceled_fingers[index] = true
	if joystick_index >= 0: _canceled_fingers[joystick_index] = true
	super.release_all()
	if _floating_sprint:
		var pad := _floating_sprint.get_node_or_null("Pad") as Pad
		if pad and (pad.caption != _floating_sprint.text or pad.dark_text):
			pad.caption = _floating_sprint.text
			pad.plate = Art.ui("pad")
			pad.dark_text = false
			pad.queue_redraw()
	_sync_pressed_feedback()


func _release_touch(index: int) -> void:
	var was_stick := index == joystick_index
	super._release_touch(index)
	if was_stick: _home_joystick()


func _notification(what: int) -> void:
	# Keep this round's background release independent of the uncommitted native patch.
	if what == NOTIFICATION_APPLICATION_PAUSED: release_all()
	super._notification(what)


func _scale() -> float:
	return clampf(float(settings.get("touch_button_size", 54)) / 54.0, 0.9, 1.3)


## 可以放按鍵的範圍，已經扣掉瀏海、圓角和底部手勢區。
func _safe() -> Rect2:
	var screen := get_viewport().get_visible_rect().size
	var margin := float(settings.get("safe_margin", 12))
	var side := maxf(margin, side_cutout) if screen.x > screen.y else margin
	var left := maxf(side, safe_insets.x)
	var right := maxf(side, safe_insets.z)
	var top := maxf(margin, safe_insets.y)
	var bottom := maxf(margin, safe_insets.w)
	return Rect2(left, top, screen.x - left - right, screen.y - top - bottom)


func _home_joystick() -> void:
	var safe := _safe()
	var radius := float(settings.get("joystick_radius", 56))
	joystick_origin = Vector2(safe.position.x + radius + 6.0, safe.end.y - radius - 12.0)
	joystick.position = joystick_origin - Vector2.ONE * radius
	joystick.queue_redraw()


func _layout() -> void:
	if panels.size() != 3 or not joystick: return
	if panels[1] is GridContainer or not _coach: # 還沒換成手機排法之前，先照底層的排。
		super._layout()
		return
	var screen := get_viewport().get_visible_rect().size
	if screen != _last_size: release_all()
	_last_size = screen
	var safe := _safe()
	var k := _scale()
	var portrait := screen.y > screen.x
	too_small = safe.size.y < 280 or safe.size.x < 326
	if too_small: release_all()
	panels[0].visible = not too_small and profile == "desktop"
	panels[0].position = Vector2(safe.position.x, safe.end.y - 140)
	panels[1].visible = not too_small
	panels[2].visible = not too_small
	small_view_hint.visible = too_small
	small_view_hint.position = Vector2(maxf(4, (screen.x - 240) * .5), maxf(4, screen.y - 50))
	joystick.size = Vector2.ONE * float(settings.get("joystick_radius", 56)) * 2.0
	joystick.visible = not too_small and profile != "desktop"
	_home_joystick()
	# 左半邊都能推搖桿，手指落在哪，搖桿就在哪。
	var top := safe.position.y + (210.0 if portrait else 92.0)
	joystick_zone = Rect2(Vector2(safe.position.x, top), Vector2(screen.x * 0.44 - safe.position.x, safe.end.y - top))
	var cell := Vector2(56, 56) * k
	var gap := 8.0 * k
	var index := 0
	for button: Node in panels[2].get_children():
		if not button is Button: continue
		(button as Button).visible = TOP.has(button.tooltip_text)
		if not TOP.has(button.tooltip_text): continue
		(button as Button).custom_minimum_size = cell
		(button as Button).size = cell
		(button as Button).position = Vector2((cell.x + gap) * index, 0)
		index += 1
	var width := cell.x * index + gap * maxi(0, index - 1)
	panels[2].size = Vector2(width, cell.y)
	panels[2].position = Vector2(safe.end.x - width, safe.position.y)
	_layout_actions()
	_coach.position = Vector2(10, screen.y - 26 - (safe_insets.w if portrait else 0.0))
	_coach.size = Vector2(screen.x - 20, 22)


func _layout_actions() -> void:
	if panels.size() != 3 or panels[1] is GridContainer: return
	var safe := _safe()
	var k := _scale()
	var bounds := Rect2(safe.end, Vector2.ZERO)
	for button: Button in _action_buttons.keys() + [_floating_sprint]:
		var action := str(_action_buttons.get(button, "sprint" if button == _floating_sprint else ""))
		if action.begins_with("move_") or (action == "sprint" and button != _floating_sprint): continue
		var wanted := false
		match action:
			"interact": wanted = not _verb.is_empty() and not _context_mounted
			"attack", "dodge", "parry": wanted = _context_attack and not _context_mounted
			"cycle_weapon": wanted = _context_attack and not _context_mounted
			"sprint": wanted = not _context_mounted
			"mount": wanted = _context_mounted or not _context_vehicle.is_empty()
			"jump", "reset_vehicle": wanted = _context_mounted
		button.visible = wanted and not too_small
		var side := maxf(48.0, float(PLACES[action][1]) * k)
		var center: Vector2 = safe.end - PLACES[action][0] * k
		if action == "mount" and _context_attack and not _context_mounted:
			center = safe.end - Vector2(274.0, 124.0) * k
		button.custom_minimum_size = Vector2.ONE * side
		button.size = Vector2.ONE * side
		var origin := center - Vector2.ONE * side * 0.5
		button.position = origin if button.get_parent() == controls else origin - panels[1].position
		if button.visible: bounds = bounds.merge(Rect2(origin, Vector2.ONE * side))
	panels[1].set_meta("bounds", bounds)


## 右下角現在看得到的鍵佔了哪一塊，讓方向箭頭和字幕避開。
func occupied() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not enabled or not controls.visible: return rects
	for button: Node in controls.find_children("*", "Button", true, false):
		if (button as Button).is_visible_in_tree(): rects.append((button as Button).get_global_rect())
	if joystick.visible: rects.append(joystick.get_global_rect())
	if _coach.is_visible_in_tree() and not _coach.text.is_empty() and _coach.modulate.a > 0.05:
		var wide := _coach.get_minimum_size()
		var middle := _coach.get_global_rect().get_center()
		rects.append(Rect2(middle-Vector2(wide.x*0.5+8.0,wide.y*0.5),Vector2(wide.x+16.0,wide.y)))
	return rects
