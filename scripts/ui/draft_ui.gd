class_name DraftUI
extends Control

signal draft_submitted(roster: Array)
signal deploy_submitted(placements: Array)
signal deploy_preview_changed(placements: Array, valid_rows: Array)
signal cancel_requested()

const UNIT_ORDER: Array[String] = [
	"CMD-01",
	"REG-01", "REG-02", "REG-03", "REG-04", "REG-05",
	"AST-01", "AST-02", "AST-03", "AST-04", "AST-05",
	"DEF-01", "DEF-02", "DEF-03", "DEF-04", "DEF-05",
	"SUP-01", "SUP-02", "SUP-03", "SUP-04", "SUP-05",
	"RCN-01", "RCN-02", "RCN-03", "RCN-04", "RCN-05"
]

var _units_db: Dictionary = {}
var _presets: Array = []
var _selected_roster: Array = ["CMD-01"]
var _placements: Array = []
var _selected_deploy_idx: int = -1
var _mode: int = 0 # 0=DRAFT, 1=DEPLOY
var _player_id: int = 0

var _bg: ColorRect
var _draft_center: CenterContainer
var _draft_panel: PanelContainer
var _deploy_dock: PanelContainer
var _deploy_chips_box: HBoxContainer
var _deploy_hint_lbl: Label
var _roster_lbl: Label
var _status_lbl: Label
var _timer_lbl: Label
var _brief_title: Label
var _brief_stats: Label
var _brief_desc: Label
var _brief_portrait: TextureRect
var _unit_grid: GridContainer
var _unit_buttons: Dictionary = {}
var _confirm_draft_btn: Button
var _confirm_deploy_btn: Button

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _unit_name(def_id: String) -> String:
	return _tr("unit.%s.name" % def_id, def_id)

func _div_label(div: String) -> String:
	match div:
		"COMMANDER":
			return _tr("div.COMMANDER", "COMMANDER")
		"REGULAR":
			return _tr("div.REGULAR", "REGULAR")
		"ASSAULT":
			return _tr("div.ASSAULT", "ASSAULT")
		"DEFENSE":
			return _tr("div.DEFENSE", "DEFENSE")
		"SUPPORT":
			return _tr("div.SUPPORT", "SUPPORT")
		"RECON":
			return _tr("div.RECON", "RECON")
		_:
			return div

func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_data()
	_build_ui()

func is_deploy_mode() -> bool:
	return visible and _mode == 1

func show_draft(player_id: int) -> void:
	_player_id = player_id
	_mode = 0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _bg != null:
		_bg.visible = true
	if _draft_center != null:
		_draft_center.visible = true
	if _deploy_dock != null:
		_deploy_dock.visible = false
	_show_unit_brief("CMD-01")
	_refresh_roster_status()

func show_deploy(player_id: int, roster: Array) -> void:
	_player_id = player_id
	_selected_roster = roster.duplicate()
	_mode = 1
	visible = true
	# Keep root transparent to mouse so player can click directly on the 2D board!
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _bg != null:
		_bg.visible = false
	if _draft_center != null:
		_draft_center.visible = false
	if _deploy_dock != null:
		_deploy_dock.visible = true
	_auto_deploy()
	_selected_deploy_idx = 0
	_rebuild_deploy_dock()

func update_timer(seconds_left: float, enabled: bool) -> void:
	if _timer_lbl == null:
		return
	if enabled:
		_timer_lbl.text = "%s: %.0fs" % [_tr("menu.timer_45", "45s"), maxf(0.0, seconds_left)]
	else:
		_timer_lbl.text = _tr("menu.timer_off", "OFF")

