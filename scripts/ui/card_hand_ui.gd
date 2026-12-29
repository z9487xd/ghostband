class_name CardHandUI
extends HBoxContainer

signal card_selected(card_id: String)

var _cards_meta: Dictionary = {}
var _selected_card: String = ""
var _deck_label: Label
var _discard_label: Label
var _limit_label: Label
var _card_box: HBoxContainer
var _font_res: Font = null

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_res = load("res://assets/fonts/msjhbd.ttc")
	_load_cards()
	_build_ui()

func _load_cards() -> void:
	if not FileAccess.file_exists("res://data/cards.json"):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards.json"))
	if parsed is Dictionary:
		if parsed.has("cards") and parsed["cards"] is Array:
			for c in parsed["cards"]:
				if c is Dictionary and c.has("id"):
					_cards_meta[str(c["id"])] = c
		else:
			for k in parsed.keys():
				if parsed[k] is Dictionary:
					_cards_meta[str(k)] = parsed[k]
	elif parsed is Array:
		for c in parsed:
			if c is Dictionary and c.has("id"):
				_cards_meta[str(c["id"])] = c

func _make_card_style(bg: Color, border: Color, top_accent: int = 5) -> StyleBoxFlat:
	var sb := Theme2XKO.make_box(bg, border, 2, 3, 10, 8, 5, -0.05)
	sb.border_width_top = top_accent
	return sb

func _build_ui() -> void:
	var meta_panel := PanelContainer.new()
	meta_panel.custom_minimum_size = Vector2(142, 104)
	meta_panel.add_theme_stylebox_override("panel", Theme2XKO.make_box(Color(0.055, 0.085, 0.128, 0.95), Color("#263A52"), 2, 3, 10, 8, 6))
	var mvb := VBoxContainer.new()
	mvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mvb.add_theme_constant_override("separation", 5)
	meta_panel.add_child(mvb)

	_deck_label = Label.new()
	_deck_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_label.text = "%s: 0" % _tr("hud.deck")
	_deck_label.add_theme_color_override("font_color", Color("#F1EFE9"))
	_deck_label.add_theme_font_size_override("font_size", 13)
	if _font_res != null:
		_deck_label.add_theme_font_override("font", _font_res)
	mvb.add_child(_deck_label)

	_discard_label = Label.new()
	_discard_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discard_label.text = "%s: 0" % _tr("hud.discard")
	_discard_label.add_theme_color_override("font_color", Color("#8B9BB0"))
	_discard_label.add_theme_font_size_override("font_size", 13)
	if _font_res != null:
		_discard_label.add_theme_font_override("font", _font_res)
	mvb.add_child(_discard_label)

	_limit_label = Label.new()
	_limit_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_limit_label.text = "%s: 1/1" % _tr("ui.hud.card_slot")
	_limit_label.add_theme_color_override("font_color", Theme2XKO.COL_GOLD)
	_limit_label.add_theme_font_size_override("font_size", 13)
	if _font_res != null:
		_limit_label.add_theme_font_override("font", _font_res)
	mvb.add_child(_limit_label)
	add_child(meta_panel)

	_card_box = HBoxContainer.new()
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_box.add_theme_constant_override("separation", 10)
	add_child(_card_box)

func update_from_snapshot(snapshot: Dictionary) -> void:
	if _deck_label == null:
		return
	var hand: Array = snapshot.get("hand", [])
	var bw := int(snapshot.get("bw", 0))
	var played := bool(snapshot.get("card_played_this_turn", false))
	_deck_label.text = "%s: %d" % [_tr("hud.deck"), int(snapshot.get("deck_count", 0))]
	_discard_label.text = "%s: %d" % [_tr("hud.discard"), int(snapshot.get("discard_count", 0))]
	_limit_label.text = "%s: %s" % [_tr("ui.hud.card_slot"), "0/1" if played else "1/1"]
	_limit_label.add_theme_color_override("font_color", Color("#5B6B7F") if played else Theme2XKO.COL_GOLD)

	for ch in _card_box.get_children():
		ch.queue_free()

	for cid_v in hand:
		var cid := str(cid_v)
		var meta: Dictionary = _cards_meta.get(cid, {})
		var cost := int(meta.get("bw_cost", 0))
		var cname := _tr(str(meta.get("name_key", "card.%s.name" % cid)), cid)
		var cdesc := _tr(str(meta.get("desc_key", "card.%s.desc" % cid)), "")
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(182, 104)
		btn.disabled = played or bw < cost
		btn.tooltip_text = cdesc
		btn.text = "%s\n%d %s" % [cname, cost, _tr("common.bw")]
		if _font_res != null:
			btn.add_theme_font_override("font", _font_res)
		btn.add_theme_font_size_override("font_size", 14)

		var is_sel := (cid == _selected_card)
		var accent := Theme2XKO.COL_TEAL
		if cid in ["CRD-06", "CRD-07", "CRD-09"]:
			accent = Theme2XKO.COL_CRIMSON
		elif cid in ["CRD-03", "CRD-05"]:
			accent = Color("#B573F5")
		elif cid in ["CRD-01", "CRD-04"]:
			accent = Theme2XKO.COL_CYAN
		elif cid == "CRD-08":
			accent = Color("#F59E0B")
		var bg_norm := Color("#2B2210") if is_sel else Color(0.085, 0.125, 0.185, 0.96)
		var border_norm := Theme2XKO.COL_GOLD if is_sel else accent
		btn.add_theme_stylebox_override("normal", _make_card_style(bg_norm, border_norm, 6))
		btn.add_theme_stylebox_override("hover", _make_card_style(Color("#1F3047"), Theme2XKO.COL_GOLD, 7))
		btn.add_theme_stylebox_override("pressed", _make_card_style(Color("#122436"), Theme2XKO.COL_TEAL, 7))
		btn.add_theme_stylebox_override("disabled", _make_card_style(Color("#0D131C"), Color("#1E2A3B"), 3))
		btn.add_theme_color_override("font_color", Color("#F1EFE9"))
		btn.add_theme_color_override("font_hover_color", Theme2XKO.COL_GOLD)
		btn.add_theme_color_override("font_disabled_color", Color("#5B6B7F"))

		var slug := cid.to_lower().replace("-", "_")
		var art_path := "res://assets/ui/card_art_%s.png" % slug
		if ResourceLoader.exists(art_path):
			btn.icon = load(art_path)
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP

		btn.mouse_entered.connect(func() -> void:
			if not btn.disabled:
				var tw := btn.create_tween()
				tw.tween_property(btn, "position:y", -10.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		btn.mouse_exited.connect(func() -> void:
			var tw := btn.create_tween()
			tw.tween_property(btn, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		btn.pressed.connect(func() -> void:
			_selected_card = "" if _selected_card == cid else cid
			card_selected.emit(_selected_card)
		)
		_card_box.add_child(btn)

func clear_selection() -> void:
	_selected_card = ""
