extends RefCounted

# Suite 9 (V2): VFXChoreographer catalog & CameraRig API checks.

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

	# 1. VFXChoreographer key count >= 32
	var vfx_path := "res://scripts/view/vfx_choreographer.gd"
	_check(ResourceLoader.exists(vfx_path), "scripts/view/vfx_choreographer.gd exists")
	if ResourceLoader.exists(vfx_path):
		var vfx_script: GDScript = load(vfx_path)
		_check(vfx_script != null, "vfx_choreographer.gd loads cleanly")
		if vfx_script != null:
			var vfx_node: Node = vfx_script.new()
			if vfx_node != null and vfx_node.has_method("get_supported_vfx_keys"):
				var keys: Array = vfx_node.get_supported_vfx_keys()
				_check(keys.size() >= 32, "VFXChoreographer supports >= 32 VFX keys (got %d)" % keys.size())
			else:
				_check(false, "VFXChoreographer implements get_supported_vfx_keys()")
			if vfx_node != null:
				vfx_node.free()

	# 2. CameraRig API checks
	var cam_path := "res://scripts/view/camera_rig.gd"
	_check(ResourceLoader.exists(cam_path), "scripts/view/camera_rig.gd exists")
	if ResourceLoader.exists(cam_path):
		var cam_script: GDScript = load(cam_path)
		_check(cam_script != null, "camera_rig.gd loads cleanly")
		if cam_script != null:
			var cam: Node = cam_script.new()
			if cam != null:
				_check(cam.has_method("toggle_view_mode") or cam.has_method("toggle_camera_mode") or cam.has_method("toggle_ortho"), "CameraRig has ortho toggle method")
				_check(cam.has_method("focus_cell") or cam.has_method("focus_world_pos"), "CameraRig has focus method")
				_check(cam.has_method("reset_camera"), "CameraRig has reset_camera method")
				_check(cam.has_method("add_trauma"), "CameraRig has add_trauma method")
				cam.free()

	return {"passed": _passed, "failed": _failed}
