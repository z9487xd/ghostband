class_name TacticalAI
extends RefCounted

# Hidden-information tactical AI operating strictly on ClientViewSnapshot.
# Never reads MatchEngine internal state or hidden enemy ground truth.

const Contracts = preload("res://scripts/core/contracts.gd")
const BeliefMap = preload("res://scripts/ai/belief_map.gd")

var difficulty: int = Contracts.AIDifficulty.STANDARD
var player_id: int = Contracts.PlayerId.P2
var belief: BeliefMap = null
var rng := RandomNumberGenerator.new()

var _units_db: Dictionary = {}
var _cards_db: Dictionary = {}
var _presets_db: Array = []
var _data_loaded: bool = false


func _init(p_player_id: int = Contracts.PlayerId.P2, p_difficulty: int = Contracts.AIDifficulty.STANDARD, p_seed: int = 0) -> void:
	player_id = p_player_id
	difficulty = p_difficulty
	belief = BeliefMap.new(p_player_id)
	if p_seed != 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	_load_data()


func reset(p_player_id: int = -1, p_seed: int = 0) -> void:
	if p_player_id >= 0:
		player_id = p_player_id
	belief.reset(player_id)
	if p_seed != 0:
		rng.seed = p_seed


func _load_data() -> void:
	if _data_loaded:
		return
	_units_db = _read_json_dict("res://data/units.json", "units")
	_cards_db = _read_json_dict("res://data/cards.json", "cards")
	_presets_db = _read_json_array("res://data/presets.json", "presets")
	_data_loaded = true


