class_name UnitHoverCard
extends PanelContainer

const SETTINGS_PATH := "user://settings.json"

var _enabled: bool = true
var _units_db: Dictionary = {}
var _div_bar: ColorRect
var _portrait: TextureRect
var _title_lbl: Label
var _sub_lbl: Label
var _hp_bar: ProgressBar
var _hp_lbl: Label
var _stats_lbl: Label
var _status_lbl: Label
var _grid_title: Label
var _desc_lbl: Label
var _move_grid: GridContainer
var _move_cells: Array[ColorRect] = []
var _last_cell: Vector2i = Vector2i(-1, -1)

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size = Vector2(292, 0)
	_apply_comic_style()
	_load_settings()
	_load_units_db()
	_build_ui()

func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled:
		hide_card()
	_save_settings()

func is_enabled() -> bool:
	return _enabled

func hide_card() -> void:
	visible = false
	_last_cell = Vector2i(-1, -1)

func show_for_cell(cell: Vector2i, snapshot: Dictionary, screen_pos: Vector2) -> void:
	if not _enabled or cell.x < 0 or cell.x >= 8 or cell.y < 0 or cell.y >= 8:
		hide_card()
		return

	_last_cell = cell
	_position_near(screen_pos)

	var overlay_notes := _collect_cell_overlay_notes(cell, snapshot)
	var is_god := int(snapshot.get("observer", 0)) == Contracts.ViewMode.GOD_VIEW and snapshot.has("all_units")

	# 1. Check own units (or all units in Replay GOD_VIEW)
	var unit_pool: Array = snapshot.get("all_units", []) if is_god else snapshot.get("own_units", [])
	var cell_units: Array = []
	for u_v in unit_pool:
		if not (u_v is Dictionary):
			continue
		var p := Contracts.arr_to_vec((u_v as Dictionary).get("pos", [-1, -1]))
		if p == cell:
			cell_units.append(u_v)

	if not cell_units.is_empty():
		var primary: Dictionary = cell_units[0]
		var is_enemy_god := is_god and int(primary.get("owner", 0)) == 1
		_populate_unit(primary, is_enemy_god)
		var extra_lines: Array[String] = []
		if cell_units.size() >= 2:
			var partner: Dictionary = cell_units[1]
			var p_def := str(partner.get("def_id", ""))
			var p_name := _tr("unit.%s.name" % p_def, p_def)
			extra_lines.append(_tr("hover.stacked_hint") % p_name)
		for n_line in overlay_notes:
			extra_lines.append(n_line)
		if not extra_lines.is_empty():
			_desc_lbl.text = ("%s\n\n%s" % [_desc_lbl.text, "\n".join(extra_lines)]).strip_edges()
		visible = true
		return

	# 2. Check IDENTIFIED intel (never unspotted enemies!)
	var intel: Dictionary = snapshot.get("intel", {})
	var identified: Array = intel.get("identified", [])
	for id_v in identified:
		if not (id_v is Dictionary):
			continue
		var id_entry: Dictionary = id_v
		var p := Contracts.arr_to_vec(id_entry.get("pos", [-1, -1]))
		if p == cell:
			var units_list: Array = id_entry.get("units", [])
			if not units_list.is_empty() and units_list[0] is Dictionary:
				_populate_unit(units_list[0], true)
				if units_list.size() >= 2 and units_list[1] is Dictionary:
					var p2_def := str((units_list[1] as Dictionary).get("def_id", ""))
					_desc_lbl.text += "\n\n" + (_tr("hover.stacked_hint") % _tr("unit.%s.name" % p2_def, p2_def))
				if not overlay_notes.is_empty():
					_desc_lbl.text += "\n" + "\n".join(overlay_notes)
				visible = true
				return

	# 3. Check Observer-Known Intel & Zone Markers (100% anti-probe, strictly from observer snapshot!)
	for m in snapshot.get("own_mines", []):
		if Contracts.arr_to_vec(m) == cell:
			_populate_tile(_tr("intel.mine_title"), _tr("intel.mine_desc"), View2DContracts.COL_P2_MAIN)
			visible = true
			return

	for p_v in intel.get("pings", []):
		if p_v is Dictionary and Contracts.arr_to_vec((p_v as Dictionary).get("pos", [-1, -1])) == cell:
			var cnt := int((p_v as Dictionary).get("count", 1))
			var tl := int((p_v as Dictionary).get("turns_left", 1))
			_populate_tile(_tr("intel.ping_title") % cnt, _tr("intel.ping_desc") % tl, View2DContracts.COL_P2_MAIN)
			visible = true
			return

	for tr_v in intel.get("tracked", []):
		if tr_v is Dictionary and Contracts.arr_to_vec((tr_v as Dictionary).get("pos", [-1, -1])) == cell:
			var tl := int((tr_v as Dictionary).get("turns_left", 1))
			_populate_tile(_tr("intel.tracked_title"), _tr("intel.tracked_desc") % tl, View2DContracts.COL_P1_ACCENT)
			visible = true
			return

	for w_v in intel.get("wreckages", []):
		if w_v is Dictionary and Contracts.arr_to_vec((w_v as Dictionary).get("pos", [-1, -1])) == cell:
			var tl := int((w_v as Dictionary).get("turns_left", 1))
			_populate_tile(_tr("intel.wreck_title"), _tr("intel.wreck_desc") % tl, Color("#94A3B8"))
			visible = true
			return

	# 4. Static terrain (100% anti-probe neutral)
	if cell in Contracts.WALL_CELLS:
		var wdesc := _tr("hover.wall.desc")
		if not overlay_notes.is_empty():
			wdesc += "\n\n" + "\n".join(overlay_notes)
		_populate_tile(_tr("hover.wall.title"), wdesc, View2DContracts.COL_GRID)
		visible = true
		return

	if cell in Contracts.RELAY_CELLS:
		var rdesc := _tr("hover.relay.desc")
		if not overlay_notes.is_empty():
			rdesc += "\n\n" + "\n".join(overlay_notes)
		_populate_tile(_tr("hover.relay.title"), rdesc, View2DContracts.COL_DF)
		visible = true
		return

	# 5. Area overlays covering this tile (Smoke, Jammer, Orange Noise Box, Shrink border)
	for z_v in snapshot.get("zones", []):
		if z_v is Dictionary:
			var zc := Contracts.arr_to_vec((z_v as Dictionary).get("center", [-1, -1]))
			if zc.x >= 0 and BoardGeo.d_inf(cell, zc) <= 1:
				var ztype := str((z_v as Dictionary).get("type", ""))
				var tl := int((z_v as Dictionary).get("turns_left", 1))
				if ztype == "smoke":
					_populate_tile(_tr("intel.smoke_title"), _tr("intel.smoke_desc") % tl, Color("#CBD5E1"))
				else:
					_populate_tile(_tr("intel.jammer_title"), _tr("intel.jammer_desc") % tl, Color("#A5B4FC"))
				visible = true
				return

	for nb_v in intel.get("noise_boxes", []):
		if nb_v is Dictionary:
			var nc := Contracts.arr_to_vec((nb_v as Dictionary).get("center", [-1, -1]))
			var rad := int((nb_v as Dictionary).get("radius", 1))
			if nc.x >= 0 and BoardGeo.d_inf(cell, nc) <= rad:
				var tl := int((nb_v as Dictionary).get("turns_left", 1))
				_populate_tile(_tr("intel.noise_title"), _tr("intel.noise_desc") % tl, View2DContracts.COL_NOISE)
				visible = true
				return

	var shrink_phase := int(snapshot.get("shrink_phase", 0))
	if shrink_phase > 0:
		var dist_edge := mini(mini(cell.x, 7 - cell.x), mini(cell.y, 7 - cell.y))
		if dist_edge < shrink_phase:
			_populate_tile(_tr("intel.shrink_title"), _tr("intel.shrink_desc"), View2DContracts.COL_SHRINK)
			visible = true
			return

	# 6. Neutral open ground (identical whether empty or secretly occupied!)
	_populate_tile(
		_tr("hover.empty.title"),
		"%s (%s)" % [_tr("hover.empty.desc"), BoardGeo.cell_label(cell)],
		View2DContracts.COL_TILE_LIGHT
	)
	visible = true