func handle_board_click(cell: Vector2i) -> void:
	if not is_deploy_mode():
		return
	var valid_rows := _get_valid_rows()
	if not (cell.x in valid_rows) or BoardGeo.is_wall(cell):
		return

	# Check if an existing unit is on this cell
	var existing_indices: Array[int] = []
	for i in range(_placements.size()):
		if Contracts.arr_to_vec(_placements[i].get("pos", [-1, -1])) == cell:
			existing_indices.append(i)

	# If nothing selected yet and clicked an existing unit, pick it up
	if _selected_deploy_idx < 0 or _selected_deploy_idx >= _selected_roster.size():
		if not existing_indices.is_empty():
			_selected_deploy_idx = existing_indices[0]
			_rebuild_deploy_dock()
		return

	# If clicking the same cell as the selected unit, cycle or deselect
	var cur_idx := _find_placement_for_roster_slot(_selected_deploy_idx)
	if cur_idx >= 0 and Contracts.arr_to_vec(_placements[cur_idx].get("pos", [-1, -1])) == cell:
		_selected_deploy_idx = -1
		_rebuild_deploy_dock()
		return

	var sel_def := str(_selected_roster[_selected_deploy_idx])
	var sel_attach := bool(_units_db.get(sel_def, {}).get("has_attach", false))

	if existing_indices.is_empty():
		_set_slot_pos(_selected_deploy_idx, cell)
	elif existing_indices.size() == 1:
		var other_p_idx := existing_indices[0]
		var other_def := str(_placements[other_p_idx].get("def_id", ""))
		var other_attach := bool(_units_db.get(other_def, {}).get("has_attach", false))
		if sel_attach or other_attach:
			# Allow legal pre-attach stacking (max 2 units/cell)
			_set_slot_pos(_selected_deploy_idx, cell)
		elif cur_idx >= 0:
			# Swap positions between the two deployed units
			var old_pos: Array = _placements[cur_idx].get("pos", [cell.x, cell.y])
			_placements[other_p_idx]["pos"] = old_pos
			_placements[cur_idx]["pos"] = [cell.x, cell.y]
		else:
			# Replace existing occupant back to unplaced pool
			_placements.remove_at(other_p_idx)
			_set_slot_pos(_selected_deploy_idx, cell)
	else:
		# Cell already has 2 units; swap with first if selected is placed
		if cur_idx >= 0:
			var old_pos: Array = _placements[cur_idx].get("pos", [cell.x, cell.y])
			_placements[existing_indices[0]]["pos"] = old_pos
			_placements[cur_idx]["pos"] = [cell.x, cell.y]

	# Auto-advance selection to next unplaced unit (if any)
	var next_unplaced := _find_first_unplaced_slot()
	if next_unplaced >= 0:
		_selected_deploy_idx = next_unplaced
	_rebuild_deploy_dock()
	_emit_deploy_preview()

func _find_placement_for_roster_slot(slot_idx: int) -> int:
	for i in range(_placements.size()):
		if int(_placements[i].get("_slot", -1)) == slot_idx:
			return i
	return -1

func _find_first_unplaced_slot() -> int:
	for i in range(_selected_roster.size()):
		if _find_placement_for_roster_slot(i) < 0:
			return i
	return -1

func _set_slot_pos(slot_idx: int, cell: Vector2i) -> void:
	var pidx := _find_placement_for_roster_slot(slot_idx)
	if pidx >= 0:
		_placements[pidx]["pos"] = [cell.x, cell.y]
	else:
		_placements.append({
			"_slot": slot_idx,
			"def_id": str(_selected_roster[slot_idx]),
			"pos": [cell.x, cell.y]
		})

func _get_valid_rows() -> Array:
	return [5, 6, 7] if _player_id == 0 else [0, 1, 2]

func _get_clean_placements() -> Array:
	var out: Array = []
	for p in _placements:
		out.append({
			"def_id": str(p.get("def_id", "")),
			"pos": p.get("pos", [7, 0])
		})
	return out

func _emit_deploy_preview() -> void:
	deploy_preview_changed.emit(_get_clean_placements(), _get_valid_rows())

