class_name VFXChoreographer
extends Node3D

const SHADER_BEAM := preload("res://shaders/vfx_beam.gdshader")
const SHADER_SHOCKWAVE := preload("res://shaders/vfx_shockwave.gdshader")
const SHADER_SMOKE := preload("res://shaders/vfx_smoke_plume.gdshader")
const SHADER_ARC := preload("res://shaders/vfx_electric_arc.gdshader")
const SHADER_SCAN := preload("res://shaders/vfx_scan_sweep.gdshader")
const SHADER_DOME := preload("res://shaders/vfx_barrier_dome.gdshader")

const SUPPORTED_KEYS: Array[String] = [
	# 17 unit skills
	"CMD-01", "REG-01", "REG-02", "REG-03", "REG-04",
	"AST-01", "AST-02", "AST-03",
	"DEF-01", "DEF-02", "DEF-03",
	"SUP-01", "SUP-02", "SUP-03",
	"RCN-01", "RCN-02", "RCN-03",
	# 10 tactical cards
	"CRD-01", "CRD-02", "CRD-03", "CRD-04", "CRD-05",
	"CRD-06", "CRD-07", "CRD-08", "CRD-09", "CRD-10",
	# Combat & intel cues
	"BASIC_ATTACK", "EMPTY_WHIFF", "WALL_RICOCHET", "ENEMY_THUD",
	"SHIELD_SHATTER", "KILL_STATIC", "APS_INTERCEPT",
	"MINE_DETONATE", "CONTACT_COLLISION", "RELAY_PULSE", "GRAZE_SLOWMO"
]

var _board_view: Node3D
var _camera_rig: Node3D

func setup(board_view: Node3D, camera_rig: Node3D) -> void:
	_board_view = board_view
	_camera_rig = camera_rig

func get_supported_vfx_keys() -> Array[String]:
	return SUPPORTED_KEYS.duplicate()

func play_batch(events: Array) -> int:
	var count: int = 0
	for ev in events:
		if ev is Dictionary:
			if play_event(ev as Dictionary) != null:
				count += 1
	return count

func play_event(ev: Dictionary) -> Node3D:
	if bool(ev.get("graze", false)):
		spawn_by_key("GRAZE_SLOWMO", Contracts.arr_to_vec(ev.get("to", [3, 3])), Contracts.arr_to_vec(ev.get("to", [3, 3])), ev)
	var key: String = String(ev.get("vfx_key", ev.get("skill_id", ev.get("card_id", ev.get("type", "")))))
	var origin: Vector2i = Contracts.arr_to_vec(ev.get("from", ev.get("origin", ev.get("turret_pos", [-1, -1]))))
	var target: Vector2i = Contracts.arr_to_vec(ev.get("to", ev.get("center", ev.get("target_pos", ev.get("pos", origin)))))
	if origin.x < 0:
		origin = target if target.x >= 0 else Vector2i(3, 3)
	if target.x < 0:
		target = origin
	if key == "SNIPER_SHOT":
		key = "AST-02"
	elif key == "MORTAR_FIRE":
		key = "AST-01"
	elif key == "FLASHBANG":
		key = "AST-03"
	if key == "":
		return null
	return spawn_by_key(key, origin, target, ev)