func _collect_cell_overlay_notes(cell: Vector2i, snapshot: Dictionary) -> Array[String]:
	var notes: Array[String] = []
	var intel: Dictionary = snapshot.get("intel", {})
	for nb_v in intel.get("noise_boxes", []):
		if nb_v is Dictionary:
			var nc := Contracts.arr_to_vec((nb_v as Dictionary).get("center", [-1, -1]))
			var rad := int((nb_v as Dictionary).get("radius", 1))
			if nc.x >= 0 and BoardGeo.d_inf(cell, nc) <= rad:
				notes.append("[%s] %s" % [_tr("intel.noise_title"), _tr("intel.noise_desc") % int((nb_v as Dictionary).get("turns_left", 1))])
				break
	for z_v in snapshot.get("zones", []):
		if z_v is Dictionary:
			var zc := Contracts.arr_to_vec((z_v as Dictionary).get("center", [-1, -1]))
			if zc.x >= 0 and BoardGeo.d_inf(cell, zc) <= 1:
				var ztype := str((z_v as Dictionary).get("type", ""))
				var tl := int((z_v as Dictionary).get("turns_left", 1))
				if ztype == "smoke":
					notes.append("[%s] %s" % [_tr("intel.smoke_title"), _tr("intel.smoke_desc") % tl])
				else:
					notes.append("[%s] %s" % [_tr("intel.jammer_title"), _tr("intel.jammer_desc") % tl])
	return notes

