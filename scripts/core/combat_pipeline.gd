class_name CombatPipeline
extends RefCounted

# Returns Dictionary:
# { "cue": int (Contracts.AudioCue), "layered_shield_tail": bool }
static func new_cue_tracker() -> Dictionary:
	return {
		"cue": Contracts.AudioCue.EMPTY_WHIFF,
		"layered_shield_tail": false
	}

static func record_cue(tracker: Dictionary, cue: int, shield_broke: bool = false, killed: bool = false) -> void:
	var cur_cue := int(tracker.get("cue", Contracts.AudioCue.EMPTY_WHIFF))
	var cur_prio := int(Contracts.AUDIO_PRIORITY.get(cur_cue, -1))
	var new_prio := int(Contracts.AUDIO_PRIORITY.get(cue, -1))
	if new_prio > cur_prio:
		tracker["cue"] = cue
	if shield_broke and killed:
		tracker["cue"] = Contracts.AudioCue.KILL_STATIC
		tracker["layered_shield_tail"] = true
	elif int(tracker["cue"]) == Contracts.AudioCue.KILL_STATIC and shield_broke:
		tracker["layered_shield_tail"] = true

# Persistent 5x5 APS Umbrella (DEF-03): all allied units within d_inf <= 2 of an active DEF-03
# are immune to ALL ranged skill and tactical-card damage (mortar, sniper, flashbang, siphon, airstrike, orbital rod).
# Melee/CQB (basic attack, AST-04 Shadow Blink, DEF-04 Shock Ram, mines, burn, shrink) bypasses APS.
static func is_protected_by_aps_umbrella(state: Dictionary, target: Dictionary) -> Dictionary:
	if target.is_empty() or int(target.get("hp", 0)) <= 0:
		return {}
	var t_owner := int(target.get("owner", 0))
	var t_pos: Vector2i = target.get("pos", Vector2i(-99, -99))
	var units: Dictionary = state.get("units", {})
	for uid in units.keys():
		var u: Dictionary = units[uid]
		if int(u.get("hp", 0)) <= 0 or int(u.get("owner", -1)) != t_owner:
			continue
		if str(u.get("def_id", "")) != "DEF-03":
			continue
		if not bool(u.get("aps_vigilant", false)):
			continue
		if BoardGeo.d_inf(t_pos, u.get("pos", Vector2i(-99, -99))) <= 2:
			return u
	return {}

# Stage 1 (Legacy signature retained for compatibility; ranged immunity is now enforced per-target in apply_hit_to_unit).
static func check_aps_intercept(
	_state: Dictionary,
	_caster_owner: int,
	_caster_unit_id: String,
	_cells: Array[Vector2i],
	_center: Vector2i,
	_is_tactical_card: bool,
	_events: Array
) -> Dictionary:
	return {}

static func find_commander(state: Dictionary, owner: int) -> Dictionary:
	var units: Dictionary = state.get("units", {})
	for uid in units.keys():
		var u: Dictionary = units[uid]
		if int(u.get("owner", -1)) == owner and str(u.get("def_id", "")) == "CMD-01" and int(u.get("hp", 0)) > 0:
			return u
	return {}

# Stage 2: Resolve single-target redirect (attached unit absorbs non-piercing single-target).
static func resolve_single_target_unit(state: Dictionary, pos: Vector2i, target_owner: int, pierce_attach: bool) -> Dictionary:
	var occupants := IntelManager.get_units_at(state, pos, target_owner)
	if occupants.is_empty():
		return {}
	if occupants.size() == 1:
		return occupants[0]
	var host: Dictionary = occupants[0]
	var attached: Dictionary = occupants[1]
	for u in occupants:
		if str(u.get("attached_to", "")) != "":
			attached = u
		else:
			host = u
	return host if pierce_attach else attached

