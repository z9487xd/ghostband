class_name CutInOverlay2D
extends CanvasLayer

signal cutin_finished(cutin_key: String)

const SHADER_SPEEDLINES := preload("res://shaders/comic_speedlines.gdshader")
const SHADER_HALFTONE := preload("res://shaders/comic_halftone_bg.gdshader")

const SUPPORTED_CUTIN_KEYS: Array[String] = [
	"cutin_cmd_scan",
	"cutin_cmd_cloak",
	"cutin_ast_01",
	"cutin_ast_02",
	"cutin_ast_03",
	"cutin_ast_04",
	"cutin_def_01",
	"cutin_def_02",
	"cutin_def_03",
	"cutin_def_04",
	"cutin_sup_01",
	"cutin_sup_02",
	"cutin_sup_03",
	"cutin_sup_04",
	"cutin_reg_02",
	"cutin_rcn_01",
	"cutin_rcn_02",
	"cutin_rcn_03",
	"cutin_rcn_04",
	"cutin_crd_01",
	"cutin_crd_02",
	"cutin_crd_03",
	"cutin_crd_04",
	"cutin_crd_05",
	"cutin_crd_emp",
	"cutin_crd_airstrike",
	"cutin_crd_08",
	"cutin_crd_09",
	"cutin_crd_10",
	"cutin_support"
]

# Maps every Cut-In key to its ACTUAL in-game unit sprite slug (zero external AI art!)
const KEY_TO_UNIT_SLUG := {
	"cutin_cmd_scan": "cmd_01",
	"cutin_cmd_cloak": "cmd_01",
	"cutin_ast_01": "ast_01",
	"cutin_ast_02": "ast_02",
	"cutin_ast_03": "ast_03",
	"cutin_ast_04": "ast_04",
	"cutin_def_01": "def_01",
	"cutin_def_02": "def_02",
	"cutin_def_03": "def_03",
	"cutin_def_04": "def_04",
	"cutin_sup_01": "sup_01",
	"cutin_sup_02": "sup_02",
	"cutin_sup_03": "sup_03",
	"cutin_sup_04": "sup_04",
	"cutin_reg_02": "reg_02",
	"cutin_rcn_01": "rcn_01",
	"cutin_rcn_02": "rcn_02",
	"cutin_rcn_03": "rcn_03",
	"cutin_rcn_04": "rcn_04",
	"cutin_support": "sup_02"
}

# Per-skill signature color palette (NO generic yellow blob!)
const KEY_THEME_COLOR := {
	"cutin_cmd_scan": Color("#4CC9F0"),
	"cutin_cmd_cloak": Color("#2EC4B6"),
	"cutin_ast_01": Color("#E63946"),
	"cutin_ast_02": Color("#E63946"),
	"cutin_ast_03": Color("#F8FAFC"),
	"cutin_ast_04": Color("#F43F5E"),
	"cutin_def_01": Color("#4CC9F0"),
	"cutin_def_02": Color("#818CF8"),
	"cutin_def_03": Color("#4CC9F0"),
	"cutin_def_04": Color("#F97316"),
	"cutin_sup_01": Color("#E63946"),
	"cutin_sup_02": Color("#34D399"),
	"cutin_sup_03": Color("#2EC4B6"),
	"cutin_sup_04": Color("#2EC4B6"),
	"cutin_reg_02": Color("#34D399"),
	"cutin_rcn_01": Color("#4CC9F0"),
	"cutin_rcn_02": Color("#38BDF8"),
	"cutin_rcn_03": Color("#EC4899"),
	"cutin_rcn_04": Color("#A855F7"),
	"cutin_crd_01": Color("#F4A261"),
	"cutin_crd_02": Color("#94A3B8"),
	"cutin_crd_03": Color("#E63946"),
	"cutin_crd_04": Color("#34D399"),
	"cutin_crd_05": Color("#38BDF8"),
	"cutin_crd_emp": Color("#4CC9F0"),
	"cutin_crd_airstrike": Color("#E63946"),
	"cutin_crd_08": Color("#2EC4B6"),
	"cutin_crd_09": Color("#4CC9F0"),
	"cutin_crd_10": Color("#F2B705"),
	"cutin_support": Color("#34D399")
}

var _root: Control
var _bg_rect: ColorRect
var _speed_rect: ColorRect
var _stage_holder: Control
var _stage_world: Node2D
var _act1_layer: Node2D
var _act2_layer: Node2D
var _title_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _skip_label: Label
var _impact_rect: ColorRect
var _font_bold: Font = null
var _audio_ctrl: Node = null

var _enabled: bool = true
var _is_playing: bool = false
var _fast_mode: bool = false
var _current_key: String = ""
var _canonical_key: String = ""
var _owner_id: int = 0
var _theme_col: Color = Color("#4CC9F0")
var _elapsed: float = 0.0
var _duration: float = 2.45
var _phase_cut_done: bool = false
var _impact_fired: bool = false
var _shake_amp: float = 0.0

var _s1: Dictionary = {}
var _s2: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	layer = 30
	_rng.randomize()
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_bold = load("res://assets/fonts/msjhbd.ttc") as Font
	_build_shell()
	visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_audio_controller(ctrl: Node) -> void:
	_audio_ctrl = ctrl

func _build_shell() -> void:
	_root = get_node_or_null("Root") as Control
	if _root == null:
		_root = Control.new()
		_root.name = "Root"
		_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_root)

	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_mat := ShaderMaterial.new()
	bg_mat.shader = SHADER_HALFTONE
	bg_mat.set_shader_parameter("bg_color", Color(0.045, 0.062, 0.095, 0.96))
	_bg_rect.material = bg_mat
	_root.add_child(_bg_rect)

	_speed_rect = ColorRect.new()
	_speed_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_mat := ShaderMaterial.new()
	sp_mat.shader = SHADER_SPEEDLINES
	sp_mat.set_shader_parameter("mode", 1.0)
	_speed_rect.material = sp_mat
	_root.add_child(_speed_rect)

	_stage_holder = Control.new()
	_stage_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_holder.clip_contents = true
	_root.add_child(_stage_holder)

	_stage_world = Node2D.new()
	_stage_world.name = "StageWorld"
	_stage_holder.add_child(_stage_world)

	_act1_layer = Node2D.new()
	_act1_layer.name = "Act1UnitActionLayer"
	_stage_world.add_child(_act1_layer)

	_act2_layer = Node2D.new()
	_act2_layer.name = "Act2ProcessLayer"
	_stage_world.add_child(_act2_layer)

	# Bold slanted comic title card (bottom-left)
	_title_panel = PanelContainer.new()
	_title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_panel.anchor_left = 0.0
	_title_panel.anchor_right = 0.0
	_title_panel.anchor_top = 1.0
	_title_panel.anchor_bottom = 1.0
	_title_panel.offset_left = 48
	_title_panel.offset_right = 680
	_title_panel.offset_top = -168
	_title_panel.offset_bottom = -38
	_title_panel.rotation_degrees = -2.2
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.055, 0.082, 0.96)
	sb.border_color = View2DContracts.COL_P1_MAIN
	sb.set_border_width_all(4)
	sb.border_width_left = 14
	sb.set_content_margin_all(12)
	_title_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_title_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_title_panel.add_child(vbox)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 20)
	_subtitle_label.add_theme_color_override("font_color", View2DContracts.COL_P1_MAIN)
	_subtitle_label.add_theme_color_override("font_outline_color", View2DContracts.COL_INK)
	_subtitle_label.add_theme_constant_override("outline_size", 5)
	if _font_bold != null:
		_subtitle_label.add_theme_font_override("font", _font_bold)
	vbox.add_child(_subtitle_label)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 44)
	_title_label.add_theme_color_override("font_color", Color("#F8FAFC"))
	_title_label.add_theme_color_override("font_outline_color", View2DContracts.COL_INK)
	_title_label.add_theme_constant_override("outline_size", 9)
	if _font_bold != null:
		_title_label.add_theme_font_override("font", _font_bold)
	vbox.add_child(_title_label)

	_skip_label = Label.new()
	_skip_label.anchor_left = 1.0
	_skip_label.anchor_right = 1.0
	_skip_label.anchor_top = 1.0
	_skip_label.anchor_bottom = 1.0
	_skip_label.offset_left = -280
	_skip_label.offset_right = -28
	_skip_label.offset_top = -46
	_skip_label.offset_bottom = -16
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_label.add_theme_font_size_override("font_size", 15)
	_skip_label.add_theme_color_override("font_color", Color("#E2E8F0"))
	if _font_bold != null:
		_skip_label.add_theme_font_override("font", _font_bold)
	_skip_label.text = "[SPACE / CLICK]"
	_root.add_child(_skip_label)

	_impact_rect = ColorRect.new()
	_impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_impact_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_impact_rect)

func get_supported_cutin_keys() -> Array[String]:
	return SUPPORTED_CUTIN_KEYS.duplicate()

func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not _enabled and _is_playing:
		cancel_silent()

func is_enabled() -> bool:
	return _enabled

func set_fast_mode(enabled: bool) -> void:
	_fast_mode = enabled

func is_playing() -> bool:
	return _is_playing

func cancel_silent() -> void:
	_is_playing = false
	_current_key = ""
	_canonical_key = ""
	visible = false
	if _root != null:
		_root.modulate.a = 1.0
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_stage()

func _clear_stage() -> void:
	for layer_node in [_act1_layer, _act2_layer]:
		if layer_node != null:
			for ch in layer_node.get_children():
				layer_node.remove_child(ch)
				ch.queue_free()
	_s1.clear()
	_s2.clear()

func play_cutin(cutin_key: String, owner_id: int, title_zh: String, subtitle_zh: String) -> void:
	if not _enabled:
		return
	_clear_stage()
	_current_key = cutin_key
	_canonical_key = "cutin_sup_02" if cutin_key == "cutin_support" else cutin_key
	_owner_id = owner_id
	_theme_col = KEY_THEME_COLOR.get(_canonical_key, View2DContracts.COL_DF)
	_is_playing = true
	_elapsed = 0.0
	_duration = 1.15 if _fast_mode else 2.45
	_phase_cut_done = false
	_impact_fired = false
	_shake_amp = 0.0
	visible = true
	_root.modulate.a = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_STOP

	var main_col: Color = View2DContracts.COL_P1_MAIN if owner_id == 0 else View2DContracts.COL_P2_MAIN
	var bg_mat := _bg_rect.material as ShaderMaterial
	if bg_mat != null:
		bg_mat.set_shader_parameter("dot_color", Color(_theme_col.r, _theme_col.g, _theme_col.b, 0.45))

	var sb := _title_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = _theme_col
	_title_label.text = title_zh
	_title_label.add_theme_color_override("font_color", _theme_col)
	_subtitle_label.text = subtitle_zh
	_subtitle_label.add_theme_color_override("font_color", main_col)
	_impact_rect.color = Color(_theme_col.r, _theme_col.g, _theme_col.b, 0.0)

	_build_act1_real_unit_stage(_canonical_key, owner_id, main_col, _theme_col)
	_build_act2_process_scene(_canonical_key, owner_id, main_col, _theme_col)
	_act1_layer.visible = true
	_act2_layer.visible = false

# ============================================================================
# SHARED GRAPHIC-NOVEL PRIMITIVES (ZERO YELLOW BLOB SHADER!)
# ============================================================================

func _load_unit_tex(slug: String, owner_id: int) -> Texture2D:
	if slug.is_empty():
		return null
	var team := "p1" if owner_id == 0 else "p2"
	var p := "res://assets/sprites/units/unit_%s_%s.png" % [slug, team]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null

func _make_inked_poly(parent: Node2D, pts: PackedVector2Array, fill_col: Color, ink_w: float = 5.0, ink_col: Color = View2DContracts.COL_INK) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = fill_col
	parent.add_child(p)
	if ink_w > 0.0:
		var line := Line2D.new()
		line.points = pts
		line.closed = true
		line.width = ink_w
		line.default_color = ink_col
		line.joint_mode = Line2D.LINE_JOINT_SHARP
		p.add_child(line)
	return p

func _make_ring(parent: Node2D, radius: float, segs: int, col: Color, width: float = 5.0) -> Line2D:
	var l := Line2D.new()
	l.width = width
	l.closed = true
	l.default_color = col
	var pts := PackedVector2Array()
	for i in range(segs):
		var a := TAU * float(i) / float(segs)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	l.points = pts
	parent.add_child(l)
	return l

func _circle_pts(rad: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs):
		var a := TAU * float(i) / float(segs)
		pts.append(Vector2(cos(a), sin(a)) * rad)
	return pts

func _make_kinetic_blast(parent: Node2D, pos: Vector2, outer_col: Color, core_col: Color, count_sparks: int = 12) -> Dictionary:
	# Multi-ring shockwave + crisp radial debris streaks + dark smoke puffs (NEVER a flat yellow blob!)
	var holder := Node2D.new()
	holder.position = pos
	holder.visible = false
	parent.add_child(holder)

	var core := _make_inked_poly(holder, _circle_pts(44.0, 14), core_col, 4.0)
	var ring_a := _make_ring(holder, 65.0, 28, outer_col, 10.0)
	var ring_b := _make_ring(holder, 45.0, 24, core_col, 5.0)
	var streaks: Array = []
	for i in range(count_sparks):
		var a := TAU * float(i) / float(count_sparks) + _rng.randf_range(-0.14, 0.14)
		var st := _make_inked_poly(holder, PackedVector2Array([
			Vector2(0, -5), Vector2(46, 0), Vector2(0, 5), Vector2(-10, 0)
		]), outer_col if i % 2 == 0 else core_col, 3.0)
		st.rotation = a
		streaks.append({"node": st, "dir": Vector2(cos(a), sin(a)), "dist": _rng.randf_range(160.0, 310.0)})
	var smokes: Array = []
	for i in range(6):
		var a := TAU * float(i) / 6.0 + 0.3
		var sm := _make_inked_poly(holder, _circle_pts(36.0 + float(i % 2) * 14.0, 10), Color(0.16, 0.19, 0.25, 0.88), 4.5)
		smokes.append({"node": sm, "dir": Vector2(cos(a), sin(a)), "dist": _rng.randf_range(90.0, 195.0)})
	return {"holder": holder, "core": core, "ring_a": ring_a, "ring_b": ring_b, "streaks": streaks, "smokes": smokes}

