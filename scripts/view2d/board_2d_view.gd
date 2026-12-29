class_name Board2DView
extends Node2D

# Guaranteed-visible 2D/2.5D 2XKO comic-ink 8x8 sandtable view.
# Implements the full View2DContracts API.

signal cell_clicked(cell: Vector2i, button: int)
signal cell_double_clicked(cell: Vector2i)
signal cell_hovered(cell: Vector2i)
signal unit_selected(unit_id: String)

const Contracts = preload("res://scripts/core/contracts.gd")
const View2DContracts = preload("res://scripts/view2d/view2d_contracts.gd")
const UnitSprite2D = preload("res://scripts/view2d/unit_sprite_2d.gd")
const Camera2DRig = preload("res://scripts/view2d/camera_2d_rig.gd")
const AudioController2D = preload("res://scripts/view2d/audio_controller_2d.gd")

const BOARD_SIZE := View2DContracts.BOARD_SIZE
const TILE_PX := View2DContracts.TILE_PX
const BOARD_PX := View2DContracts.BOARD_PX
const BOARD_HALF := View2DContracts.BOARD_HALF
const COL_LABELS: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "H"]

const CUTIN_EVENT_MAP := {
	"CMD_SCAN": "cutin_cmd_scan",
	"CMD_CLOAK": "cutin_cmd_cloak",
	"MORTAR_FIRE": "cutin_ast_01",
	"SNIPER_SHOT": "cutin_ast_02",
	"FLASHBANG": "cutin_ast_03",
	"REFLECT_SHIELD": "cutin_def_01",
	"JAMMER_ZONE": "cutin_def_02",
	"APS_ACTIVATE": "cutin_def_03",
	"APS_INTERCEPT": "cutin_def_03",
	"DF_SCAN": "cutin_rcn_01",
	"SAR_SCAN": "cutin_rcn_02",
	"EM_TAG": "cutin_rcn_03",
	"EMP_PULSE": "cutin_crd_emp",
	"AIRSTRIKE_DETONATE": "cutin_crd_airstrike",
	"SUPPORT_SKILL": "cutin_support"
}

const SKILL_TO_CUTIN := {
	"cmd_scan": "cutin_cmd_scan",
	"cmd_cloak": "cutin_cmd_cloak",
	"he_mortar": "cutin_ast_01",
	"ap_sniper": "cutin_ast_02",
	"flashbang_breach": "cutin_ast_03",
	"shadow_blink": "cutin_ast_04",
	"em_siphon": "cutin_ast_05",
	"reflect_shield": "cutin_def_01",
	"wideband_jammer": "cutin_def_02",
	"aps_vigilance": "cutin_def_03",
	"shock_ram": "cutin_def_04",
	"chrono_anchor": "cutin_def_05",
	"claymore_mine": "cutin_sup_01",
	"drone_repair": "cutin_sup_02",
	"rappel_relay": "cutin_sup_03",
	"tac_extraction": "cutin_sup_04",
	"med_sweep_wave": "cutin_sup_05",
	"medic_heal": "cutin_reg_02",
	"df_dual_band": "cutin_rcn_01",
	"sar_strip_scan": "cutin_rcn_02",
	"em_tag": "cutin_rcn_03",
	"high_alt_sweep": "cutin_rcn_04",
	"remote_jam_lock": "cutin_rcn_05"
}

const CARD_TO_CUTIN := {
	"CRD-01": "cutin_crd_01",
	"CRD-02": "cutin_crd_02",
	"CRD-03": "cutin_crd_03",
	"CRD-04": "cutin_crd_04",
	"CRD-05": "cutin_crd_05",
	"CRD-06": "cutin_crd_emp",
	"CRD-07": "cutin_crd_airstrike",
	"CRD-08": "cutin_crd_08",
	"CRD-09": "cutin_crd_09",
	"CRD-10": "cutin_crd_10"
}

@onready var backdrop_root: Node2D = $BackdropRoot
@onready var board_root: Node2D = $BoardRoot
@onready var highlight_root: Node2D = $HighlightRoot
@onready var intel_root: Node2D = $IntelRoot
@onready var props_root: Node2D = $PropsRoot
@onready var units_root: Node2D = $UnitsRoot
@onready var preview_root: Node2D = $DeployPreviewRoot
@onready var vfx_root: Node2D = $VFXRoot
@onready var camera_rig: Camera2DRig = $Camera2DRig
@onready var audio_ctrl: AudioController2D = $AudioController2D

var _unit_tokens: Dictionary = {}
var _deploy_tokens: Array[Node2D] = []
var _selected_unit_id: String = ""
var _last_snapshot: Dictionary = {}
var _hovered_cell: Vector2i = Vector2i(-1, -1)
var _hover_outline: Line2D = null
var _intel_layer: Node2D = null
var _vfx_choreo: Node2D = null
var _cutin_overlay: Node = null
var _relay_pips: Dictionary = {}
var _lmb_down_pos: Vector2 = Vector2.ZERO
var _cjk_font: Font = null
var _pending_vfx_events: Array = []
var _pending_audio_cues: Array = []


func _ready() -> void:
	_load_font()
	_build_backdrop()
	_build_board_grid()
	_build_static_props()
	_build_hover_outline()
	_attach_optional_w2_nodes()


func _load_font() -> void:
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_cjk_font = load("res://assets/fonts/msjhbd.ttc") as Font
	elif ResourceLoader.exists("res://assets/fonts/msjh.ttc"):
		_cjk_font = load("res://assets/fonts/msjh.ttc") as Font


var _ambient_sweep: Node2D = null


func _process(delta: float) -> void:
	if _ambient_sweep != null:
		_ambient_sweep.rotation = fmod(_ambient_sweep.rotation + delta * 0.28, TAU)