func _read_json_dict(path: String, key: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var inner: Variant = parsed.get(key, parsed)
		if inner is Dictionary:
			return inner
		if inner is Array:
			var out: Dictionary = {}
			for item in inner:
				if item is Dictionary and item.has("id"):
					out[str(item["id"])] = item
			return out
	return {}


func _read_json_array(path: String, key: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var inner: Variant = parsed.get(key, [])
		if inner is Array:
			return inner
	elif parsed is Array:
		return parsed
	return []


func observe_events(events: Array) -> void:
	belief.update_from_events(events)


func choose_draft() -> Array:
	_load_data()
	# Mostly synthesize diverse valid 1+4+3 squads so all 12 Spec-Ops are exercised.
	if _presets_db.size() > 0 and rng.randf() < 0.15:
		var idx := rng.randi_range(0, _presets_db.size() - 1)
		var preset: Variant = _presets_db[idx]
		if preset is Dictionary and preset.has("roster") and preset["roster"] is Array:
			var r_arr: Array = preset["roster"]
			if r_arr.size() == 8:
				return r_arr.duplicate(true)

	var roster: Array = ["CMD-01"]
	var regs: Array[String] = ["REG-01", "REG-02", "REG-03", "REG-04", "REG-05"]
	var reg_counts: Dictionary = {}
	while roster.size() < 5:
		var pick := regs[rng.randi_range(0, regs.size() - 1)]
		var c := int(reg_counts.get(pick, 0))
		if c < 2:
			reg_counts[pick] = c + 1
			roster.append(pick)

	var spec_pool: Array[Dictionary] = [
		{"id": "AST-01", "div": Contracts.Division.ASSAULT},
		{"id": "AST-02", "div": Contracts.Division.ASSAULT},
		{"id": "AST-03", "div": Contracts.Division.ASSAULT},
		{"id": "AST-04", "div": Contracts.Division.ASSAULT},
		{"id": "DEF-01", "div": Contracts.Division.DEFENSE},
		{"id": "DEF-02", "div": Contracts.Division.DEFENSE},
		{"id": "DEF-03", "div": Contracts.Division.DEFENSE},
		{"id": "DEF-04", "div": Contracts.Division.DEFENSE},
		{"id": "SUP-01", "div": Contracts.Division.SUPPORT},
		{"id": "SUP-02", "div": Contracts.Division.SUPPORT},
		{"id": "SUP-03", "div": Contracts.Division.SUPPORT},
		{"id": "SUP-04", "div": Contracts.Division.SUPPORT},
		{"id": "RCN-01", "div": Contracts.Division.RECON},
		{"id": "RCN-02", "div": Contracts.Division.RECON},
		{"id": "RCN-03", "div": Contracts.Division.RECON},
		{"id": "RCN-04", "div": Contracts.Division.RECON}
	]
	var chosen_ids: Dictionary = {}
	var div_counts: Dictionary = {}
	var guard := 0
	while roster.size() < 8 and guard < 100:
		guard += 1
		var cand: Dictionary = spec_pool[rng.randi_range(0, spec_pool.size() - 1)]
		var cid := str(cand["id"])
		var div := int(cand["div"])
		if chosen_ids.has(cid):
			continue
		if int(div_counts.get(div, 0)) >= 2:
			continue
		chosen_ids[cid] = true
		div_counts[div] = int(div_counts.get(div, 0)) + 1
		roster.append(cid)
	return roster


func choose_deploy(roster: Array, for_player: int = -1) -> Array:
	var p := for_player if for_player >= 0 else player_id
	var back_row := 7 if p == Contracts.PlayerId.P1 else 0
	var mid_row := 6 if p == Contracts.PlayerId.P1 else 1
	var front_row := 5 if p == Contracts.PlayerId.P1 else 2

	var placements: Array = []
	var used_cells: Dictionary = {}

	var cmd_col := rng.randi_range(2, 5)
	var cmd_pos := Vector2i(back_row, cmd_col)

	for i in range(roster.size()):
		var def_id := str(roster[i])
		var pos := Vector2i(mid_row, i % Contracts.BOARD_SIZE)
		if def_id == "CMD-01":
			pos = cmd_pos
		elif def_id == "DEF-01" or def_id == "REG-03":
			# Stack attach shield directly on commander for opening protection.
			if int(used_cells.get(cmd_pos, 0)) < 2:
				pos = cmd_pos
			else:
				pos = _pick_open_cell([back_row, mid_row], used_cells)
		elif def_id.begins_with("REG-04") or def_id.begins_with("RCN-"):
			pos = _pick_open_cell([front_row, mid_row], used_cells)
		elif def_id == "AST-02" or def_id == "AST-01" or def_id == "REG-02":
			pos = _pick_open_cell([back_row, mid_row], used_cells)
		elif def_id == "DEF-03" or def_id == "DEF-02":
			pos = _pick_open_cell([mid_row, front_row], used_cells)
		else:
			pos = _pick_open_cell([front_row, mid_row, back_row], used_cells)

		used_cells[pos] = int(used_cells.get(pos, 0)) + 1
		placements.append({"def_id": def_id, "pos": Contracts.vec_to_arr(pos)})

	return placements


func _pick_open_cell(rows: Array, used_cells: Dictionary) -> Vector2i:
	var cands: Array[Vector2i] = []
	for r in rows:
		for c in range(Contracts.BOARD_SIZE):
			var v := Vector2i(int(r), c)
			if not _is_wall(v) and int(used_cells.get(v, 0)) == 0:
				cands.append(v)
	if cands.is_empty():
		for r in rows:
			for c in range(Contracts.BOARD_SIZE):
				var v := Vector2i(int(r), c)
				if not _is_wall(v) and int(used_cells.get(v, 0)) < 2:
					cands.append(v)
	if cands.is_empty():
		return Vector2i(int(rows[0]), 0)
	return cands[rng.randi_range(0, cands.size() - 1)]


func choose_next_action(snapshot: Dictionary) -> Dictionary:
	_load_data()
	if snapshot.is_empty():
		return {"type": "END_TURN", "player": player_id}

	var phase := int(snapshot.get("phase", Contracts.Phase.ACTION))
	if phase == Contracts.Phase.DRAFT:
		return {"type": "SUBMIT_DRAFT", "player": player_id, "roster": choose_draft()}
	if phase == Contracts.Phase.DEPLOY:
		var own_u: Array = snapshot.get("own_units", [])
		var roster: Array = []
		for u in own_u:
			if u is Dictionary:
				roster.append(str(u.get("def_id", "REG-01")))
		if roster.is_empty():
			roster = choose_draft()
		return {"type": "SUBMIT_DEPLOY", "player": player_id, "placements": choose_deploy(roster, player_id)}
	if phase != Contracts.Phase.ACTION:
		return {"type": "END_TURN", "player": player_id}
	if int(snapshot.get("active_player", -1)) != player_id:
		return {"type": "END_TURN", "player": player_id}

	belief.update_from_snapshot(snapshot)

	var best_cmd: Dictionary = {"type": "END_TURN", "player": player_id}
	var best_score: float = 0.05

	var own_units: Array = snapshot.get("own_units", [])
	var bw := int(snapshot.get("bw", 0))
	var global_silence := bool(snapshot.get("global_silence_active", false))
	var is_hard := (difficulty == Contracts.AIDifficulty.HARD)

	var own_pos_counts: Dictionary = {}
	var own_pos_units: Dictionary = {}
	for u in own_units:
		if u is Dictionary:
			var p := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
			own_pos_counts[p] = int(own_pos_counts.get(p, 0)) + 1
			if not own_pos_units.has(p):
				own_pos_units[p] = []
			own_pos_units[p].append(u)

	# 1. Evaluate tactical card plays (max 1 per turn).
	if not bool(snapshot.get("card_played_this_turn", false)):
		var hand: Array = snapshot.get("hand", [])
		for card_v in hand:
			var card_id := str(card_v)
			var c_scored := _score_card(card_id, snapshot, bw, own_units, is_hard)
			if c_scored.size() > 0:
				var sc := float(c_scored["score"]) + _noise_jitter(is_hard)
				if sc > best_score:
					best_score = sc
					best_cmd = c_scored["cmd"]

	# 2. Evaluate each living own unit's moves, basic attacks, and skills.
	for u in own_units:
		if not (u is Dictionary):
			continue
		var statuses: Dictionary = u.get("statuses", {})
		if int(statuses.get("stunned", 0)) > 0:
			continue

		var unit_id := str(u.get("id", ""))
		var def_id := str(u.get("def_id", ""))
		var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
		var hp := int(u.get("hp", 1))
		var max_hp := int(u.get("max_hp", 2))
		var moved := bool(u.get("moved", false))
		var acted := bool(u.get("acted", false))
		var extra_moves := int(u.get("extra_moves", 0))
		var jammed := int(statuses.get("jammed", 0)) > 0
		var crippled := int(statuses.get("crippled", 0)) > 0
		var support_discount := _has_support_aura(u, own_units, global_silence)

		# Movement evaluation
		if not moved or extra_moves > 0:
			var move_cost := (2 if def_id == "DEF-03" else 1) + (1 if crippled else 0)
			if bw >= move_cost:
				var max_dist := 1 if (moved and extra_moves > 0) else 0
				var move_cands := _get_move_candidates(def_id, pos, max_dist)
				for dest in move_cands:
					if _is_wall(dest):
						continue
					var has_attach := _unit_has_attach(def_id)
					var occ := int(own_pos_counts.get(dest, 0))
					if occ >= 2:
						continue
					if occ == 1 and not has_attach:
						continue
					var m_score := _score_move(u, def_id, pos, dest, snapshot, own_units, is_hard)
					m_score += _noise_jitter(is_hard)
					if m_score > best_score:
						best_score = m_score
						best_cmd = {
							"type": "MOVE",
							"player": player_id,
							"unit_id": unit_id,
							"target": Contracts.vec_to_arr(dest)
						}

		# Action evaluation
		if not acted:
			# Basic attack (Medic heals instead of basic attack)
			if def_id == "REG-02":
				if bw >= 1:
					var h_scored := _score_medic_heal(u, pos, own_units, is_hard)
					if h_scored.size() > 0:
						var sc := float(h_scored["score"]) + _noise_jitter(is_hard)
						if sc > best_score:
							best_score = sc
							best_cmd = h_scored["cmd"]
			elif bw >= 1:
				var atk_cands := _get_around_8(pos)
				for tgt in atk_cands:
					if _is_wall(tgt) or own_pos_counts.has(tgt):
						continue
					var a_score := _score_basic_attack(u, def_id, tgt, snapshot, is_hard)
					a_score += _noise_jitter(is_hard)
					if a_score > best_score:
						best_score = a_score
						best_cmd = {
							"type": "BASIC_ATTACK",
							"player": player_id,
							"unit_id": unit_id,
							"target": Contracts.vec_to_arr(tgt)
						}

			# Spec-Op / Commander skills
			if not jammed and int(u.get("cd", 0)) <= 0:
				var s_scored := _score_unit_skill(u, def_id, pos, hp, max_hp, bw, support_discount, snapshot, own_units, own_pos_counts, is_hard)
				if s_scored.size() > 0:
					var sc := float(s_scored["score"]) + _noise_jitter(is_hard)
					if sc > best_score:
						best_score = sc
						best_cmd = s_scored["cmd"]

	return best_cmd


func _noise_jitter(is_hard: bool) -> float:
	if is_hard:
		return rng.randf_range(-0.08, 0.08)
	return rng.randf_range(-0.55, 0.55)


func _has_support_aura(u: Dictionary, own_units: Array, global_silence: bool) -> bool:
	if global_silence:
		return false
	var uid := str(u.get("id", ""))
	var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	for other in own_units:
		if not (other is Dictionary):
			continue
		if str(other.get("id", "")) == uid:
			continue
		var odef := str(other.get("def_id", ""))
		if not odef.begins_with("SUP-"):
			continue
		var ost: Dictionary = other.get("statuses", {})
		if int(ost.get("jammed", 0)) > 0 or int(ost.get("stunned", 0)) > 0:
			continue
		var opos := Contracts.arr_to_vec(other.get("pos", [-1, -1]))
		if _d1(pos, opos) == 1:
			return true
	return false


func _score_move(u: Dictionary, def_id: String, src: Vector2i, dest: Vector2i, snapshot: Dictionary, own_units: Array, is_hard: bool) -> float:
	var score := 0.0
	var shrink_phase := int(snapshot.get("shrink_phase", 0))
	var src_in_shrink := _in_shrink_zone(src, shrink_phase)
	var dest_in_shrink := _in_shrink_zone(dest, shrink_phase)

	# Escape shrink zone urgently (especially Commander).
	if src_in_shrink and not dest_in_shrink:
		score += 4.5 if def_id == "CMD-01" else 2.2
	elif not src_in_shrink and dest_in_shrink:
		score -= 4.0 if def_id == "CMD-01" else 1.8

	# Relay capture & streak value.
	for relay in Contracts.RELAY_CELLS:
		if dest == relay and def_id != "CMD-01":
			score += 2.3 if is_hard else 1.6
		elif src == relay and dest != relay:
			score -= 1.2

	# Move toward high-probability enemy zone for hunters/recon; keep Commander safe.
	var peak := belief.get_peak_cell(2.0 if is_hard else 1.2)
	var dist_src := _d_inf(src, peak)
	var dist_dest := _d_inf(dest, peak)
	if def_id == "CMD-01":
		var ideal_dist := 4
		score += (absf(float(dist_src - ideal_dist)) - absf(float(dist_dest - ideal_dist))) * 0.45
		# Keep commander away from very hot enemy tiles unless finishing.
		score -= belief.get_enemy_prob(dest) * 3.0
	elif def_id == "AST-02":
		# Sniper wants clean orthogonal lines to the peak.
		var ideal := 3
		score += (absf(float(dist_src - ideal)) - absf(float(dist_dest - ideal))) * 0.35
	elif def_id == "REG-03" or def_id == "DEF-01":
		# Attach shields prefer staying close to or attaching onto Commander.
		var cmd_pos := _find_own_commander_pos(own_units)
		if cmd_pos.x >= 0:
			if dest == cmd_pos and src != cmd_pos:
				score += 2.4
			elif src == cmd_pos and dest != cmd_pos:
				score -= 1.6
			else:
				score += float(_d1(src, cmd_pos) - _d1(dest, cmd_pos)) * 0.4
	elif def_id == "REG-04":
		# Recon sapper advances toward peak / relays.
		score += float(dist_src - dist_dest) * 0.65
	else:
		score += float(dist_src - dist_dest) * 0.45

	# Prefer quieter 1-tile moves when far from contact on Hard.
	if is_hard and def_id != "CMD-01" and _d_inf(src, dest) >= 2 and belief.get_area_sum(dest, 2) < 0.35:
		score -= 0.25

	return score


func _score_basic_attack(_u: Dictionary, def_id: String, target: Vector2i, snapshot: Dictionary, is_hard: bool) -> float:
	var p_enemy := belief.get_enemy_prob(target)
	var p_cmd := belief.get_cmd_prob(target)
	var intel: Dictionary = snapshot.get("intel", {})
	var confirmed := _is_tile_confirmed_enemy(target, intel)
	var cmd_confirmed := _is_tile_identified_commander(target, intel)
	var dmg := 2.0 if def_id == "CMD-01" else 1.0

	if cmd_confirmed:
		return 8.5 + dmg
	if confirmed:
		return 4.2 + dmg * 1.1

	var ev := (p_enemy * 3.8 + p_cmd * 3.2) * dmg
	if ev < (0.75 if is_hard else 0.45):
		return -0.5
	return ev


func _score_medic_heal(u: Dictionary, pos: Vector2i, own_units: Array, _is_hard: bool) -> Dictionary:
	var best_score := 0.0
	var best_target := Vector2i(-1, -1)
	for ally in own_units:
		if not (ally is Dictionary):
			continue
		var apos := Contracts.arr_to_vec(ally.get("pos", [-1, -1]))
		if _d1(pos, apos) > 1:
			continue
		var hp := int(ally.get("hp", 1))
		var max_hp := int(ally.get("max_hp", 2))
		var statuses: Dictionary = ally.get("statuses", {})
		if int(statuses.get("crippled", 0)) > 0:
			continue
		var has_burn := int(statuses.get("burn", 0)) > 0
		if hp >= max_hp and not has_burn:
			continue
		var sc := 2.0 if hp < max_hp else 0.0
		if has_burn:
			sc += 1.6
		if str(ally.get("def_id", "")) == "CMD-01":
			sc += 1.8
		if sc > best_score:
			best_score = sc
			best_target = apos
	if best_target.x < 0:
		return {}
	return {
		"score": best_score,
		"cmd": {
			"type": "USE_SKILL",
			"player": player_id,
			"unit_id": str(u.get("id", "")),
			"target": Contracts.vec_to_arr(best_target)
		}
	}


func _score_unit_skill(u: Dictionary, def_id: String, pos: Vector2i, hp: int, max_hp: int, bw: int, support_discount: bool, snapshot: Dictionary, own_units: Array, own_pos_counts: Dictionary, is_hard: bool) -> Dictionary:
	var unit_id := str(u.get("id", ""))
	var disc := 1 if support_discount else 0
	var best := {}
	var best_score := 0.0
	var intel: Dictionary = snapshot.get("intel", {})

	match def_id:
		"CMD-01":
			# Satellite Penetrating Scan (5 BW, one-time)
			if not bool(u.get("cmd_scan_used", false)) and bw >= maxi(1, 5 - disc):
				var target := belief.get_peak_cell(2.2)
				var area_val := belief.get_area_sum(target, 1, 2.2)
				if area_val > 0.45 and int(snapshot.get("round", 1)) >= 2:
					best = {
						"score": 2.8 + area_val * 2.5,
						"cmd": {
							"type": "USE_SKILL",
							"player": player_id,
							"unit_id": unit_id,
							"skill_id": "cmd_scan",
							"target": Contracts.vec_to_arr(target)
						}
					}
					best_score = float(best["score"])
			# Emergency Optical Cloak (4 BW, one-time)
			if not bool(u.get("cmd_cloak_used", false)) and bw >= maxi(1, 4 - disc) and hp <= 4:
				var sc := 3.8 + float(6 - hp) * 0.6
				if sc > best_score:
					best = {
						"score": sc,
						"cmd": {
							"type": "USE_SKILL",
							"player": player_id,
							"unit_id": unit_id,
							"skill_id": "cmd_cloak",
							"target": Contracts.vec_to_arr(pos)
						}
					}

		"AST-01":
			# Siege Mortar: 2 <= d_inf <= 5, 3x3 AoE (4 BW)
			if bw >= maxi(1, 4 - disc):
				for r in range(Contracts.BOARD_SIZE):
					for c in range(Contracts.BOARD_SIZE):
						var center := Vector2i(r, c)
						var dist := _d_inf(pos, center)
						if dist < 2 or dist > 5:
							continue
						var val := belief.get_area_sum(center, 1, 2.0)
						var friendly_hit := _count_own_in_area(center, 1, own_units)
						var sc := val * 6.0 - float(friendly_hit) * 3.0
						if sc > best_score and sc > 1.8:
							best_score = sc
							best = {
								"score": sc,
								"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(center)}
							}

		"AST-02":
			# AP Sniper: orthogonal line piercing attach (3 BW)
			if bw >= maxi(1, 3 - disc):
				var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
				for d in dirs:
					var line_val := belief.get_line_sum(pos, d, 2.4)
					if _line_hits_own_first(pos, d, own_pos_counts):
						continue
					var sc := line_val * 5.2
					if _line_has_confirmed_enemy(pos, d, intel):
						sc += 4.0
					if sc > best_score and sc > (1.5 if is_hard else 1.0):
						best_score = sc
						best = {
							"score": sc,
							"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "dir": Contracts.vec_to_arr(d)}
						}

		"AST-03":
			# Flashbang Breach: d_inf <= 2, 3x3 stun + 1 dmg (3 BW)
			if bw >= maxi(1, 3 - disc):
				for r in range(maxi(0, pos.x - 2), mini(Contracts.BOARD_SIZE, pos.x + 3)):
					for c in range(maxi(0, pos.y - 2), mini(Contracts.BOARD_SIZE, pos.y + 3)):
						var center := Vector2i(r, c)
						var val := belief.get_area_sum(center, 1, 1.8)
						var friendly_hit := _count_own_in_area(center, 1, own_units)
						var sc := val * 5.0 - float(friendly_hit) * 3.5
						if sc > best_score and sc > 1.7:
							best_score = sc
							best = {
								"score": sc,
								"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(center)}
							}

		"DEF-01":
			# Reflect Shield (2 BW)
			if bw >= maxi(1, 2 - disc) and int(u.get("reflect_charges", 0)) <= 0:
				return {
					"score": 2.4,
					"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(pos)}
				}

		"DEF-02":
			# Wideband Jammer Zone (3 BW)
			if bw >= maxi(1, 3 - disc):
				var allies_near := _count_own_in_area(pos, 1, own_units)
				if allies_near >= 2:
					return {
						"score": 1.6 + float(allies_near) * 0.6,
						"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(pos)}
					}

		"DEF-03":
			# APS Intercept Vigilance (3 BW)
			if bw >= maxi(1, 3 - disc) and not bool(u.get("aps_vigilant", false)):
				return {
					"score": 2.7 if is_hard else 2.0,
					"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(pos)}
				}

		"SUP-01":
			# Claymore Mine at d1==1 (2 BW)
			if bw >= maxi(1, 2 - disc):
				var own_mines: Array = snapshot.get("own_mines", [])
				var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
				for d in dirs:
					var cell := pos + d
					if not _in_bounds(cell) or _is_wall(cell) or own_pos_counts.has(cell):
						continue
					if _has_mine_at(cell, own_mines):
						continue
					var sc := 1.4 + belief.get_enemy_prob(cell) * 4.5
					if _is_relay(cell):
						sc += 1.2
					if sc > best_score:
						best_score = sc
						best = {
							"score": sc,
							"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(cell)}
						}

		"SUP-02":
			# Tactical Drone Heal d_inf <= 2 (3 BW)
			if bw >= maxi(1, 3 - disc):
				for ally in own_units:
					if not (ally is Dictionary):
						continue
					var apos := Contracts.arr_to_vec(ally.get("pos", [-1, -1]))
					if _d_inf(pos, apos) > 2:
						continue
					var ast: Dictionary = ally.get("statuses", {})
					if int(ast.get("crippled", 0)) > 0:
						continue
					var ahp := int(ally.get("hp", 1))
					var amax := int(ally.get("max_hp", 2))
					if ahp >= amax and int(ast.get("burn", 0)) <= 0:
						continue
					var sc := 2.8 if str(ally.get("def_id", "")) == "CMD-01" else 1.8
					if sc > best_score:
						best_score = sc
						best = {
							"score": sc,
							"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(apos)}
						}

		"RCN-01":
			# Dual-Band Radio DF (3 BW)
			if bw >= maxi(1, 3 - disc):
				return {
					"score": 2.3 if is_hard else 1.8,
					"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(pos)}
				}

		"RCN-02":
			# SAR Linear Strip Scan row or col (4 BW)
			if bw >= maxi(1, 4 - disc):
				var row_sum := 0.0
				var col_sum := 0.0
				for k in range(Contracts.BOARD_SIZE):
					row_sum += belief.get_combined_score(Vector2i(pos.x, k), 2.0)
					col_sum += belief.get_combined_score(Vector2i(k, pos.y), 2.0)
				var axis := "row" if row_sum >= col_sum else "col"
				var val := maxf(row_sum, col_sum)
				if val > 0.35:
					return {
						"score": 1.6 + val * 3.0,
						"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "axis": axis, "target": Contracts.vec_to_arr(pos)}
					}

		"RCN-03":
			# EM Tag d_inf <= 3 (2 BW)
			if bw >= maxi(1, 2 - disc):
				for r in range(maxi(0, pos.x - 3), mini(Contracts.BOARD_SIZE, pos.x + 4)):
					for c in range(maxi(0, pos.y - 3), mini(Contracts.BOARD_SIZE, pos.y + 4)):
						var cell := Vector2i(r, c)
						if _is_wall(cell) or own_pos_counts.has(cell):
							continue
						var p := belief.get_combined_score(cell, 2.0)
						var sc := p * 4.2
						if _is_tile_confirmed_enemy(cell, intel):
							sc += 3.0
						if sc > best_score and sc > 1.3:
							best_score = sc
							best = {
								"score": sc,
								"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(cell)}
							}

		"AST-04":
			# Shadow Blink Strike: d_inf 1..3, 2 dmg & return (4 BW)
			if bw >= maxi(1, 4 - disc):
				for r in range(maxi(0, pos.x - 3), mini(Contracts.BOARD_SIZE, pos.x + 4)):
					for c in range(maxi(0, pos.y - 3), mini(Contracts.BOARD_SIZE, pos.y + 4)):
						var cell := Vector2i(r, c)
						if cell == pos or _is_wall(cell) or own_pos_counts.has(cell):
							continue
						var sc := belief.get_combined_score(cell, 2.2) * 5.0
						if _is_tile_confirmed_enemy(cell, intel):
							sc += 4.5
						if sc > best_score and sc > 2.2:
							best_score = sc
							best = {
								"score": sc,
								"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(cell)}
							}

		"DEF-04":
			# Shockwave Ram: d_inf <= 2 AoE 1 dmg + knockback + 1 shield (4 BW)
			if bw >= maxi(1, 4 - disc):
				var val := belief.get_area_sum(pos, 2, 1.8)
				var friendly_hit := maxi(0, _count_own_in_area(pos, 2, own_units) - 1)
				var sc := val * 4.5 - float(friendly_hit) * 2.5
				if sc > 1.8:
					return {
						"score": sc,
						"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(pos)}
					}

		"SUP-04":
			# Tactical Extraction: reposition toward relay/center (5 BW)
			if bw >= maxi(1, 5 - disc) and int(snapshot.get("round", 1)) >= 2:
				var best_dest := Vector2i(3, 3) if player_id == 0 else Vector2i(4, 4)
				if not _is_wall(best_dest) and not own_pos_counts.has(best_dest) and _d_inf(pos, best_dest) >= 3:
					return {
						"score": 1.6,
						"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(best_dest)}
					}

		"RCN-04":
			# High-Altitude Recon & Jam Sweep: d_inf <= 4, 3x3 ping+mark + center jam (4 BW)
			if bw >= maxi(1, 4 - disc):
				for r in range(maxi(0, pos.x - 4), mini(Contracts.BOARD_SIZE, pos.x + 5)):
					for c in range(maxi(0, pos.y - 4), mini(Contracts.BOARD_SIZE, pos.y + 5)):
						var center := Vector2i(r, c)
						var val := belief.get_area_sum(center, 1, 2.0)
						var sc := val * 4.5
						if _is_tile_confirmed_enemy(center, intel):
							sc += 2.2
						if sc > best_score and sc > 1.6:
							best_score = sc
							best = {
								"score": sc,
								"cmd": {"type": "USE_SKILL", "player": player_id, "unit_id": unit_id, "target": Contracts.vec_to_arr(center)}
							}

	return best


func _score_card(card_id: String, snapshot: Dictionary, bw: int, own_units: Array, is_hard: bool) -> Dictionary:
	var cost := _get_card_cost(card_id)
	if bw < cost:
		return {}
	var cmd_pos := _find_own_commander_pos(own_units)
	var peak := belief.get_peak_cell(2.2)

	match card_id:
		"CRD-10":
			# Encrypted BW Overclock (0 BW -> +3 BW)
			if bw <= 6:
				return {
					"score": 3.5 if is_hard else 2.6,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(cmd_pos)}
				}
		"CRD-04":
			# Emergency Medkit (3 BW)
			for u in own_units:
				if not (u is Dictionary):
					continue
				var hp := int(u.get("hp", 1))
				var max_hp := int(u.get("max_hp", 2))
				var st: Dictionary = u.get("statuses", {})
				var bad := int(st.get("stunned", 0)) > 0 or int(st.get("burn", 0)) > 0 or int(st.get("crippled", 0)) > 0 or int(st.get("jammed", 0)) > 0
				if hp < max_hp or bad:
					var is_cmd := str(u.get("def_id", "")) == "CMD-01"
					if is_cmd or hp <= 1 or bad:
						return {
							"score": 4.2 if is_cmd else 2.1,
							"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": u.get("pos", [0, 0])}
						}
		"CRD-09":
			# Fragmentation Armor (3 BW -> +2 Shield)
			if cmd_pos.x >= 0:
				return {
					"score": 2.4 if int(snapshot.get("round", 1)) >= 2 else 1.2,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(cmd_pos)}
				}
		"CRD-05":
			# Precision Airspace Scan (4 BW, 3x3)
			var val := belief.get_area_sum(peak, 1, 2.0)
			if val > 0.4:
				return {
					"score": 2.2 + val * 3.0,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(peak)}
				}
		"CRD-07":
			# HE Cluster Airstrike (5 BW, 2x2)
			var best_tl := Vector2i(0, 0)
			var best_val := 0.0
			for r in range(Contracts.BOARD_SIZE - 1):
				for c in range(Contracts.BOARD_SIZE - 1):
					var tl := Vector2i(r, c)
					var s := belief.get_2x2_sum(tl, 2.4)
					if _count_own_in_2x2(tl, own_units) > 0:
						s -= 1.0
					if s > best_val:
						best_val = s
						best_tl = tl
			if best_val > 0.35:
				return {
					"score": 2.0 + best_val * 4.5,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(best_tl)}
				}
		"CRD-03":
			# Global Frequency Silence (3 BW)
			if int(snapshot.get("round", 1)) >= 3:
				return {
					"score": 2.2 if is_hard else 1.5,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id}
				}
		"CRD-06":
			# EMP Pulse (4 BW, 3x3)
			var val := belief.get_area_sum(peak, 1, 1.5)
			if val > 0.45 and _count_own_in_area(peak, 1, own_units) == 0:
				return {
					"score": 1.8 + val * 2.5,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(peak)}
				}
		"CRD-02":
			# Smoke Screen (2 BW, 3x3)
			if cmd_pos.x >= 0 and int(snapshot.get("round", 1)) >= 2:
				return {
					"score": 1.4,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(cmd_pos)}
				}
		"CRD-01":
			# Acoustic Decoy (2 BW)
			var decoy_pos := Vector2i(rng.randi_range(2, 5), rng.randi_range(1, 6))
			if not _is_wall(decoy_pos):
				return {
					"score": 1.1,
					"cmd": {"type": "PLAY_CARD", "player": player_id, "card_id": card_id, "target": Contracts.vec_to_arr(decoy_pos)}
				}
	return {}


