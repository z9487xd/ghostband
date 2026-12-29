class_name VFX2DChoreographer
extends Node2D

# Crisp kinetic 2D tactical comic VFX engine.
# Every unit skill, tactical card, and blind-fire hit cue has its own distinct
# multi-stage visual signature -- ZERO generic yellow explosion blobs!

const SUPPORTED_KEYS: Array[String] = [
	# 26 unit skills
	"CMD-01", "REG-01", "REG-02", "REG-03", "REG-04", "REG-05",
	"AST-01", "AST-02", "AST-03", "AST-04", "AST-05",
	"DEF-01", "DEF-02", "DEF-03", "DEF-04", "DEF-05",
	"SUP-01", "SUP-02", "SUP-03", "SUP-04", "SUP-05",
	"RCN-01", "RCN-02", "RCN-03", "RCN-04", "RCN-05",
	# 10 global strategic tactical cards
	"CRD-01", "CRD-02", "CRD-03", "CRD-04", "CRD-05",
	"CRD-06", "CRD-07", "CRD-08", "CRD-09", "CRD-10",
	# Combat & intel cues
	"BASIC_ATTACK", "EMPTY_WHIFF", "WALL_RICOCHET", "ENEMY_THUD",
	"SHIELD_SHATTER", "KILL_STATIC", "APS_INTERCEPT",
	"MINE_DETONATE", "CONTACT_COLLISION", "RELAY_PULSE", "GRAZE_SLOWMO"
]

var _camera_rig: Node2D
var _graze_active: bool = false
var _replay_mode: bool = false
var _font_bold: Font = null
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	if ResourceLoader.exists("res://assets/fonts/msjhbd.ttc"):
		_font_bold = load("res://assets/fonts/msjhbd.ttc")

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		var s := str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
		if not s.is_empty() and s != key:
			return s
	return fallback if fallback != "" else key

func setup(camera_rig: Node2D) -> void:
	_camera_rig = camera_rig

func set_replay_mode(enabled: bool) -> void:
	_replay_mode = enabled
	if _replay_mode:
		Engine.time_scale = 1.0
		_graze_active = false

func clear_all_vfx() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	Engine.time_scale = 1.0
	_graze_active = false

func get_supported_vfx_keys() -> Array[String]:
	return SUPPORTED_KEYS.duplicate()

func play_batch(events: Array) -> int:
	var count: int = 0
	for ev in events:
		if ev is Dictionary:
			if play_event(ev as Dictionary) != null:
				count += 1
	return count

func play_event(ev: Dictionary) -> Node2D:
	if bool(ev.get("graze", false)):
		spawn_by_key("GRAZE_SLOWMO", Contracts.arr_to_vec(ev.get("pos", [3, 3])), Contracts.arr_to_vec(ev.get("pos", [3, 3])), ev)

	var etype := str(ev.get("type", ""))
	var origin := Contracts.arr_to_vec(ev.get("from", ev.get("origin", ev.get("turret_pos", [-1, -1]))))
	var target := Contracts.arr_to_vec(ev.get("to", ev.get("target", ev.get("center", ev.get("target_center", ev.get("pos", origin))))))
	if origin.x < 0:
		origin = target if target.x >= 0 else Vector2i(3, 3)
	if target.x < 0:
		target = origin

	if etype == "BLIND_FIRE_AUDIO":
		var cue := int(ev.get("audio_cue", Contracts.AudioCue.EMPTY_WHIFF))
		return spawn_by_key(_cue_to_key(cue), origin, target, ev)

	if etype == "MORTAR_RESULT":
		var hits := int(ev.get("enemy_hit_count", 0))
		var cue := int(ev.get("audio_cue", Contracts.AudioCue.EMPTY_WHIFF))
		var extra := ev.duplicate(true)
		extra["mortar_hits"] = hits
		return spawn_by_key(_cue_to_key(cue), origin, target, extra)

	var key := str(ev.get("vfx_key", ""))
	if key.is_empty():
		if etype == "SKILL_CAST":
			key = str(ev.get("def_id", "CMD-01"))
		elif etype == "CARD_PLAYED":
			key = str(ev.get("card_id", ""))
		elif etype == "SNIPER_SHOT":
			key = "AST-02"
		elif etype == "MORTAR_FIRE":
			key = "AST-01"
		elif etype == "FLASHBANG":
			key = "AST-03"
		elif etype == "AIRSTRIKE_DETONATE":
			key = "CRD-07"
		elif etype in SUPPORTED_KEYS:
			key = etype

	if key.is_empty():
		return null
	return spawn_by_key(key, origin, target, ev)

func _cue_to_key(cue: int) -> String:
	match cue:
		Contracts.AudioCue.KILL_STATIC:
			return "KILL_STATIC"
		Contracts.AudioCue.SHIELD_SHATTER:
			return "SHIELD_SHATTER"
		Contracts.AudioCue.ENEMY_THUD:
			return "ENEMY_THUD"
		Contracts.AudioCue.WALL_RICOCHET:
			return "WALL_RICOCHET"
		_:
			return "EMPTY_WHIFF"

