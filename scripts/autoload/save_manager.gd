extends Node
## Файл сохранения. Формат — JSON (только данные: числа, строки, флаги, словари),
## поэтому подменённый файл не может выполнить код, как это возможно с ресурсами .tres.
## Запись безопасная: сначала во временный файл, потом подмена — если приложение закроют
## посреди записи, останется прежнее целое сохранение.
## Старое сохранение save.tres (прежние версии игры) один раз переносится в JSON.

const SAVE_DIR := "user://saves/"
const SAVE_PATH := "user://saves/save.json"
const TMP_PATH := "user://saves/save.json.tmp"
const LEGACY_PATH := "user://saves/save.tres"
const LEGACY_SCRIPT := "res://scripts/resources/save_data.gd"
const VERSION := 2

func save_game(data: SaveData) -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var dict := {"version": VERSION}
	for p in _fields(data):
		dict[p] = data.get(p)
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Не удалось записать сохранение: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(dict, "\t"))
	f.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	var err := DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	if err != OK:
		push_error("Не удалось заменить файл сохранения: %s" % error_string(err))

func load_game() -> SaveData:
	for path: String in [SAVE_PATH, TMP_PATH]:
		if FileAccess.file_exists(path):
			var d := _load_json(path)
			if d != null:
				return d
	return _load_legacy()

func _load_json(path: String) -> SaveData:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return null
	var d := SaveData.new()
	for p in _fields(d):
		if parsed.has(p):
			var v = _coerce(parsed[p], d.get(p))
			if v != null:
				d.set(p, v)
	return d

## Значение из JSON приводится к типу поля по умолчанию; неподходящее — пропускается.
## JSON хранит все числа как float, поэтому целые возвращаются в int.
func _coerce(v: Variant, default: Variant) -> Variant:
	match typeof(default):
		TYPE_INT:
			return int(v) if (v is float or v is int) else null
		TYPE_FLOAT:
			return float(v) if (v is float or v is int) else null
		TYPE_BOOL:
			return v if v is bool else null
		TYPE_DICTIONARY:
			if not (v is Dictionary):
				return null
			var out := {}
			for k in v:
				var x = v[k]
				if x is float and x == floorf(x):
					x = int(x)
				if x is float or x is int or x is bool or x is String:
					out[str(k)] = x
			return out
	return null

## Поля сохранения — переменные скрипта SaveData.
func _fields(d: SaveData) -> PackedStringArray:
	var out := PackedStringArray()
	for prop in d.get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.append(prop["name"])
	return out

## Перенос сохранения из прежних версий (.tres). Ресурс загружается, только если в нём нет
## встроенных скриптов и он ссылается лишь на скрипт SaveData — иначе файл игнорируется.
func _load_legacy() -> SaveData:
	if not FileAccess.file_exists(LEGACY_PATH):
		return null
	var text := FileAccess.get_file_as_string(LEGACY_PATH)
	if text.contains("GDScript") or text.contains("script/source") or text.contains("sub_resource"):
		push_warning("Старое сохранение отклонено: в нём есть встроенные ресурсы")
		return null
	var re := RegEx.create_from_string("path=\"([^\"]*)\"")
	for m in re.search_all(text):
		if m.get_string(1) != LEGACY_SCRIPT:
			push_warning("Старое сохранение отклонено: ссылка на %s" % m.get_string(1))
			return null
	var res = ResourceLoader.load(LEGACY_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	if res is SaveData:
		save_game(res)  # дальше — только JSON
		return res
	return null