func _build_backdrop() -> void:
	if backdrop_root == null:
		return
	for c in backdrop_root.get_children():
		c.queue_free()
	backdrop_root.z_index = 0

	var bg := Polygon2D.new()
	bg.color = Color("#070B11")
	bg.polygon = PackedVector2Array([
		Vector2(-2400, -1600),
		Vector2(2400, -1600),
		Vector2(2400, 1600),
		Vector2(-2400, 1600)
	])
	backdrop_root.add_child(bg)

	# Hand-crafted 1920x1080 PyCairo Cold War Subterranean Command Bunker Table
	if ResourceLoader.exists("res://assets/ui/bg_battle_warroom.png"):
		var table_sp := Sprite2D.new()
		table_sp.texture = load("res://assets/ui/bg_battle_warroom.png") as Texture2D
		table_sp.centered = true
		table_sp.position = Vector2.ZERO
		table_sp.scale = Vector2(1.06, 1.06)
		backdrop_root.add_child(table_sp)

	# Subtle live rotating ambient radar sweep needle beneath the 8x8 sandtable
	_ambient_sweep = Node2D.new()
	_ambient_sweep.position = Vector2.ZERO
	var sweep_cone := Polygon2D.new()
	sweep_cone.color = Color(0.18, 0.78, 0.73, 0.055)
	sweep_cone.polygon = PackedVector2Array([
		Vector2.ZERO,
		Vector2(760.0, -210.0),
		Vector2(800.0, 0.0)
	])
	_ambient_sweep.add_child(sweep_cone)
	var sweep_line := Line2D.new()
	sweep_line.width = 2.5
	sweep_line.default_color = Color(0.30, 0.90, 0.92, 0.24)
	sweep_line.points = PackedVector2Array([Vector2.ZERO, Vector2(800.0, 0.0)])
	_ambient_sweep.add_child(sweep_line)
	backdrop_root.add_child(_ambient_sweep)


func _build_board_grid() -> void:
	if board_root == null:
		return
	for c in board_root.get_children():
		c.queue_free()
	board_root.z_index = 1

	# Outer thick comic ink bezel frame + Cold War beveled metal corners
	var bezel := 36.0
	var frame := Polygon2D.new()
	frame.color = View2DContracts.COL_INK
	frame.polygon = PackedVector2Array([
		Vector2(-BOARD_HALF - bezel - 8.0, -BOARD_HALF - bezel - 8.0),
		Vector2(BOARD_HALF + bezel + 8.0, -BOARD_HALF - bezel - 8.0),
		Vector2(BOARD_HALF + bezel + 8.0, BOARD_HALF + bezel + 8.0),
		Vector2(-BOARD_HALF - bezel - 8.0, BOARD_HALF + bezel + 8.0)
	])
	board_root.add_child(frame)

	var inner_frame := Polygon2D.new()
	inner_frame.color = Color("#141D2A")
	inner_frame.polygon = PackedVector2Array([
		Vector2(-BOARD_HALF - bezel, -BOARD_HALF - bezel),
		Vector2(BOARD_HALF + bezel, -BOARD_HALF - bezel),
		Vector2(BOARD_HALF + bezel, BOARD_HALF + bezel),
		Vector2(-BOARD_HALF - bezel, BOARD_HALF + bezel)
	])
	board_root.add_child(inner_frame)

	# Glowing NATO teal / brass registration corner brackets around the 8x8 sandtable
	var b_ext := BOARD_HALF + bezel + 2.0
	for c_dir in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var br := Line2D.new()
		br.width = 5.0
		br.default_color = Color("#2EC4B6") if c_dir.y > 0 else Color("#F2B705")
		br.points = PackedVector2Array([
			Vector2(c_dir.x * (b_ext - 42.0), c_dir.y * b_ext),
			Vector2(c_dir.x * b_ext, c_dir.y * b_ext),
			Vector2(c_dir.x * b_ext, c_dir.y * (b_ext - 42.0))
		])
		board_root.add_child(br)

	var tex_dark: Texture2D = null
	var tex_light: Texture2D = null
	if ResourceLoader.exists("res://assets/sprites/terrain/tile_dark.png"):
		tex_dark = load("res://assets/sprites/terrain/tile_dark.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/terrain/tile_light.png"):
		tex_light = load("res://assets/sprites/terrain/tile_light.png") as Texture2D

	for r in range(BOARD_SIZE):
		for c in range(BOARD_SIZE):
			var center := View2DContracts.cell_to_local(Vector2i(r, c))
			var is_light := ((r + c) % 2 == 0)
			if (is_light and tex_light != null) or ((not is_light) and tex_dark != null):
				var sp := Sprite2D.new()
				sp.texture = tex_light if is_light else tex_dark
				sp.position = center
				sp.centered = true
				var sz := sp.texture.get_size()
				if sz.x > 0.0 and sz.y > 0.0:
					sp.scale = Vector2(TILE_PX / sz.x, TILE_PX / sz.y)
				board_root.add_child(sp)
			else:
				var hw := TILE_PX * 0.5
				var tile := Polygon2D.new()
				tile.color = View2DContracts.COL_TILE_LIGHT if is_light else View2DContracts.COL_TILE_DARK
				tile.polygon = PackedVector2Array([
					center + Vector2(-hw, -hw),
					center + Vector2(hw, -hw),
					center + Vector2(hw, hw),
					center + Vector2(-hw, hw)
				])
				board_root.add_child(tile)

	# Crisp grid ink lines.
	for i in range(BOARD_SIZE + 1):
		var offset := -BOARD_HALF + float(i) * TILE_PX
		var vline := Line2D.new()
		vline.width = 4.0 if (i == 0 or i == BOARD_SIZE) else 2.0
		vline.default_color = View2DContracts.COL_INK if (i == 0 or i == BOARD_SIZE) else View2DContracts.COL_GRID
		vline.points = PackedVector2Array([Vector2(offset, -BOARD_HALF), Vector2(offset, BOARD_HALF)])
		board_root.add_child(vline)

		var hline := Line2D.new()
		hline.width = 4.0 if (i == 0 or i == BOARD_SIZE) else 2.0
		hline.default_color = View2DContracts.COL_INK if (i == 0 or i == BOARD_SIZE) else View2DContracts.COL_GRID
		hline.points = PackedVector2Array([Vector2(-BOARD_HALF, offset), Vector2(BOARD_HALF, offset)])
		board_root.add_child(hline)

	# Bold A-H and 1-8 stencil coordinates along bezel.
	for c in range(BOARD_SIZE):
		var x := (float(c) - 3.5) * TILE_PX
		_add_coord_label(COL_LABELS[c], Vector2(x, -BOARD_HALF - 20.0))
		_add_coord_label(COL_LABELS[c], Vector2(x, BOARD_HALF + 20.0))
	for r in range(BOARD_SIZE):
		var y := (float(r) - 3.5) * TILE_PX
		_add_coord_label(str(r + 1), Vector2(-BOARD_HALF - 20.0, y))
		_add_coord_label(str(r + 1), Vector2(BOARD_HALF + 20.0, y))


