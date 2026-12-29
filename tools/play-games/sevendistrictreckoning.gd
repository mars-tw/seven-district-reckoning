const Save = preload("res://scripts/save/save_manager.gd")

func snapshot(g) -> String:
	if g.is_test_mode or not g.expansion_complete: return ""
	var data: Dictionary = g._snapshot() if g.play_started else Save.load_state()
	return "" if data.is_empty() else JSON.stringify(data)

func local_stamp(g) -> String:
	return read_file("user://save1.json").sha256_text() + str(g.hud.get_menu_mode())

func restore(g, text: String) -> bool:
	if g.is_test_mode or not g.expansion_complete or g.hud.get_menu_mode() != "settings": return false
	var data := parse(text)
	if not g._valid_world_save(data): return false
	var before: Dictionary = g._snapshot()
	if not g._restore(data) or Save.save_state(data) != OK:
		g._restore(before)
		return false
	g._load()
	success()
	return true
