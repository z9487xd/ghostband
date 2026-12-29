class_name CutInOverlay2D
extends CanvasLayer

# 2XKO-Grade Level 3 Super Cut-In Engine for GHOSTBAND.
# Powered by hand-crafted procedural painterly 2XKO flipbooks (assets/vfx/2xko/*.png),
# GPU 3-step cel-ramp + halftone shader (vfx_2xko_cel.gdshader),
# full-screen RGB chromatic aberration + radial zoom-blur post-processing (cutin_2xko_post.gdshader),
# and true 2-frame monochrome Sakuga Impact Frames. Zero AI images. Pure ASCII.

signal cutin_finished(cutin_key: String)

const SHADER_SPEEDLINES := preload("res://shaders/comic_speedlines.gdshader")
const SHADER_HALFTONE := preload("res://shaders/comic_halftone_bg.gdshader")
const SHADER_VFX_CEL := preload("res://shaders/vfx_2xko_cel.gdshader")
const SHADER_POST := preload("res://shaders/cutin_2xko_post.gdshader")

const SUPPORTED_CUTIN_KEYS: Array[String] = [
	"cutin_cmd_scan",
	"cutin_cmd_cloak",
	"cutin_ast_01",
	"cutin_ast_02",
	"cutin_ast_03",
	"cutin_ast_04",
	"cutin_ast_05",
	"cutin_def_01",
	"cutin_def_02",
	"cutin_def_03",
	"cutin_def_04",
	"cutin_def_05",
	"cutin_sup_01",
	"cutin_sup_02",
	"cutin_sup_03",
	"cutin_sup_04",
	"cutin_sup_05",
	"cutin_reg_02",
	"cutin_rcn_01",
	"cutin_rcn_02",
	"cutin_rcn_03",
	"cutin_rcn_04",
	"cutin_rcn_05",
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

const KEY_TO_UNIT_SLUG := {
	"cutin_cmd_scan": "cmd_01",
	"cutin_cmd_cloak": "cmd_01",
	"cutin_ast_01": "ast_01",
	"cutin_ast_02": "ast_02",
	"cutin_ast_03": "ast_03",
	"cutin_ast_04": "ast_04",
	"cutin_ast_05": "ast_05",
	"cutin_def_01": "def_01",
	"cutin_def_02": "def_02",
	"cutin_def_03": "def_03",
	"cutin_def_04": "def_04",
	"cutin_def_05": "def_05",
	"cutin_sup_01": "sup_01",
	"cutin_sup_02": "sup_02",
	"cutin_sup_03": "sup_03",
	"cutin_sup_04": "sup_04",
	"cutin_sup_05": "sup_05",
	"cutin_reg_02": "reg_02",
	"cutin_rcn_01": "rcn_01",
	"cutin_rcn_02": "rcn_02",
	"cutin_rcn_03": "rcn_03",
	"cutin_rcn_04": "rcn_04",
	"cutin_rcn_05": "rcn_05",
	"cutin_support": "sup_02"
}

# Bespoke 2XKO 3-stop cel palettes: [col_main, col_shadow, col_accent]
const KEY_PALETTES := {
	"cutin_cmd_scan": [Color("#38BDF8"), Color("#0B2A4A"), Color("#F2B705")],
	"cutin_cmd_cloak": [Color("#2EC4B6"), Color("#0A2F38"), Color("#38BDF8")],
	"cutin_ast_01": [Color("#F94144"), Color("#4A0F19"), Color("#F9C74F")],
	"cutin_ast_02": [Color("#E63946"), Color("#3B0A18"), Color("#FFF6D6")],
	"cutin_ast_03": [Color("#F97316"), Color("#451A08"), Color("#38BDF8")],
	"cutin_ast_04": [Color("#F43F5E"), Color("#42091E"), Color("#F2B705")],
	"cutin_ast_05": [Color("#F43F5E"), Color("#2E0E3A"), Color("#38BDF8")],
	"cutin_def_01": [Color("#38BDF8"), Color("#0C2847"), Color("#F2B705")],
	"cutin_def_02": [Color("#818CF8"), Color("#1E1B4B"), Color("#38BDF8")],
	"cutin_def_03": [Color("#38BDF8"), Color("#0D253F"), Color("#F97316")],
	"cutin_def_04": [Color("#F97316"), Color("#4A1809"), Color("#F2B705")],
	"cutin_def_05": [Color("#38BDF8"), Color("#12224A"), Color("#F2B705")],
	"cutin_sup_01": [Color("#E63946"), Color("#3F1218"), Color("#F59E0B")],
	"cutin_sup_02": [Color("#34D399"), Color("#0A3429"), Color("#38BDF8")],
	"cutin_sup_03": [Color("#2EC4B6"), Color("#092F3B"), Color("#F2B705")],
	"cutin_sup_04": [Color("#2EC4B6"), Color("#0B2E36"), Color("#F97316")],
	"cutin_sup_05": [Color("#10B981"), Color("#092E26"), Color("#38BDF8")],
	"cutin_reg_02": [Color("#34D399"), Color("#0C352C"), Color("#FFF6D6")],
	"cutin_rcn_01": [Color("#38BDF8"), Color("#0E2942"), Color("#F59E0B")],
	"cutin_rcn_02": [Color("#22D3EE"), Color("#0B2B3F"), Color("#F43F5E")],
	"cutin_rcn_03": [Color("#EC4899"), Color("#3B0C2A"), Color("#38BDF8")],
	"cutin_rcn_04": [Color("#A855F7"), Color("#270F44"), Color("#38BDF8")],
	"cutin_rcn_05": [Color("#A855F7"), Color("#240D42"), Color("#F43F5E")],
	"cutin_crd_01": [Color("#38BDF8"), Color("#0B2442"), Color("#F2B705")],
	"cutin_crd_02": [Color("#2EC4B6"), Color("#0A2C34"), Color("#38BDF8")],
	"cutin_crd_03": [Color("#A855F7"), Color("#2A0B3B"), Color("#F43F5E")],
	"cutin_crd_04": [Color("#38BDF8"), Color("#0D1E45"), Color("#F2B705")],
	"cutin_crd_05": [Color("#A855F7"), Color("#1F0D3D"), Color("#38BDF8")],
	"cutin_crd_emp": [Color("#E63946"), Color("#3B0A16"), Color("#F2B705")],
	"cutin_crd_airstrike": [Color("#F94144"), Color("#420D18"), Color("#F9C74F")],
	"cutin_crd_08": [Color("#F59E0B"), Color("#422008"), Color("#38BDF8")],
	"cutin_crd_09": [Color("#F59E0B"), Color("#4A140B"), Color("#38BDF8")],
	"cutin_crd_10": [Color("#34D399"), Color("#0A3327"), Color("#F2B705")],
	"cutin_support": [Color("#34D399"), Color("#0A3429"), Color("#38BDF8")]
}

# Maps each Cut-In to its tailored 2XKO multi-layer Ultimate choreography archetype
const KEY_ARCHETYPE := {
	"cutin_ast_04": "SLASH_BARRAGE",
	"cutin_def_04": "SLASH_BARRAGE",
	"cutin_crd_09": "ORBITAL_LANCE",
	"cutin_ast_02": "ORBITAL_LANCE",
	"cutin_rcn_05": "ORBITAL_LANCE",
	"cutin_crd_airstrike": "CARPET_CATACLYSM",
	"cutin_ast_01": "CARPET_CATACLYSM",
	"cutin_ast_03": "CARPET_CATACLYSM",
	"cutin_sup_01": "CARPET_CATACLYSM",
	"cutin_sup_03": "MOBILITY_RUSH",
	"cutin_sup_04": "MOBILITY_RUSH",
	"cutin_crd_04": "CHRONO_VORTEX",
	"cutin_crd_05": "CHRONO_VORTEX",
	"cutin_crd_08": "CHRONO_VORTEX",
	"cutin_def_05": "CHRONO_VORTEX",
	"cutin_ast_05": "CHRONO_VORTEX",
	"cutin_crd_03": "EMP_SHATTER",
	"cutin_crd_emp": "EMP_SHATTER",
	"cutin_def_02": "EMP_SHATTER",
	"cutin_rcn_04": "EMP_SHATTER",
	"cutin_def_01": "FORTRESS_AEGIS",
	"cutin_def_03": "FORTRESS_AEGIS",
	"cutin_crd_02": "FORTRESS_AEGIS",
	"cutin_crd_10": "FORTRESS_AEGIS",
	"cutin_sup_02": "FORTRESS_AEGIS",
	"cutin_sup_05": "FORTRESS_AEGIS",
	"cutin_reg_02": "FORTRESS_AEGIS",
	"cutin_cmd_cloak": "FORTRESS_AEGIS",
	"cutin_support": "FORTRESS_AEGIS",
	"cutin_cmd_scan": "OMNISCAN_LOCK",
	"cutin_crd_01": "OMNISCAN_LOCK",
	"cutin_rcn_01": "OMNISCAN_LOCK",
	"cutin_rcn_02": "OMNISCAN_LOCK",
	"cutin_rcn_03": "OMNISCAN_LOCK"
}

const VFX_PATHS := {
	"slash": "res://assets/vfx/2xko/vfx_2xko_slash.png",
	"explosion": "res://assets/vfx/2xko/vfx_2xko_explosion.png",
	"beam": "res://assets/vfx/2xko/vfx_2xko_beam.png",
	"emp": "res://assets/vfx/2xko/vfx_2xko_emp.png",
	"radar": "res://assets/vfx/2xko/vfx_2xko_radar.png",
	"shield": "res://assets/vfx/2xko/vfx_2xko_shield.png",
	"vortex": "res://assets/vfx/2xko/vfx_2xko_vortex.png",
	"impact": "res://assets/vfx/2xko/vfx_2xko_impact_frames.png"
}

var _vfx_cache: Dictionary = {}

var _root: Control
var _bg_rect: ColorRect
var _speed_rect: ColorRect
var _stage_holder: Control
var _stage_world: Node2D
var _act0_layer: Node2D
var _act1_layer: Node2D
var _act2_layer: Node2D
var _impact_plate: Sprite2D
var _act3_wipe_vfx: Sprite2D
var _act3_shutter: Polygon2D
var _post_rect: ColorRect
var _bar_top: ColorRect
var _bar_bot: ColorRect
var _bar_top_line: ColorRect
var _bar_bot_line: ColorRect
var _title_panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _skip_label: Label
var _font_bold: Font = null
var _audio_ctrl: Node = null

var _enabled: bool = true
var _is_playing: bool = false
var _fast_mode: bool = false
var _current_key: String = ""
var _canonical_key: String = ""
var _owner_id: int = 0
var _col_main: Color = Color("#4CC9F0")
var _col_shadow: Color = Color("#0D2542")
var _col_accent: Color = Color("#F2B705")
var _archetype: String = "SLASH_BARRAGE"

var _elapsed: float = 0.0
var _duration: float = 2.45
var _phase_cut_done: bool = false
var _act1_impact_fired: bool = false
var _impact_fired: bool = false
var _shake_amp: float = 0.0
var _aberration_amp: float = 0.0
var _zoom_blur_amp: float = 0.0
var _impact_plate_timer: float = 0.0
var _impact_plate_idx: int = 0
var _last_capture_p: float = -1.0

var _s0: Dictionary = {}
var _s1: Dictionary = {}
var _s2: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 30
	_rng.randomize()
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_bold = load("res://assets/fonts/msjhbd.ttc") as Font
	_preload_vfx()
	_build_shell()
	visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _preload_vfx() -> void:
	for k in VFX_PATHS.keys():
		var p: String = str(VFX_PATHS[k])
		if ResourceLoader.exists(p):
			_vfx_cache[k] = load(p) as Texture2D


func set_audio_controller(ctrl: Node) -> void:
	_audio_ctrl = ctrl


func _make_cel_mat(c_main: Color, c_shadow: Color, c_accent: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_VFX_CEL
	mat.set_shader_parameter("col_core", Color("#FFF9EA"))
	mat.set_shader_parameter("col_main", c_main)
	mat.set_shader_parameter("col_shadow", c_shadow)
	mat.set_shader_parameter("col_accent", c_accent)
	mat.set_shader_parameter("col_ink", Color("#06080E"))
	mat.set_shader_parameter("halftone_scale", 8.0)
	mat.set_shader_parameter("flash_white", 0.0)
	mat.set_shader_parameter("alpha_mult", 1.0)
	return mat


func _spawn_flipbook(parent: Node2D, vfx_name: String, c_main: Color, c_shadow: Color, c_accent: Color, scale_v: Vector2 = Vector2.ONE, pos: Vector2 = Vector2.ZERO, rot_deg: float = 0.0) -> Sprite2D:
	var sp := Sprite2D.new()
	var tex: Texture2D = _vfx_cache.get(vfx_name, null)
	if tex != null:
		sp.texture = tex
	sp.hframes = 4
	sp.vframes = 2
	sp.frame = 0
	sp.centered = true
	sp.position = pos
	sp.scale = scale_v
	sp.rotation_degrees = rot_deg
	sp.material = _make_cel_mat(c_main, c_shadow, c_accent)
	parent.add_child(sp)
	return sp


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
	bg_mat.set_shader_parameter("bg_color", Color(0.028, 0.040, 0.068, 0.98))
	bg_mat.set_shader_parameter("dot_color", Color(0.18, 0.77, 0.71, 0.12))
	_bg_rect.material = bg_mat
	_root.add_child(_bg_rect)

	_speed_rect = ColorRect.new()
	_speed_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp_mat := ShaderMaterial.new()
	sp_mat.shader = SHADER_SPEEDLINES
	sp_mat.set_shader_parameter("mode", 1.0)
	sp_mat.set_shader_parameter("line_color", Color(0.30, 0.85, 0.92, 0.22))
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

	_act0_layer = Node2D.new()
	_act0_layer.name = "Act0SuperFlash"
	_stage_world.add_child(_act0_layer)

	_act1_layer = Node2D.new()
	_act1_layer.name = "Act1HeroStrike"
	_stage_world.add_child(_act1_layer)

	_act2_layer = Node2D.new()
	_act2_layer.name = "Act2UltimateClimax"
	_stage_world.add_child(_act2_layer)

	# Full-screen True 2XKO Monochrome Sakuga Impact Frame Plate!
	_impact_plate = Sprite2D.new()
	var imp_tex: Texture2D = _vfx_cache.get("impact", null)
	if imp_tex != null:
		_impact_plate.texture = imp_tex
	_impact_plate.hframes = 2
	_impact_plate.vframes = 2
	_impact_plate.frame = 0
	_impact_plate.scale = Vector2(2.35, 2.35)
	_impact_plate.visible = false
	_impact_plate.z_index = 18
	_stage_world.add_child(_impact_plate)

	# Act 3 Painterly Slash Wipe + Armored Shutter
	_act3_wipe_vfx = _spawn_flipbook(_stage_world, "slash", Color("#F43F5E"), Color("#180A18"), Color("#FFF6D6"), Vector2(4.2, 3.2), Vector2.ZERO, -18.0)
	_act3_wipe_vfx.visible = false
	_act3_wipe_vfx.z_index = 24

	_act3_shutter = Polygon2D.new()
	_act3_shutter.color = Color("#06080E")
	_act3_shutter.visible = false
	_act3_shutter.z_index = 22
	_stage_world.add_child(_act3_shutter)

	# Full-Screen GPU Chromatic Aberration + Radial Zoom-Blur + Vignette Post-Process!
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_rect.z_index = 35
	var pmat := ShaderMaterial.new()
	pmat.shader = SHADER_POST
	pmat.set_shader_parameter("aberration", 0.0)
	pmat.set_shader_parameter("zoom_blur", 0.0)
	pmat.set_shader_parameter("invert_mix", 0.0)
	pmat.set_shader_parameter("vignette", 0.34)
	_post_rect.material = pmat
	_root.add_child(_post_rect)

	# Cinema Letterbox Bars (above post-process so edges stay razor-crisp!)
	_bar_top = ColorRect.new()
	_bar_top.color = Color("#05070C")
	_bar_top.anchor_left = 0.0
	_bar_top.anchor_right = 1.0
	_bar_top.anchor_top = 0.0
	_bar_top.anchor_bottom = 0.0
	_bar_top.offset_bottom = 62
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_top.z_index = 60
	_root.add_child(_bar_top)

	_bar_top_line = ColorRect.new()
	_bar_top_line.color = View2DContracts.COL_P1_MAIN
	_bar_top_line.anchor_left = 0.0
	_bar_top_line.anchor_right = 1.0
	_bar_top_line.anchor_top = 1.0
	_bar_top_line.anchor_bottom = 1.0
	_bar_top_line.offset_top = -3
	_bar_top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_top.add_child(_bar_top_line)

	_bar_bot = ColorRect.new()
	_bar_bot.color = Color("#05070C")
	_bar_bot.anchor_left = 0.0
	_bar_bot.anchor_right = 1.0
	_bar_bot.anchor_top = 1.0
	_bar_bot.anchor_bottom = 1.0
	_bar_bot.offset_top = -62
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bot.z_index = 60
	_root.add_child(_bar_bot)

	_bar_bot_line = ColorRect.new()
	_bar_bot_line.color = View2DContracts.COL_P1_MAIN
	_bar_bot_line.anchor_left = 0.0
	_bar_bot_line.anchor_right = 1.0
	_bar_bot_line.anchor_top = 0.0
	_bar_bot_line.anchor_bottom = 0.0
	_bar_bot_line.offset_bottom = 3
	_bar_bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bot.add_child(_bar_bot_line)

	# 2XKO Bold Slanted Fighting-Game Super Title Card (bottom-left)
	_title_panel = PanelContainer.new()
	_title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_panel.anchor_left = 0.0
	_title_panel.anchor_right = 0.0
	_title_panel.anchor_top = 1.0
	_title_panel.anchor_bottom = 1.0
	_title_panel.offset_left = 46
	_title_panel.offset_right = 700
	_title_panel.offset_top = -184
	_title_panel.offset_bottom = -52
	_title_panel.rotation_degrees = -3.0
	_title_panel.z_index = 65
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.030, 0.042, 0.068, 0.96)
	sb.border_color = View2DContracts.COL_P1_MAIN
	sb.set_border_width_all(4)
	sb.border_width_left = 18
	sb.skew = Vector2(-0.14, 0.0)
	sb.set_content_margin_all(12)
	_title_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_title_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_title_panel.add_child(vbox)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 19)
	_subtitle_label.add_theme_color_override("font_color", View2DContracts.COL_P1_MAIN)
	_subtitle_label.add_theme_color_override("font_outline_color", Color("#05070C"))
	_subtitle_label.add_theme_constant_override("outline_size", 5)
	if _font_bold != null:
		_subtitle_label.add_theme_font_override("font", _font_bold)
	vbox.add_child(_subtitle_label)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 44)
	_title_label.add_theme_color_override("font_color", Color("#FFF9EA"))
	_title_label.add_theme_color_override("font_outline_color", Color("#05070C"))
	_title_label.add_theme_constant_override("outline_size", 10)
	if _font_bold != null:
		_title_label.add_theme_font_override("font", _font_bold)
	vbox.add_child(_title_label)

	_skip_label = Label.new()
	_skip_label.anchor_left = 1.0
	_skip_label.anchor_right = 1.0
	_skip_label.anchor_top = 1.0
	_skip_label.anchor_bottom = 1.0
	_skip_label.offset_left = -280
	_skip_label.offset_right = -26
	_skip_label.offset_top = -42
	_skip_label.offset_bottom = -14
	_skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_label.add_theme_font_size_override("font_size", 15)
	_skip_label.add_theme_color_override("font_color", Color("#E2E8F0"))
	_skip_label.z_index = 65
	if _font_bold != null:
		_skip_label.add_theme_font_override("font", _font_bold)
	_skip_label.text = "[SPACE / CLICK]"
	_root.add_child(_skip_label)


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
	_last_capture_p = -1.0
	visible = false
	if _root != null:
		_root.modulate.a = 1.0
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clear_stage()