func _add_coord_label(txt: String, pos: Vector2) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.position = pos - Vector2(16.0, 12.0)
	lbl.size = Vector2(32.0, 24.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _cjk_font != null:
		lbl.add_theme_font_override("font", _cjk_font)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", View2DContracts.COL_P2_ACCENT)
	board_root.add_child(lbl)


func _build_static_props() -> void:
	if props_root == null:
		return
	for c in props_root.get_children():
		c.queue_free()
	props_root.z_index = 3
	_relay_pips.clear()

	var wall_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/sprites/terrain/wall_monolith.png"):
		wall_tex = load("res://assets/sprites/terrain/wall_monolith.png") as Texture2D

	for wcell in Contracts.WALL_CELLS:
		var pos := View2DContracts.cell_to_local(wcell)
		if wall_tex != null:
			var sp := Sprite2D.new()
			sp.name = "Wall_%d_%d" % [wcell.x, wcell.y]
			sp.texture = wall_tex
			sp.position = pos + Vector2(0.0, -8.0)
			sp.scale = Vector2(0.48, 0.48)
			sp.z_index = 3
			props_root.add_child(sp)
		else:
			var poly := Polygon2D.new()
			poly.color = Color("#2C3544")
			poly.polygon = PackedVector2Array([
				pos + Vector2(-36, -36),
				pos + Vector2(36, -36),
				pos + Vector2(36, 36),
				pos + Vector2(-36, 36)
			])
			props_root.add_child(poly)

	var relay_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/sprites/terrain/relay_tower.png"):
		relay_tex = load("res://assets/sprites/terrain/relay_tower.png") as Texture2D

	for rcell in Contracts.RELAY_CELLS:
		var pos := View2DContracts.cell_to_local(rcell)
		var holder := Node2D.new()
		holder.name = "Relay_%d_%d" % [rcell.x, rcell.y]
		holder.position = pos
		props_root.add_child(holder)

		if relay_tex != null:
			var sp := Sprite2D.new()
			sp.texture = relay_tex
			sp.position = Vector2(0.0, -10.0)
			sp.scale = Vector2(0.46, 0.46)
			holder.add_child(sp)
		else:
			var ring := Line2D.new()
			ring.width = 4.0
			ring.closed = true
			ring.default_color = View2DContracts.COL_DF
			ring.points = PackedVector2Array([
				Vector2(-24, -24), Vector2(24, -24), Vector2(24, 24), Vector2(-24, 24)
			])
			holder.add_child(ring)

		var pip_row := Node2D.new()
		pip_row.position = Vector2(0.0, 34.0)
		holder.add_child(pip_row)
		_relay_pips[rcell] = pip_row
		_update_relay_pips(rcell, 0)


func _update_relay_pips(cell: Vector2i, streak: int) -> void:
	var pip_row: Node2D = _relay_pips.get(cell, null)
	if pip_row == null:
		return
	for c in pip_row.get_children():
		c.queue_free()
	for i in range(2):
		var px := -11.0 + float(i) * 14.0
		var pip := Polygon2D.new()
		pip.color = View2DContracts.COL_P1_ACCENT if i < streak else Color(0.14, 0.18, 0.24, 0.9)
		pip.polygon = PackedVector2Array([
			Vector2(px, -4.0),
			Vector2(px + 10.0, -4.0),
			Vector2(px + 10.0, 4.0),
			Vector2(px, 4.0)
		])
		pip_row.add_child(pip)


func _build_hover_outline() -> void:
	_hover_outline = Line2D.new()
	_hover_outline.name = "HoverOutline"
	_hover_outline.width = 4.0
	_hover_outline.closed = true
	_hover_outline.default_color = View2DContracts.COL_FLASH
	_hover_outline.z_index = 5
	var h := TILE_PX * 0.5 - 3.0
	_hover_outline.points = PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)
	])
	_hover_outline.visible = false
	add_child(_hover_outline)


