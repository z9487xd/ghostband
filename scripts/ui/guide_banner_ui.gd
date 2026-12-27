class_name GuideBannerUI
extends PanelContainer

const SETTINGS_PATH := "user://settings.json"

var _enabled: bool = true
var _accent_bar: ColorRect
var _step_lbl: Label
var _current_text: String = ""

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_settings()
	_apply_style(View2DContracts.COL_P1_ACCENT)
	_build_ui()
	visible = _enabled

func set_guide_enabled(enabled: bool) -> void:
	_enabled = enabled
	visible = _enabled and _current_text != ""
	_save_settings()

func is_guide_enabled() -> bool:
	return _enabled

func set_step_key(key: String, args: Array = []) -> void:
	var txt := _tr(key, key)
	if not args.is_empty():
		txt = txt % args
	set_step_text(txt)

func set_step_text(text: String) -> void:
	_current_text = text
	if _step_lbl != null:
		_step_lbl.text = text
	visible = _enabled and _current_text != ""

func get_current_text() -> String:
	return _current_text

func update_for_state(phase: int, is_my_turn: bool, selected_unit_name: String = "", targeting_name: String = "") -> void:
	match phase:
		Contracts.Phase.DRAFT:
			_apply_style(View2DContracts.COL_P1_ACCENT)
			set_step_key("guide.draft")
		Contracts.Phase.DEPLOY:
			_apply_style(View2DContracts.COL_P1_MAIN)
			set_step_key("guide.deploy")
		Contracts.Phase.GAME_OVER:
			_apply_style(View2DContracts.COL_P1_ACCENT)
			set_step_key("guide.game_over")
		_:
			if not is_my_turn:
				_apply_style(View2DContracts.COL_P2_MAIN)
				set_step_key("guide.enemy_turn")
			elif targeting_name != "":
				_apply_style(View2DContracts.COL_NOISE)
				set_step_key("guide.action_targeting", [targeting_name])
			elif selected_unit_name != "":
				_apply_style(View2DContracts.COL_P1_ACCENT)
				set_step_key("guide.action_selected", [selected_unit_name])
			else:
				_apply_style(View2DContracts.COL_P1_MAIN)
				set_step_key("guide.action_idle")

func _build_ui() -> void:
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	add_child(hb)

	_accent_bar = ColorRect.new()
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accent_bar.custom_minimum_size = Vector2(6, 26)
	_accent_bar.color = View2DContracts.COL_P1_ACCENT
	hb.add_child(_accent_bar)

	_step_lbl = Label.new()
	_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_lbl.add_theme_font_size_override("font_size", 15)
	_step_lbl.add_theme_color_override("font_color", Color("#F1EFE9"))
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_step_lbl.add_theme_font_override("font", load("res://assets/fonts/msjhbd.ttc"))
	hb.add_child(_step_lbl)

func _apply_style(accent: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.098, 0.133, 0.94)
	sb.border_color = View2DContracts.COL_INK
	sb.set_border_width_all(3)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.skew = Vector2(-0.12, 0.0)
	add_theme_stylebox_override("panel", sb)
	if _accent_bar != null:
		_accent_bar.color = accent

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var raw := FileAccess.get_file_as_string(SETTINGS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary and parsed.has("guide_banner_enabled"):
		_enabled = bool(parsed["guide_banner_enabled"])

func _save_settings() -> void:
	var data := {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if parsed is Dictionary:
			data = parsed
	data["guide_banner_enabled"] = _enabled
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()
