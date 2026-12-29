class_name ScreenTransition2D
extends CanvasLayer

# Kinetic Cold War graphic-novel diagonal shutter wipe + Turn Banner overlay.
# 100% procedural CanvasItem animation (zero AI images, pure ASCII).

var _wipe_root: Control
var _wipe_canvas: _ShutterCanvas
var _wipe_label: Label
var _wipe_active: bool = false
var _wipe_t: float = 0.0
var _wipe_dur: float = 0.42
var _wipe_mid_done: bool = false
var _wipe_mid_cb: Callable = Callable()

var _turn_root: Control
var _turn_canvas: _TurnBannerCanvas
var _turn_title: Label
var _turn_sub: Label
var _turn_active: bool = false
var _turn_t: float = 0.0
var _turn_dur: float = 1.05


func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key


func _ready() -> void:
	layer = 96
	_build_turn_banner()
	_build_shutter_wipe()


func _build_shutter_wipe() -> void:
	_wipe_root = Control.new()
	_wipe_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_root.visible = false
	add_child(_wipe_root)

	_wipe_canvas = _ShutterCanvas.new()
	_wipe_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wipe_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_root.add_child(_wipe_canvas)

	_wipe_label = Label.new()
	_wipe_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_wipe_label.offset_left = -360
	_wipe_label.offset_right = 360
	_wipe_label.offset_top = -32
	_wipe_label.offset_bottom = 32
	_wipe_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wipe_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wipe_label.add_theme_font_size_override("font_size", 28)
	_wipe_label.add_theme_color_override("font_color", Color("#FFF6D6"))
	_wipe_label.add_theme_color_override("font_outline_color", Color("#080B10"))
	_wipe_label.add_theme_constant_override("outline_size", 8)
	var f := Theme2XKO.get_font()
	if f != null:
		_wipe_label.add_theme_font_override("font", f)
	_wipe_root.add_child(_wipe_label)


func _build_turn_banner() -> void:
	_turn_root = Control.new()
	_turn_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_root.visible = false
	add_child(_turn_root)

	_turn_canvas = _TurnBannerCanvas.new()
	_turn_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_root.add_child(_turn_canvas)

	var f := Theme2XKO.get_font()
	_turn_title = Label.new()
	_turn_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_turn_title.offset_left = -460
	_turn_title.offset_right = 460
	_turn_title.offset_top = -54
	_turn_title.offset_bottom = 4
	_turn_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_title.add_theme_font_size_override("font_size", 42)
	_turn_title.add_theme_color_override("font_color", Color("#F1EFE9"))
	_turn_title.add_theme_color_override("font_outline_color", Color("#080B10"))
	_turn_title.add_theme_constant_override("outline_size", 10)
	if f != null:
		_turn_title.add_theme_font_override("font", f)
	_turn_root.add_child(_turn_title)

	_turn_sub = Label.new()
	_turn_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_turn_sub.offset_left = -460
	_turn_sub.offset_right = 460
	_turn_sub.offset_top = 8
	_turn_sub.offset_bottom = 44
	_turn_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_sub.add_theme_font_size_override("font_size", 18)
	_turn_sub.add_theme_color_override("font_color", Color("#F2B705"))
	_turn_sub.add_theme_color_override("font_outline_color", Color("#080B10"))
	_turn_sub.add_theme_constant_override("outline_size", 5)
	if f != null:
		_turn_sub.add_theme_font_override("font", f)
	_turn_root.add_child(_turn_sub)


func play_transition(on_midpoint: Callable) -> void:
	if _wipe_active and _wipe_mid_cb.is_valid() and not _wipe_mid_done:
		_wipe_mid_cb.call()
	_wipe_mid_cb = on_midpoint
	_wipe_mid_done = false
	_wipe_t = 0.0
	_wipe_active = true
	_wipe_label.text = _tr("transition.signal_lock", "GHOSTBAND // SIGNAL LOCK")
	_wipe_root.visible = true
	_update_wipe_visuals(0.0)