func _load_data() -> void:
	_units_db.clear()
	if FileAccess.file_exists("res://data/units.json"):
		var raw := FileAccess.get_file_as_string("res://data/units.json")
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			if parsed.has("units") and parsed["units"] is Array:
				for u in parsed["units"]:
					if u is Dictionary and u.has("id"):
						_units_db[str(u["id"])] = u
			else:
				for k in parsed.keys():
					if parsed[k] is Dictionary:
						_units_db[str(k)] = parsed[k]
		elif parsed is Array:
			for u in parsed:
				if u is Dictionary and u.has("id"):
					_units_db[str(u["id"])] = u

	_presets.clear()
	if FileAccess.file_exists("res://data/presets.json"):
		var praw := FileAccess.get_file_as_string("res://data/presets.json")
		var pp: Variant = JSON.parse_string(praw)
		if pp is Array:
			_presets = pp
		elif pp is Dictionary and pp.has("presets"):
			_presets = pp["presets"]

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.028, 0.042, 0.068, 1.0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	if ResourceLoader.exists("res://assets/ui/bg_battle_warroom.png"):
		var art := TextureRect.new()
		art.texture = load("res://assets/ui/bg_battle_warroom.png") as Texture2D
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(0.65, 0.72, 0.82, 0.55)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bg.add_child(art)

	_draft_center = CenterContainer.new()
	_draft_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_draft_center)

	# === DRAFT PANEL (2XKO Graphic-Novel Dossier) ===
	_draft_panel = PanelContainer.new()
	_draft_panel.custom_minimum_size = Vector2(1260, 720)
	Theme2XKO.style_panel(_draft_panel, "gold")
	_draft_center.add_child(_draft_panel)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 10)
	_draft_panel.add_child(dvb)

	# Header
	var dtop := HBoxContainer.new()
	dtop.add_theme_constant_override("separation", 10)
	var dtitle := Label.new()
	dtitle.text = _tr("draft.title")
	dtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dtitle.add_theme_font_size_override("font_size", 22)
	dtitle.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	dtop.add_child(dtitle)

	_timer_lbl = Label.new()
	_timer_lbl.add_theme_color_override("font_color", Theme2XKO.COL_CYAN)
	dtop.add_child(_timer_lbl)

	var cancel_btn := Button.new()
	cancel_btn.text = _tr("common.back")
	Theme2XKO.style_button(cancel_btn, "dark")
	cancel_btn.pressed.connect(func() -> void: cancel_requested.emit())
	dtop.add_child(cancel_btn)
	dvb.add_child(dtop)

	# Step Guide Banner
	var guide_lbl := Label.new()
	guide_lbl.text = _tr("guide.draft")
	guide_lbl.add_theme_font_size_override("font_size", 14)
	guide_lbl.add_theme_color_override("font_color", Theme2XKO.COL_TEAL)
	dvb.add_child(guide_lbl)

	# Preset Row
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	var plbl := Label.new()
	plbl.text = _tr("draft.presets") + ":"
	plbl.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	preset_row.add_child(plbl)
	for i in range(_presets.size()):
		var p: Dictionary = _presets[i]
		var pb := Button.new()
		pb.text = _tr(str(p.get("name_key", "")), str(p.get("name", "")))
		Theme2XKO.style_button(pb, "teal")
		pb.pressed.connect(func() -> void: _apply_preset(p))
		preset_row.add_child(pb)
	var clear_btn := Button.new()
	clear_btn.text = _tr("ui.draft.clear")
	Theme2XKO.style_button(clear_btn, "crimson")
	clear_btn.pressed.connect(func() -> void:
		_selected_roster = ["CMD-01"]
		_refresh_roster_status()
	)
	preset_row.add_child(clear_btn)
	dvb.add_child(preset_row)

	# Main Split: Left Unit Grid + Right Unit Briefing Inspector
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	dvb.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)

	_unit_grid = GridContainer.new()
	_unit_grid.columns = 4
	_unit_grid.add_theme_constant_override("h_separation", 8)
	_unit_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_unit_grid)

	for uid in UNIT_ORDER:
		if not _units_db.has(uid):
			continue
		var u: Dictionary = _units_db[uid]
		var b := Button.new()
		b.custom_minimum_size = Vector2(210, 74)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = true
		var p_path := "res://assets/sprites/portraits/portrait_%s.png" % uid.to_lower().replace("-", "_")
		if ResourceLoader.exists(p_path):
			b.icon = load(p_path)
		var captured_id := uid
		b.pressed.connect(func() -> void:
			_show_unit_brief(captured_id)
			_toggle_unit(captured_id)
		)
		b.mouse_entered.connect(func() -> void: _show_unit_brief(captured_id))
		_unit_grid.add_child(b)
		_unit_buttons[uid] = b

	# Right Inspector Panel
	var brief_panel := PanelContainer.new()
	brief_panel.custom_minimum_size = Vector2(320, 0)
	Theme2XKO.style_panel(brief_panel, "teal")
	split.add_child(brief_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 8)
	brief_panel.add_child(bvb)

	_brief_portrait = TextureRect.new()
	_brief_portrait.custom_minimum_size = Vector2(128, 128)
	_brief_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_brief_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bvb.add_child(_brief_portrait)

	_brief_title = Label.new()
	_brief_title.add_theme_font_size_override("font_size", 20)
	_brief_title.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	bvb.add_child(_brief_title)

	_brief_stats = Label.new()
	_brief_stats.add_theme_font_size_override("font_size", 14)
	_brief_stats.add_theme_color_override("font_color", Theme2XKO.COL_CYAN)
	bvb.add_child(_brief_stats)

	_brief_desc = Label.new()
	_brief_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_brief_desc.add_theme_font_size_override("font_size", 14)
	bvb.add_child(_brief_desc)

	# Selected Roster Bar
	_roster_lbl = Label.new()
	_roster_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roster_lbl.add_theme_color_override("font_color", Theme2XKO.COL_IVORY)
	dvb.add_child(_roster_lbl)

	var dfoot := HBoxContainer.new()
	dfoot.add_theme_constant_override("separation", 10)
	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_size_override("font_size", 16)
	_status_lbl.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	dfoot.add_child(_status_lbl)

	_confirm_draft_btn = Button.new()
	_confirm_draft_btn.text = _tr("draft.confirm_draft")
	Theme2XKO.style_button(_confirm_draft_btn, "gold")
	_confirm_draft_btn.disabled = true
	_confirm_draft_btn.pressed.connect(func() -> void: draft_submitted.emit(_selected_roster.duplicate()))
	dfoot.add_child(_confirm_draft_btn)
	dvb.add_child(dfoot)

	# === DEPLOY DOCK (Bottom-Only Bar Over Live 2D Board) ===
	_deploy_dock = PanelContainer.new()
	_deploy_dock.visible = false
	_deploy_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_deploy_dock.offset_left = 16
	_deploy_dock.offset_right = -16
	_deploy_dock.offset_top = -156
	_deploy_dock.offset_bottom = -10
	Theme2XKO.style_panel(_deploy_dock, "gold")
	add_child(_deploy_dock)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 8)
	_deploy_dock.add_child(pvb)

	var ptop := HBoxContainer.new()
	ptop.add_theme_constant_override("separation", 10)
	_deploy_hint_lbl = Label.new()
	_deploy_hint_lbl.text = _tr("guide.deploy")
	_deploy_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deploy_hint_lbl.add_theme_font_size_override("font_size", 15)
	_deploy_hint_lbl.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	ptop.add_child(_deploy_hint_lbl)

	var clear_dep_btn := Button.new()
	clear_dep_btn.text = _tr("ui.draft.clear")
	Theme2XKO.style_button(clear_dep_btn, "crimson")
	clear_dep_btn.pressed.connect(func() -> void:
		_placements.clear()
		_selected_deploy_idx = 0
		_rebuild_deploy_dock()
		_emit_deploy_preview()
	)
	ptop.add_child(clear_dep_btn)

	var auto_btn := Button.new()
	auto_btn.text = _tr("deploy.auto")
	Theme2XKO.style_button(auto_btn, "teal")
	auto_btn.pressed.connect(func() -> void:
		_auto_deploy()
		_selected_deploy_idx = 0
		_rebuild_deploy_dock()
	)
	ptop.add_child(auto_btn)

	_confirm_deploy_btn = Button.new()
	_confirm_deploy_btn.text = _tr("deploy.launch")
	Theme2XKO.style_button(_confirm_deploy_btn, "gold")
	_confirm_deploy_btn.pressed.connect(func() -> void:
		if _placements.size() < _selected_roster.size():
			_auto_deploy()
		deploy_submitted.emit(_get_clean_placements())
	)
	ptop.add_child(_confirm_deploy_btn)
	pvb.add_child(ptop)

	_deploy_chips_box = HBoxContainer.new()
	_deploy_chips_box.add_theme_constant_override("separation", 6)
	_deploy_chips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_child(_deploy_chips_box)