func _attach_optional_w2_nodes() -> void:
	if intel_root != null:
		intel_root.z_index = 2
		if ResourceLoader.exists("res://scripts/view2d/intel_layer_2d.gd"):
			var sh: Script = load("res://scripts/view2d/intel_layer_2d.gd")
			if sh != null:
				var inst: Variant = sh.new()
				if inst is Node2D:
					_intel_layer = inst as Node2D
					_intel_layer.name = "IntelLayer2D"
					intel_root.add_child(_intel_layer)

	if vfx_root != null:
		vfx_root.z_index = 6
		if ResourceLoader.exists("res://scripts/view2d/vfx_2d_choreographer.gd"):
			var vs: Script = load("res://scripts/view2d/vfx_2d_choreographer.gd")
			if vs != null:
				var vinst: Variant = vs.new()
				if vinst is Node2D:
					_vfx_choreo = vinst as Node2D
					_vfx_choreo.name = "VFX2DChoreographer"
					vfx_root.add_child(_vfx_choreo)
					if _vfx_choreo.has_method("setup"):
						_vfx_choreo.call("setup", camera_rig)


func set_cutin_overlay(overlay: Node) -> void:
	if _cutin_overlay != null and _cutin_overlay.has_signal("cutin_finished"):
		if _cutin_overlay.is_connected("cutin_finished", Callable(self, "_on_cutin_finished")):
			_cutin_overlay.disconnect("cutin_finished", Callable(self, "_on_cutin_finished"))
	_cutin_overlay = overlay
	if _cutin_overlay != null and _cutin_overlay.has_signal("cutin_finished"):
		_cutin_overlay.connect("cutin_finished", Callable(self, "_on_cutin_finished"))
	if _cutin_overlay != null and _cutin_overlay.has_method("set_audio_controller"):
		_cutin_overlay.call("set_audio_controller", audio_ctrl)


func _on_cutin_finished(_cutin_key: String) -> void:
	if not _pending_vfx_events.is_empty():
		var batch: Array = _pending_vfx_events.duplicate(true)
		_pending_vfx_events.clear()
		if _vfx_choreo != null and _vfx_choreo.has_method("play_batch"):
			_vfx_choreo.call("play_batch", batch)
	if not _pending_audio_cues.is_empty():
		var cues: Array = _pending_audio_cues.duplicate(true)
		_pending_audio_cues.clear()
		if audio_ctrl != null:
			audio_ctrl.play_cue_batch_delayed(cues, 0.08)


func apply_snapshot(snapshot: Dictionary) -> void:
	_last_snapshot = snapshot.duplicate(true)

	# Update relay streak pips.
	for r_entry in snapshot.get("relays", []):
		if r_entry is Dictionary:
			var rcell := Contracts.arr_to_vec(r_entry.get("pos", [-1, -1]))
			_update_relay_pips(rcell, int(r_entry.get("my_streak", 0)))

	# Update IntelLayer2D.
	if _intel_layer != null:
		if _intel_layer.has_method("render_snapshot"):
			_intel_layer.call("render_snapshot", snapshot)
		elif _intel_layer.has_method("apply_snapshot"):
			_intel_layer.call("apply_snapshot", snapshot)

	_sync_dynamic_terrain(snapshot)
	_sync_units(snapshot)


func _sync_dynamic_terrain(snapshot: Dictionary) -> void:
	if props_root == null:
		return
	var dyn := props_root.get_node_or_null("DynamicTerrain") as Node2D
	if dyn != null:
		for c in dyn.get_children():
			c.queue_free()
	else:
		dyn = Node2D.new()
		dyn.name = "DynamicTerrain"
		dyn.z_index = 4
		props_root.add_child(dyn)

	# Render Dual Air-Bridge Rifts (CRD-05)
	for rf in snapshot.get("rifts", []):
		if not (rf is Dictionary):
			continue
		var pa := View2DContracts.cell_to_local(Contracts.arr_to_vec(rf.get("a", [-1, -1])))
		var pb := View2DContracts.cell_to_local(Contracts.arr_to_vec(rf.get("b", [-1, -1])))
		var link := Line2D.new()
		link.width = 4.0
		link.default_color = Color(0.66, 0.33, 0.97, 0.65)
		link.points = PackedVector2Array([pa, pb])
		dyn.add_child(link)
		for p in [pa, pb]:
			var ring := Line2D.new()
			ring.width = 5.0
			ring.closed = true
			ring.default_color = Color("#4CC9F0") if p == pa else Color("#C084FC")
			var pts := PackedVector2Array()
			for i in range(20):
				var ang := TAU * float(i) / 20.0
				pts.append(p + Vector2(cos(ang) * 34.0, sin(ang) * 24.0))
			ring.points = pts
			dyn.add_child(ring)

	# Render 5-cell Laser Containment Walls (CRD-06)
	for tw in snapshot.get("temp_walls", []):
		if not (tw is Dictionary):
			continue
		for c_arr in tw.get("cells", []):
			var cell := Contracts.arr_to_vec(c_arr)
			var center := View2DContracts.cell_to_local(cell)
			var bar := Polygon2D.new()
			bar.color = Color(0.90, 0.22, 0.27, 0.55)
			bar.polygon = PackedVector2Array([
				center + Vector2(-42, -42), center + Vector2(42, -42),
				center + Vector2(42, 42), center + Vector2(-42, 42)
			])
			dyn.add_child(bar)
			var border := Line2D.new()
			border.width = 4.0
			border.closed = true
			border.default_color = Color("#FFF6D6")
			border.points = bar.polygon
			dyn.add_child(border)


func set_replay_mode(enabled: bool) -> void:
	if _vfx_choreo != null and _vfx_choreo.has_method("set_replay_mode"):
		_vfx_choreo.call("set_replay_mode", enabled)
	if not enabled:
		clear_transient_vfx()


func clear_transient_vfx() -> void:
	_pending_vfx_events.clear()
	_pending_audio_cues.clear()
	if _cutin_overlay != null and _cutin_overlay.has_method("cancel_silent"):
		_cutin_overlay.call("cancel_silent")
	if _vfx_choreo != null and _vfx_choreo.has_method("clear_all_vfx"):
		_vfx_choreo.call("clear_all_vfx")


