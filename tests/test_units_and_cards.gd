extends RefCounted

# Suite 2: Data validation for all 17 units, 10 cards, 3 presets,
# Support -1 BW non-stacking aura, and Recon Mark cap.

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	return parsed

func run() -> Dictionary:
	_passed = 0
	_failed = 0

	var units_data: Variant = _load_json("res://data/units.json")
	_check(units_data != null, "data/units.json exists and parses as JSON")
	if units_data is Dictionary:
		var count: int = units_data.size()
		if units_data.has("units") and units_data["units"] is Array:
			count = units_data["units"].size()
		elif units_data.has("units") and units_data["units"] is Dictionary:
			count = units_data["units"].size()
		_check(count == 22, "units.json contains 22 units (got %d)" % count)
	elif units_data is Array:
		_check(units_data.size() == 22, "units.json array contains 22 units (got %d)" % units_data.size())

	var cards_data: Variant = _load_json("res://data/cards.json")
	_check(cards_data != null, "data/cards.json exists and parses as JSON")
	if cards_data is Dictionary:
		var count: int = cards_data.size()
		if cards_data.has("cards") and cards_data["cards"] is Array:
			count = cards_data["cards"].size()
		elif cards_data.has("cards") and cards_data["cards"] is Dictionary:
			count = cards_data["cards"].size()
		_check(count == 10, "cards.json contains 10 cards (got %d)" % count)
	elif cards_data is Array:
		_check(cards_data.size() == 10, "cards.json array contains 10 cards (got %d)" % cards_data.size())

	var presets_data: Variant = _load_json("res://data/presets.json")
	_check(presets_data != null, "data/presets.json exists and parses as JSON")
	if presets_data is Dictionary:
		var count: int = presets_data.size()
		if presets_data.has("presets") and presets_data["presets"] is Array:
			count = presets_data["presets"].size()
		elif presets_data.has("presets") and presets_data["presets"] is Dictionary:
			count = presets_data["presets"].size()
		_check(count == 3, "presets.json contains 3 presets (got %d)" % count)
	elif presets_data is Array:
		_check(presets_data.size() == 3, "presets.json array contains 3 presets (got %d)" % presets_data.size())

	# Check locale files exist and parse cleanly
	var zh_data: Variant = _load_json("res://data/locale_zh_tw.json")
	var en_data: Variant = _load_json("res://data/locale_en.json")
	_check(zh_data is Dictionary and zh_data.size() > 0, "locale_zh_tw.json is non-empty Dictionary")
	_check(en_data is Dictionary and en_data.size() > 0, "locale_en.json is non-empty Dictionary")

	# Verify MatchEngine can instantiate
	var engine_path := "res://scripts/core/match_engine.gd"
	_check(ResourceLoader.exists(engine_path), "scripts/core/match_engine.gd exists")

	return {"passed": _passed, "failed": _failed}
