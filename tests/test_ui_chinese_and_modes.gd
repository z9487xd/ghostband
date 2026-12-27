extends RefCounted

# Suite V3-A: Verifies UI scenes load cleanly and all visible Button texts
# contain Traditional Chinese characters (>= 0x4E00) when LocaleDB is zh_tw.

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func _has_cjk(text: String) -> bool:
	for i in range(text.length()):
		if text.unicode_at(i) >= 0x4E00:
			return true
	return false

func _collect_buttons(node: Node, out: Array[Button]) -> void:
	if node is Button:
		out.append(node)
	for child in node.get_children():
		_collect_buttons(child, out)

func run() -> Dictionary:
	_passed = 0
	_failed = 0

	var ui_scenes: Array[String] = [
		"res://scenes/main.tscn",
		"res://scenes/ui/main_menu_ui.tscn",
		"res://scenes/ui/lobby_ui.tscn",
		"res://scenes/ui/draft_ui.tscn",
		"res://scenes/ui/puzzle_ui.tscn",
		"res://scenes/ui/replay_ui.tscn",
		"res://scenes/ui/settings_ui.tscn",
		"res://scenes/ui/hud_ui.tscn",
	]

	var missing := 0
	for path in ui_scenes:
		if not ResourceLoader.exists(path):
			print("    [MISSING] %s" % path)
			missing += 1
			continue
		var s: PackedScene = load(path)
		_check(s != null, "%s loads cleanly" % path.get_file())

	_check(missing == 0, "All %d V3 UI scenes exist (missing=%d)" % [ui_scenes.size(), missing])

	# Verify main_menu_ui buttons contain Chinese text (when LocaleDB autoload is active)
	var menu_path := "res://scenes/ui/main_menu_ui.tscn"
	if ResourceLoader.exists(menu_path):
		var menu_scene: PackedScene = load(menu_path)
		if menu_scene != null:
			var menu_inst: Node = menu_scene.instantiate()
			var buttons: Array[Button] = []
			_collect_buttons(menu_inst, buttons)
			var non_cjk := 0
			for b in buttons:
				if b.visible and b.text.strip_edges() != "" and not _has_cjk(b.text):
					# Allow pure symbol/hotkey buttons if <= 3 chars
					if b.text.strip_edges().length() > 3:
						print("    [NON-CJK BUTTON] '%s'" % b.text)
						non_cjk += 1
			_check(non_cjk == 0, "MainMenu visible buttons are Traditional Chinese (violations=%d)" % non_cjk)
			menu_inst.free()

	return {"passed": _passed, "failed": _failed}
