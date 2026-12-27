class_name ReplayUI
extends Control

signal back_requested()
signal frame_requested(idx: int)
signal view_mode_changed(view_mode: int)
signal cutin_toggle_requested(enabled: bool)

var _slider: HSlider
var _info_lbl: Label
var _play_btn: Button
var _cutin_btn: Button
var _graze_box: HBoxContainer
var _step_banner_panel: PanelContainer
var _step_banner_lbl: Label
var _step_detail_lbl: Label
var _step_scroll: ScrollContainer
var _step_list_box: VBoxContainer
var _step_buttons: Array[Button] = []
var _font_bold: Font = null

var _playing: bool = false
var _play_accum: float = 0.0
var _total_frames: int = 0
var _current_idx: int = 0
var _cutin_enabled: bool = false
var _frames_cache: Array = []
var _match_winner: int = -1
var _match_win_reason: String = ""
var _unit_id_to_def: Dictionary = {}

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		var txt := str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
		if not txt.is_empty() and txt != key:
			return txt
	return fallback if fallback != "" else key

func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_bold = load("res://assets/fonts/msjhbd.ttc") as Font
	_build_ui()

func _process(delta: float) -> void:
	if not _playing or _total_frames <= 0:
		return
	_play_accum += delta
	if _play_accum >= 0.85:
		_play_accum = 0.0
		if _current_idx + 1 < _total_frames:
			_jump_to(_current_idx + 1)
		else:
			_playing = false
			if _play_btn != null:
				_play_btn.text = _tr("ui.replay.play")

func set_cutin_enabled_visual(enabled: bool) -> void:
	_cutin_enabled = enabled
	if _cutin_btn != null:
		_cutin_btn.text = _tr("ui.replay.cutin_on") if _cutin_enabled else _tr("ui.replay.cutin_off")

func load_replay_meta(total_frames: int, graze_indices: Array, start_index: int = 0, frames: Array = [], winner: int = -1, win_reason: String = "") -> void:
	_playing = false
	if _play_btn != null:
		_play_btn.text = _tr("ui.replay.play")
	_total_frames = maxi(0, total_frames)
	_frames_cache = frames
	_match_winner = winner
	_match_win_reason = win_reason
	_current_idx = clampi(start_index, 0, maxi(0, _total_frames - 1))
	_index_units_from_frames()

	if _slider != null:
		_slider.max_value = maxi(0, _total_frames - 1)
		_slider.set_value_no_signal(_current_idx)

	if _graze_box != null:
		for ch in _graze_box.get_children():
			_graze_box.remove_child(ch)
			ch.queue_free()
		for g_idx in graze_indices:
			var idx := int(g_idx)
			var b := Button.new()
			b.text = "%s #%d" % [_tr("ui.replay.graze"), idx + 1]
			Theme2XKO.style_button(b, "crimson")
			b.pressed.connect(func() -> void: _jump_to(idx))
			_graze_box.add_child(b)

	_rebuild_step_list()
	_update_label()
	_update_step_banner()
	_highlight_active_step()

func _index_units_from_frames() -> void:
	_unit_id_to_def.clear()
	for f_v in _frames_cache:
		if not (f_v is Dictionary):
			continue
		var gsnap: Dictionary = (f_v as Dictionary).get("god_snapshot", {})
		for u_v in gsnap.get("all_units", []):
			if u_v is Dictionary:
				var uid := str((u_v as Dictionary).get("id", ""))
				var did := str((u_v as Dictionary).get("def_id", ""))
				if not uid.is_empty() and not did.is_empty():
					_unit_id_to_def[uid] = did

