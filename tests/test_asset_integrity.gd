extends RefCounted

# Suite 7 (V3): Asset integrity & static source hygiene lint.
# Checks:
#  1. All 34 unit 2D sprites (17 x p1/p2) exist.
#  2. All 17 comic portraits exist.
#  3. All 14 Super Cut-In hero busts exist.
#  4. All 6 comic_*.gdshader shaders exist.
#  5. All 16 required .wav audio files exist.
#  6. CJK fonts exist.
#  7. Zero non-ASCII characters in .gd, .py, .gdshader, .tscn files.

const UNIT_IDS: Array[String] = [
	"cmd_01",
	"reg_01", "reg_02", "reg_03", "reg_04", "reg_05",
	"ast_01", "ast_02", "ast_03", "ast_04", "ast_05",
	"def_01", "def_02", "def_03", "def_04", "def_05",
	"sup_01", "sup_02", "sup_03", "sup_04", "sup_05",
	"rcn_01", "rcn_02", "rcn_03", "rcn_04", "rcn_05",
]

const REQUIRED_CUTINS: Array[String] = [
	"cutin_cmd_scan.png",
	"cutin_cmd_cloak.png",
	"cutin_ast_01.png",
	"cutin_ast_02.png",
	"cutin_ast_03.png",
	"cutin_def_01.png",
	"cutin_def_02.png",
	"cutin_def_03.png",
	"cutin_rcn_01.png",
	"cutin_rcn_02.png",
	"cutin_rcn_03.png",
	"cutin_crd_emp.png",
	"cutin_crd_airstrike.png",
	"cutin_support.png",
]

const REQUIRED_SHADERS: Array[String] = [
	"comic_cel_unit.gdshader",
	"comic_speedlines.gdshader",
	"comic_halftone_bg.gdshader",
	"comic_impact_burst.gdshader",
	"comic_cutin_warp.gdshader",
	"comic_intel_overlay.gdshader",
]

