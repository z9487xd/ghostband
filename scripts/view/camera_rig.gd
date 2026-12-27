class_name CameraRig
extends Node3D

signal view_mode_changed(is_top_down: bool)

const ViewContracts = preload("res://scripts/view/view_contracts.gd")

const DEFAULT_PITCH_DEG := -55.0
const DEFAULT_YAW_DEG := 0.0
const DEFAULT_DISTANCE := 12.2
const DEFAULT_ORTHO_SIZE := 9.8
const MIN_PITCH_DEG := -85.0
const MAX_PITCH_DEG := -32.0
const MIN_DISTANCE := 5.5
const MAX_DISTANCE := 19.0
const MIN_ORTHO_SIZE := 4.5
const MAX_ORTHO_SIZE := 15.0
const PAN_BOUND := 4.8

@export var move_speed: float = 8.0
@export var orbit_speed: float = 1.65
@export var zoom_factor: float = 0.12
@export var transition_speed: float = 7.5
@export var drag_orbit_sensitivity: float = 0.32

var is_top_down: bool = false
var _cam: Camera3D

var _target_pitch_deg: float = DEFAULT_PITCH_DEG
var _current_pitch_deg: float = DEFAULT_PITCH_DEG
var _target_yaw_deg: float = DEFAULT_YAW_DEG
var _current_yaw_deg: float = DEFAULT_YAW_DEG
var _target_distance: float = DEFAULT_DISTANCE
var _current_distance: float = DEFAULT_DISTANCE
var _target_ortho_size: float = DEFAULT_ORTHO_SIZE
var _current_ortho_size: float = DEFAULT_ORTHO_SIZE
var _target_pan: Vector3 = Vector3(0.0, ViewContracts.BOARD_SURFACE_Y, 0.0)
var _current_pan: Vector3 = Vector3(0.0, ViewContracts.BOARD_SURFACE_Y, 0.0)

var _pan_dragging: bool = false
var _orbit_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _zoom_pulse: float = 0.0


func _ready() -> void:
	_cam = get_node_or_null("Camera3D") as Camera3D
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "Camera3D"
		add_child(_cam)
	_cam.fov = 38.0
	_cam.near = 0.1
	_cam.far = 120.0
	_cam.current = true
	_apply_transform()


func toggle_view_mode() -> bool:
	set_top_down(not is_top_down)
	return is_top_down


func set_top_down(top_down: bool) -> void:
	if is_top_down == top_down:
		return
	is_top_down = top_down
	if is_top_down:
		_target_pitch_deg = -89.8
		_target_yaw_deg = 0.0
		if _cam != null:
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = _current_ortho_size
	else:
		_target_pitch_deg = DEFAULT_PITCH_DEG
		if _cam != null:
			_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			_cam.fov = 38.0
	view_mode_changed.emit(is_top_down)


func reset_camera() -> void:
	_target_pan = Vector3(0.0, ViewContracts.BOARD_SURFACE_Y, 0.0)
	_target_yaw_deg = DEFAULT_YAW_DEG
	if is_top_down:
		_target_pitch_deg = -89.8
		_target_ortho_size = DEFAULT_ORTHO_SIZE
	else:
		_target_pitch_deg = DEFAULT_PITCH_DEG
		_target_distance = DEFAULT_DISTANCE


func focus_cell(cell: Vector2i) -> void:
	if cell.x < 0 or cell.x >= 8 or cell.y < 0 or cell.y >= 8:
		return
	focus_world(ViewContracts.cell_to_world_pos(cell, 0.0))


func focus_world(world_pos: Vector3) -> void:
	_target_pan.x = clampf(world_pos.x, -PAN_BOUND, PAN_BOUND)
	_target_pan.y = ViewContracts.BOARD_SURFACE_Y
	_target_pan.z = clampf(world_pos.z, -PAN_BOUND, PAN_BOUND)
	if is_top_down:
		_target_ortho_size = clampf(_target_ortho_size, MIN_ORTHO_SIZE, 7.2)
	else:
		_target_distance = clampf(_target_distance, MIN_DISTANCE, 9.2)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + maxf(0.0, amount), 0.0, 1.0)


func trigger_shake(strength: float = 0.18) -> void:
	add_trauma(clampf(strength * 2.2, 0.0, 1.0))


func trigger_graze_pulse() -> void:
	_zoom_pulse = 1.0


func get_camera() -> Camera3D:
	return _cam


func get_target_pan() -> Vector3:
	return _target_pan


func get_target_distance() -> float:
	return _target_distance