func show_turn_banner(active_player: int, round_num: int, observer: int = 0) -> void:
	var is_mine := (active_player == observer)
	var accent := Theme2XKO.COL_TEAL if is_mine else Theme2XKO.COL_CRIMSON
	var secondary := Theme2XKO.COL_GOLD if is_mine else Color("#F59E0B")
	_turn_canvas.accent_color = accent
	_turn_canvas.secondary_color = secondary
	var r_str := "%s %d" % [_tr("common.round", "ROUND"), round_num]
	var head := _tr("turn.p1_banner", "YOUR TURN") if is_mine else _tr("turn.p2_banner", "ENEMY TURN")
	var sub := _tr("turn.sub_p1", "") if is_mine else _tr("turn.sub_p2", "")
	_turn_title.text = "%s   [%s]" % [head, r_str]
	_turn_sub.text = sub
	_turn_sub.add_theme_color_override("font_color", secondary)
	_turn_t = 0.0
	_turn_active = true
	_turn_root.visible = true
	_update_turn_visuals(0.0)


func set_transition_progress_for_capture(progress: float) -> void:
	_wipe_label.text = _tr("transition.signal_lock", "GHOSTBAND // SIGNAL LOCK")
	_wipe_root.visible = true
	_wipe_active = false
	_update_wipe_visuals(clampf(progress, 0.0, 1.0))


func set_turn_banner_progress_for_capture(progress: float, active_player: int, round_num: int) -> void:
	show_turn_banner(active_player, round_num, 0)
	_turn_active = false
	_update_turn_visuals(clampf(progress, 0.0, 1.0))


func _process(delta: float) -> void:
	if _wipe_active:
		_wipe_t += delta
		var p := clampf(_wipe_t / _wipe_dur, 0.0, 1.0)
		if p >= 0.48 and not _wipe_mid_done:
			_wipe_mid_done = true
			if _wipe_mid_cb.is_valid():
				_wipe_mid_cb.call()
		_update_wipe_visuals(p)
		if p >= 1.0:
			_wipe_active = false
			_wipe_root.visible = false

	if _turn_active:
		_turn_t += delta
		var tp := clampf(_turn_t / _turn_dur, 0.0, 1.0)
		_update_turn_visuals(tp)
		if tp >= 1.0:
			_turn_active = false
			_turn_root.visible = false


func _update_wipe_visuals(p: float) -> void:
	_wipe_canvas.progress = p
	_wipe_canvas.queue_redraw()
	var lbl_alpha := 0.0
	if p >= 0.30 and p <= 0.72:
		lbl_alpha = sin(((p - 0.30) / 0.42) * PI)
	_wipe_label.modulate.a = clampf(lbl_alpha * 1.4, 0.0, 1.0)


func _update_turn_visuals(p: float) -> void:
	_turn_canvas.progress = p
	_turn_canvas.queue_redraw()
	var slide := 0.0
	var alpha := 1.0
	if p < 0.16:
		var u := 1.0 - pow(1.0 - p / 0.16, 3.0)
		slide = lerpf(-260.0, 0.0, u)
		alpha = u
	elif p > 0.78:
		var u := (p - 0.78) / 0.22
		slide = lerpf(0.0, 280.0, u * u)
		alpha = 1.0 - u
	_turn_title.offset_left = -460.0 + slide
	_turn_title.offset_right = 460.0 + slide
	_turn_sub.offset_left = -460.0 - slide * 0.5
	_turn_sub.offset_right = 460.0 - slide * 0.5
	_turn_title.modulate.a = clampf(alpha, 0.0, 1.0)
	_turn_sub.modulate.a = clampf(alpha, 0.0, 1.0)


