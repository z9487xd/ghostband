class_name MatchEngine
extends RefCounted

var state: Dictionary = {}
var unit_defs: Dictionary = {}
var card_defs: Dictionary = {}
var presets_list: Array = []
var puzzles_list: Array = []

func _init() -> void:
	_load_data()

func _load_data() -> void:
	unit_defs = _read_json_dict("res://data/units.json")
	card_defs = _read_json_dict("res://data/cards.json")
	presets_list = _read_json_array("res://data/presets.json")
	puzzles_list = _read_json_array("res://data/puzzles.json")

static func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}

static func _read_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Array else []

func get_phase() -> int:
	return int(state.get("phase", Contracts.Phase.DRAFT))

func get_active_player() -> int:
	return int(state.get("active_player", 0))

func get_round() -> int:
	return int(state.get("round", 1))

func get_match_id() -> String:
	return str(state.get("match_id", ""))

func new_match(seed_val: int = 2026, timer_enabled: bool = false, match_id: String = "") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var mid := match_id if match_id != "" else "M_%d_%d" % [seed_val, rng.randi_range(1000, 9999)]
	state = {
		"match_id": mid,
		"seed": seed_val,
		"rng": rng,
		"phase": Contracts.Phase.DRAFT,
		"round": 1,
		"active_player": 0,
		"turn_counter": 0,
		"timer_enabled": timer_enabled,
		"turn_time_left": Contracts.TURN_TIME_LIMIT_SEC,
		"units": {},
		"mines": [],
		"decoys": [],
		"zones": [],
		"rifts": [],
		"temp_walls": [],
		"pending_airstrikes": [],
		"players": [
			_create_player_state(8, rng),
			_create_player_state(10, rng)
		],
		"pending_airstrike_alert": [false, false],
		"winner": -1,
		"win_reason": "",
		"next_uid": 1,
		"last_mine_seq": 0,
		"unit_defs": unit_defs,
		"card_defs": card_defs
	}

func _create_player_state(initial_bw: int, rng: RandomNumberGenerator) -> Dictionary:
	var deck := _build_shuffled_deck(rng)
	var hand: Array[String] = []
	var relays := {}
	for rpos in Contracts.RELAY_CELLS:
		relays["%d,%d" % [rpos.x, rpos.y]] = 0
	return {
		"bw": initial_bw,
		"bw_spent_accum": 0,
		"deck": deck,
		"hand": hand,
		"discard": [],
		"card_played_this_turn": false,
		"global_silence": 0,
		"suppress_next_supply_relay_bw": false,
		"overclock_pending": false,
		"relay_streaks": relays,
		"pending_relay_bw": 0,
		"kills": 0,
		"draft_submitted": false,
		"deploy_submitted": false,
		"roster": [],
		"intel": IntelManager.create_empty_intel()
	}

func _build_shuffled_deck(rng: RandomNumberGenerator) -> Array[String]:
	var deck: Array[String] = []
	var keys := card_defs.keys()
	keys.sort()
	for cid in keys:
		var copies := int(card_defs[cid].get("deck_copies", 2))
		for _i in range(copies):
			deck.append(str(cid))
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	return deck

