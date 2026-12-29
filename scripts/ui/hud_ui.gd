class_name HudUI
extends Control

signal end_turn_requested()
signal camera_toggle_requested()
signal card_selected(card_id: String)
signal skill_requested(unit_id: String, skill_id: String)
signal move_mode_requested(unit_id: String)
signal attack_mode_requested(unit_id: String)
signal open_replay_requested()
signal return_menu_requested()
signal restart_puzzle_requested()
signal hover_toggle_requested()
signal help_toggle_requested()
signal settings_requested()
signal surrender_requested()
signal switch_stacked_unit_requested()
signal cutin_toggle_requested()

var _font_res: Font = null
var _units_db: Dictionary = {}
var _last_snapshot: Dictionary = {}
var _selected_unit_dict: Dictionary = {}

var _round_lbl: Label
var _phase_lbl: Label
var _shrink_lbl: Label
var _relay_lbl: Label
var _timer_lbl: Label
var _alert_lbl: Label
var _bw_lbl: Label
var _bw_pips: Array[ColorRect] = []
var _unit_icon: TextureRect
var _unit_icon_frame: PanelContainer
var _unit_name_lbl: Label
var _unit_hp_bar: ProgressBar
var _unit_sh_bar: ProgressBar
var _unit_lbl: Label
var _unit_btns_box: VBoxContainer
var _b_move: Button
var _b_atk: Button
var _b_skl: Button
var _b_skl2: Button
var _b_switch_stacked: Button
var _hover_btn: Button
var _cutin_btn: Button
var _card_hand: CardHandUI
var _combat_log: CombatLogUI
var _guide_banner: GuideBannerUI
var _airstrike_banner: PanelContainer
var _card_banner_panel: PanelContainer
var _card_banner_title: Label
var _card_banner_desc: Label
var _card_banner_tween: Tween
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween
var _end_turn_btn: Button
var _restart_puz_top_btn: Button
var _restart_puz_modal_btn: Button
var _gameover_modal: PanelContainer
var _gameover_title: Label
var _gameover_reason: Label
var _selected_unit_id: String = ""
var _selected_unit_name: String = ""
var _hover_enabled: bool = true

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_res = load("res://assets/fonts/msjhbd.ttc")
	if FileAccess.file_exists("res://data/units.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
		if parsed is Dictionary:
			_units_db = parsed
	_build_ui()
	_refresh_action_buttons()

func get_guide_banner() -> GuideBannerUI:
	return _guide_banner

func set_puzzle_mode(enabled: bool) -> void:
	if _restart_puz_top_btn != null:
		_restart_puz_top_btn.visible = enabled
	if _restart_puz_modal_btn != null:
		_restart_puz_modal_btn.visible = enabled

func set_hover_button_state(enabled: bool) -> void:
	_hover_enabled = enabled
	if _hover_btn != null:
		_hover_btn.text = _tr("hud.hover_on") if enabled else _tr("hud.hover_off")

func set_cutin_button_state(enabled: bool) -> void:
	if _cutin_btn != null:
		_cutin_btn.text = _tr("hud.cutin_on") if enabled else _tr("hud.cutin_off")

func set_stacked_partner(partner_dict: Dictionary) -> void:
	if _b_switch_stacked == null:
		return
	if partner_dict.is_empty():
		_b_switch_stacked.visible = false
	else:
		var p_def := str(partner_dict.get("def_id", ""))
		var p_name := _tr("unit.%s.name" % p_def, p_def)
		_b_switch_stacked.text = _tr("hud.switch_stacked") % p_name
		_b_switch_stacked.visible = true

func show_card_banner(is_enemy: bool, card_name: String, card_desc: String) -> void:
	if _card_banner_panel == null or _card_banner_title == null or _card_banner_desc == null:
		return
	var title_key := "hud.enemy_card_banner" if is_enemy else "hud.own_card_banner"
	_card_banner_title.text = _tr(title_key) % card_name
	_card_banner_desc.text = card_desc
	var accent := Color("#F43F5E") if is_enemy else Color("#C084FC")
	var bg := Color(0.16, 0.04, 0.08, 0.96) if is_enemy else Color(0.11, 0.05, 0.18, 0.96)
	_card_banner_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(bg, accent, 3, 3, 16, 8, 9, -0.05))
	_card_banner_title.add_theme_color_override("font_color", Theme2XKO.COL_GOLD if not is_enemy else Color("#FDA4AF"))
	_card_banner_panel.visible = true
	_card_banner_panel.modulate.a = 1.0
	if _card_banner_tween != null and _card_banner_tween.is_valid():
		_card_banner_tween.kill()
	_card_banner_tween = create_tween()
	_card_banner_tween.tween_interval(3.4)
	_card_banner_tween.tween_property(_card_banner_panel, "modulate:a", 0.0, 0.45)
	_card_banner_tween.tween_callback(func() -> void: _card_banner_panel.visible = false)

