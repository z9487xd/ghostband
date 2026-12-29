class_name CutInOverlay2D
extends CanvasLayer

# 2XKO-Grade Level 3 Super Cut-In Engine for GHOSTBAND.
# Powered by 26 externally hand-crafted painterly 2XKO flipbooks (assets/vfx/2xko/*.png),
# GPU 3-step cel-ramp + comic halftone shader (vfx_2xko_cel.gdshader),
# full-screen RGB chromatic aberration + radial zoom-blur post-processing (cutin_2xko_post.gdshader),
# and 33 individually choreographed bespoke Cut-In scenes (one unique visual identity per skill/card).
# Zero AI images. Pure ASCII. Matches exact original duration (2.45s normal / 1.15s fast).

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
	"cutin_ast_03": [Color("#F9C74F"), Color("#452A08"), Color("#38BDF8")],
	"cutin_ast_04": [Color("#F43F5E"), Color("#42091E"), Color("#F2B705")],
	"cutin_ast_05": [Color("#EC4899"), Color("#2E0E3A"), Color("#38BDF8")],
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
	"cutin_crd_05": [Color("#A855F7"), Color("#1F0D3D"), Color("#2EC4B6")],
	"cutin_crd_emp": [Color("#F43F5E"), Color("#3B0A16"), Color("#F2B705")],
	"cutin_crd_airstrike": [Color("#F94144"), Color("#420D18"), Color("#F9C74F")],
	"cutin_crd_08": [Color("#F59E0B"), Color("#422008"), Color("#38BDF8")],
	"cutin_crd_09": [Color("#F59E0B"), Color("#4A140B"), Color("#38BDF8")],
	"cutin_crd_10": [Color("#34D399"), Color("#0A3327"), Color("#F2B705")],
	"cutin_support": [Color("#34D399"), Color("#0A3429"), Color("#38BDF8")]
}

# Thematic Act 0 Flash + Act 1 Strike + Act 3 Wipe VFX per Cut-In (NO universal blade slash!)
const KEY_THEMES := {
	"cutin_cmd_scan": ["satellite", "radar", "radar_strip", 2],
	"cutin_cmd_cloak": ["cloak_prism", "cloak_prism", "cloak_prism", 1],
	"cutin_reg_02": ["syringe", "syringe", "syringe", 2],
	"cutin_ast_01": ["mortar_shell", "mortar_shell", "shock_ram", 1],
	"cutin_ast_02": ["scope", "bullet_pierce", "bullet_pierce", 0],
	"cutin_ast_03": ["flashbang", "flashbang", "flashbang", 2],
	"cutin_ast_04": ["slash", "slash", "slash", 0],
	"cutin_ast_05": ["vortex", "emp", "vortex", 3],
	"cutin_def_01": ["shield", "shield", "shield", 1],
	"cutin_def_02": ["cloak_prism", "emp", "cloak_prism", 3],
	"cutin_def_03": ["aps_flak", "aps_flak", "radar", 1],
	"cutin_def_04": ["shock_ram", "shock_ram", "shock_ram", 1],
	"cutin_def_05": ["clock_rewind", "shield", "clock_rewind", 2],
	"cutin_sup_01": ["claymore", "claymore", "claymore", 1],
	"cutin_sup_02": ["drone_drop", "syringe", "drone_drop", 2],
	"cutin_sup_03": ["grapple_zip", "grapple_zip", "grapple_zip", 0],
	"cutin_sup_04": ["drone_drop", "beam", "shock_ram", 2],
	"cutin_sup_05": ["syringe", "radar_strip", "radar_strip", 2],
	"cutin_rcn_01": ["compass_df", "compass_df", "radar", 2],
	"cutin_rcn_02": ["radar_strip", "radar_strip", "radar_strip", 0],
	"cutin_rcn_03": ["em_tag", "em_tag", "radar", 2],
	"cutin_rcn_04": ["satellite", "em_tag", "radar_strip", 2],
	"cutin_rcn_05": ["scope", "em_tag", "emp", 3],
	"cutin_crd_01": ["satellite", "radar_strip", "radar_strip", 2],
	"cutin_crd_02": ["cloak_prism", "cloak_prism", "cloak_prism", 1],
	"cutin_crd_03": ["emp", "emp", "emp", 3],
	"cutin_crd_04": ["clock_rewind", "clock_rewind", "vortex", 2],
	"cutin_crd_05": ["vortex", "grapple_zip", "vortex", 3],
	"cutin_crd_emp": ["laser_wall", "laser_wall", "laser_wall", 0],
	"cutin_crd_airstrike": ["mortar_shell", "mortar_shell", "explosion", 1],
	"cutin_crd_08": ["quad_swap", "quad_swap", "quad_swap", 2],
	"cutin_crd_09": ["satellite", "beam", "bullet_pierce", 0],
	"cutin_crd_10": ["drone_drop", "syringe", "shield", 2],
	"cutin_support": ["drone_drop", "syringe", "drone_drop", 2]
}

