extends RefCounted

# Suite V3-B: 2D Playable flow E2E checks:
# - View2DContracts 64-cell math round-trip
# - Board2DView / Camera2DRig / GuideBannerUI / UnitHoverCard presence & API
# - HUDUI root MOUSE_FILTER_IGNORE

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

	# 1. View2DContracts 64-cell round-trip
	var roundtrip_ok := true
	for r in range(View2DContracts.BOARD_SIZE):
		for c in range(View2DContracts.BOARD_SIZE):
			var cell := Vector2i(r, c)
			var lp: Vector2 = View2DContracts.cell_to_local(cell)
			var back: Vector2i = View2DContracts.local_to_cell(lp)
			if back != cell:
				print("    [MISMATCH] cell=%s local=%s back=%s" % [str(cell), str(lp), str(back)])
				roundtrip_ok = false
	_check(roundtrip_ok, "View2DContracts.local_to_cell(cell_to_local(c)) == c for all 64 cells")

	# 2. Board2DView scene & script
	var board_scene_path := "res://scenes/battle_2d.tscn"
	_check(ResourceLoader.exists(board_scene_path), "scenes/battle_2d.tscn exists")
	if ResourceLoader.exists(board_scene_path):
		var bs: PackedScene = load(board_scene_path)
		_check(bs != null, "scenes/battle_2d.tscn loads cleanly")
		if bs != null:
			var board: Node = bs.instantiate()
			_check(board.has_method("apply_snapshot"), "Board2DView has apply_snapshot()")
			_check(board.has_method("play_events"), "Board2DView has play_events()")
			_check(board.has_method("set_highlights"), "Board2DView has set_highlights()")
			_check(board.has_method("set_deploy_preview"), "Board2DView has set_deploy_preview()")
			_check(board.has_method("clear_deploy_preview"), "Board2DView has clear_deploy_preview()")
			_check(board.has_method("get_token_nodes"), "Board2DView has get_token_nodes()")
			board.free()

	# 3. HUDUI MOUSE_FILTER_IGNORE
	var hud_path := "res://scenes/ui/hud_ui.tscn"
	if ResourceLoader.exists(hud_path):
		var hs: PackedScene = load(hud_path)
		if hs != null:
			var hud: Node = hs.instantiate()
			if hud is Control:
				_check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE, "HUDUI root has MOUSE_FILTER_IGNORE")
			hud.free()

	# 4. GuideBannerUI & UnitHoverCard
	var guide_path := "res://scripts/ui/guide_banner_ui.gd"
	_check(ResourceLoader.exists(guide_path), "scripts/ui/guide_banner_ui.gd exists")

	var hover_path := "res://scripts/ui/unit_hover_card.gd"
	_check(ResourceLoader.exists(hover_path), "scripts/ui/unit_hover_card.gd exists")
	if ResourceLoader.exists(hover_path):
		var hs_script: GDScript = load(hover_path)
		if hs_script != null:
			var card: Node = hs_script.new()
			if card != null and card.has_method("set_enabled") and card.has_method("is_enabled"):
				card.set_enabled(false)
				_check(not card.is_enabled(), "UnitHoverCard.set_enabled(false) works")
				card.set_enabled(true)
				_check(card.is_enabled(), "UnitHoverCard.set_enabled(true) works")
			if card != null:
				card.free()

	return {"passed": _passed, "failed": _failed}