func _populate_unit(u: Dictionary, is_enemy_intel: bool) -> void:
	var def_id := str(u.get("def_id", ""))
	var meta: Dictionary = _units_db.get(def_id, {})
	var div := str(meta.get("division", "REGULAR"))
	_div_bar.color = View2DContracts.COL_P2_MAIN if is_enemy_intel else _get_division_color(div)

	var id_slug := def_id.to_lower().replace("-", "_")
	var portrait_path := "res://assets/sprites/portraits/portrait_%s.png" % id_slug
	if not ResourceLoader.exists(portrait_path):
		portrait_path = "res://assets/ui/unit_portrait_%s.png" % id_slug
	if ResourceLoader.exists(portrait_path):
		_portrait.texture = load(portrait_path)
		_portrait.visible = true
	else:
		_portrait.visible = false

	var uname := _tr(str(meta.get("name_key", "unit.%s.name" % def_id)), def_id)
	var tag := _tr("hover.enemy_intel") if is_enemy_intel else _tr("hover.friendly")
	var div_zh := _tr("division.%s" % div, div)
	_title_lbl.text = uname
	_sub_lbl.text = "%s // %s" % [tag, div_zh]

	var hp := int(u.get("hp", 0))
	var max_hp := maxi(1, int(u.get("max_hp", meta.get("hp", 1))))
	var sh := int(u.get("shield", 0))
	_hp_bar.visible = true
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_lbl.text = "%s %d/%d   %s %d" % [_tr("common.hp"), hp, max_hp, _tr("common.shield"), sh]

	var cd := int(u.get("cd", 0))
	var move_bw := int(meta.get("move_bw", 1))
	var skill_bw := int(meta.get("skill_bw", 0))
	_stats_lbl.text = "%s %d/%d BW   %s %d" % [_tr("hud.move"), move_bw, skill_bw, _tr("common.cd"), cd]

	var status_parts: Array[String] = []
	var st: Dictionary = u.get("statuses", {})
	if int(st.get("burn", 0)) > 0:
		status_parts.append(_tr("hover.status_burn"))
	if bool(st.get("crippled", false)):
		status_parts.append(_tr("hover.status_crippled"))
	if bool(st.get("stunned", false)):
		status_parts.append(_tr("hover.status_stunned"))
	if bool(st.get("jammed", false)):
		status_parts.append(_tr("hover.status_jammed"))
	if int(st.get("cloak_turns", 0)) > 0:
		status_parts.append(_tr("hover.status_cloak"))
	_status_lbl.visible = not status_parts.is_empty()
	_status_lbl.text = " | ".join(status_parts)

	var desc_key := str(meta.get("skill_desc_key", ""))
	if desc_key == "":
		desc_key = str(meta.get("desc_key", ""))
	_desc_lbl.text = _tr(desc_key, "")

	_grid_title.visible = true
	_move_grid.visible = true
	_update_move_grid(str(meta.get("move_pattern", "CROSS_4")))