func set_targeting_hint(targeting_name: String) -> void:
	if _guide_banner != null:
		_guide_banner.update_for_state(Contracts.Phase.ACTION, true, _selected_unit_name, targeting_name)

func show_toast(msg: String, is_error: bool = true) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	var sb := _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = View2DContracts.COL_P2_MAIN if is_error else View2DContracts.COL_P1_ACCENT
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)

func _make_badge_pill(bg: Color, border: Color, left_w: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.border_width_left = left_w
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

func _style_button(btn: Button, bg: Color, hover_bg: Color, text_col: Color, border_col: Color = View2DContracts.COL_INK, skew_x: float = -0.06) -> void:
	if _font_res != null:
		btn.add_theme_font_override("font", _font_res)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color("#5B6B7F"))
	btn.add_theme_stylebox_override("normal", Theme2XKO.make_box(bg, border_col, 2, 2, 12, 7, 6, skew_x))
	btn.add_theme_stylebox_override("hover", Theme2XKO.make_box(hover_bg, View2DContracts.COL_P1_ACCENT, 2, 2, 12, 7, 8, skew_x))
	btn.add_theme_stylebox_override("pressed", Theme2XKO.make_box(bg.darkened(0.22), View2DContracts.COL_P1_MAIN, 2, 2, 12, 7, 6, skew_x))
	btn.add_theme_stylebox_override("disabled", Theme2XKO.make_box(Color("#0D131C"), Color("#1E2A3B"), 2, 2, 12, 7, 4, skew_x))

func _make_label(txt: String, size: int = 14, col: Color = Color("#F1EFE9")) -> Label:
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if _font_res != null:
		lbl.add_theme_font_override("font", _font_res)
	return lbl

func _wrap_pill(child: Control, border_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_badge_pill(Color(0.08, 0.12, 0.18, 0.95), border_col, 5))
	p.add_child(child)
	return p

func _make_stat_bar(fill_col: Color, max_v: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.min_value = 0.0
	bar.max_value = max_v
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0A0F17")
	bg.border_color = Color("#243347")
	bg.set_border_width_all(1)
	var fl := StyleBoxFlat.new()
	fl.bg_color = fill_col
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fl)
	return bar

