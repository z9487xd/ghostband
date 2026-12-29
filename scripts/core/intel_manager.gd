class_name IntelManager
extends RefCounted

static func create_empty_intel() -> Dictionary:
	return {
		"noise_boxes": [],
		"pings": [],
		"identified": [],
		"tracked": [],
		"ghosts": [],
		"wreckages": [],
		"df_sectors": []
	}

static func is_passive_disabled(state: Dictionary, unit: Dictionary) -> bool:
	var statuses: Dictionary = unit.get("statuses", {})
	if bool(statuses.get("jammed", false)):
		return true
	var owner := int(unit.get("owner", 0))
	var players: Array = state.get("players", [])
	if owner >= 0 and owner < players.size():
		if int(players[owner].get("global_silence", 0)) > 0:
			return true
	return false

static func is_unit_cloaked(state: Dictionary, unit: Dictionary) -> bool:
	if unit.is_empty() or int(unit.get("hp", 0)) <= 0:
		return false
	var statuses: Dictionary = unit.get("statuses", {})
	if int(statuses.get("cloak_turns", 0)) > 0:
		return true
	var pos: Vector2i = unit.get("pos", Vector2i(-1, -1))
	var owner := int(unit.get("owner", 0))
	for zone in state.get("zones", []):
		var zcenter: Vector2i = zone.get("center", Vector2i(-99, -99))
		if BoardGeo.d_inf(pos, zcenter) <= 1:
			var ztype := str(zone.get("type", ""))
			if ztype == "smoke":
				return true
			if ztype == "jammer" and int(zone.get("owner", -1)) == owner:
				return true
	var units: Dictionary = state.get("units", {})
	for other_id in units.keys():
		if other_id == str(unit.get("id", "")):
			continue
		var other: Dictionary = units[other_id]
		if int(other.get("hp", 0)) <= 0:
			continue
		if int(other.get("owner", -1)) != owner:
			continue
		if str(other.get("def_id", "")) != "REG-01":
			continue
		if is_passive_disabled(state, other):
			continue
		if BoardGeo.d1(pos, other.get("pos", Vector2i(-99, -99))) == 1:
			return true
	return false

