class_name InputController
extends Node

signal cell_hovered(cell: Vector2i)
signal cell_clicked(cell: Vector2i, button_index: int)
signal cell_double_clicked(cell: Vector2i)

const Contracts = preload("res://scripts/core/contracts.gd")
const BoardGeo = preload("res://scripts/core/board_geo.gd")
const ViewContracts = preload("res://scripts/view/view_contracts.gd")

@export var board_size: int = Contracts.BOARD_SIZE

var hovered_cell: Vector2i = Vector2i(-1, -1)
var _camera_rig: Node3D
var _snapshot: Dictionary = {}
var _action_mode: String = "SELECT"
var _selected_unit: Dictionary = {}
var _legal_cells: Dictionary = {}
var _lmb_down_pos: Vector2 = Vector2.ZERO
var _lmb_dragging_pan: bool = false


func setup(camera_rig: Node3D) -> void:
	_camera_rig = camera_rig


func set_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_rebuild_legal_cells()


func set_action_mode(mode: String, selected_unit: Dictionary = {}, legal_override: Array = []) -> void:
	_action_mode = mode
	_selected_unit = selected_unit
	_legal_cells.clear()
	if not legal_override.is_empty():
		for c in legal_override:
			_legal_cells[Contracts.arr_to_vec(c)] = true
	else:
		_rebuild_legal_cells()


# Strictly anti-probe: computes legality ONLY from ClientViewSnapshot + BoardGeo.
# Never inspects any hidden enemy unit position.
func _rebuild_legal_cells() -> void:
	_legal_cells.clear()
	if _snapshot.is_empty():
		return
	if _action_mode == "SELECT":
		return
	if _action_mode == "ANY_NON_WALL":
		for r in range(board_size):
			for c in range(board_size):
				var v := Vector2i(r, c)
				if not BoardGeo.is_wall(v):
					_legal_cells[v] = true
		return
	if _selected_unit.is_empty():
		return
	var origin: Vector2i = Contracts.arr_to_vec(_selected_unit.get("pos", [-1, -1]))
	if origin.x < 0:
		return
	if _action_mode == "BLIND_MELEE":
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				if dr == 0 and dc == 0:
					continue
				var t := origin + Vector2i(dr, dc)
				if BoardGeo.in_bounds(t) and not BoardGeo.is_wall(t):
					_legal_cells[t] = true
	elif _action_mode == "MINE_PLACE":
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var t: Vector2i = origin + d
			if BoardGeo.in_bounds(t) and not BoardGeo.is_wall(t):
				_legal_cells[t] = true
	elif _action_mode == "EM_TAG":
		for r in range(board_size):
			for c in range(board_size):
				var t := Vector2i(r, c)
				if BoardGeo.d_inf(origin, t) <= 3 and not BoardGeo.is_wall(t):
					_legal_cells[t] = true


func is_cell_legal(cell: Vector2i) -> bool:
	if _legal_cells.is_empty():
		return BoardGeo.in_bounds(cell)
	return _legal_cells.has(cell)


func screen_to_grid(screen_pos: Vector2) -> Vector2i:
	if _camera_rig == null:
		return Vector2i(-1, -1)
	var cam: Camera3D = null
	if _camera_rig.has_method("get_camera"):
		cam = _camera_rig.call("get_camera") as Camera3D
	if cam == null:
		return Vector2i(-1, -1)
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, ViewContracts.BOARD_SURFACE_Y)
	var hit: Variant = plane.intersects_ray(from, dir)
	if hit == null:
		return Vector2i(-1, -1)
	return ViewContracts.world_to_cell_pos(hit as Vector3)


func grid_to_world(cell: Vector2i, y_offset: float = 0.0) -> Vector3:
	return ViewContracts.cell_to_world_pos(cell, y_offset)


func _is_pointer_over_ui() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	return vp.gui_get_hovered_control() != null


func _unhandled_input(event: InputEvent) -> void:
	if _is_pointer_over_ui():
		if hovered_cell != Vector2i(-1, -1):
			hovered_cell = Vector2i(-1, -1)
			cell_hovered.emit(hovered_cell)
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var cell := screen_to_grid(mm.position)
		if cell != hovered_cell:
			hovered_cell = cell
			cell_hovered.emit(hovered_cell)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_lmb_down_pos = mb.position
				_lmb_dragging_pan = mb.shift_pressed
				if mb.double_click and not mb.shift_pressed:
					var dcell := screen_to_grid(mb.position)
					if dcell.x >= 0:
						cell_double_clicked.emit(dcell)
			else:
				if not _lmb_dragging_pan and mb.position.distance_to(_lmb_down_pos) < 8.0:
					var cell := screen_to_grid(mb.position)
					if cell.x >= 0:
						cell_clicked.emit(cell, MOUSE_BUTTON_LEFT)
				_lmb_dragging_pan = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var rcell := screen_to_grid(mb.position)
			if rcell.x >= 0:
				cell_clicked.emit(rcell, MOUSE_BUTTON_RIGHT)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F and hovered_cell.x >= 0:
			cell_double_clicked.emit(hovered_cell)