func _clear_stage() -> void:
	for layer_node in [_act0_layer, _act1_layer, _act2_layer]:
		if layer_node != null:
			for ch in layer_node.get_children():
				layer_node.remove_child(ch)
				ch.queue_free()
	if _impact_plate != null:
		_impact_plate.visible = false
	if _act3_wipe_vfx != null:
		_act3_wipe_vfx.visible = false
	if _act3_shutter != null:
		_act3_shutter.visible = false
	_s0.clear()
	_s1.clear()
	_s2.clear()


func play_cutin(cutin_key: String, owner_id: int, title_zh: String, subtitle_zh: String) -> void:
	if not _enabled:
		return
	_clear_stage()
	_current_key = cutin_key
	_canonical_key = "cutin_sup_02" if cutin_key == "cutin_support" else cutin_key
	_owner_id = owner_id
	var pal: Array = KEY_PALETTES.get(_canonical_key, [Color("#38BDF8"), Color("#0B2A4A"), Color("#F2B705")])
	_col_main = pal[0]
	_col_shadow = pal[1]
	_col_accent = pal[2]
	_archetype = str(KEY_ARCHETYPE.get(_canonical_key, "SLASH_BARRAGE"))

	_is_playing = true
	_elapsed = 0.0
	_duration = 1.15 if _fast_mode else 2.45
	_phase_cut_done = false
	_act1_impact_fired = false
	_impact_fired = false
	_shake_amp = 14.0
	_aberration_amp = 0.016
	_zoom_blur_amp = 0.012
	_impact_plate_timer = 0.0
	_last_capture_p = -1.0
	visible = true
	_root.modulate.a = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_STOP

	var team_col: Color = View2DContracts.COL_P1_MAIN if owner_id == 0 else View2DContracts.COL_P2_MAIN
	var bg_mat := _bg_rect.material as ShaderMaterial
	if bg_mat != null:
		bg_mat.set_shader_parameter("bg_color", Color(_col_shadow.r * 0.28, _col_shadow.g * 0.28, _col_shadow.b * 0.34, 0.98))
		bg_mat.set_shader_parameter("dot_color", Color(_col_main.r, _col_main.g, _col_main.b, 0.14))

	if _bar_top_line != null:
		_bar_top_line.color = _col_main
	if _bar_bot_line != null:
		_bar_bot_line.color = _col_accent
	if _act3_wipe_vfx != null:
		_act3_wipe_vfx.material = _make_cel_mat(_col_main, _col_shadow, _col_accent)

	var sb := _title_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = _col_main
	_title_label.text = title_zh
	_title_label.add_theme_color_override("font_color", Color("#FFF9EA"))
	_subtitle_label.text = subtitle_zh
	_subtitle_label.add_theme_color_override("font_color", _col_accent if team_col == _col_main else team_col)

	_build_act0_super_flash(_canonical_key, owner_id)
	_build_act1_hero_strike(_canonical_key, owner_id)
	_build_act2_2xko_climax(_canonical_key, owner_id)
	_act0_layer.visible = true
	_act1_layer.visible = false
	_act2_layer.visible = false


