class_name FogFilter
extends RefCounted

# Hard zero-leak serializer producing ClientViewSnapshot conforming to Contracts.
# view_mode: Contracts.ViewMode.P1_FOG (0), P2_FOG (1), GOD_VIEW (2)
static func build_client_snapshot(state: Dictionary, view_mode: int) -> Dictionary:
	var is_god := (view_mode == Contracts.ViewMode.GOD_VIEW)
	var obs := 0 if view_mode == Contracts.ViewMode.P1_FOG else 1
	var players: Array = state.get("players", [])
	var p: Dictionary = players[obs] if obs < players.size() else {}
	var enemy := 1 - obs
	var round_num := int(state.get("round", 1))

	var relays_out: Array = []
	for rpos in Contracts.RELAY_CELLS:
		var rkey := "%d,%d" % [rpos.x, rpos.y]
		var r_entry := {
			"pos": Contracts.vec_to_arr(rpos),
			"my_streak": int(p.get("relay_streaks", {}).get(rkey, 0)),
			"enemy_streak_hidden": not is_god
		}
		if is_god:
			r_entry["p1_streak"] = int(players[0].get("relay_streaks", {}).get(rkey, 0))
			r_entry["p2_streak"] = int(players[1].get("relay_streaks", {}).get(rkey, 0))
		relays_out.append(r_entry)

	var own_units: Array = []
	var enemy_alive_count := 0
	var god_all_units: Array = []
	var units: Dictionary = state.get("units", {})
	for uid in units.keys():
		var u: Dictionary = units[uid]
		if int(u.get("hp", 0)) <= 0:
			continue
		var u_owner := int(u.get("owner", 0))
		if is_god:
			god_all_units.append(_serialize_unit(u, true))
		if u_owner == obs:
			own_units.append(_serialize_unit(u, false))
		else:
			enemy_alive_count += 1

	var own_mines: Array = []
	var god_mines: Array = []
	for m in state.get("mines", []):
		var m_owner := int(m.get("owner", 0))
		var marr := Contracts.vec_to_arr(m["pos"])
		if m_owner == obs:
			own_mines.append(marr)
		if is_god:
			god_mines.append({ "owner": m_owner, "pos": marr })

	var zones_out: Array = []
	for z in state.get("zones", []):
		var ztype := str(z.get("type", ""))
		var zowner := int(z.get("owner", 0))
		if not is_god and ztype == "jammer" and zowner != obs:
			continue
		zones_out.append({
			"type": ztype,
			"center": Contracts.vec_to_arr(z["center"]),
			"owner": zowner,
			"turns_left": int(z.get("turns_left", 0))
		})

	var intel_out := _serialize_intel(p.get("intel", IntelManager.create_empty_intel()))

	var hand_copy: Array = []
	for c in p.get("hand", []):
		hand_copy.append(str(c))

	var rifts_out: Array = []
	for rf in state.get("rifts", []):
		rifts_out.append({
			"a": Contracts.vec_to_arr(rf["a"]),
			"b": Contracts.vec_to_arr(rf["b"]),
			"owner": int(rf.get("owner", 0)),
			"turns_left": int(rf.get("turns_left", 0))
		})

	var tw_out: Array = []
	for tw in state.get("temp_walls", []):
		var cells_arr: Array = []
		for tc in tw.get("cells", []):
			cells_arr.append(Contracts.vec_to_arr(tc))
		tw_out.append({
			"cells": cells_arr,
			"owner": int(tw.get("owner", 0)),
			"turns_left": int(tw.get("turns_left", 0))
		})

	var snap := {
		"match_id": str(state.get("match_id", "")),
		"observer": view_mode,
		"phase": int(state.get("phase", Contracts.Phase.DRAFT)),
		"round": round_num,
		"active_player": int(state.get("active_player", 0)),
		"shrink_phase": BoardGeo.get_shrink_phase(round_num),
		"bw": int(p.get("bw", 0)),
		"enemy_bw_known": is_god,
		"hand": hand_copy,
		"deck_count": p.get("deck", []).size(),
		"discard_count": p.get("discard", []).size(),
		"card_played_this_turn": bool(p.get("card_played_this_turn", false)),
		"timer_enabled": bool(state.get("timer_enabled", false)),
		"turn_time_left": float(state.get("turn_time_left", Contracts.TURN_TIME_LIMIT_SEC)),
		"global_silence_active": int(p.get("global_silence", 0)) > 0,
		"relays": relays_out,
		"own_units": own_units,
		"own_mines": own_mines,
		"zones": zones_out,
		"rifts": rifts_out,
		"temp_walls": tw_out,
		"intel": intel_out,
		"enemy_alive_count": enemy_alive_count,
		"pending_airstrike_alert": bool(state.get("pending_airstrike_alert", [false, false])[obs]),
		"winner": int(state.get("winner", -1)),
		"win_reason": str(state.get("win_reason", ""))
	}

	if is_god:
		snap["all_units"] = god_all_units
		snap["all_mines"] = god_mines
		snap["p1_bw"] = int(players[0].get("bw", 0))
		snap["p2_bw"] = int(players[1].get("bw", 0))
		snap["p1_intel"] = _serialize_intel(players[0].get("intel", IntelManager.create_empty_intel()))
		snap["p2_intel"] = _serialize_intel(players[1].get("intel", IntelManager.create_empty_intel()))

	return snap

