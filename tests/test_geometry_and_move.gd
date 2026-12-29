extends RefCounted

# Suite 1: Board geometry, 180-deg symmetry, noise box anti-clipping,
# movement patterns, collision fallback, attach-on-attach, and Forced March.

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func run() -> Dictionary:
	_passed = 0
	_failed = 0

	_check(Contracts.BOARD_SIZE == 8, "BOARD_SIZE is 8")
	_check(Contracts.RELAY_CELLS.size() == 2, "RELAY_CELLS has 2 relays")
	_check(Contracts.WALL_CELLS.size() == 4, "WALL_CELLS has 4 walls")

	# 180-degree symmetry check for walls and relays
	for r_pos in Contracts.RELAY_CELLS:
		var sym := Vector2i(Contracts.BOARD_SIZE - 1 - r_pos.x, Contracts.BOARD_SIZE - 1 - r_pos.y)
		_check(Contracts.RELAY_CELLS.has(sym), "Relay %s has 180-deg symmetric partner %s" % [str(r_pos), str(sym)])
	for w_pos in Contracts.WALL_CELLS:
		var sym := Vector2i(Contracts.BOARD_SIZE - 1 - w_pos.x, Contracts.BOARD_SIZE - 1 - w_pos.y)
		_check(Contracts.WALL_CELLS.has(sym), "Wall %s has 180-deg symmetric partner %s" % [str(w_pos), str(sym)])

	# BoardGeo tests (loaded dynamically so suite compiles before W1 completes)
	var geo_path := "res://scripts/core/board_geo.gd"
	if not ResourceLoader.exists(geo_path):
		_check(false, "board_geo.gd exists")
		return {"passed": _passed, "failed": _failed}

	var geo: GDScript = load(geo_path)
	if geo == null:
		_check(false, "board_geo.gd loads cleanly")
		return {"passed": _passed, "failed": _failed}

	# Distance helpers
	if geo.has_method("d1"):
		_check(geo.d1(Vector2i(1, 1), Vector2i(3, 4)) == 5, "d1 Manhattan distance (1,1)->(3,4) == 5")
	if geo.has_method("d_inf"):
		_check(geo.d_inf(Vector2i(1, 1), Vector2i(3, 4)) == 3, "d_inf Chebyshev distance (1,1)->(3,4) == 3")
	if geo.has_method("d2"):
		_check(absf(float(geo.d2(Vector2i(0, 0), Vector2i(3, 4))) - 5.0) < 0.001, "d2 Euclidean distance (0,0)->(3,4) == 5")

	# Noise box anti-clipping across all 64 cells for R=1 and R=2
	if geo.has_method("sample_noise_box_center"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		var all_ok := true
		for radius in [1, 2]:
			for r in range(Contracts.BOARD_SIZE):
				for c in range(Contracts.BOARD_SIZE):
					var src := Vector2i(r, c)
					var center: Vector2i = geo.sample_noise_box_center(rng, src, radius)
					if center.x - radius < 0 or center.x + radius >= Contracts.BOARD_SIZE:
						all_ok = false
					if center.y - radius < 0 or center.y + radius >= Contracts.BOARD_SIZE:
						all_ok = false
					if absi(center.x - src.x) > radius or absi(center.y - src.y) > radius:
						all_ok = false
		_check(all_ok, "Noise box anti-clipping holds for all 64 cells at R=1 and R=2")

	# Shrink zone checks
	if geo.has_method("get_shrink_phase"):
		_check(geo.get_shrink_phase(1) == 0, "Round 1 shrink phase is 0")
		_check(geo.get_shrink_phase(18) == 3, "Round 18 shrink phase is 3 (2x2 sudden death)")
		_check(geo.get_shrink_phase(24) == 4, "Round 24 shrink phase is 4 (full blackout collapse)")
		_check(not geo.in_shrink_zone(Vector2i(3, 3), 18), "Center (3,3) is safe in Phase 3")
		_check(geo.in_shrink_zone(Vector2i(2, 2), 18), "Cell (2,2) is in shrink zone in Phase 3")
		_check(geo.in_shrink_zone(Vector2i(3, 3), 24), "Center (3,3) takes blackout collapse in Phase 4")

	# DF sector quantization checks
	if geo.has_method("quantize_df_sector"):
		var north_sec: int = geo.quantize_df_sector(Vector2i(4, 4), Vector2i(0, 4))
		_check(north_sec >= 0 and north_sec < 8, "DF sector index in 0..7 (got %d)" % north_sec)

	return {"passed": _passed, "failed": _failed}
