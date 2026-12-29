class_name BeliefMap
extends RefCounted

# Maintains per-observer 8x8 probability heatmaps over hidden enemy positions
# strictly from ClientViewSnapshot data and observed public/filtered events.

const Contracts = preload("res://scripts/core/contracts.gd")
const BOARD_SIZE := Contracts.BOARD_SIZE

var observer: int = Contracts.PlayerId.P1
var enemy_prob: Array[float] = []
var cmd_prob: Array[float] = []
var empty_mask: Array[bool] = []
var last_round_seen: int = 0
var _initialized: bool = false


func _init(p_observer: int = Contracts.PlayerId.P1) -> void:
	observer = p_observer
	_allocate()
	reset(p_observer)


func _allocate() -> void:
	enemy_prob.resize(BOARD_SIZE * BOARD_SIZE)
	cmd_prob.resize(BOARD_SIZE * BOARD_SIZE)
	empty_mask.resize(BOARD_SIZE * BOARD_SIZE)


func _idx(r: int, c: int) -> int:
	return r * BOARD_SIZE + c


func _in_bounds(r: int, c: int) -> bool:
	return r >= 0 and r < BOARD_SIZE and c >= 0 and c < BOARD_SIZE


func _is_wall(r: int, c: int) -> bool:
	var v := Vector2i(r, c)
	for w in Contracts.WALL_CELLS:
		if w == v:
			return true
	return false


func reset(p_observer: int = -1) -> void:
	if p_observer >= 0:
		observer = p_observer
	var enemy_rows: Array = [0, 1, 2] if observer == Contracts.PlayerId.P1 else [5, 6, 7]
	var count := 0
	for r in range(BOARD_SIZE):
		for c in range(BOARD_SIZE):
			var i := _idx(r, c)
			empty_mask[i] = false
			if _is_wall(r, c):
				enemy_prob[i] = 0.0
				cmd_prob[i] = 0.0
			elif r in enemy_rows:
				enemy_prob[i] = 1.0
				cmd_prob[i] = 1.0
				count += 1
			else:
				enemy_prob[i] = 0.02
				cmd_prob[i] = 0.01
	_normalize(enemy_prob)
	_normalize(cmd_prob)
	if count == 0:
		_uniform_reset()
	last_round_seen = 0
	_initialized = true


func _uniform_reset() -> void:
	for r in range(BOARD_SIZE):
		for c in range(BOARD_SIZE):
			var i := _idx(r, c)
			if _is_wall(r, c):
				enemy_prob[i] = 0.0
				cmd_prob[i] = 0.0
			else:
				enemy_prob[i] = 1.0
				cmd_prob[i] = 1.0
	_normalize(enemy_prob)
	_normalize(cmd_prob)


func _normalize(grid: Array[float]) -> void:
	var total := 0.0
	for v in grid:
		total += maxf(0.0, v)
	if total <= 0.000001:
		for r in range(BOARD_SIZE):
			for c in range(BOARD_SIZE):
				var i := _idx(r, c)
				grid[i] = 0.0 if _is_wall(r, c) else 1.0
		total = 0.0
		for v in grid:
			total += v
	var inv := 1.0 / maxf(total, 0.000001)
	for i in range(grid.size()):
		grid[i] = maxf(0.0, grid[i]) * inv


func _diffuse(grid: Array[float], rate: float) -> void:
	var next: Array[float] = []
	next.resize(BOARD_SIZE * BOARD_SIZE)
	for r in range(BOARD_SIZE):
		for c in range(BOARD_SIZE):
			var i := _idx(r, c)
			if _is_wall(r, c):
				next[i] = 0.0
				continue
			var stay := grid[i] * (1.0 - rate)
			var spread_total := 0.0
			var neighbors := 0
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					if dr == 0 and dc == 0:
						continue
					var nr := r + dr
					var nc := c + dc
					if _in_bounds(nr, nc) and not _is_wall(nr, nc):
						neighbors += 1
						spread_total += grid[_idx(nr, nc)]
			if neighbors > 0:
				next[i] = stay + (spread_total / float(neighbors)) * rate
			else:
				next[i] = grid[i]
	for i in range(grid.size()):
		grid[i] = next[i]


func clear_empty_mask() -> void:
	for i in range(empty_mask.size()):
		empty_mask[i] = false


func mark_empty(pos: Vector2i) -> void:
	if not _in_bounds(pos.x, pos.y):
		return
	var i := _idx(pos.x, pos.y)
	empty_mask[i] = true
	enemy_prob[i] = 0.0
	cmd_prob[i] = 0.0


