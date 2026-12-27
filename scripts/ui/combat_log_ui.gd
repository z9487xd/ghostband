class_name CombatLogUI
extends PanelContainer

var _log_box: VBoxContainer
var _scroll: ScrollContainer
var _max_entries: int = 40
var _font_res: Font = null

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_res = load("res://assets/fonts/msjhbd.ttc")
	add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.055, 0.085, 0.128, 0.94), Color("#263A52"), 2, 3, 12, 10, 6))
	custom_minimum_size = Vector2(286, 180)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 8)
	var led := ColorRect.new()
	led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	led.custom_minimum_size = Vector2(8, 16)
	led.color = Theme2XKO.COL_CYAN
	hdr.add_child(led)

	var title := Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = _tr("hud.log_title")
	title.add_theme_color_override("font_color", Theme2XKO.COL_CYAN)
	title.add_theme_font_size_override("font_size", 14)
	if _font_res != null:
		title.add_theme_font_override("font", _font_res)
	hdr.add_child(title)
	vb.add_child(hdr)
	vb.add_child(HSeparator.new())

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(_scroll)

	_log_box = VBoxContainer.new()
	_log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_box.add_theme_constant_override("separation", 5)
	_scroll.add_child(_log_box)

func push_line(text: String, color: Color = Color("#F1EFE9")) -> void:
	if _log_box == null:
		return
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.12, 0.18, 0.85)
	sb.border_color = color
	sb.border_width_left = 4
	sb.content_margin_left = 8
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", 12)
	if _font_res != null:
		lbl.add_theme_font_override("font", _font_res)
	chip.add_child(lbl)
	_log_box.add_child(chip)
	while _log_box.get_child_count() > _max_entries:
		var oldest := _log_box.get_child(0)
		_log_box.remove_child(oldest)
		oldest.queue_free()
	call_deferred("_scroll_bottom")

func clear_log() -> void:
	if _log_box == null:
		return
	for ch in _log_box.get_children():
		_log_box.remove_child(ch)
		ch.queue_free()

func push_audio_cue(cue: int, layered_shield: bool = false) -> void:
	var key := "cue.radio_click"
	var col := Color("#9FB1C6")
	match cue:
		Contracts.AudioCue.EMPTY_WHIFF:
			key = "cue.empty_whiff"
		Contracts.AudioCue.WALL_RICOCHET:
			key = "cue.wall_ricochet"
			col = View2DContracts.COL_NOISE
		Contracts.AudioCue.ENEMY_THUD:
			key = "cue.enemy_thud"
			col = Theme2XKO.COL_CRIMSON
		Contracts.AudioCue.SHIELD_SHATTER:
			key = "cue.shield_shatter"
			col = Theme2XKO.COL_CYAN
		Contracts.AudioCue.KILL_STATIC:
			key = "cue.kill_static"
			col = Theme2XKO.COL_CRIMSON
		Contracts.AudioCue.APS_INTERCEPT:
			key = "cue.aps_intercept"
			col = Theme2XKO.COL_CYAN
		Contracts.AudioCue.MINE_DETONATE:
			key = "cue.mine_detonate"
			col = Theme2XKO.COL_CRIMSON
		Contracts.AudioCue.AIRSTRIKE_ALERT:
			key = "cue.airstrike_alert"
			col = Theme2XKO.COL_CRIMSON
		Contracts.AudioCue.GRAZE_HEARTBEAT:
			key = "cue.graze_heartbeat"
			col = Theme2XKO.COL_GOLD
		Contracts.AudioCue.RELAY_PULSE:
			key = "cue.relay_pulse"
			col = Theme2XKO.COL_CYAN
	var msg := _tr(key)
	if layered_shield and cue == Contracts.AudioCue.KILL_STATIC:
		msg += " + " + _tr("cue.shield_tail")
	push_line(msg, col)

func _scroll_bottom() -> void:
	if _scroll != null:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
