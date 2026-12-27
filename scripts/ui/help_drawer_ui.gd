class_name HelpDrawerUI
extends PanelContainer

func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(390, 460)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.098, 0.133, 0.96)
	sb.border_color = View2DContracts.COL_INK
	sb.set_border_width_all(4)
	sb.border_width_bottom = 6
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	add_theme_stylebox_override("panel", sb)
	_build_ui()

func toggle() -> void:
	visible = not visible

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _build_ui() -> void:
	var font_res: Font = load("res://assets/fonts/msjhbd.ttc") if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc") else null

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = _tr("ui.help.title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", View2DContracts.COL_P1_ACCENT)
	title.add_theme_font_size_override("font_size", 18)
	if font_res != null:
		title.add_theme_font_override("font", font_res)
	top.add_child(title)

	var close_btn := Button.new()
	close_btn.text = _tr("common.close")
	if font_res != null:
		close_btn.add_theme_font_override("font", font_res)
	var cb_sb := StyleBoxFlat.new()
	cb_sb.bg_color = View2DContracts.COL_P2_MAIN
	cb_sb.border_color = View2DContracts.COL_INK
	cb_sb.set_border_width_all(2)
	cb_sb.content_margin_left = 12
	cb_sb.content_margin_right = 12
	cb_sb.content_margin_top = 4
	cb_sb.content_margin_bottom = 4
	close_btn.add_theme_stylebox_override("normal", cb_sb)
	close_btn.add_theme_color_override("font_color", Color("#F1EFE9"))
	close_btn.pressed.connect(func() -> void: visible = false)
	top.add_child(close_btn)
	vb.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", Color("#E2E8F0"))
	if font_res != null:
		body.add_theme_font_override("font", font_res)
	body.text = _tr("ui.help.body")
	scroll.add_child(body)