func play_events(events: Array, audio_cues: Array) -> void:
	var vfx_events: Array = []
	var triggered_cutin := false
	var fired_weapon_sfx := false
	var cutin_allowed := false
	if _cutin_overlay != null and _cutin_overlay.has_method("play_cutin"):
		cutin_allowed = true
		if _cutin_overlay.has_method("is_enabled"):
			cutin_allowed = bool(_cutin_overlay.call("is_enabled"))

	for ev in events:
		if not (ev is Dictionary):
			continue
		var etype := str(ev.get("type", ""))
		var owner_id := int(ev.get("player", ev.get("owner", 0)))

		# Trigger real sprite-sheet animations on board tokens!
		if etype == "UNIT_MOVED":
			var m_uid := str(ev.get("unit_id", ""))
			var to_c := Contracts.arr_to_vec(ev.get("to", [-1, -1]))
			if _unit_tokens.has(m_uid):
				var mtok := _unit_tokens[m_uid] as UnitSprite2D
				if mtok != null and (not mtok.is_walking() or mtok.grid_pos != to_c):
					mtok.play_walk_path(mtok.grid_pos, to_c, false, Callable(self, "_play_footstep_sfx"))
		elif etype in ["BASIC_ATTACK", "SKILL_CAST"]:
			var from_c := Contracts.arr_to_vec(ev.get("from", [-1, -1]))
			var to_c := Contracts.arr_to_vec(ev.get("to", [-1, -1]))
			for tok_v in _unit_tokens.values():
				var tok := tok_v as UnitSprite2D
				if tok != null and tok.grid_pos == from_c and tok.owner_id == owner_id:
					tok.play_action_anim(to_c)
					break
		elif etype in ["DAMAGE", "UNIT_KILLED"]:
			var v_uid := str(ev.get("unit_id", ev.get("victim_id", "")))
			if _unit_tokens.has(v_uid):
				var vtok := _unit_tokens[v_uid] as UnitSprite2D
				if etype == "UNIT_KILLED":
					vtok.play_death_collapse()
				else:
					vtok.play_hurt_anim()

		if _play_event_firing_sfx(ev):
			fired_weapon_sfx = true

		# Enrich SKILL_CAST / CARD_PLAYED with canonical vfx_key for VFX2DChoreographer
		var enriched: Dictionary = ev.duplicate(true)
		if etype == "SKILL_CAST":
			enriched["vfx_key"] = str(ev.get("def_id", "CMD-01"))
		elif etype == "CARD_PLAYED":
			enriched["vfx_key"] = str(ev.get("card_id", ""))
		vfx_events.append(enriched)

		# Trigger dramatic 2.5D Super Cut-In for major skills and cards when enabled!
		if cutin_allowed and not triggered_cutin:
			var cutin_key := ""
			var title_zh := ""
			var sub_zh := ""
			if etype == "SKILL_CAST":
				var sk_id := str(ev.get("skill_id", ""))
				var def_id := str(ev.get("def_id", ""))
				cutin_key = str(SKILL_TO_CUTIN.get(sk_id, ""))
				title_zh = _resolve_skill_name(sk_id)
				sub_zh = "%s // %s" % [_resolve_locale("hud.skill_tag", ""), _resolve_entity_name(def_id)]
			elif etype == "CARD_PLAYED":
				var cid := str(ev.get("card_id", ""))
				cutin_key = str(CARD_TO_CUTIN.get(cid, ""))
				title_zh = _resolve_entity_name(cid)
				sub_zh = _resolve_locale("hud.card_tag", "")
			else:
				cutin_key = str(CUTIN_EVENT_MAP.get(etype, ""))
				title_zh = _resolve_cutin_title(etype)
				var raw_ent := str(ev.get("def_id", ev.get("card_id", "")))
				var tag_key := "hud.card_tag" if (etype == "AIRSTRIKE_DETONATE" or etype == "EMP_PULSE" or raw_ent.begins_with("CRD-")) else "hud.skill_tag"
				var ent_name := _resolve_entity_name(raw_ent)
				sub_zh = _resolve_locale(tag_key, "") if ent_name.is_empty() else ("%s // %s" % [_resolve_locale(tag_key, ""), ent_name])

			if not cutin_key.is_empty():
				_pending_vfx_events.clear()
				_pending_audio_cues.clear()
				_cutin_overlay.call("play_cutin", cutin_key, owner_id, title_zh, sub_zh)
				triggered_cutin = true

		# Directional shake on heavy impacts.
		if etype in ["MORTAR_FIRE", "AIRSTRIKE_DETONATE", "MINE_DETONATE"] or (etype == "SKILL_CAST" and str(ev.get("skill_id", "")) in ["he_mortar", "flashbang_breach", "em_siphon", "shock_ram"]):
			if camera_rig != null:
				camera_rig.add_trauma(0.55, Vector2(0.0, 1.0))
		elif etype == "SNIPER_SHOT" or (etype == "SKILL_CAST" and str(ev.get("skill_id", "")) in ["ap_sniper", "shadow_blink"]):
			if camera_rig != null:
				camera_rig.add_trauma(0.35, Vector2(1.0, 0.0))

	if triggered_cutin:
		# Hold board VFX + blind-fire impact audio until the Super Cut-In resolves
		# so the player clearly sees the battlefield explosion and hears the impact cue!
		_pending_vfx_events.append_array(vfx_events)
		_pending_audio_cues.append_array(audio_cues)
	else:
		if audio_ctrl != null and not audio_cues.is_empty():
			if fired_weapon_sfx:
				audio_ctrl.play_cue_batch_delayed(audio_cues, 0.16)
			else:
				audio_ctrl.play_cue_batch(audio_cues)
		if _vfx_choreo != null and _vfx_choreo.has_method("play_batch"):
			_vfx_choreo.call("play_batch", vfx_events)