func _show_unit_brief(uid: String) -> void:
	var u: Dictionary = _units_db.get(uid, {})
	if u.is_empty():
		return
	var p_path := "res://assets/sprites/portraits/portrait_%s.png" % uid.to_lower().replace("-", "_")
	if ResourceLoader.exists(p_path):
		_brief_portrait.texture = load(p_path)
	var div := _div_label(str(u.get("division", "")))
	_brief_title.text = "%s (%s)" % [_unit_name(uid), div]
	var hp := int(u.get("hp", 1))
	var mbw := int(u.get("move_bw", 1))
	var sbw := int(u.get("skill_bw", 0))
	var scd := int(u.get("skill_cd", 0))
	_brief_stats.text = "%s %d  |  %s %d  |  %s %d  |  %s %d" % [
		_tr("common.hp"), hp, _tr("hud.move"), mbw, _tr("hud.skill"), sbw, _tr("common.cd"), scd
	]
	var lines: PackedStringArray = []
	var desc_k := str(u.get("desc_key", ""))
	if desc_k != "":
		lines.append(_tr(desc_k))
	var sk_name_k := str(u.get("skill_name_key", ""))
	var sk_desc_k := str(u.get("skill_desc_key", ""))
	if sk_name_k != "":
		lines.append("\n[%s]" % _tr(sk_name_k))
	if sk_desc_k != "":
		lines.append(_tr(sk_desc_k))
	_brief_desc.text = "\n".join(lines)

