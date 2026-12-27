class_name MainMenuUI
extends Control

signal start_ai_requested(difficulty: int, timer_enabled: bool)
signal open_lobby_requested(initial_tab: int)
signal open_puzzles_requested()
signal open_replay_requested()
signal open_settings_requested()
signal settings_changed(settings: Dictionary)

var _timer_check: CheckButton

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	# Halftone comic war-room backdrop
	var bg := ColorRect.new()
	bg.color = Color(0.045, 0.068, 0.105, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://shaders/comic_halftone_bg.gdshader"):
		var sh := load("res://shaders/comic_halftone_bg.gdshader") as Shader
		if sh != null:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("bg_color", Color(0.048, 0.072, 0.112, 0.98))
			mat.set_shader_parameter("dot_color", Color(0.18, 0.77, 0.71, 0.22))
			bg.material = mat
	add_child(bg)

	# Bold slanted graphic-novel accent bands
	var band_top := ColorRect.new()
	band_top.color = Color(0.18, 0.77, 0.71, 0.16)
	band_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band_top.offset_top = 0
	band_top.offset_bottom = 12
	band_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band_top)

	var band_side := ColorRect.new()
	band_side.color = Color(0.90, 0.22, 0.27, 0.10)
	band_side.anchor_left = 0.0
	band_side.anchor_right = 0.44
	band_side.anchor_top = 0.0
	band_side.anchor_bottom = 1.0
	band_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band_side)

	# Asymmetric 2-Column Cold War Tactical Command Layout
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 56)
	add_child(margin)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 52)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(cols)

	# === LEFT HERO COLUMN: Title Lockup + Live In-Game Unit Squad Showcase ===
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_col.add_theme_constant_override("separation", 18)
	cols.add_child(left_col)

	var accent_strip := ColorRect.new()
	accent_strip.custom_minimum_size = Vector2(120, 7)
	accent_strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent_strip.color = Theme2XKO.COL_GOLD
	left_col.add_child(accent_strip)

	var title := Label.new()
	title.text = _tr("game.title")
	title.add_theme_font_size_override("font_size", 62)
	title.add_theme_color_override("font_color", Theme2XKO.COL_IVORY)
	title.add_theme_color_override("font_outline_color", Theme2XKO.COL_INK)
	title.add_theme_constant_override("outline_size", 12)
	left_col.add_child(title)

	var sub := Label.new()
	sub.text = _tr("game.subtitle")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Theme2XKO.COL_TEAL)
	sub.add_theme_color_override("font_outline_color", Theme2XKO.COL_INK)
	sub.add_theme_constant_override("outline_size", 4)
	left_col.add_child(sub)

	# Live in-game unit showcase strip (shows ACTUAL game unit models cleanly!)
	var squad_panel := PanelContainer.new()
	Theme2XKO.style_panel(squad_panel, "teal")
	left_col.add_child(squad_panel)

	var squad_row := HBoxContainer.new()
	squad_row.add_theme_constant_override("separation", 12)
	squad_row.alignment = BoxContainer.ALIGNMENT_CENTER
	squad_panel.add_child(squad_row)

	for slug_v in ["cmd_01", "ast_02", "ast_01", "def_01", "rcn_01"]:
		var slug: String = str(slug_v)
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(96, 108)
		slot.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.055, 0.085, 0.13, 0.95), Color("#263A50"), 2, 3, 6, 6))
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_child(svb)
		var tex_p := "res://assets/sprites/units/unit_%s_p1.png" % slug
		if ResourceLoader.exists(tex_p):
			var tr := TextureRect.new()
			tr.texture = load(tex_p) as Texture2D
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(76, 76)
			svb.add_child(tr)
		var def_key: String = slug.to_upper().replace("_", "-")
		var ulbl := Label.new()
		ulbl.text = _tr("unit.%s.name" % def_key, def_key)
		ulbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ulbl.add_theme_font_size_override("font_size", 11)
		ulbl.add_theme_color_override("font_color", Theme2XKO.COL_DIM)
		svb.add_child(ulbl)
		squad_row.add_child(slot)

	# === RIGHT COMMAND DECK COLUMN ===
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Theme2XKO.style_panel(card, "gold")
	cols.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 13)
	card.add_child(vb)

	_timer_check = CheckButton.new()
	_timer_check.text = _tr("menu.timer_45")
	_timer_check.button_pressed = false
	vb.add_child(_timer_check)

	var ai_row := HBoxContainer.new()
	ai_row.add_theme_constant_override("separation", 12)
	var btn_ai_std := Button.new()
	btn_ai_std.text = "%s (%s)" % [_tr("menu.play_ai"), _tr("menu.diff_standard")]
	btn_ai_std.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_std.custom_minimum_size = Vector2(0, 56)
	btn_ai_std.add_theme_font_size_override("font_size", 17)
	Theme2XKO.style_button(btn_ai_std, "teal")
	btn_ai_std.pressed.connect(func() -> void: start_ai_requested.emit(Contracts.AIDifficulty.STANDARD, _timer_check.button_pressed))
	ai_row.add_child(btn_ai_std)

	var btn_ai_hard := Button.new()
	btn_ai_hard.text = "%s (%s)" % [_tr("menu.play_ai"), _tr("menu.diff_hard")]
	btn_ai_hard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_hard.custom_minimum_size = Vector2(0, 56)
	btn_ai_hard.add_theme_font_size_override("font_size", 17)
	Theme2XKO.style_button(btn_ai_hard, "gold")
	btn_ai_hard.pressed.connect(func() -> void: start_ai_requested.emit(Contracts.AIDifficulty.HARD, _timer_check.button_pressed))
	ai_row.add_child(btn_ai_hard)
	vb.add_child(ai_row)

	var btn_puzzles := Button.new()
	btn_puzzles.text = _tr("menu.puzzles")
	btn_puzzles.custom_minimum_size = Vector2(0, 50)
	btn_puzzles.add_theme_font_size_override("font_size", 16)
	Theme2XKO.style_button(btn_puzzles, "crimson")
	btn_puzzles.pressed.connect(func() -> void: open_puzzles_requested.emit())
	vb.add_child(btn_puzzles)

	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 12)
	var btn_host := Button.new()
	btn_host.text = _tr("lobby.host_tab")
	btn_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_host.custom_minimum_size = Vector2(0, 46)
	Theme2XKO.style_button(btn_host, "dark")
	btn_host.pressed.connect(func() -> void: open_lobby_requested.emit(0))
	net_row.add_child(btn_host)

	var btn_join := Button.new()
	btn_join.text = _tr("lobby.join_tab")
	btn_join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_join.custom_minimum_size = Vector2(0, 46)
	Theme2XKO.style_button(btn_join, "dark")
	btn_join.pressed.connect(func() -> void: open_lobby_requested.emit(1))
	net_row.add_child(btn_join)
	vb.add_child(net_row)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 12)
	var btn_replay := Button.new()
	btn_replay.text = _tr("menu.replay")
	btn_replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_replay.custom_minimum_size = Vector2(0, 44)
	Theme2XKO.style_button(btn_replay, "dark")
	btn_replay.pressed.connect(func() -> void: open_replay_requested.emit())
	util_row.add_child(btn_replay)

	var btn_settings := Button.new()
	btn_settings.text = _tr("menu.settings")
	btn_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_settings.custom_minimum_size = Vector2(0, 44)
	Theme2XKO.style_button(btn_settings, "dark")
	btn_settings.pressed.connect(func() -> void: open_settings_requested.emit())
	util_row.add_child(btn_settings)
	vb.add_child(util_row)
