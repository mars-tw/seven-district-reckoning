extends Control
## Keep the source quote and the mismatching time in one compact comparison.
const Art = preload("res://scripts/ui/art_theme.gd")
const QUOTE = "我記得七號簿那兩筆都在六點以後。"
var record_index := 0
var show_quote := true
var resolved := false
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	var font := get_theme_default_font()
	var fs := 13 if size.x < 330 else 14
	var ink: Color = [Color("354652"),Color("54425e"),Color("654528")][record_index]
	var small := size.y < 70
	var short := size.y < 55
	if not show_quote:
		draw_string(font,Vector2(6,24),"核對結果｜保留其他兩欄。",HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Art.CHARCOAL)
		draw_string(font,Vector2(6,40 if short else 48),"首筆在前，末筆在後；合看是推論。",HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Art.CHARCOAL)
		return
	var first: String = ["陳奕廷｜「我記得七號簿那兩筆","吳安琪｜「同一本簿，有六點以前，","林秀蘭｜「七號簿上那兩筆，"][record_index]
	var last: String = ["都在六點以後。」","也有六點以後。」","全在傍晚六點以前。」"][record_index]
	draw_string(font,Vector2(6,12 if short else 14 if small else 16),first,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)
	draw_string(font,Vector2(6,25 if short else 28 if small else 34),last,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,ink)
	var x := 6.0
	var word := font.get_string_size(last.left(1),HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	draw_line(Vector2(x,27 if short else 31 if small else 37),Vector2(x+word,27 if short else 31 if small else 37),Art.RED,2,true)
	draw_line(Vector2(x+word*.5,29 if short else 33 if small else 39),Vector2(x+word*.5,33 if short else 40 if small else 48),Art.RED,1.5,true)
	draw_line(Vector2(44,33 if short else 40 if small else 48),Vector2(x+word*.5,33 if short else 40 if small else 48),Art.RED,1.5,true)
	draw_string(font,Vector2(6,46 if short else 54 if small else 65),["17：50 在前 ── 18：00 分界","17：50 在前 ── 18：10 在後","18：00 分界 ── 18：10 在後"][record_index],HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Art.CHARCOAL)
	if size.y >= 80:
		draw_string(font,Vector2(6,83),"核對原話，保留其他欄位。" if resolved else "這句原話能包含這筆嗎？",HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Art.CHARCOAL if resolved else Art.RED)