func _build_ui() -> void:
	# === TOP TACTICAL TELEMETRY STRIP ===
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 56
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.05, 0.078, 0.118, 0.94)
	top_sb.border_color = Theme2XKO.COL_TEAL
	top_sb.border_width_bottom = 3
	top_sb.content_margin_left = 14
	top_sb.content_margin_right = 14
	top_sb.content_margin_top = 8
	top_sb.content_margin_bottom = 8
	top_bar.add_theme_stylebox_override("panel", top_sb)
	add_child(top_bar)

	var thb := HBoxContainer.new()
	thb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thb.add_theme_constant_override("separation", 10)
	top_bar.add_child(thb)

	_round_lbl = _make_label("%s 1/18" % _tr("common.round"), 14, Color("#F1EFE9"))
	thb.add_child(_wrap_pill(_round_lbl, Theme2XKO.COL_TEAL))

	_phase_lbl = _make_label(_tr("phase.ACTION"), 14, Theme2XKO.COL_GOLD)
	thb.add_child(_wrap_pill(_phase_lbl, Theme2XKO.COL_GOLD))

	_shrink_lbl = _make_label(_tr("hud.shrink_safe"), 13, Theme2XKO.COL_TEAL)
	thb.add_child(_wrap_pill(_shrink_lbl, Color("#263A50")))

	_relay_lbl = _make_label("%s: 0/0" % _tr("hud.relay"), 13, Theme2XKO.COL_CYAN)
	thb.add_child(_wrap_pill(_relay_lbl, Theme2XKO.COL_CYAN))

	_alert_lbl = _make_label("", 13, Theme2XKO.COL_CRIMSON)
	thb.add_child(_alert_lbl)

	_timer_lbl = _make_label("", 15, Theme2XKO.COL_GOLD)
	_timer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	thb.add_child(_timer_lbl)

	var cam_btn := Button.new()
	cam_btn.text = _tr("hud.camera_toggle")
	_style_button(cam_btn, Color("#182434"), Color("#24364E"), Color("#E2E8F0"), Color("#2E425B"), 0.0)
	cam_btn.pressed.connect(func() -> void: camera_toggle_requested.emit())
	thb.add_child(cam_btn)

	_hover_btn = Button.new()
	_hover_btn.text = _tr("hud.hover_on")
	_style_button(_hover_btn, Color("#182434"), Color("#24364E"), Color("#E2E8F0"), Color("#2E425B"), 0.0)
	_hover_btn.pressed.connect(func() -> void: hover_toggle_requested.emit())
	thb.add_child(_hover_btn)

	_cutin_btn = Button.new()
	_cutin_btn.text = _tr("hud.cutin_on")
	_style_button(_cutin_btn, Color("#182434"), Color("#24364E"), Theme2XKO.COL_GOLD, Color("#2E425B"), 0.0)
	_cutin_btn.pressed.connect(func() -> void: cutin_toggle_requested.emit())
	thb.add_child(_cutin_btn)

	var help_btn := Button.new()
	help_btn.text = _tr("hud.help_toggle")
	_style_button(help_btn, Color("#182434"), Color("#24364E"), Color("#E2E8F0"), Color("#2E425B"), 0.0)
	help_btn.pressed.connect(func() -> void: help_toggle_requested.emit())
	thb.add_child(help_btn)

	var settings_btn := Button.new()
	settings_btn.text = _tr("hud.settings")
	_style_button(settings_btn, Color("#182434"), Color("#24364E"), Color("#E2E8F0"), Color("#2E425B"), 0.0)
	settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	thb.add_child(settings_btn)

	_restart_puz_top_btn = Button.new()
	_restart_puz_top_btn.text = _tr("common.restart")
	_restart_puz_top_btn.visible = false
	_style_button(_restart_puz_top_btn, Theme2XKO.COL_CRIMSON, Color("#FF5A67"), Color("#F1EFE9"))
	_restart_puz_top_btn.pressed.connect(func() -> void: restart_puzzle_requested.emit())
	thb.add_child(_restart_puz_top_btn)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = _tr("hud.end_turn")
	_style_button(_end_turn_btn, Theme2XKO.COL_GOLD, Color("#FFD24C"), Theme2XKO.COL_INK)
	_end_turn_btn.pressed.connect(func() -> void: end_turn_requested.emit())
	thb.add_child(_end_turn_btn)

	# === STEP-BY-STEP GUIDANCE BANNER ===
	_guide_banner = GuideBannerUI.new()
	_guide_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_guide_banner.offset_left = -380
	_guide_banner.offset_right = 380
	_guide_banner.offset_top = 64
	_guide_banner.offset_bottom = 100
	add_child(_guide_banner)

	# === TACTICAL CARD CALLOUT BANNER (DISTINCT FROM UNIT SKILLS!) ===
	_card_banner_panel = PanelContainer.new()
	_card_banner_panel.visible = false
	_card_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_banner_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_card_banner_panel.offset_left = -330
	_card_banner_panel.offset_right = 330
	_card_banner_panel.offset_top = 104
	_card_banner_panel.offset_bottom = 166
	_card_banner_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.11, 0.05, 0.18, 0.96), Color("#C084FC"), 3, 3, 16, 8, 9, -0.05))
	var cb_vb := VBoxContainer.new()
	cb_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb_vb.add_theme_constant_override("separation", 2)
	_card_banner_panel.add_child(cb_vb)
	_card_banner_title = _make_label("", 17, Theme2XKO.COL_GOLD)
	_card_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb_vb.add_child(_card_banner_title)
	_card_banner_desc = _make_label("", 13, Color("#F1EFE9"))
	_card_banner_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_banner_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cb_vb.add_child(_card_banner_desc)
	add_child(_card_banner_panel)

	# === PERSISTENT AIRSTRIKE WARNING BANNER (EXPLAINS WHAT BOMBARDMENT IS!) ===
	_airstrike_banner = PanelContainer.new()
	_airstrike_banner.visible = false
	_airstrike_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_airstrike_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_airstrike_banner.offset_left = -360
	_airstrike_banner.offset_right = 360
	_airstrike_banner.offset_top = 172
	_airstrike_banner.offset_bottom = 228
	_airstrike_banner.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.20, 0.04, 0.05, 0.96), Theme2XKO.COL_CRIMSON, 3, 3, 14, 6, 8, 0.0))
	var ab_vb := VBoxContainer.new()
	ab_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ab_vb.add_theme_constant_override("separation", 2)
	_airstrike_banner.add_child(ab_vb)
	var ab_t := _make_label(_tr("hud.airstrike_banner_title"), 15, Theme2XKO.COL_GOLD)
	ab_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ab_vb.add_child(ab_t)
	var ab_d := _make_label(_tr("hud.airstrike_banner_desc"), 12, Color("#FEE2E2"))
	ab_d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ab_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab_vb.add_child(ab_d)
	add_child(_airstrike_banner)

	# === FEEDBACK TOAST ===
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -260
	_toast_panel.offset_right = 260
	_toast_panel.offset_top = 108
	_toast_panel.offset_bottom = 148
	_toast_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.09, 0.05, 0.07, 0.96), Theme2XKO.COL_CRIMSON, 3, 2, 12, 6, 8, -0.06))
	_toast_lbl = _make_label("", 15, Color("#FFF6D6"))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)
	add_child(_toast_panel)

	# === LEFT PANEL: TACTICAL BW ENERGY + LIVE UNIT DOSSIER + ACTION DECK ===
	var left_panel := PanelContainer.new()
	left_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	left_panel.offset_left = 14
	left_panel.offset_right = 312
	left_panel.offset_top = -258
	left_panel.offset_bottom = 242
	left_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.055, 0.085, 0.128, 0.95), Color("#263A52"), 2, 3, 12, 10, 7))
	add_child(left_panel)

	var lvb := VBoxContainer.new()
	lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvb.add_theme_constant_override("separation", 9)
	left_panel.add_child(lvb)

	# Segmented 10-pip BW Energy Reactor Meter!
	var bw_hdr := HBoxContainer.new()
	bw_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bw_lbl = _make_label("%s: 0 / %d" % [_tr("common.bw"), Contracts.MAX_BW], 15, Theme2XKO.COL_GOLD)
	_bw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bw_hdr.add_child(_bw_lbl)
	lvb.add_child(bw_hdr)

	var pip_row := HBoxContainer.new()
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_row.add_theme_constant_override("separation", 2)
	_bw_pips.clear()
	for _i in range(Contracts.MAX_BW):
		var pip := ColorRect.new()
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pip.custom_minimum_size = Vector2(0, 14)
		pip.color = Color("#182230")
		pip_row.add_child(pip)
		_bw_pips.append(pip)
	lvb.add_child(pip_row)

	lvb.add_child(HSeparator.new())

	# Live Selected Unit Portrait Card (shows REAL unit sprite + visual HP/Shield bars!)
	var unit_hdr := HBoxContainer.new()
	unit_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unit_hdr.add_theme_constant_override("separation", 10)
	lvb.add_child(unit_hdr)

	_unit_icon_frame = PanelContainer.new()
	_unit_icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_icon_frame.custom_minimum_size = Vector2(74, 74)
	_unit_icon_frame.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.04, 0.06, 0.10, 0.96), Theme2XKO.COL_TEAL, 2, 3, 4, 4, 4))
	_unit_icon = TextureRect.new()
	_unit_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_unit_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_unit_icon_frame.add_child(_unit_icon)
	unit_hdr.add_child(_unit_icon_frame)

	var u_info := VBoxContainer.new()
	u_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	u_info.add_theme_constant_override("separation", 5)
	unit_hdr.add_child(u_info)

	_unit_name_lbl = _make_label(_tr("hud.no_unit"), 16, Theme2XKO.COL_IVORY)
	_unit_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	u_info.add_child(_unit_name_lbl)

	_unit_hp_bar = _make_stat_bar(Color("#34D399"), 10.0)
	u_info.add_child(_unit_hp_bar)

	_unit_sh_bar = _make_stat_bar(Theme2XKO.COL_CYAN, 6.0)
	u_info.add_child(_unit_sh_bar)

	_unit_lbl = _make_label("", 12, Color("#B8C7D9"))
	_unit_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unit_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(_unit_lbl)

	# Action Deck Buttons
	_unit_btns_box = VBoxContainer.new()
	_unit_btns_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_btns_box.add_theme_constant_override("separation", 7)

	_b_switch_stacked = Button.new()
	_b_switch_stacked.visible = false
	_b_switch_stacked.custom_minimum_size = Vector2(0, 36)
	_style_button(_b_switch_stacked, Theme2XKO.COL_CYAN, Color("#8CE4FF"), Theme2XKO.COL_INK)
	_b_switch_stacked.pressed.connect(func() -> void: switch_stacked_unit_requested.emit())
	_unit_btns_box.add_child(_b_switch_stacked)

	var act_row := HBoxContainer.new()
	act_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_row.add_theme_constant_override("separation", 8)

	_b_move = Button.new()
	_b_move.text = _tr("hud.move")
	_b_move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_b_move.custom_minimum_size = Vector2(0, 40)
	_style_button(_b_move, Theme2XKO.COL_TEAL, Color("#4AE6D6"), Theme2XKO.COL_INK)
	_b_move.pressed.connect(func() -> void: move_mode_requested.emit(_selected_unit_id))
	act_row.add_child(_b_move)

	_b_atk = Button.new()
	_b_atk.text = _tr("hud.attack")
	_b_atk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_b_atk.custom_minimum_size = Vector2(0, 40)
	_style_button(_b_atk, Theme2XKO.COL_CRIMSON, Color("#FF5A67"), Color("#F1EFE9"))
	_b_atk.pressed.connect(func() -> void: attack_mode_requested.emit(_selected_unit_id))
	act_row.add_child(_b_atk)
	_unit_btns_box.add_child(act_row)

	_b_skl = Button.new()
	_b_skl.text = _tr("hud.skill")
	_b_skl.custom_minimum_size = Vector2(0, 42)
	_style_button(_b_skl, Theme2XKO.COL_GOLD, Color("#FFD24C"), Theme2XKO.COL_INK)
	_b_skl.pressed.connect(func() -> void:
		var def_id := str(_selected_unit_dict.get("def_id", ""))
		var sk_id := str(_units_db.get(def_id, {}).get("skill_id", ""))
		skill_requested.emit(_selected_unit_id, sk_id)
	)
	_unit_btns_box.add_child(_b_skl)

	_b_skl2 = Button.new()
	_b_skl2.text = _tr("hud.cmd_cloak")
	_b_skl2.visible = false
	_b_skl2.custom_minimum_size = Vector2(0, 40)
	_style_button(_b_skl2, Theme2XKO.COL_CYAN, Color("#7EE0FF"), Theme2XKO.COL_INK)
	_b_skl2.pressed.connect(func() -> void: skill_requested.emit(_selected_unit_id, "cmd_cloak"))
	_unit_btns_box.add_child(_b_skl2)

	var util_row := HBoxContainer.new()
	util_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	util_row.add_theme_constant_override("separation", 8)

	var b_surrender := Button.new()
	b_surrender.text = _tr("common.surrender")
	b_surrender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(b_surrender, Color("#182434"), Theme2XKO.COL_CRIMSON, Color("#E2E8F0"), Color("#2E425B"), 0.0)
	b_surrender.pressed.connect(func() -> void: surrender_requested.emit())
	util_row.add_child(b_surrender)

	var b_menu := Button.new()
	b_menu.text = _tr("common.return_menu")
	b_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(b_menu, Color("#182434"), Color("#25374F"), Color("#E2E8F0"), Color("#2E425B"), 0.0)
	b_menu.pressed.connect(func() -> void: return_menu_requested.emit())
	util_row.add_child(b_menu)

	_unit_btns_box.add_child(util_row)
	lvb.add_child(_unit_btns_box)

	# === RIGHT PANEL: RADIO INTERCEPT FEED ===
	_combat_log = CombatLogUI.new()
	_combat_log.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_combat_log.offset_left = -308
	_combat_log.offset_right = -14
	_combat_log.offset_top = -188
	_combat_log.offset_bottom = 166
	add_child(_combat_log)

	# === BOTTOM: TACTICAL CARD HAND ===
	_card_hand = CardHandUI.new()
	_card_hand.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_card_hand.offset_left = 14
	_card_hand.offset_right = -14
	_card_hand.offset_top = -118
	_card_hand.offset_bottom = -8
	_card_hand.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_hand.card_selected.connect(func(cid: String) -> void: card_selected.emit(cid))
	add_child(_card_hand)

	# === VICTORY / DEFEAT MODAL ===
	_gameover_modal = PanelContainer.new()
	_gameover_modal.visible = false
	_gameover_modal.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_gameover_modal.offset_left = -250
	_gameover_modal.offset_right = 250
	_gameover_modal.offset_top = -155
	_gameover_modal.offset_bottom = 155
	Theme2XKO.style_panel(_gameover_modal, "gold")
	add_child(_gameover_modal)

	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 12)
	_gameover_modal.add_child(gvb)

	_gameover_title = _make_label(_tr("hud.victory"), 28, Theme2XKO.COL_GOLD)
	_gameover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gvb.add_child(_gameover_title)

	_gameover_reason = _make_label("", 15, Color("#E2E8F0"))
	_gameover_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gvb.add_child(_gameover_reason)

	_restart_puz_modal_btn = Button.new()
	_restart_puz_modal_btn.text = _tr("common.restart")
	_restart_puz_modal_btn.visible = false
	_style_button(_restart_puz_modal_btn, Theme2XKO.COL_GOLD, Color("#FFD24C"), Theme2XKO.COL_INK)
	_restart_puz_modal_btn.pressed.connect(func() -> void: restart_puzzle_requested.emit())
	gvb.add_child(_restart_puz_modal_btn)

	var r_btn := Button.new()
	r_btn.text = _tr("hud.open_replay")
	_style_button(r_btn, Theme2XKO.COL_TEAL, Color("#4AE6D6"), Theme2XKO.COL_INK)
	r_btn.pressed.connect(func() -> void: open_replay_requested.emit())
	gvb.add_child(r_btn)

	var m_btn := Button.new()
	m_btn.text = _tr("common.return_menu")
	_style_button(m_btn, Color("#182434"), Color("#25374F"), Color("#F1EFE9"), Color("#2E425B"), 0.0)
	m_btn.pressed.connect(func() -> void: return_menu_requested.emit())
	gvb.add_child(m_btn)