func _populate_tile(title_text: String, desc_text: String, accent: Color) -> void:
	if _div_bar == null:
		return
	_div_bar.color = accent
	_portrait.visible = false
	_title_lbl.text = title_text
	_sub_lbl.text = ""
	_hp_bar.visible = false
	_hp_lbl.text = ""
	_stats_lbl.text = ""
	_status_lbl.visible = false
	_desc_lbl.text = desc_text
	_grid_title.visible = false
	_move_grid.visible = false

func _get_division_color(div: String) -> Color:
	match div.to_upper():
		"COMMANDER":
			return View2DContracts.COL_P1_ACCENT
		"ASSAULT":
			return View2DContracts.COL_P2_MAIN
		"DEFENSE":
			return View2DContracts.COL_P1_MAIN
		"SUPPORT":
			return View2DContracts.COL_NOISE
		"RECON":
			return View2DContracts.COL_DF
		_:
			return View2DContracts.COL_P1_MAIN

func _update_move_grid(pattern: String) -> void:
	if _move_cells.size() != 25:
		return
	for i in range(25):
		var dr := (i / 5) - 2
		var dc := (i % 5) - 2
		var cr := _move_cells[i]
		if dr == 0 and dc == 0:
			cr.color = View2DContracts.COL_P1_ACCENT
		elif _pattern_allows(pattern, absi(dr), absi(dc)):
			cr.color = View2DContracts.COL_P1_MAIN
		else:
			cr.color = View2DContracts.COL_TILE_DARK

func _pattern_allows(pattern: String, adr: int, adc: int) -> bool:
	match pattern.to_upper():
		"CROSS_4", "ORTH_1":
			return (adr == 1 and adc == 0) or (adr == 0 and adc == 1)
		"DIAG_1":
			return adr == 1 and adc == 1
		"AROUND_8":
			return maxi(adr, adc) == 1
		"ORTH_1_2":
			return (adr == 0 and adc in [1, 2]) or (adc == 0 and adr in [1, 2])
		"ORTH_DIAG_1_2":
			return (adr == adc and adr in [1, 2]) or (adr == 0 and adc in [1, 2]) or (adc == 0 and adr in [1, 2])
		"KNIGHT_L":
			return (adr == 2 and adc == 1) or (adr == 1 and adc == 2)
		_:
			return (adr == 1 and adc == 0) or (adr == 0 and adc == 1)

func _position_near(screen_pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var pos := screen_pos + Vector2(20, 20)
	var sz := get_combined_minimum_size()
	if pos.x + sz.x > vp.x - 10:
		pos.x = screen_pos.x - sz.x - 20
	if pos.y + sz.y > vp.y - 10:
		pos.y = screen_pos.y - sz.y - 20
	pos.x = clampf(pos.x, 8.0, maxf(8.0, vp.x - sz.x - 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(8.0, vp.y - sz.y - 8.0))
	global_position = pos

func _apply_comic_style() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.052, 0.068, 0.098, 1.0)
	sb.border_color = Color("#F2B705")
	sb.set_border_width_all(3)
	sb.border_width_left = 5
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.88)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(4, 6)
	add_theme_stylebox_override("panel", sb)