func _animate_kinetic_blast(b: Dictionary, bt: float) -> void:
	var holder: Node2D = b.get("holder", null)
	if holder == null:
		return
	holder.visible = true
	var e := 1.0 - pow(1.0 - clampf(bt, 0.0, 1.0), 3.0)
	var core: Polygon2D = b["core"]
	core.scale = Vector2.ONE * lerpf(1.6, 0.15, clampf(bt * 1.8, 0.0, 1.0))
	core.modulate.a = clampf(1.0 - bt * 1.9, 0.0, 1.0)
	var ra: Line2D = b["ring_a"]
	ra.scale = Vector2.ONE * lerpf(0.35, 3.8, e)
	ra.modulate.a = 1.0 - bt
	var rb: Line2D = b["ring_b"]
	rb.scale = Vector2.ONE * lerpf(0.25, 2.7, e)
	rb.modulate.a = clampf(1.0 - bt * 1.25, 0.0, 1.0)
	for sd in b["streaks"]:
		var sn: Polygon2D = sd["node"]
		sn.position = (sd["dir"] as Vector2) * (float(sd["dist"]) * e)
		sn.scale.x = lerpf(1.4, 0.4, bt)
		sn.modulate.a = 1.0 - bt
	for smd in b["smokes"]:
		var smn: Polygon2D = smd["node"]
		smn.position = (smd["dir"] as Vector2) * (float(smd["dist"]) * e) + Vector2(0, -bt * 55.0)
		smn.scale = Vector2.ONE * lerpf(0.45, 1.45, e)
		smn.modulate.a = clampf(0.92 - bt * 0.85, 0.0, 1.0)

# ============================================================================
# ACT 1: REAL IN-GAME UNIT SPRITE DYNAMIC STARTUP CHOREOGRAPHY!
# ============================================================================

func _build_act1_real_unit_stage(key: String, owner_id: int, main_col: Color, theme_col: Color) -> void:
	# Slanted graphic-novel floor runway strip + rim borders
	_make_inked_poly(_act1_layer, PackedVector2Array([
		Vector2(-1100, -180), Vector2(1100, -290), Vector2(1100, 185), Vector2(-1100, 295)
	]), Color(theme_col.r * 0.16, theme_col.g * 0.16, theme_col.b * 0.16, 0.90), 6.0)
	var top_rim := Line2D.new()
	top_rim.width = 7.0
	top_rim.default_color = Color("#F8FAFC")
	top_rim.points = PackedVector2Array([Vector2(-1100, -180), Vector2(1100, -290)])
	_act1_layer.add_child(top_rim)
	var bot_rim := Line2D.new()
	bot_rim.width = 9.0
	bot_rim.default_color = theme_col
	bot_rim.points = PackedVector2Array([Vector2(-1100, 295), Vector2(1100, 185)])
	_act1_layer.add_child(bot_rim)

	# Ground perspective lines for depth
	for i in range(-5, 6):
		var gl := Line2D.new()
		gl.width = 2.0
		gl.default_color = Color(theme_col.r, theme_col.g, theme_col.b, 0.25)
		gl.points = PackedVector2Array([Vector2(float(i) * 140.0, 220), Vector2(float(i) * 230.0 - 90.0, 420)])
		_act1_layer.add_child(gl)

	var slug := str(KEY_TO_UNIT_SLUG.get(key, ""))
	var tex := _load_unit_tex(slug, owner_id)

	var unit_rig := Node2D.new()
	unit_rig.position = Vector2(-420, 30)
	_act1_layer.add_child(unit_rig)

	# Crisp floor contact shadow under unit
	var shadow := Polygon2D.new()
	shadow.position = Vector2(0, 128)
	shadow.color = Color(0.02, 0.03, 0.05, 0.65)
	var sh_pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		sh_pts.append(Vector2(cos(a) * 125.0, sin(a) * 28.0))
	shadow.polygon = sh_pts
	unit_rig.add_child(shadow)

	# Speed-afterimage ghost + REAL in-game unit sprite!
	var ghost_sp: Sprite2D = null
	var unit_sp: Sprite2D = null
	if tex != null:
		ghost_sp = Sprite2D.new()
		ghost_sp.texture = tex
		ghost_sp.scale = Vector2(1.42, 1.42)
		ghost_sp.position = Vector2(-85, 0)
		ghost_sp.modulate = Color(theme_col.r, theme_col.g, theme_col.b, 0.45)
		unit_rig.add_child(ghost_sp)

		unit_sp = Sprite2D.new()
		unit_sp.texture = tex
		unit_sp.scale = Vector2(1.42, 1.42)
		unit_rig.add_child(unit_sp)

	# Kinetic ground dust / charge ring under unit feet
	var dust_ring := _make_ring(unit_rig, 72.0, 24, theme_col, 6.0)
	dust_ring.position = Vector2(0, 118)
	dust_ring.scale = Vector2(1.4, 0.35)

	# Bespoke Act 1 kinetic prop attached to unit's startup action!
	var prop := Node2D.new()
	unit_rig.add_child(prop)

	match key:
		"cutin_ast_02": # Sniper: aiming laser sight extends diagonally from real sniper barrel + scope glint!
			var laser := Line2D.new()
			laser.name = "Laser"
			laser.width = 5.0
			laser.default_color = View2DContracts.COL_P2_MAIN
			laser.points = PackedVector2Array([Vector2(120, -76), Vector2(120, -76)])
			prop.add_child(laser)
			var glint := _make_inked_poly(prop, PackedVector2Array([Vector2(0, -34), Vector2(9, -8), Vector2(72, 0), Vector2(9, 8), Vector2(0, 34), Vector2(-9, 8), Vector2(-72, 0), Vector2(-9, -8)]), View2DContracts.COL_P2_MAIN, 0.0)
			glint.name = "Glint"
			glint.position = Vector2(18, -32)
		"cutin_ast_01": # Mortar: red HE shell drops straight into mortar tube!
			var sh := _make_inked_poly(prop, PackedVector2Array([Vector2(0, -32), Vector2(14, -4), Vector2(10, 26), Vector2(-10, 26), Vector2(-14, -4)]), View2DContracts.COL_P2_MAIN, 4.5)
			sh.name = "LoadShell"
			sh.position = Vector2(22, -260)
		"cutin_ast_03": # Breacher: flashbang pulled & hurled toward right/camera!
			var gr := _make_inked_poly(prop, PackedVector2Array([Vector2(-16, -28), Vector2(16, -28), Vector2(18, 28), Vector2(-18, 28)]), Color("#334155"), 4.5)
			gr.name = "ThrowGren"
			gr.position = Vector2(55, -20)
			var pin := _make_ring(prop, 14.0, 12, Color("#F8FAFC"), 4.0)
			pin.name = "Pin"
			pin.position = Vector2(45, -45)
		"cutin_cmd_scan": # Commander: pulsing cyan uplink waves beaming straight up to orbit!
			for r_i in range(3):
				var wave := _make_ring(prop, 36.0 + float(r_i) * 32.0, 24, View2DContracts.COL_DF, 4.5)
				wave.name = "Uplink_%d" % r_i
				wave.position = Vector2(0, -145)
			var up_beam := Polygon2D.new()
			up_beam.name = "UpBeam"
			up_beam.color = Color(0.30, 0.79, 0.94, 0.35)
			up_beam.polygon = PackedVector2Array([Vector2(-18, -140), Vector2(18, -140), Vector2(95, -520), Vector2(-95, -520)])
			prop.add_child(up_beam)
		"cutin_cmd_cloak": # Commander Cloak: second right ghost echo splitting horizontally!
			if tex != null:
				var g2 := Sprite2D.new()
				g2.name = "GhostRight"
				g2.texture = tex
				g2.scale = Vector2(1.42, 1.42)
				g2.modulate = Color(0.45, 0.48, 0.98, 0.55)
				prop.add_child(g2)
		"cutin_def_01": # Reflect Shield: charging cyan hex barrier snapping open in front!
			var hx := _make_ring(prop, 130.0, 6, View2DContracts.COL_DF, 8.0)
			hx.name = "ChargeHex"
			hx.position = Vector2(95, -10)
		"cutin_def_02": # EW Van: roof dish jamming pulse rings expanding!
			for r_i in range(3):
				var jw := _make_ring(prop, 48.0 + float(r_i) * 44.0, 20, Color("#818CF8"), 5.5)
				jw.name = "JamRing_%d" % r_i
				jw.position = Vector2(0, -75)
		"cutin_def_03": # APS Turret: red incoming warning chevron + cyan lock bracket!
			var lk := _make_ring(prop, 110.0, 4, View2DContracts.COL_DF, 6.0)
			lk.name = "ApsLock"
			lk.position = Vector2(210, -110)
		"cutin_sup_01": # Sapper: Claymore mine slams to floor in front of unit!
			var mn := _make_inked_poly(prop, PackedVector2Array([Vector2(-32, -18), Vector2(0, -26), Vector2(32, -18), Vector2(36, 22), Vector2(-36, 22)]), Color("#556B4F"), 4.5)
			mn.name = "PlantMine"
			mn.position = Vector2(130, -80)
		"cutin_sup_02": # Repair Drone: downward emerald scanning cone!
			var sc := Polygon2D.new()
			sc.name = "ScanCone"
			sc.color = Color(0.20, 0.85, 0.58, 0.36)
			sc.polygon = PackedVector2Array([Vector2(-24, 24), Vector2(24, 24), Vector2(135, 220), Vector2(-135, 220)])
			prop.add_child(sc)
		"cutin_sup_03": # Rappel: grappling hook & steel cable shoots up-right!
			var rope := Line2D.new()
			rope.name = "HookRope"
			rope.width = 6.0
			rope.default_color = Color("#E2E8F0")
			rope.points = PackedVector2Array([Vector2(30, -40), Vector2(30, -40)])
			prop.add_child(rope)
		"cutin_reg_02": # Medic: emerald bio-stim pulse rings + rising crosses!
			var mr := _make_ring(prop, 90.0, 24, Color("#34D399"), 6.0)
			mr.name = "MedRing"
		"cutin_rcn_01", "cutin_rcn_02", "cutin_rcn_03": # Recon trio: directional scan fan pulsing!
			var fan := Polygon2D.new()
			fan.name = "ReconFan"
			fan.color = Color(theme_col.r, theme_col.g, theme_col.b, 0.36)
			fan.polygon = PackedVector2Array([Vector2(20, -40), Vector2(460, -160), Vector2(460, 80)])
			prop.add_child(fan)
		"cutin_crd_emp": # Tactical Card EMP: descending electromagnetic capacitor warhead!
			var cap := Node2D.new()
			cap.name = "EmpCapsule"
			cap.position = Vector2(0, -280)
			_make_inked_poly(cap, PackedVector2Array([Vector2(-46, -85), Vector2(46, -85), Vector2(62, 15), Vector2(0, 95), Vector2(-62, 15)]), Color("#1E293B"), 6.5)
			_make_ring(cap, 85.0, 6, View2DContracts.COL_DF, 6.0)
			prop.add_child(cap)
		"cutin_crd_airstrike": # Tactical Card Airstrike: crimson beacon flare hits ground + red smoke!
			var flare := _make_inked_poly(prop, PackedVector2Array([Vector2(-14, -28), Vector2(14, -28), Vector2(16, 28), Vector2(-16, 28)]), View2DContracts.COL_P2_MAIN, 4.5)
			flare.name = "Flare"
			flare.position = Vector2(0, -260)
			var plume := Polygon2D.new()
			plume.name = "RedSmoke"
			plume.color = Color(0.90, 0.22, 0.27, 0.45)
			plume.polygon = PackedVector2Array([Vector2(-18, 80), Vector2(18, 80), Vector2(110, -340), Vector2(-90, -340)])
			plume.visible = false
			prop.add_child(plume)
		"cutin_ast_04": # Shadow Blade: twin crimson/cyan afterimage ghosts splitting out!
			if tex != null:
				var g_far := Sprite2D.new()
				g_far.name = "BladeGhost"
				g_far.texture = tex
				g_far.scale = Vector2(1.42, 1.42)
				g_far.modulate = Color(0.95, 0.25, 0.37, 0.55)
				prop.add_child(g_far)
			var b_arc := Line2D.new()
			b_arc.name = "BladeArc"
			b_arc.width = 10.0
			b_arc.default_color = Color("#F8FAFC")
			b_arc.points = PackedVector2Array([Vector2(-120, 60), Vector2(180, -140)])
			prop.add_child(b_arc)
		"cutin_def_04": # Armored Shock-Ram: hydraulic pistons pulsing + ground shock rings!
			for r_i in range(2):
				var sr := _make_ring(prop, 90.0 + float(r_i) * 55.0, 20, Color("#F97316"), 7.0)
				sr.name = "RamRing_%d" % r_i
				sr.position = Vector2(40, 88)
				sr.scale = Vector2(1.4, 0.35)
		"cutin_sup_04": # Tactical Airdrop: green extraction flare beam rising straight up!
			var beam_up := Polygon2D.new()
			beam_up.name = "DropBeam"
			beam_up.color = Color(0.18, 0.77, 0.71, 0.40)
			beam_up.polygon = PackedVector2Array([Vector2(-24, 90), Vector2(24, 90), Vector2(110, -480), Vector2(-110, -480)])
			prop.add_child(beam_up)
		"cutin_rcn_04": # High-Alt Aerostat: wide scanning cone + purple ECM jam arc!
			var a_cone := Polygon2D.new()
			a_cone.name = "AeroCone"
			a_cone.color = Color(0.66, 0.33, 0.97, 0.34)
			a_cone.polygon = PackedVector2Array([Vector2(0, -10), Vector2(-220, 260), Vector2(220, 260)])
			prop.add_child(a_cone)
		"cutin_crd_01": # Acoustic Decoy Card: decoy speaker beacon dropping + sonar waves!
			var dec := Node2D.new()
			dec.name = "CardProp"
			dec.position = Vector2(0, -240)
			_make_inked_poly(dec, PackedVector2Array([Vector2(-44, -68), Vector2(44, -68), Vector2(54, 68), Vector2(-54, 68)]), Color("#F4A261"), 6.0)
			_make_ring(dec, 90.0, 24, View2DContracts.COL_DF, 6.0)
			prop.add_child(dec)
		"cutin_crd_02": # Smoke Screen Card: twin smoke canisters rolling in!
			var smk := Node2D.new()
			smk.name = "CardProp"
			smk.position = Vector2(-260, -120)
			_make_inked_poly(smk, PackedVector2Array([Vector2(-30, -64), Vector2(30, -64), Vector2(34, 64), Vector2(-34, 64)]), Color("#475569"), 6.0)
			_make_inked_poly(smk, PackedVector2Array([Vector2(-32, -16), Vector2(32, -16), Vector2(32, 16), Vector2(-32, 16)]), Color("#CBD5E1"), 4.0)
			prop.add_child(smk)
		"cutin_crd_03": # Global Silence Card: crimson kill-switch lever slamming down!
			var sw := Node2D.new()
			sw.name = "CardProp"
			_make_inked_poly(sw, PackedVector2Array([Vector2(-110, -120), Vector2(110, -120), Vector2(110, 120), Vector2(-110, 120)]), Color("#1E293B"), 7.0)
			_make_inked_poly(sw, PackedVector2Array([Vector2(-24, -150), Vector2(24, -150), Vector2(34, 20), Vector2(-34, 20)]), View2DContracts.COL_P2_MAIN, 6.0)
			prop.add_child(sw)
		"cutin_crd_04": # Emergency Medkit Card: tactical med-case with emerald cross!
			var med := Node2D.new()
			med.name = "CardProp"
			med.position = Vector2(0, -240)
			_make_inked_poly(med, PackedVector2Array([Vector2(-95, -72), Vector2(95, -72), Vector2(95, 72), Vector2(-95, 72)]), Color("#F1EFE9"), 7.0)
			_make_inked_poly(med, PackedVector2Array([Vector2(-18, -48), Vector2(18, -48), Vector2(18, 48), Vector2(-18, 48)]), Color("#10B981"), 4.5)
			_make_inked_poly(med, PackedVector2Array([Vector2(-48, -18), Vector2(48, -18), Vector2(48, 18), Vector2(-48, 18)]), Color("#10B981"), 4.5)
			prop.add_child(med)
		"cutin_crd_05": # Precision Air Scan Card: high-altitude camera lens shutter!
			var cam := Node2D.new()
			cam.name = "CardProp"
			_make_ring(cam, 140.0, 28, Color("#38BDF8"), 10.0)
			_make_ring(cam, 95.0, 6, Color("#F8FAFC"), 6.0)
			prop.add_child(cam)
		"cutin_crd_08": # Tactical Forced March Card: blazing triple speed chevrons!
			var chv := Node2D.new()
			chv.name = "CardProp"
			for ci in range(3):
				var cpoly := _make_inked_poly(chv, PackedVector2Array([Vector2(-80, -90), Vector2(10, -90), Vector2(90, 0), Vector2(10, 90), Vector2(-80, 90), Vector2(0, 0)]), View2DContracts.COL_P1_MAIN if ci % 2 == 0 else Color("#F8FAFC"), 5.5)
				cpoly.position.x = float(ci - 1) * 115.0
			prop.add_child(chv)
		"cutin_crd_09": # Fragment Armor Card: ceramic hexagonal ballistic plate!
			var arm := Node2D.new()
			arm.name = "CardProp"
			_make_inked_poly(arm, _circle_pts(132.0, 6), Color("#1E293B"), 8.0)
			_make_ring(arm, 108.0, 6, View2DContracts.COL_DF, 8.0)
			prop.add_child(arm)
		"cutin_crd_10": # BW Overclock Card: Cold War analog dial spiking into crimson/gold!
			var ovc := Node2D.new()
			ovc.name = "CardProp"
			_make_inked_poly(ovc, _circle_pts(135.0, 24), Color("#1E293B"), 8.0)
			_make_ring(ovc, 118.0, 24, Color("#F2B705"), 8.0)
			var needle := _make_inked_poly(ovc, PackedVector2Array([Vector2(-10, 20), Vector2(0, -110), Vector2(10, 20)]), View2DContracts.COL_P2_MAIN, 4.0)
			needle.name = "Needle"
			prop.add_child(ovc)

	_s1 = {"rig": unit_rig, "unit": unit_sp, "ghost": ghost_sp, "dust": dust_ring, "prop": prop}

