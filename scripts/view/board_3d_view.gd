class_name Board3DView
extends Node3D

signal cell_clicked(cell: Vector2i, button_index: int)
signal cell_double_clicked(cell: Vector2i)
signal cell_hovered(cell: Vector2i)
signal unit_selected(unit_id: String)

const Contracts = preload("res://scripts/core/contracts.gd")
const ViewContracts = preload("res://scripts/view/view_contracts.gd")
const UnitToken3D = preload("res://scripts/view/unit_token_3d.gd")

const BOARD_SIZE := Contracts.BOARD_SIZE

@onready var terrain_root: Node3D = $TerrainRoot
@onready var intel_layer: Node3D = $IntelLayer3D
@onready var highlights_root: Node3D = $HighlightsRoot
@onready var units_root: Node3D = $UnitsRoot
@onready var preview_root: Node3D = $DeployPreviewRoot
@onready var vfx_manager: Node3D = $VFXManager3D
@onready var camera_rig: Node3D = $CameraRig
@onready var input_ctrl: Node = $InputController
@onready var audio_ctrl: Node = $AudioController

var _unit_tokens: Dictionary = {}
var _deploy_tokens: Array[Node3D] = []
var _selected_unit_id: String = ""
var _last_snapshot: Dictionary = {}
var _highlight_quad: ArrayMesh
var _vfx_choreographer: Node = null


func _ready() -> void:
	_highlight_quad = _create_flat_quad(0.92, 0.92)
	if highlights_root == null:
		highlights_root = Node3D.new()
		highlights_root.name = "HighlightsRoot"
		add_child(highlights_root)
	if preview_root == null:
		preview_root = Node3D.new()
		preview_root.name = "DeployPreviewRoot"
		add_child(preview_root)

	if input_ctrl != null:
		input_ctrl.call("setup", camera_rig)
		input_ctrl.connect("cell_hovered", func(c: Vector2i) -> void:
			cell_hovered.emit(c)
		)
		input_ctrl.connect("cell_clicked", func(c: Vector2i, btn: int) -> void:
			_handle_cell_clicked(c, btn)
		)
		input_ctrl.connect("cell_double_clicked", func(c: Vector2i) -> void:
			focus_cell(c)
			cell_double_clicked.emit(c)
		)

	if vfx_manager != null and vfx_manager.has_method("setup"):
		vfx_manager.call("setup", camera_rig, audio_ctrl)

	_setup_vfx_choreographer()
	_load_sandtable_terrain()


func _setup_vfx_choreographer() -> void:
	const CHOREO_PATH := "res://scripts/view/vfx_choreographer.gd"
	if not ResourceLoader.exists(CHOREO_PATH):
		return
	var script_res: Script = load(CHOREO_PATH)
	if script_res == null:
		return
	var inst: Variant = script_res.new()
	if inst is Node:
		_vfx_choreographer = inst as Node
		_vfx_choreographer.name = "VFXChoreographer"
		add_child(_vfx_choreographer)
		if _vfx_choreographer.has_method("setup"):
			_vfx_choreographer.call("setup", self, camera_rig)


func _load_sandtable_terrain() -> void:
	if terrain_root == null:
		return
	for child in terrain_root.get_children():
		child.queue_free()

	_spawn_model("res://assets/models/sandtable_base.glb", Vector3.ZERO, terrain_root)

	for wall_cell in Contracts.WALL_CELLS:
		var wp := cell_to_world(wall_cell, 0.0)
		_spawn_model("res://assets/models/wall_pillar.glb", wp, terrain_root)

	for relay_cell in Contracts.RELAY_CELLS:
		var rp := cell_to_world(relay_cell, 0.0)
		_spawn_model("res://assets/models/relay_beacon.glb", rp, terrain_root)


func apply_snapshot(snapshot: Dictionary) -> void:
	_last_snapshot = snapshot.duplicate(true)
	if input_ctrl != null and input_ctrl.has_method("set_snapshot"):
		input_ctrl.call("set_snapshot", snapshot)
	if intel_layer != null and intel_layer.has_method("render_snapshot"):
		intel_layer.call("render_snapshot", snapshot)
	_sync_units(snapshot)