func _apply_preset(preset: Dictionary) -> void:
	if preset.has("roster") and preset["roster"] is Array:
		_selected_roster = preset["roster"].duplicate()
		_refresh_roster_status()

func _toggle_unit(uid: String) -> void:
	if uid == "CMD-01":
		return
	var u: Dictionary = _units_db.get(uid, {})
	var role := str(u.get("role", ""))
	var div := str(u.get("division", ""))

	var existing_count := 0
	var reg_total := 0
	var spec_total := 0
	var div_count := 0
	for item_v in _selected_roster:
		var item := str(item_v)
		if item == uid:
			existing_count += 1
		var iu: Dictionary = _units_db.get(item, {})
		var ir := str(iu.get("role", ""))
		if ir == "REGULAR":
			reg_total += 1
		elif ir == "SPEC_OP":
			spec_total += 1
			if str(iu.get("division", "")) == div:
				div_count += 1

	if role == "SPEC_OP":
		if existing_count > 0:
			_selected_roster.erase(uid)
		elif spec_total < 3 and div_count < 2:
			_selected_roster.append(uid)
	elif role == "REGULAR":
		if existing_count >= 2 or reg_total >= 4:
			var idx := _selected_roster.rfind(uid)
			if idx >= 0:
				_selected_roster.remove_at(idx)
		else:
			_selected_roster.append(uid)
	_refresh_roster_status()

