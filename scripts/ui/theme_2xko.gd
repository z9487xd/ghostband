class_name Theme2XKO
extends RefCounted

const COL_INK := Color("#080B10")
const COL_BG := Color("#0D131C")
const COL_PANEL := Color("#141E2B")
const COL_PANEL_ALT := Color("#1B2838")
const COL_TEAL := Color("#2EC4B6")
const COL_GOLD := Color("#F2B705")
const COL_CRIMSON := Color("#E63946")
const COL_IVORY := Color("#F1EFE9")
const COL_DIM := Color("#8B9BB0")
const COL_CYAN := Color("#4CC9F0")

const FONT_BOLD := "res://assets/fonts/msjhbd.ttc"
const FONT_REG := "res://assets/fonts/msjh.ttc"

static var _cached_theme: Theme = null
static var _cached_font: Font = null

static func get_font() -> Font:
	if _cached_font != null:
		return _cached_font
	if ResourceLoader.exists(FONT_BOLD):
		_cached_font = load(FONT_BOLD)
	elif ResourceLoader.exists(FONT_REG):
		_cached_font = load(FONT_REG)
	return _cached_font

static func build_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	var f := get_font()
	if f != null:
		t.default_font = f
		t.default_font_size = 15

	t.set_stylebox("panel", "PanelContainer", make_box(COL_PANEL, COL_INK, 3, 2, 14, 10, 6))
	t.set_stylebox("panel", "Panel", make_box(COL_PANEL, COL_INK, 3, 2, 14, 10, 6))

	var b_norm := make_box(COL_PANEL_ALT, COL_INK, 3, 2, 14, 9, 6, -0.06)
	var b_hov := make_box(Color("#25364C"), COL_GOLD, 3, 2, 14, 9, 8, -0.06)
	var b_prs := make_box(Color("#121A26"), COL_TEAL, 3, 2, 14, 9, 8, -0.06)
	var b_dis := make_box(Color("#101620"), Color("#243040"), 2, 2, 14, 9, 4, -0.06)

	t.set_stylebox("normal", "Button", b_norm)
	t.set_stylebox("hover", "Button", b_hov)
	t.set_stylebox("pressed", "Button", b_prs)
	t.set_stylebox("disabled", "Button", b_dis)
	t.set_stylebox("focus", "Button", b_hov)

	t.set_color("font_color", "Button", COL_IVORY)
	t.set_color("font_hover_color", "Button", COL_GOLD)
	t.set_color("font_pressed_color", "Button", COL_TEAL)
	t.set_color("font_disabled_color", "Button", Color("#5B6B7F"))
	t.set_color("font_color", "Label", COL_IVORY)
	t.set_color("font_color", "LineEdit", COL_IVORY)
	t.set_color("font_placeholder_color", "LineEdit", COL_DIM)

	t.set_stylebox("normal", "LineEdit", make_box(COL_BG, Color("#29384D"), 2, 2, 10, 6, 4))
	t.set_stylebox("focus", "LineEdit", make_box(COL_BG, COL_TEAL, 2, 2, 10, 6, 6))

	# 100% solid opaque global tooltip box for every skill, button, and tactical card hover!
	var tip_sb := StyleBoxFlat.new()
	tip_sb.bg_color = Color(0.052, 0.068, 0.098, 1.0)
	tip_sb.border_color = COL_GOLD
	tip_sb.set_border_width_all(3)
	tip_sb.border_width_left = 6
	tip_sb.set_corner_radius_all(3)
	tip_sb.content_margin_left = 12
	tip_sb.content_margin_right = 12
	tip_sb.content_margin_top = 9
	tip_sb.content_margin_bottom = 9
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.88)
	tip_sb.shadow_size = 10
	tip_sb.shadow_offset = Vector2(3, 5)
	t.set_stylebox("panel", "TooltipPanel", tip_sb)
	t.set_color("font_color", "TooltipLabel", COL_IVORY)
	t.set_font_size("font_size", "TooltipLabel", 14)

	_cached_theme = t
	return t

static func make_box(bg: Color, border: Color, bw: int = 3, radius: int = 2, pad_x: int = 12, pad_y: int = 8, left_w: int = -1, skew_x: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	if left_w > 0:
		sb.border_width_left = left_w
	sb.border_width_bottom = bw + 2
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.02, 0.03, 0.05, 0.72)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(3, 4)
	if absf(skew_x) > 0.001:
		sb.skew = Vector2(skew_x, 0.0)
	return sb