static func _serialize_unit(u: Dictionary, include_owner: bool) -> Dictionary:
	var st: Dictionary = u.get("statuses", {})
	var pub_st: Dictionary = {}
	if int(st.get("burn", 0)) > 0:
		pub_st["burn"] = int(st["burn"])
	if bool(st.get("crippled", false)):
		pub_st["crippled"] = true
	if bool(st.get("stunned", false)):
		pub_st["stunned"] = true
	if bool(st.get("jammed", false)):
		pub_st["jammed"] = true
	if int(st.get("cloak_turns", 0)) > 0:
		pub_st["cloak_turns"] = int(st["cloak_turns"])
	var out := {
		"id": str(u.get("id", "")),
		"def_id": str(u.get("def_id", "")),
		"pos": Contracts.vec_to_arr(u.get("pos", Vector2i(-1, -1))),
		"hp": int(u.get("hp", 0)),
		"max_hp": int(u.get("max_hp", 0)),
		"shield": int(u.get("shield", 0)),
		"cd": int(u.get("cd", 0)),
		"moved": bool(u.get("moved", false)),
		"acted": bool(u.get("acted", false)),
		"extra_moves": int(u.get("extra_moves", 0)),
		"extra_move_max_dist": int(u.get("extra_move_max_dist", 0)),
		"free_move_turns": int(u.get("free_move_turns", 0)),
		"chrono_shield_turns": int(u.get("chrono_shield_turns", 0)),
		"attached_to": str(u.get("attached_to", "")),
		"attached_unit": str(u.get("attached_unit", "")),
		"statuses": pub_st,
		"cmd_scan_used": bool(u.get("cmd_scan_used", false)),
		"cmd_cloak_used": bool(u.get("cmd_cloak_used", false)),
		"aps_vigilant": bool(u.get("aps_vigilant", false)),
		"reflect_charges": int(u.get("reflect_charges", 0))
	}
	if include_owner:
		out["owner"] = int(u.get("owner", 0))
	return out

