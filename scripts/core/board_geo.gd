class_name BoardGeo
extends RefCounted

const BOARD_SIZE := 8
const COL_LABELS := ["A", "B", "C", "D", "E", "F", "G", "H"]
const ORTH_DIRS: Array[Vector2i] = [
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(0, -1),
	Vector2i(0, 1)
]
const DIAG_DIRS: Array[Vector2i] = [
	Vector2i(-1, -1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(1, 1)
]
const ALL_DIRS: Array[Vector2i] = [
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(0, -1),
	Vector2i(0, 1),
	Vector2i(-1, -1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(1, 1)
]
const KNIGHT_OFFSETS: Array[Vector2i] = [
	Vector2i(-2, -1),
	Vector2i(-2, 1),
	Vector2i(-1, -2),
	Vector2i(-1, 2),
	Vector2i(1, -2),
	Vector2i(1, 2),
	Vector2i(2, -1),
	Vector2i(2, 1)
]

static func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < BOARD_SIZE and pos.y >= 0 and pos.y < BOARD_SIZE

static func d1(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

static func d_inf(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

static func d2(a: Vector2i, b: Vector2i) -> float:
	var dr := float(a.x - b.x)
	var dc := float(a.y - b.y)
	return sqrt(dr * dr + dc * dc)

static func is_wall(pos: Vector2i) -> bool:
	return Contracts.WALL_CELLS.has(pos)

static func is_relay(pos: Vector2i) -> bool:
	return Contracts.RELAY_CELLS.has(pos)

static func is_in_deploy_zone(pos: Vector2i, player: int) -> bool:
	if not in_bounds(pos) or is_wall(pos):
		return false
	if player == Contracts.PlayerId.P1:
		return pos.x >= 5 and pos.x <= 7
	return pos.x >= 0 and pos.x <= 2

static func get_shrink_phase(round_num: int) -> int:
	if round_num >= 24:
		return 4
	if round_num >= 18:
		return 3
	if round_num >= 13:
		return 2
	if round_num >= 9:
		return 1
	return 0

static func in_shrink_zone(pos: Vector2i, round_num: int) -> bool:
	var phase := get_shrink_phase(round_num)
	if phase == 0:
		return false
	if phase >= 4:
		return true
	return pos.x < phase or pos.x >= BOARD_SIZE - phase or pos.y < phase or pos.y >= BOARD_SIZE - phase

static func get_shrink_damage(round_num: int) -> int:
	var phase := get_shrink_phase(round_num)
	if phase <= 0:
		return 0
	if phase <= 2:
		return 1
	if phase == 3:
		return 2
	return 2 + int((round_num - 24) / 3)

static func rotate_180(pos: Vector2i) -> Vector2i:
	return Vector2i(BOARD_SIZE - 1 - pos.x, BOARD_SIZE - 1 - pos.y)

static func cell_label(pos: Vector2i) -> String:
	if not in_bounds(pos):
		return "?"
	return "%s%d" % [COL_LABELS[pos.y], pos.x + 1]

static func parse_move_pattern(pattern_name: String) -> int:
	match pattern_name:
		"CROSS_4":
			return Contracts.MovePattern.CROSS_4
		"DIAG_1":
			return Contracts.MovePattern.DIAG_1
		"AROUND_8":
			return Contracts.MovePattern.AROUND_8
		"ORTH_1":
			return Contracts.MovePattern.ORTH_1
		"ORTH_1_2":
			return Contracts.MovePattern.ORTH_1_2
		"ORTH_DIAG_1_2":
			return Contracts.MovePattern.ORTH_DIAG_1_2
		"KNIGHT_L":
			return Contracts.MovePattern.KNIGHT_L
	return Contracts.MovePattern.CROSS_4

static func get_move_candidates(pos: Vector2i, pattern: Variant, max_dist_override: int = -1) -> Array[Vector2i]:
	var pat_id := int(pattern) if typeof(pattern) == TYPE_INT else parse_move_pattern(str(pattern))
	if pat_id == Contracts.MovePattern.KNIGHT_L:
		var k_out: Array[Vector2i] = []
		if max_dist_override == 1:
			for d in ALL_DIRS:
				var np1 := pos + d
				if in_bounds(np1) and not is_wall(np1):
					k_out.append(np1)
			return k_out
		for off in KNIGHT_OFFSETS:
			var npk := pos + off
			if in_bounds(npk) and not is_wall(npk):
				k_out.append(npk)
		return k_out
	var dirs: Array[Vector2i] = []
	var max_dist := 1
	match pat_id:
		Contracts.MovePattern.CROSS_4, Contracts.MovePattern.ORTH_1:
			dirs = ORTH_DIRS
			max_dist = 1
		Contracts.MovePattern.DIAG_1:
			dirs = DIAG_DIRS
			max_dist = 1
		Contracts.MovePattern.AROUND_8:
			dirs = ALL_DIRS
			max_dist = 1
		Contracts.MovePattern.ORTH_1_2:
			dirs = ORTH_DIRS
			max_dist = 2
		Contracts.MovePattern.ORTH_DIAG_1_2:
			dirs = ALL_DIRS
			max_dist = 2
	if max_dist_override > 0:
		max_dist = mini(max_dist, max_dist_override)
	var out: Array[Vector2i] = []
	for d in dirs:
		for step in range(1, max_dist + 1):
			var np := pos + d * step
			if in_bounds(np) and not is_wall(np):
				out.append(np)
	return out

static func get_ray_steps(start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dr := end.x - start.x
	var dc := end.y - start.y
	if dr == 0 and dc == 0:
		return out
	# Knight L-jump leaps straight to destination cell
	if (absi(dr) == 2 and absi(dc) == 1) or (absi(dr) == 1 and absi(dc) == 2):
		if in_bounds(end):
			out.append(end)
		return out
	var step_r := signi(dr)
	var step_c := signi(dc)
	var steps := maxi(absi(dr), absi(dc))
	if dr != 0 and dc != 0 and absi(dr) != absi(dc):
		return out
	for i in range(1, steps + 1):
		var p := Vector2i(start.x + step_r * i, start.y + step_c * i)
		if not in_bounds(p):
			break
		out.append(p)
	return out

static func get_area_3x3(center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			var p := Vector2i(center.x + dr, center.y + dc)
			if in_bounds(p):
				out.append(p)
	return out

static func get_area_2x2(top_left: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dr in range(0, 2):
		for dc in range(0, 2):
			var p := Vector2i(top_left.x + dr, top_left.y + dc)
			if in_bounds(p):
				out.append(p)
	return out

static func get_area_4x4(top_left: Vector2i) -> Array[Vector2i]:
	var r0 := clampi(top_left.x, 0, BOARD_SIZE - 4)
	var c0 := clampi(top_left.y, 0, BOARD_SIZE - 4)
	var out: Array[Vector2i] = []
	for dr in range(0, 4):
		for dc in range(0, 4):
			out.append(Vector2i(r0 + dr, c0 + dc))
	return out

static func get_quadrant_idx(pos: Vector2i) -> int:
	return (2 if pos.x >= 4 else 0) + (1 if pos.y >= 4 else 0)

static func get_quadrant_origin(q_idx: int) -> Vector2i:
	return Vector2i(4 if q_idx >= 2 else 0, 4 if (q_idx % 2) == 1 else 0)

static func get_wall_line_5(center: Vector2i, axis: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if axis == "col":
		var r0 := clampi(center.x - 2, 0, BOARD_SIZE - 5)
		for i in range(5):
			out.append(Vector2i(r0 + i, clampi(center.y, 0, BOARD_SIZE - 1)))
	else:
		var c0 := clampi(center.y - 2, 0, BOARD_SIZE - 5)
		for i in range(5):
			out.append(Vector2i(clampi(center.x, 0, BOARD_SIZE - 1), c0 + i))
	return out

# Returns 0..7 in 45-degree slices where 0 = North [-22.5, +22.5), clockwise:
# 0: N (-1,0), 1: NE (-1,1), 2: E (0,1), 3: SE (1,1),
# 4: S (1,0), 5: SW (1,-1), 6: W (0,-1), 7: NW (-1,-1)
static func quantize_df_sector(origin: Vector2i, target: Vector2i) -> int:
	var dr := float(target.x - origin.x)
	var dc := float(target.y - origin.y)
	if dr == 0.0 and dc == 0.0:
		return 0
	var angle_rad := atan2(dc, -dr)
	var angle_deg := rad_to_deg(angle_rad)
	if angle_deg < 0.0:
		angle_deg += 360.0
	var sector := int(floor((angle_deg + 22.5) / 45.0)) % 8
	return sector

# Anti-clipping noise box center clamping:
# Sample center cr uniformly from [max(R, r - R), min(7 - R, r + R)],
# and cc uniformly from [max(R, c - R), min(7 - R, c + R)].
static func sample_noise_box_center(rng: RandomNumberGenerator, src: Vector2i, radius: int) -> Vector2i:
	var r := clampi(src.x, 0, BOARD_SIZE - 1)
	var c := clampi(src.y, 0, BOARD_SIZE - 1)
	var rad := clampi(radius, 0, 3)
	var min_cr := maxi(rad, r - rad)
	var max_cr := mini(BOARD_SIZE - 1 - rad, r + rad)
	var min_cc := maxi(rad, c - rad)
	var max_cc := mini(BOARD_SIZE - 1 - rad, c + rad)
	var cr := rng.randi_range(min_cr, max_cr) if rng != null else min_cr
	var cc := rng.randi_range(min_cc, max_cc) if rng != null else min_cc
	return Vector2i(cr, cc)

static func noise_box_contains(center: Vector2i, radius: int, pos: Vector2i) -> bool:
	return d_inf(center, pos) <= radius