func _rebuild_step_list() -> void:
	if _step_list_box == null:
		return
	for ch in _step_list_box.get_children():
		_step_list_box.remove_child(ch)
		ch.queue_free()
	_step_buttons.clear()

	for i in range(_frames_cache.size()):
		var f_v: Variant = _frames_cache[i]
		if not (f_v is Dictionary):
			continue
		var summary := _format_frame_short(i, f_v as Dictionary)
		var btn := Button.new()
		btn.text = summary
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.custom_minimum_size = Vector2(0, 30)
		if _font_bold != null:
			btn.add_theme_font_override("font", _font_bold)
		btn.add_theme_font_size_override("font_size", 12)
		var target_i := i
		btn.pressed.connect(func() -> void:
			_playing = false
			if _play_btn != null:
				_play_btn.text = _tr("ui.replay.play")
			_jump_to(target_i)
		)
		_step_list_box.add_child(btn)
		_step_buttons.append(btn)

func _jump_to(idx: int) -> void:
	if _total_frames <= 0:
		return
	_current_idx = clampi(idx, 0, _total_frames - 1)
	if _slider != null:
		_slider.set_value_no_signal(_current_idx)
	_update_label()
	_update_step_banner()
	_highlight_active_step()
	frame_requested.emit(_current_idx)

func _highlight_active_step() -> void:
	for i in range(_step_buttons.size()):
		var b := _step_buttons[i]
		if i == _current_idx:
			b.add_theme_stylebox_override("normal", Theme2XKO.make_box(Color("#1F3A52"), Theme2XKO.COL_GOLD, 2, 2, 8, 4, 6, 0.0))
			b.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
		else:
			var f_dict: Dictionary = _frames_cache[i] if i < _frames_cache.size() and _frames_cache[i] is Dictionary else {}
			var actor := int(f_dict.get("actor", 0))
			var border_col := Theme2XKO.COL_TEAL if actor == 0 else Theme2XKO.COL_CRIMSON
			b.add_theme_stylebox_override("normal", Theme2XKO.make_box(Color("#0D1520"), Color("#1E2C3E"), 1, 2, 8, 4, 4, 0.0))
			b.add_theme_color_override("font_color", border_col.lightened(0.35))
	if _step_scroll != null and _current_idx >= 0 and _current_idx < _step_buttons.size():
		call_deferred("_scroll_to_active_step")

func _scroll_to_active_step() -> void:
	if _step_scroll == null or _current_idx < 0 or _current_idx >= _step_buttons.size():
		return
	var target_y := maxi(0, _current_idx * 34 - 140)
	_step_scroll.scroll_vertical = target_y

func _format_action_desc(frame: Dictionary) -> String:
	var cmd: Dictionary = frame.get("cmd", {}) if frame.get("cmd", {}) is Dictionary else {}
	var ctype := str(cmd.get("type", ""))
	var uid := str(cmd.get("unit_id", ""))
	var def_id := str(_unit_id_to_def.get(uid, ""))
	var uname := _tr("unit.%s.name" % def_id, def_id) if not def_id.is_empty() else ""
	var tpos := Contracts.arr_to_vec(cmd.get("target", [-1, -1]))
	var tlabel := BoardGeo.cell_label(tpos) if tpos.x >= 0 else ""

	match ctype:
		"SUBMIT_DRAFT":
			return _tr("ui.replay.act_draft")
		"SUBMIT_DEPLOY":
			return _tr("ui.replay.act_deploy")
		"MOVE":
			var mtxt := _tr("ui.replay.act_move") % tlabel
			return ("%s %s" % [uname, mtxt]).strip_edges()
		"BASIC_ATTACK":
			var atxt := _tr("ui.replay.act_attack") % tlabel
			return ("%s %s" % [uname, atxt]).strip_edges()
		"USE_SKILL":
			var sk_id := str(cmd.get("skill_id", ""))
			var sk_name := _tr("skill.%s.name" % sk_id, sk_id)
			var stxt := _tr("ui.replay.act_skill") % sk_name
			if not tlabel.is_empty():
				stxt += " -> %s" % tlabel
			return ("%s %s" % [uname, stxt]).strip_edges()
		"PLAY_CARD":
			var cid := str(cmd.get("card_id", ""))
			var cname := _tr("card.%s.name" % cid, cid)
			var ctxt := _tr("ui.replay.act_card") % cname
			if not tlabel.is_empty():
				ctxt += " -> %s" % tlabel
			return ctxt
		"END_TURN":
			return _tr("ui.replay.act_end_turn")
		_:
			return ctype