func draw_cards(player: int, count: int, events: Array) -> void:
	var p: Dictionary = state["players"][player]
	var rng: RandomNumberGenerator = state["rng"]
	for _i in range(count):
		if p["deck"].is_empty():
			if p["discard"].is_empty():
				break
			var reshuffled: Array = p["discard"].duplicate()
			p["discard"].clear()
			for i in range(reshuffled.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp: Variant = reshuffled[i]
				reshuffled[i] = reshuffled[j]
				reshuffled[j] = tmp
			for c in reshuffled:
				p["deck"].append(str(c))
		if p["deck"].is_empty():
			break
		var card_id := str(p["deck"].pop_back())
		if p["hand"].size() >= Contracts.MAX_HAND:
			p["discard"].append(card_id)
		else:
			p["hand"].append(card_id)
			events.append({
				"type": "CARD_DRAWN",
				"observer": player,
				"card_id": card_id
			})

func load_puzzle(puzzle_data: Dictionary) -> void:
	var seed_val := int(puzzle_data.get("seed", 1001))
	new_match(seed_val, false, str(puzzle_data.get("id", "PUZ")))
	state["phase"] = Contracts.Phase.ACTION
	state["round"] = int(puzzle_data.get("round", 1))
	state["active_player"] = 0
	state["players"][0]["bw"] = int(puzzle_data.get("p1_bw", 6))
	state["players"][1]["bw"] = int(puzzle_data.get("p2_bw", 4))
	state["players"][0]["hand"] = []
	for c in puzzle_data.get("p1_hand", []):
		state["players"][0]["hand"].append(str(c))
	state["players"][1]["hand"] = []
	for c in puzzle_data.get("p2_hand", []):
		state["players"][1]["hand"].append(str(c))
	state["players"][0]["draft_submitted"] = true
	state["players"][1]["draft_submitted"] = true
	state["players"][0]["deploy_submitted"] = true
	state["players"][1]["deploy_submitted"] = true
	state["units"] = {}
	for udata in puzzle_data.get("units", []):
		var def_id := str(udata.get("def_id", "REG-03"))
		var owner := int(udata.get("owner", 0))
		var pos := Contracts.arr_to_vec(udata.get("pos", [0, 0]))
		var uid := str(udata.get("id", _alloc_uid(owner, def_id)))
		var u := _create_unit(uid, owner, def_id, pos)
		if udata.has("hp"):
			u["hp"] = int(udata["hp"])
		if udata.has("shield"):
			u["shield"] = int(udata["shield"])
		if udata.has("aps_vigilant"):
			u["aps_vigilant"] = bool(udata["aps_vigilant"])
			u["aps_turns"] = 1
		if udata.has("reflect_charges"):
			u["reflect_charges"] = int(udata["reflect_charges"])
			u["reflect_turns"] = 1
		_place_unit_with_attach(u)
	for mdata in puzzle_data.get("mines", []):
		state["last_mine_seq"] = int(state["last_mine_seq"]) + 1
		state["mines"].append({
			"id": "M_%d" % int(state["last_mine_seq"]),
			"owner": int(mdata.get("owner", 0)),
			"pos": Contracts.arr_to_vec(mdata.get("pos", [0, 0])),
			"creator_id": str(mdata.get("creator_id", "")),
			"created_seq": int(state["last_mine_seq"])
		})
	var p1_intel: Dictionary = puzzle_data.get("intel_p1", {})
	if p1_intel.has("pings"):
		state["players"][0]["intel"]["pings"] = p1_intel["pings"].duplicate(true)
	if p1_intel.has("identified"):
		state["players"][0]["intel"]["identified"] = p1_intel["identified"].duplicate(true)
	if p1_intel.has("noise_boxes"):
		state["players"][0]["intel"]["noise_boxes"] = p1_intel["noise_boxes"].duplicate(true)
	if p1_intel.has("df_sectors"):
		state["players"][0]["intel"]["df_sectors"] = p1_intel["df_sectors"].duplicate(true)

func get_puzzle_by_id(puzzle_id: String) -> Dictionary:
	for p in puzzles_list:
		if str(p.get("id", "")) == puzzle_id:
			return p
	return {}

func get_preset_by_id(preset_id: String) -> Dictionary:
	for p in presets_list:
		if str(p.get("id", "")) == preset_id:
			return p
	return {}

func _alloc_uid(owner: int, def_id: String) -> String:
	var n := int(state.get("next_uid", 1))
	state["next_uid"] = n + 1
	return "P%d_%s_%d" % [owner + 1, def_id, n]

func _create_unit(uid: String, owner: int, def_id: String, pos: Vector2i) -> Dictionary:
	var udef: Dictionary = unit_defs.get(def_id, {})
	var hp := int(udef.get("hp", 2))
	return {
		"id": uid,
		"owner": owner,
		"def_id": def_id,
		"pos": pos,
		"prev_pos": pos,
		"history": [{ "round": int(state.get("round", 1)), "pos": pos, "hp": hp }],
		"hp": hp,
		"max_hp": hp,
		"shield": 0,
		"shield_turns": 0,
		"cd": 0,
		"moved": false,
		"acted": false,
		"extra_moves": 0,
		"extra_move_max_dist": 0,
		"free_move_turns": 0,
		"chrono_shield_turns": 0,
		"attached_to": "",
		"attached_unit": "",
		"statuses": {
			"burn": 0,
			"crippled": false,
			"stunned": false,
			"jammed": false,
			"cloak_turns": 0,
			"marked_by": {},
			"marked_round": {}
		},
		"cmd_scan_used": false,
		"cmd_cloak_used": false,
		"aps_vigilant": false,
		"aps_turns": 0,
		"reflect_charges": 0,
		"reflect_turns": 0,
		"track_token_by_obs": {}
	}

func _is_blocked_wall(pos: Vector2i) -> bool:
	if BoardGeo.is_wall(pos):
		return true
	for tw in state.get("temp_walls", []):
		if (tw.get("cells", []) as Array).has(pos):
			return true
	return false

func _spend_bw(player: int, amount: int, events: Array) -> void:
	if amount <= 0:
		return
	var p: Dictionary = state["players"][player]
	p["bw"] = maxi(0, int(p["bw"]) - amount)
	p["bw_spent_accum"] = int(p.get("bw_spent_accum", 0)) + amount
	while int(p["bw_spent_accum"]) >= 6:
		p["bw_spent_accum"] = int(p["bw_spent_accum"]) - 6
		draw_cards(player, 1, events)

func _place_unit_with_attach(u: Dictionary) -> void:
	var pos: Vector2i = u["pos"]
	var owner := int(u["owner"])
	var existing := IntelManager.get_units_at(state, pos, owner)
	state["units"][str(u["id"])] = u
	if existing.size() == 1:
		var first: Dictionary = existing[0]
		var u_can_attach := bool(unit_defs.get(str(u["def_id"]), {}).get("has_attach", false))
		var first_can_attach := bool(unit_defs.get(str(first["def_id"]), {}).get("has_attach", false))
		if u_can_attach:
			u["attached_to"] = str(first["id"])
			first["attached_unit"] = str(u["id"])
		elif first_can_attach:
			first["attached_to"] = str(u["id"])
			u["attached_unit"] = str(first["id"])

func validate_roster(roster: Array) -> Dictionary:
	if roster.size() != 8:
		return { "ok": false, "reason": "roster_size" }
	var cmd_count := 0
	var reg_counts := {}
	var reg_total := 0
	var spec_set := {}
	var div_counts := {}
	var spec_total := 0
	for item in roster:
		var def_id := str(item)
		if not unit_defs.has(def_id):
			return { "ok": false, "reason": "unknown_unit" }
		var udef: Dictionary = unit_defs[def_id]
		var role := str(udef.get("role", ""))
		if role == "COMMANDER":
			cmd_count += 1
		elif role == "REGULAR":
			reg_total += 1
			reg_counts[def_id] = int(reg_counts.get(def_id, 0)) + 1
			if int(reg_counts[def_id]) > 2:
				return { "ok": false, "reason": "regular_dup_limit" }
		elif role == "SPEC_OP":
			spec_total += 1
			if spec_set.has(def_id):
				return { "ok": false, "reason": "spec_dup" }
			spec_set[def_id] = true
			var div := str(udef.get("division", ""))
			div_counts[div] = int(div_counts.get(div, 0)) + 1
			if int(div_counts[div]) > 2:
				return { "ok": false, "reason": "division_limit" }
		else:
			return { "ok": false, "reason": "bad_role" }
	if cmd_count != 1 or reg_total != 4 or spec_total != 3:
		return { "ok": false, "reason": "composition_invalid" }
	return { "ok": true, "reason": "" }

func validate_deploy(player: int, placements: Array) -> Dictionary:
	var roster: Array = state["players"][player].get("roster", [])
	if placements.size() != roster.size():
		return { "ok": false, "reason": "deploy_count" }
	var expected := {}
	for r in roster:
		var k := str(r)
		expected[k] = int(expected.get(k, 0)) + 1
	var placed_by_cell := {}
	for entry in placements:
		var def_id := str(entry.get("def_id", ""))
		if int(expected.get(def_id, 0)) <= 0:
			return { "ok": false, "reason": "unit_not_in_roster" }
		expected[def_id] = int(expected[def_id]) - 1
		var pos := Contracts.arr_to_vec(entry.get("pos", [-1, -1]))
		if not BoardGeo.is_in_deploy_zone(pos, player):
			return { "ok": false, "reason": "out_of_deploy_zone" }
		var key := "%d,%d" % [pos.x, pos.y]
		if not placed_by_cell.has(key):
			placed_by_cell[key] = []
		placed_by_cell[key].append(def_id)
		if placed_by_cell[key].size() > 2:
			return { "ok": false, "reason": "cell_overcrowded" }
		if placed_by_cell[key].size() == 2:
			var d0 := str(placed_by_cell[key][0])
			var d1 := str(placed_by_cell[key][1])
			var a0 := bool(unit_defs.get(d0, {}).get("has_attach", false))
			var a1 := bool(unit_defs.get(d1, {}).get("has_attach", false))
			if not a0 and not a1:
				return { "ok": false, "reason": "invalid_stack" }
	return { "ok": true, "reason": "" }

# Compute Support division -1 BW non-stacking discount (min 1 BW).
func get_effective_skill_bw(unit: Dictionary, base_bw: int) -> int:
	if base_bw <= 1:
		return base_bw
	var owner := int(unit.get("owner", 0))
	if int(state["players"][owner].get("global_silence", 0)) > 0:
		return base_bw
	var pos: Vector2i = unit["pos"]
	var uid := str(unit["id"])
	var units: Dictionary = state["units"]
	for oid in units.keys():
		if oid == uid:
			continue
		var other: Dictionary = units[oid]
		if int(other.get("hp", 0)) <= 0 or int(other.get("owner", -1)) != owner:
			continue
		var odef: Dictionary = unit_defs.get(str(other["def_id"]), {})
		if str(odef.get("division", "")) != "SUPPORT":
			continue
		if IntelManager.is_passive_disabled(state, other):
			continue
		if BoardGeo.d1(pos, other["pos"]) == 1:
			return maxi(1, base_bw - 1)
	return base_bw

# Anti-probe action validation: NEVER queries hidden enemy occupancy.
func validate_action(cmd: Dictionary) -> Dictionary:
	if state.is_empty():
		return { "ok": false, "reason": "no_match" }
	var phase := int(state["phase"])
	if phase == Contracts.Phase.GAME_OVER:
		return { "ok": false, "reason": "game_over" }
	var atype := str(cmd.get("type", ""))
	var player := int(cmd.get("player", -1))
	if player != 0 and player != 1:
		return { "ok": false, "reason": "bad_player" }

	if atype == "SUBMIT_DRAFT":
		if phase != Contracts.Phase.DRAFT:
			return { "ok": false, "reason": "wrong_phase" }
		return validate_roster(cmd.get("roster", []))
	if atype == "SUBMIT_DEPLOY":
		if phase != Contracts.Phase.DEPLOY:
			return { "ok": false, "reason": "wrong_phase" }
		return validate_deploy(player, cmd.get("placements", []))

	if phase != Contracts.Phase.ACTION:
		return { "ok": false, "reason": "wrong_phase" }
	if player != int(state["active_player"]):
		return { "ok": false, "reason": "not_active_player" }

	if atype == "END_TURN":
		return { "ok": true, "reason": "" }

	var p: Dictionary = state["players"][player]
	var bw := int(p["bw"])

	if atype == "PLAY_CARD":
		if bool(p.get("card_played_this_turn", false)):
			return { "ok": false, "reason": "card_already_played" }
		var cid := str(cmd.get("card_id", ""))
		if not p["hand"].has(cid) or not card_defs.has(cid):
			return { "ok": false, "reason": "card_not_in_hand" }
		var cdef: Dictionary = card_defs[cid]
		if bw < int(cdef.get("bw_cost", 0)):
			return { "ok": false, "reason": "insufficient_bw" }
		return _validate_card_targets(player, cid, cmd)

	var uid := str(cmd.get("unit_id", ""))
	if not state["units"].has(uid):
		return { "ok": false, "reason": "unit_not_found" }
	var unit: Dictionary = state["units"][uid]
	if int(unit["owner"]) != player or int(unit["hp"]) <= 0:
		return { "ok": false, "reason": "not_own_unit" }
	if bool(unit["statuses"].get("stunned", false)):
		return { "ok": false, "reason": "unit_stunned" }

	var udef: Dictionary = unit_defs.get(str(unit["def_id"]), {})

	if atype == "MOVE":
		var has_regular_slot := not bool(unit["moved"])
		var has_extra_slot := int(unit.get("extra_moves", 0)) > 0
		if not has_regular_slot and not has_extra_slot:
			return { "ok": false, "reason": "no_move_slot" }
		var move_cost := 0 if int(unit.get("free_move_turns", 0)) > 0 else int(udef.get("move_bw", 1))
		if move_cost > 0 and bool(unit["statuses"].get("crippled", false)):
			move_cost += 1
		if bw < move_cost:
			return { "ok": false, "reason": "insufficient_bw" }
		var target := Contracts.arr_to_vec(cmd.get("target", [-1, -1]))
		if not BoardGeo.in_bounds(target) or _is_blocked_wall(target):
			return { "ok": false, "reason": "blocked_cell" }
		var max_dist := -1
		if not has_regular_slot and has_extra_slot:
			var emd := int(unit.get("extra_move_max_dist", 0))
			if emd > 0:
				max_dist = emd
		var cands := BoardGeo.get_move_candidates(unit["pos"], str(udef.get("move_pattern", "CROSS_4")), max_dist)
		if not cands.has(target):
			return { "ok": false, "reason": "illegal_move_geom" }
		var steps := BoardGeo.get_ray_steps(unit["pos"], target)
		for st_pos in steps:
			if _is_blocked_wall(st_pos):
				return { "ok": false, "reason": "wall_in_path" }
		# Friendly destination check (NEVER checks hidden enemy occupancy)
		var allies_at_dest := IntelManager.get_units_at(state, target, player)
		if not allies_at_dest.is_empty():
			if allies_at_dest.size() >= 2:
				return { "ok": false, "reason": "dest_full_allies" }
			if not bool(udef.get("has_attach", false)):
				return { "ok": false, "reason": "cannot_attach" }
			if bool(unit["statuses"].get("jammed", false)):
				return { "ok": false, "reason": "jammed_no_new_attach" }
		return { "ok": true, "reason": "" }

	if atype == "BASIC_ATTACK":
		if bool(unit["acted"]):
			return { "ok": false, "reason": "no_action_slot" }
		if int(udef.get("basic_atk_dmg", 1)) <= 0:
			return { "ok": false, "reason": "no_basic_attack" }
		if bw < int(udef.get("basic_atk_bw", 1)):
			return { "ok": false, "reason": "insufficient_bw" }
		var target := Contracts.arr_to_vec(cmd.get("target", [-1, -1]))
		if not BoardGeo.in_bounds(target) or _is_blocked_wall(target):
			return { "ok": false, "reason": "bad_target" }
		if BoardGeo.d_inf(unit["pos"], target) != 1:
			return { "ok": false, "reason": "out_of_range" }
		# Anti-probe: reject ONLY friendly-occupied tiles, NEVER hidden enemy tiles
		if not IntelManager.get_units_at(state, target, player).is_empty():
			return { "ok": false, "reason": "friendly_on_target" }
		return { "ok": true, "reason": "" }

	if atype == "USE_SKILL":
		if bool(unit["acted"]):
			return { "ok": false, "reason": "no_action_slot" }
		if bool(unit["statuses"].get("jammed", false)):
			return { "ok": false, "reason": "unit_jammed" }
		var skill_id := str(cmd.get("skill_id", udef.get("skill_id", "")))
		if skill_id == "":
			return { "ok": false, "reason": "no_skill" }
		if str(unit["def_id"]) == "CMD-01":
			if skill_id == "cmd_scan":
				if bool(unit.get("cmd_scan_used", false)):
					return { "ok": false, "reason": "cmd_used" }
				if bw < get_effective_skill_bw(unit, 5):
					return { "ok": false, "reason": "insufficient_bw" }
				return { "ok": true, "reason": "" }
			elif skill_id == "cmd_cloak":
				if bool(unit.get("cmd_cloak_used", false)):
					return { "ok": false, "reason": "cmd_used" }
				if bw < get_effective_skill_bw(unit, 4):
					return { "ok": false, "reason": "insufficient_bw" }
				var target := Contracts.arr_to_vec(cmd.get("target", unit["pos"]))
				if IntelManager.get_units_at(state, target, player).is_empty():
					return { "ok": false, "reason": "no_ally_at_target" }
				return { "ok": true, "reason": "" }
			return { "ok": false, "reason": "bad_cmd_skill" }
		if int(unit.get("cd", 0)) > 0:
			return { "ok": false, "reason": "skill_on_cd" }
		var cost := get_effective_skill_bw(unit, int(udef.get("skill_bw", 0)))
		if bw < cost:
			return { "ok": false, "reason": "insufficient_bw" }
		return _validate_unit_skill_target(player, unit, skill_id, udef, cmd)

	return { "ok": false, "reason": "unknown_action" }

func _validate_card_targets(player: int, cid: String, cmd: Dictionary) -> Dictionary:
	var target := Contracts.arr_to_vec(cmd.get("target", [3, 3]))
	match cid:
		"CRD-01", "CRD-02", "CRD-03", "CRD-04", "CRD-10": # GLOBAL strategic operations
			pass
		"CRD-05": # Dual Rift: 2 non-wall cells anywhere on the map
			var t2 := Contracts.arr_to_vec(cmd.get("target2", [5, 5]))
			if not BoardGeo.in_bounds(target) or _is_blocked_wall(target):
				return { "ok": false, "reason": "bad_target" }
			if not BoardGeo.in_bounds(t2) or _is_blocked_wall(t2) or t2 == target:
				return { "ok": false, "reason": "bad_dest" }
		"CRD-06": # 5-cell Laser Containment Wall anywhere
			if not BoardGeo.in_bounds(target):
				return { "ok": false, "reason": "bad_target" }
		"CRD-07": # 4x4 Cataclysm anywhere
			if not BoardGeo.in_bounds(target):
				return { "ok": false, "reason": "bad_target" }
		"CRD-08": # Quadrant Swap: any 2 cells in different quadrants (or default q1=0, q2=3)
			if cmd.has("target") and cmd.has("target2"):
				var q1 := BoardGeo.get_quadrant_idx(target)
				var q2 := BoardGeo.get_quadrant_idx(Contracts.arr_to_vec(cmd["target2"]))
				if q1 == q2:
					return { "ok": false, "reason": "bad_dest" }
		"CRD-09": # Orbital Precision Kinetic Rod: any cell globally
			if not BoardGeo.in_bounds(target) or BoardGeo.is_wall(target):
				return { "ok": false, "reason": "bad_target" }
	return { "ok": true, "reason": "" }

func _validate_unit_skill_target(player: int, unit: Dictionary, skill_id: String, udef: Dictionary, cmd: Dictionary) -> Dictionary:
	var pos: Vector2i = unit["pos"]
	var target := Contracts.arr_to_vec(cmd.get("target", pos))
	match skill_id:
		"medic_heal":
			if not BoardGeo.in_bounds(target) or BoardGeo.d1(pos, target) > 1:
				return { "ok": false, "reason": "out_of_range" }
			if IntelManager.get_units_at(state, target, player).is_empty():
				return { "ok": false, "reason": "no_ally" }
		"he_mortar":
			if not BoardGeo.in_bounds(target):
				return { "ok": false, "reason": "bad_target" }
			var dist := BoardGeo.d_inf(pos, target)
			if dist < 2 or dist > 5:
				return { "ok": false, "reason": "out_of_range" }
		"ap_sniper":
			var dvec := Contracts.arr_to_vec(cmd.get("dir", [0, 0]))
			if not BoardGeo.ORTH_DIRS.has(dvec):
				return { "ok": false, "reason": "bad_dir" }
		"flashbang_breach":
			if not BoardGeo.in_bounds(target) or BoardGeo.d_inf(pos, target) > 2:
				return { "ok": false, "reason": "out_of_range" }
		"claymore_mine":
			if not BoardGeo.in_bounds(target) or _is_blocked_wall(target) or BoardGeo.d1(pos, target) != 1:
				return { "ok": false, "reason": "out_of_range" }
			if not IntelManager.get_units_at(state, target, player).is_empty():
				return { "ok": false, "reason": "friendly_on_target" }
			for m in state["mines"]:
				if int(m["owner"]) == player and m["pos"] == target:
					return { "ok": false, "reason": "mine_exists" }
		"drone_repair":
			if not BoardGeo.in_bounds(target) or BoardGeo.d_inf(pos, target) > 2:
				return { "ok": false, "reason": "out_of_range" }
			if IntelManager.get_units_at(state, target, player).is_empty():
				return { "ok": false, "reason": "no_ally" }
		"rappel_relay": # SUP-03 Active Mobility Grid (SELF cast, grants 5x5 allies including self 0 BW free move!)
			pass
		"sar_strip_scan":
			var axis := str(cmd.get("axis", "row"))
			if axis != "row" and axis != "col":
				return { "ok": false, "reason": "bad_axis" }
		"em_tag":
			if not BoardGeo.in_bounds(target) or _is_blocked_wall(target) or BoardGeo.d_inf(pos, target) > 3:
				return { "ok": false, "reason": "out_of_range" }
		"shadow_blink":
			if not BoardGeo.in_bounds(target) or _is_blocked_wall(target):
				return { "ok": false, "reason": "bad_target" }
			var bd := BoardGeo.d_inf(pos, target)
			if bd < 1 or bd > 3:
				return { "ok": false, "reason": "out_of_range" }
			if not IntelManager.get_units_at(state, target, player).is_empty():
				return { "ok": false, "reason": "friendly_on_target" }
		"tac_extraction":
			if not BoardGeo.in_bounds(target) or _is_blocked_wall(target):
				return { "ok": false, "reason": "bad_target" }
			if not IntelManager.get_units_at(state, target, player).is_empty():
				return { "ok": false, "reason": "friendly_on_target" }
		"high_alt_sweep":
			if not BoardGeo.in_bounds(target) or BoardGeo.d_inf(pos, target) > 4:
				return { "ok": false, "reason": "out_of_range" }
		"chrono_anchor":
			if not BoardGeo.in_bounds(target) or BoardGeo.d_inf(pos, target) > 3:
				return { "ok": false, "reason": "out_of_range" }
			if IntelManager.get_units_at(state, target, player).is_empty():
				return { "ok": false, "reason": "no_ally" }
		"remote_jam_lock":
			if not BoardGeo.in_bounds(target) or _is_blocked_wall(target) or BoardGeo.d_inf(pos, target) > 5 or BoardGeo.d_inf(pos, target) < 1:
				return { "ok": false, "reason": "out_of_range" }
		"reflect_shield", "wideband_jammer", "aps_vigilance", "df_dual_band", "shock_ram", "em_siphon", "med_sweep_wave":
			pass
	return { "ok": true, "reason": "" }

func apply_action(cmd: Dictionary) -> Dictionary:
	var validation := validate_action(cmd)
	if not bool(validation["ok"]):
		return { "ok": false, "reason": str(validation["reason"]), "events": [] }
	var events: Array = []
	var atype := str(cmd.get("type", ""))
	var player := int(cmd.get("player", 0))
	match atype:
		"SUBMIT_DRAFT":
			_exec_submit_draft(player, cmd.get("roster", []), events)
		"SUBMIT_DEPLOY":
			_exec_submit_deploy(player, cmd.get("placements", []), events)
		"MOVE":
			_exec_move(player, cmd, events)
		"BASIC_ATTACK":
			_exec_basic_attack(player, cmd, events)
		"USE_SKILL":
			_exec_use_skill(player, cmd, events)
		"PLAY_CARD":
			_exec_play_card(player, cmd, events)
		"END_TURN":
			resolve_end_of_turn(events)
	IntelManager.sync_tracked_positions(state)
	return { "ok": true, "reason": "", "events": events }

func _exec_submit_draft(player: int, roster: Array, events: Array) -> void:
	var p: Dictionary = state["players"][player]
	p["roster"] = []
	for r in roster:
		p["roster"].append(str(r))
	p["draft_submitted"] = true
	if bool(state["players"][0]["draft_submitted"]) and bool(state["players"][1]["draft_submitted"]):
		state["phase"] = Contracts.Phase.DEPLOY
		state["turn_time_left"] = Contracts.DEPLOY_TIME_LIMIT_SEC
		events.append({ "type": "PHASE_CHANGED", "observer": -1, "phase": Contracts.Phase.DEPLOY })

func _exec_submit_deploy(player: int, placements: Array, events: Array) -> void:
	var p: Dictionary = state["players"][player]
	for entry in placements:
		var def_id := str(entry["def_id"])
		var pos := Contracts.arr_to_vec(entry["pos"])
		var uid := _alloc_uid(player, def_id)
		var u := _create_unit(uid, player, def_id, pos)
		_place_unit_with_attach(u)
	p["deploy_submitted"] = true
	if bool(state["players"][0]["deploy_submitted"]) and bool(state["players"][1]["deploy_submitted"]):
		draw_cards(0, 2, events)
		draw_cards(1, 2, events)
		state["phase"] = Contracts.Phase.ACTION
		state["active_player"] = 0
		state["round"] = 1
		state["turn_time_left"] = Contracts.TURN_TIME_LIMIT_SEC
		events.append({ "type": "PHASE_CHANGED", "observer": -1, "phase": Contracts.Phase.ACTION })
		events.append({ "type": "TURN_CHANGED", "observer": -1, "round": 1, "active_player": 0 })

func _exec_move(player: int, cmd: Dictionary, events: Array) -> void:
	var unit: Dictionary = state["units"][str(cmd["unit_id"])]
	var udef: Dictionary = unit_defs[str(unit["def_id"])]
	var move_cost := 0 if int(unit.get("free_move_turns", 0)) > 0 else int(udef.get("move_bw", 1))
	if move_cost > 0 and bool(unit["statuses"].get("crippled", false)):
		move_cost += 1
	_spend_bw(player, move_cost, events)
	if not bool(unit["moved"]):
		unit["moved"] = true
	else:
		unit["extra_moves"] = int(unit["extra_moves"]) - 1
	var target := Contracts.arr_to_vec(cmd["target"])
	_perform_unit_move(unit, target, move_cost == 0, events)

func _perform_unit_move(unit: Dictionary, target: Vector2i, is_free_relay: bool, events: Array) -> void:
	var player := int(unit["owner"])
	var enemy := 1 - player
	var start_pos: Vector2i = unit["pos"]
	unit["prev_pos"] = start_pos
	var udef: Dictionary = unit_defs[str(unit["def_id"])]
	# Detach if moving away
	_detach_unit(unit)

	var steps := BoardGeo.get_ray_steps(start_pos, target)
	var actual_end := start_pos
	var collided := false
	var stepped_mine := false

	for step_idx in range(steps.size()):
		var cell := steps[step_idx]
		# Enemy collision ALWAYS takes priority over enemy mines on the same tile
		var enemies_here := IntelManager.get_units_at(state, cell, enemy)
		if not enemies_here.is_empty():
			collided = true
			# Fallback backwards from step_idx - 1 down to 0 to first stoppable tile
			actual_end = start_pos
			for back in range(step_idx - 1, -1, -1):
				var bcell := steps[back]
				if _can_stop_at_tile(unit, bcell):
					actual_end = bcell
					break
			# Mutual forced Ping
			IntelManager.add_ping(state, player, cell, enemies_here.size(), true, 1, events)
			IntelManager.add_ping(state, enemy, actual_end, 1, true, 1, events)
			events.append({
				"type": "CONTACT_COLLISION",
				"observer": -1,
				"pos": Contracts.vec_to_arr(cell)
			})
			break
		# Check enemy mine
		var mine_hit := _find_mine_at(enemy, cell)
		if not mine_hit.is_empty():
			stepped_mine = true
			actual_end = cell
			_remove_mine_by_id(str(mine_hit["id"]))
			unit["pos"] = actual_end
			events.append({
				"type": "MINE_DETONATE",
				"observer": -1,
				"owner": enemy,
				"pos": Contracts.vec_to_arr(cell),
				"chain": false,
				"audio_cue": Contracts.AudioCue.MINE_DETONATE
			})
			var tracker := CombatPipeline.new_cue_tracker()
			CombatPipeline.apply_hit_to_unit(state, unit, 2, enemy, str(mine_hit.get("creator_id", "")), "mine", false, false, true, false, tracker, events, Callable(self, "draw_cards"))
			IntelManager.add_ping(state, enemy, actual_end, 1, true, 1, events)
			break
		actual_end = cell

	if int(unit.get("hp", 0)) > 0:
		unit["pos"] = actual_end
		# Check Dual Rift portal teleportation (CRD-05)!
		for rf in state.get("rifts", []):
			var ra: Vector2i = rf["a"]
			var rb: Vector2i = rf["b"]
			var exit_pos := Vector2i(-1, -1)
			if actual_end == ra:
				exit_pos = rb
			elif actual_end == rb:
				exit_pos = ra
			if exit_pos.x >= 0 and not _is_blocked_wall(exit_pos) and IntelManager.get_units_at(state, exit_pos).is_empty():
				actual_end = exit_pos
				unit["pos"] = actual_end
				break
		# Attach if landing on a friendly unit
		var allies_here := IntelManager.get_units_at(state, actual_end, player)
		for a in allies_here:
			if str(a["id"]) != str(unit["id"]) and str(a.get("attached_unit", "")) == "" and bool(udef.get("has_attach", false)):
				unit["attached_to"] = str(a["id"])
				a["attached_unit"] = str(unit["id"])
				break
		events.append({
			"type": "UNIT_MOVED",
			"observer": -1,
			"owner": player,
			"unit_id": str(unit["id"]),
			"from": Contracts.vec_to_arr(start_pos),
			"to": Contracts.vec_to_arr(actual_end),
			"collided": collided
		})
		# Noise check d_inf(start, actual_end) >= 2 (unless silent_move Commander)
		if not is_free_relay and BoardGeo.d_inf(start_pos, actual_end) >= 2 and not bool(udef.get("silent_move", false)):
			var box := IntelManager.add_noise(state, enemy, actual_end, 1, 1)
			events.append({
				"type": "NOISE_EVENT",
				"observer": enemy,
				"center": box["center"].duplicate(),
				"radius": 1
			})
		# Recon Sapper post-move radar ping
		if str(unit["def_id"]) == "REG-04" and not IntelManager.is_passive_disabled(state, unit):
			_trigger_sapper_radar(unit, events)

func _can_stop_at_tile(unit: Dictionary, cell: Vector2i) -> bool:
	var owner := int(unit["owner"])
	var allies := IntelManager.get_units_at(state, cell, owner)
	if allies.is_empty():
		return true
	if allies.size() >= 2:
		return false
	if str(allies[0]["id"]) == str(unit["id"]):
		return true
	var udef: Dictionary = unit_defs[str(unit["def_id"])]
	if bool(udef.get("has_attach", false)) and not bool(unit["statuses"].get("jammed", false)):
		return true
	return false

func _detach_unit(unit: Dictionary) -> void:
	var host_id := str(unit.get("attached_to", ""))
	if host_id != "" and state["units"].has(host_id):
		state["units"][host_id]["attached_unit"] = ""
	unit["attached_to"] = ""

func _trigger_sapper_radar(sapper: Dictionary, events: Array) -> void:
	var owner := int(sapper["owner"])
	var enemy := 1 - owner
	var pos: Vector2i = sapper["pos"]
	var pinged_any := false
	for d in BoardGeo.ORTH_DIRS:
		var np := pos + d
		if BoardGeo.in_bounds(np):
			if IntelManager.add_ping(state, owner, np, 1, false, 1, events):
				pinged_any = true
	if pinged_any:
		IntelManager.add_ping(state, enemy, pos, 1, false, 1, events)

func _exec_basic_attack(player: int, cmd: Dictionary, events: Array) -> void:
	var enemy := 1 - player
	var unit: Dictionary = state["units"][str(cmd["unit_id"])]
	var udef: Dictionary = unit_defs[str(unit["def_id"])]
	_spend_bw(player, int(udef.get("basic_atk_bw", 1)), events)
	unit["acted"] = true
	var target_pos := Contracts.arr_to_vec(cmd["target"])
	var dmg := int(udef.get("basic_atk_dmg", 1))
	var tracker := CombatPipeline.new_cue_tracker()

	var victim := CombatPipeline.resolve_single_target_unit(state, target_pos, enemy, false)
	if not victim.is_empty():
		var stun_hit := (str(unit["def_id"]) == "REG-05" and not IntelManager.is_passive_disabled(state, unit))
		CombatPipeline.apply_hit_to_unit(state, victim, dmg, player, str(unit["id"]), "basic", false, false, stun_hit, false, tracker, events, Callable(self, "draw_cards"))
	else:
		CombatPipeline.record_cue(tracker, Contracts.AudioCue.EMPTY_WHIFF)

	# Basic attack always emits R=1 Noise at attacker cell
	events.append({
		"type": "BASIC_ATTACK",
		"observer": player,
		"player": player,
		"from": Contracts.vec_to_arr(unit["pos"]),
		"to": Contracts.vec_to_arr(target_pos)
	})
	var box := IntelManager.add_noise(state, enemy, unit["pos"], 1, 1)
	events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": box["center"].duplicate(), "radius": 1 })
	events.append({
		"type": "BLIND_FIRE_AUDIO",
		"observer": player,
		"attacker": player,
		"pos": Contracts.vec_to_arr(target_pos),
		"audio_cue": int(tracker["cue"]),
		"layered_shield_tail": bool(tracker["layered_shield_tail"])
	})

func _exec_use_skill(player: int, cmd: Dictionary, events: Array) -> void:
	var enemy := 1 - player
	var unit: Dictionary = state["units"][str(cmd["unit_id"])]
	var udef: Dictionary = unit_defs[str(unit["def_id"])]
	var p: Dictionary = state["players"][player]
	var skill_id := str(cmd.get("skill_id", udef.get("skill_id", "")))
	unit["acted"] = true
	var target := Contracts.arr_to_vec(cmd.get("target", unit["pos"]))
	var cast_to := target
	if skill_id == "ap_sniper":
		var dvec_preview := Contracts.arr_to_vec(cmd.get("dir", [-1, 0]))
		var end_c: Vector2i = unit["pos"]
		for _s in range(1, 8):
			var nxt := end_c + dvec_preview
			if not BoardGeo.in_bounds(nxt):
				break
			end_c = nxt
			if _is_blocked_wall(nxt):
				break
		cast_to = end_c
	events.append({
		"type": "SKILL_CAST",
		"observer": player,
		"player": player,
		"def_id": str(unit.get("def_id", "")),
		"skill_id": skill_id,
		"from": Contracts.vec_to_arr(unit["pos"]),
		"to": Contracts.vec_to_arr(cast_to)
	})

	if skill_id == "cmd_scan":
		var cost := get_effective_skill_bw(unit, 5)
		_spend_bw(player, cost, events)
		unit["cmd_scan_used"] = true
		for cell in BoardGeo.get_area_3x3(target):
			IntelManager.add_identified(state, player, cell, false, 1, events)
		return
	elif skill_id == "cmd_cloak":
		var cost := get_effective_skill_bw(unit, 4)
		_spend_bw(player, cost, events)
		unit["cmd_cloak_used"] = true
		var ally := _pick_ally_at(target, player)
		if not ally.is_empty():
			ally["statuses"]["cloak_turns"] = maxi(int(ally["statuses"].get("cloak_turns", 0)), 3)
			ally["shield"] = maxi(int(ally["shield"]), 1)
			ally["shield_turns"] = maxi(int(ally["shield_turns"]), 3)
			IntelManager.clear_enemy_intel_for_unit(state, ally)
		return

	var base_bw := int(udef.get("skill_bw", 0))
	var cost := get_effective_skill_bw(unit, base_bw)
	_spend_bw(player, cost, events)
	unit["cd"] = int(udef.get("skill_cd", 0))

	match skill_id:
		"medic_heal":
			var ally := _pick_ally_at(target, player)
			if not ally.is_empty():
				_cleanse_all_debuffs(ally)
				ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + 1)
		"he_mortar":
			var cells := BoardGeo.get_area_3x3(target)
			var box := IntelManager.add_noise(state, enemy, unit["pos"], 1, 1)
			events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": box["center"].duplicate(), "radius": 1 })
			var tracker := CombatPipeline.new_cue_tracker()
			# Burn ONLY applies to targets already spotted by Ping (red circle) or Identified (true sight)!
			var res := CombatPipeline.resolve_aoe_events(state, cells, 1, player, str(unit["id"]), "he_mortar", false, true, false, false, false, tracker, events, Callable(self, "draw_cards"), true)
			events.append({
				"type": "MORTAR_RESULT",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(target),
				"enemy_hit_count": int(res["enemy_hit_count"]),
				"audio_cue": int(tracker["cue"]),
				"layered_shield_tail": bool(tracker["layered_shield_tail"])
			})
		"ap_sniper":
			var dvec := Contracts.arr_to_vec(cmd.get("dir", [-1, 0]))
			var cur: Vector2i = unit["pos"]
			var tracker := CombatPipeline.new_cue_tracker()
			var e_cmd := CombatPipeline.find_commander(state, enemy)
			var e_cmd_pos: Vector2i = e_cmd.get("pos", Vector2i(-99, -99)) if not e_cmd.is_empty() else Vector2i(-99, -99)
			var grazed := false
			for _step in range(1, 8):
				cur = cur + dvec
				if not BoardGeo.in_bounds(cur):
					break
				if not e_cmd.is_empty() and BoardGeo.d_inf(cur, e_cmd_pos) == 1:
					grazed = true
				if _is_blocked_wall(cur):
					CombatPipeline.record_cue(tracker, Contracts.AudioCue.WALL_RICOCHET)
					break
				var units_here := IntelManager.get_units_at(state, cur)
				if not units_here.is_empty():
					# Pierces Attach to hit Host directly; blocked by DEF-03 5x5 ranged umbrella!
					var host: Dictionary = units_here[0]
					for u in units_here:
						if str(u.get("attached_to", "")) == "":
							host = u
							break
					var res := CombatPipeline.apply_hit_to_unit(state, host, 2, player, str(unit["id"]), "ranged_skill", false, false, false, false, tracker, events, Callable(self, "draw_cards"))
					if int(host["owner"]) == enemy and bool(res["killed"]) and str(host["def_id"]) == "CMD-01":
						grazed = false
					break
			# Forced self-ping (respects own Cloak!)
			IntelManager.add_ping(state, enemy, unit["pos"], 1, false, 1, events)
			if grazed and not CombatPipeline.find_commander(state, enemy).is_empty():
				events.append({ "type": "GRAZE", "observer": -1, "graze": true, "pos": Contracts.vec_to_arr(e_cmd_pos), "audio_cue": Contracts.AudioCue.GRAZE_HEARTBEAT })
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(unit["pos"]),
				"audio_cue": int(tracker["cue"]),
				"layered_shield_tail": bool(tracker["layered_shield_tail"])
			})
		"flashbang_breach":
			var cells := BoardGeo.get_area_3x3(target)
			var box := IntelManager.add_noise(state, enemy, unit["pos"], 1, 1)
			events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": box["center"].duplicate(), "radius": 1 })
			var tracker := CombatPipeline.new_cue_tracker()
			CombatPipeline.resolve_aoe_events(state, cells, 1, player, str(unit["id"]), "ranged_skill", true, false, true, false, false, tracker, events, Callable(self, "draw_cards"))
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(target),
				"audio_cue": int(tracker["cue"]),
				"layered_shield_tail": bool(tracker["layered_shield_tail"])
			})
		"reflect_shield":
			unit["shield"] = maxi(int(unit["shield"]), 1)
			unit["shield_turns"] = maxi(int(unit["shield_turns"]), 1)
			unit["reflect_charges"] = 1
			unit["reflect_turns"] = 1
		"wideband_jammer":
			# Hidden 3x3 anti-recon zone (invisible to enemy & emits ZERO noise!)
			state["zones"].append({
				"id": "Z_%d" % int(state["next_uid"]),
				"type": "jammer",
				"center": unit["pos"],
				"owner": player,
				"turns_left": 2
			})
			state["next_uid"] = int(state["next_uid"]) + 1
			for zc in BoardGeo.get_area_3x3(unit["pos"]):
				for au in IntelManager.get_units_at(state, zc, player):
					IntelManager.clear_enemy_intel_for_unit(state, au)
		"aps_vigilance":
			# Persistent 5x5 ranged damage immunity umbrella until next supply phase
			unit["aps_vigilant"] = true
			unit["aps_turns"] = 1
		"claymore_mine":
			_place_mine(player, str(unit["id"]), target, events)
		"drone_repair":
			# REWORKED SUP-02: Silent Tactical Resupply Drone (3 BW / CD 2, range 2):
			# Heal +2 HP, grant +1 Shield (2 rounds), cleanse ALL debuffs, and RESET target ally's skill CD to 0!
			var ally := _pick_ally_at(target, player)
			if not ally.is_empty():
				_cleanse_all_debuffs(ally)
				ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + 2)
				ally["shield"] = maxi(int(ally["shield"]), 1)
				ally["shield_turns"] = maxi(int(ally["shield_turns"]), 2)
				ally["cd"] = 0
		"rappel_relay":
			# ACTIVE SKILL: All allies within 5x5 (d_inf <= 2) INCLUDING SUP-03 herself get 0 BW free move + 1 extra move + full debuff cleanse!
			var origin_r: Vector2i = unit["pos"]
			for uid_r in state["units"].keys():
				var au: Dictionary = state["units"][uid_r]
				if int(au["owner"]) == player and int(au.get("hp", 0)) > 0:
					if BoardGeo.d_inf(origin_r, au["pos"]) <= 2:
						au["free_move_turns"] = 1
						au["extra_moves"] = int(au.get("extra_moves", 0)) + 1
						au["extra_move_max_dist"] = 0
						_cleanse_all_debuffs(au)
		"df_dual_band":
			_exec_df_dual_band(player, unit, events)
		"sar_strip_scan":
			var axis := str(cmd.get("axis", "row"))
			var origin: Vector2i = unit["pos"]
			for i in range(8):
				var cell := Vector2i(origin.x, i) if axis == "row" else Vector2i(i, origin.y)
				var rev := IntelManager.add_identified(state, player, cell, false, 1, events)
				if not IntelManager.is_passive_disabled(state, unit):
					for eu in rev:
						IntelManager.add_mark(state, player, eu, 2)
			# Self-expose (respects own Cloak!)
			IntelManager.add_identified(state, enemy, origin, false, 1, events)
		"em_tag":
			var victim := CombatPipeline.resolve_single_target_unit(state, target, enemy, false)
			if not victim.is_empty() and not IntelManager.is_unit_cloaked(state, victim):
				IntelManager.add_tracked(state, player, victim, 2)
				if not IntelManager.is_passive_disabled(state, unit):
					IntelManager.add_mark(state, player, victim, 2)
				events.append({ "type": "EM_TAG_RESULT", "observer": player, "attacker": player, "hit": true, "refund_bw": 0 })
			else:
				p["bw"] = mini(Contracts.MAX_BW, int(p["bw"]) + 1)
				events.append({ "type": "EM_TAG_RESULT", "observer": player, "attacker": player, "hit": false, "refund_bw": 1 })
		"shadow_blink":
			# AST-04: 2 dmg + 1-turn Burn melee blink strike (bypasses DEF-03 ranged immunity!)
			var tracker := CombatPipeline.new_cue_tracker()
			var victim := CombatPipeline.resolve_single_target_unit(state, target, enemy, false)
			if not victim.is_empty():
				CombatPipeline.apply_hit_to_unit(state, victim, 2, player, str(unit["id"]), "melee_skill", false, true, false, false, tracker, events, Callable(self, "draw_cards"))
			else:
				CombatPipeline.record_cue(tracker, Contracts.AudioCue.EMPTY_WHIFF)
			IntelManager.add_ping(state, enemy, unit["pos"], 1, false, 1, events)
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(target),
				"audio_cue": int(tracker["cue"]),
				"layered_shield_tail": bool(tracker["layered_shield_tail"])
			})
		"shock_ram":
			var origin: Vector2i = unit["pos"]
			unit["shield"] = maxi(int(unit["shield"]), 1)
			unit["shield_turns"] = maxi(int(unit["shield_turns"]), 1)
			var box := IntelManager.add_noise(state, enemy, origin, 1, 1)
			events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": box["center"].duplicate(), "radius": 1 })
			var tracker := CombatPipeline.new_cue_tracker()
			var victims: Array[Dictionary] = []
			for uid_k in state["units"].keys():
				var u2: Dictionary = state["units"][uid_k]
				if str(u2["id"]) == str(unit["id"]) or int(u2.get("hp", 0)) <= 0:
					continue
				if str(u2.get("attached_to", "")) == str(unit["id"]) or str(unit.get("attached_to", "")) == str(u2["id"]):
					continue
				if BoardGeo.d_inf(origin, u2["pos"]) <= 2:
					victims.append(u2)
			for vu in victims:
				if int(vu.get("hp", 0)) <= 0:
					continue
				var vpos: Vector2i = vu["pos"]
				CombatPipeline.apply_hit_to_unit(state, vu, 1, player, str(unit["id"]), "melee_skill", false, false, false, false, tracker, events, Callable(self, "draw_cards"))
				if int(vu.get("hp", 0)) > 0:
					var push_dir := Vector2i(signi(vpos.x - origin.x), signi(vpos.y - origin.y))
					var push_dest := vpos + push_dir
					if push_dir != Vector2i.ZERO and BoardGeo.in_bounds(push_dest) and not _is_blocked_wall(push_dest):
						if IntelManager.get_units_at(state, push_dest).is_empty():
							_detach_unit(vu)
							vu["pos"] = push_dest
							events.append({
								"type": "UNIT_MOVED",
								"observer": -1,
								"owner": int(vu["owner"]),
								"unit_id": str(vu["id"]),
								"from": Contracts.vec_to_arr(vpos),
								"to": Contracts.vec_to_arr(push_dest),
								"collided": false
							})
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(origin),
				"audio_cue": int(tracker["cue"]),
				"layered_shield_tail": bool(tracker["layered_shield_tail"])
			})
		"tac_extraction":
			# SUP-04: 3x3 (9-cell) formation teleport! All 8 surrounding unstunned allies + self warp together!
			var origin: Vector2i = unit["pos"]
			var escort_entries: Array = []
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					if dr == 0 and dc == 0:
						continue
					var d := Vector2i(dr, dc)
					var adj := origin + d
					if BoardGeo.in_bounds(adj):
						for ally_u in IntelManager.get_units_at(state, adj, player):
							if str(ally_u["id"]) != str(unit["id"]) and not bool(ally_u["statuses"].get("stunned", false)):
								escort_entries.append({"unit": ally_u, "delta": d})
			var enemy_at_t := IntelManager.get_units_at(state, target, enemy)
			if not enemy_at_t.is_empty():
				IntelManager.add_ping(state, player, target, enemy_at_t.size(), true, 1, events)
				IntelManager.add_ping(state, enemy, origin, 1, false, 1, events)
				events.append({ "type": "CONTACT_COLLISION", "observer": -1, "pos": Contracts.vec_to_arr(target) })
			else:
				_detach_unit(unit)
				unit["prev_pos"] = origin
				unit["pos"] = target
				events.append({
					"type": "UNIT_MOVED",
					"observer": -1,
					"owner": player,
					"unit_id": str(unit["id"]),
					"from": Contracts.vec_to_arr(origin),
					"to": Contracts.vec_to_arr(target),
					"collided": false
				})
				var mine_hit := _find_mine_at(enemy, target)
				if not mine_hit.is_empty():
					_remove_mine_by_id(str(mine_hit["id"]))
					events.append({ "type": "MINE_DETONATE", "observer": -1, "owner": enemy, "pos": Contracts.vec_to_arr(target), "chain": false, "audio_cue": Contracts.AudioCue.MINE_DETONATE })
					var m_trk := CombatPipeline.new_cue_tracker()
					CombatPipeline.apply_hit_to_unit(state, unit, 2, enemy, str(mine_hit.get("creator_id", "")), "mine", false, false, true, false, m_trk, events, Callable(self, "draw_cards"))
				for esc in escort_entries:
					var au: Dictionary = esc["unit"]
					var dest_a: Vector2i = target + (esc["delta"] as Vector2i)
					if int(au.get("hp", 0)) <= 0 or not BoardGeo.in_bounds(dest_a) or _is_blocked_wall(dest_a):
						continue
					if not IntelManager.get_units_at(state, dest_a).is_empty():
						continue
					var old_a: Vector2i = au["pos"]
					_detach_unit(au)
					au["prev_pos"] = old_a
					au["pos"] = dest_a
					events.append({
						"type": "UNIT_MOVED",
						"observer": -1,
						"owner": player,
						"unit_id": str(au["id"]),
						"from": Contracts.vec_to_arr(old_a),
						"to": Contracts.vec_to_arr(dest_a),
						"collided": false
					})
			var nbox := IntelManager.add_noise(state, enemy, target, 1, 1)
			events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": nbox["center"].duplicate(), "radius": 1 })
		"high_alt_sweep":
			var sweep_cells := BoardGeo.get_area_3x3(target)
			for scell in sweep_cells:
				if IntelManager.add_ping(state, player, scell, 1, false, 1, events):
					if not IntelManager.is_passive_disabled(state, unit):
						for eu in IntelManager.get_units_at(state, scell, enemy):
							if not IntelManager.is_unit_cloaked(state, eu):
								IntelManager.add_mark(state, player, eu, 2)
			var center_victim := CombatPipeline.resolve_single_target_unit(state, target, enemy, false)
			if not center_victim.is_empty() and not IntelManager.is_unit_cloaked(state, center_victim):
				center_victim["statuses"]["jammed"] = true
			events.append({
				"type": "RELAY_PULSE",
				"observer": player,
				"origin": Contracts.vec_to_arr(target),
				"sector_idx": 0,
				"audio_cue": Contracts.AudioCue.RELAY_PULSE
			})
		"em_siphon":
			# AST-05: 5x5 nova 1 dmg to all enemies -> heal +1 HP per hit & refund +1 BW per 2 enemies hit!
			var origin_es: Vector2i = unit["pos"]
			var tracker_es := CombatPipeline.new_cue_tracker()
			var hits := 0
			var targets_es: Array[Dictionary] = []
			for uid_e in state["units"].keys():
				var eu: Dictionary = state["units"][uid_e]
				if int(eu["owner"]) == enemy and int(eu.get("hp", 0)) > 0 and BoardGeo.d_inf(origin_es, eu["pos"]) <= 2:
					targets_es.append(eu)
			for eu in targets_es:
				var hres_es := CombatPipeline.apply_hit_to_unit(state, eu, 1, player, str(unit["id"]), "ranged_skill", false, false, false, false, tracker_es, events, Callable(self, "draw_cards"))
				if not bool(hres_es.get("aps_blocked", false)):
					hits += 1
			if hits > 0:
				if not bool(unit["statuses"].get("crippled", false)):
					unit["hp"] = mini(int(unit["max_hp"]), int(unit["hp"]) + hits)
				var bw_refund: int = hits / 2
				if bw_refund > 0:
					p["bw"] = mini(Contracts.MAX_BW, int(p["bw"]) + bw_refund)
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(origin_es),
				"audio_cue": int(tracker_es["cue"]),
				"layered_shield_tail": bool(tracker_es["layered_shield_tail"])
			})
		"chrono_anchor":
			# DEF-05: 4 BW / CD 2 -> Place 2-turn Chrono-Anchor Shield on 1 ally within 3 tiles!
			var ally_ca := _pick_ally_at(target, player)
			if not ally_ca.is_empty():
				ally_ca["chrono_shield_turns"] = 2
		"med_sweep_wave":
			# SUP-05: 3x3 heal all allies +2 HP, cleanse ALL debuffs, and identify non-cloaked enemies inside 3x3!
			var cells_ms := BoardGeo.get_area_3x3(unit["pos"])
			for mc in cells_ms:
				for au in IntelManager.get_units_at(state, mc, player):
					_cleanse_all_debuffs(au)
					au["hp"] = mini(int(au["max_hp"]), int(au["hp"]) + 2)
				IntelManager.add_identified(state, player, mc, false, 1, events)
		"remote_jam_lock":
			# RCN-05: 5-tile range jam + ping + mark (respects anti-recon cloak; miss refunds 1 BW)
			var victim_rj := CombatPipeline.resolve_single_target_unit(state, target, enemy, false)
			if not victim_rj.is_empty() and not IntelManager.is_unit_cloaked(state, victim_rj):
				victim_rj["statuses"]["jammed"] = true
				IntelManager.add_ping(state, player, target, 1, false, 1, events)
				if not IntelManager.is_passive_disabled(state, unit):
					IntelManager.add_mark(state, player, victim_rj, 2)
				events.append({ "type": "EM_TAG_RESULT", "observer": player, "attacker": player, "hit": true, "refund_bw": 0 })
			else:
				p["bw"] = mini(Contracts.MAX_BW, int(p["bw"]) + 1)
				events.append({ "type": "EM_TAG_RESULT", "observer": player, "attacker": player, "hit": false, "refund_bw": 1 })