func get_target_pitch_deg() -> float:
	return _target_pitch_deg


func get_target_yaw_deg() -> float:
	return _target_yaw_deg


func pan_by(local_delta: Vector2) -> void:
	var yaw_rad := deg_to_rad(_current_yaw_deg)
	var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var fwd := Vector3(sin(yaw_rad), 0.0, cos(yaw_rad))
	_target_pan += right * local_delta.x + fwd * local_delta.y
	_clamp_pan()


func orbit_by(yaw_delta_deg: float, pitch_delta_deg: float) -> void:
	_target_yaw_deg = wrapf(_target_yaw_deg + yaw_delta_deg, -180.0, 180.0)
	if not is_top_down:
		_target_pitch_deg = clampf(_target_pitch_deg + pitch_delta_deg, MIN_PITCH_DEG, MAX_PITCH_DEG)


func zoom_by(steps: float) -> void:
	var mult := pow(1.0 - zoom_factor, steps)
	if is_top_down:
		_target_ortho_size = clampf(_target_ortho_size * mult, MIN_ORTHO_SIZE, MAX_ORTHO_SIZE)
	else:
		_target_distance = clampf(_target_distance * mult, MIN_DISTANCE, MAX_DISTANCE)


func _clamp_pan() -> void:
	_target_pan.x = clampf(_target_pan.x, -PAN_BOUND, PAN_BOUND)
	_target_pan.y = ViewContracts.BOARD_SURFACE_Y
	_target_pan.z = clampf(_target_pan.z, -PAN_BOUND, PAN_BOUND)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_V:
			toggle_view_mode()
		elif event.keycode == KEY_R:
			reset_camera()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_pan_dragging = mb.pressed
			_last_mouse_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed and mb.pressed:
			_pan_dragging = true
			_last_mouse_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_pan_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
			_last_mouse_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(-1.0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _pan_dragging:
			var delta: Vector2 = mm.position - _last_mouse_pos
			_last_mouse_pos = mm.position
			var scale_factor := (_current_distance * 0.0014) if not is_top_down else (_current_ortho_size * 0.0016)
			pan_by(Vector2(-delta.x * scale_factor, -delta.y * scale_factor))
		elif _orbit_dragging and not is_top_down:
			var delta: Vector2 = mm.position - _last_mouse_pos
			_last_mouse_pos = mm.position
			orbit_by(-delta.x * drag_orbit_sensitivity, -delta.y * drag_orbit_sensitivity)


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
		pan_by(input_vec * move_speed * delta)

	if not is_top_down:
		if Input.is_key_pressed(KEY_Q):
			_target_yaw_deg = wrapf(_target_yaw_deg - rad_to_deg(orbit_speed) * delta, -180.0, 180.0)
		if Input.is_key_pressed(KEY_E):
			_target_yaw_deg = wrapf(_target_yaw_deg + rad_to_deg(orbit_speed) * delta, -180.0, 180.0)

	var w: float = clampf(transition_speed * delta, 0.0, 1.0)
	_current_pitch_deg = lerpf(_current_pitch_deg, _target_pitch_deg, w)
	var yaw_rad := lerp_angle(deg_to_rad(_current_yaw_deg), deg_to_rad(_target_yaw_deg), w)
	_current_yaw_deg = rad_to_deg(yaw_rad)
	_current_distance = lerpf(_current_distance, _target_distance, w)
	_current_ortho_size = lerpf(_current_ortho_size, _target_ortho_size, w)
	_current_pan = _current_pan.lerp(_target_pan, w)

	_trauma = maxf(0.0, _trauma - delta * 1.65)
	_shake_time += delta * 34.0
	_zoom_pulse = maxf(0.0, _zoom_pulse - delta * 1.8)
	_apply_transform()


func _apply_transform() -> void:
	global_position = _current_pan
	rotation_degrees = Vector3(_current_pitch_deg, _current_yaw_deg, 0.0)
	if _cam != null:
		var pulse_offset: float = _zoom_pulse * 0.85
		var shake_amt := _trauma * _trauma * 0.24
		var shake_offset := Vector3.ZERO
		if shake_amt > 0.0005:
			shake_offset = Vector3(
				sin(_shake_time * 1.7) * shake_amt,
				cos(_shake_time * 2.3) * shake_amt * 0.8,
				0.0
			)
		_cam.position = Vector3(0.0, 0.0, maxf(4.0, _current_distance - pulse_offset)) + shake_offset
		if is_top_down:
			_cam.size = maxf(4.0, _current_ortho_size - pulse_offset * 0.7)