func _effective_skill_bw(unit_dict: Dictionary, base_bw: int) -> int:
	if base_bw <= 1:
		return base_bw
	if bool(_last_snapshot.get("global_silence_active", false)):
		return base_bw
	var pos := Contracts.arr_to_vec(unit_dict.get("pos", [-1, -1]))
	var uid := str(unit_dict.get("id", ""))
	for ou_v in _last_snapshot.get("own_units", []):
		if not (ou_v is Dictionary):
			continue
		if str(ou_v.get("id", "")) == uid:
			continue
		var odef: Dictionary = _units_db.get(str(ou_v.get("def_id", "")), {})
		if str(odef.get("division", "")) != "SUPPORT":
			continue
		var ost: Dictionary = ou_v.get("statuses", {})
		if bool(ost.get("jammed", false)) or bool(ost.get("stunned", false)):
			continue
		if BoardGeo.d1(pos, Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))) == 1:
			return maxi(1, base_bw - 1)
	return base_bw

func _refresh_action_buttons() -> void:
	if _b_move == null or _b_atk == null or _b_skl == null or _b_skl2 == null:
		return
	var phase := int(_last_snapshot.get("phase", Contracts.Phase.ACTION))
	var obs := int(_last_snapshot.get("observer", 0))
	var is_my_turn := (phase == Contracts.Phase.ACTION and int(_last_snapshot.get("active_player", 0)) == obs)
	var bw := int(_last_snapshot.get("bw", 0))

	if _end_turn_btn != null:
		_end_turn_btn.disabled = not is_my_turn

	if _selected_unit_dict.is_empty() or not is_my_turn:
		_b_move.disabled = true
		_b_atk.disabled = true
		_b_skl.disabled = true
		_b_skl2.visible = false
		_b_move.text = _tr("hud.move")
		_b_atk.text = _tr("hud.attack")
		_b_skl.text = _tr("hud.skill")
		return

	var def_id := str(_selected_unit_dict.get("def_id", ""))
	var udef: Dictionary = _units_db.get(def_id, {})
	var st: Dictionary = _selected_unit_dict.get("statuses", {})
	var stunned := bool(st.get("stunned", false))
	var jammed := bool(st.get("jammed", false))
	var crippled := bool(st.get("crippled", false))
	var moved := bool(_selected_unit_dict.get("moved", false))
	var extra_moves := int(_selected_unit_dict.get("extra_moves", 0))
	var acted := bool(_selected_unit_dict.get("acted", false))
	var cd := int(_selected_unit_dict.get("cd", 0))

	var free_move := int(_selected_unit_dict.get("free_move_turns", 0)) > 0
	var move_cost := 0 if free_move else (int(udef.get("move_bw", 1)) + (1 if crippled else 0))
	var can_move := (not stunned) and ((not moved) or extra_moves > 0) and (bw >= move_cost)
	_b_move.disabled = not can_move
	_b_move.text = "%s (0)" % _tr("hud.move") if free_move else "%s (%d)" % [_tr("hud.move"), move_cost]

	var atk_dmg := int(udef.get("basic_atk_dmg", 1))
	var atk_cost := int(udef.get("basic_atk_bw", 1))
	var can_atk := (not stunned) and (not acted) and (atk_dmg > 0) and (bw >= atk_cost)
	_b_atk.disabled = not can_atk
	_b_atk.text = "%s (%d)" % [_tr("hud.attack"), atk_cost]

	var skill_id := str(udef.get("skill_id", ""))
	if skill_id.is_empty():
		_b_skl.disabled = true
		_b_skl.text = _tr("err.no_skill")
	else:
		var base_sk_bw := int(udef.get("skill_bw", 0))
		var eff_bw := _effective_skill_bw(_selected_unit_dict, base_sk_bw)
		var sk_name := _tr(str(udef.get("skill_name_key", "")), _tr("hud.skill"))
		var cmd_scan_used := (def_id == "CMD-01" and bool(_selected_unit_dict.get("cmd_scan_used", false)))
		var can_skl := (not stunned) and (not jammed) and (not acted) and (cd <= 0) and (not cmd_scan_used) and (bw >= eff_bw)
		_b_skl.disabled = not can_skl
		if cd > 0:
			_b_skl.text = "%s [%s %d]" % [sk_name, _tr("common.cd"), cd]
		elif cmd_scan_used:
			_b_skl.text = "%s [%s]" % [sk_name, _tr("common.done")]
		else:
			_b_skl.text = "%s (%d %s)" % [sk_name, eff_bw, _tr("common.bw")]
		_b_skl.tooltip_text = _tr(str(udef.get("skill_desc_key", "")), sk_name)

	if def_id == "CMD-01":
		_b_skl2.visible = true
		var cloak_bw := _effective_skill_bw(_selected_unit_dict, 4)
		var cloak_used := bool(_selected_unit_dict.get("cmd_cloak_used", false))
		var can_cloak := (not stunned) and (not jammed) and (not acted) and (not cloak_used) and (bw >= cloak_bw)
		_b_skl2.disabled = not can_cloak
		if cloak_used:
			_b_skl2.text = "%s [%s]" % [_tr("hud.cmd_cloak"), _tr("common.done")]
		else:
			_b_skl2.text = "%s (%d %s)" % [_tr("hud.cmd_cloak"), cloak_bw, _tr("common.bw")]
	else:
		_b_skl2.visible = false