# ============================================================================
# ASSET LOADERS
# ============================================================================

func _load_unit_tex(slug: String, owner_id: int) -> Texture2D:
	if slug.is_empty():
		return null
	var team := "p1" if owner_id == 0 else "p2"
	var p := "res://assets/sprites/units/unit_%s_%s.png" % [slug, team]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _load_unit_sheet_tex(slug: String, owner_id: int) -> Texture2D:
	if slug.is_empty():
		return null
	var team := "p1" if owner_id == 0 else "p2"
	var p := "res://assets/sprites/units/sheet_%s_%s.png" % [slug, team]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _load_portrait_tex(slug: String) -> Texture2D:
	if slug.is_empty():
		return null
	var p := "res://assets/sprites/portraits/portrait_%s.png" % slug
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _load_card_art_tex(key: String) -> Texture2D:
	var slug := ""
	match key:
		"cutin_crd_01": slug = "crd_01"
		"cutin_crd_02": slug = "crd_02"
		"cutin_crd_03": slug = "crd_03"
		"cutin_crd_04": slug = "crd_04"
		"cutin_crd_05": slug = "crd_05"
		"cutin_crd_emp": slug = "crd_06"
		"cutin_crd_airstrike": slug = "crd_07"
		"cutin_crd_08": slug = "crd_08"
		"cutin_crd_09": slug = "crd_09"
		"cutin_crd_10": slug = "crd_10"
	if slug.is_empty():
		return null
	var p := "res://assets/ui/card_art_%s.png" % slug
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _make_inked_poly(parent: Node2D, pts: PackedVector2Array, fill_col: Color, ink_w: float = 5.0, ink_col: Color = Color("#06080E")) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = fill_col
	parent.add_child(p)
	if ink_w > 0.0:
		var l := Line2D.new()
		l.points = pts
		l.closed = true
		l.width = ink_w
		l.default_color = ink_col
		p.add_child(l)
	return p


