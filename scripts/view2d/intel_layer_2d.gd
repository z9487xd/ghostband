class_name IntelLayer2D
extends Node2D

const SHADER_INTEL := preload("res://shaders/comic_intel_overlay.gdshader")

var _font_bold: Font = null

func _ready() -> void:
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_bold = load("res://assets/fonts/msjhbd.ttc") as Font

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		var s := str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
		if not s.is_empty() and s != key:
			return s
	return fallback if fallback != "" else key

func clear_overlays() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

func render_snapshot(snapshot: Dictionary) -> void:
	clear_overlays()
	if snapshot.is_empty():
		return

	var shrink_phase: int = int(snapshot.get("shrink_phase", 0))
	if shrink_phase > 0:
		for r in range(View2DContracts.BOARD_SIZE):
			for c in range(View2DContracts.BOARD_SIZE):
				var dist_edge: int = mini(mini(r, 7 - r), mini(c, 7 - c))
				if dist_edge < shrink_phase:
					_add_shader_tile(Vector2i(r, c), View2DContracts.COL_SHRINK, 2, Vector2(96, 96))

	var intel: Dictionary = snapshot.get("intel", {})
	for nb in intel.get("noise_boxes", []):
		if not (nb is Dictionary):
			continue
		var center: Vector2i = Contracts.arr_to_vec(nb.get("center", [-1, -1]))
		var radius: int = int(nb.get("radius", 1))
		if center.x >= 0:
			var sz: float = float(radius * 2 + 1) * View2DContracts.TILE_PX
			var rect := _add_shader_tile(center, View2DContracts.COL_NOISE, 0, Vector2(sz, sz))
			var t_left := int(nb.get("turns_left", 1))
			var bpos := rect.position + Vector2(6.0, 6.0)
			_add_badge("%s (%d)" % [_tr("intel.noise_badge"), t_left], bpos, View2DContracts.COL_NOISE)

	for df in intel.get("df_sectors", []):
		if not (df is Dictionary):
			continue
		var origin: Vector2i = Contracts.arr_to_vec(df.get("origin", [-1, -1]))
		var sector_idx: int = int(df.get("sector_idx", 0))
		var df_cnt: int = int(df.get("count", 0))
		if origin.x >= 0:
			var wedge := _add_shader_tile(origin, View2DContracts.COL_DF, 1, Vector2(820, 820))
			wedge.pivot_offset = Vector2(410, 410)
			wedge.rotation_degrees = float(sector_idx) * 45.0
			var ang := deg_to_rad(float(sector_idx) * 45.0)
			var bpos := View2DContracts.cell_to_local(origin) + Vector2(cos(ang), sin(ang)) * 110.0 - Vector2(46.0, 12.0)
			_add_badge("%s x%d" % [_tr("intel.df_badge"), df_cnt], bpos, View2DContracts.COL_DF)

	for p in intel.get("pings", []):
		if not (p is Dictionary):
			continue
		var pos: Vector2i = Contracts.arr_to_vec(p.get("pos", [-1, -1]))
		var count: int = int(p.get("count", 1))
		if pos.x >= 0:
			_add_ping_marker(pos, count >= 2, View2DContracts.COL_P2_MAIN)
			var bpos := View2DContracts.cell_to_local(pos) + Vector2(-42.0, -44.0)
			_add_badge("%s x%d" % [_tr("intel.ping_badge"), count], bpos, View2DContracts.COL_P2_MAIN)

	for tr in intel.get("tracked", []):
		if not (tr is Dictionary):
			continue
		var pos: Vector2i = Contracts.arr_to_vec(tr.get("pos", [-1, -1]))
		if pos.x >= 0:
			_add_ping_marker(pos, false, View2DContracts.COL_P1_ACCENT)
			var bpos := View2DContracts.cell_to_local(pos) + Vector2(-42.0, -44.0)
			_add_badge(_tr("intel.tracked_badge"), bpos, View2DContracts.COL_P1_ACCENT)

	for g in intel.get("ghosts", []):
		if not (g is Dictionary):
			continue
		var pos: Vector2i = Contracts.arr_to_vec(g.get("pos", [-1, -1]))
		if pos.x >= 0:
			_add_ping_marker(pos, false, Color(0.94, 0.93, 0.91, 0.5))

	for w in intel.get("wreckages", []):
		if not (w is Dictionary):
			continue
		var pos: Vector2i = Contracts.arr_to_vec(w.get("pos", [-1, -1]))
		if pos.x >= 0:
			_add_prop_sprite("res://assets/sprites/terrain/prop_wreckage.png", pos)
			var bpos := View2DContracts.cell_to_local(pos) + Vector2(-34.0, 22.0)
			_add_badge(_tr("intel.wreck_badge"), bpos, Color("#94A3B8"))

	var is_god := int(snapshot.get("observer", 0)) == Contracts.ViewMode.GOD_VIEW and snapshot.has("all_mines")
	if is_god:
		for m_entry in snapshot.get("all_mines", []):
			if m_entry is Dictionary:
				var mpos: Vector2i = Contracts.arr_to_vec(m_entry.get("pos", [-1, -1]))
				if mpos.x >= 0:
					_add_prop_sprite("res://assets/sprites/terrain/prop_mine.png", mpos)
	else:
		for m in snapshot.get("own_mines", []):
			var pos: Vector2i = Contracts.arr_to_vec(m)
			if pos.x >= 0:
				_add_prop_sprite("res://assets/sprites/terrain/prop_mine.png", pos)

	for z in snapshot.get("zones", []):
		if z is Dictionary:
			var zc: Vector2i = Contracts.arr_to_vec(z.get("center", [-1, -1]))
			if zc.x >= 0:
				var ztype := str(z.get("type", ""))
				var zcol := Color(0.45, 0.52, 0.62, 0.32) if ztype == "smoke" else Color(0.42, 0.36, 0.92, 0.28)
				var zrect := _add_shader_tile(zc, zcol, 0, Vector2(View2DContracts.TILE_PX * 3.0, View2DContracts.TILE_PX * 3.0))
				var bkey := "intel.smoke_badge" if ztype == "smoke" else "intel.jammer_badge"
				var bcol := Color("#CBD5E1") if ztype == "smoke" else Color("#A5B4FC")
				var tl := int(z.get("turns_left", 1))
				_add_badge("%s (%d)" % [_tr(bkey), tl], zrect.position + Vector2(6.0, 6.0), bcol)

