extends Control
## UI symbol, drawn with the same ink as the locked option label.
func _draw() -> void:
	var ink := Color("16181d")
	draw_arc(Vector2(9,17),5,PI,TAU,12,ink,2,true)
	draw_rect(Rect2(3,17,12,11),ink,false,2)
	draw_line(Vector2(9,21),Vector2(9,25),ink,2,true)