func update_from_snapshot(snapshot: Dictionary) -> void:
	_last_snapshot = snapshot
	if _round_lbl == null:
		return
	var r := int(snapshot.get("round", 1))
	_round_lbl.text = "%s %d" % [_tr("common.round"), r]
	var phase := int(snapshot.get("phase", Contracts.Phase.ACTION))
	_phase_lbl.text = _phase_name(phase)
	var sp := int(snapshot.get("shrink_phase", 0))
	if sp == 0:
		_shrink_lbl.text = _tr("hud.shrink_safe")
		_shrink_lbl.add_theme_color_override("font_color", Theme2XKO.COL_TEAL)
	elif sp == 1:
		_shrink_lbl.text = _tr("hud.shrink_p1")
		_shrink_lbl.add_theme_color_override("font_color", View2DContracts.COL_NOISE)
	elif sp == 2:
		_shrink_lbl.text = _tr("hud.shrink_p2")
		_shrink_lbl.add_theme_color_override("font_color", Theme2XKO.COL_CRIMSON)
	elif sp == 3:
		_shrink_lbl.text = _tr("hud.shrink_p3")
		_shrink_lbl.add_theme_color_override("font_color", Color("#FF4D4D"))
	else:
		_shrink_lbl.text = _tr("hud.shrink_p4")
		_shrink_lbl.add_theme_color_override("font_color", Color("#FF2A55"))

	var relays: Array = snapshot.get("relays", [])
	var r_txt: Array[String] = []
	for rl in relays:
		r_txt.append(str(int(rl.get("my_streak", 0))))
	_relay_lbl.text = "%s: %s" % [_tr("hud.relay"), "/".join(r_txt)]

	var has_airstrike := bool(snapshot.get("pending_airstrike_alert", false))
	_alert_lbl.text = _tr("hud.airstrike_alert") if has_airstrike else ""
	if _airstrike_banner != null:
		_airstrike_banner.visible = has_airstrike
	_timer_lbl.text = "%.0f s" % maxf(0.0, float(snapshot.get("turn_time_left", 0.0))) if bool(snapshot.get("timer_enabled", false)) else ""

	var bw := int(snapshot.get("bw", 0))
	_bw_lbl.text = "%s: %d / %d" % [_tr("common.bw"), bw, Contracts.MAX_BW]
	for i in range(_bw_pips.size()):
		if i < bw:
			_bw_pips[i].color = Theme2XKO.COL_GOLD if i < 8 else Theme2XKO.COL_TEAL
		else:
			_bw_pips[i].color = Color("#16202E")

	var obs := int(snapshot.get("observer", 0))
	var is_my_turn := (int(snapshot.get("active_player", 0)) == obs)
	if _guide_banner != null:
		_guide_banner.update_for_state(phase, is_my_turn, _selected_unit_name, "")

	if _card_hand != null:
		_card_hand.update_from_snapshot(snapshot)

	var winner := int(snapshot.get("winner", -1))
	if winner >= 0 and _gameover_modal != null:
		_gameover_modal.visible = true
		if winner == 2:
			_gameover_title.text = _tr("hud.draw")
		elif winner == obs:
			_gameover_title.text = _tr("hud.victory")
		else:
			_gameover_title.text = _tr("hud.defeat")
		var reason_key := "win.%s" % str(snapshot.get("win_reason", ""))
		_gameover_reason.text = _tr(reason_key, str(snapshot.get("win_reason", "")))
	elif _gameover_modal != null:
		_gameover_modal.visible = false

	_refresh_action_buttons()