static func _serialize_intel(intel: Dictionary) -> Dictionary:
	var noise_out: Array = []
	for b in intel.get("noise_boxes", []):
		noise_out.append({
			"center": b["center"].duplicate(),
			"radius": int(b["radius"]),
			"turns_left": int(b["turns_left"])
		})
	var pings_out: Array = []
	for p in intel.get("pings", []):
		pings_out.append({
			"pos": p["pos"].duplicate(),
			"count": int(p["count"]),
			"turns_left": int(p["turns_left"])
		})
	var ident_out: Array = []
	for item in intel.get("identified", []):
		var units_copy: Array = []
		for u in item.get("units", []):
			units_copy.append({
				"def_id": str(u.get("def_id", "")),
				"hp": int(u.get("hp", 0)),
				"max_hp": int(u.get("max_hp", 0)),
				"shield": int(u.get("shield", 0)),
				"statuses": u.get("statuses", {}).duplicate(true)
			})
		ident_out.append({
			"pos": item["pos"].duplicate(),
			"units": units_copy,
			"turns_left": int(item["turns_left"])
		})
	# HARD ZERO-LEAK: Tracked exposes ONLY opaque target_token, pos, turns_left (NO unit_id, NO hp, NO def_id)
	var tracked_out: Array = []
	for t in intel.get("tracked", []):
		tracked_out.append({
			"target_token": str(t.get("target_token", "")),
			"pos": t["pos"].duplicate(),
			"turns_left": int(t["turns_left"])
		})
	var ghosts_out: Array = []
	for g in intel.get("ghosts", []):
		ghosts_out.append({ "pos": g["pos"].duplicate() })
	var wreck_out: Array = []
	for w in intel.get("wreckages", []):
		wreck_out.append({
			"pos": w["pos"].duplicate(),
			"turns_left": int(w["turns_left"])
		})
	var df_out: Array = []
	for d in intel.get("df_sectors", []):
		df_out.append({
			"origin": d["origin"].duplicate(),
			"sector_idx": int(d["sector_idx"]),
			"count": int(d["count"]),
			"turns_left": int(d["turns_left"])
		})
	return {
		"noise_boxes": noise_out,
		"pings": pings_out,
		"identified": ident_out,
		"tracked": tracked_out,
		"ghosts": ghosts_out,
		"wreckages": wreck_out,
		"df_sectors": df_out
	}