func _format_event_tags(frame: Dictionary) -> Array[String]:
	var tags: Array[String] = []
	var evs: Array = frame.get("raw_events", []) if frame.get("raw_events", []) is Array else []
	var has_hit := false
	var has_kill := false
	var has_graze := bool(frame.get("has_graze", false))
	var has_gameover := false
	for ev_v in evs:
		if not (ev_v is Dictionary):
			continue
		var et := str((ev_v as Dictionary).get("type", ""))
		if et == "UNIT_KILLED":
			has_kill = true
		elif et == "UNIT_HIT":
			has_hit = true
		elif et == "AIRSTRIKE_ALERT":
			tags.append(_tr("ui.replay.ev_airstrike_alert"))
		elif et == "AIRSTRIKE_DETONATE":
			tags.append(_tr("ui.replay.ev_airstrike_boom"))
		elif et == "MINE_DETONATE":
			tags.append(_tr("ui.replay.ev_mine"))
		elif et == "APS_INTERCEPT":
			tags.append(_tr("ui.replay.ev_aps"))
		elif et == "GAME_OVER":
			has_gameover = true
		if bool((ev_v as Dictionary).get("graze", false)):
			has_graze = true
	if has_kill:
		tags.append(_tr("ui.replay.ev_kill"))
	elif has_hit:
		tags.append(_tr("ui.replay.ev_hit"))
	if has_graze:
		tags.append(_tr("ui.replay.ev_graze"))
	if has_gameover:
		tags.append(_tr("ui.replay.ev_gameover"))
	return tags

func _format_frame_short(idx: int, frame: Dictionary) -> String:
	var r := int(frame.get("round", 1))
	var actor := int(frame.get("actor", 0))
	var who := _tr("ui.replay.p1_short") if actor == 0 else _tr("ui.replay.p2_short")
	var act := _format_action_desc(frame)
	var tags := _format_event_tags(frame)
	var tag_str := (" [" + "/".join(tags) + "]") if not tags.is_empty() else ""
	return "#%d R%d %s %s%s" % [idx + 1, r, who, act, tag_str]

func _update_step_banner() -> void:
	if _step_banner_lbl == null or _step_detail_lbl == null:
		return
	if _current_idx < 0 or _current_idx >= _frames_cache.size():
		_step_banner_lbl.text = _tr("replay.title")
		_step_detail_lbl.text = ""
		return
	var frame: Dictionary = _frames_cache[_current_idx]
	var r := int(frame.get("round", 1))
	var actor := int(frame.get("actor", 0))
	var who := _tr("ui.replay.p1_short") if actor == 0 else _tr("ui.replay.p2_short")
	var act := _format_action_desc(frame)
	var tags := _format_event_tags(frame)

	var gsnap: Dictionary = frame.get("god_snapshot", {}) if frame.get("god_snapshot", {}) is Dictionary else {}
	var winner := int(gsnap.get("winner", -1))
	var phase := int(gsnap.get("phase", 0))
	var is_over := (winner >= 0 or phase == Contracts.Phase.GAME_OVER)
	if not is_over and _current_idx == _total_frames - 1 and _match_winner >= 0:
		winner = _match_winner
		is_over = true

	if is_over:
		var reason_raw := str(gsnap.get("win_reason", _match_win_reason))
		var reason_zh := _tr("win.%s" % reason_raw, reason_raw)
		if winner == 0:
			_step_banner_lbl.text = _tr("ui.replay.result_p1") % reason_zh
		elif winner == 1:
			_step_banner_lbl.text = _tr("ui.replay.result_p2") % reason_zh
		else:
			_step_banner_lbl.text = _tr("ui.replay.result_draw") % reason_zh
		_step_banner_lbl.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
		_step_detail_lbl.text = "#%d/%d | %s | %s: %s" % [_current_idx + 1, _total_frames, _tr("ui.replay.round_short") % r, who, act]
		if _step_banner_panel != null:
			_step_banner_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.11, 0.09, 0.04, 0.96), Theme2XKO.COL_GOLD, 3, 3, 14, 8, 8, 0.0))
	else:
		_step_banner_lbl.text = "#%d/%d  %s  |  %s  |  %s" % [_current_idx + 1, _total_frames, _tr("ui.replay.round_short") % r, who, act]
		var col := Theme2XKO.COL_TEAL if actor == 0 else Theme2XKO.COL_CRIMSON
		_step_banner_lbl.add_theme_color_override("font_color", col.lightened(0.2))
		_step_detail_lbl.text = " | ".join(tags) if not tags.is_empty() else ""
		if _step_banner_panel != null:
			_step_banner_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.055, 0.085, 0.128, 0.95), col, 2, 3, 14, 8, 7, 0.0))