func _cleanse_all_debuffs(unit: Dictionary) -> void:
	var st: Dictionary = unit.get("statuses", {})
	st["burn"] = 0
	st["crippled"] = false
	st["stunned"] = false
	st["jammed"] = false
	st["marked_by"] = {}
	IntelManager.remove_tracked_for_unit(state, unit)

func _exec_df_dual_band(player: int, unit: Dictionary, events: Array) -> void:
	var enemy := 1 - player
	var origin: Vector2i = unit["pos"]
	var candidates: Array[Dictionary] = []
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) != enemy or int(u["hp"]) <= 0:
			continue
		var udef: Dictionary = unit_defs.get(str(u["def_id"]), {})
		var role := str(udef.get("role", ""))
		if role != "COMMANDER" and role != "SPEC_OP":
			continue
		if IntelManager.is_unit_cloaked(state, u):
			continue
		candidates.append(u)
	var rng: RandomNumberGenerator = state["rng"]
	var sortable: Array[Dictionary] = []
	for u in candidates:
		sortable.append({
			"unit": u,
			"dist": BoardGeo.d2(origin, u["pos"]),
			"is_cmd": str(u["def_id"]) == "CMD-01",
			"tie": rng.randf(),
			"id": str(u["id"])
		})
	sortable.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: float = float(a["dist"])
		var db: float = float(b["dist"])
		if absf(da - db) > 0.000001:
			return da < db
		var ca: bool = bool(a["is_cmd"])
		var cb: bool = bool(b["is_cmd"])
		if ca != cb:
			return ca
		var ta: float = float(a["tie"])
		var tb: float = float(b["tie"])
		if absf(ta - tb) > 0.0000001:
			return ta < tb
		return str(a["id"]) < str(b["id"])
	)
	var picked := mini(2, sortable.size())
	for i in range(picked):
		var target_u: Dictionary = sortable[i]["unit"]
		var sector := BoardGeo.quantize_df_sector(origin, target_u["pos"])
		IntelManager.add_df_sector(state, player, origin, sector, 1, 1)
		events.append({
			"type": "RELAY_PULSE",
			"observer": player,
			"origin": Contracts.vec_to_arr(origin),
			"sector_idx": sector,
			"audio_cue": Contracts.AudioCue.RELAY_PULSE
		})