func set_selected_unit(unit_dict: Dictionary) -> void:
	_selected_unit_dict = unit_dict
	if _unit_lbl == null:
		return
	if unit_dict.is_empty():
		_selected_unit_id = ""
		_selected_unit_name = ""
		if _b_switch_stacked != null:
			_b_switch_stacked.visible = false
		_unit_name_lbl.text = _tr("hud.no_unit")
		_unit_lbl.text = ""
		_unit_icon.texture = null
		_unit_hp_bar.value = 0.0
		_unit_sh_bar.value = 0.0
		if _guide_banner != null:
			_guide_banner.update_for_state(Contracts.Phase.ACTION, true, "", "")
		_refresh_action_buttons()
		return
	_selected_unit_id = str(unit_dict.get("id", ""))
	var def_id := str(unit_dict.get("def_id", ""))
	var udef: Dictionary = _units_db.get(def_id, {})
	_selected_unit_name = _tr("unit.%s.name" % def_id, def_id)
	_unit_name_lbl.text = _selected_unit_name

	# Show actual in-game unit portrait / sprite in left dossier!
	var slug := def_id.to_lower().replace("-", "_")
	var obs := int(_last_snapshot.get("observer", 0))
	var team := "p1" if obs == 0 else "p2"
	var pt_path := "res://assets/sprites/portraits/portrait_%s.png" % slug
	var sp_path := "res://assets/sprites/units/unit_%s_%s.png" % [slug, team]
	if ResourceLoader.exists(pt_path):
		_unit_icon.texture = load(pt_path) as Texture2D
	elif ResourceLoader.exists(sp_path):
		_unit_icon.texture = load(sp_path) as Texture2D
	var div_col := Theme2XKO.get_division_color(str(udef.get("division", "")))
	_unit_icon_frame.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.04, 0.06, 0.10, 0.96), div_col, 2, 3, 4, 4, 5))

	var hp := int(unit_dict.get("hp", 0))
	var max_hp := maxi(1, int(unit_dict.get("max_hp", 1)))
	var sh := int(unit_dict.get("shield", 0))
	var cd := int(unit_dict.get("cd", 0))
	_unit_hp_bar.max_value = float(max_hp)
	_unit_hp_bar.value = float(hp)
	_unit_sh_bar.max_value = maxf(4.0, float(sh))
	_unit_sh_bar.value = float(sh)

	var moved := bool(unit_dict.get("moved", false))
	var extra_moves := int(unit_dict.get("extra_moves", 0))
	var acted := bool(unit_dict.get("acted", false))
	var m_txt := _tr("common.done") if (moved and extra_moves <= 0) else _tr("common.ready")
	var a_txt := _tr("common.done") if acted else _tr("common.ready")
	var tags: Array[String] = []
	if int(unit_dict.get("free_move_turns", 0)) > 0:
		tags.append("[FREE MOVE 0 BW]")
	if int(unit_dict.get("chrono_shield_turns", 0)) > 0:
		tags.append("[CHRONO SHIELD]")
	var tag_line := ("\n" + " ".join(tags)) if not tags.is_empty() else ""
	_unit_lbl.text = "%s %d/%d   %s %d   %s %d\n%s: %s   %s: %s%s" % [
		_tr("common.hp"), hp, max_hp,
		_tr("common.shield"), sh,
		_tr("common.cd"), cd,
		_tr("hud.move"), m_txt,
		_tr("hud.attack"), a_txt,
		tag_line
	]
	if _guide_banner != null:
		_guide_banner.update_for_state(Contracts.Phase.ACTION, true, _selected_unit_name, "")
	_refresh_action_buttons()

func push_audio_cue(cue: int, layered_shield: bool = false) -> void:
	if _combat_log != null:
		_combat_log.push_audio_cue(cue, layered_shield)

func push_log_line(text: String) -> void:
	if _combat_log != null:
		_combat_log.push_line(text)

func push_colored_log(text: String, color: Color) -> void:
	if _combat_log != null:
		_combat_log.push_line(text, color)

func clear_combat_log() -> void:
	if _combat_log != null and _combat_log.has_method("clear_log"):
		_combat_log.clear_log()

func _phase_name(phase: int) -> String:
	match phase:
		Contracts.Phase.DRAFT: return _tr("phase.DRAFT")
		Contracts.Phase.DEPLOY: return _tr("phase.DEPLOY")
		Contracts.Phase.SUPPLY: return _tr("phase.SUPPLY")
		Contracts.Phase.ACTION: return _tr("phase.ACTION")
		Contracts.Phase.RESOLUTION: return _tr("phase.RESOLUTION")
		Contracts.Phase.GAME_OVER: return _tr("phase.GAME_OVER")
	return _tr("phase.ACTION")