func _play_event_firing_sfx(ev: Dictionary) -> bool:
	if audio_ctrl == null:
		return false
	var etype := str(ev.get("type", ""))
	if etype == "BASIC_ATTACK":
		audio_ctrl.play_named("sfx_sniper_shot.wav", -5.0)
		return true
	if etype == "SKILL_CAST":
		var sk := str(ev.get("skill_id", ""))
		match sk:
			"shadow_blink":
				audio_ctrl.play_named("sfx_blade_slash.wav", 0.0)
				return true
			"ap_sniper":
				audio_ctrl.play_named("sfx_sniper_shot.wav", 0.0)
				return true
			"he_mortar", "shock_ram":
				audio_ctrl.play_named("sfx_mortar_fire.wav", 0.0)
				return true
			"em_siphon":
				audio_ctrl.play_named("sfx_orbital_lance.wav", -1.0)
				return true
			"flashbang_breach":
				audio_ctrl.play_named("sfx_flashbang.wav", 0.0)
				return true
			"medic_heal", "drone_repair", "med_sweep_wave":
				audio_ctrl.play_named("sfx_heal_syringe.wav", -1.0)
				return false
			"rappel_relay", "tac_extraction":
				audio_ctrl.play_named("sfx_grapple_zip.wav", -1.0)
				return false
			"chrono_anchor":
				audio_ctrl.play_named("sfx_chrono_rewind.wav", -1.0)
				return false
			"wideband_jammer", "remote_jam_lock":
				audio_ctrl.play_named("sfx_emp_overload.wav", -1.5)
				return false
			"df_dual_band", "sar_strip_scan", "cmd_scan", "em_tag", "high_alt_sweep":
				audio_ctrl.play_named("sfx_df_ping.wav", -1.0)
				return false
			"reflect_shield", "aps_vigilance":
				audio_ctrl.play_named("sfx_aps_intercept.wav", -1.5)
				return false
			"claymore_mine":
				audio_ctrl.play_named("sfx_mine_detonate.wav", -2.5)
				return false
			_:
				audio_ctrl.play_named("sfx_relay_capture.wav", -2.0)
				return false
	if etype == "CARD_PLAYED":
		var cid := str(ev.get("card_id", ""))
		match cid:
			"CRD-03", "CRD-06":
				audio_ctrl.play_named("sfx_emp_overload.wav", 0.0)
				return true
			"CRD-04", "CRD-05", "CRD-08":
				audio_ctrl.play_named("sfx_chrono_rewind.wav", 0.0)
				return false
			"CRD-07", "CRD-09":
				audio_ctrl.play_named("sfx_orbital_lance.wav", 0.0)
				return true
			"CRD-10":
				audio_ctrl.play_named("sfx_heal_syringe.wav", 0.0)
				return false
			"CRD-01":
				audio_ctrl.play_named("sfx_df_ping.wav", -1.0)
				return false
			_:
				audio_ctrl.play_named("sfx_relay_capture.wav", -1.0)
				return false
	if etype == "APS_INTERCEPT":
		audio_ctrl.play_named("sfx_aps_intercept.wav", 0.0)
	elif etype == "MINE_DETONATE":
		audio_ctrl.play_named("sfx_mine_detonate.wav", 0.0)
	elif etype == "AIRSTRIKE_DETONATE":
		audio_ctrl.play_named("sfx_mortar_fire.wav", 1.0)
	return false


func _resolve_locale(key: String, fallback: String) -> String:
	var locale_db := get_node_or_null("/root/LocaleDB")
	if locale_db != null and locale_db.has_method("t"):
		var txt := str(locale_db.call("t", key, fallback))
		if not txt.is_empty() and txt != key:
			return txt
	return fallback


func _resolve_skill_name(skill_id: String) -> String:
	return _resolve_locale("skill." + skill_id + ".name", skill_id)


func handle_events(events: Array, audio_cues: Array) -> void:
	play_events(events, audio_cues)


func _resolve_cutin_title(etype: String) -> String:
	var locale_db := get_node_or_null("/root/LocaleDB")
	if locale_db != null and locale_db.has_method("t"):
		var key := "cutin." + etype.to_lower()
		var txt := str(locale_db.call("t", key, ""))
		if not txt.is_empty() and txt != key:
			return txt
	return etype


func _resolve_entity_name(raw_id: String) -> String:
	if raw_id.is_empty():
		return ""
	var locale_db := get_node_or_null("/root/LocaleDB")
	if locale_db != null and locale_db.has_method("t"):
		var ukey := "unit." + raw_id + ".name"
		var utxt := str(locale_db.call("t", ukey, ""))
		if not utxt.is_empty() and utxt != ukey:
			return utxt
		var ckey := "card." + raw_id + ".name"
		var ctxt := str(locale_db.call("t", ckey, ""))
		if not ctxt.is_empty() and ctxt != ckey:
			return ctxt
	return raw_id