func _get_card_cost(card_id: String) -> int:
	if _cards_db.has(card_id):
		return int(_cards_db[card_id].get("bw_cost", 3))
	match card_id:
		"CRD-01", "CRD-02":
			return 2
		"CRD-03", "CRD-04", "CRD-08", "CRD-09":
			return 3
		"CRD-05", "CRD-06":
			return 4
		"CRD-07":
			return 5
		"CRD-10":
			return 0
	return 3


func _unit_has_attach(def_id: String) -> bool:
	return def_id == "REG-03" or def_id.begins_with("DEF-")


func _get_move_candidates(def_id: String, pos: Vector2i, max_dist_override: int = 0) -> Array[Vector2i]:
	var pat := Contracts.MovePattern.CROSS_4
	match def_id:
		"CMD-01", "RCN-01", "RCN-04":
			pat = Contracts.MovePattern.ORTH_DIAG_1_2
		"REG-02":
			pat = Contracts.MovePattern.DIAG_1
		"REG-04", "AST-03", "DEF-02", "SUP-03":
			pat = Contracts.MovePattern.ORTH_1_2
		"SUP-02", "SUP-04", "RCN-03":
			pat = Contracts.MovePattern.AROUND_8
		"DEF-03":
			pat = Contracts.MovePattern.ORTH_1
		"AST-04":
			pat = Contracts.MovePattern.KNIGHT_L
		_:
			pat = Contracts.MovePattern.CROSS_4

	if pat == Contracts.MovePattern.KNIGHT_L:
		var kout: Array[Vector2i] = []
		if max_dist_override == 1:
			var k_adj: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]
			for d in k_adj:
				var dest1: Vector2i = pos + d
				if _in_bounds(dest1) and not _is_wall(dest1):
					kout.append(dest1)
			return kout
		var k_offs: Array[Vector2i] = [Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(-1, 2), Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1)]
		for koff in k_offs:
			var kdest: Vector2i = pos + koff
			if _in_bounds(kdest) and not _is_wall(kdest):
				kout.append(kdest)
		return kout

	var out: Array[Vector2i] = []
	var max_d := 2 if (pat == Contracts.MovePattern.ORTH_1_2 or pat == Contracts.MovePattern.ORTH_DIAG_1_2) else 1
	if max_dist_override > 0:
		max_d = mini(max_d, max_dist_override)

	var dirs: Array[Vector2i] = []
	match pat:
		Contracts.MovePattern.CROSS_4, Contracts.MovePattern.ORTH_1, Contracts.MovePattern.ORTH_1_2:
			dirs = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
		Contracts.MovePattern.DIAG_1:
			dirs = [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)]
		Contracts.MovePattern.AROUND_8, Contracts.MovePattern.ORTH_DIAG_1_2:
			dirs = [
				Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
				Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)
			]

	for d in dirs:
		for step in range(1, max_d + 1):
			var dest := pos + d * step
			if not _in_bounds(dest) or _is_wall(dest):
				break
			out.append(dest)
	return out


