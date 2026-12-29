class_name MainMenuUI
extends Control

signal start_ai_requested(difficulty: int, timer_enabled: bool)
signal open_lobby_requested(initial_tab: int)
signal open_puzzles_requested()
signal open_replay_requested()
signal open_settings_requested()
signal settings_changed(settings: Dictionary)

var _timer_check: CheckButton
var _radar_fx: _MenuRadarOverlay
var _led_dot: ColorRect
var _pulse_t: float = 0.0


func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key


func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _process(delta: float) -> void:
	_pulse_t += delta
	if _radar_fx != null:
		_radar_fx.sweep_angle = fmod(_pulse_t * 0.58, TAU)
		_radar_fx.pulse_t = _pulse_t
		_radar_fx.queue_redraw()
	if _led_dot != null:
		_led_dot.modulate.a = 0.45 + 0.55 * absf(sin(_pulse_t * 3.2))


func _attach_hover_slide(btn: Button) -> void:
	btn.mouse_entered.connect(func() -> void:
		var tw := create_tween()
		tw.tween_property(btn, "position:x", 12.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func() -> void:
		var tw := create_tween()
		tw.tween_property(btn, "position:x", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)


func _build_ui() -> void:
	# 1. Hand-crafted 1920x1080 PyCairo Cold War Graphic-Novel Key Art backdrop
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/bg_main_menu.png"):
		bg_tex.texture = load("res://assets/ui/bg_main_menu.png") as Texture2D
	else:
		var fallback_bg := ColorRect.new()
		fallback_bg.color = Color("#080D15")
		fallback_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(fallback_bg)
	add_child(bg_tex)

	# 2. Live animated sweeping radar cone + drifting Cold War signal motes
	_radar_fx = _MenuRadarOverlay.new()
	_radar_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_radar_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_radar_fx)

	# 3. Top sleek gold/teal classification hairline bar
	var top_bar := ColorRect.new()
	top_bar.color = Color(0.18, 0.77, 0.71, 0.85)
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 5
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	# 4. Left Asymmetric Persona/2XKO Command Stack (leaves right 56% open for Key Art!)
	var margin := MarginContainer.new()
	margin.anchor_left = 0.0
	margin.anchor_right = 0.47
	margin.anchor_top = 0.0
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 58)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 62)
	add_child(margin)

	var left_col := VBoxContainer.new()
	left_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_col.add_theme_constant_override("separation", 12)
	margin.add_child(left_col)

	# Live Operations Status Badge
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	_led_dot = ColorRect.new()
	_led_dot.custom_minimum_size = Vector2(10, 10)
	_led_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_led_dot.color = Theme2XKO.COL_TEAL
	status_row.add_child(_led_dot)
	var status_lbl := Label.new()
	status_lbl.text = _tr("menu.ops_status", "SECTOR 7B // ENCRYPTED LINK READY")
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	status_row.add_child(status_lbl)
	left_col.add_child(status_row)

	# Bold Title Lockup
	var accent_strip := ColorRect.new()
	accent_strip.custom_minimum_size = Vector2(148, 6)
	accent_strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent_strip.color = Theme2XKO.COL_GOLD
	left_col.add_child(accent_strip)

	var title := Label.new()
	title.text = _tr("game.title")
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Theme2XKO.COL_IVORY)
	title.add_theme_color_override("font_outline_color", Theme2XKO.COL_INK)
	title.add_theme_constant_override("outline_size", 14)
	left_col.add_child(title)

	var eng_sub := Label.new()
	eng_sub.text = "GHOSTBAND  //  %s" % _tr("menu.tagline", _tr("game.subtitle"))
	eng_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eng_sub.add_theme_font_size_override("font_size", 16)
	eng_sub.add_theme_color_override("font_color", Theme2XKO.COL_TEAL)
	eng_sub.add_theme_color_override("font_outline_color", Theme2XKO.COL_INK)
	eng_sub.add_theme_constant_override("outline_size", 5)
	left_col.add_child(eng_sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	left_col.add_child(spacer)

	# Armored Slanted Command Deck
	var deck := PanelContainer.new()
	deck.custom_minimum_size = Vector2(468, 0)
	deck.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	Theme2XKO.style_panel(deck, "gold")
	left_col.add_child(deck)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 11)
	deck.add_child(vb)

	_timer_check = CheckButton.new()
	_timer_check.text = _tr("menu.timer_45")
	_timer_check.button_pressed = false
	vb.add_child(_timer_check)

	var ai_row := HBoxContainer.new()
	ai_row.add_theme_constant_override("separation", 12)
	var btn_ai_std := Button.new()
	btn_ai_std.text = "%s (%s)" % [_tr("menu.play_ai"), _tr("menu.diff_standard")]
	btn_ai_std.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_std.custom_minimum_size = Vector2(0, 54)
	btn_ai_std.add_theme_font_size_override("font_size", 16)
	Theme2XKO.style_button(btn_ai_std, "teal")
	btn_ai_std.pressed.connect(func() -> void: start_ai_requested.emit(Contracts.AIDifficulty.STANDARD, _timer_check.button_pressed))
	ai_row.add_child(btn_ai_std)

	var btn_ai_hard := Button.new()
	btn_ai_hard.text = "%s (%s)" % [_tr("menu.play_ai"), _tr("menu.diff_hard")]
	btn_ai_hard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_hard.custom_minimum_size = Vector2(0, 54)
	btn_ai_hard.add_theme_font_size_override("font_size", 16)
	Theme2XKO.style_button(btn_ai_hard, "gold")
	btn_ai_hard.pressed.connect(func() -> void: start_ai_requested.emit(Contracts.AIDifficulty.HARD, _timer_check.button_pressed))
	ai_row.add_child(btn_ai_hard)
	vb.add_child(ai_row)

	var btn_puzzles := Button.new()
	btn_puzzles.text = _tr("menu.puzzles")
	btn_puzzles.custom_minimum_size = Vector2(0, 48)
	btn_puzzles.add_theme_font_size_override("font_size", 16)
	Theme2XKO.style_button(btn_puzzles, "crimson")
	btn_puzzles.pressed.connect(func() -> void: open_puzzles_requested.emit())
	_attach_hover_slide(btn_puzzles)
	vb.add_child(btn_puzzles)

	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 12)
	var btn_host := Button.new()
	btn_host.text = _tr("lobby.host_tab")
	btn_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_host.custom_minimum_size = Vector2(0, 44)
	Theme2XKO.style_button(btn_host, "dark")
	btn_host.pressed.connect(func() -> void: open_lobby_requested.emit(0))
	net_row.add_child(btn_host)

	var btn_join := Button.new()
	btn_join.text = _tr("lobby.join_tab")
	btn_join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_join.custom_minimum_size = Vector2(0, 44)
	Theme2XKO.style_button(btn_join, "dark")
	btn_join.pressed.connect(func() -> void: open_lobby_requested.emit(1))
	net_row.add_child(btn_join)
	vb.add_child(net_row)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 12)
	var btn_replay := Button.new()
	btn_replay.text = _tr("menu.replay")
	btn_replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_replay.custom_minimum_size = Vector2(0, 42)
	Theme2XKO.style_button(btn_replay, "dark")
	btn_replay.pressed.connect(func() -> void: open_replay_requested.emit())
	util_row.add_child(btn_replay)

	var btn_settings := Button.new()
	btn_settings.text = _tr("menu.settings")
	btn_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_settings.custom_minimum_size = Vector2(0, 42)
	Theme2XKO.style_button(btn_settings, "dark")
	btn_settings.pressed.connect(func() -> void: open_settings_requested.emit())
	util_row.add_child(btn_settings)
	vb.add_child(util_row)