func spawn_by_key(vfx_key: String, origin_cell: Vector2i, target_cell: Vector2i, extra: Dictionary = {}) -> Node2D:
	var a: Vector2 = View2DContracts.cell_to_local(origin_cell)
	var b: Vector2 = View2DContracts.cell_to_local(target_cell)

	var root := Node2D.new()
	root.name = "VFX2D_" + vfx_key.replace("-", "_")
	root.z_index = 25
	add_child(root)

	var life := 1.2
	var skill_id := str(extra.get("skill_id", ""))

	match vfx_key:
		# === COMMANDER ===
		"CMD-01":
			if skill_id == "cmd_cloak":
				_fx_hex_dome(root, b, 68.0, View2DContracts.COL_DF, View2DContracts.COL_P1_MAIN, 0.72)
				_fx_callout(root, b, _tr("vfx.cmd_cloak"), View2DContracts.COL_DF)
			else:
				_fx_orbital_scan(root, b, 288.0, View2DContracts.COL_DF, 0.85)
				_fx_callout(root, b, _tr("vfx.cmd_scan"), View2DContracts.COL_DF)
				_shake(0.28, Vector2.DOWN)

		# === ASSAULT ===
		"AST-01":
			_fx_parabolic_shell(root, a, b, Color("#E63946"), 0.24)
			_fx_tactical_blast(root, b, 152.0, Color("#E63946"), Color("#FF6B35"), true, 0.22)
			_fx_callout(root, b, _tr("vfx.mortar"), Color("#FF6B35"))
			_shake(0.65, (b - a).normalized())
			life = 1.45

		"AST-02":
			_fx_rail_beam(root, a, b, View2DContracts.COL_P2_MAIN, Color("#F8FAFC"), 14.0, 0.42)
			_fx_sparks(root, a, 8, Color("#F8FAFC"), 56.0)
			_fx_sparks(root, b, 12, View2DContracts.COL_P2_MAIN, 95.0)
			_fx_expanding_ring(root, b, 12.0, 68.0, View2DContracts.COL_P2_MAIN, 5.0, 0.34)
			_fx_callout(root, (a + b) * 0.5, _tr("vfx.sniper"), View2DContracts.COL_P2_MAIN)
			_shake(0.45, (b - a).normalized())

		"AST-03":
			_fx_parabolic_shell(root, a, b, Color("#E2E8F0"), 0.16)
			_fx_flashbang_burst(root, b, 165.0, 0.14)
			_fx_callout(root, b, _tr("vfx.flashbang"), Color("#F8FAFC"))
			_shake(0.40, Vector2.UP)

		"AST-04":
			_fx_rail_beam(root, a, b, Color("#F43F5E"), Color("#F8FAFC"), 11.0, 0.36)
			_fx_hit_slash(root, b, Color("#F43F5E"), 72.0)
			_fx_sparks(root, b, 12, Color("#F8FAFC"), 92.0)
			_fx_callout(root, b, _tr("vfx.shadow_blink"), Color("#F43F5E"))
			_shake(0.42, (b - a).normalized())

		"AST-05": # EM Siphon Nova: 5x5 crimson-cyan capacitor nova + siphoning arcs!
			_fx_expanding_ring(root, a, 24.0, 230.0, Color("#F43F5E"), 9.0, 0.58)
			_fx_lightning_burst(root, a, 12, 185.0, View2DContracts.COL_DF, 0.52)
			_fx_heal_effect(root, a, Color("#10B981"), Color("#6EE7B7"))
			_fx_callout(root, a, _tr("vfx.em_siphon"), Color("#F43F5E"))
			_shake(0.48, Vector2.UP)

		# === DEFENSE ===
		"DEF-01":
			_fx_hex_dome(root, a, 64.0, View2DContracts.COL_DF, Color("#F8FAFC"), 0.68)
			_fx_lightning_burst(root, a, 8, 72.0, View2DContracts.COL_DF, 0.45)
			_fx_callout(root, a, _tr("vfx.reflect"), View2DContracts.COL_DF)

		"DEF-02":
			_fx_hex_dome(root, a, 152.0, Color("#6366F1"), Color("#A5B4FC"), 0.85)
			_fx_expanding_ring(root, a, 20.0, 168.0, Color("#818CF8"), 5.5, 0.65)
			_fx_callout(root, a, _tr("vfx.jammer"), Color("#A5B4FC"))

		"DEF-03":
			_fx_expanding_ring(root, a, 18.0, 180.0, View2DContracts.COL_DF, 5.0, 0.55)
			_fx_callout(root, a, _tr("vfx.aps"), View2DContracts.COL_DF)

		"DEF-04":
			_fx_expanding_ring(root, a, 20.0, 210.0, Color("#F97316"), 10.0, 0.52)
			_fx_expanding_ring(root, a, 14.0, 165.0, View2DContracts.COL_DF, 6.0, 0.44)
			_fx_sparks(root, a, 14, Color("#F97316"), 145.0)
			_fx_callout(root, a, _tr("vfx.shock_ram"), Color("#F97316"))
			_shake(0.60, Vector2.DOWN)

		"DEF-05": # Chrono-Anchor Shield: cyan gyroscopic phase rings + anchor tether!
			_fx_rail_beam(root, a, b, View2DContracts.COL_DF, Color("#F8FAFC"), 7.0, 0.40)
			_fx_hex_dome(root, b, 68.0, View2DContracts.COL_DF, Color("#F2B705"), 0.78)
			_fx_expanding_ring(root, b, 86.0, 18.0, View2DContracts.COL_DF, 6.0, 0.48)
			_fx_callout(root, b, _tr("vfx.chrono_anchor"), View2DContracts.COL_DF)

		"APS_INTERCEPT":
			_fx_rail_beam(root, a, b, View2DContracts.COL_DF, Color("#F8FAFC"), 10.0, 0.34)
			_fx_tactical_blast(root, b, 92.0, View2DContracts.COL_DF, Color("#F8FAFC"), false, 0.0)
			_fx_callout(root, b, _tr("vfx.aps_intercept"), View2DContracts.COL_DF)
			_shake(0.35, Vector2.UP)

		# === SUPPORT & REGULARS ===
		"SUP-01":
			_fx_laser_fan(root, b, View2DContracts.COL_P2_MAIN, 62.0, 0.65)
			_fx_callout(root, b, _tr("vfx.mine_set"), View2DContracts.COL_P2_MAIN)

		"SUP-02":
			_fx_heal_effect(root, b, Color("#10B981"), Color("#6EE7B7"))
			_fx_callout(root, b, _tr("vfx.drone"), Color("#6EE7B7"))

		"SUP-03": # Active 5x5 Mobility Grid: expanding jade-teal surge rings + chevrons!
			_fx_expanding_ring(root, a, 24.0, 232.0, View2DContracts.COL_P1_MAIN, 8.0, 0.60)
			_fx_speed_chevrons(root, a, View2DContracts.COL_P1_MAIN, 0.65)
			_fx_callout(root, a, _tr("vfx.rappel"), View2DContracts.COL_P1_MAIN)

		"SUP-04":
			_fx_rail_beam(root, a, b, View2DContracts.COL_P1_MAIN, View2DContracts.COL_DF, 12.0, 0.52)
			_fx_expanding_ring(root, a, 18.0, 96.0, View2DContracts.COL_P1_MAIN, 6.0, 0.44)
			_fx_expanding_ring(root, b, 18.0, 118.0, View2DContracts.COL_DF, 7.0, 0.54)
			_fx_callout(root, b, _tr("vfx.tac_extraction"), View2DContracts.COL_P1_MAIN)

		"SUP-05": # Med Sweep Wave: 3x3 emerald heal + cyan enemy identification sweep!
			_fx_heal_effect(root, a, Color("#10B981"), Color("#6EE7B7"))
			_fx_orbital_scan(root, a, 288.0, Color("#34D399"), 0.78)
			_fx_callout(root, a, _tr("vfx.med_sweep_wave"), Color("#6EE7B7"))

		"REG-02":
			_fx_heal_effect(root, b, Color("#10B981"), Color("#A7F3D0"))
			_fx_callout(root, b, _tr("vfx.medic"), Color("#A7F3D0"))

		"REG-01", "REG-03", "REG-04", "REG-05":
			_fx_expanding_ring(root, a, 16.0, 72.0, View2DContracts.COL_P1_MAIN, 4.0, 0.40)

		# === RECON ===
		"RCN-01":
			_fx_radar_sweep(root, a, 240.0, View2DContracts.COL_DF, 0.72)
			_fx_callout(root, a, _tr("vfx.df"), View2DContracts.COL_DF)

		"RCN-02":
			_fx_sar_strip(root, a, str(extra.get("axis", "row")), View2DContracts.COL_DF, 0.70)
			_fx_callout(root, a, _tr("vfx.sar"), View2DContracts.COL_DF)

		"RCN-03":
			_fx_rail_beam(root, a, b, Color("#EC4899"), Color("#F8FAFC"), 6.0, 0.35)
			_fx_lock_reticle(root, b, Color("#EC4899"), 0.65)
			_fx_callout(root, b, _tr("vfx.em_tag"), Color("#F472B6"))

		"RCN-04":
			_fx_orbital_scan(root, b, 288.0, View2DContracts.COL_DF, 0.80)
			_fx_lightning_burst(root, b, 10, 86.0, Color("#A855F7"), 0.58)
			_fx_callout(root, b, _tr("vfx.high_alt_sweep"), Color("#C084FC"))

		"RCN-05": # Remote Jam Lock: 5-tile sniper-jam beam + violet-cyan lock & lightning!
			_fx_rail_beam(root, a, b, Color("#A855F7"), View2DContracts.COL_DF, 9.0, 0.40)
			_fx_lock_reticle(root, b, Color("#A855F7"), 0.68)
			_fx_lightning_burst(root, b, 10, 76.0, View2DContracts.COL_DF, 0.50)
			_fx_callout(root, b, _tr("vfx.remote_jam_lock"), Color("#C084FC"))

		# === ALL 10 GLOBAL STRATEGIC TACTICAL CARDS ===
		"CRD-01": # Orbital Omniscan (GLOBAL): full-board sweeping true-sight scan!
			_fx_orbital_scan(root, Vector2.ZERO, 768.0, View2DContracts.COL_DF, 0.95)
			_fx_callout(root, Vector2.ZERO, _tr("vfx.scan"), View2DContracts.COL_DF)
			_shake(0.32, Vector2.DOWN)

		"CRD-02": # Global Optical Cloak (GLOBAL): team-wide stealth prism wash!
			_fx_hex_dome(root, Vector2.ZERO, 380.0, View2DContracts.COL_P1_MAIN, View2DContracts.COL_DF, 0.88)
			_fx_callout(root, Vector2.ZERO, _tr("vfx.cmd_cloak"), View2DContracts.COL_P1_MAIN)

		"CRD-03": # Global Neural Collapse (GLOBAL): full-board violet/crimson EMP crush!
			_fx_global_silence(root, 0.85)
			_fx_emp_blast(root, Vector2.ZERO, 360.0, 0.88)
			_fx_callout(root, Vector2.ZERO, _tr("vfx.silence"), View2DContracts.COL_P2_MAIN)
			_shake(0.50, Vector2.UP)

		"CRD-04": # Chronos Telemetry Rewind (GLOBAL): contracting cyan time-rewind rings!
			_fx_expanding_ring(root, Vector2.ZERO, 390.0, 24.0, View2DContracts.COL_DF, 9.0, 0.72)
			_fx_expanding_ring(root, Vector2.ZERO, 260.0, 18.0, Color("#F2B705"), 6.0, 0.62)
			_fx_callout(root, Vector2.ZERO, _tr("vfx.chrono_rewind"), View2DContracts.COL_DF)

		"CRD-05": # Dual Air-Bridge Rift: twin glowing warp portals!
			_fx_hex_dome(root, b, 64.0, Color("#A855F7"), View2DContracts.COL_DF, 0.85)
			_fx_expanding_ring(root, b, 14.0, 96.0, Color("#A855F7"), 7.0, 0.65)
			_fx_callout(root, b, _tr("vfx.rift_warp"), Color("#C084FC"))

		"CRD-06": # Laser Containment Wall: 5-cell crimson plasma barrier!
			_fx_sar_strip(root, b, str(extra.get("axis", "row")), View2DContracts.COL_P2_MAIN, 0.78)
			_fx_callout(root, b, _tr("vfx.laser_wall"), View2DContracts.COL_P2_MAIN)
			_shake(0.35, Vector2.RIGHT)

		"CRD-07": # Theater Cataclysm 4x4: massive immediate 4x4 orbital carpet bombardment!
			for idx in range(4):
				var off := Vector2(float(idx % 2) * 192.0 + 48.0, float(int(idx / 2)) * 192.0 + 48.0)
				_fx_tactical_blast(root, b + off, 145.0, Color("#E63946"), Color("#FF6B35"), true, float(idx) * 0.08)
			_fx_callout(root, b + Vector2(144, 144), _tr("vfx.airstrike_boom"), View2DContracts.COL_P2_MAIN)
			_shake(0.75, Vector2.DOWN)
			life = 1.55

		"CRD-08": # Quadrant Phase Inversion: board-wide phase swap shock!
			_fx_expanding_ring(root, Vector2.ZERO, 24.0, 420.0, Color("#F4A261"), 10.0, 0.68)
			_fx_lightning_burst(root, Vector2.ZERO, 14, 340.0, View2DContracts.COL_DF, 0.60)
			_fx_callout(root, Vector2.ZERO, _tr("vfx.quadrant_swap"), Color("#F4A261"))
			_shake(0.45, Vector2.LEFT)

		"CRD-09": # Orbital Kinetic Rod: blinding vertical tungsten spear from orbit!
			_fx_rail_beam(root, b + Vector2(90, -520), b, Color("#F2B705"), Color("#F8FAFC"), 20.0, 0.55)
			_fx_tactical_blast(root, b, 130.0, Color("#F2B705"), Color("#E63946"), true, 0.06)
			_fx_callout(root, b, _tr("vfx.orbital_rod"), Color("#F2B705"))
			_shake(0.70, Vector2.DOWN)

		"CRD-10": # Theater Nanite Overhaul: golden-teal global squad restoration!
			_fx_heal_effect(root, Vector2.ZERO, Color("#10B981"), Color("#F2B705"))
			_fx_overclock_surge(root, Vector2.ZERO, 0.80)
			_fx_callout(root, Vector2(0, -30), _tr("vfx.medkit"), Color("#6EE7B7"))

		# === BASIC ATTACK & 5 BLIND-FIRE HIT FEEDBACK CUES (NO YELLOW BLOBS!) ===
		"BASIC_ATTACK":
			_fx_rail_beam(root, a, b, Color("#F8FAFC"), View2DContracts.COL_P1_MAIN, 7.0, 0.22)
			_fx_sparks(root, b, 6, Color("#F8FAFC"), 48.0)

		"ENEMY_THUD": # Crisp crimson hit X-slash + red shock ring + directional sparks!
			var mhits := int(extra.get("mortar_hits", -1))
			_fx_hit_slash(root, b, View2DContracts.COL_P2_MAIN, 58.0)
			_fx_expanding_ring(root, b, 12.0, 74.0, View2DContracts.COL_P2_MAIN, 6.0, 0.36)
			_fx_sparks(root, b, 10, View2DContracts.COL_P2_MAIN, 72.0)
			var txt := (_tr("vfx.mortar_hits") % mhits) if mhits > 0 else _tr("vfx.hit")
			_fx_callout(root, b + Vector2(0, -18), txt, View2DContracts.COL_P2_MAIN)
			_shake(0.30, Vector2.UP)

		"SHIELD_SHATTER": # Shattering electric cyan hex glass shards + blue arcs!
			_fx_shatter_shards(root, b, View2DContracts.COL_DF, 14, 105.0)
			_fx_lightning_burst(root, b, 8, 82.0, View2DContracts.COL_DF, 0.42)
			_fx_expanding_ring(root, b, 14.0, 88.0, View2DContracts.COL_DF, 6.0, 0.38)
			_fx_callout(root, b + Vector2(0, -18), _tr("vfx.shield_shatter"), View2DContracts.COL_DF)
			_shake(0.38, Vector2.RIGHT)

		"KILL_STATIC": # Crimson static shatter + dark wreckage smoke + broken red shards!
			_fx_tactical_blast(root, b, 108.0, View2DContracts.COL_P2_MAIN, Color("#F8FAFC"), true, 0.0)
			_fx_shatter_shards(root, b, View2DContracts.COL_P2_MAIN, 14, 115.0)
			_fx_callout(root, b + Vector2(0, -24), _tr("vfx.kill"), View2DContracts.COL_P2_MAIN)
			_shake(0.55, Vector2.UP)

		"WALL_RICOCHET": # Crisp silver-amber metallic sparks bouncing off wall!
			_fx_sparks(root, b, 10, Color("#F59E0B"), 76.0)
			_fx_callout(root, b + Vector2(0, -14), _tr("vfx.ricochet"), Color("#F59E0B"))

		"EMPTY_WHIFF": # Subtle cool-grey dust puff
			_fx_smoke_puff(root, b, 30.0, Color(0.55, 0.62, 0.72, 0.62), 0.38)
			_fx_callout(root, b + Vector2(0, -10), _tr("vfx.whiff"), Color("#94A3B8"))

		"MINE_DETONATE": # Directional crimson/white shrapnel needle burst + shockwave + smoke!
			_fx_shrapnel_burst(root, b, 145.0, View2DContracts.COL_P2_MAIN)
			_fx_callout(root, b, _tr("vfx.mine_boom"), View2DContracts.COL_P2_MAIN)
			_shake(0.65, Vector2.UP)

		"CONTACT_COLLISION":
			_fx_lock_reticle(root, b, View2DContracts.COL_P2_MAIN, 0.60)
			_fx_callout(root, b, _tr("vfx.collision"), View2DContracts.COL_P2_MAIN)
			_shake(0.28, Vector2.LEFT)

		"RELAY_PULSE":
			_fx_radar_sweep(root, a, 160.0, View2DContracts.COL_DF, 0.60)

		"GRAZE_SLOWMO":
			_fx_expanding_ring(root, b, 16.0, 130.0, Color("#F8FAFC"), 6.0, 0.60)
			_fx_callout(root, b, _tr("vfx.graze"), Color("#F8FAFC"))
			_trigger_graze_slowmo()

		_:
			_fx_expanding_ring(root, b, 16.0, 80.0, View2DContracts.COL_P1_MAIN, 5.0, 0.40)

	var tw := root.create_tween()
	tw.tween_interval(life)
	tw.tween_callback(root.queue_free)
	return root