func _place_mine(owner: int, creator_id: String, pos: Vector2i, events: Array) -> void:
	# Unlimited mines per engineer!
	var enemy := 1 - owner
	var enemies := IntelManager.get_units_at(state, pos, enemy)
	if not enemies.is_empty():
		events.append({
			"type": "MINE_DETONATE",
			"observer": -1,
			"owner": owner,
			"pos": Contracts.vec_to_arr(pos),
			"chain": false,
			"audio_cue": Contracts.AudioCue.MINE_DETONATE
		})
		var tracker := CombatPipeline.new_cue_tracker()
		for eu in enemies:
			CombatPipeline.apply_hit_to_unit(state, eu, 2, owner, creator_id, "mine", false, false, true, false, tracker, events, Callable(self, "draw_cards"))
			IntelManager.add_ping(state, owner, pos, 1, false, 1, events)
		return
	state["last_mine_seq"] = int(state["last_mine_seq"]) + 1
	state["mines"].append({
		"id": "M_%d" % int(state["last_mine_seq"]),
		"owner": owner,
		"pos": pos,
		"creator_id": creator_id,
		"created_seq": int(state["last_mine_seq"])
	})

func _exec_play_card(player: int, cmd: Dictionary, events: Array) -> void:
	var enemy := 1 - player
	var p: Dictionary = state["players"][player]
	var cid := str(cmd["card_id"])
	var cdef: Dictionary = card_defs[cid]
	_spend_bw(player, int(cdef.get("bw_cost", 0)), events)
	p["hand"].erase(cid)
	p["discard"].append(cid)
	p["card_played_this_turn"] = true
	var target := Contracts.arr_to_vec(cmd.get("target", [3, 3]))
	events.append({ "type": "CARD_PLAYED", "observer": -1, "player": player, "card_id": cid, "target": Contracts.vec_to_arr(target) })

	match cid:
		"CRD-01": # Orbital Omniscan (7 BW | GLOBAL): Identify & ping ALL non-cloaked enemy units!
			for uid in state["units"].keys():
				var u: Dictionary = state["units"][uid]
				if int(u["owner"]) == enemy and int(u.get("hp", 0)) > 0:
					IntelManager.add_ping(state, player, u["pos"], 1, false, 1, events)
					IntelManager.add_identified(state, player, u["pos"], false, 1, events)
		"CRD-02": # Global Optical Cloak (6 BW | GLOBAL): All allied units enter anti-recon Cloak (beats Ping & True Sight!) and wipe enemy locks!
			for uid in state["units"].keys():
				var u: Dictionary = state["units"][uid]
				if int(u["owner"]) == player and int(u.get("hp", 0)) > 0:
					u["statuses"]["cloak_turns"] = maxi(int(u["statuses"].get("cloak_turns", 0)), 1)
					IntelManager.clear_enemy_intel_for_unit(state, u)
		"CRD-03": # Global Neural Collapse (6 BW | GLOBAL): All enemies jammed + crippled, silence + clear enemy mines & decoys!
			state["players"][enemy]["global_silence"] = 1
			state["players"][enemy]["suppress_next_supply_relay_bw"] = true
			for uid in state["units"].keys():
				var u: Dictionary = state["units"][uid]
				if int(u["owner"]) == enemy and int(u.get("hp", 0)) > 0:
					u["statuses"]["jammed"] = true
					u["statuses"]["crippled"] = true
			var keep_m: Array = []
			for m in state["mines"]:
				if int(m["owner"]) != enemy:
					keep_m.append(m)
			state["mines"] = keep_m
			var enemy_decoy_cells: Array[Vector2i] = []
			for d in state.get("decoys", []):
				if int(d.get("owner", -1)) == enemy:
					enemy_decoy_cells.append(d["pos"])
			for dc in enemy_decoy_cells:
				IntelManager.destroy_decoys_at(state, enemy, dc, events)
		"CRD-04": # Chronos Telemetry Rewind (6 BW | GLOBAL): Rewind all alive allies to 2 rounds ago + cleanse ALL debuffs!
			var target_round := maxi(1, int(state["round"]) - 2)
			var allies_rw: Array[Dictionary] = []
			for uid in state["units"].keys():
				var u: Dictionary = state["units"][uid]
				if int(u["owner"]) == player and int(u.get("hp", 0)) > 0:
					allies_rw.append(u)
					_detach_unit(u)
			for u in allies_rw:
				var hist: Array = u.get("history", [])
				var chosen: Dictionary = hist[0] if not hist.is_empty() else {}
				for h in hist:
					if int(h.get("round", 1)) >= target_round:
						chosen = h
						break
				if not chosen.is_empty():
					var rpos: Vector2i = chosen.get("pos", u["pos"])
					var old_p: Vector2i = u["pos"]
					if BoardGeo.in_bounds(rpos) and not _is_blocked_wall(rpos) and IntelManager.get_units_at(state, rpos, player).size() < 2:
						u["pos"] = rpos
						events.append({ "type": "UNIT_MOVED", "observer": -1, "owner": player, "unit_id": str(u["id"]), "from": Contracts.vec_to_arr(old_p), "to": Contracts.vec_to_arr(rpos), "collided": false })
					u["hp"] = mini(int(u["max_hp"]), maxi(int(u["hp"]), int(chosen.get("hp", u["hp"]))))
				_cleanse_all_debuffs(u)
		"CRD-05": # Dual Air-Bridge Rift (5 BW | MULTI_CELL_2): Link any 2 non-wall cells globally for 2 rounds!
			var t2 := Contracts.arr_to_vec(cmd.get("target2", Vector2i(7 - target.x, 7 - target.y)))
			state["rifts"].append({
				"id": "R_%d" % int(state["next_uid"]),
				"owner": player,
				"a": target,
				"b": t2,
				"turns_left": 2
			})
			state["next_uid"] = int(state["next_uid"]) + 1
		"CRD-06": # Laser Containment Wall (5 BW | ROW_OR_COL): 5-cell energy wall blocking moves & rays for 2 rounds!
			var axis := str(cmd.get("axis", "row"))
			var wall_cells: Array[Vector2i] = []
			for wc in BoardGeo.get_wall_line_5(target, axis):
				if not BoardGeo.is_wall(wc):
					wall_cells.append(wc)
			state["temp_walls"].append({
				"id": "TW_%d" % int(state["next_uid"]),
				"owner": player,
				"cells": wall_cells,
				"turns_left": 2
			})
			state["next_uid"] = int(state["next_uid"]) + 1
		"CRD-07": # Theater Cataclysm 4x4 (9 BW | AREA_4X4): 2 dmg + burn + ping (allies inside DEF-03 5x5 umbrella are immune!)
			var cells := BoardGeo.get_area_4x4(target)
			var tracker := CombatPipeline.new_cue_tracker()
			CombatPipeline.resolve_aoe_events(state, cells, 2, player, "", "airstrike", false, true, false, false, true, tracker, events, Callable(self, "draw_cards"))
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(target),
				"audio_cue": int(tracker["cue"]),
				"layered_shield_tail": bool(tracker["layered_shield_tail"])
			})
		"CRD-08": # Quadrant Phase Inversion (6 BW | QUADRANT_SWAP): Swap all units & mines between 2 quadrants!
			var q1 := BoardGeo.get_quadrant_idx(target)
			var q2 := BoardGeo.get_quadrant_idx(Contracts.arr_to_vec(cmd.get("target2", Vector2i(7 - target.x, 7 - target.y))))
			if q1 == q2:
				q2 = (q1 + 3) % 4
			var o1 := BoardGeo.get_quadrant_origin(q1)
			var o2 := BoardGeo.get_quadrant_origin(q2)
			for uid in state["units"].keys():
				var u: Dictionary = state["units"][uid]
				if int(u.get("hp", 0)) <= 0:
					continue
				var up: Vector2i = u["pos"]
				var uq := BoardGeo.get_quadrant_idx(up)
				if uq == q1 or uq == q2:
					var src_o := o1 if uq == q1 else o2
					var dst_o := o2 if uq == q1 else o1
					var np := dst_o + (up - src_o)
					if BoardGeo.is_wall(np):
						for cand in BoardGeo.get_area_3x3(np):
							if not BoardGeo.is_wall(cand):
								np = cand
								break
					u["pos"] = np
					events.append({ "type": "UNIT_MOVED", "observer": -1, "owner": int(u["owner"]), "unit_id": str(u["id"]), "from": Contracts.vec_to_arr(up), "to": Contracts.vec_to_arr(np), "collided": false })
			for m in state["mines"]:
				var mp: Vector2i = m["pos"]
				var mq := BoardGeo.get_quadrant_idx(mp)
				if mq == q1 or mq == q2:
					var src_m := o1 if mq == q1 else o2
					var dst_m := o2 if mq == q1 else o1
					m["pos"] = dst_m + (mp - src_m)
		"CRD-09": # Orbital Precision Kinetic Rod (7 BW | CELL): Global 3 true dmg piercing attach & shields + stun (blocked by DEF-03 5x5 umbrella!)
			var tracker_r := CombatPipeline.new_cue_tracker()
			var victim_r := CombatPipeline.resolve_single_target_unit(state, target, enemy, true)
			if not victim_r.is_empty():
				var hres_r := CombatPipeline.apply_hit_to_unit(state, victim_r, 3, player, "", "card", true, false, true, false, tracker_r, events, Callable(self, "draw_cards"))
				if int(victim_r.get("hp", 0)) > 0 and not bool(hres_r.get("aps_blocked", false)):
					IntelManager.add_ping(state, player, target, 1, false, 1, events)
			else:
				CombatPipeline.record_cue(tracker_r, Contracts.AudioCue.EMPTY_WHIFF)
			events.append({
				"type": "BLIND_FIRE_AUDIO",
				"observer": player,
				"attacker": player,
				"pos": Contracts.vec_to_arr(target),
				"audio_cue": int(tracker_r["cue"]),
				"layered_shield_tail": bool(tracker_r["layered_shield_tail"])
			})
		"CRD-10": # Theater Nanite Overhaul (8 BW | GLOBAL): All allies +3 HP, +1 shield, cleanse ALL debuffs!
			for uid in state["units"].keys():
				var u: Dictionary = state["units"][uid]
				if int(u["owner"]) == player and int(u.get("hp", 0)) > 0:
					_cleanse_all_debuffs(u)
					u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + 3)
					u["shield"] = maxi(int(u["shield"]), 1)
					u["shield_turns"] = maxi(int(u["shield_turns"]), 2)