func play_events(events: Array, audio_cues: Array) -> void:
	if audio_ctrl != null and audio_ctrl.has_method("play_cue_batch"):
		audio_ctrl.call("play_cue_batch", audio_cues)

	var choreo_handled := false
	if _vfx_choreographer != null and _vfx_choreographer.has_method("play_batch"):
		var count: int = int(_vfx_choreographer.call("play_batch", events))
		choreo_handled = count > 0

	for ev in events:
		if not (ev is Dictionary):
			continue
		if bool(ev.get("graze", false)) and vfx_manager != null and vfx_manager.has_method("trigger_graze_slowmo"):
			vfx_manager.call("trigger_graze_slowmo")

		var etype: String = str(ev.get("type", ""))
		if etype == "MORTAR_FIRE" or etype == "AIRSTRIKE_DETONATE" or etype == "MINE_DETONATE":
			if camera_rig != null and camera_rig.has_method("add_trauma"):
				camera_rig.call("add_trauma", 0.45)

		if choreo_handled or vfx_manager == null:
			continue

		if etype == "APS_INTERCEPT":
			var a := Contracts.arr_to_vec(ev.get("turret_pos", [-1, -1]))
			var b := Contracts.arr_to_vec(ev.get("target_pos", [-1, -1]))
			if a.x >= 0 and b.x >= 0 and vfx_manager.has_method("play_aps_arc"):
				vfx_manager.call("play_aps_arc", cell_to_world(a, 0.55), cell_to_world(b, 0.65))
		elif etype == "SNIPER_SHOT":
			var a := Contracts.arr_to_vec(ev.get("from", [-1, -1]))
			var b := Contracts.arr_to_vec(ev.get("to", [-1, -1]))
			if a.x >= 0 and b.x >= 0 and vfx_manager.has_method("play_tracer"):
				vfx_manager.call("play_tracer", cell_to_world(a, 0.5), cell_to_world(b, 0.5))
				if audio_ctrl != null and audio_ctrl.has_method("play_named"):
					audio_ctrl.call("play_named", "sfx_sniper_shot.wav")
		elif etype == "MORTAR_FIRE":
			var a := Contracts.arr_to_vec(ev.get("from", [-1, -1]))
			var b := Contracts.arr_to_vec(ev.get("to", [-1, -1]))
			if a.x >= 0 and b.x >= 0 and vfx_manager.has_method("play_mortar_arc"):
				vfx_manager.call("play_mortar_arc", cell_to_world(a, 0.5), cell_to_world(b, 0.1))
				if audio_ctrl != null and audio_ctrl.has_method("play_named"):
					audio_ctrl.call("play_named", "sfx_mortar_fire.wav")
		elif etype == "FLASHBANG":
			var b := Contracts.arr_to_vec(ev.get("center", [-1, -1]))
			if b.x >= 0 and vfx_manager.has_method("play_flashbang"):
				vfx_manager.call("play_flashbang", cell_to_world(b, 0.0))
				if audio_ctrl != null and audio_ctrl.has_method("play_named"):
					audio_ctrl.call("play_named", "sfx_flashbang.wav")


func handle_events(events: Array, audio_cues: Array) -> void:
	play_events(events, audio_cues)


func set_highlights(valid_cells: Array, preview_cells: Array, mode: String = "move") -> void:
	if highlights_root == null:
		return
	for c in highlights_root.get_children():
		c.queue_free()

	var valid_col := Color(0.36, 0.68, 0.44, 0.34)
	var preview_col := Color(0.84, 0.66, 0.24, 0.46)
	match mode:
		"attack":
			valid_col = Color(0.78, 0.28, 0.22, 0.38)
			preview_col = Color(0.92, 0.42, 0.26, 0.52)
		"skill", "card":
			valid_col = Color(0.34, 0.62, 0.70, 0.36)
			preview_col = Color(0.82, 0.64, 0.28, 0.50)
		"deploy":
			valid_col = Color(0.38, 0.62, 0.36, 0.28)
			preview_col = Color(0.78, 0.68, 0.32, 0.46)

	for vc in valid_cells:
		var cell := Contracts.arr_to_vec(vc)
		if cell.x >= 0 and cell.x < BOARD_SIZE and cell.y >= 0 and cell.y < BOARD_SIZE:
			_spawn_highlight_tile(cell, valid_col, 0.016)
	for pc in preview_cells:
		var cell := Contracts.arr_to_vec(pc)
		if cell.x >= 0 and cell.x < BOARD_SIZE and cell.y >= 0 and cell.y < BOARD_SIZE:
			_spawn_highlight_tile(cell, preview_col, 0.024)