# Stages 3-6: Apply damage/effects to a single resolved target unit.
static func apply_hit_to_unit(
	state: Dictionary,
	target: Dictionary,
	base_damage: int,
	attacker_owner: int,
	attacker_unit_id: String,
	source_kind: String, # "basic" | "melee_skill" | "ranged_skill" | "he_mortar" | "mine" | "card" | "airstrike" | "burn" | "shrink" | "reflect"
	is_true_damage: bool,
	apply_burn: bool,
	apply_stun: bool,
	apply_jam: bool,
	cue_tracker: Dictionary,
	events: Array,
	draw_callback: Callable
) -> Dictionary:
	var result := {
		"damage_dealt": 0,
		"shield_broke": false,
		"killed": false,
		"marked_triggered": false,
		"crippled_applied": false,
		"reflected": false,
		"aps_blocked": false
	}
	if target.is_empty() or int(target.get("hp", 0)) <= 0:
		return result
	var target_owner := int(target.get("owner", 0))
	var dmg := base_damage
	var is_unit_attack := (source_kind in ["basic", "skill", "melee_skill", "ranged_skill", "he_mortar"])
	var is_ranged_source := (source_kind in ["he_mortar", "ranged_skill", "airstrike", "card"])
	var units: Dictionary = state.get("units", {})
	var attacker_unit: Dictionary = units.get(attacker_unit_id, {})

	# Stage 2.5: DEF-03 5x5 Active APS Umbrella blocks ALL ranged skill & tactical-card damage!
	if is_ranged_source and attacker_owner != target_owner and (dmg > 0 or apply_burn or apply_stun or apply_jam):
		var aps_turret := is_protected_by_aps_umbrella(state, target)
		if not aps_turret.is_empty():
			result["aps_blocked"] = true
			record_cue(cue_tracker, Contracts.AudioCue.APS_INTERCEPT, false, false)
			events.append({
				"type": "APS_INTERCEPT",
				"observer": -1,
				"defender": target_owner,
				"attacker": attacker_owner,
				"turret_pos": Contracts.vec_to_arr(aps_turret["pos"]),
				"target_center": Contracts.vec_to_arr(target["pos"]),
				"audio_cue": Contracts.AudioCue.APS_INTERCEPT
			})
			return result

	# Stage 3: Marked (+1 dmg & consume) ONLY for enemy unit basic attack or damaging skill
	if is_unit_attack and attacker_owner != target_owner and dmg > 0:
		if IntelManager.consume_mark(attacker_owner, target):
			dmg += 1
			result["marked_triggered"] = true
			if not attacker_unit.is_empty():
				var adef: Dictionary = state.get("unit_defs", {}).get(str(attacker_unit.get("def_id", "")), {})
				if str(adef.get("division", "")) == "ASSAULT":
					target["statuses"]["crippled"] = true
					result["crippled_applied"] = true

	# Status applications before/alongside damage
	if apply_burn:
		target["statuses"]["burn"] = maxi(int(target["statuses"].get("burn", 0)), 1)
		target["statuses"]["burn_applied_turn"] = int(state.get("turn_counter", 0))
	if apply_stun:
		target["statuses"]["stunned"] = true
	if apply_jam:
		target["statuses"]["jammed"] = true

	# Stage 3.5: Chrono-Anchor Shield (DEF-05) negates incoming enemy hit & rewinds ally to prev_pos with cloak
	if attacker_owner != target_owner and dmg > 0 and int(target.get("chrono_shield_turns", 0)) > 0:
		target["chrono_shield_turns"] = 0
		var old_pos: Vector2i = target.get("pos", Vector2i(0, 0))
		var prev_pos: Vector2i = target.get("prev_pos", old_pos)
		if prev_pos != old_pos and BoardGeo.in_bounds(prev_pos) and not BoardGeo.is_wall(prev_pos):
			if IntelManager.get_units_at(state, prev_pos, target_owner).is_empty():
				var host_id := str(target.get("attached_to", ""))
				if host_id != "" and units.has(host_id):
					units[host_id]["attached_unit"] = ""
				target["attached_to"] = ""
				var att_id := str(target.get("attached_unit", ""))
				if att_id != "" and units.has(att_id):
					units[att_id]["attached_to"] = ""
				target["attached_unit"] = ""
				target["pos"] = prev_pos
		target["statuses"]["cloak_turns"] = maxi(int(target["statuses"].get("cloak_turns", 0)), 1)
		IntelManager.clear_enemy_intel_for_unit(state, target)
		record_cue(cue_tracker, Contracts.AudioCue.SHIELD_SHATTER, true, false)
		result["shield_broke"] = true
		events.append({
			"type": "UNIT_MOVED",
			"observer": -1,
			"owner": target_owner,
			"unit_id": str(target["id"]),
			"from": Contracts.vec_to_arr(old_pos),
			"to": Contracts.vec_to_arr(target["pos"]),
			"collided": false
		})
		return result

	# Stage 4: Shield absorb (non-true dmg) + Reflect Shield
	var shield_before := int(target.get("shield", 0))
	var hp_dmg := dmg
	var shield_broke := false
	if not is_true_damage and shield_before > 0 and hp_dmg > 0:
		var absorbed := mini(shield_before, hp_dmg)
		target["shield"] = shield_before - absorbed
		hp_dmg -= absorbed
		if int(target["shield"]) <= 0:
			shield_broke = true
			result["shield_broke"] = true

	if hp_dmg > 0:
		target["hp"] = int(target["hp"]) - hp_dmg
		result["damage_dealt"] = hp_dmg

	var killed := int(target.get("hp", 0)) <= 0
	result["killed"] = killed

	# Record blind-fire audio cue
	if attacker_owner != target_owner and dmg > 0:
		if killed:
			record_cue(cue_tracker, Contracts.AudioCue.KILL_STATIC, shield_broke, true)
		elif shield_broke:
			record_cue(cue_tracker, Contracts.AudioCue.SHIELD_SHATTER, true, false)
		else:
			record_cue(cue_tracker, Contracts.AudioCue.ENEMY_THUD, false, false)

	events.append({
		"type": "UNIT_HIT",
		"observer": -1,
		"attacker": attacker_owner,
		"target_owner": target_owner,
		"target_id": str(target["id"]),
		"target_def_id": str(target["def_id"]),
		"pos": Contracts.vec_to_arr(target["pos"]),
		"dmg": hp_dmg,
		"shield_broke": shield_broke,
		"killed": killed,
		"source_kind": source_kind,
		"true_damage": is_true_damage
	})

	# Reflect Shield: triggers ONLY on enemy unit basic/skill, non-true damage
	if is_unit_attack and not is_true_damage and attacker_owner != target_owner and dmg > 0:
		if int(target.get("reflect_charges", 0)) > 0:
			target["reflect_charges"] = int(target["reflect_charges"]) - 1
			result["reflected"] = true
			if not attacker_unit.is_empty() and int(attacker_unit.get("hp", 0)) > 0:
				IntelManager.add_ping(state, target_owner, attacker_unit["pos"], 1, false, 1, events)
				var ref_tracker := new_cue_tracker()
				apply_hit_to_unit(
					state,
					attacker_unit,
					1,
					target_owner,
					str(target["id"]),
					"reflect",
					false,
					false,
					false,
					false,
					ref_tracker,
					events,
					draw_callback
				)

	# Stage 5: Death, Wreckage, Kill Draw
	if killed:
		remove_dead_unit(state, target, attacker_owner, events, draw_callback)

	# Stage 6: Immediate Commander death check
	check_commander_win(state, events)
	return result