static func get_units_at(state: Dictionary, pos: Vector2i, owner_filter: int = -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var units: Dictionary = state.get("units", {})
	for uid in units.keys():
		var u: Dictionary = units[uid]
		if int(u.get("hp", 0)) <= 0:
			continue
		if owner_filter != -1 and int(u.get("owner", -1)) != owner_filter:
			continue
		if u.get("pos", Vector2i(-1, -1)) == pos:
			out.append(u)
	return out

static func destroy_decoys_at(state: Dictionary, target_owner: int, pos: Vector2i, events: Array) -> void:
	var decoys: Array = state.get("decoys", [])
	var keep: Array = []
	var enemy_obs := 1 - target_owner
	for d in decoys:
		if int(d.get("owner", -1)) == target_owner and d.get("pos", Vector2i(-1, -1)) == pos:
			var nref := str(d.get("noise_ref_id", ""))
			if nref != "":
				_remove_noise_by_id(state, enemy_obs, nref)
			events.append({
				"type": "DECOY_DESTROYED",
				"observer": enemy_obs,
				"pos": Contracts.vec_to_arr(pos)
			})
		else:
			keep.append(d)
	state["decoys"] = keep

static func _remove_noise_by_id(state: Dictionary, observer: int, ref_id: String) -> void:
	var intel: Dictionary = state["players"][observer]["intel"]
	var boxes: Array = intel.get("noise_boxes", [])
	var keep: Array = []
	for b in boxes:
		if str(b.get("ref_id", "")) != ref_id:
			keep.append(b)
	intel["noise_boxes"] = keep

static func add_noise(state: Dictionary, observer: int, src_pos: Vector2i, radius: int, turns_left: int = 1, ref_id: String = "") -> Dictionary:
	var rng: RandomNumberGenerator = state.get("rng", null)
	var center := BoardGeo.sample_noise_box_center(rng, src_pos, radius)
	var entry := {
		"center": Contracts.vec_to_arr(center),
		"radius": radius,
		"turns_left": turns_left
	}
	if ref_id != "":
		entry["ref_id"] = ref_id
	state["players"][observer]["intel"]["noise_boxes"].append(entry)
	return entry

static func add_ping(state: Dictionary, observer: int, pos: Vector2i, count: int, ignore_cloak: bool, turns_left: int = 1, events: Array = []) -> bool:
	var enemy := 1 - observer
	destroy_decoys_at(state, enemy, pos, events)
	var actual_count := count
	if not ignore_cloak:
		var enemies := get_units_at(state, pos, enemy)
		var visible_count := 0
		for u in enemies:
			if not is_unit_cloaked(state, u):
				visible_count += 1
		if visible_count <= 0:
			return false
		actual_count = visible_count
	if actual_count <= 0:
		return false
	var intel: Dictionary = state["players"][observer]["intel"]
	var pings: Array = intel["pings"]
	var parr := Contracts.vec_to_arr(pos)
	for p in pings:
		if p["pos"] == parr:
			p["count"] = maxi(int(p["count"]), actual_count)
			p["turns_left"] = maxi(int(p["turns_left"]), turns_left)
			return true
	pings.append({
		"pos": parr,
		"count": actual_count,
		"turns_left": turns_left
	})
	return true

static func add_identified(state: Dictionary, observer: int, pos: Vector2i, ignore_cloak: bool, turns_left: int = 1, events: Array = []) -> Array[Dictionary]:
	var enemy := 1 - observer
	destroy_decoys_at(state, enemy, pos, events)
	var enemies := get_units_at(state, pos, enemy)
	var snapshots: Array = []
	var revealed_units: Array[Dictionary] = []
	for u in enemies:
		if ignore_cloak or not is_unit_cloaked(state, u):
			revealed_units.append(u)
			snapshots.append({
				"def_id": str(u.get("def_id", "")),
				"hp": int(u.get("hp", 0)),
				"max_hp": int(u.get("max_hp", 0)),
				"shield": int(u.get("shield", 0)),
				"statuses": _public_statuses(u.get("statuses", {}))
			})
	if snapshots.is_empty():
		return []
	var intel: Dictionary = state["players"][observer]["intel"]
	var parr := Contracts.vec_to_arr(pos)
	var updated := false
	for item in intel["identified"]:
		if item["pos"] == parr:
			item["units"] = snapshots
			item["turns_left"] = maxi(int(item["turns_left"]), turns_left)
			updated = true
			break
	if not updated:
		intel["identified"].append({
			"pos": parr,
			"units": snapshots,
			"turns_left": turns_left
		})
	return revealed_units

static func _public_statuses(st: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if int(st.get("burn", 0)) > 0:
		out["burn"] = int(st["burn"])
	if bool(st.get("crippled", false)):
		out["crippled"] = true
	if bool(st.get("stunned", false)):
		out["stunned"] = true
	if bool(st.get("jammed", false)):
		out["jammed"] = true
	if int(st.get("cloak_turns", 0)) > 0:
		out["cloak_turns"] = int(st["cloak_turns"])
	return out

static func add_tracked(state: Dictionary, observer: int, unit: Dictionary, turns_left: int = 2) -> String:
	var obs_key := str(observer)
	if not unit.has("track_token_by_obs"):
		unit["track_token_by_obs"] = {}
	var tmap: Dictionary = unit["track_token_by_obs"]
	var token := str(tmap.get(obs_key, ""))
	if token == "":
		var seq := int(state.get("next_uid", 1))
		state["next_uid"] = seq + 1
		token = "TRK-%03d" % seq
		tmap[obs_key] = token
	var intel: Dictionary = state["players"][observer]["intel"]
	var tracked: Array = intel["tracked"]
	for entry in tracked:
		if str(entry.get("target_token", "")) == token:
			entry["unit_id"] = str(unit["id"])
			entry["pos"] = Contracts.vec_to_arr(unit["pos"])
			entry["turns_left"] = maxi(int(entry["turns_left"]), turns_left)
			return token
	tracked.append({
		"target_token": token,
		"unit_id": str(unit["id"]),
		"pos": Contracts.vec_to_arr(unit["pos"]),
		"turns_left": turns_left
	})
	return token

static func remove_tracked_for_unit(state: Dictionary, unit: Dictionary) -> void:
	var uid := str(unit.get("id", ""))
	for obs in range(2):
		var tracked: Array = state["players"][obs]["intel"]["tracked"]
		var keep: Array = []
		for entry in tracked:
			if str(entry.get("unit_id", "")) != uid:
				keep.append(entry)
		state["players"][obs]["intel"]["tracked"] = keep

static func sync_tracked_positions(state: Dictionary) -> void:
	var units: Dictionary = state.get("units", {})
	for obs in range(2):
		var tracked: Array = state["players"][obs]["intel"]["tracked"]
		var keep: Array = []
		for entry in tracked:
			var uid := str(entry.get("unit_id", ""))
			if units.has(uid) and int(units[uid].get("hp", 0)) > 0:
				entry["pos"] = Contracts.vec_to_arr(units[uid]["pos"])
				keep.append(entry)
		state["players"][obs]["intel"]["tracked"] = keep

static func add_mark(state: Dictionary, observer: int, unit: Dictionary, turns_left: int = 2) -> bool:
	if unit.is_empty() or int(unit.get("hp", 0)) <= 0:
		return false
	var round_num := int(state.get("round", 1))
	var statuses: Dictionary = unit["statuses"]
	if not statuses.has("marked_by"):
		statuses["marked_by"] = {}
	if not statuses.has("marked_round"):
		statuses["marked_round"] = {}
	var obs_key := str(observer)
	var last_round := int(statuses["marked_round"].get(obs_key, -1))
	if last_round == round_num:
		return false
	statuses["marked_round"][obs_key] = round_num
	statuses["marked_by"][obs_key] = maxi(int(statuses["marked_by"].get(obs_key, 0)), turns_left)
	return true

static func consume_mark(observer: int, unit: Dictionary) -> bool:
	var statuses: Dictionary = unit.get("statuses", {})
	var marked_by: Dictionary = statuses.get("marked_by", {})
	var obs_key := str(observer)
	if int(marked_by.get(obs_key, 0)) > 0:
		marked_by.erase(obs_key)
		return true
	return false

static func is_marked_by(observer: int, unit: Dictionary) -> bool:
	var statuses: Dictionary = unit.get("statuses", {})
	var marked_by: Dictionary = statuses.get("marked_by", {})
	return int(marked_by.get(str(observer), 0)) > 0

static func has_spot_intel_at(state: Dictionary, observer: int, pos: Vector2i) -> bool:
	# Returns true if observer currently has Ping (red circle) or Identified (true sight) on pos
	var intel: Dictionary = state["players"][observer]["intel"]
	var parr := Contracts.vec_to_arr(pos)
	for p in intel.get("pings", []):
		if p.get("pos", []) == parr:
			return true
	for item in intel.get("identified", []):
		if item.get("pos", []) == parr:
			return true
	return false

static func clear_enemy_intel_for_unit(state: Dictionary, unit: Dictionary) -> void:
	# When a unit enters anti-recon Cloak, wipe active enemy pings/identifies/tracking/marks on it
	var owner := int(unit.get("owner", 0))
	var enemy := 1 - owner
	var pos: Vector2i = unit.get("pos", Vector2i(-1, -1))
	var parr := Contracts.vec_to_arr(pos)
	var e_intel: Dictionary = state["players"][enemy]["intel"]
	var keep_p: Array = []
	for p in e_intel.get("pings", []):
		if p.get("pos", []) != parr:
			keep_p.append(p)
	e_intel["pings"] = keep_p
	var keep_i: Array = []
	for item in e_intel.get("identified", []):
		if item.get("pos", []) != parr:
			keep_i.append(item)
	e_intel["identified"] = keep_i
	remove_tracked_for_unit(state, unit)
	var st: Dictionary = unit.get("statuses", {})
	if st.has("marked_by"):
		(st["marked_by"] as Dictionary).erase(str(enemy))

static func add_wreckage(state: Dictionary, pos: Vector2i) -> void:
	var parr := Contracts.vec_to_arr(pos)
	for obs in range(2):
		var wreckages: Array = state["players"][obs]["intel"]["wreckages"]
		var found := false
		for w in wreckages:
			if w["pos"] == parr:
				w["turns_left"] = 1
				found = true
				break
		if not found:
			wreckages.append({
				"pos": parr,
				"turns_left": 1
			})

static func add_df_sector(state: Dictionary, observer: int, origin: Vector2i, sector_idx: int, count: int = 1, turns_left: int = 1) -> void:
	var intel: Dictionary = state["players"][observer]["intel"]
	var origin_arr := Contracts.vec_to_arr(origin)
	for entry in intel["df_sectors"]:
		if entry["origin"] == origin_arr and int(entry["sector_idx"]) == sector_idx:
			entry["count"] = int(entry["count"]) + count
			entry["turns_left"] = maxi(int(entry["turns_left"]), turns_left)
			return
	intel["df_sectors"].append({
		"origin": origin_arr,
		"sector_idx": sector_idx,
		"count": count,
		"turns_left": turns_left
	})

static func expire_observer_intel(state: Dictionary, observer: int) -> void:
	var intel: Dictionary = state["players"][observer]["intel"]
	# Convert expired pings and identified entries into static ghost markers
	var new_ghosts: Array = []
	var new_pings: Array = []
	for p in intel.get("pings", []):
		p["turns_left"] = int(p["turns_left"]) - 1
		if int(p["turns_left"]) <= 0:
			_append_unique_ghost(new_ghosts, p["pos"])
		else:
			new_pings.append(p)
	intel["pings"] = new_pings

	var new_ident: Array = []
	for item in intel.get("identified", []):
		item["turns_left"] = int(item["turns_left"]) - 1
		if int(item["turns_left"]) <= 0:
			_append_unique_ghost(new_ghosts, item["pos"])
		else:
			new_ident.append(item)
	intel["identified"] = new_ident

	# Keep ghosts from previous expiration? Replace or retain last-seen ghosts up to reasonable limit
	intel["ghosts"] = new_ghosts

	var new_noise: Array = []
	for b in intel.get("noise_boxes", []):
		b["turns_left"] = int(b["turns_left"]) - 1
		if int(b["turns_left"]) > 0:
			new_noise.append(b)
	intel["noise_boxes"] = new_noise

	var new_tracked: Array = []
	for t in intel.get("tracked", []):
		t["turns_left"] = int(t["turns_left"]) - 1
		if int(t["turns_left"]) > 0:
			new_tracked.append(t)
	intel["tracked"] = new_tracked

	var new_wreck: Array = []
	for w in intel.get("wreckages", []):
		w["turns_left"] = int(w["turns_left"]) - 1
		if int(w["turns_left"]) > 0:
			new_wreck.append(w)
	intel["wreckages"] = new_wreck

	var new_df: Array = []
	for d in intel.get("df_sectors", []):
		d["turns_left"] = int(d["turns_left"]) - 1
		if int(d["turns_left"]) > 0:
			new_df.append(d)
	intel["df_sectors"] = new_df

	# Also expire marks placed by this observer on enemy units
	var obs_key := str(observer)
	var units: Dictionary = state.get("units", {})
	for uid in units.keys():
		var u: Dictionary = units[uid]
		var statuses: Dictionary = u.get("statuses", {})
		if statuses.has("marked_by"):
			var mb: Dictionary = statuses["marked_by"]
			if mb.has(obs_key):
				mb[obs_key] = int(mb[obs_key]) - 1
				if int(mb[obs_key]) <= 0:
					mb.erase(obs_key)

static func _append_unique_ghost(ghosts: Array, pos_arr: Array) -> void:
	for g in ghosts:
		if g["pos"] == pos_arr:
			return
	ghosts.append({ "pos": pos_arr.duplicate() })