func _animate_act1(key: String, t1: float) -> void:
	var rig: Node2D = _s1.get("rig", null)
	var unit_sp: Sprite2D = _s1.get("unit", null)
	var ghost_sp: Sprite2D = _s1.get("ghost", null)
	var dust: Line2D = _s1.get("dust", null)
	var prop: Node2D = _s1.get("prop", null)
	if rig == null:
		return

	var e := 1.0 - pow(1.0 - t1, 3.0)

	# Unit slides / leaps / stomps onto center stage with dynamic squash & stretch!
	if key == "cutin_sup_02":
		# Drone swoops in from upper-left hovering
		rig.position = Vector2(lerpf(-520.0, 0.0, e), lerpf(-210.0, -25.0, e) + sin(t1 * 18.0) * 14.0)
	elif key == "cutin_sup_03":
		# Rappel leaps high into air after shooting hook
		var hop := sin(clampf((t1 - 0.35) / 0.65, 0.0, 1.0) * PI) * 145.0
		rig.position = Vector2(lerpf(-460.0, 40.0, e), 30.0 - hop)
	elif key.begins_with("cutin_crd_"):
		rig.position = Vector2(0.0, 20.0)
	elif key == "cutin_rcn_04":
		rig.position = Vector2(lerpf(-420.0, 0.0, e), lerpf(40.0, -75.0, e) + sin(t1 * 10.0) * 12.0)
	elif key == "cutin_ast_04":
		rig.position = Vector2(lerpf(-560.0, 80.0, e), 30.0 - sin(t1 * PI) * 85.0)
	else:
		rig.position = Vector2(lerpf(-480.0, -20.0, e), 36.0)

	if ghost_sp != null:
		ghost_sp.position.x = lerpf(-130.0, -10.0, e)
		ghost_sp.modulate.a = lerpf(0.65, 0.14, t1)
	if dust != null:
		dust.scale = Vector2(lerpf(0.5, 2.6, e), lerpf(0.15, 0.55, e))
		dust.modulate.a = 1.0 - t1

	# Bespoke startup animation on REAL unit model + prop!
	if unit_sp != null:
		var sx := 1.42
		var sy := 1.42
		var rot := 0.0
		match key:
			"cutin_ast_02": # Sniper crouches & leans into scope!
				var brace := clampf((t1 - 0.35) / 0.65, 0.0, 1.0)
				sx = lerpf(1.42, 1.56, brace)
				sy = lerpf(1.42, 1.24, brace)
				rot = lerpf(-8.0, 4.0, brace)
			"cutin_ast_01": # Mortar stomps down, loads shell, recoils hard at t1 > 0.72!
				if t1 < 0.72:
					sy = 1.42 - sin(t1 * PI) * 0.18
					sx = 1.42 + sin(t1 * PI) * 0.14
				else:
					var rec := (t1 - 0.72) / 0.28
					sy = 1.42 - sin(rec * PI) * 0.30
					sx = 1.42 + sin(rec * PI) * 0.24
					rot = -sin(rec * PI) * 14.0
			"cutin_ast_03": # Breacher lunges forward fast to throw!
				rot = lerpf(-14.0, 16.0, e)
				sx = 1.48
			"cutin_def_01": # Shield heavy ground slam bounce!
				var slam := absf(sin(minf(1.0, t1 * 2.2) * PI))
				rig.position.y = 36.0 - (1.0 - minf(1.0, t1 * 2.2)) * 180.0
				sy = 1.42 - slam * 0.24
				sx = 1.42 + slam * 0.20
			"cutin_def_02": # EW Van sideways drift lean!
				rot = lerpf(-12.0, 2.0, e)
				rig.position.y = 36.0 + sin(t1 * 42.0) * 5.0
			"cutin_cmd_cloak": # Commander turns translucent as echoes split!
				unit_sp.modulate.a = lerpf(1.0, 0.35, clampf((t1 - 0.3) / 0.7, 0.0, 1.0))
			"cutin_rcn_01": # DF Scout pans left-right searching!
				rot = sin(t1 * 14.0) * 10.0
			_:
				var bob := sin(t1 * PI)
				sx = 1.42 + bob * 0.12
				sy = 1.42 - bob * 0.08
		unit_sp.scale = Vector2(sx, sy)
		unit_sp.rotation_degrees = rot

	if prop == null:
		return
	match key:
		"cutin_ast_02":
			var laser := prop.get_node_or_null("Laser") as Line2D
			var glint := prop.get_node_or_null("Glint") as Polygon2D
			if laser != null and t1 > 0.35:
				var lt := (t1 - 0.35) / 0.65
				laser.points = PackedVector2Array([Vector2(115, -76), Vector2(115.0 + lt * 950.0, -76.0 - lt * 120.0)])
			if glint != null:
				var gs := 0.2 + sin(t1 * PI) * 1.4
				glint.scale = Vector2(gs, gs)
		"cutin_ast_01":
			var sh := prop.get_node_or_null("LoadShell") as Polygon2D
			if sh != null:
				if t1 < 0.70:
					sh.position = Vector2(22, lerpf(-260.0, -45.0, t1 / 0.70))
					sh.visible = true
				else:
					var rt := (t1 - 0.70) / 0.30
					sh.position = Vector2(22.0 + rt * 180.0, lerpf(-45.0, -420.0, rt))
					sh.rotation_degrees = 24.0
		"cutin_ast_03":
			var gr := prop.get_node_or_null("ThrowGren") as Polygon2D
			var pin := prop.get_node_or_null("Pin") as Line2D
			if pin != null:
				pin.position = Vector2(45.0 - t1 * 180.0, -45.0 - t1 * 120.0)
				pin.rotation_degrees = t1 * 520.0
			if gr != null and t1 > 0.45:
				var gt := (t1 - 0.45) / 0.55
				gr.position = Vector2(lerpf(55.0, 560.0, gt), lerpf(-20.0, -160.0, gt))
				gr.rotation_degrees = gt * 560.0
				gr.scale = Vector2.ONE * lerpf(1.0, 2.2, gt)
		"cutin_cmd_scan":
			for r_i in range(3):
				var w := prop.get_node_or_null("Uplink_%d" % r_i) as Line2D
				if w != null:
					var wt := fmod(t1 * 2.2 + float(r_i) * 0.33, 1.0)
					w.scale = Vector2.ONE * (0.4 + wt * 2.8)
					w.modulate.a = 1.0 - wt
		"cutin_cmd_cloak":
			var g2 := prop.get_node_or_null("GhostRight") as Sprite2D
			if g2 != null:
				g2.position.x = lerpf(0.0, 175.0, e)
		"cutin_def_01":
			var hx := prop.get_node_or_null("ChargeHex") as Line2D
			if hx != null:
				hx.scale = Vector2.ONE * lerpf(0.2, 1.35, e)
				hx.rotation_degrees = t1 * 90.0
		"cutin_def_02":
			for r_i in range(3):
				var jw := prop.get_node_or_null("JamRing_%d" % r_i) as Line2D
				if jw != null:
					var wt := fmod(t1 * 2.4 + float(r_i) * 0.33, 1.0)
					jw.scale = Vector2.ONE * (0.5 + wt * 3.0)
					jw.modulate.a = 1.0 - wt
		"cutin_def_03":
			var lk := prop.get_node_or_null("ApsLock") as Line2D
			if lk != null:
				lk.scale = Vector2.ONE * lerpf(2.0, 0.75, e)
				lk.rotation_degrees = t1 * 180.0
		"cutin_sup_01":
			var mn := prop.get_node_or_null("PlantMine") as Polygon2D
			if mn != null:
				mn.position.y = lerpf(-120.0, 92.0, ease(minf(1.0, t1 * 1.9), 0.25))
		"cutin_sup_03":
			var rope := prop.get_node_or_null("HookRope") as Line2D
			if rope != null:
				var rt := minf(1.0, t1 * 2.2)
				rope.points = PackedVector2Array([Vector2(30, -40), Vector2(30.0 + rt * 720.0, -40.0 - rt * 380.0)])
		"cutin_reg_02":
			var mr := prop.get_node_or_null("MedRing") as Line2D
			if mr != null:
				mr.scale = Vector2.ONE * lerpf(0.4, 2.4, e)
				mr.modulate.a = 1.0 - t1 * 0.6
		"cutin_rcn_01", "cutin_rcn_02", "cutin_rcn_03":
			var fan := prop.get_node_or_null("ReconFan") as Polygon2D
			if fan != null:
				fan.rotation_degrees = sin(t1 * 12.0) * 24.0
		"cutin_crd_emp":
			var cap := prop.get_node_or_null("EmpCapsule") as Node2D
			if cap != null:
				cap.position.y = lerpf(-340.0, 0.0, e)
				cap.rotation_degrees = t1 * 120.0
		"cutin_crd_airstrike":
			var fl := prop.get_node_or_null("Flare") as Polygon2D
			var sm := prop.get_node_or_null("RedSmoke") as Polygon2D
			if fl != null:
				fl.position.y = lerpf(-280.0, 95.0, minf(1.0, t1 * 2.2))
				fl.rotation_degrees = t1 * 320.0
			if sm != null and t1 > 0.45:
				sm.visible = true
				sm.scale.y = clampf((t1 - 0.45) / 0.55, 0.05, 1.0)
		"cutin_ast_04":
			var bg := prop.get_node_or_null("BladeGhost") as Sprite2D
			var ba := prop.get_node_or_null("BladeArc") as Line2D
			if bg != null:
				bg.position.x = lerpf(0.0, 210.0, e)
				bg.modulate.a = 1.0 - t1 * 0.65
			if ba != null:
				ba.scale = Vector2.ONE * lerpf(0.3, 1.8, e)
				ba.rotation_degrees = lerpf(-30.0, 24.0, e)
		"cutin_def_04":
			for r_i in range(2):
				var sr := prop.get_node_or_null("RamRing_%d" % r_i) as Line2D
				if sr != null:
					var st := fmod(t1 * 2.0 + float(r_i) * 0.5, 1.0)
					sr.scale = Vector2(lerpf(0.6, 2.8, st), lerpf(0.2, 0.7, st))
					sr.modulate.a = 1.0 - st
		"cutin_sup_04":
			var db := prop.get_node_or_null("DropBeam") as Polygon2D
			if db != null:
				db.scale.x = 0.6 + sin(t1 * 18.0) * 0.25
		"cutin_rcn_04":
			var ac := prop.get_node_or_null("AeroCone") as Polygon2D
			if ac != null:
				ac.rotation_degrees = sin(t1 * 10.0) * 18.0
		"cutin_crd_01", "cutin_crd_02", "cutin_crd_03", "cutin_crd_04", "cutin_crd_05", "cutin_crd_08", "cutin_crd_09", "cutin_crd_10":
			var cp := prop.get_node_or_null("CardProp") as Node2D
			if cp != null:
				if key in ["cutin_crd_01", "cutin_crd_04"]:
					cp.position.y = lerpf(-260.0, 0.0, e)
				elif key == "cutin_crd_02":
					cp.position = Vector2(lerpf(-320.0, 80.0, e), lerpf(-160.0, 30.0, e))
					cp.rotation_degrees = t1 * 420.0
				elif key == "cutin_crd_03":
					cp.rotation_degrees = lerpf(-32.0, 22.0, e)
				elif key == "cutin_crd_05":
					cp.scale = Vector2.ONE * lerpf(1.6, 0.85, e)
					cp.rotation_degrees = t1 * 120.0
				elif key == "cutin_crd_08":
					cp.position.x = lerpf(-420.0, 140.0, e)
				elif key == "cutin_crd_09":
					cp.scale = Vector2.ONE * lerpf(0.4, 1.25, e)
				elif key == "cutin_crd_10":
					var nd := cp.get_node_or_null("Needle") as Polygon2D
					if nd != null:
						nd.rotation_degrees = lerpf(-120.0, 130.0, e)