func update_from_snapshot(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	if not _initialized:
		reset(int(snapshot.get("observer", observer)))

	var round_num := int(snapshot.get("round", 1))
	if round_num > last_round_seen:
		clear_empty_mask()
		_diffuse(enemy_prob, 0.28)
		_diffuse(cmd_prob, 0.20)
		last_round_seen = round_num

	# Own unit tiles cannot contain enemies (no enemy-friendly overlap allowed).
	var own_units: Array = snapshot.get("own_units", [])
	for u in own_units:
		if u is Dictionary:
			var p := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
			if _in_bounds(p.x, p.y):
				mark_empty(p)

	# Keep walls strictly zero.
	for w in Contracts.WALL_CELLS:
		if _in_bounds(w.x, w.y):
			var wi := _idx(w.x, w.y)
			enemy_prob[wi] = 0.0
			cmd_prob[wi] = 0.0

	var intel: Dictionary = snapshot.get("intel", {})

	# Noise boxes: boost probability smoothly inside the (2R+1)x(2R+1) box.
	var noise_boxes: Array = intel.get("noise_boxes", [])
	for nb in noise_boxes:
		if not (nb is Dictionary):
			continue
		var center := Contracts.arr_to_vec(nb.get("center", [-1, -1]))
		var radius := int(nb.get("radius", 1))
		if not _in_bounds(center.x, center.y):
			continue
		var r_min := maxi(0, center.x - radius)
		var r_max := mini(BOARD_SIZE - 1, center.x + radius)
		var c_min := maxi(0, center.y - radius)
		var c_max := mini(BOARD_SIZE - 1, center.y + radius)
		var weight := 0.35 if radius <= 1 else 0.16
		var cmd_weight := 0.22 if radius <= 1 else 0.12
		for r in range(r_min, r_max + 1):
			for c in range(c_min, c_max + 1):
				var i := _idx(r, c)
				if not _is_wall(r, c) and not empty_mask[i]:
					enemy_prob[i] += weight
					cmd_prob[i] += cmd_weight

	# DF 45-degree sector wedges: amplify cells falling inside the sector cone.
	var df_sectors: Array = intel.get("df_sectors", [])
	for df in df_sectors:
		if not (df is Dictionary):
			continue
		var origin := Contracts.arr_to_vec(df.get("origin", [-1, -1]))
		var sector_idx := int(df.get("sector_idx", 0))
		var count := int(df.get("count", 1))
		if not _in_bounds(origin.x, origin.y):
			continue
		var mult := 1.0 + 0.85 * float(maxi(1, count))
		var is_cmd_pulse := bool(df.get("commander_pulse", false))
		for r in range(BOARD_SIZE):
			for c in range(BOARD_SIZE):
				if r == origin.x and c == origin.y:
					continue
				if _is_wall(r, c):
					continue
				if _quantize_df_sector(origin, Vector2i(r, c)) == sector_idx:
					var i := _idx(r, c)
					if not empty_mask[i]:
						enemy_prob[i] *= mult
						cmd_prob[i] *= (mult * (1.8 if is_cmd_pulse else 1.25))

	# Pings: exact occupancy confirmation.
	var pings: Array = intel.get("pings", [])
	for pg in pings:
		if not (pg is Dictionary):
			continue
		var p := Contracts.arr_to_vec(pg.get("pos", [-1, -1]))
		var count := maxi(1, int(pg.get("count", 1)))
		if _in_bounds(p.x, p.y) and not _is_wall(p.x, p.y):
			var i := _idx(p.x, p.y)
			empty_mask[i] = false
			enemy_prob[i] = maxf(enemy_prob[i], 0.95 * float(count))
			cmd_prob[i] = maxf(cmd_prob[i], 0.30)

	# Tracked: live enemy position (unknown HP/type).
	var tracked: Array = intel.get("tracked", [])
	for tr in tracked:
		if not (tr is Dictionary):
			continue
		var p := Contracts.arr_to_vec(tr.get("pos", [-1, -1]))
		if _in_bounds(p.x, p.y) and not _is_wall(p.x, p.y):
			var i := _idx(p.x, p.y)
			empty_mask[i] = false
			enemy_prob[i] = maxf(enemy_prob[i], 1.2)
			cmd_prob[i] = maxf(cmd_prob[i], 0.45)

	# Identified: exact unit definitions known at this tile.
	var identified: Array = intel.get("identified", [])
	for id_entry in identified:
		if not (id_entry is Dictionary):
			continue
		var p := Contracts.arr_to_vec(id_entry.get("pos", [-1, -1]))
		if not _in_bounds(p.x, p.y) or _is_wall(p.x, p.y):
			continue
		var i := _idx(p.x, p.y)
		empty_mask[i] = false
		enemy_prob[i] = maxf(enemy_prob[i], 1.5)
		var units: Array = id_entry.get("units", [])
		for eu in units:
			if eu is Dictionary and str(eu.get("def_id", "")) == "CMD-01":
				cmd_prob[i] = 10.0

	# Shrink zone pressure softly shifts unspotted enemy probability inward.
	var shrink_phase := int(snapshot.get("shrink_phase", 0))
	if shrink_phase > 0 and shrink_phase < 4:
		var margin := mini(shrink_phase, 3)
		for r in range(BOARD_SIZE):
			for c in range(BOARD_SIZE):
				var outside := (r < margin or r >= BOARD_SIZE - margin or c < margin or c >= BOARD_SIZE - margin)
				if outside:
					var i := _idx(r, c)
					enemy_prob[i] *= 0.45
					cmd_prob[i] *= 0.30

	_normalize(enemy_prob)
	_normalize(cmd_prob)


func update_from_events(events: Array) -> void:
	for ev in events:
		if not (ev is Dictionary):
			continue
		var ev_type := str(ev.get("type", ""))
		if ev_type == "AUDIO_CUE" or ev_type == "BLIND_ATTACK":
			var cue := int(ev.get("cue", -1))
			if cue == Contracts.AudioCue.EMPTY_WHIFF:
				var target := Contracts.arr_to_vec(ev.get("target", [-1, -1]))
				if _in_bounds(target.x, target.y):
					mark_empty(target)
		elif ev_type == "EM_TAG_REFUND":
			var target := Contracts.arr_to_vec(ev.get("target", [-1, -1]))
			if _in_bounds(target.x, target.y):
				mark_empty(target)
		elif ev_type == "SCAN_MISS":
			var cells: Array = ev.get("cells", [])
			for cell in cells:
				var p := Contracts.arr_to_vec(cell)
				if _in_bounds(p.x, p.y):
					mark_empty(p)
		elif ev_type == "KILL" or ev_type == "UNIT_DIED":
			var pos := Contracts.arr_to_vec(ev.get("pos", [-1, -1]))
			if _in_bounds(pos.x, pos.y):
				enemy_prob[_idx(pos.x, pos.y)] *= 0.25
	_normalize(enemy_prob)
	_normalize(cmd_prob)


func get_enemy_prob(pos: Vector2i) -> float:
	if not _in_bounds(pos.x, pos.y):
		return 0.0
	return enemy_prob[_idx(pos.x, pos.y)]


func get_cmd_prob(pos: Vector2i) -> float:
	if not _in_bounds(pos.x, pos.y):
		return 0.0
	return cmd_prob[_idx(pos.x, pos.y)]


func get_combined_score(pos: Vector2i, cmd_weight: float = 1.8) -> float:
	if not _in_bounds(pos.x, pos.y) or _is_wall(pos.x, pos.y):
		return 0.0
	var i := _idx(pos.x, pos.y)
	return enemy_prob[i] + cmd_prob[i] * cmd_weight


func get_peak_cell(cmd_weight: float = 1.8, exclude_walls: bool = true) -> Vector2i:
	var best_pos := Vector2i(0, 0)
	var best_val := -1.0
	for r in range(BOARD_SIZE):
		for c in range(BOARD_SIZE):
			if exclude_walls and _is_wall(r, c):
				continue
			var v := get_combined_score(Vector2i(r, c), cmd_weight)
			if v > best_val:
				best_val = v
				best_pos = Vector2i(r, c)
	return best_pos


func get_area_sum(center: Vector2i, radius: int, cmd_weight: float = 1.8) -> float:
	var total := 0.0
	for r in range(maxi(0, center.x - radius), mini(BOARD_SIZE - 1, center.x + radius) + 1):
		for c in range(maxi(0, center.y - radius), mini(BOARD_SIZE - 1, center.y + radius) + 1):
			total += get_combined_score(Vector2i(r, c), cmd_weight)
	return total


func get_2x2_sum(top_left: Vector2i, cmd_weight: float = 1.8) -> float:
	var total := 0.0
	for dr in range(2):
		for dc in range(2):
			var r := top_left.x + dr
			var c := top_left.y + dc
			if _in_bounds(r, c):
				total += get_combined_score(Vector2i(r, c), cmd_weight)
	return total


func get_line_sum(origin: Vector2i, dir: Vector2i, cmd_weight: float = 1.8) -> float:
	var total := 0.0
	var cur := origin + dir
	while _in_bounds(cur.x, cur.y):
		if _is_wall(cur.x, cur.y):
			break
		total += get_combined_score(cur, cmd_weight)
		cur += dir
	return total


static func _quantize_df_sector(origin: Vector2i, target: Vector2i) -> int:
	# Sector 0 = North (-r direction) [-22.5 deg, +22.5 deg), clockwise 0..7.
	var dr := float(target.x - origin.x)
	var dc := float(target.y - origin.y)
	var angle := atan2(dc, -dr)
	if angle < 0.0:
		angle += TAU
	var sector := int(floor((angle + (PI / 8.0)) / (PI / 4.0))) % 8
	return sector