static func remove_dead_unit(state: Dictionary, unit: Dictionary, killer_owner: int, events: Array, draw_callback: Callable) -> void:
	var uid := str(unit.get("id", ""))
	var owner := int(unit.get("owner", 0))
	var pos: Vector2i = unit.get("pos", Vector2i(-1, -1))
	var units: Dictionary = state.get("units", {})
	if not units.has(uid):
		return
	# Detach partner cleanly
	var host_id := str(unit.get("attached_to", ""))
	if host_id != "" and units.has(host_id):
		units[host_id]["attached_unit"] = ""
	var att_id := str(unit.get("attached_unit", ""))
	if att_id != "" and units.has(att_id):
		units[att_id]["attached_to"] = ""
	unit["attached_to"] = ""
	unit["attached_unit"] = ""
	IntelManager.remove_tracked_for_unit(state, unit)
	IntelManager.add_wreckage(state, pos)
	events.append({
		"type": "UNIT_KILLED",
		"observer": -1,
		"owner": owner,
		"killer": killer_owner,
		"unit_id": uid,
		"def_id": str(unit.get("def_id", "")),
		"pos": Contracts.vec_to_arr(pos)
	})
	units.erase(uid)
	if killer_owner >= 0 and killer_owner < 2 and killer_owner != owner:
		state["players"][killer_owner]["kills"] = int(state["players"][killer_owner].get("kills", 0)) + 1
		if draw_callback.is_valid():
			draw_callback.call(killer_owner, 1, events)