func set_selected_unit(unit_id: String) -> void:
	_selected_unit_id = unit_id
	for uid in _unit_tokens.keys():
		var tok: UnitToken3D = _unit_tokens[uid] as UnitToken3D
		if tok != null:
			tok.set_selected(str(uid) == unit_id)


func set_deploy_preview(placements: Array, valid_rows: Array) -> void:
	clear_deploy_preview()
	var valid_cells: Array = []
	for r_v in valid_rows:
		var r := int(r_v)
		for c in range(BOARD_SIZE):
			var cell := Vector2i(r, c)
			if not (cell in Contracts.WALL_CELLS):
				valid_cells.append(cell)
	set_highlights(valid_cells, [], "deploy")

	var occ_counts: Dictionary = {}
	for entry in placements:
		if not (entry is Dictionary):
			continue
		var def_id := str(entry.get("def_id", "REG-01"))
		var pos := Contracts.arr_to_vec(entry.get("pos", [-1, -1]))
		if pos.x < 0 or pos.x >= BOARD_SIZE or pos.y < 0 or pos.y >= BOARD_SIZE:
			continue
		var count := int(occ_counts.get(pos, 0))
		occ_counts[pos] = count + 1
		var offset := Vector3.ZERO
		if count == 1:
			offset = Vector3(0.22, 0.0, 0.18)
		var tok := UnitToken3D.new()
		tok.name = "Preview_%s_%d_%d" % [def_id, pos.x, pos.y]
		tok.position = cell_to_world(pos, 0.0)
		preview_root.add_child(tok)
		tok.setup("PREVIEW_" + def_id, def_id, 0, 1, 1, 0, offset, false, {})
		_deploy_tokens.append(tok)


func clear_deploy_preview() -> void:
	if preview_root != null:
		for c in preview_root.get_children():
			c.queue_free()
	_deploy_tokens.clear()


func toggle_camera_mode() -> bool:
	if camera_rig != null and camera_rig.has_method("toggle_view_mode"):
		return bool(camera_rig.call("toggle_view_mode"))
	return false


func focus_cell(cell: Vector2i) -> void:
	if camera_rig != null and camera_rig.has_method("focus_cell"):
		camera_rig.call("focus_cell", cell)


func reset_camera() -> void:
	if camera_rig != null and camera_rig.has_method("reset_camera"):
		camera_rig.call("reset_camera")


func get_camera_rig() -> Node3D:
	return camera_rig


func get_vfx_manager() -> Node3D:
	return vfx_manager


func get_vfx_choreographer() -> Node:
	return _vfx_choreographer


func get_token_nodes() -> Dictionary:
	return _unit_tokens


func cell_to_world(cell: Vector2i, y_offset: float = 0.0) -> Vector3:
	return ViewContracts.cell_to_world_pos(cell, y_offset)


func world_to_cell(world_pos: Vector3) -> Vector2i:
	return ViewContracts.world_to_cell_pos(world_pos)


func grid_to_world(cell: Vector2i, y_offset: float = 0.0) -> Vector3:
	return cell_to_world(cell, y_offset)


func _handle_cell_clicked(cell: Vector2i, button_index: int) -> void:
	if button_index == MOUSE_BUTTON_LEFT and not _last_snapshot.is_empty():
		var own_units: Array = _last_snapshot.get("own_units", [])
		for u in own_units:
			if u is Dictionary and Contracts.arr_to_vec(u.get("pos", [-1, -1])) == cell:
				var uid := str(u.get("id", ""))
				if not uid.is_empty():
					set_selected_unit(uid)
					unit_selected.emit(uid)
					break
	cell_clicked.emit(cell, button_index)