func _add_badge(text: String, pos: Vector2, accent: Color) -> void:
	if text.is_empty():
		return
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = pos
	panel.z_index = 4
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.12, 0.90)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.border_width_left = 5
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	if _font_bold != null:
		lbl.add_theme_font_override("font", _font_bold)
	panel.add_child(lbl)
	add_child(panel)

func _add_shader_tile(cell: Vector2i, col: Color, mode: int, size: Vector2) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = size
	rect.position = View2DContracts.cell_to_local(cell) - size * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_INTEL
	mat.set_shader_parameter("tint_color", col)
	mat.set_shader_parameter("mode", mode)
	rect.material = mat
	add_child(rect)
	return rect

func _add_ping_marker(cell: Vector2i, dual_ring: bool, col: Color) -> void:
	var center: Vector2 = View2DContracts.cell_to_local(cell)
	var ring := Line2D.new()
	ring.default_color = col
	ring.width = 4.0
	ring.closed = true
	var pts: PackedVector2Array = []
	for i in range(20):
		var a: float = float(i) / 20.0 * TAU
		pts.append(center + Vector2(cos(a), sin(a)) * 30.0)
	ring.points = pts
	add_child(ring)
	if dual_ring:
		var inner := Line2D.new()
		inner.default_color = View2DContracts.COL_P1_ACCENT
		inner.width = 3.0
		inner.closed = true
		var ipts: PackedVector2Array = []
		for i in range(20):
			var a: float = float(i) / 20.0 * TAU
			ipts.append(center + Vector2(cos(a), sin(a)) * 18.0)
		inner.points = ipts
		add_child(inner)

func _add_prop_sprite(path: String, cell: Vector2i) -> void:
	if not ResourceLoader.exists(path):
		return
	var sp := Sprite2D.new()
	sp.texture = load(path) as Texture2D
	sp.position = View2DContracts.cell_to_local(cell)
	sp.scale = Vector2(0.55, 0.55)
	add_child(sp)
