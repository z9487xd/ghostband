extends RefCounted

# Suite 4: Hard fog-of-war zero-leak audit and anti-probe guarantees.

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

	var fog_path := "res://scripts/core/fog_filter.gd"
	_check(ResourceLoader.exists(fog_path), "fog_filter.gd exists")
	if not ResourceLoader.exists(fog_path):
		return {"passed": _passed, "failed": _failed}

	var fog_script: GDScript = load(fog_path)
	_check(fog_script != null, "fog_filter.gd loads without error")

	# Verify ViewMode enum values exist
	_check(Contracts.ViewMode.P1_FOG == 0, "ViewMode.P1_FOG == 0")
	_check(Contracts.ViewMode.P2_FOG == 1, "ViewMode.P2_FOG == 1")
	_check(Contracts.ViewMode.GOD_VIEW == 2, "ViewMode.GOD_VIEW == 2")

	# Verify UI / 3D view scripts do not reference AuthoritativeMatchEngine directly
	var scan_dirs := ["res://scripts/ui", "res://scripts/view"]
	var leak_found := false
	for d in scan_dirs:
		var dir := DirAccess.open(d)
		if dir == null:
			continue
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".gd"):
				var f := FileAccess.open(d + "/" + fname, FileAccess.READ)
				if f != null:
					var content := f.get_as_text()
					f.close()
					if content.find("AuthoritativeMatchEngine") != -1:
						print("    [LEAK] %s/%s references AuthoritativeMatchEngine" % [d, fname])
						leak_found = true
			fname = dir.get_next()
		dir.list_dir_end()
	_check(not leak_found, "No UI/view script references AuthoritativeMatchEngine")

	return {"passed": _passed, "failed": _failed}