# ============================================================================
# ACT 0: 2XKO LEVEL-3 SUPER FLASH & GRAFFITI PORTRAIT CUT
# ============================================================================

func _build_act0_super_flash(key: String, owner_id: int) -> void:
	var ribbon := Node2D.new()
	_act0_layer.add_child(ribbon)

	# Bold slanted dark-ink graffiti strip + vibrant dual accent wedges
	_make_inked_poly(ribbon, PackedVector2Array([
		Vector2(-1150, -112), Vector2(1150, -198), Vector2(1150, 112), Vector2(-1150, 198)
	]), Color(0.025, 0.035, 0.055, 0.96), 8.0, _col_main)
	_make_inked_poly(ribbon, PackedVector2Array([
		Vector2(-1150, -96), Vector2(1150, -182), Vector2(1150, -144), Vector2(-1150, -58)
	]), _col_main, 0.0)
	_make_inked_poly(ribbon, PackedVector2Array([
		Vector2(-1150, 134), Vector2(1150, 48), Vector2(1150, 76), Vector2(-1150, 162)
	]), _col_accent, 0.0)

	# Explosive painterly 2XKO burst behind the portrait!
	var bg_vfx_kind := "radar" if _archetype == "OMNISCAN_LOCK" else ("emp" if _archetype in ["EMP_SHATTER", "CHRONO_VORTEX"] else "slash")
	var bg_vfx := _spawn_flipbook(ribbon, bg_vfx_kind, _col_main, _col_shadow, _col_accent, Vector2(2.4, 2.4), Vector2(40, -10), -12.0)

	# Oversized framed Hero Portrait / Card Art + Chromatic RGB Echo!
	var card_holder := Node2D.new()
	card_holder.position = Vector2(-640, -12)
	ribbon.add_child(card_holder)
	_make_inked_poly(card_holder, PackedVector2Array([
		Vector2(-156, -156), Vector2(174, -156), Vector2(156, 156), Vector2(-174, 156)
	]), Color("#06080E"), 8.0, Color("#FFF9EA"))

	var slug := str(KEY_TO_UNIT_SLUG.get(key, ""))
	var ptex := _load_portrait_tex(slug) if not slug.is_empty() else _load_card_art_tex(key)
	if ptex == null:
		ptex = _load_unit_tex(slug, owner_id)
	var ghost_p: Sprite2D = null
	if ptex != null:
		var sz := ptex.get_size()
		var sc := 284.0 / maxf(1.0, maxf(sz.x, sz.y))
		ghost_p = Sprite2D.new()
		ghost_p.texture = ptex
		ghost_p.scale = Vector2(sc * 1.06, sc * 1.06)
		ghost_p.position = Vector2(-24, 6)
		ghost_p.modulate = Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.55)
		card_holder.add_child(ghost_p)

		var main_p := Sprite2D.new()
		main_p.texture = ptex
		main_p.scale = Vector2(sc, sc)
		card_holder.add_child(main_p)

	_s0 = {"ribbon": ribbon, "card": card_holder, "ghost": ghost_p, "vfx": bg_vfx}


func _animate_act0(t0: float) -> void:
	var ribbon: Node2D = _s0.get("ribbon", null)
	var card: Node2D = _s0.get("card", null)
	var ghost: Sprite2D = _s0.get("ghost", null)
	var vfx: Sprite2D = _s0.get("vfx", null)
	if ribbon == null:
		return
	var e := 1.0 - pow(1.0 - clampf(t0, 0.0, 1.0), 3.0)
	ribbon.scale.y = lerpf(0.06, 1.0, minf(1.0, t0 * 4.5))
	if card != null:
		card.position.x = lerpf(-680.0, 30.0, e)
		card.rotation_degrees = lerpf(-14.0, -3.0, e)
		card.scale = Vector2.ONE * lerpf(1.22, 1.0, e)
	if ghost != null:
		ghost.position.x = lerpf(-58.0, -14.0, e)
	if vfx != null:
		vfx.frame = clampi(int(t0 * 6.0), 0, 7)
		vfx.scale = Vector2.ONE * lerpf(1.6, 2.75, e)


# ============================================================================
# ACT 1: REAL ANIMATED HERO STRIKE + LIVE 2XKO PAINTERLY FLIPBOOK VFX
# ============================================================================