func resolve_end_of_turn(events: Array) -> void:
	if int(state["phase"]) == Contracts.Phase.GAME_OVER:
		return
	var cur := int(state["active_player"])
	var p: Dictionary = state["players"][cur]
	var enemy := 1 - cur

	# INVARIANT A: Snapshot pre-Step-A debuffs BEFORE clearing them in Step A.2
	var relay_blocked_units := {}
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) == cur and int(u["hp"]) > 0:
			if bool(u["statuses"].get("stunned", false)) or bool(u["statuses"].get("jammed", false)):
				relay_blocked_units[uid] = true
	var relay_blocked_player := (int(p.get("global_silence", 0)) > 0)

	# STEP A.1: Expire observer-driven intel and marks for cur
	IntelManager.expire_observer_intel(state, cur)

	# STEP A.2: Clear debuffs expiring at end of cur's turn
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) == cur:
			u["statuses"]["stunned"] = false
			u["statuses"]["crippled"] = false
			u["statuses"]["jammed"] = false
			u["moved"] = false
			u["acted"] = false
			u["extra_moves"] = 0
			u["extra_move_max_dist"] = 0
			u["free_move_turns"] = 0
	p["global_silence"] = 0
	p["card_played_this_turn"] = false

	# STEP B.1: Relay capture using pre-Step-A snapshot
	for rpos in Contracts.RELAY_CELLS:
		var rkey := "%d,%d" % [rpos.x, rpos.y]
		var units_on_relay := IntelManager.get_units_at(state, rpos, cur)
		var has_valid_capturer := false
		if not relay_blocked_player:
			for u in units_on_relay:
				if not relay_blocked_units.has(str(u["id"])):
					has_valid_capturer = true
					break
		if has_valid_capturer:
			IntelManager.add_ping(state, enemy, rpos, units_on_relay.size(), false, 1, events)
			p["pending_relay_bw"] = int(p.get("pending_relay_bw", 0)) + 1
			var new_streak := int(p["relay_streaks"].get(rkey, 0)) + 1
			if new_streak >= 2:
				p["relay_streaks"][rkey] = 0
				var e_cmd := CombatPipeline.find_commander(state, enemy)
				if not e_cmd.is_empty() and not IntelManager.is_unit_cloaked(state, e_cmd):
					var sector := BoardGeo.quantize_df_sector(rpos, e_cmd["pos"])
					IntelManager.add_df_sector(state, cur, rpos, sector, 1, 1)
					events.append({
						"type": "RELAY_PULSE",
						"observer": cur,
						"origin": Contracts.vec_to_arr(rpos),
						"sector_idx": sector,
						"audio_cue": Contracts.AudioCue.RELAY_PULSE
					})
				draw_cards(cur, 1, events)
			else:
				p["relay_streaks"][rkey] = new_streak
		else:
			p["relay_streaks"][rkey] = 0

	# STEP B.1.5: Burn ticks at END of victim's turn (gives 1 full turn to cleanse!)
	var burn_targets: Array[Dictionary] = []
	var cur_turn_c := int(state.get("turn_counter", 0))
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) == cur and int(u["hp"]) > 0 and int(u["statuses"].get("burn", 0)) > 0:
			if int(u["statuses"].get("burn_applied_turn", -1)) < cur_turn_c:
				burn_targets.append(u)
	var burn_tracker := CombatPipeline.new_cue_tracker()
	for bu in burn_targets:
		if int(bu.get("hp", 0)) > 0:
			CombatPipeline.apply_hit_to_unit(state, bu, 1, enemy, "", "burn", false, false, false, false, burn_tracker, events, Callable(self, "draw_cards"))
			if int(bu.get("hp", 0)) > 0:
				IntelManager.add_ping(state, enemy, bu["pos"], 1, false, 1, events)
				bu["statuses"]["burn"] = maxi(0, int(bu["statuses"]["burn"]) - 1)

	# STEP B.2: Shrink Zone true damage & forced Ping
	var round_num := int(state["round"])
	var shrink_dmg := BoardGeo.get_shrink_damage(round_num)
	var shrink_targets: Array[Dictionary] = []
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) == cur and int(u["hp"]) > 0 and BoardGeo.in_shrink_zone(u["pos"], round_num):
			shrink_targets.append(u)
	var tracker := CombatPipeline.new_cue_tracker()
	for su in shrink_targets:
		CombatPipeline.apply_hit_to_unit(state, su, shrink_dmg, enemy, "", "shrink", true, false, false, false, tracker, events, Callable(self, "draw_cards"))
		if int(su.get("hp", 0)) > 0:
			IntelManager.add_ping(state, enemy, su["pos"], 1, true, 1, events)

	# STEP B.3: Overclock R=2 Noise at Commander
	if bool(p.get("overclock_pending", false)):
		p["overclock_pending"] = false
		var cmd_u := CombatPipeline.find_commander(state, cur)
		if not cmd_u.is_empty():
			var box := IntelManager.add_noise(state, enemy, cmd_u["pos"], 2, 1)
			events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": box["center"].duplicate(), "radius": 2 })

	# STEP C: Fight-to-the-finish victory check (Commander elimination only, no forced round cap)
	CombatPipeline.check_commander_win(state, events)
	if int(state["phase"]) == Contracts.Phase.GAME_OVER:
		return

	# Advance to next player's Supply phase
	state["turn_counter"] = int(state["turn_counter"]) + 1
	var next_player := 1 - cur
	if cur == 1:
		state["round"] = int(state["round"]) + 1
	state["active_player"] = next_player
	state["turn_time_left"] = Contracts.TURN_TIME_LIMIT_SEC
	_run_supply_phase(next_player, events)
	if int(state["phase"]) != Contracts.Phase.GAME_OVER:
		state["phase"] = Contracts.Phase.ACTION
		events.append({
			"type": "TURN_CHANGED",
			"observer": -1,
			"round": int(state["round"]),
			"active_player": next_player
		})