static func style_panel(ctrl: Control, variant: String = "panel") -> void:
	if ctrl == null:
		return
	match variant:
		"gold":
			ctrl.add_theme_stylebox_override("panel", make_box(Color(0.075, 0.11, 0.16, 0.96), COL_GOLD, 3, 2, 16, 12, 8))
		"teal":
			ctrl.add_theme_stylebox_override("panel", make_box(Color(0.075, 0.11, 0.16, 0.96), COL_TEAL, 3, 2, 16, 12, 8))
		"crimson":
			ctrl.add_theme_stylebox_override("panel", make_box(Color(0.11, 0.07, 0.09, 0.96), COL_CRIMSON, 3, 2, 16, 12, 8))
		"bg":
			ctrl.add_theme_stylebox_override("panel", make_box(Color(0.055, 0.08, 0.12, 0.95), Color("#253447"), 2, 2, 12, 10, 4))
		_:
			ctrl.add_theme_stylebox_override("panel", make_box(Color(0.075, 0.11, 0.16, 0.95), Color("#263549"), 2, 2, 12, 10, 5))

static func style_button(btn: Button, variant: String = "teal") -> void:
	if btn == null:
		return
	match variant:
		"gold":
			btn.add_theme_stylebox_override("normal", make_box(COL_GOLD, COL_INK, 3, 2, 16, 9, 8, -0.07))
			btn.add_theme_stylebox_override("hover", make_box(Color("#FFD242"), COL_INK, 3, 2, 16, 9, 10, -0.07))
			btn.add_theme_stylebox_override("pressed", make_box(Color("#C99600"), COL_INK, 3, 2, 16, 9, 8, -0.07))
			btn.add_theme_color_override("font_color", COL_INK)
			btn.add_theme_color_override("font_hover_color", COL_INK)
			btn.add_theme_color_override("font_pressed_color", COL_INK)
		"crimson":
			btn.add_theme_stylebox_override("normal", make_box(COL_CRIMSON, COL_INK, 3, 2, 16, 9, 8, -0.07))
			btn.add_theme_stylebox_override("hover", make_box(Color("#FF5260"), Color("#FFF6D6"), 3, 2, 16, 9, 10, -0.07))
			btn.add_theme_stylebox_override("pressed", make_box(Color("#B82530"), COL_INK, 3, 2, 16, 9, 8, -0.07))
			btn.add_theme_color_override("font_color", COL_IVORY)
			btn.add_theme_color_override("font_hover_color", COL_IVORY)
		"teal":
			btn.add_theme_stylebox_override("normal", make_box(COL_TEAL, COL_INK, 3, 2, 16, 9, 8, -0.07))
			btn.add_theme_stylebox_override("hover", make_box(Color("#4AE6D6"), COL_INK, 3, 2, 16, 9, 10, -0.07))
			btn.add_theme_stylebox_override("pressed", make_box(Color("#1F998E"), COL_INK, 3, 2, 16, 9, 8, -0.07))
			btn.add_theme_color_override("font_color", COL_INK)
			btn.add_theme_color_override("font_hover_color", COL_INK)
			btn.add_theme_color_override("font_pressed_color", COL_INK)
		_:
			btn.add_theme_stylebox_override("normal", make_box(COL_PANEL_ALT, Color("#2D4058"), 2, 2, 16, 9, 6, -0.06))
			btn.add_theme_stylebox_override("hover", make_box(Color("#263850"), COL_CYAN, 2, 2, 16, 9, 8, -0.06))
			btn.add_theme_stylebox_override("pressed", make_box(Color("#141E2B"), COL_TEAL, 2, 2, 16, 9, 6, -0.06))
			btn.add_theme_color_override("font_color", COL_IVORY)
			btn.add_theme_color_override("font_hover_color", COL_CYAN)

static func get_division_color(division: String) -> Color:
	match division.to_upper():
		"COMMANDER", "CMD":
			return COL_GOLD
		"ASSAULT", "AST":
			return COL_CRIMSON
		"DEFENSE", "DEF":
			return COL_CYAN
		"SUPPORT", "SUP":
			return Color("#34D399")
		"RECON", "RCN":
			return COL_TEAL
		_:
			return COL_DIM

static func t(key: String, fallback: String) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_node("LocaleDB"):
		var db: Node = tree.root.get_node("LocaleDB")
		if db.has_method("t"):
			return str(db.call("t", key, fallback))
	return fallback