const REQUIRED_AUDIO: Array[String] = [
	"sfx_wall_ricochet.wav",
	"sfx_empty_whiff.wav",
	"sfx_enemy_thud.wav",
	"sfx_shield_shatter.wav",
	"sfx_kill_static.wav",
	"sfx_aps_intercept.wav",
	"sfx_mine_detonate.wav",
	"sfx_mortar_fire.wav",
	"sfx_sniper_shot.wav",
	"sfx_flashbang.wav",
	"sfx_airstrike_alert.wav",
	"sfx_df_ping.wav",
	"sfx_relay_capture.wav",
	"sfx_graze_heartbeat.wav",
	"sfx_ui_click.wav",
	"amb_war_room.wav",
]

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func _collect_files(dir_path: String, exts: Array[String], out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.begins_with("."):
			fname = dir.get_next()
			continue
		var full := dir_path + "/" + fname
		if dir.current_is_dir():
			_collect_files(full, exts, out)
		else:
			for ext in exts:
				if fname.ends_with(ext):
					out.append(full)
					break
		fname = dir.get_next()
	dir.list_dir_end()

func run() -> Dictionary:
	_passed = 0
	_failed = 0

	# 1. All 52 unit 2D sprites + 52 animated 4x4 sprite sheets
	var missing_sprites := 0
	var missing_sheets := 0
	for uid in UNIT_IDS:
		for team in ["p1", "p2"]:
			var p := "res://assets/sprites/units/unit_%s_%s.png" % [uid, team]
			if not FileAccess.file_exists(p):
				print("    [MISSING] %s" % p)
				missing_sprites += 1
			var sp := "res://assets/sprites/units/sheet_%s_%s.png" % [uid, team]
			if not FileAccess.file_exists(sp):
				print("    [MISSING] %s" % sp)
				missing_sheets += 1
	_check(missing_sprites == 0, "All 52 unit 2D sprites exist (missing=%d)" % missing_sprites)
	_check(missing_sheets == 0, "All 52 animated 4x4 unit sprite sheets exist (missing=%d)" % missing_sheets)

	# 2. All 26 comic portraits
	var missing_portraits := 0
	for uid in UNIT_IDS:
		var p := "res://assets/sprites/portraits/portrait_%s.png" % uid
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_portraits += 1
	_check(missing_portraits == 0, "All 26 comic portraits exist (missing=%d)" % missing_portraits)

	# 3. 14 cut-in hero busts
	var missing_cutins := 0
	for c in REQUIRED_CUTINS:
		var p := "res://assets/cutins/" + c
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_cutins += 1
	_check(missing_cutins == 0, "All 14 Super Cut-In PNGs exist (missing=%d)" % missing_cutins)

	# 4. 6 comic_*.gdshader + 2 2XKO VFX/Post shaders
	var missing_shaders := 0
	for sh in REQUIRED_SHADERS:
		var p := "res://shaders/" + sh
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_shaders += 1
	for sh2 in ["vfx_2xko_cel.gdshader", "cutin_2xko_post.gdshader"]:
		var p2: String = "res://shaders/" + str(sh2)
		if not FileAccess.file_exists(p2):
			print("    [MISSING] %s" % p2)
			missing_shaders += 1
	_check(missing_shaders == 0, "All 8 comic + 2XKO .gdshader files exist (missing=%d)" % missing_shaders)

	# 4b. All 26 externally hand-crafted 2XKO painterly VFX flipbooks + 2 bespoke UI backdrops
	var missing_2xko := 0
	for fx in [
		"vfx_2xko_slash.png",
		"vfx_2xko_explosion.png",
		"vfx_2xko_beam.png",
		"vfx_2xko_emp.png",
		"vfx_2xko_radar.png",
		"vfx_2xko_shield.png",
		"vfx_2xko_vortex.png",
		"vfx_2xko_impact_frames.png",
		"vfx_2xko_scope.png",
		"vfx_2xko_bullet_pierce.png",
		"vfx_2xko_syringe.png",
		"vfx_2xko_mortar_shell.png",
		"vfx_2xko_flashbang.png",
		"vfx_2xko_claymore.png",
		"vfx_2xko_drone_drop.png",
		"vfx_2xko_grapple_zip.png",
		"vfx_2xko_compass_df.png",
		"vfx_2xko_radar_strip.png",
		"vfx_2xko_em_tag.png",
		"vfx_2xko_shock_ram.png",
		"vfx_2xko_aps_flak.png",
		"vfx_2xko_clock_rewind.png",
		"vfx_2xko_cloak_prism.png",
		"vfx_2xko_satellite.png",
		"vfx_2xko_laser_wall.png",
		"vfx_2xko_quad_swap.png",
	]:
		var fp: String = "res://assets/vfx/2xko/" + str(fx)
		if not FileAccess.file_exists(fp):
			print("    [MISSING] %s" % fp)
			missing_2xko += 1
	for bgf in ["bg_main_menu.png", "bg_battle_warroom.png"]:
		var bp: String = "res://assets/ui/" + str(bgf)
		if not FileAccess.file_exists(bp):
			print("    [MISSING] %s" % bp)
			missing_2xko += 1
	_check(missing_2xko == 0, "All 26 2XKO VFX flipbooks + 2 UI backdrops exist (missing=%d)" % missing_2xko)

	# 5. All 24 studio WAV audio files (16 core + 8 2XKO/footstep SFX)
	var missing_audio := 0
	for a in REQUIRED_AUDIO:
		var p := "res://assets/audio/" + a
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_audio += 1
	for a2 in [
		"sfx_super_flash.wav",
		"sfx_blade_slash.wav",
		"sfx_heal_syringe.wav",
		"sfx_emp_overload.wav",
		"sfx_chrono_rewind.wav",
		"sfx_orbital_lance.wav",
		"sfx_grapple_zip.wav",
		"sfx_footstep.wav",
	]:
		var p2: String = "res://assets/audio/" + str(a2)
		if not FileAccess.file_exists(p2):
			print("    [MISSING] %s" % p2)
			missing_audio += 1
	_check(missing_audio == 0, "All 24 studio .wav audio files exist (missing=%d)" % missing_audio)

	# 6. CJK fonts
	var has_font := FileAccess.file_exists("res://assets/fonts/msjh.ttc") or FileAccess.file_exists("res://assets/fonts/msjhbd.ttc")
	_check(has_font, "At least one CJK .ttc font exists in assets/fonts/")

	# 7. Static lint: zero non-ASCII chars in .gd, .py, .gdshader, .tscn
	var src_files: Array[String] = []
	for root in ["res://scripts", "res://scenes", "res://shaders", "res://tools", "res://tests"]:
		_collect_files(root, [".gd", ".py", ".gdshader", ".tscn"], src_files)

	var non_ascii_files := 0
	for path in src_files:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var content := f.get_as_text()
		f.close()
		for i in range(content.length()):
			var code := content.unicode_at(i)
			if code > 127:
				print("    [NON-ASCII] %s (char code %d)" % [path, code])
				non_ascii_files += 1
				break

	_check(non_ascii_files == 0, "Zero non-ASCII characters in %d source files (violations=%d)" % [src_files.size(), non_ascii_files])

	return {"passed": _passed, "failed": _failed}
