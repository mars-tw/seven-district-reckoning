class_name AlphaSave
extends RefCounted
## User-local schema-1 save envelope. Loading never repairs or overwrites damaged files.
## 讀不出來的存檔會先改名成 .damaged 留著，新的進度照樣存得進去。

static var last_message: String = ""


static func _slot_path(slot: int) -> String:
	return "user://save%d.json" % slot


static func _read_envelope(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 8 * 1024 * 1024:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {}
	var envelope: Variant = parser.data
	if not envelope is Dictionary or envelope.get("schema", 0) != 1 or not envelope.get("data", null) is Dictionary:
		return {}
	if envelope["data"].get("schema", 1) != 1:
		return {}
	return envelope


static func save_state(data: Dictionary, slot: int = 1) -> Error:
	if slot < 1 or slot > 99 or (data.has("schema") and data["schema"] != 1):
		last_message = "這份進度存不進去，原本的存檔沒動到。"
		return ERR_INVALID_DATA
	var path := _slot_path(slot)
	var temp_path := path + ".tmp"
	var backup_path := path + ".bak"
	var damaged := FileAccess.file_exists(path) and _read_envelope(path).is_empty()
	var envelope := {"schema": 1, "saved_at": Time.get_datetime_string_from_system(true), "data": data.duplicate(true)}
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		last_message = "空間可能滿了，這次沒存成。原本的存檔還在。"
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(envelope, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or _read_envelope(temp_path).is_empty():
		DirAccess.remove_absolute(temp_path)
		last_message = "存到一半中斷了，這次沒存成。原本的存檔還在。"
		return write_error if write_error != OK else ERR_FILE_CORRUPT
	if damaged:
		# 壞掉的那份不能拿去蓋掉還讀得出來的備份。以前是直接不存，之後每次都存不進去。
		if DirAccess.rename_absolute(path, path + ".damaged") != OK:
			DirAccess.remove_absolute(temp_path)
			last_message = "原本那份存檔讀不出來，也搬不開。可以繼續玩，但這次沒有存到。"
			return ERR_FILE_CORRUPT
	elif FileAccess.file_exists(path):
		var backup_error := DirAccess.copy_absolute(path, backup_path)
		if backup_error != OK:
			DirAccess.remove_absolute(temp_path)
			last_message = "舊存檔備份不起來，這次先不存。原本的存檔還在。"
			return backup_error
	var rename_error := DirAccess.rename_absolute(temp_path, path)
	if rename_error != OK:
		DirAccess.remove_absolute(temp_path)
		last_message = "這次沒存成，原本的存檔跟備份都還在。"
		return rename_error
	last_message = "進度存好了。"
	return OK


## 換成別支手機的進度之前，把現在這份另外留著，後悔了還找得回來。
static func keep_copy(data: Dictionary, slot: int = 1) -> Error:
	var file := FileAccess.open(_slot_path(slot) + ".before-import", FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"schema": 1, "saved_at": Time.get_datetime_string_from_system(true), "data": data}, "\t"))
	file.flush()
	return file.get_error()


static func has_save(slot: int = 1) -> bool:
	return FileAccess.file_exists(_slot_path(slot)) or FileAccess.file_exists(_slot_path(slot) + ".bak")


## 最新那份打得開、內容卻對不起來時，改用上一份。
static func load_backup(slot: int = 1) -> Dictionary:
	var backup := _read_envelope(_slot_path(slot) + ".bak")
	return backup["data"].duplicate(true) if not backup.is_empty() else {}


static func load_state(slot: int = 1) -> Dictionary:
	if slot < 1 or slot > 99:
		last_message = "沒有這份存檔。"
		return {}
	var path := _slot_path(slot)
	var envelope := _read_envelope(path)
	if not envelope.is_empty():
		last_message = "進度讀好了。"
		return envelope["data"].duplicate(true)
	var backup := _read_envelope(path + ".bak")
	if not backup.is_empty():
		last_message = "最新那份讀不出來，改讀上一份備份。原檔沒動到。"
		return backup["data"].duplicate(true)
	last_message = "這份存檔讀不出來，原本的檔案沒動到。" if FileAccess.file_exists(path) else "還沒有存檔可以讀。"
	return {}