func _run_supply_phase(player: int, events: Array) -> void:
	var p: Dictionary = state["players"][player]
	var enemy := 1 - player
	var round_num := int(state["round"])

	# BW recovery (+5 base from Round 2+) + relay bonus
	if round_num >= 2:
		var relay_bw := int(p.get("pending_relay_bw", 0))
		p["pending_relay_bw"] = 0
		if bool(p.get("suppress_next_supply_relay_bw", false)):
			p["suppress_next_supply_relay_bw"] = false
			relay_bw = 0
		p["bw"] = mini(Contracts.MAX_BW, int(p["bw"]) + 5 + relay_bw)
		draw_cards(player, 1, events)

	# Resolve pending airstrikes owned by player
	var keep_strikes: Array = []
	for strike in state["pending_airstrikes"]:
		if int(strike["owner"]) == player and int(strike["trigger_round"]) <= round_num:
			state["pending_airstrike_alert"][enemy] = false
			var tl: Vector2i = strike["top_left"]
			var cells := BoardGeo.get_area_2x2(tl)
			var turret := CombatPipeline.check_aps_intercept(state, player, "", cells, tl, true, events)
			if turret.is_empty():
				var tracker := CombatPipeline.new_cue_tracker()
				CombatPipeline.resolve_aoe_events(state, cells, 2, player, "", "airstrike", false, false, false, false, true, tracker, events, Callable(self, "draw_cards"))
		else:
			keep_strikes.append(strike)
	state["pending_airstrikes"] = keep_strikes

	# Tick zones, rifts, temp_walls owned by player
	var keep_zones: Array = []
	for z in state["zones"]:
		if int(z["owner"]) == player:
			z["turns_left"] = int(z["turns_left"]) - 1
			if int(z["turns_left"]) > 0:
				keep_zones.append(z)
		else:
			keep_zones.append(z)
	state["zones"] = keep_zones

	var keep_rifts: Array = []
	for rf in state.get("rifts", []):
		if int(rf["owner"]) == player:
			rf["turns_left"] = int(rf["turns_left"]) - 1
			if int(rf["turns_left"]) > 0:
				keep_rifts.append(rf)
		else:
			keep_rifts.append(rf)
	state["rifts"] = keep_rifts

	var keep_tw: Array = []
	for tw in state.get("temp_walls", []):
		if int(tw["owner"]) == player:
			tw["turns_left"] = int(tw["turns_left"]) - 1
			if int(tw["turns_left"]) > 0:
				keep_tw.append(tw)
		else:
			keep_tw.append(tw)
	state["temp_walls"] = keep_tw

	# Tick unit cooldowns, shields, chrono shield, reflect, APS, cloak, and record Chronos history
	# (Burn ticks at END of victim's turn in resolve_end_of_turn so victims always get 1 full turn to cleanse!)
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) != player or int(u["hp"]) <= 0:
			continue
		if int(u["cd"]) > 0:
			u["cd"] = int(u["cd"]) - 1
		if int(u["shield_turns"]) > 0:
			u["shield_turns"] = int(u["shield_turns"]) - 1
			if int(u["shield_turns"]) <= 0:
				u["shield"] = 0
		if int(u.get("chrono_shield_turns", 0)) > 0:
			u["chrono_shield_turns"] = int(u["chrono_shield_turns"]) - 1
		if int(u["reflect_turns"]) > 0:
			u["reflect_turns"] = int(u["reflect_turns"]) - 1
			if int(u["reflect_turns"]) <= 0:
				u["reflect_charges"] = 0
		if int(u["aps_turns"]) > 0:
			u["aps_turns"] = int(u["aps_turns"]) - 1
			if int(u["aps_turns"]) <= 0:
				u["aps_vigilant"] = false
		if int(u["statuses"].get("cloak_turns", 0)) > 0:
			u["statuses"]["cloak_turns"] = int(u["statuses"]["cloak_turns"]) - 1
		var hist: Array = u.get("history", [])
		hist.append({ "round": round_num, "pos": u["pos"], "hp": int(u["hp"]) })
		if hist.size() > 5:
			hist.pop_front()
		u["history"] = hist

	# Trigger alive unjammed/unstunned Recon Sapper supply radar
	for uid in state["units"].keys():
		var u: Dictionary = state["units"][uid]
		if int(u["owner"]) == player and int(u["hp"]) > 0 and str(u["def_id"]) == "REG-04":
			if not bool(u["statuses"].get("stunned", false)) and not IntelManager.is_passive_disabled(state, u):
				_trigger_sapper_radar(u, events)

	# Round 13+: Commander forced R=1 satellite noise; Round 18+: direct Ping lock
	if round_num >= 13:
		var cmd_u := CombatPipeline.find_commander(state, player)
		if not cmd_u.is_empty():
			if round_num >= 18:
				IntelManager.add_ping(state, enemy, cmd_u["pos"], 1, true, 1, events)
			else:
				var box := IntelManager.add_noise(state, enemy, cmd_u["pos"], 1, 1)
				events.append({ "type": "NOISE_EVENT", "observer": enemy, "center": box["center"].duplicate(), "radius": 1 })

func _pick_ally_at(pos: Vector2i, owner: int) -> Dictionary:
	var allies := IntelManager.get_units_at(state, pos, owner)
	if allies.is_empty():
		return {}
	# Prefer host or commander when multiple allies share a cell
	for a in allies:
		if str(a.get("def_id", "")) == "CMD-01":
			return a
	for a in allies:
		if str(a.get("attached_to", "")) == "":
			return a
	return allies[0]

func _find_mine_at(owner: int, pos: Vector2i) -> Dictionary:
	for m in state["mines"]:
		if int(m["owner"]) == owner and m["pos"] == pos:
			return m
	return {}

func _remove_mine_by_id(mine_id: String) -> void:
	var keep: Array = []
	for m in state["mines"]:
		if str(m["id"]) != mine_id:
			keep.append(m)
	state["mines"] = keep
