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

		# === BALANCE OVERHAUL INVARIANTS (Requirements 1-7) ===
		if units_data is Dictionary:
			var all_move1 := true
			var all_atk := true
			var all_spec_cd2 := true
			var all_reg_hp_ok := true
			for uid_k in units_data.keys():
				var ud: Dictionary = units_data[uid_k]
				if int(ud.get("move_bw", 0)) != 1:
					all_move1 = false
				if int(ud.get("basic_atk_dmg", 0)) < 1:
					all_atk = false
				if str(ud.get("role", "")) == "SPEC_OP" and int(ud.get("skill_cd", 0)) != 2:
					all_spec_cd2 = false
				if str(ud.get("role", "")) == "REGULAR":
					var exp_hp := 3 if str(uid_k) == "REG-03" else 2
					if int(ud.get("hp", 0)) != exp_hp:
						all_reg_hp_ok = false
			_check(all_move1, "Balance: ALL 26 units have move_bw == 1")
			_check(all_atk, "Balance: ALL 26 units can basic attack (basic_atk_dmg >= 1)")
			_check(all_spec_cd2, "Balance: ALL 20 SpecOps have skill_cd == 2")
			_check(all_reg_hp_ok, "Balance: ALL Regulars have hp == 2 except REG-03 (hp == 3)")
			_check(int(units_data["AST-03"]["hp"]) == 3, "Balance: AST-03 Breacher hp == 3")
			_check(str(units_data["DEF-01"]["move_pattern"]) == "AROUND_8", "Balance: DEF-01 Heavy Riot Shield uses AROUND_8 (9-grid)")
			_check(int(units_data["DEF-05"]["skill_bw"]) == 4, "Balance: DEF-05 Chrono-Anchor costs 4 BW")

		if cards_data is Dictionary:
			_check(
				int(cards_data["CRD-05"]["bw_cost"]) == 5 and int(cards_data["CRD-06"]["bw_cost"]) == 5
				and int(cards_data["CRD-02"]["bw_cost"]) == 6 and int(cards_data["CRD-03"]["bw_cost"]) == 6
				and int(cards_data["CRD-04"]["bw_cost"]) == 6 and int(cards_data["CRD-08"]["bw_cost"]) == 6
				and int(cards_data["CRD-01"]["bw_cost"]) == 7 and int(cards_data["CRD-09"]["bw_cost"]) == 7
				and int(cards_data["CRD-10"]["bw_cost"]) == 8 and int(cards_data["CRD-07"]["bw_cost"]) == 9,
				"Balance: All 10 Tactical Cards follow 5-9 BW curve"
			)

		# Test DEF-03 5x5 Ranged Immunity Umbrella vs AST-04 Melee Bypass (2 dmg + Burn)
		var eng_aps: Variant = eng_s.new()
		eng_aps.load_puzzle({
			"id": "BAL_APS", "seed": 5001, "round": 3, "p1_bw": 25, "p2_bw": 10,
			"p1_hand": ["CRD-09", "CRD-07"], "p2_hand": [],
			"units": [
				{"id": "p1_cmd", "owner": 0, "def_id": "CMD-01", "pos": [6, 3], "hp": 6},
				{"id": "p1_sniper", "owner": 0, "def_id": "AST-02", "pos": [6, 6], "hp": 2},
				{"id": "p1_mortar", "owner": 0, "def_id": "AST-01", "pos": [5, 5], "hp": 3},
				{"id": "p1_blade", "owner": 0, "def_id": "AST-04", "pos": [4, 5], "hp": 3},
				{"id": "p2_cmd", "owner": 1, "def_id": "CMD-01", "pos": [2, 6], "hp": 6},
				{"id": "p2_aps", "owner": 1, "def_id": "DEF-03", "pos": [2, 4], "hp": 4, "aps_vigilant": true}
			]
		})
		eng_aps.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_sniper", "dir": [-1, 0]})
		_check(int(eng_aps.state["units"]["p2_cmd"]["hp"]) == 6, "DEF-03 5x5 umbrella blocks AST-02 AP Sniper")
		eng_aps.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_mortar", "target": [2, 6]})
		_check(int(eng_aps.state["units"]["p2_cmd"]["hp"]) == 6, "DEF-03 5x5 umbrella blocks AST-01 HE Mortar")
		eng_aps.apply_action({"type": "PLAY_CARD", "player": 0, "card_id": "CRD-09", "target": [2, 6]})
		_check(int(eng_aps.state["units"]["p2_cmd"]["hp"]) == 6, "DEF-03 5x5 umbrella blocks CRD-09 Orbital Rod")
		eng_aps.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_blade", "target": [2, 6]})
		_check(
			int(eng_aps.state["units"]["p2_cmd"]["hp"]) == 4 and int(eng_aps.state["units"]["p2_cmd"]["statuses"]["burn"]) == 1,
			"AST-04 Shadow Blink (melee) bypasses DEF-03 umbrella for 2 dmg + Burn"
		)

		# Test AST-01 Spotted-Only Burn + End-of-Victim-Turn Burn Timing + Full Cleanse + REG-02 Basic Attack
		var eng_burn: Variant = eng_s.new()
		eng_burn.load_puzzle({
			"id": "BAL_BURN", "seed": 5002, "round": 3, "p1_bw": 20, "p2_bw": 10,
			"p1_hand": [], "p2_hand": [],
			"units": [
				{"id": "p1_cmd", "owner": 0, "def_id": "CMD-01", "pos": [6, 3], "hp": 6},
				{"id": "p1_m1", "owner": 0, "def_id": "AST-01", "pos": [5, 2], "hp": 3},
				{"id": "p1_m2", "owner": 0, "def_id": "AST-01", "pos": [5, 5], "hp": 3},
				{"id": "p1_med", "owner": 0, "def_id": "REG-02", "pos": [2, 2], "hp": 2},
				{"id": "p2_cmd", "owner": 1, "def_id": "CMD-01", "pos": [1, 2], "hp": 6},
				{"id": "p2_r", "owner": 1, "def_id": "DEF-01", "pos": [1, 5], "hp": 4}
			],
			"intel_p1": {
				"pings": [{"pos": [1, 2], "count": 1, "turns_left": 1}]
			}
		})
		# REG-02 can basic attack!
		var med_atk: Dictionary = eng_burn.apply_action({"type": "BASIC_ATTACK", "player": 0, "unit_id": "p1_med", "target": [1, 2]})
		_check(bool(med_atk["ok"]) and int(eng_burn.state["units"]["p2_cmd"]["hp"]) == 5, "REG-02 Field Medic can perform Basic Attack (1 dmg)")
		# Blind mortar on unspotted [1,5] -> 1 dmg, NO burn
		eng_burn.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_m2", "target": [1, 5]})
		_check(int(eng_burn.state["units"]["p2_r"]["hp"]) == 3 and int(eng_burn.state["units"]["p2_r"]["statuses"]["burn"]) == 0, "AST-01 blind Mortar deals 1 dmg with NO Burn")
		# Spotted mortar on pinged [1,2] -> 1 dmg + Burn
		eng_burn.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_m1", "target": [1, 2]})
		_check(int(eng_burn.state["units"]["p2_cmd"]["hp"]) == 4 and int(eng_burn.state["units"]["p2_cmd"]["statuses"]["burn"]) == 1, "AST-01 spotted Mortar deals 1 dmg + Burn")
		# P1 ends turn -> P2 turn starts: p2_cmd MUST NOT take burn damage yet (1 full turn to cleanse!)
		eng_burn.apply_action({"type": "END_TURN", "player": 0})
		_check(int(eng_burn.state["units"]["p2_cmd"]["hp"]) == 4, "Burn does NOT tick at start of victim turn (gives 1 full turn to cleanse)")
		# P2 ends turn without cleansing -> Burn ticks at END of P2's turn!
		eng_burn.apply_action({"type": "END_TURN", "player": 1})
		_check(int(eng_burn.state["units"]["p2_cmd"]["hp"]) == 3 and int(eng_burn.state["units"]["p2_cmd"]["statuses"]["burn"]) == 0, "Burn ticks for 1 dmg at END of victim turn if uncleaned")

		# Test AST-05 hits/2 BW refund, SUP-01 unlimited mines, SUP-02 reworked CD reset & cleanse, SUP-04 3x3 warp
		var eng_sup: Variant = eng_s.new()
		eng_sup.load_puzzle({
			"id": "BAL_SUP", "seed": 5003, "round": 3, "p1_bw": 12, "p2_bw": 10,
			"p1_hand": [], "p2_hand": [],
			"units": [
				{"id": "p1_cmd", "owner": 0, "def_id": "CMD-01", "pos": [6, 3], "hp": 6},
				{"id": "p1_ast5", "owner": 0, "def_id": "AST-05", "pos": [4, 4], "hp": 1},
				{"id": "p1_sup1", "owner": 0, "def_id": "SUP-01", "pos": [6, 6], "hp": 3},
				{"id": "p1_sup2", "owner": 0, "def_id": "SUP-02", "pos": [5, 3], "hp": 2},
				{"id": "p1_sup4", "owner": 0, "def_id": "SUP-04", "pos": [6, 1], "hp": 2},
				{"id": "p1_diag", "owner": 0, "def_id": "REG-01", "pos": [7, 2], "hp": 2},
				{"id": "p2_cmd", "owner": 1, "def_id": "CMD-01", "pos": [2, 4], "hp": 6},
				{"id": "p2_reg", "owner": 1, "def_id": "REG-01", "pos": [3, 5], "hp": 2}
			]
		})
		# AST-05 hits 2 enemies -> +2 HP and +1 BW refund (5 - 1 = 4 net BW, no support adjacent to [4,4])
		var bw_s0: int = int(eng_sup.state["players"][0]["bw"])
		eng_sup.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_ast5"})
		_check(
			int(eng_sup.state["units"]["p1_ast5"]["hp"]) == 3 and int(eng_sup.state["players"][0]["bw"]) == bw_s0 - 4,
			"AST-05 EM Siphon hitting 2 enemies heals +2 HP and refunds +1 BW (hits/2)"
		)
		# Reworked SUP-02 heals +2, +1 Shield, cleanses ALL debuffs, and resets CD to 0!
		eng_sup.state["units"]["p1_ast5"]["hp"] = 1
		eng_sup.state["units"]["p1_ast5"]["statuses"]["burn"] = 1
		eng_sup.state["units"]["p1_ast5"]["statuses"]["crippled"] = true
		eng_sup.state["units"]["p1_ast5"]["statuses"]["jammed"] = true
		eng_sup.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_sup2", "target": [4, 4]})
		var a5: Dictionary = eng_sup.state["units"]["p1_ast5"]
		_check(
			int(a5["hp"]) == 3 and int(a5["shield"]) == 1 and int(a5["cd"]) == 0
			and int(a5["statuses"]["burn"]) == 0 and not bool(a5["statuses"]["crippled"]) and not bool(a5["statuses"]["jammed"]),
			"Reworked SUP-02 Resupply Drone heals +2, +1 Shield, cleanses ALL debuffs, and resets CD to 0"
		)
		# SUP-01 places 4 mines (unlimited!)
		eng_sup.state["players"][0]["bw"] = 15
		var mine_cells: Array = [[5, 6], [7, 6], [6, 5], [6, 7]]
		for mc in mine_cells:
			eng_sup.state["units"]["p1_sup1"]["acted"] = false
			eng_sup.state["units"]["p1_sup1"]["cd"] = 0
			eng_sup.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_sup1", "target": mc})
		_check((eng_sup.state["mines"] as Array).size() == 4, "SUP-01 Field Engineer has unlimited Claymore Mines (placed 4)")
		# SUP-04 3x3 formation teleport carries diagonal ally!
		eng_sup.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_sup4", "target": [3, 1]})
		_check(
			eng_sup.state["units"]["p1_sup4"]["pos"] == Vector2i(3, 1) and eng_sup.state["units"]["p1_diag"]["pos"] == Vector2i(4, 2),
			"SUP-04 Tactical Extraction teleports diagonal ally in 3x3 formation"
		)

		# Test True Anti-Recon Immunity (blocks Ping & True Sight) + Hidden DEF-02 Jammer Zone
		var eng_clk: Variant = eng_s.new()
		eng_clk.load_puzzle({
			"id": "BAL_CLOAK", "seed": 5004, "round": 3, "p1_bw": 20, "p2_bw": 20,
			"p1_hand": [], "p2_hand": ["CRD-01"],
			"units": [
				{"id": "p1_cmd", "owner": 0, "def_id": "CMD-01", "pos": [6, 3], "hp": 6},
				{"id": "p1_jam", "owner": 0, "def_id": "DEF-02", "pos": [6, 6], "hp": 3},
				{"id": "p2_cmd", "owner": 1, "def_id": "CMD-01", "pos": [1, 3], "hp": 6}
			]
		})
		eng_clk.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_cmd", "skill_id": "cmd_cloak", "target": [6, 3]})
		eng_clk.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_jam"})
		_check(int(eng_clk.state["units"]["p1_cmd"]["statuses"]["cloak_turns"]) == 3, "CMD-01 Optical Cloak grants 3-turn anti-recon Cloak")
		var p2_snap: Dictionary = FogFilter.build_client_snapshot(eng_clk.state, 1)
		_check((p2_snap.get("zones", []) as Array).is_empty(), "DEF-02 hidden anti-recon jammer zone is INVISIBLE in enemy Fog snapshot")
		eng_clk.apply_action({"type": "END_TURN", "player": 0})
		# P2 uses CRD-01 Omniscan + CMD-01 True Sight Scan -> BOTH blocked by anti-recon Cloak!
		eng_clk.apply_action({"type": "PLAY_CARD", "player": 1, "card_id": "CRD-01"})
		eng_clk.apply_action({"type": "USE_SKILL", "player": 1, "unit_id": "p2_cmd", "skill_id": "cmd_scan", "target": [6, 3]})
		var p2_intel: Dictionary = eng_clk.state["players"][1]["intel"]
		_check(
			(p2_intel["pings"] as Array).is_empty() and (p2_intel["identified"] as Array).is_empty(),
			"Anti-recon Cloak & DEF-02 Jammer block BOTH Ping and True Sight (CRD-01 & cmd_scan)"
		)

	return {"passed": _passed, "failed": _failed}