const VFX_PATHS := {
	"slash": "res://assets/vfx/2xko/vfx_2xko_slash.png",
	"explosion": "res://assets/vfx/2xko/vfx_2xko_explosion.png",
	"beam": "res://assets/vfx/2xko/vfx_2xko_beam.png",
	"emp": "res://assets/vfx/2xko/vfx_2xko_emp.png",
	"radar": "res://assets/vfx/2xko/vfx_2xko_radar.png",
	"shield": "res://assets/vfx/2xko/vfx_2xko_shield.png",
	"vortex": "res://assets/vfx/2xko/vfx_2xko_vortex.png",
	"impact": "res://assets/vfx/2xko/vfx_2xko_impact_frames.png",
	"scope": "res://assets/vfx/2xko/vfx_2xko_scope.png",
	"bullet_pierce": "res://assets/vfx/2xko/vfx_2xko_bullet_pierce.png",
	"syringe": "res://assets/vfx/2xko/vfx_2xko_syringe.png",
	"mortar_shell": "res://assets/vfx/2xko/vfx_2xko_mortar_shell.png",
	"flashbang": "res://assets/vfx/2xko/vfx_2xko_flashbang.png",
	"claymore": "res://assets/vfx/2xko/vfx_2xko_claymore.png",
	"drone_drop": "res://assets/vfx/2xko/vfx_2xko_drone_drop.png",
	"grapple_zip": "res://assets/vfx/2xko/vfx_2xko_grapple_zip.png",
	"compass_df": "res://assets/vfx/2xko/vfx_2xko_compass_df.png",
	"radar_strip": "res://assets/vfx/2xko/vfx_2xko_radar_strip.png",
	"em_tag": "res://assets/vfx/2xko/vfx_2xko_em_tag.png",
	"shock_ram": "res://assets/vfx/2xko/vfx_2xko_shock_ram.png",
	"aps_flak": "res://assets/vfx/2xko/vfx_2xko_aps_flak.png",
	"clock_rewind": "res://assets/vfx/2xko/vfx_2xko_clock_rewind.png",
	"cloak_prism": "res://assets/vfx/2xko/vfx_2xko_cloak_prism.png",
	"satellite": "res://assets/vfx/2xko/vfx_2xko_satellite.png",
	"laser_wall": "res://assets/vfx/2xko/vfx_2xko_laser_wall.png",
	"quad_swap": "res://assets/vfx/2xko/vfx_2xko_quad_swap.png"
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
var _bar_top_line: ColorRect
var _bar_bot: ColorRect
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
var _act0_fx: String = "radar"
var _act1_fx: String = "radar"
var _act3_fx: String = "radar"
var _plate_base_idx: int = 0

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
	mat.set_shader_parameter("col_core", Color("#FFFDF5"))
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

	_act3_wipe_vfx = _spawn_flipbook(_stage_world, "radar_strip", Color("#38BDF8"), Color("#0B2A4A"), Color("#F2B705"), Vector2(3.8, 3.0), Vector2.ZERO, 0.0)
	_act3_wipe_vfx.visible = false
	_act3_wipe_vfx.z_index = 24

	_act3_shutter = Polygon2D.new()
	_act3_shutter.color = Color("#06080E")
	_act3_shutter.visible = false
	_act3_shutter.z_index = 22
	_stage_world.add_child(_act3_shutter)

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
	sb.bg_color = Color(0.030, 0.042, 0.068, 1.0)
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

	var theme_spec: Array = KEY_THEMES.get(_canonical_key, ["radar", "radar", "radar_strip", 2])
	_act0_fx = str(theme_spec[0])
	_act1_fx = str(theme_spec[1])
	_act3_fx = str(theme_spec[2])
	_plate_base_idx = int(theme_spec[3])

	_is_playing = true
	_elapsed = 0.0
	_duration = 1.15 if _fast_mode else 2.45
	_phase_cut_done = false
	_act1_impact_fired = false
	_impact_fired = false
	_shake_amp = 14.0
	_aberration_amp = 0.015
	_zoom_blur_amp = 0.011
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
		var wtex: Texture2D = _vfx_cache.get(_act3_fx, _vfx_cache.get("radar_strip", null))
		if wtex != null:
			_act3_wipe_vfx.texture = wtex
		_act3_wipe_vfx.material = _make_cel_mat(_col_main, _col_shadow, _col_accent)
		_act3_wipe_vfx.rotation_degrees = -16.0 if _act3_fx == "slash" else 0.0

	var sb := _title_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = _col_main
	_title_label.text = title_zh
	_title_label.add_theme_color_override("font_color", Color("#FFF9EA"))
	_subtitle_label.text = subtitle_zh
	_subtitle_label.add_theme_color_override("font_color", _col_accent if team_col == _col_main else team_col)

	_build_act0_super_flash(_canonical_key, owner_id)
	_build_act1_hero_strike(_canonical_key, owner_id)
	_build_act2_bespoke_climax(_canonical_key, owner_id)
	_act0_layer.visible = true
	_act1_layer.visible = false
	_act2_layer.visible = false

	if _audio_ctrl != null and _audio_ctrl.has_method("play_named"):
		_audio_ctrl.call("play_named", "sfx_super_flash.wav", -1.5)


func _load_unit_sheet_tex(slug: String, owner_id: int) -> Texture2D:
	if slug.is_empty():
		return null
	var side := "p1" if owner_id == 0 else "p2"
	var p := "res://assets/sprites/units/sheet_%s_%s.png" % [slug, side]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	var fb := "res://assets/sprites/units/sheet_%s_p1.png" % slug
	if ResourceLoader.exists(fb):
		return load(fb) as Texture2D
	return null


func _load_unit_tex(slug: String, owner_id: int) -> Texture2D:
	if slug.is_empty():
		return null
	var side := "p1" if owner_id == 0 else "p2"
	var p := "res://assets/sprites/units/unit_%s_%s.png" % [slug, side]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	var fb := "res://assets/sprites/units/unit_%s_p1.png" % slug
	if ResourceLoader.exists(fb):
		return load(fb) as Texture2D
	return null


func _load_portrait_tex(slug: String) -> Texture2D:
	if slug.is_empty():
		return null
	var p := "res://assets/sprites/portraits/portrait_%s.png" % slug
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


func _load_card_art_tex(key: String) -> Texture2D:
	var cid_map := {
		"cutin_crd_01": "crd_01",
		"cutin_crd_02": "crd_02",
		"cutin_crd_03": "crd_03",
		"cutin_crd_04": "crd_04",
		"cutin_crd_05": "crd_05",
		"cutin_crd_emp": "crd_06",
		"cutin_crd_airstrike": "crd_07",
		"cutin_crd_08": "crd_08",
		"cutin_crd_09": "crd_09",
		"cutin_crd_10": "crd_10"
	}
	var slug := str(cid_map.get(key, ""))
	if slug.is_empty():
		return null
	var p := "res://assets/ui/card_art_%s.png" % slug
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


# ============================================================================
# ACT 0 (0.00..0.14): ROLE-SPECIFIC 2XKO SUPER FLASH (NO GENERIC SLASH!)
# ============================================================================

func _build_act0_super_flash(key: String, owner_id: int) -> void:
	var band := Node2D.new()
	band.rotation_degrees = -5.5
	_act0_layer.add_child(band)

	var strip_bg := Polygon2D.new()
	strip_bg.color = Color("#060911")
	strip_bg.polygon = PackedVector2Array([
		Vector2(-1250, -145), Vector2(1250, -145),
		Vector2(1250, 145), Vector2(-1250, 145)
	])
	band.add_child(strip_bg)

	for edge in [[-145.0, _col_main, 22.0], [123.0, _col_accent, 22.0], [-115.0, Color("#FFF9EA"), 5.0], [110.0, Color("#FFF9EA"), 5.0]]:
		var bar := Polygon2D.new()
		bar.color = edge[1]
		var y0: float = float(edge[0])
		var h: float = float(edge[2])
		bar.polygon = PackedVector2Array([
			Vector2(-1250, y0), Vector2(1250, y0),
			Vector2(1250, y0 + h), Vector2(-1250, y0 + h)
		])
		band.add_child(bar)

	# Thematic Act 0 flipbook flash matched to the skill's TRUE imagery!
	var flash_rot := -14.0 if _act0_fx == "slash" else 0.0
	var fx_behind := _spawn_flipbook(band, _act0_fx, _col_main, _col_shadow, _col_accent, Vector2(2.35, 2.05), Vector2(260, -10), flash_rot)

	var slug := str(KEY_TO_UNIT_SLUG.get(key, ""))
	var ptex := _load_portrait_tex(slug)
	if ptex == null:
		ptex = _load_card_art_tex(key)
	if ptex == null:
		ptex = _load_unit_tex(slug, owner_id)

	var p_rig := Node2D.new()
	p_rig.position = Vector2(-560, 0)
	band.add_child(p_rig)

	if ptex != null:
		var echo_c := Sprite2D.new()
		echo_c.texture = ptex
		echo_c.scale = Vector2(1.48, 1.48)
		echo_c.position = Vector2(-28, -10)
		echo_c.modulate = Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.55)
		p_rig.add_child(echo_c)

		var echo_m := Sprite2D.new()
		echo_m.texture = ptex
		echo_m.scale = Vector2(1.48, 1.48)
		echo_m.position = Vector2(24, 10)
		echo_m.modulate = Color(_col_main.r, _col_main.g, _col_main.b, 0.55)
		p_rig.add_child(echo_m)

		var sp := Sprite2D.new()
		sp.texture = ptex
		sp.scale = Vector2(1.48, 1.48)
		p_rig.add_child(sp)

	_s0 = {"band": band, "prig": p_rig, "fx": fx_behind}


