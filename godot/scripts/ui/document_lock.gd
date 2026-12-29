extends Control
const Art = preload("res://scripts/ui/art_theme.gd")

func _draw() -> void:
	# 還鎖著的選項掛一節鐵鍊。
	Art.mark(self,"link_off",Vector2(9,22),20)