func _build_ui() -> void:
	var font_res: Font = load("res://assets/fonts/msjhbd.ttc") if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc") else null

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	_div_bar = ColorRect.new()
	_div_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_div_bar.custom_minimum_size = Vector2(0, 5)
	_div_bar.color = View2DContracts.COL_P1_ACCENT
	vb.add_child(_div_bar)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 8)
	_portrait = TextureRect.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.custom_minimum_size = Vector2(56, 56)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(_portrait)

	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color("#F1EFE9"))
	if font_res != null:
		_title_lbl.add_theme_font_override("font", font_res)
	tvb.add_child(_title_lbl)
	_sub_lbl = Label.new()
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_lbl.add_theme_color_override("font_color", View2DContracts.COL_DF)
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	if font_res != null:
		_sub_lbl.add_theme_font_override("font", font_res)
	tvb.add_child(_sub_lbl)
	hdr.add_child(tvb)
	vb.add_child(hdr)

	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 10)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = View2DContracts.COL_TILE_DARK
	bg_sb.border_color = View2DContracts.COL_INK
	bg_sb.set_border_width_all(1)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = View2DContracts.COL_P1_MAIN
	_hp_bar.add_theme_stylebox_override("background", bg_sb)
	_hp_bar.add_theme_stylebox_override("fill", fill_sb)
	vb.add_child(_hp_bar)

	_hp_lbl = Label.new()
	_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_lbl.add_theme_font_size_override("font_size", 13)
	_hp_lbl.add_theme_color_override("font_color", Color("#F1EFE9"))
	if font_res != null:
		_hp_lbl.add_theme_font_override("font", font_res)
	vb.add_child(_hp_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_lbl.add_theme_color_override("font_color", View2DContracts.COL_P1_ACCENT)
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	if font_res != null:
		_stats_lbl.add_theme_font_override("font", font_res)
	vb.add_child(_stats_lbl)

	_status_lbl = Label.new()
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_lbl.visible = false
	_status_lbl.add_theme_color_override("font_color", View2DContracts.COL_NOISE)
	_status_lbl.add_theme_font_size_override("font_size", 12)
	if font_res != null:
		_status_lbl.add_theme_font_override("font", font_res)
	vb.add_child(_status_lbl)

	_grid_title = Label.new()
	_grid_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_title.text = _tr("hover.move_grid")
	_grid_title.add_theme_font_size_override("font_size", 11)
	_grid_title.add_theme_color_override("font_color", Color("#9FB1C6"))
	if font_res != null:
		_grid_title.add_theme_font_override("font", font_res)
	vb.add_child(_grid_title)

	_move_grid = GridContainer.new()
	_move_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_move_grid.columns = 5
	_move_grid.add_theme_constant_override("h_separation", 2)
	_move_grid.add_theme_constant_override("v_separation", 2)
	for i in range(25):
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.custom_minimum_size = Vector2(13, 13)
		cr.color = View2DContracts.COL_TILE_DARK
		_move_grid.add_child(cr)
		_move_cells.append(cr)
	vb.add_child(_move_grid)

	_desc_lbl = Label.new()
	_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 12)
	_desc_lbl.add_theme_color_override("font_color", Color("#C8D3E0"))
	if font_res != null:
		_desc_lbl.add_theme_font_override("font", font_res)
	vb.add_child(_desc_lbl)

func _load_units_db() -> void:
	if not FileAccess.file_exists("res://data/units.json"):
		return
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

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var raw := FileAccess.get_file_as_string(SETTINGS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary and parsed.has("hover_card_enabled"):
		_enabled = bool(parsed["hover_card_enabled"])

func _save_settings() -> void:
	var data := {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if parsed is Dictionary:
			data = parsed
	data["hover_card_enabled"] = _enabled
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
