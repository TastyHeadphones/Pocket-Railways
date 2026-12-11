extends RefCounted

const SLOT := "user://railway.json"
const VERSION := 2

static func load_slot(path: String = SLOT) -> Dictionary:
	var primary := _read(path)
	return primary if not primary.is_empty() else _read(path + ".bak")

static func store(model: RefCounted, settings: Dictionary, path: String = SLOT, now: int = -1) -> Error:
	var stamp := now if now >= 0 else int(Time.get_unix_time_from_system())
	var data := {"version": VERSION, "saved_at": stamp, "railway": model.encode(), "settings": settings}
	var temp := path + ".new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if not _read(path).is_empty():
		error = DirAccess.copy_absolute(path, path + ".bak.new")
		if error != OK:
			return error
		error = DirAccess.rename_absolute(path + ".bak.new", path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temp, path)

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var decoded: Variant = parser.data
	if decoded is Dictionary and (decoded.get("version") == 1 or decoded.get("version") == VERSION) and decoded.get("railway") is Dictionary:
		return decoded
	return {}

static func elapsed(data: Dictionary, now: int = -1) -> int:
	var stamp: Variant = data.get("saved_at")
	if not (stamp is int or stamp is float) or not is_finite(float(stamp)):
		return 0
	var current := now if now >= 0 else int(Time.get_unix_time_from_system())
	if stamp <= 0 or stamp >= current:
		return 0
	return mini(current - int(stamp), preload("res://scripts/railway_model.gd").MAX_OFFLINE)