func _build_act1_hero_strike(key: String, owner_id: int) -> void:
	# Skewed Cold War ink speed runway with bold leading edge
	_make_inked_poly(_act1_layer, PackedVector2Array([
		Vector2(-1150, -165), Vector2(1150, -285), Vector2(1150, 175), Vector2(-1150, 295)
	]), Color(_col_shadow.r * 0.42, _col_shadow.g * 0.42, _col_shadow.b * 0.48, 0.92), 7.0)
	var top_l := Line2D.new()
	top_l.width = 7.0
	top_l.default_color = Color("#FFF9EA")
	top_l.points = PackedVector2Array([Vector2(-1150, -165), Vector2(1150, -285)])
	_act1_layer.add_child(top_l)
	var bot_l := Line2D.new()
	bot_l.width = 10.0
	bot_l.default_color = _col_main
	bot_l.points = PackedVector2Array([Vector2(-1150, 295), Vector2(1150, 175)])
	_act1_layer.add_child(bot_l)

	# Background charge/energy vortex behind hero!
	var aura_kind := "vortex" if _archetype == "CHRONO_VORTEX" else ("radar" if _archetype == "OMNISCAN_LOCK" else "emp")
	var aura_vfx := _spawn_flipbook(_act1_layer, aura_kind, _col_main, _col_shadow, _col_accent, Vector2(1.9, 1.9), Vector2(-40, 20), 0.0)
	aura_vfx.visible = false

	var rig := Node2D.new()
	rig.position = Vector2(-460, 26)
	_act1_layer.add_child(rig)

	var slug := str(KEY_TO_UNIT_SLUG.get(key, ""))
	var sheet_tex := _load_unit_sheet_tex(slug, owner_id)
	var tex := sheet_tex if sheet_tex != null else _load_unit_tex(slug, owner_id)
	var uses_sheet := (sheet_tex != null)

	var ghost_a: Sprite2D = null
	var ghost_b: Sprite2D = null
	var unit_sp: Sprite2D = null

	if tex != null:
		# Dual chromatic speed afterimages (signature 2XKO tag-fighter feel!)
		ghost_a = Sprite2D.new()
		ghost_a.texture = tex
		if uses_sheet:
			ghost_a.hframes = 4
			ghost_a.vframes = 4
			ghost_a.frame = 4
		ghost_a.scale = Vector2(1.62, 1.62)
		ghost_a.position = Vector2(-130, 0)
		ghost_a.modulate = Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.45)
		rig.add_child(ghost_a)

		ghost_b = Sprite2D.new()
		ghost_b.texture = tex
		if uses_sheet:
			ghost_b.hframes = 4
			ghost_b.vframes = 4
			ghost_b.frame = 6
		ghost_b.scale = Vector2(1.62, 1.62)
		ghost_b.position = Vector2(-65, 0)
		ghost_b.modulate = Color(_col_main.r, _col_main.g, _col_main.b, 0.58)
		rig.add_child(ghost_b)

		unit_sp = Sprite2D.new()
		unit_sp.texture = tex
		if uses_sheet:
			unit_sp.hframes = 4
			unit_sp.vframes = 4
			unit_sp.frame = 4
		unit_sp.scale = Vector2(1.62, 1.62)
		rig.add_child(unit_sp)
	else:
		# Global Tactical Card: giant angled glowing tactical card slamming onto stage!
		var ctex := _load_card_art_tex(key)
		if ctex != null:
			unit_sp = Sprite2D.new()
			unit_sp.texture = ctex
			unit_sp.scale = Vector2(1.75, 1.75)
			rig.add_child(unit_sp)

	# Foreground Strike 2XKO Painterly Flipbook unleashed at frame 9!
	var strike_kind := "slash"
	if _archetype == "ORBITAL_LANCE":
		strike_kind = "beam"
	elif _archetype == "CARPET_CATACLYSM":
		strike_kind = "explosion"
	elif _archetype == "EMP_SHATTER":
		strike_kind = "emp"
	elif _archetype == "FORTRESS_AEGIS":
		strike_kind = "shield"
	elif _archetype == "OMNISCAN_LOCK":
		strike_kind = "radar"
	elif _archetype == "CHRONO_VORTEX":
		strike_kind = "vortex"

	var strike_rot := 90.0 if strike_kind == "beam" else -16.0
	var strike_vfx := _spawn_flipbook(rig, strike_kind, _col_main, _col_shadow, _col_accent, Vector2(1.85, 1.85), Vector2(115, -18), strike_rot)
	strike_vfx.visible = false

	_s1 = {"rig": rig, "unit": unit_sp, "ga": ghost_a, "gb": ghost_b, "uses_sheet": uses_sheet, "aura": aura_vfx, "strike": strike_vfx}


func _animate_act1(t1: float) -> void:
	var rig: Node2D = _s1.get("rig", null)
	var unit_sp: Sprite2D = _s1.get("unit", null)
	var ga: Sprite2D = _s1.get("ga", null)
	var gb: Sprite2D = _s1.get("gb", null)
	var aura: Sprite2D = _s1.get("aura", null)
	var strike: Sprite2D = _s1.get("strike", null)
	var uses_sheet: bool = bool(_s1.get("uses_sheet", false))
	if rig == null:
		return

	var e := 1.0 - pow(1.0 - clampf(t1, 0.0, 1.0), 3.0)
	var lunge_x := lerpf(-480.0, -30.0, e)
	if t1 >= 0.50:
		lunge_x += ease(minf(1.0, (t1 - 0.50) * 3.5), 0.25) * 110.0
	var jump_y := -sin(clampf(t1, 0.0, 1.0) * PI) * (115.0 if _canonical_key in ["cutin_sup_03", "cutin_ast_04"] else 24.0)
	rig.position = Vector2(lunge_x, 30.0 + jump_y)

	# Drive REAL 4x4 animated unit sprite frames!
	if uses_sheet and unit_sp != null:
		var f := 4
		if t1 < 0.14:
			f = 4
		elif t1 < 0.28:
			f = 6
		elif t1 < 0.50:
			f = 8  # ACTION Windup anticipation
		elif t1 < 0.78:
			f = 9  # ACTION Explosive active strike + smear!
		elif t1 < 0.90:
			f = 10 # Follow-through
		else:
			f = 11 # Recovery
		unit_sp.frame = f
		if ga != null:
			ga.frame = maxi(4, f - 2) if f >= 8 else 4
		if gb != null:
			gb.frame = maxi(4, f - 1) if f >= 8 else 6

	if unit_sp != null:
		if not uses_sheet:
			unit_sp.rotation_degrees = lerpf(-18.0, 4.0, e)
			unit_sp.scale = Vector2.ONE * lerpf(1.35, 1.95, e)
		else:
			var punch := 1.0 + (0.16 if (t1 >= 0.50 and t1 < 0.68) else 0.0)
			unit_sp.scale = Vector2(1.62 * punch, 1.62 / sqrt(punch))

	if ga != null:
		ga.position.x = lerpf(-175.0, -24.0, e)
	if gb != null:
		gb.position.x = lerpf(-95.0, -12.0, e)

	# Anticipation aura flipbook (0.18..0.55)
	if aura != null:
		if t1 >= 0.18 and t1 < 0.62:
			var au := (t1 - 0.18) / 0.44
			aura.visible = true
			aura.position = rig.position + Vector2(-10, -10)
			aura.frame = clampi(int(au * 7.99), 0, 7)
			aura.scale = Vector2.ONE * lerpf(2.3, 0.85, au)
		else:
			aura.visible = false

	# Active strike 2XKO flipbook (0.48..1.00) + True 1-frame Impact Plate at t1=0.52!
	if strike != null:
		if t1 >= 0.48:
			var su := clampf((t1 - 0.48) / 0.52, 0.0, 1.0)
			strike.visible = true
			strike.frame = clampi(int(su * 7.99), 0, 7)
			strike.scale = Vector2.ONE * lerpf(1.55, 2.45, ease(su, 0.35))
		else:
			strike.visible = false

	if t1 >= 0.52 and not _act1_impact_fired:
		_act1_impact_fired = true
		_trigger_impact_hit(20.0, 0.018, 0.014, 0.055, 0)


# ============================================================================
# ACT 2: FULL-SCREEN MULTI-LAYER 2XKO ULTIMATE CLIMAX COMPOSITIONS
# ============================================================================

