extends Node
## Translate only strings sent to Godot’s UI. Source text, IDs and saves are untouched.
const CATALOG = "res://data/lang.json"
const CHOICES = ["auto","zh_TW","en","ja","ko","zh_CN"]
const NAMES = ["Auto","繁體中文","English","日本語","한국어","简体中文"]
const AUTO_NAMES = {"en":"Auto","zh_TW":"自動","zh_CN":"自动","ja":"自動","ko":"자동"}
const PREFS = "user://display-language.cfg"

class Catalog extends Translation:
	var values := {}
	var by_initial := {}
	var templates := []
	var cache := {}
	var cjk := RegEx.create_from_string("[一-鿿]")
	var token := RegEx.create_from_string("%(?:[0-9.\\-]*[sdfi]|%)")

	func prepare(data: Dictionary, column: int) -> void:
		if column < 0: return
		for key: String in data.text:
			values[key] = data.text[key][column]
			if not by_initial.has(key[0]): by_initial[key[0]] = []
			by_initial[key[0]].append(key)
		for group: Array in by_initial.values():
			group.sort_custom(func(a: String, b: String): return a.length() > b.length())
		for item: Array in data.patterns:
			templates.append([RegEx.create_from_string(item[1]), values[item[0]],item[2],RegEx.create_from_string(item[3])])

	func _get_message(message: StringName, _context: StringName) -> StringName:
		if values.is_empty(): return message
		var key := String(message)
		if values.has(key): return StringName(values[key])
		if cache.has(key): return cache[key]
		if not cjk.search(key): return message
		var result := StringName(render(key))
		if cache.size() >= 768: cache.clear()
		cache[key] = result
		return result

	func fill(pattern: String, hit: RegExMatch, depth: int) -> String:
		var index := 0
		var pos := 0
		var result := ""
		for slot: RegExMatch in token.search_all(pattern):
			result += pattern.substr(pos,slot.get_start()-pos)
			if slot.get_string() == "%%":
				result += "%"
			else:
				index += 1
				var field := hit.get_string(index)
				result += render(field,depth+1) if cjk.search(field) else field
			pos = slot.get_end()
		return result + pattern.substr(pos)

	func render(raw: String, depth := 0) -> String:
		if raw.is_empty() or depth > 6: return raw
		if values.has(raw): return values[raw]
		for item: Array in templates:
			if not raw.contains(item[2]): continue
			var match_full: RegExMatch = item[0].search(raw)
			if match_full: return fill(item[1],match_full,depth)
		# Some combat messages are assembled from a name, phase, HP and prompt.
		# Match one complete source fragment at a time, never retranslate the result.
		var offset := 0
		var result := ""
		while offset < raw.length():
			var start := offset
			var ch := raw[offset]
			if by_initial.has(ch):
				for key: String in by_initial[ch]:
					if raw.substr(offset,key.length()) == key and not key.contains("%"):
						result += str(values[key])
						offset += key.length()
						break
			if offset != start: continue
			var part := raw.substr(offset)
			for item: Array in templates:
				if not part.contains(item[2]): continue
				var hit: RegExMatch = item[3].search(part)
				if hit:
					result += fill(item[1],hit,depth)
					offset += hit.get_end()
					break
			if offset == start:
				result += ch
				offset += 1
		return result

var local_font: Font
var preference := "auto"
var current := ""
var table: Catalog
var catalog: Dictionary

func resolve(language: String) -> String:
	var id := language.to_lower().replace("-","_")
	match id.get_slice("_",0):
		"ja": return "ja"
		"ko": return "ko"
		"zh":
			if id.contains("_hant"): return "zh_TW"
			if id.contains("_hans"): return "zh_CN"
			return "zh_TW" if id.contains("_tw") or id.contains("_hk") or id.contains("_mo") else "zh_CN"
	return "en"

func _enter_tree() -> void:
	local_font = load("res://assets/fonts/SevenDistrictSansTC-Regular.otf") as Font
	var cjk_font := load("res://assets/fonts/Noto.otf") as Font
	if not local_font.fallbacks.has(cjk_font):
		var fonts: Array[Font] = local_font.fallbacks.duplicate()
		fonts.append(cjk_font)
		local_font.fallbacks = fonts
	catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var config := ConfigFile.new()
	if config.load(PREFS) == OK:
		var choice := str(config.get_value("display","language","auto"))
		if choice in CHOICES: preference = choice
	apply()

func _exit_tree() -> void:
	if table: TranslationServer.remove_translation(table)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and preference == "auto" and table: apply()

func apply() -> void:
	var selected := resolve(OS.get_locale()) if preference == "auto" else preference
	if current == selected: return
	if table: TranslationServer.remove_translation(table)
	current = selected
	table = Catalog.new()
	table.locale = current
	table.prepare(catalog,CHOICES.find(current)-2)
	table.add_message("language","language")
	TranslationServer.add_translation(table)
	TranslationServer.set_locale(current)
	# Custom touch captions and drawn evidence cards use tr() inside _draw().
	if is_inside_tree():
		for label: Node in get_tree().get_nodes_in_group("district_fit_text"):
			if label is Label: preload("res://scripts/ui/cjk_wrap.gd").fit(label)

func next_language() -> void:
	preference = CHOICES[(CHOICES.find(preference)+1)%CHOICES.size()]
	var config := ConfigFile.new()
	config.set_value("display","language",preference)
	if config.save(PREFS) != OK: push_warning("Cannot save display language.")
	apply()

func caption() -> String:
	return "A/文  " + (str(AUTO_NAMES[current]) if preference == "auto" else str(NAMES[CHOICES.find(preference)]))