func _animate_act0(t0: float) -> void:
	var band: Node2D = _s0.get("band", null)
	var prig: Node2D = _s0.get("prig", null)
	var fx: Sprite2D = _s0.get("fx", null)
	if band == null:
		return
	var snap := 1.0 - pow(1.0 - clampf(t0 * 1.45, 0.0, 1.0), 4.0)
	band.scale = Vector2(1.0, lerpf(0.08, 1.0, snap))
	if prig != null:
		prig.position.x = lerpf(-680.0, -70.0, snap) + t0 * 65.0
	if fx != null:
		fx.frame = clampi(int(t0 * 7.99), 0, 7)
		fx.position.x = lerpf(360.0, 180.0, t0)


# ============================================================================
# ACT 1 (0.14..0.42): REAL 4x4 ANIMATED HERO STRIKE + ROLE-MATCHED FLIPBOOK
# ============================================================================

func _build_act1_hero_strike(key: String, owner_id: int) -> void:
	var stage_slab := Polygon2D.new()
	stage_slab.color = Color(_col_shadow.r * 0.42, _col_shadow.g * 0.42, _col_shadow.b * 0.52, 0.92)
	stage_slab.polygon = PackedVector2Array([
		Vector2(-1150, -170), Vector2(1150, -260),
		Vector2(1150, 175), Vector2(-1150, 295)
	])
	_act1_layer.add_child(stage_slab)

	var top_l := Line2D.new()
	top_l.width = 7.0
	top_l.default_color = _col_main
	top_l.points = PackedVector2Array([Vector2(-1150, -170), Vector2(1150, -260)])
	_act1_layer.add_child(top_l)

	var bot_l := Line2D.new()
	bot_l.width = 7.0
	bot_l.default_color = _col_accent
	bot_l.points = PackedVector2Array([Vector2(-1150, 295), Vector2(1150, 175)])
	_act1_layer.add_child(bot_l)

	var aura_vfx := _spawn_flipbook(_act1_layer, _act0_fx, _col_main, _col_shadow, _col_accent, Vector2(1.75, 1.75), Vector2(-40, 15), 0.0)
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
		ghost_a = Sprite2D.new()
		ghost_a.texture = tex
		if uses_sheet:
			ghost_a.hframes = 4
			ghost_a.vframes = 4
			ghost_a.frame = 4
		ghost_a.scale = Vector2(1.62, 1.62)
		ghost_a.position = Vector2(-130, 0)
		ghost_a.modulate = Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.42)
		rig.add_child(ghost_a)

		ghost_b = Sprite2D.new()
		ghost_b.texture = tex
		if uses_sheet:
			ghost_b.hframes = 4
			ghost_b.vframes = 4
			ghost_b.frame = 6
		ghost_b.scale = Vector2(1.62, 1.62)
		ghost_b.position = Vector2(-65, 0)
		ghost_b.modulate = Color(_col_main.r, _col_main.g, _col_main.b, 0.56)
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
		var ctex := _load_card_art_tex(key)
		if ctex != null:
			unit_sp = Sprite2D.new()
			unit_sp.texture = ctex
			unit_sp.scale = Vector2(1.75, 1.75)
			rig.add_child(unit_sp)

	var strike_rot := -14.0 if _act1_fx == "slash" else 0.0
	var strike_off := Vector2(130, -18) if _act1_fx in ["slash", "bullet_pierce", "syringe", "grapple_zip"] else Vector2(80, -25)
	var strike_vfx := _spawn_flipbook(rig, _act1_fx, _col_main, _col_shadow, _col_accent, Vector2(1.80, 1.80), strike_off, strike_rot)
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
	var lunge_x := lerpf(-480.0, -35.0, e)
	# Role-specific physical movement curve!
	var is_sniper_steady := _canonical_key in ["cutin_ast_02", "cutin_rcn_05", "cutin_def_03", "cutin_ast_01"]
	var is_high_leap := _canonical_key in ["cutin_sup_03", "cutin_ast_04", "cutin_ast_03", "cutin_sup_04"]
	if t1 >= 0.50:
		var push := -35.0 if is_sniper_steady else 115.0
		lunge_x += ease(minf(1.0, (t1 - 0.50) * 3.5), 0.25) * push
	var jump_y := -sin(clampf(t1, 0.0, 1.0) * PI) * (120.0 if is_high_leap else (8.0 if is_sniper_steady else 26.0))
	rig.position = Vector2(lunge_x, 30.0 + jump_y)

	if uses_sheet and unit_sp != null:
		var f := 4
		if t1 < 0.14:
			f = 4
		elif t1 < 0.28:
			f = 6
		elif t1 < 0.50:
			f = 8
		elif t1 < 0.78:
			f = 9
		elif t1 < 0.90:
			f = 10
		else:
			f = 11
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
			var punch := 1.0 + (0.15 if (t1 >= 0.50 and t1 < 0.68) else 0.0)
			unit_sp.scale = Vector2(1.62 * punch, 1.62 / sqrt(punch))

	if ga != null:
		ga.position.x = lerpf(-175.0, -24.0, e)
	if gb != null:
		gb.position.x = lerpf(-95.0, -12.0, e)

	if aura != null:
		if t1 >= 0.16 and t1 < 0.58:
			var au := (t1 - 0.16) / 0.42
			aura.visible = true
			aura.position = rig.position + Vector2(-15, -10)
			aura.frame = clampi(int(au * 7.99), 0, 7)
			aura.scale = Vector2.ONE * lerpf(2.05, 0.95, au)
		else:
			aura.visible = false

	if strike != null:
		if t1 >= 0.46:
			var su := clampf((t1 - 0.46) / 0.54, 0.0, 1.0)
			strike.visible = true
			strike.frame = clampi(int(su * 7.99), 0, 7)
			strike.scale = Vector2.ONE * lerpf(1.45, 2.35, ease(su, 0.35))
		else:
			strike.visible = false

	if t1 >= 0.50 and not _act1_impact_fired:
		_act1_impact_fired = true
		_trigger_impact_hit(18.0, 0.016, 0.012, 0.042, _plate_base_idx)


# ============================================================================
# ACT 2 (0.42..0.88): 33 BESPOKE INDIVIDUALLY CHOREOGRAPHED CUT-IN SCENES
# ============================================================================

