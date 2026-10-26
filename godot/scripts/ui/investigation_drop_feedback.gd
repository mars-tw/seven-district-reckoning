extends Control
## Neutral hover for either candidate; correctness is shown only after release.
const Art = preload("res://scripts/ui/art_theme.gd")
var panel: CanvasLayer
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 90
func _draw() -> void:
	if not panel.attachment_returning and (not panel.attachment_held or not panel.attachment_moved): return
	for candidate: Control in [panel.attachment_wrong,panel.attachment_target]:
		var rect := candidate.get_global_rect().grow(-3)
		var hovered: bool = (panel.attachment_hover == "wrong" and candidate == panel.attachment_wrong) or (panel.attachment_hover == "correct" and candidate == panel.attachment_target)
		if not panel.attachment_returning and hovered: draw_rect(rect,Art.CHARCOAL,false,2)
	if panel.attachment_returning:
		var rect: Rect2 = panel.attachment_wrong.get_global_rect().grow(-1)
		draw_rect(rect,Art.RED,false,2)
		var mark := rect.end-Vector2(13,13)
		draw_line(mark-Vector2(5,5),mark+Vector2(5,5),Art.RED,3,true)
		draw_line(mark+Vector2(-5,5),mark+Vector2(5,-5),Art.RED,3,true)
