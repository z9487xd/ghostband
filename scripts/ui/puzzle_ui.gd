class_name PuzzleUI
extends Control

signal back_requested()
signal start_puzzle_requested(puzzle_id: String)
signal restart_puzzle_requested()

var _list_box: VBoxContainer
var _brief_title: Label
var _brief_desc: Label
var _brief_budget: Label
var _selected_id: String = ""
var _puzzles: Array = []
var _completed: Dictionary = {}

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	theme = Theme2XKO.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_data()
	_build_ui()

func _load_data() -> void:
	_puzzles.clear()
	if FileAccess.file_exists("res://data/puzzles.json"):
		var raw := FileAccess.get_file_as_string("res://data/puzzles.json")
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Array:
			_puzzles = parsed
		elif parsed is Dictionary and parsed.has("puzzles"):
			_puzzles = parsed["puzzles"]
	if FileAccess.file_exists("user://progress.json"):
		var praw := FileAccess.get_file_as_string("user://progress.json")
		var pp: Variant = JSON.parse_string(praw)
		if pp is Dictionary and pp.has("completed_puzzles"):
			_completed = pp["completed_puzzles"]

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
	panel.custom_minimum_size = Vector2(860, 520)
	Theme2XKO.style_panel(panel, "gold")
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = _tr("menu.puzzles")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	top.add_child(title)
	var back_btn := Button.new()
	back_btn.text = _tr("common.back")
	Theme2XKO.style_button(back_btn, "dark")
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	top.add_child(back_btn)
	vb.add_child(top)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	vb.add_child(split)

	_list_box = VBoxContainer.new()
	_list_box.custom_minimum_size = Vector2(310, 0)
	_list_box.add_theme_constant_override("separation", 8)
	split.add_child(_list_box)

	var brief_panel := PanelContainer.new()
	brief_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Theme2XKO.style_panel(brief_panel, "teal")
	split.add_child(brief_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 12)
	brief_panel.add_child(bvb)

	_brief_title = Label.new()
	_brief_title.add_theme_font_size_override("font_size", 20)
	_brief_title.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	bvb.add_child(_brief_title)

	_brief_desc = Label.new()
	_brief_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_brief_desc.add_theme_font_size_override("font_size", 15)
	bvb.add_child(_brief_desc)

	_brief_budget = Label.new()
	_brief_budget.add_theme_color_override("font_color", Theme2XKO.COL_CYAN)
	bvb.add_child(_brief_budget)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	var deploy_btn := Button.new()
	deploy_btn.text = _tr("common.start")
	deploy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_btn.custom_minimum_size = Vector2(0, 48)
	Theme2XKO.style_button(deploy_btn, "gold")
	deploy_btn.pressed.connect(func() -> void:
		if _selected_id != "":
			start_puzzle_requested.emit(_selected_id)
	)
	btn_row.add_child(deploy_btn)

	var restart_btn := Button.new()
	restart_btn.text = _tr("common.restart")
	Theme2XKO.style_button(restart_btn, "dark")
	restart_btn.pressed.connect(func() -> void: restart_puzzle_requested.emit())
	btn_row.add_child(restart_btn)
	bvb.add_child(btn_row)

	for i in range(_puzzles.size()):
		var p: Dictionary = _puzzles[i]
		var pid := str(p.get("id", "PUZ-%02d" % (i + 1)))
		var pname := _tr(str(p.get("title_key", "")), pid)
		var pdesc := _tr(str(p.get("brief_key", p.get("briefing_key", ""))), "")
		var max_t := int(p.get("max_turns", 1))
		var star := "[%s] " % _tr("common.done") if bool(_completed.get(pid, false)) else ""
		var btn := Button.new()
		btn.text = "%s%s" % [star, pname]
		btn.custom_minimum_size = Vector2(0, 46)
		Theme2XKO.style_button(btn, "teal" if i == 0 else "dark")
		btn.pressed.connect(func() -> void: _select_puzzle(pid, pname, pdesc, max_t))
		_list_box.add_child(btn)
		if i == 0:
			_select_puzzle(pid, pname, pdesc, max_t)

func _select_puzzle(pid: String, pname: String, pdesc: String, max_t: int) -> void:
	_selected_id = pid
	_brief_title.text = pname
	_brief_desc.text = pdesc
	_brief_budget.text = "%s: %d %s" % [_tr("ui.puzzle.budget"), max_t, _tr("common.turn")]