# ============================================================================
# CRISP KINETIC 2D TACTICAL VFX COMPOSERS (ZERO YELLOW BLOBS!)
# ============================================================================

func _add_ink_poly(parent: Node2D, pos: Vector2, pts: PackedVector2Array, fill_col: Color, ink_w: float = 3.5) -> Polygon2D:
	var p := Polygon2D.new()
	p.position = pos
	p.polygon = pts
	p.color = fill_col
	parent.add_child(p)
	if ink_w > 0.0:
		var ol := Line2D.new()
		ol.points = pts
		ol.closed = true
		ol.width = ink_w
		ol.default_color = View2DContracts.COL_INK
		p.add_child(ol)
	return p

func _fx_tactical_blast(parent: Node2D, pos: Vector2, radius: float, outer_col: Color, ember_col: Color, with_smoke: bool, delay: float) -> void:
	# Stage 1: Sharp shockwave ring + brief white-hot core flash (NOT a yellow star blob!)
	var run_fn := func() -> void:
		if not is_instance_valid(parent):
			return
		_fx_expanding_ring(parent, pos, 14.0, radius * 1.12, outer_col, 9.0, 0.36)
		_fx_expanding_ring(parent, pos, 10.0, radius * 0.78, ember_col, 5.0, 0.26)
		var core_pts := PackedVector2Array()
		for i in range(12):
			var a := TAU * float(i) / 12.0
			core_pts.append(Vector2(cos(a), sin(a)) * (radius * 0.24))
		var core := _add_ink_poly(parent, pos, core_pts, Color("#F8FAFC"), 3.0)
		var ctw := parent.create_tween()
		ctw.tween_property(core, "scale", Vector2(1.5, 1.5), 0.09)
		ctw.parallel().tween_property(core, "modulate:a", 0.0, 0.16)
		# Stage 2: 14 sharp radial debris & ember streaks
		for i in range(14):
			var a := TAU * float(i) / 14.0 + _rng.randf_range(-0.18, 0.18)
			var dir := Vector2(cos(a), sin(a))
			var col := outer_col if i % 3 == 0 else (ember_col if i % 3 == 1 else Color("#334155"))
			var st := _add_ink_poly(parent, pos, PackedVector2Array([Vector2(0, -3.5), Vector2(28, 0), Vector2(0, 3.5), Vector2(-6, 0)]), col, 2.0)
			st.rotation = a
			var stw := parent.create_tween()
			stw.set_parallel(true)
			stw.tween_property(st, "position", pos + dir * radius * _rng.randf_range(0.65, 1.25), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			stw.tween_property(st, "modulate:a", 0.0, 0.42)
		# Stage 3: Rising ink-outlined charcoal tactical smoke plumes
		if with_smoke:
			for i in range(7):
				var ang := TAU * float(i) / 7.0 + _rng.randf_range(-0.25, 0.25)
				var off := Vector2(cos(ang), sin(ang)) * radius * _rng.randf_range(0.18, 0.65)
				var shade := Color(0.16, 0.19, 0.25, 0.88) if i % 2 == 0 else Color(0.24, 0.28, 0.36, 0.84)
				_fx_smoke_puff(parent, pos + off, radius * _rng.randf_range(0.22, 0.36), shade, 0.72, 0.06)

	if delay > 0.001:
		var dtw := parent.create_tween()
		dtw.tween_interval(delay)
		dtw.tween_callback(run_fn)
	else:
		run_fn.call()

func _fx_flashbang_burst(parent: Node2D, pos: Vector2, radius: float, delay: float) -> void:
	var run_fn := func() -> void:
		if not is_instance_valid(parent):
			return
		_fx_expanding_ring(parent, pos, 16.0, radius * 1.15, Color("#F8FAFC"), 11.0, 0.36)
		_fx_expanding_ring(parent, pos, 12.0, radius * 0.85, View2DContracts.COL_DF, 6.0, 0.44)
		for i in range(12):
			var a := TAU * float(i) / 12.0
			var ray := Line2D.new()
			ray.width = 5.0 if i % 2 == 0 else 3.0
			ray.default_color = Color("#F8FAFC")
			ray.points = PackedVector2Array([pos + Vector2(cos(a), sin(a)) * 18.0, pos + Vector2(cos(a), sin(a)) * (radius * 0.95)])
			parent.add_child(ray)
			var tw := parent.create_tween()
			tw.tween_property(ray, "modulate:a", 0.0, 0.32)
	if delay > 0.001:
		var dtw := parent.create_tween()
		dtw.tween_interval(delay)
		dtw.tween_callback(run_fn)
	else:
		run_fn.call()

func _fx_shrapnel_burst(parent: Node2D, pos: Vector2, radius: float, col: Color) -> void:
	_fx_expanding_ring(parent, pos, 14.0, radius, col, 8.0, 0.34)
	for i in range(16):
		var a := TAU * float(i) / 16.0 + _rng.randf_range(-0.12, 0.12)
		var dir := Vector2(cos(a), sin(a))
		var nd := _add_ink_poly(parent, pos, PackedVector2Array([Vector2(0, -2.5), Vector2(32, 0), Vector2(0, 2.5)]), col if i % 2 == 0 else Color("#F8FAFC"), 1.5)
		nd.rotation = a
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(nd, "position", pos + dir * radius * _rng.randf_range(0.7, 1.25), 0.34).set_ease(Tween.EASE_OUT)
		tw.tween_property(nd, "modulate:a", 0.0, 0.36)
	for i in range(5):
		var ang := TAU * float(i) / 5.0
		_fx_smoke_puff(parent, pos + Vector2(cos(ang), sin(ang)) * 35.0, 32.0, Color(0.18, 0.21, 0.28, 0.85), 0.65, 0.04)

func _fx_hit_slash(parent: Node2D, pos: Vector2, col: Color, size: float) -> void:
	for ang_d in [-42.0, 42.0]:
		var sl := _add_ink_poly(parent, pos, PackedVector2Array([
			Vector2(-size, 0), Vector2(0, -8), Vector2(size, 0), Vector2(0, 8)
		]), col, 2.5)
		sl.rotation_degrees = ang_d
		sl.scale = Vector2(0.2, 0.2)
		var tw := create_tween()
		tw.tween_property(sl, "scale", Vector2(1.15, 1.15), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(sl, "modulate:a", 0.0, 0.26)

func _fx_smoke_puff(parent: Node2D, pos: Vector2, rad: float, col: Color, dur: float, delay: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var a := TAU * float(i) / 10.0
		pts.append(Vector2(cos(a), sin(a)) * rad * _rng.randf_range(0.84, 1.16))
	var puff := _add_ink_poly(parent, pos, pts, col, 3.5)
	puff.scale = Vector2(0.28, 0.28)
	puff.visible = (delay <= 0.001)
	var tw := parent.create_tween()
	if delay > 0.001:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void:
			if is_instance_valid(puff):
				puff.visible = true
		)
	tw.set_parallel(true)
	tw.tween_property(puff, "scale", Vector2(1.25, 1.25), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(puff, "position:y", pos.y - 26.0, dur)
	tw.tween_property(puff, "modulate:a", 0.0, dur)

func _fx_smoke_screen(parent: Node2D, center: Vector2, spread: float, dur: float) -> void:
	for i in range(12):
		var ang := TAU * float(i) / 12.0
		var r := spread * _rng.randf_range(0.15, 0.82)
		var shade := Color(0.24, 0.30, 0.38, 0.90) if i % 2 == 0 else Color(0.36, 0.42, 0.52, 0.85)
		_fx_smoke_puff(parent, center + Vector2(cos(ang), sin(ang)) * r, _rng.randf_range(34.0, 56.0), shade, dur, float(i) * 0.025)

func _fx_emp_blast(parent: Node2D, center: Vector2, radius: float, dur: float) -> void:
	_fx_hex_dome(parent, center, radius, View2DContracts.COL_DF, Color("#6366F1"), dur)
	_fx_expanding_ring(parent, center, 16.0, radius * 1.18, View2DContracts.COL_DF, 8.0, dur * 0.72)
	_fx_expanding_ring(parent, center, 12.0, radius * 0.90, Color("#818CF8"), 5.0, dur * 0.60)
	_fx_lightning_burst(parent, center, 14, radius * 1.12, View2DContracts.COL_DF, dur * 0.82)
	for i in range(7):
		var bar := Polygon2D.new()
		var y_off := float(i - 3) * 34.0
		var w := _rng.randf_range(120.0, 270.0)
		bar.position = center + Vector2(_rng.randf_range(-20.0, 20.0), y_off)
		bar.polygon = PackedVector2Array([Vector2(-w * 0.5, -4), Vector2(w * 0.5, -4), Vector2(w * 0.5, 4), Vector2(-w * 0.5, 4)])
		bar.color = Color("#F8FAFC") if i % 2 == 0 else View2DContracts.COL_DF
		parent.add_child(bar)
		var tw := create_tween()
		tw.tween_property(bar, "position:x", bar.position.x + _rng.randf_range(-42.0, 42.0), dur * 0.45)
		tw.parallel().tween_property(bar, "modulate:a", 0.0, dur * 0.55)

func _fx_lightning_burst(parent: Node2D, center: Vector2, count: int, max_len: float, col: Color, dur: float) -> void:
	for i in range(count):
		var ang := TAU * float(i) / float(count) + _rng.randf_range(-0.22, 0.22)
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var pts := PackedVector2Array([center])
		for seg in range(1, 6):
			pts.append(center + dir * (max_len * float(seg) / 5.0) + perp * _rng.randf_range(-18.0, 18.0))
		var bolt := Line2D.new()
		bolt.points = pts
		bolt.width = 4.5 if i % 2 == 0 else 2.5
		bolt.default_color = Color("#F8FAFC") if i % 3 == 0 else col
		parent.add_child(bolt)
		var tw := create_tween()
		tw.tween_interval(dur * 0.35)
		tw.tween_property(bolt, "modulate:a", 0.0, dur * 0.65)

func _fx_rail_beam(parent: Node2D, a: Vector2, b: Vector2, outer_col: Color, core_col: Color, width: float, dur: float) -> void:
	var outer := Line2D.new()
	outer.points = PackedVector2Array([a, b])
	outer.width = width + 6.0
	outer.default_color = View2DContracts.COL_INK
	parent.add_child(outer)
	var mid := Line2D.new()
	mid.points = PackedVector2Array([a, b])
	mid.width = width
	mid.default_color = outer_col
	parent.add_child(mid)
	var core := Line2D.new()
	core.points = PackedVector2Array([a, b])
	core.width = width * 0.42
	core.default_color = core_col
	parent.add_child(core)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(outer, "width", 0.0, dur)
	tw.tween_property(mid, "width", 0.0, dur)
	tw.tween_property(core, "width", 0.0, dur)
	tw.tween_property(outer, "modulate:a", 0.0, dur)

func _fx_parabolic_shell(parent: Node2D, a: Vector2, b: Vector2, col: Color, dur: float) -> void:
	var shell := _add_ink_poly(parent, a, PackedVector2Array([Vector2(0, -12), Vector2(8, 8), Vector2(-8, 8)]), col, 3.0)
	var trail := Line2D.new()
	trail.width = 5.0
	trail.default_color = Color(col.r, col.g, col.b, 0.72)
	parent.add_child(trail)
	var peak := (a + b) * 0.5 + Vector2(0, -140.0)
	var tw := parent.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(shell) or not is_instance_valid(trail):
			return
		var cur := a.lerp(peak, t).lerp(peak.lerp(b, t), t)
		shell.position = cur
		trail.add_point(cur)
	, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(shell):
			shell.visible = false
		if is_instance_valid(trail) and is_instance_valid(parent):
			var ftw := parent.create_tween()
			ftw.tween_property(trail, "modulate:a", 0.0, 0.25)
	)

func _fx_expanding_ring(parent: Node2D, pos: Vector2, r0: float, r1: float, col: Color, width: float, dur: float) -> void:
	var ring := Line2D.new()
	ring.position = pos
	ring.width = width
	ring.closed = true
	ring.default_color = col
	var pts := PackedVector2Array()
	for i in range(28):
		var ang := TAU * float(i) / 28.0
		pts.append(Vector2(cos(ang), sin(ang)) * r0)
	ring.points = pts
	parent.add_child(ring)
	var scale_end := r1 / maxf(1.0, r0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE * scale_end, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, dur)

func _fx_hex_dome(parent: Node2D, pos: Vector2, radius: float, col_main: Color, col_trim: Color, dur: float) -> void:
	var pts := PackedVector2Array()
	for i in range(6):
		var a := TAU * float(i) / 6.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	var fill := _add_ink_poly(parent, pos, pts, Color(col_main.r, col_main.g, col_main.b, 0.34), 4.0)
	var rim := Line2D.new()
	rim.position = pos
	rim.points = pts
	rim.closed = true
	rim.width = 5.0
	rim.default_color = col_trim
	parent.add_child(rim)
	fill.scale = Vector2(0.2, 0.2)
	rim.scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fill, "scale", Vector2(1.06, 1.06), dur * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(rim, "scale", Vector2(1.12, 1.12), dur * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(fill, "modulate:a", 0.0, dur * 0.55)
	tw.tween_property(rim, "modulate:a", 0.0, dur * 0.55)

func _fx_orbital_scan(parent: Node2D, center: Vector2, box_size: float, col: Color, dur: float) -> void:
	var half := box_size * 0.5
	var frame := Line2D.new()
	frame.position = center
	frame.closed = true
	frame.width = 5.0
	frame.default_color = col
	frame.points = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	parent.add_child(frame)
	var sweep := Polygon2D.new()
	sweep.position = center + Vector2(0, -half)
	sweep.color = Color(col.r, col.g, col.b, 0.42)
	sweep.polygon = PackedVector2Array([Vector2(-half, -10), Vector2(half, -10), Vector2(half, 10), Vector2(-half, 10)])
	parent.add_child(sweep)
	var tw := create_tween()
	tw.tween_property(sweep, "position:y", center.y + half, dur * 0.65).set_trans(Tween.TRANS_SINE)
	tw.chain().set_parallel(true)
	tw.tween_property(frame, "modulate:a", 0.0, dur * 0.35)
	tw.tween_property(sweep, "modulate:a", 0.0, dur * 0.35)

func _fx_heal_effect(parent: Node2D, center: Vector2, main_col: Color, bright_col: Color) -> void:
	_fx_expanding_ring(parent, center, 16.0, 68.0, main_col, 5.0, 0.55)
	for i in range(5):
		var off := Vector2(_rng.randf_range(-34.0, 34.0), _rng.randf_range(-16.0, 22.0))
		var plus := _add_ink_poly(parent, center + off, PackedVector2Array([
			Vector2(-4, -14), Vector2(4, -14), Vector2(4, -4), Vector2(14, -4),
			Vector2(14, 4), Vector2(4, 4), Vector2(4, 14), Vector2(-4, 14),
			Vector2(-4, 4), Vector2(-14, 4), Vector2(-14, -4), Vector2(-4, -4)
		]), bright_col, 2.5)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(plus, "position:y", plus.position.y - 46.0, 0.72)
		tw.tween_property(plus, "modulate:a", 0.0, 0.72)

func _fx_sparks(parent: Node2D, pos: Vector2, count: int, col: Color, speed: float) -> void:
	for i in range(count):
		var a := TAU * float(i) / float(count) + _rng.randf_range(-0.3, 0.3)
		var dir := Vector2(cos(a), sin(a))
		var sp := _add_ink_poly(parent, pos, PackedVector2Array([Vector2(0, -4), Vector2(18, 0), Vector2(0, 4), Vector2(-6, 0)]), col, 2.0)
		sp.rotation = a
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sp, "position", pos + dir * speed * _rng.randf_range(0.6, 1.3), 0.34).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "modulate:a", 0.0, 0.34)

func _fx_shatter_shards(parent: Node2D, pos: Vector2, col: Color, count: int, dist: float) -> void:
	for i in range(count):
		var a := TAU * float(i) / float(count) + _rng.randf_range(-0.2, 0.2)
		var dir := Vector2(cos(a), sin(a))
		var sh := _add_ink_poly(parent, pos, PackedVector2Array([Vector2(-10, -6), Vector2(12, -2), Vector2(4, 10)]), col, 2.5)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sh, "position", pos + dir * dist * _rng.randf_range(0.5, 1.25), 0.45).set_ease(Tween.EASE_OUT)
		tw.tween_property(sh, "rotation_degrees", _rng.randf_range(-320.0, 320.0), 0.45)
		tw.tween_property(sh, "modulate:a", 0.0, 0.45)