class _MenuRadarOverlay extends Control:
	var sweep_angle: float = 0.0
	var pulse_t: float = 0.0

	func _draw() -> void:
		var sz := size
		if sz.x <= 1.0 or sz.y <= 1.0:
			return
		var center := Vector2(sz.x * 0.68, sz.y * 0.48)
		var max_r := minf(sz.x, sz.y) * 0.44

		# Translucent sweeping Cold War radar fan behind key art units
		var fan_pts := PackedVector2Array([center])
		var steps := 14
		var fan_span := 0.55
		for i in range(steps + 1):
			var a := sweep_angle - fan_span + (fan_span * float(i) / float(steps))
			fan_pts.append(center + Vector2(cos(a), sin(a)) * max_r)
		draw_colored_polygon(fan_pts, Color(0.18, 0.78, 0.73, 0.09))
		draw_line(center, center + Vector2(cos(sweep_angle), sin(sweep_angle)) * max_r, Color(0.45, 0.97, 0.93, 0.48), 2.5)

		# Expanding sonar ping pulse ring
		var pr := fmod(pulse_t * 0.34, 1.0)
		draw_arc(center, max_r * (0.18 + 0.82 * pr), 0.0, TAU, 48, Color(0.95, 0.72, 0.05, (1.0 - pr) * 0.32), 2.5)

		# Subtle floating signal dust motes on right half
		for k in range(12):
			var fk := float(k)
			var mx := sz.x * (0.46 + 0.50 * fmod(fk * 0.37 + pulse_t * 0.018, 1.0))
			var my := sz.y * (0.12 + 0.72 * fmod(fk * 0.61 + sin(pulse_t * 0.4 + fk) * 0.05 + 1.0, 1.0))
			var ma := 0.22 + 0.28 * absf(sin(pulse_t * 1.6 + fk * 1.3))
			draw_circle(Vector2(mx, my), 2.4 if k % 3 == 0 else 1.6, Color(0.45, 0.95, 0.90, ma))