class _ShutterCanvas extends Control:
	var progress: float = 0.0

	func _draw() -> void:
		var sz := size
		if sz.x <= 1.0 or sz.y <= 1.0:
			return
		# 0.0 -> 0.46 slam in from left; 0.46 -> 0.56 hold; 0.56 -> 1.0 peel out to right
		var skew := sz.x * 0.18
		var x_left := -skew
		var x_right := -skew
		if progress < 0.46:
			var u := 1.0 - pow(1.0 - progress / 0.46, 3.0)
			x_left = -skew
			x_right = lerpf(-skew, sz.x + skew * 1.2, u)
		elif progress <= 0.56:
			x_left = -skew
			x_right = sz.x + skew * 1.2
		else:
			var u := pow((progress - 0.56) / 0.44, 2.2)
			x_left = lerpf(-skew, sz.x + skew * 1.2, u)
			x_right = sz.x + skew * 1.2

		# Main dark ink armored blade
		var poly := PackedVector2Array([
			Vector2(x_left + skew, 0.0),
			Vector2(x_right + skew, 0.0),
			Vector2(x_right, sz.y),
			Vector2(x_left, sz.y),
		])
		draw_colored_polygon(poly, Color("#080B10"))

		# Leading and trailing kinetic Persona/2XKO accent ribs
		var lead_w := 26.0
		var lead_poly := PackedVector2Array([
			Vector2(x_right + skew - lead_w, 0.0),
			Vector2(x_right + skew + 8.0, 0.0),
			Vector2(x_right + 8.0, sz.y),
			Vector2(x_right - lead_w, sz.y),
		])
		draw_colored_polygon(lead_poly, Color("#2EC4B6"))

		var gold_poly := PackedVector2Array([
			Vector2(x_right + skew - lead_w - 14.0, 0.0),
			Vector2(x_right + skew - lead_w - 2.0, 0.0),
			Vector2(x_right - lead_w - 2.0, sz.y),
			Vector2(x_right - lead_w - 14.0, sz.y),
		])
		draw_colored_polygon(gold_poly, Color("#F2B705"))

		var trail_poly := PackedVector2Array([
			Vector2(x_left + skew - 8.0, 0.0),
			Vector2(x_left + skew + 18.0, 0.0),
			Vector2(x_left + 18.0, sz.y),
			Vector2(x_left - 8.0, sz.y),
		])
		draw_colored_polygon(trail_poly, Color("#E63946"))


class _TurnBannerCanvas extends Control:
	var progress: float = 0.0
	var accent_color: Color = Color("#2EC4B6")
	var secondary_color: Color = Color("#F2B705")

	func _draw() -> void:
		var sz := size
		if sz.x <= 1.0 or sz.y <= 1.0:
			return
		var alpha := 1.0
		var h_scale := 1.0
		if progress < 0.16:
			var u := 1.0 - pow(1.0 - progress / 0.16, 3.0)
			h_scale = u
			alpha = u
		elif progress > 0.78:
			var u := (progress - 0.78) / 0.22
			h_scale = 1.0 - u
			alpha = 1.0 - u

		var cy := sz.y * 0.5
		var half_h := 66.0 * h_scale
		var slant := 28.0
		# Subtle dark scrim band
		draw_rect(Rect2(0.0, cy - half_h - 14.0, sz.x, (half_h + 14.0) * 2.0), Color(0.02, 0.03, 0.05, 0.42 * alpha))
		# Main slanted armored banner ribbon
		var main_poly := PackedVector2Array([
			Vector2(0.0, cy - half_h),
			Vector2(sz.x, cy - half_h - slant * 0.35),
			Vector2(sz.x, cy + half_h - slant * 0.35),
			Vector2(0.0, cy + half_h),
		])
		draw_colored_polygon(main_poly, Color(0.043, 0.062, 0.095, 0.94 * alpha))
		# Top & bottom glowing trim stripes
		draw_line(Vector2(0.0, cy - half_h), Vector2(sz.x, cy - half_h - slant * 0.35), Color(accent_color.r, accent_color.g, accent_color.b, alpha), 6.0)
		draw_line(Vector2(0.0, cy + half_h), Vector2(sz.x, cy + half_h - slant * 0.35), Color(secondary_color.r, secondary_color.g, secondary_color.b, alpha), 4.0)
		# Bold left & right angled side chevrons
		var l_chev := PackedVector2Array([
			Vector2(0.0, cy - half_h),
			Vector2(140.0, cy - half_h),
			Vector2(106.0, cy + half_h),
			Vector2(0.0, cy + half_h),
		])
		draw_colored_polygon(l_chev, Color(accent_color.r, accent_color.g, accent_color.b, 0.85 * alpha))
		var r_chev := PackedVector2Array([
			Vector2(sz.x - 106.0, cy - half_h - slant * 0.35),
			Vector2(sz.x, cy - half_h - slant * 0.35),
			Vector2(sz.x, cy + half_h - slant * 0.35),
			Vector2(sz.x - 140.0, cy + half_h - slant * 0.35),
		])
		draw_colored_polygon(r_chev, Color(accent_color.r, accent_color.g, accent_color.b, 0.85 * alpha))