func _fx_laser_fan(parent: Node2D, pos: Vector2, col: Color, length: float, dur: float) -> void:
	for ang_deg in [-35.0, 0.0, 35.0]:
		var rad := deg_to_rad(ang_deg - 90.0)
		var l := Line2D.new()
		l.width = 3.5
		l.default_color = col
		l.points = PackedVector2Array([pos, pos + Vector2(cos(rad), sin(rad)) * length])
		parent.add_child(l)
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 0.0, dur)

func _fx_radar_sweep(parent: Node2D, pos: Vector2, radius: float, col: Color, dur: float) -> void:
	var wedge := Polygon2D.new()
	wedge.position = pos
	wedge.color = Color(col.r, col.g, col.b, 0.36)
	wedge.polygon = PackedVector2Array([Vector2.ZERO, Vector2(radius, -55), Vector2(radius, 55)])
	parent.add_child(wedge)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(wedge, "rotation_degrees", 360.0, dur)
	tw.tween_property(wedge, "modulate:a", 0.0, dur)

func _fx_sar_strip(parent: Node2D, pos: Vector2, axis: String, col: Color, dur: float) -> void:
	var strip := Polygon2D.new()
	strip.color = Color(col.r, col.g, col.b, 0.42)
	if axis == "row":
		strip.position = Vector2(0, pos.y)
		strip.polygon = PackedVector2Array([Vector2(-384, -44), Vector2(384, -44), Vector2(384, 44), Vector2(-384, 44)])
	else:
		strip.position = Vector2(pos.x, 0)
		strip.polygon = PackedVector2Array([Vector2(-44, -384), Vector2(44, -384), Vector2(44, 384), Vector2(-44, 384)])
	parent.add_child(strip)
	var tw := create_tween()
	tw.tween_property(strip, "modulate:a", 0.0, dur)

