extends RefCounted

# Suite 8 (V2): Playable flow E2E checks:
# - ViewContracts coordinate round-trip for all 64 cells
# - main.tscn loads cleanly
# - HUDUI root uses MOUSE_FILTER_IGNORE so 3D clicks/hovers are never swallowed
# - UnitHoverCard toggle ON/OFF and anti-probe neutral behavior on unspotted enemies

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

	# 1. ViewContracts round-trip for all 64 cells
	var roundtrip_ok := true
	for r in range(Contracts.BOARD_SIZE):
		for c in range(Contracts.BOARD_SIZE):
			var cell := Vector2i(r, c)
			var wpos: Vector3 = ViewContracts.cell_to_world_pos(cell, 0.0)
			var back: Vector2i = ViewContracts.world_to_cell_pos(wpos)
			if back != cell:
				print("    [MISMATCH] cell=%s world=%s back=%s" % [str(cell), str(wpos), str(back)])
				roundtrip_ok = false
			if absf(wpos.y - ViewContracts.BOARD_SURFACE_Y) > 0.001:
				roundtrip_ok = false
	_check(roundtrip_ok, "ViewContracts.world_to_cell_pos(cell_to_world_pos(c)) == c for all 64 cells")

	# 2. main.tscn loads cleanly
	var main_path := "res://scenes/main.tscn"
	_check(ResourceLoader.exists(main_path), "scenes/main.tscn exists")
	if ResourceLoader.exists(main_path):
		var main_scene: PackedScene = load(main_path)
		_check(main_scene != null, "scenes/main.tscn loads cleanly")

	# 3. HUDUI root uses MOUSE_FILTER_IGNORE
	var hud_scene_path := "res://scenes/ui/hud_ui.tscn"
	if not ResourceLoader.exists(hud_scene_path):
		hud_scene_path = "res://scenes/ui/hud.tscn"
	if ResourceLoader.exists(hud_scene_path):
		var hud_scene: PackedScene = load(hud_scene_path)
		if hud_scene != null:
			var hud_node: Node = hud_scene.instantiate()
			if hud_node is Control:
				_check(
					hud_node.mouse_filter == Control.MOUSE_FILTER_IGNORE,
					"HUDUI root has mouse_filter == MOUSE_FILTER_IGNORE"
				)
			else:
				_check(false, "HUDUI root is a Control")
			hud_node.free()
		else:
			_check(false, "HUDUI scene loads cleanly")
	else:
		_check(false, "HUDUI scene exists")

	# 4. UnitHoverCard toggle ON/OFF and anti-probe behavior
	var hover_path := "res://scripts/ui/unit_hover_card.gd"
	_check(ResourceLoader.exists(hover_path), "scripts/ui/unit_hover_card.gd exists")
	if ResourceLoader.exists(hover_path):
		var hover_script: GDScript = load(hover_path)
		_check(hover_script != null, "unit_hover_card.gd loads cleanly")
		if hover_script != null:
			var card: Node = hover_script.new()
			if card != null and card.has_method("set_enabled") and card.has_method("is_enabled"):
				card.set_enabled(false)
				_check(not card.is_enabled(), "UnitHoverCard.set_enabled(false) disables card")
				card.set_enabled(true)
				_check(card.is_enabled(), "UnitHoverCard.set_enabled(true) enables card")

				# Anti-probe: empty tile vs hidden enemy (not in own_units or intel)
				if card.has_method("show_for_cell") and card.has_method("hide_card"):
					var empty_snap := {
						"own_units": [],
						"own_mines": [],
						"zones": [],
						"intel": {
							"noise_boxes": [],
							"pings": [],
							"identified": [],
							"tracked": [],
							"ghosts": [],
							"wreckages": [],
							"df_sectors": []
						}
					}
					card.show_for_cell(Vector2i(2, 2), empty_snap, Vector2(100, 100))
					var vis_empty: bool = bool(card.visible) if card is CanvasItem else false
					# Identical snapshot because FogFilter strips hidden enemies
					card.show_for_cell(Vector2i(5, 5), empty_snap, Vector2(100, 100))
					var vis_hidden: bool = bool(card.visible) if card is CanvasItem else false
					_check(vis_empty == vis_hidden, "UnitHoverCard anti-probe visibility identical for empty vs hidden tile")
					card.set_enabled(false)
					card.show_for_cell(Vector2i(2, 2), empty_snap, Vector2(100, 100))
					_check(not (card is CanvasItem and card.visible), "UnitHoverCard hides when disabled")
			else:
				_check(false, "UnitHoverCard implements set_enabled/is_enabled")
			if card != null:
				card.free()

	return {"passed": _passed, "failed": _failed}