func _sync_units(snapshot: Dictionary) -> void:
	if units_root == null:
		return
	for c in units_root.get_children():
		c.queue_free()
	_unit_tokens.clear()

	# Clear deploy preview once real snapshot units appear.
	var own_units: Array = snapshot.get("own_units", [])
	if not own_units.is_empty() and int(snapshot.get("phase", 0)) >= Contracts.Phase.SUPPLY:
		clear_deploy_preview()

	var observer: int = int(snapshot.get("observer", 0))
	var own_owner: int = observer if observer <= 1 else 0
	for u in own_units:
		if not (u is Dictionary):
			continue
		var uid: String = str(u.get("id", ""))
		var def_id: String = str(u.get("def_id", "REG-01"))
		var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
		if pos.x < 0:
			continue
		var hp: int = int(u.get("hp", 1))
		var max_hp: int = int(u.get("max_hp", hp))
		var shield: int = int(u.get("shield", 0))
		var statuses: Dictionary = u.get("statuses", {}) if u.get("statuses", {}) is Dictionary else {}
		var attached_to: String = str(u.get("attached_to", ""))
		var has_attached: bool = str(u.get("attached_unit", "")) != ""
		var offset := Vector3.ZERO
		if attached_to != "":
			offset = Vector3(0.22, 0.0, 0.18)
		elif has_attached:
			offset = Vector3(-0.22, 0.0, -0.18)

		var token := UnitToken3D.new()
		token.name = "Token_%s" % uid
		token.position = cell_to_world(pos, 0.0)
		units_root.add_child(token)
		token.setup(uid, def_id, own_owner, hp, max_hp, shield, offset, false, statuses)
		token.set_selected(uid == _selected_unit_id)
		_unit_tokens[uid] = token

	# Spawn identified enemy figurines using desaturated crimson tint.
	var intel: Dictionary = snapshot.get("intel", {})
	var identified: Array = intel.get("identified", [])
	var enemy_owner: int = 1 - own_owner
	var id_idx := 0
	for entry in identified:
		if not (entry is Dictionary):
			continue
		var pos := Contracts.arr_to_vec(entry.get("pos", [-1, -1]))
		if pos.x < 0:
			continue
		var units: Array = entry.get("units", [])
		for eu_idx in range(units.size()):
			var eu: Variant = units[eu_idx]
			if not (eu is Dictionary):
				continue
			id_idx += 1
			var def_id := str(eu.get("def_id", "REG-01"))
			var hp := int(eu.get("hp", 1))
			var max_hp := int(eu.get("max_hp", hp))
			var shield := int(eu.get("shield", 0))
			var statuses: Dictionary = eu.get("statuses", {}) if eu.get("statuses", {}) is Dictionary else {}
			var offset := Vector3.ZERO
			if units.size() >= 2:
				offset = Vector3(-0.22, 0.0, -0.18) if eu_idx == 0 else Vector3(0.22, 0.0, 0.18)
			var eid := "ID_ENEMY_%d" % id_idx
			var token := UnitToken3D.new()
			token.name = eid
			token.position = cell_to_world(pos, 0.0)
			units_root.add_child(token)
			token.setup(eid, def_id, enemy_owner, hp, max_hp, shield, offset, true, statuses)
			_unit_tokens[eid] = token


func _spawn_highlight_tile(cell: Vector2i, col: Color, y_offset: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _highlight_quad
	mi.position = cell_to_world(cell, y_offset)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	highlights_root.add_child(mi)


func _create_flat_quad(w: float, d: float) -> ArrayMesh:
	var hw := w * 0.5
	var hd := d * 0.5
	var verts := PackedVector3Array([
		Vector3(-hw, 0.0, -hd),
		Vector3(hw, 0.0, -hd),
		Vector3(hw, 0.0, hd),
		Vector3(-hw, 0.0, hd)
	])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _spawn_model(path: String, pos: Vector3, parent: Node3D) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst != null:
		inst.position = pos
		parent.add_child(inst)