# ============================================================================
# ACT 2: 17 BESPOKE MULTI-BEAT PROCESS SCENES (AIM/PREP -> LOCK -> FIRE!)
# ============================================================================

func _add_tactical_grid(col: Color, alpha: float = 0.20) -> void:
	for i in range(-6, 7):
		var hl := Line2D.new()
		hl.width = 2.0
		hl.default_color = Color(col.r, col.g, col.b, alpha)
		hl.points = PackedVector2Array([Vector2(-960, float(i) * 68.0), Vector2(960, float(i) * 68.0)])
		_act2_layer.add_child(hl)
		var vl := Line2D.new()
		vl.width = 2.0
		vl.default_color = Color(col.r, col.g, col.b, alpha)
		vl.points = PackedVector2Array([Vector2(float(i) * 110.0, -520), Vector2(float(i) * 195.0, 520)])
		_act2_layer.add_child(vl)

func _build_act2_process_scene(key: String, owner_id: int, main_col: Color, theme_col: Color) -> void:
	_add_tactical_grid(theme_col, 0.18)

	match key:
		# 1. SNIPER: First-person Mil-Dot Scope sway -> Tight diamond lock -> Piercing beam + spinning brass shell!
		"cutin_ast_02":
			var scope := Node2D.new()
			_act2_layer.add_child(scope)
			_make_ring(scope, 265.0, 56, View2DContracts.COL_INK, 26.0)
			_make_ring(scope, 265.0, 56, Color("#E2E8F0"), 9.0)
			_make_ring(scope, 145.0, 40, Color(0.90, 0.22, 0.27, 0.55), 3.0)
			var ch_h := Line2D.new()
			ch_h.width = 4.0
			ch_h.default_color = View2DContracts.COL_P2_MAIN
			ch_h.points = PackedVector2Array([Vector2(-380, 0), Vector2(380, 0)])
			scope.add_child(ch_h)
			var ch_v := Line2D.new()
			ch_v.width = 4.0
			ch_v.default_color = View2DContracts.COL_P2_MAIN
			ch_v.points = PackedVector2Array([Vector2(0, -360), Vector2(0, 360)])
			scope.add_child(ch_v)
			for tk in [-200, -140, -80, 80, 140, 200]:
				var tline := Line2D.new()
				tline.width = 3.5
				tline.default_color = Color("#F8FAFC")
				tline.points = PackedVector2Array([Vector2(float(tk), -12), Vector2(float(tk), 12)])
				scope.add_child(tline)
			var lock_d := _make_inked_poly(scope, PackedVector2Array([Vector2(0, -56), Vector2(56, 0), Vector2(0, 56), Vector2(-56, 0)]), Color(0.90, 0.22, 0.27, 0.42), 5.0)
			var beam := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-980, 240), Vector2(980, -300), Vector2(980, -215), Vector2(-980, 325)]), Color("#F8FAFC"), 6.0, View2DContracts.COL_P2_MAIN)
			beam.visible = false
			var shock := _make_ring(_act2_layer, 55.0, 28, View2DContracts.COL_P2_MAIN, 8.0)
			shock.visible = false
			var casing := Node2D.new()
			casing.position = Vector2(40, 20)
			casing.visible = false
			_make_inked_poly(casing, PackedVector2Array([Vector2(-46, -15), Vector2(36, -13), Vector2(50, -7), Vector2(50, 7), Vector2(36, 13), Vector2(-46, 15)]), Color("#D97706"), 5.0)
			_act2_layer.add_child(casing)
			_s2 = {"scope": scope, "lock_d": lock_d, "beam": beam, "shock": shock, "casing": casing}

		# 2. MORTAR: Parabolic arc across dark sky -> Steep plunge onto ground target ring -> Crimson/smoke kinetic shockwave!
		"cutin_ast_01":
			var arc_line := Line2D.new()
			arc_line.width = 5.0
			arc_line.default_color = Color(0.90, 0.22, 0.27, 0.55)
			_act2_layer.add_child(arc_line)
			var ground_ret := _make_ring(_act2_layer, 110.0, 24, View2DContracts.COL_P2_MAIN, 6.0)
			ground_ret.position = Vector2(240, 145)
			ground_ret.scale = Vector2(1.4, 0.42)
			var shell := Node2D.new()
			_make_inked_poly(shell, PackedVector2Array([Vector2(0, -48), Vector2(20, -6), Vector2(14, 36), Vector2(-14, 36), Vector2(-20, -6)]), View2DContracts.COL_P2_MAIN, 5.5)
			_make_inked_poly(shell, PackedVector2Array([Vector2(-24, 22), Vector2(24, 22), Vector2(28, 44), Vector2(-28, 44)]), Color("#94A3B8"), 4.0)
			_act2_layer.add_child(shell)
			var blast := _make_kinetic_blast(_act2_layer, Vector2(240, 135), Color("#E63946"), Color("#FF6B35"), 16)
			_s2 = {"arc": arc_line, "ret": ground_ret, "shell": shell, "blast": blast}

		# 3. FLASHBANG BREACHER: Steel blast door cracks -> Shatters into flying steel -> Grenade spins into lens -> Pure white shock rings!
		"cutin_ast_03":
			var shards: Array = []
			for i in range(10):
				var sh := Node2D.new()
				var ang := TAU * float(i) / 10.0
				sh.position = Vector2(cos(ang) * 55.0, sin(ang) * 55.0)
				_make_inked_poly(sh, PackedVector2Array([Vector2(-54, -40), Vector2(46, -26), Vector2(60, 44), Vector2(-36, 48)]), Color("#334155") if i % 2 == 0 else Color("#475569"), 5.5)
				_act2_layer.add_child(sh)
				shards.append({"node": sh, "dir": Vector2(cos(ang), sin(ang)), "rot": _rng.randf_range(-420.0, 420.0)})
			var gren := Node2D.new()
			_make_inked_poly(gren, PackedVector2Array([Vector2(-38, -72), Vector2(38, -72), Vector2(44, 72), Vector2(-44, 72)]), Color("#1E293B"), 7.0)
			_make_inked_poly(gren, PackedVector2Array([Vector2(-42, -18), Vector2(42, -18), Vector2(42, 18), Vector2(-42, 18)]), Color("#F8FAFC"), 4.5)
			_act2_layer.add_child(gren)
			var w_ring := _make_ring(_act2_layer, 80.0, 32, Color("#F8FAFC"), 14.0)
			w_ring.visible = false
			var c_ring := _make_ring(_act2_layer, 55.0, 28, View2DContracts.COL_DF, 8.0)
			c_ring.visible = false
			_s2 = {"shards": shards, "gren": gren, "w_ring": w_ring, "c_ring": c_ring}

		# 4. COMMANDER SATELLITE SCAN: Satellite unfolds wings -> Locks orbital lens -> Sweeps cyan beam revealing 5 enemy red blips!
		"cutin_cmd_scan":
			var sat := Node2D.new()
			sat.position = Vector2(0, -235)
			_act2_layer.add_child(sat)
			var wl := Node2D.new()
			wl.position = Vector2(-56, 0)
			sat.add_child(wl)
			_make_inked_poly(wl, PackedVector2Array([Vector2(-310, -32), Vector2(0, -22), Vector2(0, 24), Vector2(-310, 36)]), View2DContracts.COL_DF, 5.5)
			var wr := Node2D.new()
			wr.position = Vector2(56, 0)
			sat.add_child(wr)
			_make_inked_poly(wr, PackedVector2Array([Vector2(0, -22), Vector2(310, -32), Vector2(310, 36), Vector2(0, 24)]), View2DContracts.COL_DF, 5.5)
			_make_inked_poly(sat, PackedVector2Array([Vector2(-58, -42), Vector2(58, -42), Vector2(44, 50), Vector2(-44, 50)]), Color("#2C3E50"), 7.0)
			var beam := Polygon2D.new()
			beam.color = Color(0.28, 0.82, 0.96, 0.38)
			beam.polygon = PackedVector2Array([Vector2(-26, 52), Vector2(26, 52), Vector2(260, 680), Vector2(-260, 680)])
			sat.add_child(beam)
			var blips: Array = []
			for bp in [Vector2(-240, 170), Vector2(-60, 220), Vector2(150, 145), Vector2(290, 200), Vector2(30, 95)]:
				var bl := _make_inked_poly(_act2_layer, PackedVector2Array([bp + Vector2(0, -20), bp + Vector2(20, 0), bp + Vector2(0, 20), bp + Vector2(-20, 0)]), View2DContracts.COL_P2_MAIN, 4.5)
				bl.modulate.a = 0.0
				blips.append({"node": bl, "x": bp.x})
			var ping := _make_ring(_act2_layer, 80.0, 28, View2DContracts.COL_DF, 8.0)
			ping.position = Vector2(30, 150)
			ping.visible = false
			_s2 = {"sat": sat, "wl": wl, "wr": wr, "beam": beam, "blips": blips, "ping": ping}

		# 5. COMMANDER CLOAK: Real Commander sprite splits into 3 chromatic echoes -> Hex glass refracts enemy laser beams away!
		"cutin_cmd_cloak":
			var tex := _load_unit_tex("cmd_01", owner_id)
			var ghosts: Array = []
			var cols := [Color(0.25, 0.85, 0.96, 0.72), Color(1.0, 1.0, 1.0, 0.95), Color(0.45, 0.48, 0.98, 0.70)]
			for i in range(3):
				var g := Node2D.new()
				if tex != null:
					var sp := Sprite2D.new()
					sp.texture = tex
					sp.scale = Vector2(1.45, 1.45)
					sp.modulate = cols[i]
					g.add_child(sp)
				_act2_layer.add_child(g)
				ghosts.append(g)
			var hexes: Array = []
			for i in range(8):
				var hx := _make_ring(_act2_layer, 58.0, 6, View2DContracts.COL_DF, 5.0)
				hx.position = Vector2(float(i - 3.5) * 140.0, -110.0 + float(i % 2) * 220.0)
				hexes.append(hx)
			var laser := Line2D.new()
			laser.width = 7.0
			laser.default_color = View2DContracts.COL_P2_MAIN
			_act2_layer.add_child(laser)
			_s2 = {"ghosts": ghosts, "hexes": hexes, "laser": laser}

		# 6. REFLECT SHIELD: Shield slams down -> 4 incoming crimson bolts strike & ripple -> Ricochet violently back in electric cyan!
		"cutin_def_01":
			var shield := Node2D.new()
			shield.position = Vector2(-120, -420)
			_act2_layer.add_child(shield)
			_make_inked_poly(shield, PackedVector2Array([Vector2(-88, -230), Vector2(82, -250), Vector2(138, 0), Vector2(82, 250), Vector2(-88, 230), Vector2(-115, 0)]), View2DContracts.COL_DF, 8.5)
			_make_inked_poly(shield, PackedVector2Array([Vector2(-48, -160), Vector2(54, -172), Vector2(92, 0), Vector2(54, 172), Vector2(-48, 160)]), Color("#0F172A"), 5.5)
			var bolts: Array = []
			for i in range(4):
				var b := Line2D.new()
				b.width = 10.0
				b.default_color = View2DContracts.COL_P2_MAIN
				_act2_layer.add_child(b)
				bolts.append({"line": b, "y": -135.0 + float(i) * 90.0, "delay": float(i) * 0.07})
			var ripples: Array = []
			for i in range(3):
				var r := _make_ring(_act2_layer, 60.0 + float(i) * 52.0, 6, View2DContracts.COL_DF, 7.0)
				r.position = Vector2(20, 0)
				r.visible = false
				ripples.append(r)
			_s2 = {"shield": shield, "bolts": bolts, "ripples": ripples}

		# 7. EW JAMMER VAN: Real EW Van revs -> Roof radar spins faster -> Shatters enemy red signal bars with indigo ECM waves!
		"cutin_def_02":
			var van := Node2D.new()
			van.position = Vector2(-460, 120)
			var tex := _load_unit_tex("def_02", owner_id)
			if tex != null:
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.scale = Vector2(1.45, 1.45)
				van.add_child(sp)
			_act2_layer.add_child(van)
			var waves: Array = []
			for i in range(4):
				waves.append(_make_ring(_act2_layer, 75.0 + float(i) * 85.0, 24, Color("#818CF8") if i % 2 == 0 else View2DContracts.COL_DF, 6.0))
			var osc := Line2D.new()
			osc.width = 7.0
			osc.default_color = Color("#A5B4FC")
			_act2_layer.add_child(osc)
			var enemy_bars: Array = []
			for i in range(6):
				var eb := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-24, -45), Vector2(24, -45), Vector2(24, 45), Vector2(-24, 45)]), View2DContracts.COL_P2_MAIN, 4.0)
				eb.position = Vector2(240.0 + float(i) * 72.0, -140.0)
				enemy_bars.append({"node": eb, "x": eb.position.x, "dir": Vector2(_rng.randf_range(0.3, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()})
			_s2 = {"van": van, "waves": waves, "osc": osc, "bars": enemy_bars}

		# 8. APS TURRET: Incoming red mortar dives -> Lock reticle tracks -> Twin counter-missiles intercept in cyan shockwave!
		"cutin_def_03":
			var turret := Node2D.new()
			turret.position = Vector2(-340, 155)
			var tex := _load_unit_tex("def_03", owner_id)
			if tex != null:
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.scale = Vector2(1.35, 1.35)
				turret.add_child(sp)
			_act2_layer.add_child(turret)
			var threat := Node2D.new()
			threat.position = Vector2(580, -340)
			_make_inked_poly(threat, PackedVector2Array([Vector2(-44, 20), Vector2(24, -32), Vector2(42, -10), Vector2(-22, 42)]), View2DContracts.COL_P2_MAIN, 5.5)
			_act2_layer.add_child(threat)
			var lock_r := _make_ring(_act2_layer, 80.0, 4, View2DContracts.COL_DF, 6.0)
			var m1 := Line2D.new()
			m1.width = 8.0
			m1.default_color = Color("#F8FAFC")
			_act2_layer.add_child(m1)
			var m2 := Line2D.new()
			m2.width = 8.0
			m2.default_color = View2DContracts.COL_DF
			_act2_layer.add_child(m2)
			var blast := _make_kinetic_blast(_act2_layer, Vector2(120, -65), View2DContracts.COL_DF, Color("#F8FAFC"), 14)
			_s2 = {"turret": turret, "threat": threat, "lock_r": lock_r, "m1": m1, "m2": m2, "blast": blast}

		# 9. CLAYMORE ENGINEER: Mine plants -> 3 crimson laser trip-wires snap out -> Enemy trips wire -> Directional shrapnel fan!
		"cutin_sup_01":
			var mine := Node2D.new()
			mine.position = Vector2(-290, 90)
			_act2_layer.add_child(mine)
			_make_inked_poly(mine, PackedVector2Array([Vector2(-85, -50), Vector2(0, -72), Vector2(85, -50), Vector2(98, 60), Vector2(0, 42), Vector2(-98, 60)]), Color("#556B4F"), 7.0)
			var lasers: Array = []
			for ang_d in [-22.0, 0.0, 22.0]:
				var l := Line2D.new()
				l.width = 7.0
				l.default_color = View2DContracts.COL_P2_MAIN
				_act2_layer.add_child(l)
				lasers.append({"line": l, "ang": deg_to_rad(ang_d)})
			var needles: Array = []
			for i in range(18):
				var a := deg_to_rad(lerpf(-32.0, 32.0, float(i) / 17.0))
				var nd := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(0, -4), Vector2(56, 0), Vector2(0, 4)]), View2DContracts.COL_P2_MAIN if i % 2 == 0 else Color("#F8FAFC"), 2.5)
				nd.position = Vector2(-190, 90)
				nd.rotation = a
				nd.visible = false
				needles.append({"node": nd, "dir": Vector2(cos(a), sin(a)), "spd": _rng.randf_range(680.0, 980.0)})
			_s2 = {"mine": mine, "lasers": lasers, "needles": needles}

		# 10. REPAIR DRONE: Real Drone swoops in -> Locks emerald beam -> Armor bars step up green + rising crosses!
		"cutin_sup_02":
			var drone := Node2D.new()
			drone.position = Vector2(-620, -145)
			var tex := _load_unit_tex("sup_02", owner_id)
			if tex != null:
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.scale = Vector2(1.35, 1.35)
				drone.add_child(sp)
			var beam := Polygon2D.new()
			beam.color = Color(0.16, 0.84, 0.56, 0.42)
			beam.polygon = PackedVector2Array([Vector2(-24, 34), Vector2(24, 34), Vector2(190, 430), Vector2(-190, 430)])
			drone.add_child(beam)
			_act2_layer.add_child(drone)
			var armor_bars: Array = []
			for i in range(5):
				var ab := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-32, -16), Vector2(32, -16), Vector2(32, 16), Vector2(-32, 16)]), Color("#1E293B"), 4.0)
				ab.position = Vector2(-160.0 + float(i) * 80.0, 210.0)
				armor_bars.append(ab)
			var crosses: Array = []
			for i in range(8):
				var cr := Node2D.new()
				cr.position = Vector2(_rng.randf_range(-190.0, 190.0), 250.0)
				_make_inked_poly(cr, PackedVector2Array([Vector2(-7, -24), Vector2(7, -24), Vector2(7, 24), Vector2(-7, 24)]), Color("#6EE7B7"), 3.5)
				_make_inked_poly(cr, PackedVector2Array([Vector2(-24, -7), Vector2(24, -7), Vector2(24, 7), Vector2(-24, 7)]), Color("#6EE7B7"), 3.5)
				_act2_layer.add_child(cr)
				crosses.append({"node": cr, "x": cr.position.x, "phase": float(i) * 0.12})
			_s2 = {"drone": drone, "bars": armor_bars, "crosses": crosses}

		# 11. RAPPEL RELAY: Steel cable taut -> Real Rappel unit zips diagonally down throwing sparks -> Dynamic landing shock ring!
		"cutin_sup_03":
			var cable := Line2D.new()
			cable.width = 10.0
			cable.default_color = Color("#CBD5E1")
			cable.points = PackedVector2Array([Vector2(-920, -340), Vector2(920, 320)])
			_act2_layer.add_child(cable)
			var diver := Node2D.new()
			diver.position = Vector2(-760, -280)
			var tex := _load_unit_tex("sup_03", owner_id)
			if tex != null:
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.scale = Vector2(1.30, 1.30)
				diver.add_child(sp)
			_act2_layer.add_child(diver)
			var sparks: Array = []
			for i in range(10):
				var sp := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-18, 0), Vector2(0, -6), Vector2(18, 0), Vector2(0, 6)]), View2DContracts.COL_P1_MAIN if i % 2 == 0 else Color("#F8FAFC"), 2.5)
				sp.visible = false
				sparks.append(sp)
			var land_r := _make_ring(_act2_layer, 80.0, 24, View2DContracts.COL_P1_MAIN, 8.0)
			land_r.position = Vector2(360, 160)
			land_r.visible = false
			_s2 = {"diver": diver, "sparks": sparks, "land_r": land_r}

		# 12. FIELD MEDIC: Pneumatic canister pressure drains -> Emerald EKG heartbeat spikes across screen + rising medical crosses!
		"cutin_reg_02":
			var canister := Node2D.new()
			canister.position = Vector2(-340, 0)
			canister.rotation_degrees = -14.0
			_act2_layer.add_child(canister)
			_make_inked_poly(canister, PackedVector2Array([Vector2(-54, -175), Vector2(54, -175), Vector2(54, 175), Vector2(-54, 175)]), Color("#E2E8F0"), 7.0)
			var fluid := _make_inked_poly(canister, PackedVector2Array([Vector2(-36, -140), Vector2(36, -140), Vector2(36, 140), Vector2(-36, 140)]), Color("#10B981"), 3.5)
			var ekg := Line2D.new()
			ekg.width = 10.0
			ekg.default_color = Color("#6EE7B7")
			_act2_layer.add_child(ekg)
			var pluses: Array = []
			for i in range(9):
				var pl := Node2D.new()
				pl.position = Vector2(-120.0 + float(i) * 100.0, _rng.randf_range(-160.0, 160.0))
				_make_inked_poly(pl, PackedVector2Array([Vector2(-8, -28), Vector2(8, -28), Vector2(8, 28), Vector2(-8, 28)]), Color("#34D399"), 3.5)
				_make_inked_poly(pl, PackedVector2Array([Vector2(-28, -8), Vector2(28, -8), Vector2(28, 8), Vector2(-28, 8)]), Color("#34D399"), 3.5)
				_act2_layer.add_child(pl)
				pluses.append({"node": pl, "y0": pl.position.y})
			_s2 = {"fluid": fluid, "ekg": ekg, "pluses": pluses}

		# 13. DUAL-BAND DF RECON: Two directional triangulation fans sweep & clamp tightly onto pulsing crimson target!
		"cutin_rcn_01":
			for r in [115.0, 225.0, 335.0]:
				_make_ring(_act2_layer, r, 40, Color(0.30, 0.79, 0.94, 0.45), 3.5)
			var fa := Node2D.new()
			fa.position = Vector2(-460, 240)
			_act2_layer.add_child(fa)
			var pa := Polygon2D.new()
			pa.color = Color(0.30, 0.79, 0.94, 0.44)
			pa.polygon = PackedVector2Array([Vector2.ZERO, Vector2(980, -140), Vector2(980, 140)])
			fa.add_child(pa)
			var fb := Node2D.new()
			fb.position = Vector2(460, 240)
			_act2_layer.add_child(fb)
			var pb := Polygon2D.new()
			pb.color = Color(0.18, 0.77, 0.71, 0.40)
			pb.polygon = PackedVector2Array([Vector2.ZERO, Vector2(-980, -140), Vector2(-980, 140)])
			fb.add_child(pb)
			var tgt := Node2D.new()
			tgt.position = Vector2(35, -75)
			_act2_layer.add_child(tgt)
			_make_inked_poly(tgt, PackedVector2Array([Vector2(0, -44), Vector2(44, 0), Vector2(0, 44), Vector2(-44, 0)]), View2DContracts.COL_P2_MAIN, 5.5)
			var tr := _make_ring(tgt, 110.0, 4, View2DContracts.COL_DF, 7.0)
			_s2 = {"fa": fa, "fb": fb, "tr": tr}

		# 14. SAR STRIP SCAN: Full-width electric cyan sonar curtain sweeps top-to-bottom revealing enemy silhouettes!
		"cutin_rcn_02":
			var bar := Node2D.new()
			bar.position = Vector2(0, -390)
			_act2_layer.add_child(bar)
			_make_inked_poly(bar, PackedVector2Array([Vector2(-960, -16), Vector2(960, -16), Vector2(960, 16), Vector2(-960, 16)]), View2DContracts.COL_DF, 4.5)
			var trail := Polygon2D.new()
			trail.color = Color(0.30, 0.79, 0.94, 0.28)
			trail.polygon = PackedVector2Array([Vector2(-960, -180), Vector2(960, -180), Vector2(960, 0), Vector2(-960, 0)])
			bar.add_child(trail)
			var sils: Array = []
			for sp in [Vector2(-380, -170), Vector2(-90, -25), Vector2(240, 85), Vector2(-210, 185)]:
				var sn := _make_inked_poly(_act2_layer, PackedVector2Array([sp + Vector2(-34, 46), sp + Vector2(-26, -22), sp + Vector2(0, -48), sp + Vector2(26, -22), sp + Vector2(34, 46)]), View2DContracts.COL_P2_MAIN, 5.0, Color("#F8FAFC"))
				sn.modulate.a = 0.0
				sils.append({"node": sn, "y": sp.y})
			_s2 = {"bar": bar, "sils": sils}

		# 15. EM TRACKER: Rotating magenta lock-on brackets close in on target -> Signal tether snaps tight!
		"cutin_rcn_03":
			var tgt := Node2D.new()
			tgt.position = Vector2(240, 0)
			_act2_layer.add_child(tgt)
			_make_inked_poly(tgt, PackedVector2Array([Vector2(-44, 86), Vector2(-34, -30), Vector2(0, -78), Vector2(34, -30), Vector2(44, 86)]), Color("#334155"), 5.5, Color("#EC4899"))
			var br_out := _make_ring(tgt, 210.0, 4, Color("#EC4899"), 9.0)
			var br_in := _make_ring(tgt, 130.0, 4, Color("#F8FAFC"), 6.5)
			var tether := Line2D.new()
			tether.width = 9.0
			tether.default_color = Color("#F472B6")
			_act2_layer.add_child(tether)
			_s2 = {"br_out": br_out, "br_in": br_in, "tether": tether}

		# 16. EMP PULSE CARD: Vacuum implosion ring collapses -> Pure electric cyan/indigo hex shockwaves + 14 Tesla arcs + CRT tears (ZERO YELLOW!)
		"cutin_crd_emp":
			var impl := _make_ring(_act2_layer, 360.0, 6, Color("#F8FAFC"), 10.0)
			var hexes: Array = []
			for i in range(4):
				var h := _make_ring(_act2_layer, 90.0 + float(i) * 95.0, 6, View2DContracts.COL_DF if i % 2 == 0 else Color("#818CF8"), 8.0)
				h.visible = false
				hexes.append(h)
			var bolts: Array = []
			for i in range(14):
				var b := Line2D.new()
				b.width = 6.5
				b.default_color = Color("#F8FAFC") if i % 2 == 0 else View2DContracts.COL_DF
				_act2_layer.add_child(b)
				bolts.append(b)
			var glitches: Array = []
			for i in range(7):
				var g := Polygon2D.new()
				var gw := _rng.randf_range(260.0, 680.0)
				var gh := _rng.randf_range(8.0, 20.0)
				g.polygon = PackedVector2Array([Vector2(-gw * 0.5, -gh * 0.5), Vector2(gw * 0.5, -gh * 0.5), Vector2(gw * 0.5, gh * 0.5), Vector2(-gw * 0.5, gh * 0.5)])
				g.color = Color(0.30, 0.82, 0.96, 0.72) if i % 2 == 0 else Color(0.50, 0.55, 0.98, 0.72)
				g.position = Vector2(_rng.randf_range(-420.0, 420.0), _rng.randf_range(-320.0, 320.0))
				g.visible = false
				_act2_layer.add_child(g)
				glitches.append(g)
			_s2 = {"impl": impl, "hexes": hexes, "bolts": bolts, "glitches": glitches}

		# 17. AIRSTRIKE CARD: Twin jets roar past -> Drop 6 bombs -> 4 staggered crimson/smoke kinetic blasts (ZERO YELLOW BLOB!)
		"cutin_crd_airstrike":
			var jets: Array = []
			for j in range(2):
				var jet := Node2D.new()
				jet.position = Vector2(-980.0 - float(j) * 280.0, -210.0 + float(j) * 95.0)
				_make_inked_poly(jet, PackedVector2Array([
					Vector2(170, 0), Vector2(-50, -82), Vector2(-115, -22),
					Vector2(-170, -48), Vector2(-145, 0), Vector2(-170, 48),
					Vector2(-115, 22), Vector2(-50, 82)
				]), Color("#1E293B"), 6.5)
				_make_inked_poly(jet, PackedVector2Array([Vector2(98, -10), Vector2(20, -16), Vector2(20, 16), Vector2(98, 10)]), View2DContracts.COL_DF, 4.0)
				_make_inked_poly(jet, PackedVector2Array([Vector2(-148, -14), Vector2(-310, -26), Vector2(-280, 0), Vector2(-310, 26), Vector2(-148, 14)]), Color("#FF5A36"), 3.0)
				_act2_layer.add_child(jet)
				jets.append(jet)
			var bombs: Array = []
			for b in range(6):
				var bm := Node2D.new()
				bm.position = Vector2(-360.0 + float(b) * 145.0, -480.0)
				_make_inked_poly(bm, PackedVector2Array([Vector2(0, 42), Vector2(16, -8), Vector2(11, -34), Vector2(-11, -34), Vector2(-16, -8)]), View2DContracts.COL_P2_MAIN, 5.0)
				_act2_layer.add_child(bm)
				bombs.append(bm)
			var blasts: Array = []
			for k in range(4):
				blasts.append(_make_kinetic_blast(_act2_layer, Vector2(-300.0 + float(k) * 205.0, 175.0 - float(k % 2) * 45.0), Color("#E63946"), Color("#FF6B35"), 12))
			_s2 = {"jets": jets, "bombs": bombs, "blasts": blasts}

		# 18. SHADOW BLADE INFILTRATOR: Triple high-speed diagonal X-blade slashes across screen + blink vanish!
		"cutin_ast_04":
			var slashes: Array = []
			var slash_defs: Array = [
				[Vector2(-780, -320), Vector2(780, 260), Color("#F43F5E")],
				[Vector2(760, -310), Vector2(-760, 290), Color("#F8FAFC")],
				[Vector2(-820, 40), Vector2(820, -60), Color("#2EC4B6")]
			]
			for sd in slash_defs:
				var sl := Line2D.new()
				sl.width = 24.0
				sl.default_color = sd[2]
				sl.points = PackedVector2Array([sd[0], sd[0]])
				_act2_layer.add_child(sl)
				slashes.append({"line": sl, "a": sd[0], "b": sd[1]})
			var blast := _make_kinetic_blast(_act2_layer, Vector2.ZERO, Color("#F43F5E"), Color("#F8FAFC"), 14)
			_s2 = {"slashes": slashes, "blast": blast}

		# 19. ARMORED SHOCK-RAM: Twin hydraulic pistons smash ground -> Triple concentric orange/cyan shockwaves!
		"cutin_def_04":
			var plow := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-260, -90), Vector2(260, -90), Vector2(310, 60), Vector2(-310, 60)]), Color("#334155"), 8.0)
			plow.position = Vector2(0, -340)
			var rings: Array = []
			for i in range(4):
				var rg := _make_ring(_act2_layer, 80.0 + float(i) * 55.0, 24, Color("#F97316") if i % 2 == 0 else View2DContracts.COL_DF, 11.0)
				rg.visible = false
				rings.append(rg)
			var blast := _make_kinetic_blast(_act2_layer, Vector2(0, 75), Color("#F97316"), Color("#F8FAFC"), 14)
			_s2 = {"plow": plow, "rings": rings, "blast": blast}

		# 20. TACTICAL AIRDROP COORDINATOR: Chopper rotor vortex + emerald drop-zone beacon + 3 landing chutes!
		"cutin_sup_04":
			var beacon := Polygon2D.new()
			beacon.color = Color(0.18, 0.77, 0.71, 0.34)
			beacon.polygon = PackedVector2Array([Vector2(-150, -480), Vector2(150, -480), Vector2(240, 320), Vector2(-240, 320)])
			_act2_layer.add_child(beacon)
			var lz_ring := _make_ring(_act2_layer, 190.0, 28, View2DContracts.COL_P1_MAIN, 8.0)
			lz_ring.position = Vector2(0, 175)
			lz_ring.scale = Vector2(1.4, 0.36)
			var pods: Array = []
			for i in range(3):
				var pod := Node2D.new()
				pod.position = Vector2(float(i - 1) * 200.0, -460.0 - float(i) * 60.0)
				_make_inked_poly(pod, PackedVector2Array([Vector2(-64, -36), Vector2(0, -74), Vector2(64, -36)]), Color("#2EC4B6"), 5.0)
				_make_inked_poly(pod, PackedVector2Array([Vector2(-28, 12), Vector2(28, 12), Vector2(24, 62), Vector2(-24, 62)]), Color("#F1EFE9"), 5.0)
				_act2_layer.add_child(pod)
				pods.append(pod)
			_s2 = {"beacon": beacon, "lz_ring": lz_ring, "pods": pods}

		# 21. HIGH-ALTITUDE RECON AEROSTAT: 3x3 wide aerial camera grid + purple ECM lightning bolt hitting center!
		"cutin_rcn_04":
			var grid_cells: Array = []
			for r in range(3):
				for c in range(3):
					var sq := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-68, -68), Vector2(68, -68), Vector2(68, 68), Vector2(-68, 68)]), Color(0.30, 0.79, 0.94, 0.22), 4.0, View2DContracts.COL_DF)
					sq.position = Vector2(float(c - 1) * 150.0, float(r - 1) * 150.0)
					grid_cells.append(sq)
			var jam_bolt := Line2D.new()
			jam_bolt.width = 14.0
			jam_bolt.default_color = Color("#A855F7")
			jam_bolt.visible = false
			_act2_layer.add_child(jam_bolt)
			var j_ring := _make_ring(_act2_layer, 85.0, 6, Color("#A855F7"), 10.0)
			j_ring.visible = false
			_s2 = {"cells": grid_cells, "bolt": jam_bolt, "j_ring": j_ring}

		# 22. CARD CRD-01 ACOUSTIC DECOY: Fake oscilloscope waveform + 3 expanding orange/cyan false sonar pings!
		"cutin_crd_01":
			var wave := Line2D.new()
			wave.width = 8.0
			wave.default_color = Color("#F4A261")
			_act2_layer.add_child(wave)
			var rings: Array = []
			for i in range(4):
				var r := _make_ring(_act2_layer, 70.0 + float(i) * 50.0, 28, Color("#F4A261") if i % 2 == 0 else View2DContracts.COL_DF, 7.0)
				rings.append(r)
			_s2 = {"wave": wave, "rings": rings}

		# 23. CARD CRD-02 SMOKE SCREEN: 10 thick inked slate-blue smoke plumes billowing across thermal screen!
		"cutin_crd_02":
			var puffs: Array = []
			for i in range(10):
				var ang := TAU * float(i) / 10.0
				var pf := _make_inked_poly(_act2_layer, _circle_pts(92.0 + float(i % 3) * 28.0, 12), Color(0.28, 0.34, 0.44, 0.92) if i % 2 == 0 else Color(0.42, 0.49, 0.59, 0.88), 6.0)
				pf.position = Vector2(cos(ang) * 90.0, sin(ang) * 60.0)
				puffs.append({"node": pf, "dir": Vector2(cos(ang), sin(ang))})
			_s2 = {"puffs": puffs}

		# 24. CARD CRD-03 GLOBAL SILENCE: Crimson radio waveform flatlines + heavy CRT interference bars!
		"cutin_crd_03":
			var sig := Line2D.new()
			sig.width = 9.0
			sig.default_color = View2DContracts.COL_P2_MAIN
			_act2_layer.add_child(sig)
			var bars: Array = []
			for i in range(6):
				var br := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-900, -18), Vector2(900, -18), Vector2(900, 18), Vector2(-900, 18)]), Color(0.90, 0.22, 0.27, 0.55), 0.0)
				br.position.y = float(i - 3) * 110.0
				bars.append(br)
			_s2 = {"sig": sig, "bars": bars}

		# 25. CARD CRD-04 EMERGENCY MEDKIT: Emerald ECG heartbeat spikes strong + rising crosses & heal rings!
		"cutin_crd_04":
			var ecg := Line2D.new()
			ecg.width = 8.0
			ecg.default_color = Color("#34D399")
			_act2_layer.add_child(ecg)
			var crosses: Array = []
			for i in range(7):
				var cr := Node2D.new()
				cr.position = Vector2(float(i - 3) * 155.0, 180.0 + float(i % 2) * 80.0)
				_make_inked_poly(cr, PackedVector2Array([Vector2(-12, -34), Vector2(12, -34), Vector2(12, 34), Vector2(-12, 34)]), Color("#34D399"), 4.0)
				_make_inked_poly(cr, PackedVector2Array([Vector2(-34, -12), Vector2(34, -12), Vector2(34, 12), Vector2(-34, 12)]), Color("#34D399"), 4.0)
				_act2_layer.add_child(cr)
				crosses.append(cr)
			_s2 = {"ecg": ecg, "crosses": crosses}

		# 26. CARD CRD-05 PRECISION AIR SCAN: Crisp 3x3 cyan aerial radar grid + sweeping scanner bar locking blips!
		"cutin_crd_05":
			var scan_bar := Polygon2D.new()
			scan_bar.color = Color(0.22, 0.75, 0.97, 0.45)
			scan_bar.polygon = PackedVector2Array([Vector2(-45, -440), Vector2(45, -440), Vector2(45, 440), Vector2(-45, 440)])
			scan_bar.position.x = -680.0
			_act2_layer.add_child(scan_bar)
			var blips: Array = []
			for i in range(4):
				var bp := _make_ring(_act2_layer, 46.0, 4, View2DContracts.COL_P2_MAIN, 8.0)
				bp.position = Vector2(-240.0 + float(i) * 165.0, -90.0 + float(i % 2) * 175.0)
				bp.visible = false
				blips.append(bp)
			_s2 = {"bar": scan_bar, "blips": blips}

		# 27. CARD CRD-08 TACTICAL FORCED MARCH: Wind-tunnel cyan/white speed chevrons screaming left-to-right!
		"cutin_crd_08":
			var chevs: Array = []
			for i in range(6):
				var c := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-90, -140), Vector2(0, -140), Vector2(120, 0), Vector2(0, 140), Vector2(-90, 140), Vector2(30, 0)]), View2DContracts.COL_P1_MAIN if i % 2 == 0 else Color("#F8FAFC"), 6.0)
				c.position = Vector2(-720.0 + float(i) * 240.0, 0.0)
				chevs.append(c)
			_s2 = {"chevs": chevs}

		# 28. CARD CRD-09 FRAGMENT ARMOR: 6 interlocking hexagonal armor plates slam into center fortress shield!
		"cutin_crd_09":
			var plates: Array = []
			for i in range(6):
				var ang := TAU * float(i) / 6.0
				var pl := _make_inked_poly(_act2_layer, _circle_pts(74.0, 6), Color("#1E293B"), 7.0, View2DContracts.COL_DF)
				pl.position = Vector2(cos(ang), sin(ang)) * 420.0
				plates.append({"node": pl, "target": Vector2(cos(ang), sin(ang)) * 124.0})
			var core_h := _make_ring(_act2_layer, 110.0, 6, Color("#F8FAFC"), 10.0)
			core_h.visible = false
			_s2 = {"plates": plates, "core_h": core_h}

		# 29. CARD CRD-10 BW OVERCLOCK: 10-bar BW energy reactor surges to MAX + gold/cyan lightning arcs!
		"cutin_crd_10":
			var bars: Array = []
			for i in range(10):
				var b := _make_inked_poly(_act2_layer, PackedVector2Array([Vector2(-32, 0), Vector2(32, 0), Vector2(32, -260), Vector2(-32, -260)]), Color("#F2B705") if i < 6 else View2DContracts.COL_DF, 5.0)
				b.position = Vector2(float(i - 4.5) * 86.0, 155.0)
				b.scale.y = 0.05
				bars.append(b)
			var bolts: Array = []
			for i in range(6):
				var bl := Line2D.new()
				bl.width = 6.0
				bl.default_color = Color("#F8FAFC") if i % 2 == 0 else Color("#F2B705")
				_act2_layer.add_child(bl)
				bolts.append(bl)
			_s2 = {"bars": bars, "bolts": bolts}

		_:
			_s2 = {}