func _build_act2_2xko_climax(key: String, owner_id: int) -> void:
	var layers: Array = []

	match _archetype:
		"SLASH_BARRAGE":
			# Triple massive staggered 2XKO Yasuo/Darius dry-brush ink crescents + central Yutapon detonation!
			var s1 := _spawn_flipbook(_act2_layer, "slash", _col_main, _col_shadow, _col_accent, Vector2(2.6, 2.0), Vector2(-110, -55), -26.0)
			var s2 := _spawn_flipbook(_act2_layer, "slash", _col_accent, _col_shadow, Color("#FFF9EA"), Vector2(2.7, 2.1), Vector2(95, 35), 148.0)
			var s3 := _spawn_flipbook(_act2_layer, "slash", _col_main, Color("#0A1828"), Color("#38BDF8"), Vector2(3.1, 2.3), Vector2(0, -10), 12.0)
			var exp := _spawn_flipbook(_act2_layer, "explosion", _col_main, _col_shadow, _col_accent, Vector2(2.5, 2.5), Vector2.ZERO, 0.0)
			for n in [s1, s2, s3, exp]:
				n.visible = false
			layers = [
				{"node": s1, "t0": 0.00, "t1": 0.52, "s0": Vector2(1.8, 1.4), "s1": Vector2(3.0, 2.3)},
				{"node": s2, "t0": 0.16, "t1": 0.68, "s0": Vector2(1.9, 1.5), "s1": Vector2(3.1, 2.4)},
				{"node": s3, "t0": 0.34, "t1": 0.86, "s0": Vector2(2.1, 1.6), "s1": Vector2(3.4, 2.6)},
				{"node": exp, "t0": 0.48, "t1": 1.00, "s0": Vector2(1.1, 1.1), "s1": Vector2(2.9, 2.9)}
			]

		"ORBITAL_LANCE":
			# Target reticle lock -> towering superheated helical plasma lance -> volcanic Yutapon detonation!
			var is_horiz := (key == "cutin_ast_02" or key == "cutin_rcn_05")
			var rad := _spawn_flipbook(_act2_layer, "radar", _col_accent, _col_shadow, _col_main, Vector2(2.2, 2.2), Vector2(0, 80 if not is_horiz else 0), 0.0)
			var beam := _spawn_flipbook(_act2_layer, "beam", _col_main, _col_shadow, _col_accent, Vector2(2.2, 2.6), Vector2.ZERO, 90.0 if is_horiz else 0.0)
			var exp := _spawn_flipbook(_act2_layer, "explosion", _col_main, _col_shadow, _col_accent, Vector2(2.8, 2.8), Vector2(0, 110 if not is_horiz else 0), 0.0)
			var emp := _spawn_flipbook(_act2_layer, "emp", _col_accent, _col_shadow, Color("#FFF9EA"), Vector2(2.4, 2.4), Vector2(0, 85 if not is_horiz else 0), 18.0)
			for n in [rad, beam, exp, emp]:
				n.visible = false
			layers = [
				{"node": rad, "t0": 0.00, "t1": 0.56, "s0": Vector2(3.0, 3.0), "s1": Vector2(1.4, 1.4)},
				{"node": beam, "t0": 0.28, "t1": 0.94, "s0": Vector2(1.4, 2.8), "s1": Vector2(2.7, 3.0)},
				{"node": emp, "t0": 0.44, "t1": 0.95, "s0": Vector2(1.2, 1.2), "s1": Vector2(2.9, 2.9)},
				{"node": exp, "t0": 0.46, "t1": 1.00, "s0": Vector2(1.3, 1.3), "s1": Vector2(3.2, 3.2)}
			]

		"CARPET_CATACLYSM":
			# Diagonal bombardment beam streaks -> 4 cascading cel-shaded Yutapon fireballs!
			var b1 := _spawn_flipbook(_act2_layer, "beam", _col_accent, _col_shadow, _col_main, Vector2(1.2, 2.8), Vector2(-240, -60), 28.0)
			var b2 := _spawn_flipbook(_act2_layer, "beam", _col_accent, _col_shadow, _col_main, Vector2(1.2, 2.8), Vector2(210, -40), 28.0)
			var e1 := _spawn_flipbook(_act2_layer, "explosion", _col_main, _col_shadow, _col_accent, Vector2(2.1, 2.1), Vector2(-310, 75), -10.0)
			var e2 := _spawn_flipbook(_act2_layer, "explosion", _col_main, _col_shadow, _col_accent, Vector2(2.3, 2.3), Vector2(290, 55), 14.0)
			var e3 := _spawn_flipbook(_act2_layer, "explosion", _col_main, _col_shadow, _col_accent, Vector2(3.0, 3.0), Vector2(0, 15), 0.0)
			for n in [b1, b2, e1, e2, e3]:
				n.visible = false
			layers = [
				{"node": b1, "t0": 0.00, "t1": 0.45, "s0": Vector2(0.9, 2.5), "s1": Vector2(1.3, 2.9)},
				{"node": b2, "t0": 0.12, "t1": 0.56, "s0": Vector2(0.9, 2.5), "s1": Vector2(1.3, 2.9)},
				{"node": e1, "t0": 0.22, "t1": 0.80, "s0": Vector2(1.1, 1.1), "s1": Vector2(2.4, 2.4)},
				{"node": e2, "t0": 0.34, "t1": 0.90, "s0": Vector2(1.2, 1.2), "s1": Vector2(2.6, 2.6)},
				{"node": e3, "t0": 0.48, "t1": 1.00, "s0": Vector2(1.4, 1.4), "s1": Vector2(3.3, 3.3)}
			]

		"MOBILITY_RUSH":
			# SUP-03 / SUP-04: Holographic 5x5 tactical grid + twin kinetic grapple dry-brush wind slashes + real airborne hero dive!
			var grid := _spawn_flipbook(_act2_layer, "radar", _col_main, _col_shadow, _col_accent, Vector2(2.8, 1.4), Vector2(0, 95), 0.0)
			var sw1 := _spawn_flipbook(_act2_layer, "slash", _col_main, _col_shadow, _col_accent, Vector2(3.2, 1.9), Vector2(-60, -35), -14.0)
			var sw2 := _spawn_flipbook(_act2_layer, "slash", _col_accent, _col_shadow, Color("#FFF9EA"), Vector2(2.9, 1.8), Vector2(70, 35), 166.0)
			var burst := _spawn_flipbook(_act2_layer, "emp", _col_main, _col_shadow, _col_accent, Vector2(2.5, 2.5), Vector2(130, 10), 0.0)
			for n in [grid, sw1, sw2, burst]:
				n.visible = false
			var hero_dive: Sprite2D = null
			var slug := str(KEY_TO_UNIT_SLUG.get(key, "sup_03"))
			var stex := _load_unit_sheet_tex(slug, owner_id)
			if stex != null:
				hero_dive = Sprite2D.new()
				hero_dive.texture = stex
				hero_dive.hframes = 4
				hero_dive.vframes = 4
				hero_dive.frame = 9
				hero_dive.scale = Vector2(1.75, 1.75)
				hero_dive.position = Vector2(-640, -180)
				_act2_layer.add_child(hero_dive)
			layers = [
				{"node": grid, "t0": 0.00, "t1": 0.90, "s0": Vector2(1.4, 0.7), "s1": Vector2(3.3, 1.65)},
				{"node": sw1, "t0": 0.14, "t1": 0.74, "s0": Vector2(2.0, 1.3), "s1": Vector2(3.5, 2.2)},
				{"node": sw2, "t0": 0.30, "t1": 0.88, "s0": Vector2(1.9, 1.2), "s1": Vector2(3.2, 2.0)},
				{"node": burst, "t0": 0.48, "t1": 1.00, "s0": Vector2(1.1, 1.1), "s1": Vector2(2.8, 2.8)}
			]
			_s2 = {"layers": layers, "hero_dive": hero_dive}
			return

		"CHRONO_VORTEX":
			# Twin counter-spinning painterly ink singularities + crackling polygonal lightning bridge + phase explosion!
			var v1 := _spawn_flipbook(_act2_layer, "vortex", _col_main, _col_shadow, _col_accent, Vector2(2.4, 2.4), Vector2(-230, 0), 0.0)
			var v2 := _spawn_flipbook(_act2_layer, "vortex", _col_accent, _col_shadow, _col_main, Vector2(2.4, 2.4), Vector2(230, 0), 180.0)
			var emp := _spawn_flipbook(_act2_layer, "emp", _col_main, _col_shadow, _col_accent, Vector2(2.9, 2.2), Vector2.ZERO, 0.0)
			var core_v := _spawn_flipbook(_act2_layer, "vortex", _col_main, _col_shadow, Color("#FFF9EA"), Vector2(3.1, 3.1), Vector2.ZERO, 45.0)
			for n in [v1, v2, emp, core_v]:
				n.visible = false
			layers = [
				{"node": v1, "t0": 0.00, "t1": 0.72, "s0": Vector2(1.0, 1.0), "s1": Vector2(2.6, 2.6), "spin": -160.0},
				{"node": v2, "t0": 0.06, "t1": 0.78, "s0": Vector2(1.0, 1.0), "s1": Vector2(2.6, 2.6), "spin": 160.0},
				{"node": emp, "t0": 0.32, "t1": 0.92, "s0": Vector2(1.6, 1.4), "s1": Vector2(3.2, 2.5)},
				{"node": core_v, "t0": 0.48, "t1": 1.00, "s0": Vector2(1.4, 1.4), "s1": Vector2(3.4, 3.4), "spin": -220.0}
			]

		"EMP_SHATTER":
			# Ekko-style shattered lightning + flanking vertical containment/overload energy pillars!
			var p1 := _spawn_flipbook(_act2_layer, "beam", _col_main, _col_shadow, _col_accent, Vector2(1.3, 2.6), Vector2(-340, 0), 0.0)
			var p2 := _spawn_flipbook(_act2_layer, "beam", _col_main, _col_shadow, _col_accent, Vector2(1.3, 2.6), Vector2(340, 0), 0.0)
			var e1 := _spawn_flipbook(_act2_layer, "emp", _col_main, _col_shadow, _col_accent, Vector2(2.6, 2.6), Vector2.ZERO, 0.0)
			var e2 := _spawn_flipbook(_act2_layer, "emp", _col_accent, _col_shadow, Color("#FFF9EA"), Vector2(3.0, 3.0), Vector2.ZERO, 32.0)
			for n in [p1, p2, e1, e2]:
				n.visible = false
			layers = [
				{"node": p1, "t0": 0.00, "t1": 0.85, "s0": Vector2(0.8, 2.4), "s1": Vector2(1.5, 2.8)},
				{"node": p2, "t0": 0.08, "t1": 0.90, "s0": Vector2(0.8, 2.4), "s1": Vector2(1.5, 2.8)},
				{"node": e1, "t0": 0.18, "t1": 0.82, "s0": Vector2(1.3, 1.3), "s1": Vector2(2.9, 2.9)},
				{"node": e2, "t0": 0.46, "t1": 1.00, "s0": Vector2(1.6, 1.6), "s1": Vector2(3.4, 3.4)}
			]

		"FORTRESS_AEGIS":
			# Braum-style faceted crystalline hex dome absorbing & deflecting an incoming dry-brush slash!
			var inc := _spawn_flipbook(_act2_layer, "slash", Color("#F43F5E"), Color("#3B0A18"), Color("#FFF9EA"), Vector2(2.4, 1.9), Vector2(-120, -20), -18.0)
			var sh1 := _spawn_flipbook(_act2_layer, "shield", _col_main, _col_shadow, _col_accent, Vector2(2.5, 2.5), Vector2.ZERO, 0.0)
			var sh2 := _spawn_flipbook(_act2_layer, "shield", _col_accent, _col_shadow, Color("#FFF9EA"), Vector2(3.0, 3.0), Vector2.ZERO, 15.0)
			var rad := _spawn_flipbook(_act2_layer, "radar", _col_main, _col_shadow, _col_accent, Vector2(2.9, 2.9), Vector2.ZERO, 0.0)
			for n in [inc, sh1, sh2, rad]:
				n.visible = false
			layers = [
				{"node": inc, "t0": 0.00, "t1": 0.46, "s0": Vector2(1.5, 1.2), "s1": Vector2(2.5, 2.0)},
				{"node": sh1, "t0": 0.16, "t1": 0.86, "s0": Vector2(1.2, 1.2), "s1": Vector2(2.8, 2.8)},
				{"node": sh2, "t0": 0.44, "t1": 1.00, "s0": Vector2(1.6, 1.6), "s1": Vector2(3.3, 3.3)},
				{"node": rad, "t0": 0.50, "t1": 1.00, "s0": Vector2(1.5, 1.5), "s1": Vector2(3.2, 3.2)}
			]

		_: # OMNISCAN_LOCK
			var r_big := _spawn_flipbook(_act2_layer, "radar", _col_main, _col_shadow, _col_accent, Vector2(3.0, 3.0), Vector2.ZERO, 0.0)
			var beam := _spawn_flipbook(_act2_layer, "beam", _col_main, _col_shadow, _col_accent, Vector2(1.4, 2.9), Vector2.ZERO, 90.0)
			var lock1 := _spawn_flipbook(_act2_layer, "radar", Color("#F43F5E"), Color("#3B0A18"), Color("#F2B705"), Vector2(1.4, 1.4), Vector2(-310, -110), 12.0)
			var lock2 := _spawn_flipbook(_act2_layer, "radar", Color("#F43F5E"), Color("#3B0A18"), Color("#F2B705"), Vector2(1.4, 1.4), Vector2(320, 95), -14.0)
			for n in [r_big, beam, lock1, lock2]:
				n.visible = false
			layers = [
				{"node": r_big, "t0": 0.00, "t1": 0.92, "s0": Vector2(1.8, 1.8), "s1": Vector2(3.3, 3.3)},
				{"node": beam, "t0": 0.22, "t1": 0.82, "s0": Vector2(1.0, 2.8), "s1": Vector2(1.8, 3.2)},
				{"node": lock1, "t0": 0.36, "t1": 0.96, "s0": Vector2(2.0, 2.0), "s1": Vector2(1.2, 1.2)},
				{"node": lock2, "t0": 0.46, "t1": 1.00, "s0": Vector2(2.0, 2.0), "s1": Vector2(1.2, 1.2)}
			]

	_s2 = {"layers": layers}