func _fx_lock_reticle(parent: Node2D, pos: Vector2, col: Color, dur: float) -> void:
	var dia := _add_ink_poly(parent, pos, PackedVector2Array([Vector2(0, -42), Vector2(42, 0), Vector2(0, 42), Vector2(-42, 0)]), Color(col.r, col.g, col.b, 0.25), 4.0)
	dia.scale = Vector2(1.8, 1.8)
	var tw := create_tween()
	tw.tween_property(dia, "scale", Vector2(0.85, 0.85), dur * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(dia, "modulate:a", 0.0, dur * 0.55)

func _fx_global_silence(parent: Node2D, dur: float) -> void:
	var bar := Polygon2D.new()
	bar.position = Vector2(0, -384)
	bar.color = Color(0.90, 0.22, 0.27, 0.35)
	bar.polygon = PackedVector2Array([Vector2(-390, -28), Vector2(390, -28), Vector2(390, 28), Vector2(-390, 28)])
	parent.add_child(bar)
	var tw := create_tween()
	tw.tween_property(bar, "position:y", 384.0, dur * 0.8)
	tw.parallel().tween_property(bar, "modulate:a", 0.0, dur)

func _fx_airstrike_lock(parent: Node2D, top_left: Vector2, dur: float) -> void:
	var center := top_left + Vector2(48, 48)
	_fx_orbital_scan(parent, center, 192.0, View2DContracts.COL_P2_MAIN, dur)
	var jet := _add_ink_poly(parent, center + Vector2(-340, -180), PackedVector2Array([
		Vector2(45, 0), Vector2(-20, -26), Vector2(-42, 0), Vector2(-20, 26)
	]), Color(0.05, 0.07, 0.10, 0.65), 3.0)
	var tw := create_tween()
	tw.tween_property(jet, "position", center + Vector2(340, 180), dur * 0.75)
	tw.parallel().tween_property(jet, "modulate:a", 0.0, dur)

func _fx_speed_chevrons(parent: Node2D, pos: Vector2, col: Color, dur: float) -> void:
	for i in range(3):
		var ch := Line2D.new()
		ch.position = pos + Vector2(float(i - 1) * 18.0, 0)
		ch.width = 5.0
		ch.default_color = col
		ch.points = PackedVector2Array([Vector2(-12, -22), Vector2(8, 0), Vector2(-12, 22)])
		parent.add_child(ch)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(ch, "position:x", ch.position.x + 36.0, dur)
		tw.tween_property(ch, "modulate:a", 0.0, dur)

func _fx_overclock_surge(parent: Node2D, center: Vector2, dur: float) -> void:
	_fx_lightning_burst(parent, center, 10, 220.0, View2DContracts.COL_DF, dur)
	_fx_expanding_ring(parent, center, 20.0, 280.0, View2DContracts.COL_P1_MAIN, 6.0, dur)

func _fx_callout(parent: Node2D, pos: Vector2, text: String, col: Color) -> void:
	if text.is_empty():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos + Vector2(-90, -76)
	lbl.custom_minimum_size = Vector2(180, 0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _font_bold != null:
		lbl.add_theme_font_override("font", _font_bold)
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", View2DContracts.COL_INK)
	lbl.add_theme_constant_override("outline_size", 7)
	parent.add_child(lbl)
	lbl.scale = Vector2(1.45, 1.45)
	var tw := create_tween()
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.72)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.72)

func _shake(amount: float, dir: Vector2) -> void:
	if _camera_rig != null and _camera_rig.has_method("add_trauma"):
		_camera_rig.call("add_trauma", amount, dir)

func _trigger_graze_slowmo() -> void:
	if _replay_mode or _graze_active:
		return
	_graze_active = true
	Engine.time_scale = 0.25
	get_tree().create_timer(0.8, true, false, true).timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		_graze_active = false
	)