# ============================================================================
# LIVE 60FPS PROCESS LOOP
# ============================================================================

func _process(delta: float) -> void:
	if not _is_playing:
		return
	_elapsed += delta
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var vp_center := _root.size * 0.5
	if vp_center.length_squared() < 10.0:
		vp_center = Vector2(800.0, 450.0)

	_shake_amp = maxf(0.0, _shake_amp - delta * 60.0)
	var shake_off := Vector2(_rng.randf_range(-_shake_amp, _shake_amp), _rng.randf_range(-_shake_amp, _shake_amp))
	_stage_world.position = vp_center + shake_off

	# === ACT 1 (0.00 .. 0.35): REAL IN-GAME UNIT STARTUP ACTION ===
	if p < 0.35:
		var t1 := p / 0.35
		_act1_layer.visible = true
		_act2_layer.visible = false
		_stage_world.scale = Vector2.ONE * lerpf(0.92, 1.24, ease(t1, 0.35))
		_stage_world.rotation_degrees = lerpf(-3.8, 2.0, t1)
		_animate_act1(_canonical_key, t1)
		if t1 < 0.12:
			_impact_rect.color = Color(_theme_col.r, _theme_col.g, _theme_col.b, (1.0 - t1 / 0.12) * 0.42)
		else:
			_impact_rect.color.a = 0.0

	# === ACT 2 (0.35 .. 0.87): MULTI-BEAT PROCESS SCENE ===
	elif p < 0.87:
		var t2 := (p - 0.35) / 0.52
		if not _phase_cut_done:
			_phase_cut_done = true
			_act1_layer.visible = false
			_act2_layer.visible = true
			_shake_amp = 14.0
		_stage_world.scale = Vector2.ONE * lerpf(1.03, 1.20, t2)
		_stage_world.rotation_degrees = lerpf(-2.4, 1.6, t2)
		if t2 < 0.08:
			_impact_rect.color = Color(1.0, 1.0, 1.0, 0.55 * (1.0 - t2 / 0.08))
		else:
			_impact_rect.color.a = 0.0
		_animate_act2(_canonical_key, t2)

	# === ACT 3 (0.87 .. 1.00): THEMED IMPACT FRAME & CLEAN WIPE TO BOARD ===
	else:
		var t3 := (p - 0.87) / 0.13
		if not _impact_fired:
			_trigger_climax_impact()
		if t3 < 0.24:
			var flash_c := Color(0.04, 0.05, 0.08, 0.90) if int(t3 * 16.0) % 2 == 0 else Color(_theme_col.r, _theme_col.g, _theme_col.b, 0.72)
			_impact_rect.color = flash_c
		else:
			var fade := 1.0 - (t3 - 0.24) / 0.76
			_impact_rect.color = Color(_theme_col.r, _theme_col.g, _theme_col.b, fade * 0.35)
			_root.modulate.a = fade

	if _elapsed >= _duration:
		_finish_cutin()