# Resolve AoE with mine chain detonation queue (prevents infinite recursion by removing mine FIRST)
static func resolve_aoe_events(
	state: Dictionary,
	initial_cells: Array[Vector2i],
	base_damage: int,
	attacker_owner: int,
	attacker_unit_id: String,
	source_kind: String,
	enemy_only_damage: bool,
	apply_burn: bool,
	apply_stun: bool,
	apply_jam: bool,
	ping_victims: bool,
	cue_tracker: Dictionary,
	events: Array,
	draw_callback: Callable,
	burn_only_if_spotted: bool = false
) -> Dictionary:
	var queue: Array[Dictionary] = [{
		"cells": initial_cells,
		"dmg": base_damage,
		"owner": attacker_owner,
		"unit_id": attacker_unit_id,
		"source_kind": source_kind,
		"enemy_only_damage": enemy_only_damage,
		"burn": apply_burn,
		"burn_spotted_only": burn_only_if_spotted,
		"stun": apply_stun,
		"jam": apply_jam,
		"ping": ping_victims
	}]
	var enemy_hit_count := 0
	var enemy_cmd_grazed := false
	while not queue.is_empty():
		var ev: Dictionary = queue.pop_front()
		var cells: Array = ev["cells"]
		var ev_owner := int(ev["owner"])
		var ev_source := str(ev["source_kind"])
		# Check graze against enemy Commander (d_inf == 1 from any AoE cell without killing it)
		var e_cmd := find_commander(state, 1 - ev_owner)
		var e_cmd_pos: Vector2i = e_cmd.get("pos", Vector2i(-99, -99)) if not e_cmd.is_empty() else Vector2i(-99, -99)
		var e_cmd_alive_before := not e_cmd.is_empty()
		# Check mines first and queue chain detonation (EMP destroys mines without detonating)
		if ev_source != "emp_card":
			var mines: Array = state.get("mines", [])
			var remaining_mines: Array = []
			for m in mines:
				var mpos: Vector2i = m["pos"]
				if cells.has(mpos):
					events.append({
						"type": "MINE_DETONATE",
						"observer": -1,
						"owner": int(m["owner"]),
						"pos": Contracts.vec_to_arr(mpos),
						"chain": true,
						"audio_cue": Contracts.AudioCue.MINE_DETONATE
					})
					queue.append({
						"cells": BoardGeo.get_area_3x3(mpos),
						"dmg": 1,
						"owner": int(m["owner"]),
						"unit_id": str(m.get("creator_id", "")),
						"source_kind": "mine",
						"enemy_only_damage": false,
						"burn": false,
						"burn_spotted_only": false,
						"stun": false,
						"jam": false,
						"ping": true
					})
				else:
					remaining_mines.append(m)
			state["mines"] = remaining_mines
		# Apply independently to every unit in cells (both Host and Attached)
		var targets: Array[Dictionary] = []
		for cell in cells:
			var here := IntelManager.get_units_at(state, cell)
			for u in here:
				targets.append(u)
		for t in targets:
			if int(t.get("hp", 0)) <= 0:
				continue
			var t_owner := int(t.get("owner", 0))
			var dmg := int(ev["dmg"])
			if bool(ev["enemy_only_damage"]) and t_owner == ev_owner:
				dmg = 0
			var should_burn := bool(ev["burn"])
			if should_burn and bool(ev.get("burn_spotted_only", false)):
				should_burn = (t_owner != ev_owner) and IntelManager.has_spot_intel_at(state, ev_owner, t["pos"])
			var hres := apply_hit_to_unit(
				state,
				t,
				dmg,
				ev_owner,
				str(ev["unit_id"]),
				ev_source,
				false,
				should_burn,
				bool(ev["stun"]),
				bool(ev["jam"]),
				cue_tracker,
				events,
				draw_callback
			)
			if t_owner != ev_owner and dmg > 0 and not bool(hres.get("aps_blocked", false)):
				enemy_hit_count += 1
			if bool(ev["ping"]) and t_owner != ev_owner and not bool(hres.get("aps_blocked", false)):
				IntelManager.add_ping(state, ev_owner, t["pos"], 1, false, 1, events)
		# Check if enemy commander was grazed (within d_inf==1 of any cell and survived)
		if e_cmd_alive_before and ev_source in ["he_mortar", "airstrike"]:
			var e_cmd_after := find_commander(state, 1 - ev_owner)
			if not e_cmd_after.is_empty():
				for cell in cells:
					if BoardGeo.d_inf(cell, e_cmd_pos) == 1:
						enemy_cmd_grazed = true
						break
	if enemy_cmd_grazed:
		events.append({
			"type": "GRAZE",
			"observer": -1,
			"graze": true,
			"pos": Contracts.vec_to_arr(find_commander(state, 1 - attacker_owner).get("pos", Vector2i(-1, -1))),
			"audio_cue": Contracts.AudioCue.GRAZE_HEARTBEAT
		})
	return {
		"enemy_hit_count": enemy_hit_count,
		"graze": enemy_cmd_grazed
	}