func set_highlights(valid_cells: Array, preview_cells: Array, mode: String = "move") -> void:
	if highlight_root == null:
		return
	for c in highlight_root.get_children():
		c.queue_free()
	highlight_root.z_index = 1

	var valid_col := Color(0.18, 0.77, 0.71, 0.30)
	var border_col := View2DContracts.COL_P1_MAIN
	var preview_col := Color(0.95, 0.72, 0.02, 0.44)
	match mode:
		"attack":
			valid_col = Color(0.90, 0.22, 0.27, 0.32)
			border_col = View2DContracts.COL_P2_MAIN
		"skill", "card":
			valid_col = Color(0.30, 0.79, 0.94, 0.30)
			border_col = View2DContracts.COL_DF
		"deploy":
			valid_col = Color(0.18, 0.77, 0.71, 0.26)
			border_col = View2DContracts.COL_P1_ACCENT

	var h := TILE_PX * 0.5 - 3.0
	for vc in valid_cells:
		var cell := Contracts.arr_to_vec(vc)
		if cell.x < 0 or cell.x >= BOARD_SIZE or cell.y < 0 or cell.y >= BOARD_SIZE:
			continue
		var center := View2DContracts.cell_to_local(cell)
		var fill := Polygon2D.new()
		fill.color = valid_col
		fill.polygon = PackedVector2Array([
			center + Vector2(-h, -h), center + Vector2(h, -h),
			center + Vector2(h, h), center + Vector2(-h, h)
		])
		highlight_root.add_child(fill)
		var outline := Line2D.new()
		outline.width = 2.5
		outline.closed = true
		outline.default_color = border_col
		outline.points = fill.polygon
		highlight_root.add_child(outline)

	for pc in preview_cells:
		var cell := Contracts.arr_to_vec(pc)
		if cell.x < 0 or cell.x >= BOARD_SIZE or cell.y < 0 or cell.y >= BOARD_SIZE:
			continue
		var center := View2DContracts.cell_to_local(cell)
		var pfill := Polygon2D.new()
		pfill.color = preview_col
		pfill.polygon = PackedVector2Array([
			center + Vector2(-h, -h), center + Vector2(h, -h),
			center + Vector2(h, h), center + Vector2(-h, h)
		])
		highlight_root.add_child(pfill)


func set_selected_unit(unit_id: String) -> void:
	_selected_unit_id = unit_id
	for uid in _unit_tokens.keys():
		var tok: UnitSprite2D = _unit_tokens[uid] as UnitSprite2D
		if tok != null:
			tok.set_selected(str(uid) == unit_id)


func set_deploy_preview(placements: Array, valid_rows: Array) -> void:
	clear_deploy_preview()
	var valid_cells: Array = []
	for rv in valid_rows:
		var r := int(rv)
		for c in range(BOARD_SIZE):
			var cell := Vector2i(r, c)
			if not (cell in Contracts.WALL_CELLS):
				valid_cells.append(cell)
	set_highlights(valid_cells, [], "deploy")

	var occ: Dictionary = {}
	for entry in placements:
		if not (entry is Dictionary):
			continue
		var def_id := str(entry.get("def_id", "REG-01"))
		var pos := Contracts.arr_to_vec(entry.get("pos", [-1, -1]))
		if pos.x < 0 or pos.x >= BOARD_SIZE or pos.y < 0 or pos.y >= BOARD_SIZE:
			continue
		var count := int(occ.get(pos, 0))
		occ[pos] = count + 1
		var offset := Vector2(18.0, 0.0) if count == 1 else (Vector2(-18.0, 0.0) if count == 0 else Vector2.ZERO)
		if count == 0:
			offset = Vector2.ZERO
		var tok := UnitSprite2D.new()
		tok.name = "Preview_%s_%d_%d" % [def_id, pos.x, pos.y]
		preview_root.add_child(tok)
		tok.setup("PREVIEW_" + def_id, def_id, 0, pos, 1, 1, 0, offset, false, {})
		_deploy_tokens.append(tok)


func clear_deploy_preview() -> void:
	if preview_root != null:
		for c in preview_root.get_children():
			c.queue_free()
	_deploy_tokens.clear()
	set_highlights([], [], "move")


func get_deploy_token_count() -> int:
	return _deploy_tokens.size()


func focus_cell(cell: Vector2i) -> void:
	if camera_rig != null:
		camera_rig.focus_cell(cell)


func reset_camera() -> void:
	if camera_rig != null:
		camera_rig.reset_camera()


func get_camera_rig() -> Node2D:
	return camera_rig


func get_vfx_manager() -> Node2D:
	return _vfx_choreo if _vfx_choreo != null else vfx_root


func get_token_nodes() -> Dictionary:
	return _unit_tokens


func cell_to_world(cell: Vector2i) -> Vector2:
	return View2DContracts.cell_to_local(cell)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return View2DContracts.local_to_cell(world_pos)


func _play_footstep_sfx() -> void:
	if audio_ctrl != null and audio_ctrl.has_method("play_named"):
		audio_ctrl.call("play_named", "sfx_footstep.wav", -4.0)


