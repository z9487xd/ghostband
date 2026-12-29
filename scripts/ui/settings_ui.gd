class_name SettingsUI
extends Control

signal back_requested()
signal settings_changed(settings: Dictionary)

var _master_slider: HSlider
var _sfx_slider: HSlider
var _cutin_enabled_chk: CheckButton
var _fast_cutin_chk: CheckButton
var _hover_card_chk: CheckButton

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	if ResourceLoader.exists("res://assets/ui/bg_battle_warroom.png"):
		var art := TextureRect.new()
		art.texture = load("res://assets/ui/bg_battle_warroom.png") as Texture2D
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(1.0, 1.0, 1.0, 0.35)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(art)
	var bg := ColorRect.new()
	bg.color = Color(0.030, 0.045, 0.070, 0.84)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 380)
	Theme2XKO.style_panel(panel, "gold")
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	var title := Label.new()
	title.text = _tr("settings.title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	hdr.add_child(title)
	var back_btn := Button.new()
	back_btn.text = _tr("settings.save_close")
	Theme2XKO.style_button(back_btn, "gold")
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)
	vb.add_child(hdr)

	var m_lbl := Label.new()
	m_lbl.text = _tr("settings.volume")
	vb.add_child(m_lbl)
	_master_slider = HSlider.new()
	_master_slider.min_value = 0.0
	_master_slider.max_value = 1.0
	_master_slider.step = 0.05
	_master_slider.value = 0.85
	_master_slider.value_changed.connect(func(_v: float) -> void: _emit())
	vb.add_child(_master_slider)

	var s_lbl := Label.new()
	s_lbl.text = _tr("ui.settings.sfx_vol")
	vb.add_child(s_lbl)
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value = 0.90
	_sfx_slider.value_changed.connect(func(_v: float) -> void: _emit())
	vb.add_child(_sfx_slider)

	_cutin_enabled_chk = CheckButton.new()
	_cutin_enabled_chk.text = _tr("settings.cutin_enabled")
	_cutin_enabled_chk.button_pressed = true
	_cutin_enabled_chk.toggled.connect(func(_b: bool) -> void: _emit())
	vb.add_child(_cutin_enabled_chk)

	_fast_cutin_chk = CheckButton.new()
	_fast_cutin_chk.text = _tr("settings.cutin_fast")
	_fast_cutin_chk.toggled.connect(func(_b: bool) -> void: _emit())
	vb.add_child(_fast_cutin_chk)

	_hover_card_chk = CheckButton.new()
	_hover_card_chk.text = _tr("settings.hover_card")
	_hover_card_chk.button_pressed = true
	_hover_card_chk.toggled.connect(func(_b: bool) -> void: _emit())
	vb.add_child(_hover_card_chk)

func sync_cutin_enabled(enabled: bool) -> void:
	if _cutin_enabled_chk != null:
		_cutin_enabled_chk.set_pressed_no_signal(enabled)

func _emit() -> void:
	settings_changed.emit({
		"master_volume": _master_slider.value,
		"sfx_volume": _sfx_slider.value,
		"cutin_enabled": _cutin_enabled_chk.button_pressed if _cutin_enabled_chk != null else true,
		"fast_cutin": _fast_cutin_chk.button_pressed,
		"hover_card_enabled": _hover_card_chk.button_pressed
	})