func spawn_by_key(vfx_key: String, origin_cell: Vector2i, target_cell: Vector2i, _extra: Dictionary = {}) -> Node3D:
	var origin_w: Vector3 = ViewContracts.cell_to_world_pos(origin_cell, 0.35)
	var target_w: Vector3 = ViewContracts.cell_to_world_pos(target_cell, 0.35)
	if _board_view != null and _board_view.has_method("cell_to_world"):
		origin_w = _board_view.call("cell_to_world", origin_cell, 0.35)
		target_w = _board_view.call("cell_to_world", target_cell, 0.35)

	var fx_root := Node3D.new()
	fx_root.name = "VFX_" + vfx_key.replace("-", "_")
	add_child(fx_root)

	match vfx_key:
		"AST-02", "BASIC_ATTACK":
			_add_beam(fx_root, origin_w, target_w, Color(0.95, 0.78, 0.38, 0.95), 0.032, 0.22)
			_add_shockwave(fx_root, target_w, 0.55, Color(0.92, 0.58, 0.26, 0.85), 0.28)
		"AST-01", "CRD-04":
			_add_arc(fx_root, origin_w, target_w, 2.5, Color(0.90, 0.52, 0.22, 0.90), 0.42)
			_add_shockwave(fx_root, target_w, 1.35, Color(0.86, 0.36, 0.18, 0.88), 0.45)
			_add_smoke(fx_root, target_w, 1.2, 0.75)
			_add_trauma(0.22)
		"AST-03":
			_add_shockwave(fx_root, target_w, 1.45, Color(0.94, 0.92, 0.84, 0.90), 0.30)
			_add_smoke(fx_root, target_w, 0.95, 0.55)
		"DEF-03", "APS_INTERCEPT":
			_add_lightning(fx_root, origin_w, target_w, Color(0.45, 0.82, 0.92, 0.95), 0.26)
			_add_dome(fx_root, origin_w, 0.65, Color(0.35, 0.72, 0.82, 0.50), 0.32)
		"REG-01", "DEF-02", "CRD-05":
			_add_scan_sweep(fx_root, target_w, 1.65, Color(0.35, 0.68, 0.76, 0.78), 0.55)
			_add_lightning(fx_root, origin_w, target_w, Color(0.38, 0.74, 0.84, 0.85), 0.30)
		"REG-02", "SUP-02":
			_add_dome(fx_root, target_w, 0.52, Color(0.52, 0.76, 0.42, 0.52), 0.45)
			_add_shockwave(fx_root, target_w, 0.75, Color(0.58, 0.82, 0.46, 0.75), 0.35)
		"REG-03", "DEF-01":
			_add_dome(fx_root, target_w, 0.58, Color(0.35, 0.62, 0.72, 0.58), 0.50)
		"RCN-01", "RCN-02", "RCN-03", "REG-04", "CMD-01", "CRD-01", "CRD-02", "CRD-03":
			_add_scan_sweep(fx_root, target_w, 1.55, Color(0.345, 0.608, 0.651, 0.72), 0.52)
			_add_reticle(fx_root, target_w, Color(0.784, 0.541, 0.180, 0.88), 0.55)
		"CRD-06", "CRD-07":
			_add_smoke(fx_root, target_w, 2.2, 0.85)
		"CRD-08", "CRD-09", "CRD-10", "SUP-01", "SUP-03":
			_add_reticle(fx_root, target_w, Color(0.62, 0.72, 0.42, 0.90), 0.45)
			_add_shockwave(fx_root, target_w, 0.85, Color(0.784, 0.541, 0.180, 0.75), 0.32)
		"MINE_DETONATE":
			_add_shockwave(fx_root, target_w, 1.55, Color(0.92, 0.38, 0.16, 0.92), 0.38)
			_add_smoke(fx_root, target_w, 1.4, 0.78)
			_add_trauma(0.28)
		"SHIELD_SHATTER":
			_add_dome(fx_root, target_w, 0.68, Color(0.45, 0.82, 0.92, 0.75), 0.25)
			_add_lightning(fx_root, target_w + Vector3(-0.3, 0.2, 0), target_w + Vector3(0.3, 0.4, 0), Color(0.55, 0.88, 0.95, 0.95), 0.24)
		"KILL_STATIC":
			_add_reticle(fx_root, target_w, Color(0.84, 0.24, 0.20, 0.95), 0.45)
			_add_shockwave(fx_root, target_w, 1.15, Color(0.72, 0.22, 0.18, 0.88), 0.40)
			_add_trauma(0.18)
		"GRAZE_SLOWMO":
			_add_reticle(fx_root, target_w, Color(0.92, 0.72, 0.24, 0.95), 0.75)
			_add_trauma(0.14)
		_:
			_add_shockwave(fx_root, target_w, 0.75, Color(0.784, 0.541, 0.180, 0.80), 0.32)

	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(fx_root.queue_free)
	return fx_root

func _add_beam(parent: Node3D, a: Vector3, b: Vector3, col: Color, half_w: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_beam_ribbon(a, b, half_w)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_BEAM
	mat.set_shader_parameter("beam_color", col)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, dur)

func _add_arc(parent: Node3D, a: Vector3, b: Vector3, h: float, col: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_arc_ribbon(a, b, h, 0.03, 16)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_BEAM
	mat.set_shader_parameter("beam_color", col)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, dur)

func _add_lightning(parent: Node3D, a: Vector3, b: Vector3, col: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_lightning_strip(a, b, 0.035, 10, 0.14)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_ARC
	mat.set_shader_parameter("arc_color", col)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, dur)

func _add_shockwave(parent: Node3D, pos: Vector3, size: float, col: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_quad(size, size)
	mi.position = Vector3(pos.x, ViewContracts.BOARD_SURFACE_Y + 0.06, pos.z)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SHOCKWAVE
	mat.set_shader_parameter("ring_color", col)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("radius_t", lerpf(0.15, 0.96, v))
		mat.set_shader_parameter("fade", 1.0 - v)
	, 0.0, 1.0, dur)

func _add_smoke(parent: Node3D, pos: Vector3, size: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_quad(size, size)
	mi.position = Vector3(pos.x, ViewContracts.BOARD_SURFACE_Y + 0.12, pos.z)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SMOKE
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("density", 1.0 - v), 0.0, 1.0, dur)

func _add_scan_sweep(parent: Node3D, pos: Vector3, size: float, col: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_quad(size, size)
	mi.position = Vector3(pos.x, ViewContracts.BOARD_SURFACE_Y + 0.055, pos.z)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SCAN
	mat.set_shader_parameter("sweep_color", col)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("sweep_angle", v * TAU)
		mat.set_shader_parameter("fade", 1.0 - v * 0.85)
	, 0.0, 1.0, dur)

func _add_dome(parent: Node3D, pos: Vector3, radius: float, col: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_barrier_dome(radius, 12, 5)
	mi.position = Vector3(pos.x, ViewContracts.BOARD_SURFACE_Y + 0.02, pos.z)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_DOME
	mat.set_shader_parameter("dome_color", col)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", 1.0 - v), 0.0, 1.0, dur)

func _add_reticle(parent: Node3D, pos: Vector3, col: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_reticle_bracket(0.45, 0.055)
	mi.position = Vector3(pos.x, ViewContracts.BOARD_SURFACE_Y + 0.07, pos.z)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(1.18, 1.0, 1.18), dur)

func _add_trauma(amount: float) -> void:
	if _camera_rig != null and _camera_rig.has_method("add_trauma"):
		_camera_rig.call("add_trauma", amount)
	elif _camera_rig != null and _camera_rig.has_method("trigger_shake"):
		_camera_rig.call("trigger_shake", amount)