func _add_layer(layers: Array, vfx_name: String, c_main: Color, c_shadow: Color, c_accent: Color, t0: float, t1: float, s0: Vector2, s1: Vector2, p0: Vector2 = Vector2.ZERO, p1: Vector2 = Vector2.ZERO, r0: float = 0.0, r1: float = 0.0) -> void:
	var sp := _spawn_flipbook(_act2_layer, vfx_name, c_main, c_shadow, c_accent, s0, p0, r0)
	sp.visible = false
	layers.append({
		"node": sp, "t0": t0, "t1": t1,
		"s0": s0, "s1": s1,
		"p0": p0, "p1": p1,
		"r0": r0, "r1": r1
	})


func _build_act2_bespoke_climax(key: String, owner_id: int) -> void:
	var L: Array = []
	var cm := _col_main
	var cs := _col_shadow
	var ca := _col_accent
	var cw := Color("#FFFDF5")
	var hero_dive: Sprite2D = null

	match key:
		# 1. CMD-01 Satellite True-Sight Scan: Spy sat unfolds -> orbital scan beam -> 3x3 lock grid
		"cutin_cmd_scan":
			_add_layer(L, "satellite", cm, cs, ca, 0.00, 0.62, Vector2(1.9, 1.9), Vector2(2.6, 2.6), Vector2(0, -140), Vector2(0, -80), -6, 0)
			_add_layer(L, "radar_strip", ca, cs, cm, 0.24, 0.86, Vector2(2.8, 1.9), Vector2(3.3, 2.2), Vector2(-120, 40), Vector2(120, 40), 0, 0)
			_add_layer(L, "radar", cm, cs, cw, 0.44, 1.00, Vector2(2.6, 2.6), Vector2(1.6, 1.6), Vector2(0, 35), Vector2(0, 35), 25, 0)

		# 2. CMD-01 Optical Stealth Cloak: Cascading active-camo prism tiles -> shimmering stealth shield
		"cutin_cmd_cloak":
			_add_layer(L, "cloak_prism", cm, cs, ca, 0.00, 0.85, Vector2(2.6, 2.0), Vector2(3.4, 2.4), Vector2(-80, 0), Vector2(80, 0), 0, 0)
			_add_layer(L, "cloak_prism", ca, cs, cw, 0.26, 0.96, Vector2(2.8, 2.2), Vector2(3.5, 2.5), Vector2(90, -20), Vector2(-60, 20), 180, 180)
			_add_layer(L, "shield", cm, cs, ca, 0.42, 1.00, Vector2(1.4, 1.4), Vector2(2.5, 2.5), Vector2.ZERO, Vector2.ZERO, -12, 12)

		# 3. REG-02 Field Medic: Giant stylized field syringe plunging in -> bio-cross & EKG heartbeat wave!
		"cutin_reg_02":
			_add_layer(L, "syringe", cm, cs, ca, 0.00, 0.84, Vector2(1.9, 1.9), Vector2(2.85, 2.85), Vector2(140, -90), Vector2(-20, 20), 10, -8)
			_add_layer(L, "syringe", ca, cs, cw, 0.36, 1.00, Vector2(1.5, 1.5), Vector2(2.4, 2.4), Vector2(-120, 40), Vector2(30, -10), -18, 6)
			_add_layer(L, "radar", cm, cs, cw, 0.48, 1.00, Vector2(1.1, 1.1), Vector2(2.5, 2.5), Vector2.ZERO, Vector2.ZERO, 0, 20)

		# 4. AST-01 Heavy Mortar: Parabolic 81mm shells screaming down -> triple staggered artillery craters!
		"cutin_ast_01":
			_add_layer(L, "mortar_shell", ca, cs, cm, 0.00, 0.60, Vector2(2.2, 2.2), Vector2(2.9, 2.9), Vector2(-60, -100), Vector2(20, 60), -8, 4)
			_add_layer(L, "explosion", cm, cs, ca, 0.32, 0.86, Vector2(1.1, 1.1), Vector2(2.5, 2.5), Vector2(-240, 65), Vector2(-240, 65), -12, 0)
			_add_layer(L, "explosion", cm, cs, ca, 0.42, 0.94, Vector2(1.2, 1.2), Vector2(2.7, 2.7), Vector2(230, 50), Vector2(230, 50), 14, 0)
			_add_layer(L, "explosion", cm, cs, cw, 0.50, 1.00, Vector2(1.4, 1.4), Vector2(3.2, 3.2), Vector2(0, 10), Vector2(0, 10), 0, 0)

		# 5. AST-02 Anti-Materiel Sniper: Telescopic mil-dot scope zeroing in -> AP tungsten round shattering 3 armor plates!
		"cutin_ast_02":
			_add_layer(L, "scope", cm, cs, ca, 0.00, 0.54, Vector2(3.1, 3.1), Vector2(1.65, 1.65), Vector2(40, -25), Vector2(0, 0), -18, 0)
			_add_layer(L, "bullet_pierce", cm, cs, cw, 0.38, 0.98, Vector2(2.1, 1.9), Vector2(3.3, 2.5), Vector2(-220, 0), Vector2(180, 0), 0, 0)
			_add_layer(L, "beam", ca, cs, cm, 0.46, 0.90, Vector2(0.85, 3.4), Vector2(1.45, 3.6), Vector2.ZERO, Vector2.ZERO, 90, 90)

		# 6. AST-03 Flashbang Breacher: Tumbling M84 stun grenade -> blinding prismatic starburst & tinnitus rings!
		"cutin_ast_03":
			_add_layer(L, "flashbang", cm, cs, ca, 0.00, 0.88, Vector2(1.9, 1.9), Vector2(3.2, 3.2), Vector2(-140, 50), Vector2(0, 0), -20, 28)
			_add_layer(L, "flashbang", ca, cs, cw, 0.40, 1.00, Vector2(1.6, 1.6), Vector2(3.6, 3.6), Vector2(0, 0), Vector2(0, 0), 18, -12)
			_add_layer(L, "shock_ram", cm, cs, cw, 0.48, 1.00, Vector2(1.4, 1.4), Vector2(3.2, 3.2), Vector2(0, 30), Vector2(0, 30), 0, 0)

		# 7. AST-04 Shadow Blink (ONLY blade slash specialist!): Triple Yasuo/Darius dry-brush ink crescents + shadow pop!
		"cutin_ast_04":
			_add_layer(L, "slash", cm, cs, ca, 0.00, 0.54, Vector2(1.9, 1.5), Vector2(3.1, 2.4), Vector2(-120, -60), Vector2(-80, -30), -28, -18)
			_add_layer(L, "slash", ca, cs, cw, 0.16, 0.68, Vector2(1.9, 1.5), Vector2(3.2, 2.5), Vector2(110, 40), Vector2(70, 20), 152, 142)
			_add_layer(L, "slash", cm, Color("#0A1828"), Color("#38BDF8"), 0.34, 0.88, Vector2(2.1, 1.6), Vector2(3.5, 2.7), Vector2(0, -10), Vector2(0, -10), 12, 22)
			_add_layer(L, "explosion", cm, cs, ca, 0.50, 1.00, Vector2(1.2, 1.2), Vector2(2.8, 2.8), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 8. AST-05 EM Siphon Assault: Inward-draining energy vortex -> explosive outward plasma lightning burst!
		"cutin_ast_05":
			_add_layer(L, "vortex", cm, cs, ca, 0.00, 0.66, Vector2(3.4, 3.4), Vector2(1.0, 1.0), Vector2.ZERO, Vector2.ZERO, 0, -260)
			_add_layer(L, "emp", ca, cs, cm, 0.38, 0.96, Vector2(1.4, 1.4), Vector2(3.3, 3.3), Vector2.ZERO, Vector2.ZERO, -10, 25)
			_add_layer(L, "explosion", cm, cs, cw, 0.50, 1.00, Vector2(1.1, 1.1), Vector2(2.9, 2.9), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 9. DEF-01 Reflect Riot Shield: Enemy projectile absorbed by faceted crystalline hex dome -> counter-voltage arc!
		"cutin_def_01":
			_add_layer(L, "bullet_pierce", Color("#F43F5E"), Color("#3B0A18"), cw, 0.00, 0.44, Vector2(1.8, 1.8), Vector2(2.2, 2.2), Vector2(-340, 0), Vector2(-60, 0), 0, 0)
			_add_layer(L, "shield", cm, cs, ca, 0.14, 0.90, Vector2(1.4, 1.4), Vector2(3.0, 3.0), Vector2(20, 0), Vector2(20, 0), 0, 8)
			_add_layer(L, "emp", ca, cs, cw, 0.48, 1.00, Vector2(1.3, 1.3), Vector2(3.1, 3.1), Vector2(-80, 0), Vector2(-220, 0), 180, 180)

		# 10. DEF-02 Wideband Jammer Truck: Stealth cloak prism dome + static interference curtain scrambling enemy radar!
		"cutin_def_02":
			_add_layer(L, "cloak_prism", cm, cs, ca, 0.00, 0.80, Vector2(2.2, 1.8), Vector2(3.3, 2.4), Vector2.ZERO, Vector2.ZERO, 0, 0)
			_add_layer(L, "emp", ca, cs, cm, 0.22, 0.92, Vector2(2.6, 2.0), Vector2(3.2, 2.6), Vector2(-180, 0), Vector2(180, 0), 0, 0)
			_add_layer(L, "shield", cm, cs, ca, 0.42, 1.00, Vector2(1.5, 1.5), Vector2(2.9, 2.9), Vector2.ZERO, Vector2.ZERO, 15, 0)

		# 11. DEF-03 APS Active Intercept Turret: Twin rotary flak streams shredding incoming warheads mid-air!
		"cutin_def_03":
			_add_layer(L, "mortar_shell", Color("#F43F5E"), Color("#3B0A18"), ca, 0.00, 0.48, Vector2(1.8, 1.8), Vector2(2.4, 2.4), Vector2(0, -140), Vector2(0, -20), 0, 0)
			_add_layer(L, "aps_flak", cm, cs, ca, 0.16, 0.88, Vector2(2.1, 2.1), Vector2(3.1, 3.1), Vector2(0, 30), Vector2(0, 0), 0, 0)
			_add_layer(L, "aps_flak", ca, cs, cw, 0.42, 1.00, Vector2(1.9, 1.9), Vector2(3.3, 3.3), Vector2(-90, -20), Vector2(90, -20), 12, -12)

		# 12. DEF-04 Armored Shock Ram: Seismic bumper slam + triple perspective ground-splitting shockwaves & flying rubble!
		"cutin_def_04":
			_add_layer(L, "shock_ram", cm, cs, ca, 0.00, 0.72, Vector2(1.6, 1.6), Vector2(3.2, 3.2), Vector2(-160, 40), Vector2(40, 40), -6, 4)
			_add_layer(L, "shock_ram", ca, cs, cw, 0.34, 0.96, Vector2(1.8, 1.8), Vector2(3.6, 3.6), Vector2(0, 20), Vector2(0, 20), 8, -4)
			_add_layer(L, "shield", cm, cs, ca, 0.46, 1.00, Vector2(1.4, 1.4), Vector2(2.6, 2.6), Vector2(0, -30), Vector2(0, -30), 0, 0)

		# 13. DEF-05 Chrono-Anchor Vehicle: Cold-War chronograph locking time inside protective crystalline anchor shield!
		"cutin_def_05":
			_add_layer(L, "clock_rewind", cm, cs, ca, 0.00, 0.86, Vector2(1.7, 1.7), Vector2(2.8, 2.8), Vector2.ZERO, Vector2.ZERO, 15, -35)
			_add_layer(L, "shield", ca, cs, cm, 0.28, 0.98, Vector2(1.3, 1.3), Vector2(3.0, 3.0), Vector2.ZERO, Vector2.ZERO, 0, 0)
			_add_layer(L, "vortex", cm, cs, cw, 0.50, 1.00, Vector2(2.6, 2.6), Vector2(1.4, 1.4), Vector2.ZERO, Vector2.ZERO, 0, -180)

		# 14. SUP-01 Claymore Engineer: Criss-crossing red tripwires -> curved Claymore mine blasting directional pellet fan!
		"cutin_sup_01":
			_add_layer(L, "claymore", cm, cs, ca, 0.00, 0.86, Vector2(1.9, 1.9), Vector2(3.1, 3.1), Vector2(0, 60), Vector2(0, 20), 0, 0)
			_add_layer(L, "claymore", ca, cs, cw, 0.36, 1.00, Vector2(1.6, 1.6), Vector2(2.9, 2.9), Vector2(-240, 80), Vector2(-220, 40), -22, -16)
			_add_layer(L, "claymore", ca, cs, cw, 0.42, 1.00, Vector2(1.6, 1.6), Vector2(2.9, 2.9), Vector2(240, 80), Vector2(220, 40), 22, 16)

		# 15. SUP-02 Repair Drone Operator: Spinning quadcopter dropping emerald med canister + field heal pulse!
		"cutin_sup_02", "cutin_support":
			_add_layer(L, "drone_drop", cm, cs, ca, 0.00, 0.86, Vector2(2.0, 2.0), Vector2(2.7, 2.7), Vector2(-80, -70), Vector2(20, -20), -6, 4)
			_add_layer(L, "syringe", ca, cs, cw, 0.38, 1.00, Vector2(1.5, 1.5), Vector2(2.5, 2.5), Vector2(60, 40), Vector2(-20, 10), 0, 0)

		# 16. SUP-03 Rappel Officer (5x5 Free Move): Twin high-tension rappel zip-lines + real airborne hero ziplining across 5x5 grid!
		"cutin_sup_03":
			_add_layer(L, "radar", cm, cs, ca, 0.00, 0.88, Vector2(1.6, 0.8), Vector2(3.4, 1.6), Vector2(0, 115), Vector2(0, 115), 0, 0)
			_add_layer(L, "grapple_zip", cm, cs, ca, 0.06, 0.84, Vector2(2.3, 1.8), Vector2(3.4, 2.3), Vector2(-120, -25), Vector2(120, 15), -6, 2)
			_add_layer(L, "grapple_zip", ca, cs, cw, 0.38, 1.00, Vector2(2.0, 1.6), Vector2(3.2, 2.2), Vector2(140, 30), Vector2(-80, -10), 14, -4)
			var stex := _load_unit_sheet_tex("sup_03", owner_id)
			if stex != null:
				hero_dive = Sprite2D.new()
				hero_dive.texture = stex
				hero_dive.hframes = 4
				hero_dive.vframes = 4
				hero_dive.frame = 9
				hero_dive.scale = Vector2(1.85, 1.85)
				hero_dive.position = Vector2(-640, -190)
				_act2_layer.add_child(hero_dive)

		# 17. SUP-04 Tactical Extraction Coordinator: Air-drop quadcopter/beacon + vertical warp beam + landing shockwave!
		"cutin_sup_04":
			_add_layer(L, "drone_drop", cm, cs, ca, 0.00, 0.62, Vector2(2.1, 2.1), Vector2(2.8, 2.8), Vector2(0, -100), Vector2(0, -40), 0, 0)
			_add_layer(L, "beam", cm, cs, ca, 0.24, 0.86, Vector2(1.2, 2.8), Vector2(2.4, 3.0), Vector2.ZERO, Vector2.ZERO, 0, 0)
			_add_layer(L, "shock_ram", ca, cs, cw, 0.48, 1.00, Vector2(1.3, 1.3), Vector2(3.1, 3.1), Vector2(0, 95), Vector2(0, 95), 0, 0)

		# 18. SUP-05 Tactical Purge Commander: Bio-purge mist syringe -> sweeping emerald SAR decontamination scan!
		"cutin_sup_05":
			_add_layer(L, "syringe", cm, cs, ca, 0.00, 0.64, Vector2(1.7, 1.7), Vector2(2.6, 2.6), Vector2(-120, -20), Vector2(-40, 20), 0, 0)
			_add_layer(L, "radar_strip", cm, cs, ca, 0.26, 0.94, Vector2(2.5, 2.0), Vector2(3.4, 2.4), Vector2(-160, 0), Vector2(160, 0), 0, 0)
			_add_layer(L, "radar", ca, cs, cw, 0.48, 1.00, Vector2(1.4, 1.4), Vector2(2.8, 2.8), Vector2.ZERO, Vector2.ZERO, 0, 30)

		# 19. RCN-01 Dual-Band Radio DF: 8-sector military azimuth compass spinning -> snapping twin enemy bearing vectors!
		"cutin_rcn_01":
			_add_layer(L, "compass_df", cm, cs, ca, 0.00, 0.92, Vector2(1.9, 1.9), Vector2(2.9, 2.9), Vector2.ZERO, Vector2.ZERO, -24, 12)
			_add_layer(L, "em_tag", ca, cs, cm, 0.36, 0.96, Vector2(1.3, 1.3), Vector2(2.1, 2.1), Vector2(-300, -105), Vector2(-280, -95), 0, 0)
			_add_layer(L, "em_tag", ca, cs, cm, 0.46, 1.00, Vector2(1.3, 1.3), Vector2(2.1, 2.1), Vector2(290, 95), Vector2(270, 85), 0, 0)

		# 20. RCN-02 SAR Strip Radar: Razor linear synthetic-aperture scanner sweeping edge-to-edge revealing silhouettes!
		"cutin_rcn_02":
			_add_layer(L, "radar_strip", cm, cs, ca, 0.00, 0.84, Vector2(2.6, 2.1), Vector2(3.4, 2.3), Vector2(-240, 0), Vector2(240, 0), 0, 0)
			_add_layer(L, "radar_strip", ca, cs, cw, 0.36, 1.00, Vector2(2.4, 2.0), Vector2(3.2, 2.2), Vector2(220, 0), Vector2(-220, 0), 180, 180)
			_add_layer(L, "radar", cm, cs, ca, 0.48, 1.00, Vector2(2.4, 2.4), Vector2(1.5, 1.5), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 21. RCN-03 EM Tracking Officer: Magnetic tracking dart slamming into target + pulsing RF beacon rings!
		"cutin_rcn_03":
			_add_layer(L, "em_tag", cm, cs, ca, 0.00, 0.88, Vector2(1.8, 1.8), Vector2(3.1, 3.1), Vector2(90, -50), Vector2(0, 0), -10, 0)
			_add_layer(L, "compass_df", ca, cs, cm, 0.34, 0.96, Vector2(1.4, 1.4), Vector2(2.5, 2.5), Vector2.ZERO, Vector2.ZERO, 0, 35)
			_add_layer(L, "radar", cm, cs, cw, 0.50, 1.00, Vector2(2.6, 2.6), Vector2(1.5, 1.5), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 22. RCN-04 High-Altitude Recon Balloon: Overhead spy optics unfolding -> 3x3 sweep + center RF jam dart!
		"cutin_rcn_04":
			_add_layer(L, "satellite", cm, cs, ca, 0.00, 0.72, Vector2(1.9, 1.9), Vector2(2.7, 2.7), Vector2(0, -110), Vector2(0, -60), 0, 0)
			_add_layer(L, "radar", ca, cs, cm, 0.28, 0.92, Vector2(1.6, 1.6), Vector2(2.9, 2.9), Vector2(0, 55), Vector2(0, 55), 0, 0)
			_add_layer(L, "em_tag", cm, cs, cw, 0.46, 1.00, Vector2(1.5, 1.5), Vector2(2.7, 2.7), Vector2(0, 55), Vector2(0, 55), 0, 0)

		# 23. RCN-05 Remote Jam Lock: Sniper optical lock -> signal-kill EM dart -> silencing EMP jam wave!
		"cutin_rcn_05":
			_add_layer(L, "scope", cm, cs, ca, 0.00, 0.54, Vector2(2.8, 2.8), Vector2(1.5, 1.5), Vector2.ZERO, Vector2.ZERO, -20, 0)
			_add_layer(L, "em_tag", ca, cs, cw, 0.32, 0.86, Vector2(1.5, 1.5), Vector2(2.7, 2.7), Vector2.ZERO, Vector2.ZERO, 0, 0)
			_add_layer(L, "emp", cm, cs, ca, 0.48, 1.00, Vector2(1.4, 1.4), Vector2(3.2, 3.2), Vector2.ZERO, Vector2.ZERO, 15, -15)

		# 24. CRD-01 Orbital Global Omniscan: Spy satellite solar deployment -> full-board SAR sweep + multiple target locks!
		"cutin_crd_01":
			_add_layer(L, "satellite", cm, cs, ca, 0.00, 0.64, Vector2(2.0, 2.0), Vector2(2.8, 2.8), Vector2(0, -120), Vector2(0, -70), 0, 0)
			_add_layer(L, "radar_strip", cm, cs, ca, 0.20, 0.90, Vector2(2.8, 2.2), Vector2(3.6, 2.4), Vector2(-280, 20), Vector2(280, 20), 0, 0)
			_add_layer(L, "radar", ca, cs, cw, 0.42, 0.98, Vector2(1.9, 1.9), Vector2(1.3, 1.3), Vector2(-280, -85), Vector2(-280, -85), 0, 0)
			_add_layer(L, "radar", ca, cs, cw, 0.50, 1.00, Vector2(1.9, 1.9), Vector2(1.3, 1.3), Vector2(280, 85), Vector2(280, 85), 0, 0)

		# 25. CRD-02 Army-Wide Optical Camo: Full-screen cascading active-camo prism tiles cloaking the entire army!
		"cutin_crd_02":
			_add_layer(L, "cloak_prism", cm, cs, ca, 0.00, 0.80, Vector2(2.8, 2.2), Vector2(3.8, 2.6), Vector2(-180, -30), Vector2(120, 20), 0, 0)
			_add_layer(L, "cloak_prism", ca, cs, cw, 0.24, 0.94, Vector2(2.8, 2.2), Vector2(3.8, 2.6), Vector2(180, 30), Vector2(-120, -20), 180, 180)
			_add_layer(L, "shield", cm, cs, ca, 0.46, 1.00, Vector2(1.6, 1.6), Vector2(3.2, 3.2), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 26. CRD-03 Global Neural Collapse: Triple layered neural-overload lightning storm + frequency shatter!
		"cutin_crd_03":
			_add_layer(L, "emp", cm, cs, ca, 0.00, 0.72, Vector2(1.6, 1.6), Vector2(3.2, 3.2), Vector2(-220, -40), Vector2(-160, 0), -18, 10)
			_add_layer(L, "emp", ca, cs, cm, 0.16, 0.86, Vector2(1.6, 1.6), Vector2(3.2, 3.2), Vector2(220, 40), Vector2(160, 0), 22, -10)
			_add_layer(L, "emp", cm, cs, cw, 0.42, 1.00, Vector2(1.8, 1.8), Vector2(3.8, 3.8), Vector2.ZERO, Vector2.ZERO, 0, 32)

		# 27. CRD-04 Tactical Chrono Rewind: Giant shattered Cold-War clock spinning backwards + twin rewind vortices!
		"cutin_crd_04":
			_add_layer(L, "clock_rewind", cm, cs, ca, 0.00, 0.88, Vector2(1.8, 1.8), Vector2(3.2, 3.2), Vector2.ZERO, Vector2.ZERO, 20, -45)
			_add_layer(L, "vortex", ca, cs, cm, 0.22, 0.94, Vector2(1.4, 1.4), Vector2(3.3, 3.3), Vector2.ZERO, Vector2.ZERO, 0, -280)
			_add_layer(L, "clock_rewind", ca, cs, cw, 0.48, 1.00, Vector2(2.6, 2.6), Vector2(1.6, 1.6), Vector2.ZERO, Vector2.ZERO, -30, -90)

		# 28. CRD-05 Bidirectional Spatial Rift: Twin opposing wormhole portals tearing open left & right + warp bridge!
		"cutin_crd_05":
			_add_layer(L, "vortex", cm, cs, ca, 0.00, 0.94, Vector2(1.1, 1.1), Vector2(2.6, 2.6), Vector2(-340, 0), Vector2(-300, 0), 0, -240)
			_add_layer(L, "vortex", ca, cs, cm, 0.06, 0.96, Vector2(1.1, 1.1), Vector2(2.6, 2.6), Vector2(340, 0), Vector2(300, 0), 180, 420)
			_add_layer(L, "grapple_zip", cm, cs, cw, 0.34, 1.00, Vector2(2.4, 1.6), Vector2(3.4, 2.1), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 29. CRD-06 Laser Containment Wall: Heavy industrial emitters slamming in -> 5 blazing horizontal laser bars!
		"cutin_crd_emp":
			_add_layer(L, "laser_wall", cm, cs, ca, 0.00, 0.90, Vector2(2.5, 1.9), Vector2(3.4, 2.2), Vector2.ZERO, Vector2.ZERO, 0, 0)
			_add_layer(L, "laser_wall", ca, cs, cw, 0.36, 1.00, Vector2(2.8, 2.0), Vector2(3.6, 2.3), Vector2(0, 12), Vector2(0, -12), 0, 0)
			_add_layer(L, "emp", cm, cs, ca, 0.48, 1.00, Vector2(1.6, 1.4), Vector2(3.0, 2.4), Vector2.ZERO, Vector2.ZERO, 0, 0)

		# 30. CRD-07 Theater Cataclysm Cluster Bombing: Dense screaming cluster bombs -> 4 cascading Yutapon firestorms!
		"cutin_crd_airstrike":
			_add_layer(L, "mortar_shell", ca, cs, cm, 0.00, 0.52, Vector2(2.0, 2.0), Vector2(2.8, 2.8), Vector2(-180, -110), Vector2(-120, 40), 16, 18)
			_add_layer(L, "mortar_shell", ca, cs, cm, 0.10, 0.60, Vector2(2.0, 2.0), Vector2(2.8, 2.8), Vector2(180, -110), Vector2(120, 40), 16, 18)
			_add_layer(L, "explosion", cm, cs, ca, 0.24, 0.80, Vector2(1.1, 1.1), Vector2(2.6, 2.6), Vector2(-300, 75), Vector2(-300, 75), -10, 0)
			_add_layer(L, "explosion", cm, cs, ca, 0.36, 0.90, Vector2(1.2, 1.2), Vector2(2.8, 2.8), Vector2(290, 55), Vector2(290, 55), 14, 0)
			_add_layer(L, "explosion", cm, cs, cw, 0.48, 1.00, Vector2(1.5, 1.5), Vector2(3.5, 3.5), Vector2(0, 10), Vector2(0, 10), 0, 0)

		# 31. CRD-08 Four-Quadrant Spatial Swap: Giant 4-quadrant split grid violently slicing & exchanging opposing sectors!
		"cutin_crd_08":
			_add_layer(L, "quad_swap", cm, cs, ca, 0.00, 0.90, Vector2(1.9, 1.9), Vector2(3.1, 3.1), Vector2.ZERO, Vector2.ZERO, -8, 8)
			_add_layer(L, "vortex", ca, cs, cm, 0.34, 0.96, Vector2(1.2, 1.2), Vector2(2.8, 2.8), Vector2.ZERO, Vector2.ZERO, 0, 180)
			_add_layer(L, "quad_swap", ca, cs, cw, 0.48, 1.00, Vector2(2.2, 2.2), Vector2(3.4, 3.4), Vector2.ZERO, Vector2.ZERO, 12, 0)

		# 32. CRD-09 Orbital Kinetic Rod: Spy satellite rod drop -> sky-splitting vertical plasma lance -> seismic tungsten detonation!
		"cutin_crd_09":
			_add_layer(L, "satellite", ca, cs, cm, 0.00, 0.48, Vector2(1.8, 1.8), Vector2(2.5, 2.5), Vector2(0, -145), Vector2(0, -110), 0, 0)
			_add_layer(L, "beam", cm, cs, ca, 0.24, 0.92, Vector2(1.4, 2.9), Vector2(2.8, 3.1), Vector2.ZERO, Vector2.ZERO, 0, 0)
			_add_layer(L, "shock_ram", ca, cs, cw, 0.44, 0.96, Vector2(1.4, 1.4), Vector2(3.4, 3.4), Vector2(0, 100), Vector2(0, 100), 0, 0)
			_add_layer(L, "explosion", cm, cs, ca, 0.48, 1.00, Vector2(1.4, 1.4), Vector2(3.3, 3.3), Vector2(0, 75), Vector2(0, 75), 0, 0)

		# 33. CRD-10 Army-Wide Emergency Repair Protocol: Supply drone fleet drop + massive bio-revive syringe + golden aegis shield!
		_:
			_add_layer(L, "drone_drop", cm, cs, ca, 0.00, 0.72, Vector2(1.8, 1.8), Vector2(2.5, 2.5), Vector2(-210, -85), Vector2(-170, -45), 0, 0)
			_add_layer(L, "drone_drop", cm, cs, ca, 0.08, 0.78, Vector2(1.8, 1.8), Vector2(2.5, 2.5), Vector2(210, -85), Vector2(170, -45), 0, 0)
			_add_layer(L, "syringe", ca, cs, cw, 0.28, 0.92, Vector2(1.7, 1.7), Vector2(2.8, 2.8), Vector2(40, -10), Vector2(-20, 20), 0, 0)
			_add_layer(L, "shield", cm, cs, ca, 0.46, 1.00, Vector2(1.5, 1.5), Vector2(3.1, 3.1), Vector2.ZERO, Vector2.ZERO, 0, 0)

	_s2 = {"layers": L, "hero_dive": hero_dive}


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
			sp.position = (ld["p0"] as Vector2).lerp(ld["p1"] as Vector2, eu)
			sp.rotation_degrees = lerpf(float(ld["r0"]), float(ld["r1"]), u)
		else:
			sp.visible = false

	var hd: Sprite2D = _s2.get("hero_dive", null)
	if hd != null:
		var dt := clampf(t2 * 1.45, 0.0, 1.0)
		hd.position = Vector2(-640.0, -190.0).lerp(Vector2(290.0, 95.0), ease(dt, 0.42))
		hd.rotation_degrees = lerpf(-16.0, 8.0, dt)

	if t2 >= 0.52 and not _impact_fired:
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
		_impact_plate_idx = _plate_base_idx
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

	var bar_h := 62.0
	if p < 0.05:
		bar_h = lerpf(0.0, 62.0, p / 0.05)
	elif p > 0.90:
		bar_h = lerpf(62.0, 0.0, (p - 0.90) / 0.10)
	if _bar_top != null:
		_bar_top.offset_bottom = bar_h
	if _bar_bot != null:
		_bar_bot.offset_top = -bar_h

	# Pure stark black-and-white Sakuga Impact Frame
	var invert_val := 0.0
	if _impact_plate_timer > 0.0:
		_impact_plate_timer = maxf(0.0, _impact_plate_timer - delta)
		if _impact_plate != null:
			_impact_plate.visible = true
			_impact_plate.frame = (_impact_plate_idx + (1 if _impact_plate_timer < 0.025 else 0)) % 4
			_impact_plate.modulate.a = 0.96
		invert_val = 0.0
	elif _impact_plate != null:
		_impact_plate.visible = false

	var sp_mat := _speed_rect.material as ShaderMaterial

	if p < 0.14:
		var t0 := p / 0.14
		_act0_layer.visible = true
		_act1_layer.visible = false
		_act2_layer.visible = false
		_act3_shutter.visible = false
		_act3_wipe_vfx.visible = false
		_stage_world.scale = Vector2.ONE * lerpf(1.10, 0.98, t0)
		_stage_world.rotation_degrees = lerpf(-3.0, -0.8, t0)
		if sp_mat != null:
			sp_mat.set_shader_parameter("mode", 1.0)
			sp_mat.set_shader_parameter("line_color", Color(_col_main.r, _col_main.g, _col_main.b, 0.24))
		_animate_act0(t0)

	elif p < 0.42:
		var t1 := (p - 0.14) / 0.28
		_act0_layer.visible = false
		_act1_layer.visible = true
		_act2_layer.visible = false
		_act3_shutter.visible = false
		_act3_wipe_vfx.visible = false
		_stage_world.scale = Vector2.ONE * lerpf(0.95, 1.20, ease(t1, 0.35))
		_stage_world.rotation_degrees = lerpf(-2.8, 1.8, t1)
		if sp_mat != null:
			sp_mat.set_shader_parameter("mode", 1.0)
			sp_mat.set_shader_parameter("line_color", Color(_col_main.r, _col_main.g, _col_main.b, 0.20))
		_animate_act1(t1)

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
		_stage_world.scale = Vector2.ONE * lerpf(1.00, 1.16, t2)
		_stage_world.rotation_degrees = lerpf(-2.2, 1.8, t2)
		_animate_act2(t2)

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
	_trigger_impact_hit(34.0, 0.025, 0.019, 0.052, _plate_base_idx)
	_play_climax_sfx(_canonical_key)


func _play_climax_sfx(key: String) -> void:
	if _audio_ctrl == null or not _audio_ctrl.has_method("play_named"):
		return
	var fname := "sfx_df_ping.wav"
	match key:
		"cutin_ast_04":
			fname = "sfx_blade_slash.wav"
		"cutin_ast_02":
			fname = "sfx_sniper_shot.wav"
		"cutin_ast_01", "cutin_def_04":
			fname = "sfx_mortar_fire.wav"
		"cutin_crd_09", "cutin_crd_airstrike", "cutin_ast_05":
			fname = "sfx_orbital_lance.wav"
		"cutin_ast_03":
			fname = "sfx_flashbang.wav"
		"cutin_reg_02", "cutin_sup_02", "cutin_sup_05", "cutin_crd_10", "cutin_support":
			fname = "sfx_heal_syringe.wav"
		"cutin_sup_03", "cutin_sup_04":
			fname = "sfx_grapple_zip.wav"
		"cutin_crd_04", "cutin_def_05", "cutin_crd_05", "cutin_crd_08":
			fname = "sfx_chrono_rewind.wav"
		"cutin_crd_03", "cutin_crd_emp", "cutin_def_02", "cutin_rcn_05":
			fname = "sfx_emp_overload.wav"
		"cutin_def_01":
			fname = "sfx_shield_shatter.wav"
		"cutin_def_03":
			fname = "sfx_aps_intercept.wav"
		"cutin_sup_01":
			fname = "sfx_mine_detonate.wav"
		"cutin_cmd_cloak", "cutin_crd_02":
			fname = "sfx_relay_capture.wav"
		"cutin_cmd_scan", "cutin_crd_01", "cutin_rcn_01", "cutin_rcn_02", "cutin_rcn_03", "cutin_rcn_04":
			fname = "sfx_df_ping.wav"
	_audio_ctrl.call("play_named", fname, -0.5)


func skip_current() -> void:
	if not _is_playing:
		return
	_finish_cutin()


func _finish_cutin() -> void:
	var finished_key: String = _current_key
	_is_playing = false
	_current_key = ""
	_canonical_key = ""
	_last_capture_p = -1.0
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
