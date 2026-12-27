class_name VFXManager3D
extends Node3D

var _camera_rig: Node3D
var _audio_ctrl: Node
var _choreographer: VFXChoreographer
var _graze_active: bool = false

func _ready() -> void:
	_choreographer = VFXChoreographer.new()
	_choreographer.name = "VFXChoreographer"
	add_child(_choreographer)

func setup(camera_rig: Node3D, audio_ctrl: Node, board_view: Node3D = null) -> void:
	_camera_rig = camera_rig
	_audio_ctrl = audio_ctrl
	if _choreographer == null:
		_choreographer = VFXChoreographer.new()
		_choreographer.name = "VFXChoreographer"
		add_child(_choreographer)
	_choreographer.setup(board_view, camera_rig)

func get_choreographer() -> VFXChoreographer:
	return _choreographer

func play_event(ev: Dictionary) -> Node3D:
	if _choreographer == null:
		return null
	return _choreographer.play_event(ev)

func play_batch(events: Array) -> int:
	if _choreographer == null:
		return 0
	return _choreographer.play_batch(events)

func play_tracer(from_world: Vector3, to_world: Vector3, color: Color = Color(0.95, 0.78, 0.42), duration: float = 0.18) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_beam_ribbon(from_world, to_world, 0.028)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tw := create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(mi.queue_free)

func play_mortar_arc(from_world: Vector3, to_world: Vector3, height: float = 2.6, duration: float = 0.45) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_arc_ribbon(from_world, to_world, height, 0.025, 16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.56, 0.24, 0.85)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tw := create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(mi.queue_free)

func play_aps_arc(from_world: Vector3, to_world: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_lightning_strip(from_world, to_world, 0.032, 8, 0.12)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.82, 0.88)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if _audio_ctrl != null and _audio_ctrl.has_method("play_cue"):
		_audio_ctrl.call("play_cue", Contracts.AudioCue.APS_INTERCEPT)
	var tw := create_tween()
	tw.tween_interval(0.24)
	tw.tween_callback(mi.queue_free)

func play_flashbang(world_pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = VFXMeshFactory.create_annulus(0.2, 1.35, 20)
	mi.position = world_pos + Vector3(0.0, 0.08, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.92, 0.90, 0.84, 0.65)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(1.6, 1.0, 1.6), 0.25)
	tw.tween_callback(mi.queue_free)

func trigger_graze_slowmo() -> void:
	if _graze_active:
		return
	_graze_active = true
	if _audio_ctrl != null and _audio_ctrl.has_method("play_cue"):
		_audio_ctrl.call("play_cue", Contracts.AudioCue.GRAZE_HEARTBEAT)
	if _camera_rig != null:
		if _camera_rig.has_method("trigger_graze_pulse"):
			_camera_rig.call("trigger_graze_pulse")
		if _camera_rig.has_method("add_trauma"):
			_camera_rig.call("add_trauma", 0.14)
	Engine.time_scale = 0.25
	get_tree().create_timer(0.8, true, false, true).timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		_graze_active = false
	)