func _animate_act2(t2: float) -> void:
	for ld in _s2.get("layers", []):
		var sp: Sprite2D = ld["node"]
		var t0: float = float(ld["t0"])
		var t1: float = float(ld["t1"])
		if t2 >= t0 and t2 <= t1:
			var u := clampf((t2 - t0) / maxf(0.001, t1 - t0), 0.0, 1.0)
			var eu := 1.0 - pow(1.0 - u, 2.4)
			sp.visible = true
			sp.frame = clampi(int(u * 7.99), 0, 7)
			sp.scale = (ld["s0"] as Vector2).lerp(ld["s1"] as Vector2, eu)
			if ld.has("spin"):
				sp.rotation_degrees = float(ld["spin"]) * u
		else:
			sp.visible = false

	var hd: Sprite2D = _s2.get("hero_dive", null)
	if hd != null:
		var dt := clampf(t2 * 1.45, 0.0, 1.0)
		hd.position = Vector2(-640.0, -180.0).lerp(Vector2(280.0, 95.0), ease(dt, 0.42))
		hd.rotation_degrees = lerpf(-16.0, 8.0, dt)

	if t2 >= 0.54 and not _impact_fired:
		_trigger_climax_impact()


# ============================================================================
# TIMELINE, IMPACT FRAMES & POST-PROCESSING LOOP
# ============================================================================

func set_progress_for_capture(p: float, force_impact_plate: bool = false) -> void:
	if not _is_playing:
		return
	var cp := clampf(p, 0.0, 0.999)
	var dt_step := 0.016
	if _last_capture_p >= 0.0:
		dt_step = maxf(0.016, absf(cp - _last_capture_p) * _duration)
	_last_capture_p = cp
	_elapsed = cp * _duration
	if force_impact_plate:
		_impact_plate_timer = 0.08
		_impact_plate_idx = 0
		_aberration_amp = 0.024
		_zoom_blur_amp = 0.018
		dt_step = 0.016
	_apply_timeline_at(cp, dt_step)


