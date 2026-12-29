extends Control
## Continuous record ribbon and insertion marker, drawn around actual hit targets.
const Art = preload("res://scripts/ui/art_theme.gd")
var origin_mode := false
var origin_caption := ""
var preview := -1
var record_mode := false
var highlights: Array = []
var pinned: Array = []
var pin_choices: Dictionary = {}
var sealed := false
var errors: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	# Nested VBox reflow can move a claim after the ribbon's first draw.
	# Follow the actual label endpoint while this dossier is on screen.
	if record_mode and (sealed or not pinned.is_empty()): queue_redraw()

func _draw() -> void:
	if origin_mode:
		Art.ink_box(self,Rect2(Vector2(2,2),size-Vector2(4,4)),Color(Art.KRAFT,0.7),2)
		draw_string(get_theme_default_font(),Vector2(5,size.y*.6),tr(origin_caption),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(Art.CHARCOAL,.45))
		return
	var width := size.x/3.0
	if record_mode:
		Art.ink(self,Vector2(width*.5,42),Vector2(size.x-width*.5,42),Art.KRAFT,3)
		for i: int in 3:
			var x := width*(i+.5)
			var active: bool = i in highlights or i in pinned or sealed
			Art.ink(self,Vector2(x,13),Vector2(x,42),Art.CHARCOAL if active else Art.KRAFT,2)
			# 頭一筆、分界、最後一筆：三種顏色的圖釘釘在同一條時間上。
			Art.mark(self,["pin_teal","pin_amber","pin_red"][i],Vector2(x,38),26,Color.WHITE if active else Color(1,1,1,0.62))
			if i in pinned or sealed:
				var ink: Color = Art.RED if i in errors else Color(Art.CHARCOAL,.55) if not errors.is_empty() else Art.CHARCOAL
				var claim := find_child("PinnedClaim"+str(i),true,false) as Label
				if claim:
					var endpoint := claim.global_position-global_position+Vector2(3,8)
					var edge := width*i+3
					Art.ink(self,Vector2(x,42),Vector2(edge,42),ink,3)
					Art.ink(self,Vector2(edge,42),Vector2(edge,endpoint.y),ink,3)
				Art.ink(self,Vector2(x,9),Vector2(x,15),Art.RED if i in errors else Art.CHARCOAL,2)
	else:
		for i: int in 3:
			var r := Rect2(i*width+2,2,width-4,size.y-4)
			draw_style_box(Art.paper(),r)
			if i == preview: draw_rect(r,Art.AMBER,true)
			Art.ink_box(self,r,Art.CHARCOAL if i == preview else Art.KRAFT,3 if i == preview else 1)
		if preview >= 0:
			var x := preview*width+2
			Art.ink(self,Vector2(x,0),Vector2(x,size.y),Art.CHARCOAL,4)
			Art.mark(self,"pin_red",Vector2(x,4),22)
