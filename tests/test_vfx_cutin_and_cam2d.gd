extends RefCounted

# Suite V3-C: Checks VFX2DChoreographer (>= 38 keys), CutInOverlay2D (14 keys + fast/skip),
# and Camera2DRig API (pan/zoom/focus/reset/shake).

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

	# 1. VFX2DChoreographer
	var vfx_path := "res://scripts/view2d/vfx_2d_choreographer.gd"
	_check(ResourceLoader.exists(vfx_path), "vfx_2d_choreographer.gd exists")
	if ResourceLoader.exists(vfx_path):
		var s: GDScript = load(vfx_path)
		_check(s != null, "vfx_2d_choreographer.gd loads cleanly")
		if s != null:
			var n: Node = s.new()
			if n != null and n.has_method("get_supported_vfx_keys"):
				var keys: Array = n.get_supported_vfx_keys()
				_check(keys.size() >= 38, "VFX2DChoreographer supports >= 38 keys (got %d)" % keys.size())
			else:
				_check(false, "VFX2DChoreographer has get_supported_vfx_keys()")
			if n != null:
				n.free()

	# 2. CutInOverlay2D
	var cutin_path := "res://scripts/view2d/cutin_overlay_2d.gd"
	_check(ResourceLoader.exists(cutin_path), "cutin_overlay_2d.gd exists")
	if ResourceLoader.exists(cutin_path):
		var s: GDScript = load(cutin_path)
		_check(s != null, "cutin_overlay_2d.gd loads cleanly")
		if s != null:
			var n: Node = s.new()
			if n != null and n.has_method("get_supported_cutin_keys"):
				var keys: Array = n.get_supported_cutin_keys()
				_check(keys.size() >= 14, "CutInOverlay2D supports >= 14 keys (got %d)" % keys.size())
				_check(n.has_method("play_cutin"), "CutInOverlay2D has play_cutin()")
				_check(n.has_method("skip_current"), "CutInOverlay2D has skip_current()")
				_check(n.has_method("set_fast_mode"), "CutInOverlay2D has set_fast_mode()")
				_check(n.has_method("is_playing"), "CutInOverlay2D has is_playing()")
			else:
				_check(false, "CutInOverlay2D has get_supported_cutin_keys()")
			if n != null:
				n.free()

	# 3. Camera2DRig
	var cam_path := "res://scripts/view2d/camera_2d_rig.gd"
	_check(ResourceLoader.exists(cam_path), "camera_2d_rig.gd exists")
	if ResourceLoader.exists(cam_path):
		var s: GDScript = load(cam_path)
		_check(s != null, "camera_2d_rig.gd loads cleanly")
		if s != null:
			var n: Node = s.new()
			if n != null:
				_check(n.has_method("focus_cell"), "Camera2DRig has focus_cell()")
				_check(n.has_method("reset_camera"), "Camera2DRig has reset_camera()")
				_check(n.has_method("add_shake") or n.has_method("add_trauma"), "Camera2DRig has shake/trauma method")
				n.free()

	return {"passed": _passed, "failed": _failed}
