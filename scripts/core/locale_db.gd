extends Node

const DEFAULT_LOCALE := "zh_tw"
const FALLBACK_LOCALE := "en"

var current_locale: String = DEFAULT_LOCALE
var _primary_table: Dictionary = {}
var _fallback_table: Dictionary = {}
var _loaded: bool = false

func _ready() -> void:
	_ensure_loaded()

func _ensure_loaded() -> void:
	if _loaded:
		return
	_fallback_table = _read_json_dict("res://data/locale_en.json")
	load_locale(DEFAULT_LOCALE)
	_loaded = true

func load_locale(code: String) -> bool:
	var norm := code.to_lower().replace("-", "_")
	var path := "res://data/locale_%s.json" % norm
	if not FileAccess.file_exists(path):
		push_warning("LocaleDB: missing locale file %s" % path)
		return false
	var data := _read_json_dict(path)
	if data.is_empty():
		return false
	_primary_table = data
	current_locale = norm
	_loaded = true
	return true

func t(key: String, fallback: String = "") -> String:
	_ensure_loaded()
	if _primary_table.has(key):
		return str(_primary_table[key])
	if _fallback_table.has(key):
		return str(_fallback_table[key])
	if fallback != "":
		return fallback
	return key

func has_key(key: String) -> bool:
	_ensure_loaded()
	return _primary_table.has(key) or _fallback_table.has(key)

func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed
	return {}