func _get_around_8(pos: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			if dr == 0 and dc == 0:
				continue
			var v := Vector2i(pos.x + dr, pos.y + dc)
			if _in_bounds(v):
				out.append(v)
	return out


func _is_tile_confirmed_enemy(pos: Vector2i, intel: Dictionary) -> bool:
	for pg in intel.get("pings", []):
		if pg is Dictionary and Contracts.arr_to_vec(pg.get("pos", [-1, -1])) == pos:
			return true
	for tr in intel.get("tracked", []):
		if tr is Dictionary and Contracts.arr_to_vec(tr.get("pos", [-1, -1])) == pos:
			return true
	for id_e in intel.get("identified", []):
		if id_e is Dictionary and Contracts.arr_to_vec(id_e.get("pos", [-1, -1])) == pos:
			return true
	return false


func _is_tile_identified_commander(pos: Vector2i, intel: Dictionary) -> bool:
	for id_e in intel.get("identified", []):
		if id_e is Dictionary and Contracts.arr_to_vec(id_e.get("pos", [-1, -1])) == pos:
			for eu in id_e.get("units", []):
				if eu is Dictionary and str(eu.get("def_id", "")) == "CMD-01":
					return true
	return false


func _line_hits_own_first(origin: Vector2i, dir: Vector2i, own_pos_counts: Dictionary) -> bool:
	var cur := origin + dir
	while _in_bounds(cur):
		if _is_wall(cur):
			return false
		if own_pos_counts.has(cur):
			return true
		cur += dir
	return false


func _line_has_confirmed_enemy(origin: Vector2i, dir: Vector2i, intel: Dictionary) -> bool:
	var cur := origin + dir
	while _in_bounds(cur):
		if _is_wall(cur):
			return false
		if _is_tile_confirmed_enemy(cur, intel):
			return true
		cur += dir
	return false


func _find_own_commander_pos(own_units: Array) -> Vector2i:
	for u in own_units:
		if u is Dictionary and str(u.get("def_id", "")) == "CMD-01":
			return Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	return Vector2i(-1, -1)


func _count_own_in_area(center: Vector2i, radius: int, own_units: Array) -> int:
	var c := 0
	for u in own_units:
		if u is Dictionary:
			var p := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
			if _d_inf(p, center) <= radius:
				c += 1
	return c


func _count_own_in_2x2(tl: Vector2i, own_units: Array) -> int:
	var c := 0
	for u in own_units:
		if u is Dictionary:
			var p := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
			if p.x >= tl.x and p.x <= tl.x + 1 and p.y >= tl.y and p.y <= tl.y + 1:
				c += 1
	return c


func _has_mine_at(pos: Vector2i, own_mines: Array) -> bool:
	for m in own_mines:
		if Contracts.arr_to_vec(m) == pos:
			return true
	return false


func _in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < Contracts.BOARD_SIZE and p.y >= 0 and p.y < Contracts.BOARD_SIZE


func _is_wall(p: Vector2i) -> bool:
	for w in Contracts.WALL_CELLS:
		if w == p:
			return true
	return false


func _is_relay(p: Vector2i) -> bool:
	for r in Contracts.RELAY_CELLS:
		if r == p:
			return true
	return false


func _in_shrink_zone(p: Vector2i, shrink_phase: int) -> bool:
	if shrink_phase <= 0:
		return false
	var margin := 1 if shrink_phase == 1 else 2
	return p.x < margin or p.x >= Contracts.BOARD_SIZE - margin or p.y < margin or p.y >= Contracts.BOARD_SIZE - margin


func _d1(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _d_inf(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
