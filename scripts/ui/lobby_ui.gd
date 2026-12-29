class_name LobbyUI
extends Control

signal back_requested()
signal host_requested(port: int, room_code: String, timer_enabled: bool, use_upnp: bool)
signal join_requested(address: String, room_code: String, callsign: String)
signal start_match_requested()

var _tabs: TabContainer
var _host_port: LineEdit
var _host_room: LineEdit
var _host_timer: CheckButton
var _host_upnp: CheckButton
var _upnp_status: Label
var _ws_hint: LineEdit
var _start_btn: Button

var _join_addr: LineEdit
var _join_room: LineEdit
var _join_callsign: LineEdit
var _status_label: Label

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func set_initial_tab(tab_idx: int) -> void:
	if _tabs != null:
		_tabs.current_tab = clampi(tab_idx, 0, 1)

func set_status(text: String, is_error: bool = false, is_ok: bool = false) -> void:
	if _status_label != null:
		_status_label.text = text
		if is_error:
			_status_label.add_theme_color_override("font_color", Theme2XKO.COL_CRIMSON)
		elif is_ok:
			_status_label.add_theme_color_override("font_color", Theme2XKO.COL_TEAL)
		else:
			_status_label.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)

func set_upnp_status(text: String, ws_url: String = "") -> void:
	if _upnp_status != null:
		_upnp_status.text = text
	if ws_url != "" and _ws_hint != null:
		_ws_hint.text = ws_url

func set_can_start(can_start: bool) -> void:
	if _start_btn != null:
		_start_btn.disabled = not can_start

func _build_ui() -> void:
	if ResourceLoader.exists("res://assets/ui/bg_battle_warroom.png"):
		var art := TextureRect.new()
		art.texture = load("res://assets/ui/bg_battle_warroom.png") as Texture2D
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(art)
	var bg := ColorRect.new()
	bg.color = Color(0.032, 0.048, 0.075, 0.78)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 480)
	Theme2XKO.style_panel(panel, "gold")
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = _tr("lobby.title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	top.add_child(title)
	var back_btn := Button.new()
	back_btn.text = _tr("common.back")
	Theme2XKO.style_button(back_btn, "dark")
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	top.add_child(back_btn)
	vb.add_child(top)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_tabs)

	# Host Tab
	var host_box := VBoxContainer.new()
	host_box.name = _tr("lobby.host_tab")
	host_box.add_theme_constant_override("separation", 10)
	_tabs.add_child(host_box)

	_host_port = _add_labeled_edit(host_box, _tr("lobby.port"), "7777")
	_host_room = _add_labeled_edit(host_box, _tr("lobby.room_code"), _gen_room_code())

	_host_timer = CheckButton.new()
	_host_timer.text = _tr("menu.timer_45")
	host_box.add_child(_host_timer)

	_host_upnp = CheckButton.new()
	_host_upnp.text = _tr("lobby.upnp")
	_host_upnp.button_pressed = true
	host_box.add_child(_host_upnp)

	_upnp_status = Label.new()
	_upnp_status.text = _tr("lobby.waiting_p2")
	_upnp_status.add_theme_color_override("font_color", Theme2XKO.COL_DIM)
	host_box.add_child(_upnp_status)

	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	_ws_hint = LineEdit.new()
	_ws_hint.text = "ws://127.0.0.1:7777"
	_ws_hint.editable = false
	_ws_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_row.add_child(_ws_hint)
	var copy_btn := Button.new()
	copy_btn.text = _tr("ui.lobby.copy")
	Theme2XKO.style_button(copy_btn, "dark")
	copy_btn.pressed.connect(func() -> void: DisplayServer.clipboard_set(_ws_hint.text))
	hint_row.add_child(copy_btn)
	host_box.add_child(hint_row)

	var h_actions := HBoxContainer.new()
	h_actions.add_theme_constant_override("separation", 10)
	var host_btn := Button.new()
	host_btn.text = _tr("lobby.host_start")
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Theme2XKO.style_button(host_btn, "teal")
	host_btn.pressed.connect(func() -> void:
		var p := int(_host_port.text.strip_edges())
		if p <= 0 or p > 65535:
			p = 7777
		_ws_hint.text = "ws://127.0.0.1:%d" % p
		host_requested.emit(p, _host_room.text.strip_edges().to_upper(), _host_timer.button_pressed, _host_upnp.button_pressed)
	)
	h_actions.add_child(host_btn)

	_start_btn = Button.new()
	_start_btn.text = _tr("lobby.start_match")
	_start_btn.disabled = true
	Theme2XKO.style_button(_start_btn, "gold")
	_start_btn.pressed.connect(func() -> void: start_match_requested.emit())
	h_actions.add_child(_start_btn)
	host_box.add_child(h_actions)

	# Join Tab
	var join_box := VBoxContainer.new()
	join_box.name = _tr("lobby.join_tab")
	join_box.add_theme_constant_override("separation", 10)
	_tabs.add_child(join_box)

	_join_addr = _add_labeled_edit(join_box, _tr("lobby.server_addr"), "127.0.0.1:7777")
	_join_room = _add_labeled_edit(join_box, _tr("lobby.room_code"), "GHOST1")
	_join_callsign = _add_labeled_edit(join_box, _tr("lobby.callsign"), "P2")

	var join_btn := Button.new()
	join_btn.text = _tr("lobby.connect")
	join_btn.custom_minimum_size = Vector2(0, 46)
	Theme2XKO.style_button(join_btn, "gold")
	join_btn.pressed.connect(func() -> void:
		join_requested.emit(_join_addr.text.strip_edges(), _join_room.text.strip_edges().to_upper(), _join_callsign.text.strip_edges())
	)
	join_box.add_child(join_btn)

	_status_label = Label.new()
	_status_label.text = _tr("lobby.waiting_p2")
	_status_label.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	vb.add_child(_status_label)

func _add_labeled_edit(parent: Control, label_text: String, default_val: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(180, 0)
	row.add_child(lbl)
	var ed := LineEdit.new()
	ed.text = default_val
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ed)
	parent.add_child(row)
	return ed

func _gen_room_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := ""
	for _i in range(6):
		code += chars[rng.randi_range(0, chars.length() - 1)]
	return code
