class_name SaveSystem
extends RefCounted
## Speichern und Laden. Ein Spielstand ist der komprimierte GameState plus Kopfdaten.

const SAVE_DIR := "user://saves"
const EXTENSION := ".sav"
const AUTOSAVE_SLOTS := 3


static func save(state: GameState, slot_name: String) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := _path(slot_name)
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return FileAccess.get_open_error()
	var p := state.player()
	f.store_var({
		"header": {
			"name": slot_name,
			"date": state.date.format_long(),
			"country": p.name if p else "",
			"saved_at": Time.get_datetime_string_from_system(false, true),
			"version": GameState.SAVE_VERSION,
		},
		"state": state.to_dict(),
	})
	f.close()
	return OK


static func load_state(slot_name: String) -> GameState:
	var f := FileAccess.open_compressed(_path(slot_name), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return null
	var data: Variant = f.get_var()
	f.close()
	if not (data is Dictionary) or not data.has("state"):
		return null
	var st: Dictionary = data["state"]
	if int(st.get("version", 0)) != GameState.SAVE_VERSION:
		push_warning("Spielstand hat eine andere Version und kann nicht geladen werden.")
		return null
	return GameState.from_dict(st)


## Liste aller Spielstände, neueste zuerst: [{name, date, country, saved_at}]
static func list_saves() -> Array:
	var result := []
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return result
	for file in dir.get_files():
		if not file.ends_with(EXTENSION):
			continue
		var f := FileAccess.open_compressed(SAVE_DIR + "/" + file, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if f == null:
			continue
		var data: Variant = f.get_var()
		f.close()
		if data is Dictionary and data.has("header"):
			var h: Dictionary = data["header"]
			h["name"] = file.trim_suffix(EXTENSION)
			result.append(h)
	result.sort_custom(func(a, b): return String(a["saved_at"]) > String(b["saved_at"]))
	return result


static func delete(slot_name: String) -> void:
	DirAccess.remove_absolute(_path(slot_name))


## Automatisch speichern, reihum in drei Plätzen.
static func autosave(state: GameState) -> void:
	var slot := (state.date.month_index() % AUTOSAVE_SLOTS) + 1
	save(state, "Autosave %d" % slot)


static func _path(slot_name: String) -> String:
	return SAVE_DIR + "/" + slot_name.validate_filename() + EXTENSION