func _build_ui() -> void:
	# === TOP-CENTER CURRENT STEP & FINAL RESULT BANNER ===
	_step_banner_panel = PanelContainer.new()
	_step_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_banner_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_step_banner_panel.offset_left = -430
	_step_banner_panel.offset_right = 430
	_step_banner_panel.offset_top = 10
	_step_banner_panel.offset_bottom = 76
	_step_banner_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.055, 0.085, 0.128, 0.95), Theme2XKO.COL_GOLD, 2, 3, 14, 8, 7, 0.0))
	add_child(_step_banner_panel)

	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.add_theme_constant_override("separation", 2)
	_step_banner_panel.add_child(bvb)

	_step_banner_lbl = Label.new()
	_step_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step_banner_lbl.add_theme_font_size_override("font_size", 18)
	_step_banner_lbl.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	if _font_bold != null:
		_step_banner_lbl.add_theme_font_override("font", _font_bold)
	_step_banner_lbl.text = _tr("replay.title")
	bvb.add_child(_step_banner_lbl)

	_step_detail_lbl = Label.new()
	_step_detail_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step_detail_lbl.add_theme_font_size_override("font_size", 13)
	_step_detail_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	if _font_bold != null:
		_step_detail_lbl.add_theme_font_override("font", _font_bold)
	bvb.add_child(_step_detail_lbl)

	# === RIGHT-SIDE STEP-BY-STEP OPERATION LIST ===
	var side_panel := PanelContainer.new()
	side_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	side_panel.offset_left = -336
	side_panel.offset_right = -12
	side_panel.offset_top = 86
	side_panel.offset_bottom = -146
	side_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.05, 0.078, 0.118, 0.94), Color("#263A52"), 2, 3, 10, 8, 6, 0.0))
	add_child(side_panel)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 6)
	side_panel.add_child(svb)

	var side_hdr := Label.new()
	side_hdr.text = _tr("ui.replay.step_list")
	side_hdr.add_theme_font_size_override("font_size", 15)
	side_hdr.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	if _font_bold != null:
		side_hdr.add_theme_font_override("font", _font_bold)
	svb.add_child(side_hdr)
	svb.add_child(HSeparator.new())

	_step_scroll = ScrollContainer.new()
	_step_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_step_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	svb.add_child(_step_scroll)

	_step_list_box = VBoxContainer.new()
	_step_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_list_box.add_theme_constant_override("separation", 4)
	_step_scroll.add_child(_step_list_box)

	# === BOTTOM TIMELINE & VIEWPORT CONTROLS ===
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 16
	bottom.offset_right = -16
	bottom.offset_top = -136
	bottom.offset_bottom = -10
	Theme2XKO.style_panel(bottom, "gold")
	add_child(bottom)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	bottom.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)

	var back_btn := Button.new()
	back_btn.text = _tr("common.return_menu")
	Theme2XKO.style_button(back_btn, "dark")
	back_btn.pressed.connect(func() -> void:
		_playing = false
		back_requested.emit()
	)
	top.add_child(back_btn)

	_play_btn = Button.new()
	_play_btn.text = _tr("ui.replay.play")
	Theme2XKO.style_button(_play_btn, "gold")
	_play_btn.pressed.connect(func() -> void:
		_playing = not _playing
		_play_btn.text = _tr("ui.replay.pause") if _playing else _tr("ui.replay.play")
	)
	top.add_child(_play_btn)

	var start_btn := Button.new()
	start_btn.text = _tr("ui.replay.jump_start")
	Theme2XKO.style_button(start_btn, "dark")
	start_btn.pressed.connect(func() -> void:
		_playing = false
		if _play_btn != null:
			_play_btn.text = _tr("ui.replay.play")
		_jump_to(0)
	)
	top.add_child(start_btn)

	var prev_btn := Button.new()
	prev_btn.text = "<"
	Theme2XKO.style_button(prev_btn, "dark")
	prev_btn.pressed.connect(func() -> void: _step(-1))
	top.add_child(prev_btn)

	var next_btn := Button.new()
	next_btn.text = ">"
	Theme2XKO.style_button(next_btn, "dark")
	next_btn.pressed.connect(func() -> void: _step(1))
	top.add_child(next_btn)

	var end_btn := Button.new()
	end_btn.text = _tr("ui.replay.jump_end")
	Theme2XKO.style_button(end_btn, "gold")
	end_btn.pressed.connect(func() -> void:
		_playing = false
		if _play_btn != null:
			_play_btn.text = _tr("ui.replay.play")
		_jump_to(maxi(0, _total_frames - 1))
	)
	top.add_child(end_btn)

	_info_lbl = Label.new()
	_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_lbl.text = "0 / 0"
	top.add_child(_info_lbl)

	_cutin_btn = Button.new()
	_cutin_btn.text = _tr("ui.replay.cutin_off")
	Theme2XKO.style_button(_cutin_btn, "dark")
	_cutin_btn.pressed.connect(func() -> void:
		_cutin_enabled = not _cutin_enabled
		set_cutin_enabled_visual(_cutin_enabled)
		cutin_toggle_requested.emit(_cutin_enabled)
	)
	top.add_child(_cutin_btn)

	var v_p1 := Button.new()
	v_p1.text = _tr("common.p1_fog")
	Theme2XKO.style_button(v_p1, "teal")
	v_p1.pressed.connect(func() -> void: view_mode_changed.emit(Contracts.ViewMode.P1_FOG))
	top.add_child(v_p1)

	var v_p2 := Button.new()
	v_p2.text = _tr("common.p2_fog")
	Theme2XKO.style_button(v_p2, "crimson")
	v_p2.pressed.connect(func() -> void: view_mode_changed.emit(Contracts.ViewMode.P2_FOG))
	top.add_child(v_p2)

	var v_god := Button.new()
	v_god.text = _tr("common.god")
	Theme2XKO.style_button(v_god, "gold")
	v_god.pressed.connect(func() -> void: view_mode_changed.emit(Contracts.ViewMode.GOD_VIEW))
	top.add_child(v_god)
	vb.add_child(top)

	_slider = HSlider.new()
	_slider.min_value = 0
	_slider.max_value = 0
	_slider.step = 1
	_slider.value_changed.connect(func(v: float) -> void:
		_current_idx = int(v)
		_update_label()
		_update_step_banner()
		_highlight_active_step()
		frame_requested.emit(_current_idx)
	)
	vb.add_child(_slider)

	_graze_box = HBoxContainer.new()
	_graze_box.add_theme_constant_override("separation", 6)
	vb.add_child(_graze_box)

func _step(delta_i: int) -> void:
	if _total_frames <= 0:
		return
	_playing = false
	if _play_btn != null:
		_play_btn.text = _tr("ui.replay.play")
	_jump_to(_current_idx + delta_i)

func _update_label() -> void:
	if _info_lbl != null:
		_info_lbl.text = "%s: %d / %d" % [_tr("ui.replay.frame"), _current_idx + 1 if _total_frames > 0 else 0, _total_frames]