func _animate_act2(key: String, t2: float) -> void:
	match key:
		"cutin_ast_02":
			var scope: Node2D = _s2.get("scope", null)
			var lock_d: Polygon2D = _s2.get("lock_d", null)
			var beam: Polygon2D = _s2.get("beam", null)
			var shock: Line2D = _s2.get("shock", null)
			var casing: Node2D = _s2.get("casing", null)
			if scope != null:
				var sway := 1.0 - minf(1.0, t2 * 1.9)
				scope.position = Vector2(sin(t2 * 17.0) * 240.0 * sway, cos(t2 * 13.0) * 135.0 * sway)
				scope.scale = Vector2.ONE * lerpf(1.48, 0.94, minf(1.0, t2 * 1.7))
			if lock_d != null:
				var ls := lerpf(2.2, 0.86, minf(1.0, t2 * 1.85))
				lock_d.scale = Vector2.ONE * ls
				lock_d.rotation_degrees = lerpf(45.0, 0.0, minf(1.0, t2 * 1.85))
			if t2 > 0.60:
				var ct := (t2 - 0.60) / 0.40
				if beam != null:
					beam.visible = true
					beam.scale.y = lerpf(1.6, 0.3, ct)
				if shock != null:
					shock.visible = true
					shock.scale = Vector2.ONE * lerpf(0.6, 5.2, ct)
					shock.modulate.a = 1.0 - ct
				if casing != null:
					casing.visible = true
					casing.position = Vector2(lerpf(60.0, 620.0, ct), lerpf(40.0, -210.0, ct) + ct * ct * 380.0)
					casing.rotation_degrees = ct * 780.0
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_ast_01":
			var arc: Line2D = _s2.get("arc", null)
			var ret: Line2D = _s2.get("ret", null)
			var shell: Node2D = _s2.get("shell", null)
			if ret != null:
				ret.scale = Vector2(lerpf(2.2, 1.0, minf(1.0, t2 * 1.7)), lerpf(0.7, 0.34, minf(1.0, t2 * 1.7)))
			if t2 < 0.60:
				var st := t2 / 0.60
				var sx := lerpf(-480.0, 240.0, st)
				var sy := lerpf(60.0, 135.0, st) - sin(st * PI) * 410.0
				if shell != null:
					shell.visible = true
					shell.position = Vector2(sx, sy)
					shell.rotation_degrees = lerpf(-35.0, 165.0, st)
				if arc != null:
					var pts := PackedVector2Array()
					for k in range(14):
						var f := float(k) / 13.0 * st
						pts.append(Vector2(lerpf(-480.0, 240.0, f), lerpf(60.0, 135.0, f) - sin(f * PI) * 410.0))
					arc.points = pts
			else:
				if shell != null:
					shell.visible = false
				if not _impact_fired:
					_trigger_climax_impact()
				_animate_kinetic_blast(_s2["blast"], (t2 - 0.60) / 0.40)

		"cutin_ast_03":
			var gren: Node2D = _s2.get("gren", null)
			var w_r: Line2D = _s2.get("w_ring", null)
			var c_r: Line2D = _s2.get("c_ring", null)
			for sd in _s2.get("shards", []):
				var sn: Node2D = sd["node"]
				sn.position = (sd["dir"] as Vector2) * (55.0 + t2 * t2 * 760.0)
				sn.rotation_degrees = t2 * float(sd["rot"])
			if gren != null:
				gren.scale = Vector2.ONE * lerpf(0.28, 3.2, t2 * t2)
				gren.rotation_degrees = t2 * 720.0
			if t2 > 0.62:
				var ft := (t2 - 0.62) / 0.38
				if w_r != null:
					w_r.visible = true
					w_r.scale = Vector2.ONE * lerpf(0.4, 7.5, ft)
					w_r.modulate.a = 1.0 - ft
				if c_r != null:
					c_r.visible = true
					c_r.scale = Vector2.ONE * lerpf(0.3, 5.5, ft)
					c_r.modulate.a = 1.0 - ft
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_cmd_scan":
			var sat: Node2D = _s2.get("sat", null)
			var wl: Node2D = _s2.get("wl", null)
			var wr: Node2D = _s2.get("wr", null)
			var beam: Polygon2D = _s2.get("beam", null)
			var ping: Line2D = _s2.get("ping", null)
			if sat != null:
				sat.position.y = lerpf(-275.0, -175.0, minf(1.0, t2 * 1.8))
			var unf := clampf(t2 * 2.6, 0.12, 1.0)
			if wl != null:
				wl.scale.x = unf
			if wr != null:
				wr.scale.x = unf
			if beam != null:
				beam.rotation_degrees = lerpf(-34.0, 34.0, t2)
			var sweep_x := lerpf(-340.0, 340.0, t2)
			for b_d in _s2.get("blips", []):
				var bn: Polygon2D = b_d["node"]
				if bn != null and sweep_x >= float(b_d["x"]) - 40.0:
					bn.modulate.a = minf(1.0, bn.modulate.a + 0.18)
			if t2 > 0.62:
				var pt := (t2 - 0.62) / 0.38
				if ping != null:
					ping.visible = true
					ping.scale = Vector2.ONE * lerpf(0.5, 5.5, pt)
					ping.modulate.a = 1.0 - pt
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_cmd_cloak":
			var ghosts: Array = _s2.get("ghosts", [])
			var spread := sin(t2 * PI) * 245.0
			if ghosts.size() >= 3:
				(ghosts[0] as Node2D).position.x = -spread
				(ghosts[2] as Node2D).position.x = spread
				(ghosts[1] as Node2D).modulate.a = lerpf(0.95, 0.16, t2)
			for i in range((_s2.get("hexes", []) as Array).size()):
				var hx: Line2D = _s2["hexes"][i]
				hx.scale = Vector2.ONE * (0.6 + 0.45 * sin(t2 * 9.0 + float(i)))
				hx.rotation_degrees = t2 * 95.0
			var laser: Line2D = _s2.get("laser", null)
			if laser != null:
				var bend := clampf(t2 * 1.8, 0.0, 1.0) * 190.0
				laser.points = PackedVector2Array([Vector2(-860, -25), Vector2(-175, -20), Vector2(0, -20.0 - bend), Vector2(175, -20), Vector2(860, -15)])
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_def_01":
			var shield: Node2D = _s2.get("shield", null)
			if shield != null:
				shield.position.y = lerpf(-440.0, 0.0, ease(minf(1.0, t2 * 3.0), 0.25))
			for bd in _s2.get("bolts", []):
				var line: Line2D = bd["line"]
				var bt := clampf((t2 - 0.20 - float(bd["delay"])) * 2.2, 0.0, 1.0)
				var by := float(bd["y"])
				if bt <= 0.0:
					line.points = PackedVector2Array()
				elif bt < 0.5:
					var k := bt * 2.0
					var head := Vector2(lerpf(860.0, 15.0, k), by)
					line.default_color = View2DContracts.COL_P2_MAIN
					line.points = PackedVector2Array([head + Vector2(180.0, 0.0), head])
				else:
					var k := (bt - 0.5) * 2.0
					var dir := Vector2(1.0, -0.45 if by < 0.0 else 0.45).normalized()
					var head := Vector2(15.0, by) + dir * (k * 920.0)
					line.default_color = View2DContracts.COL_DF
					line.points = PackedVector2Array([head - dir * 210.0, head])
			if t2 > 0.56:
				for i in range((_s2.get("ripples", []) as Array).size()):
					var rp: Line2D = _s2["ripples"][i]
					rp.visible = true
					rp.scale = Vector2.ONE * (0.7 + (t2 - 0.56) * (3.0 + float(i) * 0.5))
					rp.modulate.a = clampf(1.0 - (t2 - 0.56) * 2.0, 0.0, 1.0)
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_def_02":
			var van: Node2D = _s2.get("van", null)
			var osc: Line2D = _s2.get("osc", null)
			if van != null:
				van.position.x = lerpf(-480.0, -140.0, ease(minf(1.0, t2 * 1.7), 0.3))
			for i in range((_s2.get("waves", []) as Array).size()):
				var w: Line2D = _s2["waves"][i]
				w.scale = Vector2.ONE * (0.4 + fmod(t2 * 2.5 + float(i) * 0.25, 1.0) * 2.8)
			if osc != null:
				var pts := PackedVector2Array()
				for k in range(36):
					pts.append(Vector2(-760.0 + float(k) * 44.0, -180.0 + sin(float(k) * 0.7 + t2 * 40.0) * (28.0 + t2 * 44.0)))
				osc.points = pts
			if t2 > 0.56:
				var st := (t2 - 0.56) / 0.44
				for bd in _s2.get("bars", []):
					var bn: Polygon2D = bd["node"]
					bn.position += (bd["dir"] as Vector2) * (st * 45.0)
					bn.rotation_degrees += st * 22.0
					bn.modulate.a = 1.0 - st
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_def_03":
			var threat: Node2D = _s2.get("threat", null)
			var lock_r: Line2D = _s2.get("lock_r", null)
			var m1: Line2D = _s2.get("m1", null)
			var m2: Line2D = _s2.get("m2", null)
			if t2 < 0.62:
				var st := t2 / 0.62
				var tpos := Vector2(lerpf(620.0, 120.0, st), lerpf(-340.0, -65.0, st))
				if threat != null:
					threat.position = tpos
					threat.visible = true
				if lock_r != null:
					lock_r.position = tpos
					lock_r.rotation_degrees = st * 180.0
					lock_r.scale = Vector2.ONE * lerpf(1.8, 0.85, st)
				var mt := clampf((st - 0.15) / 0.85, 0.0, 1.0)
				if m1 != null and m2 != null and mt > 0.0:
					m1.points = PackedVector2Array([Vector2(-240, 80), Vector2(-240, 80).lerp(tpos, mt) + Vector2(0, -sin(mt * PI) * 90.0)])
					m2.points = PackedVector2Array([Vector2(-230, 110), Vector2(-230, 110).lerp(tpos, mt) + Vector2(0, sin(mt * PI) * 90.0)])
			else:
				if threat != null:
					threat.visible = false
				if not _impact_fired:
					_trigger_climax_impact()
				_animate_kinetic_blast(_s2["blast"], (t2 - 0.62) / 0.38)

		"cutin_sup_01":
			var l_len := clampf(t2 * 2.4, 0.0, 1.0) * 920.0
			for ld in _s2.get("lasers", []):
				var ln: Line2D = ld["line"]
				var a := float(ld["ang"])
				ln.points = PackedVector2Array([Vector2(-190, 90), Vector2(-190, 90) + Vector2(cos(a), sin(a)) * l_len])
			if t2 > 0.58:
				var nt := (t2 - 0.58) / 0.42
				for nd in _s2.get("needles", []):
					var nn: Polygon2D = nd["node"]
					nn.visible = true
					nn.position = Vector2(-190, 90) + (nd["dir"] as Vector2) * (float(nd["spd"]) * nt)
					nn.modulate.a = 1.0 - nt * 0.7
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_sup_02":
			var drone: Node2D = _s2.get("drone", null)
			if drone != null:
				drone.position.x = lerpf(-620.0, 0.0, ease(minf(1.0, t2 * 1.5), 0.35))
				drone.position.y = -145.0 + sin(t2 * 16.0) * 20.0
			var bars: Array = _s2.get("bars", [])
			for i in range(bars.size()):
				var ab: Polygon2D = bars[i]
				if t2 >= 0.25 + float(i) * 0.12:
					ab.color = Color("#34D399")
			for cd in _s2.get("crosses", []):
				var cn: Node2D = cd["node"]
				var ct := fmod(t2 * 1.6 + float(cd["phase"]), 1.0)
				cn.position = Vector2(float(cd["x"]), lerpf(260.0, -140.0, ct))
				cn.modulate.a = sin(ct * PI)
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_sup_03":
			var diver: Node2D = _s2.get("diver", null)
			var land_r: Line2D = _s2.get("land_r", null)
			var dt := minf(1.0, t2 * 1.55)
			var dpos := Vector2(-760.0, -280.0).lerp(Vector2(360.0, 120.0), ease(dt, 0.55))
			if diver != null:
				diver.position = dpos
			for i in range((_s2.get("sparks", []) as Array).size()):
				var sp: Polygon2D = _s2["sparks"][i]
				sp.visible = true
				sp.position = dpos + Vector2(-42.0 - float(i) * 34.0, -10.0 + sin(t2 * 35.0 + float(i)) * 38.0)
			if t2 > 0.62:
				var lt := (t2 - 0.62) / 0.38
				if land_r != null:
					land_r.visible = true
					land_r.scale = Vector2.ONE * lerpf(0.3, 3.6, lt)
					land_r.modulate.a = 1.0 - lt
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_reg_02":
			var fluid: Polygon2D = _s2.get("fluid", null)
			var ekg: Line2D = _s2.get("ekg", null)
			if fluid != null:
				fluid.scale.y = clampf(1.0 - t2 * 1.15, 0.08, 1.0)
			if ekg != null:
				var pts := PackedVector2Array()
				var count := int(lerpf(4.0, 44.0, t2))
				for k in range(count):
					var m := k % 9
					var ey := -165.0 if m == 3 else (120.0 if m == 4 else (-65.0 if m == 5 else 0.0))
					pts.append(Vector2(-720.0 + float(k) * 34.0, ey))
				ekg.points = pts
			for pd in _s2.get("pluses", []):
				(pd["node"] as Node2D).position.y = float(pd["y0"]) - t2 * 190.0
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_rcn_01":
			var fa: Node2D = _s2.get("fa", null)
			var fb: Node2D = _s2.get("fb", null)
			var tr: Line2D = _s2.get("tr", null)
			var settle := 1.0 - minf(1.0, t2 * 1.75)
			if fa != null:
				fa.rotation_degrees = -34.0 + sin(t2 * 15.0) * 32.0 * settle
			if fb != null:
				fb.rotation_degrees = 36.0 - sin(t2 * 15.0) * 32.0 * settle
			if tr != null:
				tr.scale = Vector2.ONE * lerpf(2.2, 0.85, minf(1.0, t2 * 1.75))
				tr.rotation_degrees = t2 * 180.0
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_rcn_02":
			var bar: Node2D = _s2.get("bar", null)
			var by := lerpf(-390.0, 390.0, t2)
			if bar != null:
				bar.position.y = by
			for sd in _s2.get("sils", []):
				var sn: Polygon2D = sd["node"]
				if by >= float(sd["y"]) - 20.0:
					sn.modulate.a = minf(1.0, sn.modulate.a + 0.22)
			if t2 > 0.60 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_rcn_03":
			var br_out: Line2D = _s2.get("br_out", null)
			var br_in: Line2D = _s2.get("br_in", null)
			var tether: Line2D = _s2.get("tether", null)
			var lock_t := minf(1.0, t2 * 1.7)
			if br_out != null:
				br_out.scale = Vector2.ONE * lerpf(2.3, 0.88, lock_t)
				br_out.rotation_degrees = lerpf(-90.0, 45.0, lock_t)
			if br_in != null:
				br_in.scale = Vector2.ONE * lerpf(2.0, 0.72, lock_t)
				br_in.rotation_degrees = lerpf(90.0, 0.0, lock_t)
			if tether != null:
				var pts := PackedVector2Array()
				var end_x := lerpf(-680.0, 240.0, minf(1.0, t2 * 2.1))
				for k in range(18):
					var f := float(k) / 17.0
					pts.append(Vector2(lerpf(-680.0, end_x, f), sin(f * 18.0 + t2 * 40.0) * (1.0 - f * 0.6) * 28.0))
				tether.points = pts
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_emp":
			var impl: Line2D = _s2.get("impl", null)
			if t2 < 0.35:
				if impl != null:
					impl.visible = true
					impl.scale = Vector2.ONE * lerpf(1.6, 0.08, t2 / 0.35)
					impl.rotation_degrees = t2 * 180.0
			else:
				if impl != null:
					impl.visible = false
				var et := (t2 - 0.35) / 0.65
				for i in range((_s2.get("hexes", []) as Array).size()):
					var hx: Line2D = _s2["hexes"][i]
					hx.visible = true
					hx.scale = Vector2.ONE * (0.35 + et * (2.8 + float(i) * 0.45))
					hx.rotation_degrees = et * (65.0 if i % 2 == 0 else -65.0)
					hx.modulate.a = clampf(1.1 - et, 0.0, 1.0)
				for bolt in _s2.get("bolts", []):
					var b: Line2D = bolt
					var ang := _rng.randf() * TAU
					var dir := Vector2(cos(ang), sin(ang))
					var perp := Vector2(-dir.y, dir.x)
					var bpts := PackedVector2Array([Vector2.ZERO])
					for seg in range(1, 7):
						bpts.append(dir * float(seg) * 105.0 + perp * _rng.randf_range(-44.0, 44.0))
					b.points = bpts
				for g in _s2.get("glitches", []):
					var gp: Polygon2D = g
					gp.visible = (_rng.randf() > 0.30)
					gp.position.x = _rng.randf_range(-460.0, 460.0)
				if t2 > 0.52 and not _impact_fired:
					_trigger_climax_impact()

		"cutin_crd_airstrike":
			var jets: Array = _s2.get("jets", [])
			for j in range(jets.size()):
				var jn: Node2D = jets[j]
				jn.position.x = lerpf(-980.0 - float(j) * 260.0, 1120.0, t2)
				jn.position.y = lerpf(-230.0 + float(j) * 85.0, -35.0 + float(j) * 70.0, t2)
			var bombs: Array = _s2.get("bombs", [])
			for b in range(bombs.size()):
				var bn: Node2D = bombs[b]
				var bt := clampf((t2 - float(b) * 0.06) * 1.85, 0.0, 1.0)
				bn.position.y = lerpf(-450.0, 210.0, bt * bt)
				bn.visible = bt < 0.96
			var blasts: Array = _s2.get("blasts", [])
			for k in range(blasts.size()):
				var trigger_t := 0.48 + float(k) * 0.09
				if t2 >= trigger_t:
					_animate_kinetic_blast(blasts[k], clampf((t2 - trigger_t) / 0.38, 0.0, 1.0))
			if t2 > 0.56 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_ast_04":
			var slashes: Array = _s2.get("slashes", [])
			for i in range(slashes.size()):
				var st := clampf((t2 - float(i) * 0.16) * 3.2, 0.0, 1.0)
				var ln: Line2D = slashes[i]["line"]
				var a: Vector2 = slashes[i]["a"]
				var b: Vector2 = slashes[i]["b"]
				ln.points = PackedVector2Array([a, a.lerp(b, st)])
				ln.width = lerpf(28.0, 6.0, st)
			if t2 > 0.52:
				_animate_kinetic_blast(_s2.get("blast", {}), clampf((t2 - 0.52) / 0.44, 0.0, 1.0))
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_def_04":
			var plow: Polygon2D = _s2.get("plow", null)
			if plow != null:
				plow.position.y = lerpf(-340.0, 55.0, ease(minf(1.0, t2 * 2.2), 0.25))
			if t2 >= 0.44:
				var rt := (t2 - 0.44) / 0.56
				for i in range((_s2.get("rings", []) as Array).size()):
					var rg: Line2D = _s2["rings"][i]
					rg.visible = true
					rg.scale = Vector2.ONE * (0.4 + rt * (2.6 + float(i) * 0.45))
					rg.modulate.a = clampf(1.1 - rt, 0.0, 1.0)
				_animate_kinetic_blast(_s2.get("blast", {}), rt)
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_sup_04":
			var lz: Line2D = _s2.get("lz_ring", null)
			if lz != null:
				lz.scale = Vector2(1.4 + sin(t2 * 16.0) * 0.25, 0.36 + sin(t2 * 16.0) * 0.06)
			for i in range((_s2.get("pods", []) as Array).size()):
				var pod: Node2D = _s2["pods"][i]
				var pt := clampf((t2 - float(i) * 0.08) * 1.45, 0.0, 1.0)
				pod.position.y = lerpf(-440.0, 125.0, ease(pt, 0.35))
			if t2 > 0.62 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_rcn_04":
			var cells: Array = _s2.get("cells", [])
			for i in range(cells.size()):
				var sq: Polygon2D = cells[i]
				sq.scale = Vector2.ONE * (0.9 + sin(t2 * 14.0 + float(i)) * 0.08)
			if t2 > 0.45:
				var jb: Line2D = _s2.get("bolt", null)
				var jr: Line2D = _s2.get("j_ring", null)
				if jb != null:
					jb.visible = true
					var pts := PackedVector2Array([Vector2(0, -480)])
					for s in range(1, 8):
						pts.append(Vector2(_rng.randf_range(-42.0, 42.0), lerpf(-480.0, 0.0, float(s) / 7.0)))
					jb.points = pts
				if jr != null:
					jr.visible = true
					jr.scale = Vector2.ONE * lerpf(0.4, 3.2, (t2 - 0.45) / 0.55)
					jr.modulate.a = clampf(1.2 - (t2 - 0.45) * 1.6, 0.0, 1.0)
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_crd_01":
			var w: Line2D = _s2.get("wave", null)
			if w != null:
				var pts := PackedVector2Array()
				for k in range(36):
					var f := float(k) / 35.0
					pts.append(Vector2(lerpf(-760.0, 760.0, f), sin(f * 26.0 + t2 * 32.0) * (70.0 + sin(t2 * 12.0) * 45.0)))
				w.points = pts
			for i in range((_s2.get("rings", []) as Array).size()):
				var r: Line2D = _s2["rings"][i]
				var rt := fmod(t2 * 2.2 + float(i) * 0.25, 1.0)
				r.scale = Vector2.ONE * (0.3 + rt * 3.4)
				r.modulate.a = 1.0 - rt
			if t2 > 0.55 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_02":
			for pd in _s2.get("puffs", []):
				var pn: Polygon2D = pd["node"]
				var dir: Vector2 = pd["dir"]
				pn.position = dir * lerpf(80.0, 380.0, ease(t2, 0.35))
				pn.scale = Vector2.ONE * lerpf(0.45, 1.95, t2)
			if t2 > 0.50 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_03":
			var sig: Line2D = _s2.get("sig", null)
			if sig != null:
				var amp := lerpf(160.0, 0.0, clampf(t2 * 1.8, 0.0, 1.0))
				var pts := PackedVector2Array()
				for k in range(40):
					var f := float(k) / 39.0
					pts.append(Vector2(lerpf(-820.0, 820.0, f), sin(f * 45.0 + t2 * 50.0) * amp))
				sig.points = pts
			for br in _s2.get("bars", []):
				var bnode: Polygon2D = br
				bnode.visible = (_rng.randf() > 0.35)
				bnode.position.y = _rng.randf_range(-340.0, 340.0)
			if t2 > 0.55 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_04":
			var ecg: Line2D = _s2.get("ecg", null)
			if ecg != null:
				var pts := PackedVector2Array()
				for k in range(48):
					var f := float(k) / 47.0
					var x := lerpf(-820.0, 820.0, f)
					var cyc := fmod(f * 3.0 + t2 * 1.4, 1.0)
					var y := 0.0
					if cyc > 0.42 and cyc < 0.48:
						y = -175.0
					elif cyc >= 0.48 and cyc < 0.54:
						y = 95.0
					pts.append(Vector2(x, y))
				ecg.points = pts
			for cr in _s2.get("crosses", []):
				var cn: Node2D = cr
				cn.position.y -= 7.5
				cn.scale = Vector2.ONE * (0.85 + sin(t2 * 14.0) * 0.18)
			if t2 > 0.52 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_05":
			var sb: Polygon2D = _s2.get("bar", null)
			if sb != null:
				sb.position.x = lerpf(-760.0, 760.0, t2)
			for bp in _s2.get("blips", []):
				var bnode: Line2D = bp
				if sb != null and sb.position.x >= bnode.position.x - 30.0:
					bnode.visible = true
					bnode.rotation_degrees = t2 * 180.0
			if t2 > 0.60 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_08":
			for i in range((_s2.get("chevs", []) as Array).size()):
				var c: Polygon2D = _s2["chevs"][i]
				c.position.x = fmod(-720.0 + float(i) * 240.0 + t2 * 1900.0 + 900.0, 1800.0) - 900.0
			if t2 > 0.52 and not _impact_fired:
				_trigger_climax_impact()

		"cutin_crd_09":
			var slam_t := ease(minf(1.0, t2 * 1.9), 0.25)
			for pd in _s2.get("plates", []):
				var pn: Polygon2D = pd["node"]
				var tgt: Vector2 = pd["target"]
				pn.position = (tgt * 3.4).lerp(tgt, slam_t)
			if t2 >= 0.52:
				var ch: Line2D = _s2.get("core_h", null)
				if ch != null:
					ch.visible = true
					ch.scale = Vector2.ONE * lerpf(0.8, 2.4, (t2 - 0.52) / 0.48)
					ch.modulate.a = clampf(1.2 - (t2 - 0.52) * 2.0, 0.0, 1.0)
				if not _impact_fired:
					_trigger_climax_impact()

		"cutin_crd_10":
			var bars: Array = _s2.get("bars", [])
			for i in range(bars.size()):
				var bt := clampf((t2 - float(i) * 0.05) * 2.6, 0.0, 1.0)
				var bn: Polygon2D = bars[i]
				bn.scale.y = lerpf(0.08, 1.0 + float(i) * 0.06, ease(bt, 0.35))
			for bl in _s2.get("bolts", []):
				var b: Line2D = bl
				var pts := PackedVector2Array([Vector2(-460, -140)])
				for s in range(1, 7):
					pts.append(Vector2(lerpf(-460.0, 460.0, float(s) / 6.0), _rng.randf_range(-210.0, 80.0)))
				b.points = pts
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

		_:
			if t2 > 0.58 and not _impact_fired:
				_trigger_climax_impact()