func _process(delta: float) -> void:
	if not _is_playing:
		return
	_elapsed += delta
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	_apply_timeline_at(p, delta)
	if _elapsed >= _duration:
		_finish_cutin()


func _apply_timeline_at(p: float, delta: float) -> void:
	var vp_center := _root.size * 0.5
	if vp_center.length_squared() < 10.0:
		vp_center = Vector2(640.0, 360.0)

	_shake_amp = maxf(0.0, _shake_amp - delta * 75.0)
	_aberration_amp = maxf(0.0, _aberration_amp - delta * 0.055)
	_zoom_blur_amp = maxf(0.0, _zoom_blur_amp - delta * 0.048)

	var shake_off := Vector2(_rng.randf_range(-_shake_amp, _shake_amp), _rng.randf_range(-_shake_amp, _shake_amp))
	_stage_world.position = vp_center + shake_off

	# Cinema Letterbox bars snap cleanly
	var bar_h := 62.0
	if p < 0.05:
		bar_h = lerpf(0.0, 62.0, p / 0.05)
	elif p > 0.90:
		bar_h = lerpf(62.0, 0.0, (p - 0.90) / 0.10)
	if _bar_top != null:
		_bar_top.offset_bottom = bar_h
	if _bar_bot != null:
		_bar_bot.offset_top = -bar_h

	# True 2XKO 2-Frame Monochrome Sakuga Impact Plate (pure stark ink-black & cream-white!)
	var invert_val := 0.0
	if _impact_plate_timer > 0.0:
		_impact_plate_timer = maxf(0.0, _impact_plate_timer - delta)
		if _impact_plate != null:
			_impact_plate.visible = true
			_impact_plate.frame = (_impact_plate_idx + (1 if _impact_plate_timer < 0.026 else 0)) % 4
			_impact_plate.modulate.a = 0.96
		invert_val = 0.0
	elif _impact_plate != null:
		_impact_plate.visible = false

	var sp_mat := _speed_rect.material as ShaderMaterial

	# === ACT 0 (0.00..0.14): 2XKO SUPER FLASH & PORTRAIT CUT ===
	if p < 0.14:
		var t0 := p / 0.14
		_act0_layer.visible = true
		_act1_layer.visible = false
		_act2_layer.visible = false
		_act3_shutter.visible = false
		_act3_wipe_vfx.visible = false
		_stage_world.scale = Vector2.ONE * lerpf(1.10, 0.98, t0)
		_stage_world.rotation_degrees = lerpf(-3.2, -1.0, t0)
		if sp_mat != null:
			sp_mat.set_shader_parameter("mode", 1.0)
			sp_mat.set_shader_parameter("line_color", Color(_col_main.r, _col_main.g, _col_main.b, 0.24))
		_animate_act0(t0)

	# === ACT 1 (0.14..0.42): REAL ANIMATED HERO STRIKE + PAINTERLY FLIPBOOK ===
	elif p < 0.42:
		var t1 := (p - 0.14) / 0.28
		_act0_layer.visible = false
		_act1_layer.visible = true
		_act2_layer.visible = false
		_act3_shutter.visible = false
		_act3_wipe_vfx.visible = false
		_stage_world.scale = Vector2.ONE * lerpf(0.95, 1.22, ease(t1, 0.35))
		_stage_world.rotation_degrees = lerpf(-3.0, 2.0, t1)
		if sp_mat != null:
			sp_mat.set_shader_parameter("mode", 1.0)
			sp_mat.set_shader_parameter("line_color", Color(_col_main.r, _col_main.g, _col_main.b, 0.20))
		_animate_act1(t1)

	# === ACT 2 (0.42..0.88): FULL-SCREEN 2XKO ULTIMATE CLIMAX ===
	elif p < 0.88:
		var t2 := (p - 0.42) / 0.46
		if not _phase_cut_done:
			_phase_cut_done = true
			_shake_amp = maxf(_shake_amp, 18.0)
			_aberration_amp = maxf(_aberration_amp, 0.015)
		_act0_layer.visible = false
		_act1_layer.visible = false
		_act2_layer.visible = true
		_act3_shutter.visible = false
		_act3_wipe_vfx.visible = false
		if sp_mat != null:
			sp_mat.set_shader_parameter("mode", 0.0)
			sp_mat.set_shader_parameter("line_color", Color(_col_main.r, _col_main.g, _col_main.b, 0.24))
		_stage_world.scale = Vector2.ONE * lerpf(1.00, 1.18, t2)
		_stage_world.rotation_degrees = lerpf(-2.4, 2.0, t2)
		_animate_act2(t2)

	# === ACT 3 (0.88..1.00): PAINTERLY INK-SLASH WIPE BACK TO BOARD ===
	else:
		var t3 := (p - 0.88) / 0.12
		if not _impact_fired:
			_trigger_climax_impact()
		_act3_wipe_vfx.visible = true
		_act3_wipe_vfx.frame = clampi(int(t3 * 7.99), 0, 7)
		_act3_wipe_vfx.position = Vector2(lerpf(-420.0, 420.0, t3), 0.0)
		_act3_shutter.visible = true
		var x_edge := lerpf(-1100.0, 1250.0, t3)
		_act3_shutter.color = Color("#06080E")
		_act3_shutter.polygon = PackedVector2Array([
			Vector2(x_edge - 360.0, -560.0),
			Vector2(x_edge + 240.0, -560.0),
			Vector2(x_edge + 20.0, 560.0),
			Vector2(x_edge - 580.0, 560.0)
		])
		_root.modulate.a = clampf(1.0 - maxf(0.0, (t3 - 0.35) / 0.65), 0.0, 1.0)

	# Push live RGB Chromatic Aberration + Zoom-Blur into GPU post-process shader!
	var pmat := _post_rect.material as ShaderMaterial
	if pmat != null:
		pmat.set_shader_parameter("aberration", _aberration_amp)
		pmat.set_shader_parameter("zoom_blur", _zoom_blur_amp)
		pmat.set_shader_parameter("invert_mix", invert_val)


func _trigger_impact_hit(shake: float, ab: float, zb: float, plate_dur: float, plate_idx: int) -> void:
	_shake_amp = maxf(_shake_amp, shake)
	_aberration_amp = maxf(_aberration_amp, ab)
	_zoom_blur_amp = maxf(_zoom_blur_amp, zb)
	_impact_plate_timer = plate_dur
	_impact_plate_idx = plate_idx


func _trigger_climax_impact() -> void:
	_impact_fired = true
	_trigger_impact_hit(36.0, 0.026, 0.020, 0.052, 0)
	_play_climax_sfx(_canonical_key)


func _play_climax_sfx(key: String) -> void:
	if _audio_ctrl == null or not _audio_ctrl.has_method("play_named"):
		return
	var fname := "sfx_df_ping.wav"
	match key:
		"cutin_ast_02", "cutin_ast_04":
			fname = "sfx_sniper_shot.wav"
		"cutin_ast_01", "cutin_crd_airstrike", "cutin_def_04", "cutin_ast_05", "cutin_crd_09":
			fname = "sfx_mortar_fire.wav"
		"cutin_ast_03":
			fname = "sfx_flashbang.wav"
		"cutin_crd_emp", "cutin_def_01", "cutin_crd_03", "cutin_crd_10", "cutin_rcn_04", "cutin_rcn_05":
			fname = "sfx_shield_shatter.wav"
		"cutin_def_03", "cutin_def_02", "cutin_def_05":
			fname = "sfx_aps_intercept.wav"
		"cutin_sup_01", "cutin_crd_02":
			fname = "sfx_mine_detonate.wav"
		"cutin_sup_02", "cutin_sup_03", "cutin_sup_04", "cutin_sup_05", "cutin_reg_02", "cutin_cmd_cloak", "cutin_crd_04", "cutin_crd_08":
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
