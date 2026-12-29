extends RefCounted
## 中文換行：引擎沒帶斷行資料時，會在空格提早換行，也會讓句號單獨掉到下一行。
## 這裡依標籤實際寬度自己排，標點不放行首，數字與英文不拆開。

const NOT_FIRST := "，。、；：！？」』）／％…·"
const NOT_LAST := "「『（"


static func attach(label: Label) -> void:
	label.set_meta("raw", label.text)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_to_group("district_fit_text")
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.resized.connect(func() -> void: fit(label))


## 內容會一直換的標籤用這個改字：同一句不重排，換句或寬度變了才重排。
static func write(label: Label, value: String) -> void:
	if not label.has_meta("raw"): attach(label)
	if label.get_meta("raw") != value:
		label.set_meta("raw", value)
		label.set_meta("fitted", -1.0)
		label.text = value
	fit(label)


static func fit(label: Label) -> void:
	var width := floorf(label.size.x)
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var key := str(width,"/",size,"/",TranslationServer.get_locale())
	if width < 40.0 or str(label.get_meta("fitted", "")) == key: return
	label.set_meta("fitted", key)
	label.text = break_lines(label.tr(str(label.get_meta("raw"))), width - 2.0, func(value: String) -> float: return font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)


static func break_lines(raw: String, width: float, measure: Callable) -> String:
	var output: Array[String] = []
	for paragraph: String in raw.split("\n"):
		var line := ""
		for piece: String in _pieces(paragraph):
			if line.is_empty() or measure.call(line + piece) <= width:
				line += piece
				continue
			if NOT_FIRST.contains(piece[0]) and line.length() > 1:
				# 標點跟著前一個字一起下去；「……」這種連著的標點不拆開。
				var take := 1
				while take < line.length() - 1 and NOT_FIRST.contains(line.right(take)[0]): take += 1
				var tail := line.right(take)
				output.append(line.left(-take).strip_edges(false, true))
				line = tail + piece
			else:
				var carry := ""
				while line.length() > 1 and NOT_LAST.contains(line.right(1)):
					carry = line.right(1) + carry
					line = line.left(-1)
				output.append(line.strip_edges(false, true))
				line = (carry + piece).strip_edges(true, false)
		output.append(line)
	return "\n".join(output)


static func _pieces(value: String) -> Array[String]:
	var result: Array[String] = []
	var word := ""
	for character: String in value:
		var code := character.unicode_at(0)
		if code < 0x2E80 and character != " " and not NOT_FIRST.contains(character):
			word += character
			continue
		if not word.is_empty():
			result.append(word)
			word = ""
		result.append(character)
	if not word.is_empty(): result.append(word)
	return result