static func check_commander_win(state: Dictionary, events: Array) -> void:
	if int(state.get("winner", -1)) != -1:
		return
	var p1_cmd := find_commander(state, 0)
	var p2_cmd := find_commander(state, 1)
	var p1_alive := not p1_cmd.is_empty()
	var p2_alive := not p2_cmd.is_empty()
	if p1_alive and p2_alive:
		return
	if p1_alive and not p2_alive:
		state["winner"] = 0
		state["win_reason"] = "COMMANDER_KILLED"
	elif p2_alive and not p1_alive:
		state["winner"] = 1
		state["win_reason"] = "COMMANDER_KILLED"
	else:
		# Simultaneous Commander kill tiebreak: total living unit HP -> Draw
		var hp0 := get_total_unit_hp(state, 0)
		var hp1 := get_total_unit_hp(state, 1)
		if hp0 > hp1:
			state["winner"] = 0
			state["win_reason"] = "SIMUL_TOTAL_HP"
		elif hp1 > hp0:
			state["winner"] = 1
			state["win_reason"] = "SIMUL_TOTAL_HP"
		else:
			state["winner"] = 2
			state["win_reason"] = "DRAW"
	state["phase"] = Contracts.Phase.GAME_OVER
	events.append({
		"type": "GAME_OVER",
		"observer": -1,
		"winner": int(state["winner"]),
		"win_reason": str(state["win_reason"])
	})

static func resolve_r18_tiebreak(state: Dictionary, events: Array) -> void:
	if int(state.get("winner", -1)) != -1:
		return
	var c0 := find_commander(state, 0)
	var c1 := find_commander(state, 1)
	var chp0 := int(c0.get("hp", 0)) if not c0.is_empty() else 0
	var chp1 := int(c1.get("hp", 0)) if not c1.is_empty() else 0
	if chp0 > chp1:
		state["winner"] = 0
		state["win_reason"] = "R18_COMMANDER_HP"
	elif chp1 > chp0:
		state["winner"] = 1
		state["win_reason"] = "R18_COMMANDER_HP"
	else:
		var thp0 := get_total_unit_hp(state, 0)
		var thp1 := get_total_unit_hp(state, 1)
		if thp0 > thp1:
			state["winner"] = 0
			state["win_reason"] = "R18_TOTAL_HP"
		elif thp1 > thp0:
			state["winner"] = 1
			state["win_reason"] = "R18_TOTAL_HP"
		else:
			var k0 := int(state["players"][0].get("kills", 0))
			var k1 := int(state["players"][1].get("kills", 0))
			if k0 > k1:
				state["winner"] = 0
				state["win_reason"] = "R18_KILLS"
			elif k1 > k0:
				state["winner"] = 1
				state["win_reason"] = "R18_KILLS"
			else:
				state["winner"] = 2
				state["win_reason"] = "DRAW"
	state["phase"] = Contracts.Phase.GAME_OVER
	events.append({
		"type": "GAME_OVER",
		"observer": -1,
		"winner": int(state["winner"]),
		"win_reason": str(state["win_reason"])
	})

static func get_total_unit_hp(state: Dictionary, owner: int) -> int:
	var total := 0
	var units: Dictionary = state.get("units", {})
	for uid in units.keys():
		var u: Dictionary = units[uid]
		if int(u.get("owner", -1)) == owner and int(u.get("hp", 0)) > 0:
			total += int(u["hp"])
	return total
