class_name Camera2DRig
extends Node2D

# Smooth 2D tactical camera rig for the 768x768 comic sandtable.
# Supports auto-fit, WASD/Arrow pan, MMB/RMB drag pan, mouse wheel zoom (0.65..1.85),
# F/double-click cell focus, R reset, and directional impact trauma shake.

const View2DContracts = preload("res://scripts/view2d/view2d_contracts.gd")

const MIN_ZOOM := 0.65
const MAX_ZOOM := 1.85
const PAN_BOUND := 420.0
const BASE_FIT_MARGIN := 170.0

@export var pan_speed: float = 540.0
@export var smooth_speed: float = 10.0
@export var zoom_step: float = 0.14

var _cam: Camera2D
var _target_pos: Vector2 = Vector2.ZERO
var _current_pos: Vector2 = Vector2.ZERO
var _target_zoom: float = 1.0
var _current_zoom: float = 1.0
var _default_zoom: float = 1.0

var _dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _trauma: float = 0.0
var _shake_dir: Vector2 = Vector2.RIGHT
var _shake_time: float = 0.0


func _ready() -> void:
	_cam = get_node_or_null("Camera2D") as Camera2D
	if _cam == null:
		_cam = Camera2D.new()
		_cam.name = "Camera2D"
		add_child(_cam)
	_cam.enabled = true
	_cam.position_smoothing_enabled = false
	_compute_fit_zoom()
	_target_zoom = _default_zoom
	_current_zoom = _default_zoom
	_target_pos = Vector2.ZERO
	_current_pos = Vector2.ZERO
	_apply_transform()

	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_compute_fit_zoom()


func _compute_fit_zoom() -> void:
	var vp := get_viewport()
	if vp == null:
		_default_zoom = 1.0
		return
	var sz := vp.get_visible_rect().size
	if sz.x < 10.0 or sz.y < 10.0:
		_default_zoom = 1.0
		return
	var zx := (sz.x - BASE_FIT_MARGIN * 1.4) / View2DContracts.BOARD_PX
	var zy := (sz.y - BASE_FIT_MARGIN * 1.4) / View2DContracts.BOARD_PX
	_default_zoom = clampf(minf(zx, zy), MIN_ZOOM, MAX_ZOOM)


func get_camera() -> Camera2D:
	return _cam


func get_target_pos() -> Vector2:
	return _target_pos


func get_target_zoom() -> float:
	return _target_zoom


func pan_by(delta_world: Vector2) -> void:
	_target_pos += delta_world
	_clamp_target()


func zoom_by(steps: float) -> void:
	var mult := pow(1.0 + zoom_step, steps)
	_target_zoom = clampf(_target_zoom * mult, MIN_ZOOM, MAX_ZOOM)


func set_zoom_level(z: float) -> void:
	_target_zoom = clampf(z, MIN_ZOOM, MAX_ZOOM)


func focus_cell(cell: Vector2i) -> void:
	if cell.x < 0 or cell.x >= View2DContracts.BOARD_SIZE or cell.y < 0 or cell.y >= View2DContracts.BOARD_SIZE:
		return
	var target := View2DContracts.cell_to_local(cell)
	_target_pos = target
	_target_zoom = clampf(maxf(_default_zoom * 1.25, 1.15), MIN_ZOOM, MAX_ZOOM)
	_clamp_target()


func reset_camera() -> void:
	_compute_fit_zoom()
	_target_pos = Vector2.ZERO
	_target_zoom = _default_zoom


func add_trauma(amount: float, dir: Vector2 = Vector2.ZERO) -> void:
	_trauma = clampf(_trauma + maxf(0.0, amount), 0.0, 1.0)
	if dir.length_squared() > 0.001:
		_shake_dir = dir.normalized()
	else:
		_shake_dir = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()


func _clamp_target() -> void:
	_target_pos.x = clampf(_target_pos.x, -PAN_BOUND, PAN_BOUND)
	_target_pos.y = clampf(_target_pos.y, -PAN_BOUND, PAN_BOUND)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			reset_camera()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			_last_mouse_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(-1.0)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var delta := mm.position - _last_mouse_pos
		_last_mouse_pos = mm.position
		pan_by(-delta / maxf(_current_zoom, 0.25))


func _process(delta: float) -> void:
	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y += 1.0
	if input_vec.length_squared() > 0.0:
		input_vec = input_vec.normalized()
		pan_by(input_vec * (pan_speed / maxf(_current_zoom, 0.4)) * delta)

	var w := clampf(smooth_speed * delta, 0.0, 1.0)
	_current_pos = _current_pos.lerp(_target_pos, w)
	_current_zoom = lerpf(_current_zoom, _target_zoom, w)

	_trauma = maxf(0.0, _trauma - delta * 2.1)
	_shake_time += delta * 42.0
	_apply_transform()


func _apply_transform() -> void:
	var shake_mag := _trauma * _trauma * 18.0
	var shake_offset := Vector2.ZERO
	if shake_mag > 0.05:
		var wave := sin(_shake_time) * 0.7 + cos(_shake_time * 1.9) * 0.3
		shake_offset = _shake_dir * wave * shake_mag + Vector2(cos(_shake_time * 2.7), sin(_shake_time * 3.1)) * shake_mag * 0.35
	position = _current_pos + shake_offset
	if _cam != null:
		_cam.zoom = Vector2(_current_zoom, _current_zoom)