func _sync_units(snapshot: Dictionary) -> void:
	if units_root == null:
		return

	var observer := int(snapshot.get("observer", 0))
	var is_god := (observer == Contracts.ViewMode.GOD_VIEW) and snapshot.has("all_units")
	var units_list: Array = snapshot.get("all_units", []) if is_god else snapshot.get("own_units", [])
	if not units_list.is_empty() and int(snapshot.get("phase", 0)) >= Contracts.Phase.SUPPLY:
		clear_deploy_preview()

	# Clear transient identified-enemy tokens; living own/god units are diffed in-place so walking never teleports!
	var to_remove_id: Array[String] = []
	for k in _unit_tokens.keys():
		if str(k).begins_with("ID_ENEMY_"):
			to_remove_id.append(str(k))
	for rk in to_remove_id:
		var old_tok: UnitSprite2D = _unit_tokens.get(rk, null) as UnitSprite2D
		if old_tok != null and is_instance_valid(old_tok):
			old_tok.queue_free()
		_unit_tokens.erase(rk)

	var seen_ids: Dictionary = {}
	var fallback_owner := observer if observer <= 1 else 0
	for u in units_list:
		if not (u is Dictionary):
			continue
		var uid := str(u.get("id", ""))
		var def_id := str(u.get("def_id", "REG-01"))
		var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
		if pos.x < 0 or uid.is_empty():
			continue
		seen_ids[uid] = true
		var unit_owner := int(u.get("owner", fallback_owner)) if is_god else fallback_owner
		var hp := int(u.get("hp", 1))
		var max_hp := int(u.get("max_hp", hp))
		var shield := int(u.get("shield", 0))
		var statuses: Dictionary = u.get("statuses", {}) if u.get("statuses", {}) is Dictionary else {}
		var attached_to := str(u.get("attached_to", ""))
		var has_attached := str(u.get("attached_unit", "")) != ""
		var offset := Vector2.ZERO
		if attached_to != "":
			offset = Vector2(18.0, 2.0)
		elif has_attached:
			offset = Vector2(-18.0, -2.0)
		var fm_turns := int(u.get("free_move_turns", 0))
		var cs_turns := int(u.get("chrono_shield_turns", 0))

		var existing: UnitSprite2D = _unit_tokens.get(uid, null) as UnitSprite2D
		if existing != null and is_instance_valid(existing) and existing.def_id == def_id and existing.owner_id == unit_owner:
			var old_pos := existing.grid_pos
			existing.update_in_place(hp, max_hp, shield, offset, statuses, fm_turns, cs_turns)
			existing.set_selected(uid == _selected_unit_id)
			if old_pos != pos and old_pos.x >= 0:
				var manh := absi(pos.x - old_pos.x) + absi(pos.y - old_pos.y)
				var cheb := maxi(absi(pos.x - old_pos.x), absi(pos.y - old_pos.y))
				var is_leap := (def_id == "AST-04" and manh == 3 and cheb == 2) or (cheb > 2)
				existing.play_walk_path(old_pos, pos, is_leap, Callable(self, "_play_footstep_sfx"))
		else:
			if existing != null and is_instance_valid(existing):
				existing.queue_free()
			var tok := UnitSprite2D.new()
			tok.name = "Unit_%s" % uid
			units_root.add_child(tok)
			tok.setup(
				uid,
				def_id,
				unit_owner,
				pos,
				hp,
				max_hp,
				shield,
				offset,
				false,
				statuses,
				fm_turns,
				cs_turns
			)
			tok.set_selected(uid == _selected_unit_id)
			_unit_tokens[uid] = tok

	# Remove units that are no longer alive/present in snapshot
	var dead_keys: Array[String] = []
	for k in _unit_tokens.keys():
		var ks := str(k)
		if not seen_ids.has(ks):
			dead_keys.append(ks)
	for dk in dead_keys:
		var dtok: UnitSprite2D = _unit_tokens.get(dk, null) as UnitSprite2D
		if dtok != null and is_instance_valid(dtok):
			dtok.queue_free()
		_unit_tokens.erase(dk)

	# In God-View all living units of both teams are already rendered above.
	if is_god:
		return

	# Identified enemy standees (for Fog views).
	var intel: Dictionary = snapshot.get("intel", {})
	var enemy_owner := 1 - fallback_owner
	var id_idx := 0
	for entry in intel.get("identified", []):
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
			var eid := "ID_ENEMY_%d" % id_idx
			var offset := Vector2.ZERO
			if units.size() >= 2:
				offset = Vector2(-18.0, -2.0) if eu_idx == 0 else Vector2(18.0, 2.0)
			var tok := UnitSprite2D.new()
			tok.name = eid
			units_root.add_child(tok)
			tok.setup(
				eid,
				str(eu.get("def_id", "REG-01")),
				enemy_owner,
				pos,
				int(eu.get("hp", 1)),
				int(eu.get("max_hp", 1)),
				int(eu.get("shield", 0)),
				offset,
				true,
				eu.get("statuses", {}) if eu.get("statuses", {}) is Dictionary else {}
			)
			_unit_tokens[eid] = tok


func _unhandled_input(event: InputEvent) -> void:
	var vp := get_viewport()
	if vp != null and vp.gui_get_hovered_control() != null:
		if _hovered_cell != Vector2i(-1, -1):
			_hovered_cell = Vector2i(-1, -1)
			if _hover_outline != null:
				_hover_outline.visible = false
			cell_hovered.emit(_hovered_cell)
		return

	if event is InputEventMouseMotion:
		var cell := View2DContracts.local_to_cell(get_global_mouse_position())
		if cell != _hovered_cell:
			_hovered_cell = cell
			if _hover_outline != null:
				_hover_outline.visible = (cell.x >= 0)
				if cell.x >= 0:
					_hover_outline.position = View2DContracts.cell_to_local(cell)
			cell_hovered.emit(_hovered_cell)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_lmb_down_pos = mb.position
				if mb.double_click:
					var dcell := View2DContracts.local_to_cell(get_global_mouse_position())
					if dcell.x >= 0:
						focus_cell(dcell)
						cell_double_clicked.emit(dcell)
			else:
				if mb.position.distance_to(_lmb_down_pos) < 8.0:
					var cell := View2DContracts.local_to_cell(get_global_mouse_position())
					if cell.x >= 0:
						cell_clicked.emit(cell, MOUSE_BUTTON_LEFT)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var rcell := View2DContracts.local_to_cell(get_global_mouse_position())
			if rcell.x >= 0:
				cell_clicked.emit(rcell, MOUSE_BUTTON_RIGHT)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F and _hovered_cell.x >= 0:
			focus_cell(_hovered_cell)


func _handle_select_check(cell: Vector2i) -> void:
	for u in _last_snapshot.get("own_units", []):
		if u is Dictionary and Contracts.arr_to_vec(u.get("pos", [-1, -1])) == cell:
			var uid := str(u.get("id", ""))
			if not uid.is_empty():
				set_selected_unit(uid)
				unit_selected.emit(uid)
				return
