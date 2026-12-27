class_name UITheme
extends RefCounted

const COLOR_BG := Color("#121715")
const COLOR_PANEL := Color("#1A211E")
const COLOR_PANEL_ALT := Color("#222B27")
const COLOR_BORDER := Color("#3E4C42")
const COLOR_BORDER_LIGHT := Color("#5A6B5F")
const COLOR_TEXT := Color("#D8D4C7")
const COLOR_TEXT_DIM := Color("#969488")
const COLOR_AMBER := Color("#C88A2E")
const COLOR_CRIMSON := Color("#B84233")
const COLOR_CYAN := Color("#589BA6")
const COLOR_GREEN := Color("#5C8A58")

const FONT_PATH := "res://assets/fonts/msjh.ttc"
const FONT_BOLD_PATH := "res://assets/fonts/msjhbd.ttc"

static var _cached_theme: Theme = null
static var _cached_font: Font = null

static func get_font() -> Font:
	if _cached_font != null:
		return _cached_font
	if ResourceLoader.exists(FONT_PATH):
		_cached_font = load(FONT_PATH)
	return _cached_font

static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	var f := get_font()
	if f != null:
		t.default_font = f
		t.default_font_size = 14

	var panel_sb := make_panel_style(COLOR_PANEL, COLOR_BORDER, 1)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", panel_sb)

	var btn_normal := make_panel_style(COLOR_PANEL_ALT, COLOR_BORDER, 1)
	btn_normal.content_margin_left = 12
	btn_normal.content_margin_right = 12
	btn_normal.content_margin_top = 7
	btn_normal.content_margin_bottom = 7

	var btn_hover := make_panel_style(Color("#2B3630"), COLOR_AMBER, 1)
	btn_hover.content_margin_left = 12
	btn_hover.content_margin_right = 12
	btn_hover.content_margin_top = 7
	btn_hover.content_margin_bottom = 7

	var btn_pressed := make_panel_style(Color("#342C1F"), COLOR_AMBER, 2)
	btn_pressed.content_margin_left = 12
	btn_pressed.content_margin_right = 12
	btn_pressed.content_margin_top = 7
	btn_pressed.content_margin_bottom = 7

	var btn_disabled := make_panel_style(Color("#151A18"), Color("#2A332D"), 1)
	btn_disabled.content_margin_left = 12
	btn_disabled.content_margin_right = 12
	btn_disabled.content_margin_top = 7
	btn_disabled.content_margin_bottom = 7

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", btn_hover)

	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color("#F0ECE0"))
	t.set_color("font_pressed_color", "Button", COLOR_AMBER)
	t.set_color("font_disabled_color", "Button", COLOR_TEXT_DIM)
	t.set_color("font_color", "Label", COLOR_TEXT)
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_DIM)

	var edit_sb := make_panel_style(Color("#121715"), COLOR_BORDER, 1)
	edit_sb.content_margin_left = 8
	edit_sb.content_margin_right = 8
	edit_sb.content_margin_top = 5
	edit_sb.content_margin_bottom = 5
	t.set_stylebox("normal", "LineEdit", edit_sb)
	t.set_stylebox("focus", "LineEdit", make_panel_style(Color("#121715"), COLOR_AMBER, 1))

	_cached_theme = t
	return t

static func make_panel_style(bg: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func make_led(color: Color, size: int = 10) -> ColorRect:
	var led := ColorRect.new()
	led.color = color
	led.custom_minimum_size = Vector2(size, size)
	led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return led

static func tr_key(key: String, fallback: String) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_node("LocaleDB"):
		var db: Node = tree.root.get_node("LocaleDB")
		if db.has_method("t"):
			return str(db.call("t", key, fallback))
	return fallback