func _trigger_climax_impact() -> void:
	_impact_fired = true
	_shake_amp = 28.0
	_play_climax_sfx(_canonical_key)

func _play_climax_sfx(key: String) -> void:
	if _audio_ctrl == null or not _audio_ctrl.has_method("play_named"):
		return
	var fname := "sfx_df_ping.wav"
	match key:
		"cutin_ast_02", "cutin_ast_04":
			fname = "sfx_sniper_shot.wav"
		"cutin_ast_01", "cutin_crd_airstrike", "cutin_def_04":
			fname = "sfx_mortar_fire.wav"
		"cutin_ast_03":
			fname = "sfx_flashbang.wav"
		"cutin_crd_emp", "cutin_def_01", "cutin_crd_03", "cutin_crd_10", "cutin_rcn_04":
			fname = "sfx_shield_shatter.wav"
		"cutin_def_03", "cutin_def_02", "cutin_crd_09":
			fname = "sfx_aps_intercept.wav"
		"cutin_sup_01", "cutin_crd_02":
			fname = "sfx_mine_detonate.wav"
		"cutin_sup_02", "cutin_sup_03", "cutin_sup_04", "cutin_reg_02", "cutin_cmd_cloak", "cutin_crd_04", "cutin_crd_08":
			fname = "sfx_relay_capture.wav"
	_audio_ctrl.call("play_named", fname, -1.0)

func skip_current() -> void:
	if not _is_playing:
		return
	_finish_cutin()

func _finish_cutin() -> void:
	var finished_key: String = _current_key
	_is_playing = false
	_current_key = ""
	_canonical_key = ""
	visible = false
	_root.modulate.a = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_stage()
	cutin_finished.emit(finished_key)

func _unhandled_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		skip_current()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip_current()
		get_viewport().set_input_as_handled()
