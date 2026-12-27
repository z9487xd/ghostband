class_name ThemeFactory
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

const FONT_REGULAR := "res://assets/fonts/msjh.ttc"
const FONT_BOLD := "res://assets/fonts/msjhbd.ttc"
const FONT_MONO := "res://assets/fonts/hud_mono_bold.ttf"

const TEX_PANEL_DOSSIER := "res://assets/ui/panel_dossier.png"
const TEX_PANEL_INSET := "res://assets/ui/panel_inset.png"
const TEX_PANEL_TOOLTIP := "res://assets/ui/panel_tooltip.png"
const TEX_BTN_PRIMARY_N := "res://assets/ui/btn_primary_normal.png"
const TEX_BTN_PRIMARY_H := "res://assets/ui/btn_primary_hover.png"
const TEX_BTN_PRIMARY_P := "res://assets/ui/btn_primary_pressed.png"
const TEX_BTN_DANGER_N := "res://assets/ui/btn_danger_normal.png"
const TEX_BTN_DANGER_H := "res://assets/ui/btn_danger_hover.png"
const TEX_BTN_DANGER_P := "res://assets/ui/btn_danger_pressed.png"

static var _cached_theme: Theme = null

static func build_cold_war_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	var f: Font = null
	if ResourceLoader.exists(FONT_BOLD):
		f = load(FONT_BOLD)
	elif ResourceLoader.exists(FONT_REGULAR):
		f = load(FONT_REGULAR)
	if f != null:
		t.default_font = f
		t.default_font_size = 14

	var p_dossier := _make_panel_stylebox(TEX_PANEL_DOSSIER, COLOR_PANEL, COLOR_BORDER_LIGHT, 1)
	t.set_stylebox("panel", "PanelContainer", p_dossier)
	t.set_stylebox("panel", "Panel", p_dossier)

	var b_norm := _make_button_stylebox(TEX_BTN_PRIMARY_N, COLOR_PANEL_ALT, COLOR_BORDER, 1)
	var b_hov := _make_button_stylebox(TEX_BTN_PRIMARY_H, Color("#2B3630"), COLOR_AMBER, 1)
	var b_prs := _make_button_stylebox(TEX_BTN_PRIMARY_P, Color("#342C1F"), COLOR_AMBER, 2)
	var b_dis := _make_flat_stylebox(Color("#151A18"), Color("#2A332D"), 1, 10, 6)

	t.set_stylebox("normal", "Button", b_norm)
	t.set_stylebox("hover", "Button", b_hov)
	t.set_stylebox("pressed", "Button", b_prs)
	t.set_stylebox("disabled", "Button", b_dis)
	t.set_stylebox("focus", "Button", b_hov)

	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color("#F0ECE0"))
	t.set_color("font_pressed_color", "Button", COLOR_AMBER)
	t.set_color("font_disabled_color", "Button", COLOR_TEXT_DIM)
	t.set_color("font_color", "Label", COLOR_TEXT)
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_DIM)

	var edit_sb := _make_flat_stylebox(Color("#121715"), COLOR_BORDER, 1, 8, 5)
	t.set_stylebox("normal", "LineEdit", edit_sb)
	t.set_stylebox("focus", "LineEdit", _make_flat_stylebox(Color("#121715"), COLOR_AMBER, 1, 8, 5))

	_cached_theme = t
	return t

static func style_panel(ctrl: Control, variant: String = "dossier") -> void:
	if ctrl == null:
		return
	var sb: StyleBox
	match variant:
		"inset":
			sb = _make_panel_stylebox(TEX_PANEL_INSET, COLOR_PANEL_ALT, COLOR_BORDER, 1)
		"tooltip":
			sb = _make_panel_stylebox(TEX_PANEL_TOOLTIP, Color("#141A17"), COLOR_AMBER, 1)
		"header":
			sb = _make_flat_stylebox(Color("#151C19"), COLOR_BORDER_LIGHT, 1, 10, 6)
		_:
			sb = _make_panel_stylebox(TEX_PANEL_DOSSIER, COLOR_PANEL, COLOR_BORDER_LIGHT, 1)
	ctrl.add_theme_stylebox_override("panel", sb)

static func style_button(btn: Button, variant: String = "primary") -> void:
	if btn == null:
		return
	if variant == "danger":
		btn.add_theme_stylebox_override("normal", _make_button_stylebox(TEX_BTN_DANGER_N, Color("#3A1E1B"), COLOR_CRIMSON, 1))
		btn.add_theme_stylebox_override("hover", _make_button_stylebox(TEX_BTN_DANGER_H, Color("#4D2520"), Color("#E05A47"), 1))
		btn.add_theme_stylebox_override("pressed", _make_button_stylebox(TEX_BTN_DANGER_P, Color("#2B1412"), COLOR_CRIMSON, 2))
	elif variant == "amber":
		btn.add_theme_stylebox_override("normal", _make_flat_stylebox(Color("#2D2518"), COLOR_AMBER, 1, 10, 6))
		btn.add_theme_stylebox_override("hover", _make_flat_stylebox(Color("#3D3220"), Color("#E6A945"), 1, 10, 6))
		btn.add_theme_stylebox_override("pressed", _make_flat_stylebox(Color("#241E13"), COLOR_AMBER, 2, 10, 6))
	else:
		btn.add_theme_stylebox_override("normal", _make_button_stylebox(TEX_BTN_PRIMARY_N, COLOR_PANEL_ALT, COLOR_BORDER, 1))
		btn.add_theme_stylebox_override("hover", _make_button_stylebox(TEX_BTN_PRIMARY_H, Color("#2B3630"), COLOR_AMBER, 1))
		btn.add_theme_stylebox_override("pressed", _make_button_stylebox(TEX_BTN_PRIMARY_P, Color("#342C1F"), COLOR_AMBER, 2))

static func get_division_color(division: String) -> Color:
	match division.to_upper():
		"COMMANDER", "CMD":
			return Color("#C89B3C")
		"ASSAULT", "AST":
			return Color("#B85A33")
		"DEFENSE", "DEF":
			return Color("#4E7B9E")
		"SUPPORT", "SUP":
			return Color("#7E8E4E")
		"RECON", "RCN":
			return Color("#4F9B9E")
		"REGULAR", "REG":
			return Color("#7E8275")
		_:
			return COLOR_BORDER_LIGHT

static func _make_panel_stylebox(tex_path: String, fallback_bg: Color, fallback_border: Color, width: int) -> StyleBox:
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			var st := StyleBoxTexture.new()
			st.texture = tex
			st.texture_margin_left = 10
			st.texture_margin_right = 10
			st.texture_margin_top = 10
			st.texture_margin_bottom = 10
			st.content_margin_left = 10
			st.content_margin_right = 10
			st.content_margin_top = 8
			st.content_margin_bottom = 8
			return st
	return _make_flat_stylebox(fallback_bg, fallback_border, width, 10, 8)

static func _make_button_stylebox(tex_path: String, fallback_bg: Color, fallback_border: Color, width: int) -> StyleBox:
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			var st := StyleBoxTexture.new()
			st.texture = tex
			st.texture_margin_left = 8
			st.texture_margin_right = 8
			st.texture_margin_top = 6
			st.texture_margin_bottom = 6
			st.content_margin_left = 12
			st.content_margin_right = 12
			st.content_margin_top = 7
			st.content_margin_bottom = 7
			return st
	return _make_flat_stylebox(fallback_bg, fallback_border, width, 12, 7)

static func _make_flat_stylebox(bg: Color, border: Color, width: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