# Hard zero-leak event filter for P1_FOG / P2_FOG / GOD_VIEW.
static func filter_events(raw_events: Array, view_mode: int) -> Array:
	if view_mode == Contracts.ViewMode.GOD_VIEW:
		return raw_events.duplicate(true)
	var obs := 0 if view_mode == Contracts.ViewMode.P1_FOG else 1
	var out: Array = []
	for ev in raw_events:
		var ev_type := str(ev.get("type", ""))
		var ev_obs := int(ev.get("observer", -1))
		if ev_obs != -1 and ev_obs != obs:
			continue
		match ev_type:
			"BLIND_FIRE_AUDIO":
				if int(ev.get("attacker", -1)) == obs:
					var bfa := {
						"type": ev_type,
						"audio_cue": int(ev.get("audio_cue", Contracts.AudioCue.EMPTY_WHIFF)),
						"layered_shield_tail": bool(ev.get("layered_shield_tail", false))
					}
					if ev.has("pos"):
						bfa["pos"] = ev["pos"].duplicate()
					out.append(bfa)
			"MORTAR_RESULT":
				if int(ev.get("attacker", -1)) == obs:
					var mr := {
						"type": ev_type,
						"enemy_hit_count": int(ev.get("enemy_hit_count", 0)),
						"audio_cue": int(ev.get("audio_cue", Contracts.AudioCue.EMPTY_WHIFF)),
						"layered_shield_tail": bool(ev.get("layered_shield_tail", false))
					}
					if ev.has("pos"):
						mr["pos"] = ev["pos"].duplicate()
					out.append(mr)
			"UNIT_HIT":
				var target_owner := int(ev.get("target_owner", -1))
				if target_owner == obs:
					out.append({
						"type": ev_type,
						"target_owner": target_owner,
						"target_id": str(ev.get("target_id", "")),
						"target_def_id": str(ev.get("target_def_id", "")),
						"pos": ev["pos"].duplicate(),
						"dmg": int(ev.get("dmg", 0)),
						"shield_broke": bool(ev.get("shield_broke", false)),
						"killed": bool(ev.get("killed", false)),
						"source_kind": str(ev.get("source_kind", ""))
					})
			"UNIT_KILLED":
				out.append({
					"type": ev_type,
					"owner": int(ev.get("owner", -1)),
					"pos": ev["pos"].duplicate()
				})
			"UNIT_MOVED":
				if int(ev.get("owner", -1)) == obs:
					out.append({
						"type": ev_type,
						"unit_id": str(ev.get("unit_id", "")),
						"from": ev["from"].duplicate(),
						"to": ev["to"].duplicate(),
						"collided": bool(ev.get("collided", false))
					})
			"CONTACT_COLLISION":
				out.append({
					"type": ev_type,
					"pos": ev["pos"].duplicate()
				})
			"NOISE_EVENT":
				if int(ev.get("observer", -1)) == obs:
					out.append({
						"type": ev_type,
						"center": ev["center"].duplicate(),
						"radius": int(ev.get("radius", 1))
					})
			"APS_INTERCEPT":
				out.append({
					"type": ev_type,
					"defender": int(ev.get("defender", -1)),
					"target_center": ev["target_center"].duplicate(),
					"audio_cue": Contracts.AudioCue.APS_INTERCEPT
				})
			"MINE_DETONATE":
				out.append({
					"type": ev_type,
					"pos": ev["pos"].duplicate(),
					"audio_cue": Contracts.AudioCue.MINE_DETONATE
				})
			"AIRSTRIKE_ALERT":
				out.append({
					"type": ev_type,
					"audio_cue": Contracts.AudioCue.AIRSTRIKE_ALERT
				})
			"RELAY_PULSE":
				if int(ev.get("observer", -1)) == obs:
					out.append({
						"type": ev_type,
						"origin": ev["origin"].duplicate(),
						"sector_idx": int(ev.get("sector_idx", 0)),
						"audio_cue": Contracts.AudioCue.RELAY_PULSE
					})
			"SKILL_CAST":
				if int(ev.get("player", -1)) == obs:
					out.append({
						"type": ev_type,
						"player": int(ev.get("player", 0)),
						"def_id": str(ev.get("def_id", "")),
						"skill_id": str(ev.get("skill_id", "")),
						"from": ev.get("from", [3, 3]).duplicate(),
						"to": ev.get("to", [3, 3]).duplicate()
					})
			"BASIC_ATTACK":
				if int(ev.get("player", -1)) == obs:
					out.append({
						"type": ev_type,
						"player": int(ev.get("player", 0)),
						"from": ev.get("from", [3, 3]).duplicate(),
						"to": ev.get("to", [3, 3]).duplicate()
					})
			"GAME_OVER", "TURN_CHANGED", "PHASE_CHANGED", "CARD_PLAYED":
				var clean := { "type": ev_type }
				if ev.has("winner"):
					clean["winner"] = int(ev["winner"])
				if ev.has("win_reason"):
					clean["win_reason"] = str(ev["win_reason"])
				if ev.has("round"):
					clean["round"] = int(ev["round"])
				if ev.has("active_player"):
					clean["active_player"] = int(ev["active_player"])
				if ev.has("phase"):
					clean["phase"] = int(ev["phase"])
				if ev.has("card_id"):
					clean["card_id"] = str(ev["card_id"])
				if ev.has("player"):
					clean["player"] = int(ev["player"])
				if ev_type == "CARD_PLAYED" and ev.has("target") and int(ev.get("player", -1)) == obs:
					clean["target"] = ev["target"].duplicate()
				out.append(clean)
			"EM_TAG_RESULT":
				if int(ev.get("attacker", -1)) == obs:
					out.append({
						"type": ev_type,
						"hit": bool(ev.get("hit", false)),
						"refund_bw": int(ev.get("refund_bw", 0))
					})
			"GRAZE":
				# Graze heartbeat is only exposed in God-View / Replay to prevent radar leak
				pass
	return out
