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
	"ast_01", "ast_02", "ast_03", "ast_04",
	"def_01", "def_02", "def_03", "def_04",
	"sup_01", "sup_02", "sup_03", "sup_04",
	"rcn_01", "rcn_02", "rcn_03", "rcn_04",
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

	# 1. 34 unit 2D sprites
	var missing_sprites := 0
	for uid in UNIT_IDS:
		for team in ["p1", "p2"]:
			var p := "res://assets/sprites/units/unit_%s_%s.png" % [uid, team]
			if not FileAccess.file_exists(p):
				print("    [MISSING] %s" % p)
				missing_sprites += 1
	_check(missing_sprites == 0, "All 44 unit 2D sprites exist (missing=%d)" % missing_sprites)

	# 2. 22 comic portraits
	var missing_portraits := 0
	for uid in UNIT_IDS:
		var p := "res://assets/sprites/portraits/portrait_%s.png" % uid
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_portraits += 1
	_check(missing_portraits == 0, "All 22 comic portraits exist (missing=%d)" % missing_portraits)

	# 3. 14 cut-in hero busts
	var missing_cutins := 0
	for c in REQUIRED_CUTINS:
		var p := "res://assets/cutins/" + c
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_cutins += 1
	_check(missing_cutins == 0, "All 14 Super Cut-In PNGs exist (missing=%d)" % missing_cutins)

	# 4. 6 comic_*.gdshader shaders
	var missing_shaders := 0
	for sh in REQUIRED_SHADERS:
		var p := "res://shaders/" + sh
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_shaders += 1
	_check(missing_shaders == 0, "All 6 comic_*.gdshader files exist (missing=%d)" % missing_shaders)

	# 5. 16 required WAV audio files
	var missing_audio := 0
	for a in REQUIRED_AUDIO:
		var p := "res://assets/audio/" + a
		if not FileAccess.file_exists(p):
			print("    [MISSING] %s" % p)
			missing_audio += 1
	_check(missing_audio == 0, "All 16 required .wav audio files exist (missing=%d)" % missing_audio)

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
