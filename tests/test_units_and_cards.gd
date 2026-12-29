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
		_check(count == 26, "units.json contains 26 units (got %d)" % count)
	elif units_data is Array:
		_check(units_data.size() == 26, "units.json array contains 26 units (got %d)" % units_data.size())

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
		_check(count == 4, "presets.json contains 4 presets (got %d)" % count)
	elif presets_data is Array:
		_check(presets_data.size() == 4, "presets.json array contains 4 presets (got %d)" % presets_data.size())

	# Check locale files exist and parse cleanly
	var zh_data: Variant = _load_json("res://data/locale_zh_tw.json")
	var en_data: Variant = _load_json("res://data/locale_en.json")
	_check(zh_data is Dictionary and zh_data.size() > 0, "locale_zh_tw.json is non-empty Dictionary")
	_check(en_data is Dictionary and en_data.size() > 0, "locale_en.json is non-empty Dictionary")

	# Verify MatchEngine functional mechanics: SUP-03 active free-move (incl. self, NOT passive!) + new units/cards
	var engine_path := "res://scripts/core/match_engine.gd"
	_check(ResourceLoader.exists(engine_path), "scripts/core/match_engine.gd exists")
	if ResourceLoader.exists(engine_path):
		var eng_s: Script = load(engine_path)
		var eng: Variant = eng_s.new()
		eng.load_puzzle({
			"id": "UNIT_TEST", "seed": 4242, "round": 3, "p1_bw": 18, "p2_bw": 8,
			"p1_hand": ["CRD-01", "CRD-05"], "p2_hand": [],
			"units": [
				{"id": "p1_cmd", "owner": 0, "def_id": "CMD-01", "pos": [6, 3], "hp": 6},
				{"id": "p1_sup3", "owner": 0, "def_id": "SUP-03", "pos": [6, 4], "hp": 3},
				{"id": "p1_ast5", "owner": 0, "def_id": "AST-05", "pos": [4, 4], "hp": 2},
				{"id": "p1_def5", "owner": 0, "def_id": "DEF-05", "pos": [5, 3], "hp": 3},
				{"id": "p1_sup5", "owner": 0, "def_id": "SUP-05", "pos": [5, 4], "hp": 2},
				{"id": "p1_rcn5", "owner": 0, "def_id": "RCN-05", "pos": [7, 4], "hp": 3},
				{"id": "p2_cmd", "owner": 1, "def_id": "CMD-01", "pos": [2, 4], "hp": 6}
			]
		})
		# Before SUP-03 casts skill, moving p1_cmd MUST cost 1 BW (NOT passive!)
		var bw_before: int = int(eng.state["players"][0]["bw"])
		var m_pre: Dictionary = eng.apply_action({"type": "MOVE", "player": 0, "unit_id": "p1_cmd", "target": [5, 2]})
		_check(bool(m_pre["ok"]) and int(eng.state["players"][0]["bw"]) == bw_before - 1, "SUP-03 is NOT passive: move before skill still costs 1 BW")
		# Now SUP-03 casts active skill rappel_relay (3 BW; adjacent to SUP-05 so 2 BW with support aura)
		var r_cast: Dictionary = eng.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_sup3"})
		_check(bool(r_cast["ok"]), "SUP-03 active skill rappel_relay succeeds")
		var bw_after_cast: int = int(eng.state["players"][0]["bw"])
		# SUP-03 HERSELF moves for 0 BW!
		var m_self: Dictionary = eng.apply_action({"type": "MOVE", "player": 0, "unit_id": "p1_sup3", "target": [6, 5]})
		_check(bool(m_self["ok"]) and int(eng.state["players"][0]["bw"]) == bw_after_cast, "SUP-03 herself moves for 0 BW after activating skill")
		# Nearby ally p1_cmd (within 5x5 of SUP-03's cast pos [6,4]) gets extra move for 0 BW!
		var m_ally: Dictionary = eng.apply_action({"type": "MOVE", "player": 0, "unit_id": "p1_cmd", "target": [4, 2]})
		_check(bool(m_ally["ok"]) and int(eng.state["players"][0]["bw"]) == bw_after_cast, "Ally within SUP-03 5x5 grid moves for 0 BW")
		# AST-05 EM Siphon Nova damages p2_cmd within 5x5 and heals AST-05 +1 HP
		var ast_res: Dictionary = eng.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_ast5"})
		_check(bool(ast_res["ok"]) and int(eng.state["units"]["p2_cmd"]["hp"]) == 5 and int(eng.state["units"]["p1_ast5"]["hp"]) == 3, "AST-05 EM Siphon hits enemy in 5x5 and heals +1 HP")
		# DEF-05 Chrono-Anchor Shield protects p1_cmd
		var def_res: Dictionary = eng.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_def5", "target": [4, 2]})
		_check(bool(def_res["ok"]) and int(eng.state["units"]["p1_cmd"]["chrono_shield_turns"]) == 2, "DEF-05 Chrono-Anchor grants 2-turn anchor shield")
		# RCN-05 Remote Jam Lock jams p2_cmd at 5 tiles away!
		var rcn_res: Dictionary = eng.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_rcn5", "target": [2, 4]})
		_check(bool(rcn_res["ok"]) and bool(eng.state["units"]["p2_cmd"]["statuses"]["jammed"]), "RCN-05 Remote Jam Lock jams enemy at range 5")
		# Global card CRD-01 Orbital Omniscan reveals all enemies globally
		eng.state["players"][0]["bw"] = 10
		var c_res: Dictionary = eng.apply_action({"type": "PLAY_CARD", "player": 0, "card_id": "CRD-01"})
		_check(bool(c_res["ok"]) and not (eng.state["players"][0]["intel"]["identified"] as Array).is_empty(), "CRD-01 Orbital Omniscan identifies enemies globally")

		# Verify all 5 puzzles solve cleanly to P1 victory!
		var puzzles_arr: Variant = _load_json("res://data/puzzles.json")
		if puzzles_arr is Array:
			for puz_v in puzzles_arr:
				if puz_v is Dictionary:
					var peng: Variant = eng_s.new()
					peng.load_puzzle(puz_v)
					var all_ok := true
					for step in puz_v.get("solution", []):
						var sres: Dictionary = peng.apply_action(step)
						if not bool(sres["ok"]):
							all_ok = false
							print("    [PUZZLE ERR] %s step failed: %s (%s)" % [str(puz_v.get("id", "")), str(step), str(sres.get("reason", ""))])
							break
					_check(all_ok and int(peng.state["winner"]) == 0, "Puzzle %s solution achieves P1 victory" % str(puz_v.get("id", "")))

	return {"passed": _passed, "failed": _failed}