func _refresh_roster_status() -> void:
	var reg_count := 0
	var spec_count := 0
	var counts: Dictionary = {}
	var display_names: PackedStringArray = []
	for uid_v in _selected_roster:
		var uid := str(uid_v)
		counts[uid] = int(counts.get(uid, 0)) + 1
		display_names.append(_unit_name(uid))
		if uid.begins_with("REG-"):
			reg_count += 1
		elif uid != "CMD-01":
			spec_count += 1

	for uid in _unit_buttons.keys():
		var b: Button = _unit_buttons[uid]
		var u: Dictionary = _units_db.get(uid, {})
		var hp := int(u.get("hp", 1))
		var cnt := int(counts.get(uid, 0))
		var mark := " x%d" % cnt if cnt > 0 else ""
		b.text = "%s%s\n%s %d" % [_unit_name(uid), mark, _tr("common.hp"), hp]
		Theme2XKO.style_button(b, "teal" if cnt > 0 else "dark")

	if _roster_lbl != null:
		_roster_lbl.text = "%s (%d/8): %s" % [_tr("draft.presets"), _selected_roster.size(), " / ".join(display_names)]
	var valid := (_selected_roster.size() == 8 and reg_count == 4 and spec_count == 3)
	if _status_lbl != null:
		_status_lbl.text = "%s %d/4  |  %s %d/3" % [_tr("draft.regular_count"), reg_count, _tr("draft.specop_count"), spec_count]
	if _confirm_draft_btn != null:
		_confirm_draft_btn.disabled = not valid

func _rebuild_deploy_dock() -> void:
	if _deploy_chips_box == null:
		return
	for ch in _deploy_chips_box.get_children():
		ch.queue_free()
	var col_letters := "ABCDEFGH"
	for i in range(_selected_roster.size()):
		var uid := str(_selected_roster[i])
		var pidx := _find_placement_for_roster_slot(i)
		var pos_str := _tr("deploy.remaining")
		if pidx >= 0:
			var p := Contracts.arr_to_vec(_placements[pidx].get("pos", [0, 0]))
			pos_str = "%s%d" % [col_letters.substr(p.y, 1), p.x + 1]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(145, 76)
		btn.expand_icon = true
		var p_path := "res://assets/sprites/portraits/portrait_%s.png" % uid.to_lower().replace("-", "_")
		if ResourceLoader.exists(p_path):
			btn.icon = load(p_path)
		btn.text = "%s\n[%s]" % [_unit_name(uid), pos_str]
		if i == _selected_deploy_idx:
			Theme2XKO.style_button(btn, "gold")
		elif pidx >= 0:
			Theme2XKO.style_button(btn, "teal")
		else:
			Theme2XKO.style_button(btn, "dark")
		var slot := i
		btn.pressed.connect(func() -> void:
			_selected_deploy_idx = slot
			_rebuild_deploy_dock()
		)
		_deploy_chips_box.add_child(btn)

	if _confirm_deploy_btn != null:
		_confirm_deploy_btn.disabled = (_placements.size() < _selected_roster.size())

func _auto_deploy() -> void:
	_placements.clear()
	var presets_pos: Array = [
		Vector2i(7, 3), Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4),
		Vector2i(5, 1), Vector2i(5, 3), Vector2i(5, 5), Vector2i(5, 6)
	] if _player_id == 0 else [
		Vector2i(0, 4), Vector2i(1, 5), Vector2i(1, 4), Vector2i(1, 3),
		Vector2i(2, 6), Vector2i(2, 4), Vector2i(2, 2), Vector2i(2, 1)
	]
	for i in range(_selected_roster.size()):
		var pos: Vector2i = presets_pos[i % presets_pos.size()]
		_placements.append({
			"_slot": i,
			"def_id": str(_selected_roster[i]),
			"pos": [pos.x, pos.y]
		})
	_emit_deploy_preview()
