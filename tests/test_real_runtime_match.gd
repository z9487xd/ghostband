extends SceneTree

var _passed := 0
var _failed := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		print("  [FAIL] %s" % msg)

func _init() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	print("=== REAL RUNTIME FULL E2E VERIFICATION ===")
	var scn := load("res://scenes/main.tscn") as PackedScene
	_check(scn != null, "main.tscn loads cleanly")
	if scn == null:
		quit(1)
		return
	var main := scn.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var board: Node2D = main.get("_battle_2d")
	var session: Node = main.get("_session")
	var draft: Control = main.get("_draft")
	var hud: Control = main.get("_hud")
	var lobby: Control = main.get("_lobby")
	var puzzle: Control = main.get("_puzzle")
	var replay: Control = main.get("_replay")
	var settings: Control = main.get("_settings")
	var hl_root: Node2D = board.get("highlight_root")

	# 1. LOCAL_AI Draft -> Manual Deploy on 2D Board -> Action -> Highlight -> Move -> Attack
	main.call("_on_start_ai", 0, false)
	await process_frame
	var unit_btns: Dictionary = draft.get("_unit_buttons")
	_check(draft.visible, "DraftUI visible after start_ai")
	_check(unit_btns.size() == 22, "DraftUI renders all 22 unit cards (got %d)" % unit_btns.size())

	var roster := ["CMD-01", "REG-01", "REG-02", "REG-03", "REG-04", "AST-01", "AST-02", "SUP-01"]
	main.call("_on_draft_submitted", roster)
	await process_frame
	_check(draft.call("is_deploy_mode"), "DraftUI enters live 2D Deploy mode")
	_check(draft.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Deploy mode root is MOUSE_FILTER_IGNORE so 2D board is clickable")
	_check(int(board.call("get_deploy_token_count")) == 8, "8 preview units appear immediately on 2D board during Deploy (got %d)" % int(board.call("get_deploy_token_count")))
	_check(hl_root != null and hl_root.get_child_count() > 0, "Deploy valid rows highlighted on 2D board")

	# Test manual deploy click: move selected unit #0 (CMD-01) to (7, 0)
	main.call("_on_cell_clicked", Vector2i(7, 0), MOUSE_BUTTON_LEFT)
	await process_frame
	var cur_places: Array = draft.call("_get_clean_placements")
	var cmd_moved_deploy := false
	for p in cur_places:
		if str(p.get("def_id", "")) == "CMD-01" and Contracts.arr_to_vec(p.get("pos", [-1, -1])) == Vector2i(7, 0):
			cmd_moved_deploy = true
	_check(cmd_moved_deploy, "Manual deploy click on (7,0) moves Commander on 2D board")

	# Submit deploy -> enter ACTION
	main.call("_on_deploy_submitted", cur_places)
	await process_frame
	await process_frame
	var snap: Dictionary = session.call("get_latest_snapshot")
	var tokens: Dictionary = board.call("get_token_nodes")
	_check(int(snap.get("phase", -1)) == Contracts.Phase.ACTION, "Phase advances to ACTION after deploy")
	_check(tokens.size() == 8, "8/8 live units rendered on 2D board (got %d)" % tokens.size())
	_check(not draft.visible and hud.visible, "Draft hidden and HUD visible in ACTION")

	# Click Commander at (7, 0) -> MUST highlight valid move tiles!
	main.call("_on_cell_clicked", Vector2i(7, 0), MOUSE_BUTTON_LEFT)
	await process_frame
	var valid_cells: Array = main.get("_valid_target_cells")
	_check(str(main.get("_target_mode")) == "MOVE", "Clicking friendly unit auto-enters MOVE mode")
	_check(valid_cells.size() > 0, "Valid move cells computed (got %d)" % valid_cells.size())
	_check(hl_root != null and hl_root.get_child_count() > 0, "Move highlight polygons rendered on 2D board (children=%d)" % hl_root.get_child_count())

	# Click first highlighted move tile -> unit MUST actually move!
	var move_dest: Vector2i = valid_cells[0]
	main.call("_on_cell_clicked", move_dest, MOUSE_BUTTON_LEFT)
	await process_frame
	var snap_after_move: Dictionary = session.call("get_latest_snapshot")
	var cmd_new_pos := Vector2i(-1, -1)
	for u in snap_after_move.get("own_units", []):
		if str(u.get("def_id", "")) == "CMD-01":
			cmd_new_pos = Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	_check(cmd_new_pos == move_dest, "Clicking highlighted tile moved Commander to %s (actual=%s)" % [str(move_dest), str(cmd_new_pos)])

	# Test Attack mode highlights
	var cmd_id := ""
	for u in snap_after_move.get("own_units", []):
		if str(u.get("def_id", "")) == "CMD-01":
			cmd_id = str(u.get("id", ""))
	main.call("_on_attack_mode_requested", cmd_id)
	await process_frame
	_check(str(main.get("_target_mode")) == "ATTACK" and hl_root.get_child_count() > 0, "Attack mode draws red highlight tiles")

	# Click End Turn against AI -> AI MUST play its turn and return control to P1 Round 2!
	main.call("_on_end_turn")
	await process_frame
	var snap_ai_turn: Dictionary = session.call("get_latest_snapshot")
	_check(int(snap_ai_turn.get("active_player", -1)) == 1, "END_TURN hands control to AI (P2)")
	_check(bool(session.get("_ai_pending")), "MatchSession sets _ai_pending=true for P2 AI turn")
	var ai_ticks := 0
	while int((session.call("get_latest_snapshot") as Dictionary).get("active_player", 1)) == 1 and ai_ticks < 60:
		session.call("_process", 0.35)
		ai_ticks += 1
	var snap_r2: Dictionary = session.call("get_latest_snapshot")
	_check(int(snap_r2.get("active_player", -1)) == 0 and int(snap_r2.get("round", 0)) >= 2, "AI completes its turn and returns control to P1 Round 2 (ticks=%d, round=%d)" % [ai_ticks, int(snap_r2.get("round", 0))])

	# Test ally-targeted skill casting (Commander Optical Cloak on friendly unit!)
	var cmd_pos_r2 := Vector2i(-1, -1)
	var ally_pos_r2 := Vector2i(-1, -1)
	var cmd_id_r2 := ""
	for u in snap_r2.get("own_units", []):
		if str(u.get("def_id", "")) == "CMD-01":
			cmd_id_r2 = str(u.get("id", ""))
			cmd_pos_r2 = Contracts.arr_to_vec(u.get("pos", [-1, -1]))
		elif ally_pos_r2.x < 0:
			ally_pos_r2 = Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	main.call("_on_cell_clicked", cmd_pos_r2, MOUSE_BUTTON_LEFT)
	await process_frame
	main.call("_on_skill_requested", cmd_id_r2, "cmd_cloak")
	await process_frame
	_check(str(main.get("_target_mode")) == "SKILL", "cmd_cloak enters SKILL targeting mode on allies")
	main.call("_on_cell_clicked", ally_pos_r2, MOUSE_BUTTON_LEFT)
	await process_frame
	var snap_after_cloak: Dictionary = session.call("get_latest_snapshot")
	var cloak_applied := false
	for u in snap_after_cloak.get("own_units", []):
		if Contracts.arr_to_vec(u.get("pos", [-1, -1])) == ally_pos_r2 and int((u.get("statuses", {}) as Dictionary).get("cloak_turns", 0)) > 0:
			cloak_applied = true
	_check(cloak_applied, "Clicking friendly unit successfully casts ally-targeted skill (cmd_cloak)!")
	# Close cutin before moving on
	var cutin_ref: CanvasLayer = main.get("_cutin_overlay")
	if cutin_ref != null and bool(cutin_ref.call("is_playing")):
		cutin_ref.call("skip_current")

	# Test Replay God-View renders BOTH P1 AND P2 units!
	main.call("_on_open_replay")
	await process_frame
	await process_frame
	var god_tokens: Dictionary = board.call("get_token_nodes")
	var god_p1 := 0
	var god_p2 := 0
	for tok_v in god_tokens.values():
		var tok_n: Node2D = tok_v as Node2D
		if tok_n != null:
			if int(tok_n.get("owner_id")) == 0:
				god_p1 += 1
			elif int(tok_n.get("owner_id")) == 1:
				god_p2 += 1
	_check(god_p1 >= 7 and god_p2 >= 7, "Replay GOD_VIEW renders BOTH sides (P1=%d, P2=%d)" % [god_p1, god_p2])
	var cutin_r: CanvasLayer = main.get("_cutin_overlay")
	if cutin_r != null and bool(cutin_r.call("is_playing")):
		cutin_r.call("skip_current")

	# 2. Test PUZZLE mode: Super Cut-In triggers for Sniper & Commander + End Turn never soft-locks!
	var cutin: CanvasLayer = main.get("_cutin_overlay")
	main.call("_on_start_puzzle", "PUZ-01")
	await process_frame
	await process_frame
	var puz_snap: Dictionary = session.call("get_latest_snapshot")
	var puz_tokens: Dictionary = board.call("get_token_nodes")
	_check(int(puz_snap.get("phase", -1)) == Contracts.Phase.ACTION, "PUZ-01 starts in ACTION phase without error")
	_check(puz_tokens.size() >= 3, "PUZ-01 renders units on 2D board (got %d)" % puz_tokens.size())

	# Cast Commander skill (cmd_scan) -> MUST trigger 3-Act CutInOverlay2D AND disable acted buttons!
	main.call("_on_cell_clicked", Vector2i(6, 3), MOUSE_BUTTON_LEFT)
	await process_frame
	var b_skl: Button = hud.get("_b_skl")
	var b_skl2: Button = hud.get("_b_skl2")
	var b_atk: Button = hud.get("_b_atk")
	_check(b_skl != null and not b_skl.disabled, "Commander primary skill button enabled before acting")
	_check(b_skl2 != null and b_skl2.visible and not b_skl2.disabled, "Commander secondary cloak button visible & enabled")

	main.call("_on_skill_requested", "p1_cmd", "cmd_scan")
	await process_frame
	main.call("_on_cell_clicked", Vector2i(1, 2), MOUSE_BUTTON_LEFT)
	await process_frame
	_check(cutin != null and bool(cutin.call("is_playing")), "Commander skill triggers 3-Act 2XKO Super Cut-In animation!")
	_check(str(cutin.get("_current_key")) == "cutin_cmd_scan", "Commander Cut-In key is cutin_cmd_scan")
	# Step through all 3 acts of the animation (Act 1 -> Act 2 -> Impact Frame -> Finish)
	for _f in range(26):
		cutin.call("_process", 0.1)
	_check(not bool(cutin.call("is_playing")), "3-Act Cut-In completes cleanly after 2.6s with zero errors")
	_check(b_skl.disabled and b_skl2.disabled and b_atk.disabled, "Commander action/skill buttons cleanly disabled after acting!")

	# Select passive-only REG-01 at (6, 2) -> skill button MUST be disabled!
	main.call("_on_cell_clicked", Vector2i(6, 2), MOUSE_BUTTON_LEFT)
	await process_frame
	_check(b_skl.disabled, "Passive-only unit (REG-01) has skill button disabled")

	# Click END_TURN without winning -> MUST NOT soft-lock (shows GAME_OVER PUZZLE_TURN_LIMIT)
	main.call("_on_end_turn")
	await process_frame
	var puz_fail_snap: Dictionary = session.call("get_latest_snapshot")
	_check(int(puz_fail_snap.get("phase", -1)) == Contracts.Phase.GAME_OVER, "PUZ-01 END_TURN cleanly ends attempt (no P2 soft-lock)")

	# Click Restart Puzzle -> MUST cleanly reset back to P1 ACTION!
	main.call("_on_restart_puzzle")
	await process_frame
	var puz_reset_snap: Dictionary = session.call("get_latest_snapshot")
	_check(int(puz_reset_snap.get("phase", -1)) == Contracts.Phase.ACTION and int(puz_reset_snap.get("active_player", -1)) == 0, "Restart puzzle resets cleanly to P1 ACTION")

	# Cast Sniper skill (ap_sniper) -> MUST emit non-empty audio_cues, trigger Sniper Cut-In, AND solve PUZ-01!
	var captured_cues: Array = []
	var cue_cb := func(_evs: Array, cues: Array) -> void:
		captured_cues.append_array(cues)
	session.connect("events_dispatched", cue_cb)
	main.call("_on_skill_requested", "p1_sniper", "ap_sniper")
	await process_frame
	main.call("_on_cell_clicked", Vector2i(1, 2), MOUSE_BUTTON_LEFT)
	await process_frame
	session.disconnect("events_dispatched", cue_cb)
	_check(captured_cues.size() > 0, "Sniper blind-fire emits non-empty audio_cues (got %d)" % captured_cues.size())
	_check(cutin != null and bool(cutin.call("is_playing")), "Sniper skill triggers 3-Act Sniper Scope Super Cut-In!")
	_check(str(cutin.get("_current_key")) == "cutin_ast_02", "Sniper Cut-In key is cutin_ast_02")
	for _f in range(26):
		cutin.call("_process", 0.1)
	_check(not bool(cutin.call("is_playing")), "Sniper 3-Act Scope Cut-In completes cleanly")
	var puz_win_snap: Dictionary = session.call("get_latest_snapshot")
	_check(int(puz_win_snap.get("winner", -1)) == 0, "Sniper ap_sniper solves PUZ-01 with P1 victory!")

	# 2B. Exhaustive 3-Act step test across ALL 30 supported Cut-In keys (all 10 cards + all 20 unit skills)!
	var all_ckeys: Array = cutin.call("get_supported_cutin_keys")
	_check(all_ckeys.size() == 30, "CutInOverlay2D supports all 30 unique keys (got %d)" % all_ckeys.size())
	var cutin_ok_count := 0
	for ckey_v in all_ckeys:
		var ckey := str(ckey_v)
		cutin.call("play_cutin", ckey, 0, "TEST", ckey)
		for _f2 in range(26):
			cutin.call("_process", 0.1)
		if not bool(cutin.call("is_playing")):
			cutin_ok_count += 1
	_check(cutin_ok_count == all_ckeys.size(), "All %d/%d Super Cut-In animations complete Act 1->2->3 cleanly" % [cutin_ok_count, all_ckeys.size()])

	# 2B2. Verify ALL 10 Tactical Cards trigger their own bespoke Cut-In via Board2DView!
	var card_cutin_hits := 0
	for ci in range(1, 11):
		var cid := "CRD-%02d" % ci
		cutin.call("cancel_silent")
		board.call("play_events", [{"type": "CARD_PLAYED", "player": 0, "card_id": cid, "target": [3, 3]}], [])
		if bool(cutin.call("is_playing")):
			card_cutin_hits += 1
		cutin.call("cancel_silent")
	_check(card_cutin_hits == 10, "All 10/10 Tactical Cards trigger bespoke Super Cut-In animations (got %d)" % card_cutin_hits)

	# 2B3. Verify ALL 5 new units' core engine mechanics (REG-05 stun, AST-04 L-jump + blink, DEF-04 shock knockback, SUP-04 group drop, RCN-04 sweep + jam)!
	var eng_new := MatchEngine.new()
	eng_new.load_puzzle({
		"id": "TEST_NEW5",
		"p1_bw": 16,
		"p2_bw": 16,
		"units": [
			{"id": "p1_cmd", "owner": 0, "def_id": "CMD-01", "pos": [7, 7]},
			{"id": "p1_r5", "owner": 0, "def_id": "REG-05", "pos": [4, 2]},
			{"id": "p1_a4", "owner": 0, "def_id": "AST-04", "pos": [6, 1]},
			{"id": "p1_d4", "owner": 0, "def_id": "DEF-04", "pos": [5, 5]},
			{"id": "p1_s4", "owner": 0, "def_id": "SUP-04", "pos": [7, 2]},
			{"id": "p1_esc", "owner": 0, "def_id": "REG-01", "pos": [7, 3]},
			{"id": "p1_rc4", "owner": 0, "def_id": "RCN-04", "pos": [5, 0]},
			{"id": "p2_cmd", "owner": 1, "def_id": "CMD-01", "pos": [0, 7]},
			{"id": "p2_t1", "owner": 1, "def_id": "DEF-01", "pos": [3, 2], "hp": 4},
			{"id": "p2_t2", "owner": 1, "def_id": "DEF-01", "pos": [4, 5], "hp": 4},
			{"id": "p2_t3", "owner": 1, "def_id": "AST-02", "pos": [2, 0], "hp": 2}
		]
	})
	var r_stun: Dictionary = eng_new.apply_action({"type": "BASIC_ATTACK", "player": 0, "unit_id": "p1_r5", "target": [3, 2]})
	_check(bool(r_stun["ok"]) and bool(eng_new.state["units"]["p2_t1"]["statuses"]["stunned"]), "REG-05 basic attack stuns enemy target!")
	var r_lmove: Dictionary = eng_new.apply_action({"type": "MOVE", "player": 0, "unit_id": "p1_a4", "target": [4, 0]})
	_check(bool(r_lmove["ok"]) and eng_new.state["units"]["p1_a4"]["pos"] == Vector2i(4, 0), "AST-04 performs Chess Knight L-jump cleanly!")
	var r_blink: Dictionary = eng_new.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_a4", "skill_id": "shadow_blink", "target": [3, 2]})
	_check(bool(r_blink["ok"]) and eng_new.state["units"]["p1_a4"]["pos"] == Vector2i(4, 0) and int(eng_new.state["units"]["p2_t1"]["hp"]) == 1, "AST-04 shadow_blink deals 2 dmg and returns to origin!")
	var r_ram: Dictionary = eng_new.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_d4", "skill_id": "shock_ram"})
	_check(bool(r_ram["ok"]) and eng_new.state["units"]["p2_t2"]["pos"] == Vector2i(3, 5) and int(eng_new.state["units"]["p1_d4"]["shield"]) == 1, "DEF-04 shock_ram deals dmg, knocks enemy back 1 tile, and grants shield!")
	eng_new.state["players"][0]["bw"] = 16
	var r_drop: Dictionary = eng_new.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_s4", "skill_id": "tac_extraction", "target": [1, 3]})
	_check(bool(r_drop["ok"]) and eng_new.state["units"]["p1_s4"]["pos"] == Vector2i(1, 3) and eng_new.state["units"]["p1_esc"]["pos"] == Vector2i(1, 4), "SUP-04 tac_extraction teleports self AND orthogonal ally together!")
	var r_sweep: Dictionary = eng_new.apply_action({"type": "USE_SKILL", "player": 0, "unit_id": "p1_rc4", "skill_id": "high_alt_sweep", "target": [2, 0]})
	_check(bool(r_sweep["ok"]) and bool(eng_new.state["units"]["p2_t3"]["statuses"]["jammed"]), "RCN-04 high_alt_sweep scans 3x3 and jams center enemy!")

	# 2C. Verify distinct board VFX for Mortar, EMP, Medkit, Smoke, and all 5 blind-fire hit cues!
	var vfx_mgr: Node2D = board.call("get_vfx_manager")
	var vfx_keys := ["AST-01", "CRD-06", "CRD-04", "CRD-02", "ENEMY_THUD", "SHIELD_SHATTER", "KILL_STATIC", "WALL_RICOCHET", "EMPTY_WHIFF"]
	var vfx_spawned := 0
	for vk in vfx_keys:
		var n: Variant = vfx_mgr.call("spawn_by_key", vk, Vector2i(6, 2), Vector2i(2, 4), {})
		if n != null:
			vfx_spawned += 1
	_check(vfx_spawned == vfx_keys.size(), "All %d/%d signature board VFX keys spawn cleanly" % [vfx_spawned, vfx_keys.size()])

	# 2D. Verify Stacked Unit Selection (clicking same tile cycles units + HUD switch button works!)
	var stacked_snap: Dictionary = {
		"observer": 0,
		"phase": Contracts.Phase.ACTION,
		"round": 2,
		"active_player": 0,
		"bw": 10,
		"pending_airstrike_alert": true,
		"own_units": [
			{"id": "stk_host", "def_id": "CMD-01", "pos": [6, 3], "hp": 6, "max_hp": 6, "shield": 0, "cd": 0, "moved": false, "acted": false, "extra_moves": 0, "attached_unit": "stk_shield", "statuses": {}},
			{"id": "stk_shield", "def_id": "REG-03", "pos": [6, 3], "hp": 3, "max_hp": 3, "shield": 1, "cd": 0, "moved": false, "acted": false, "extra_moves": 0, "attached_to": "stk_host", "statuses": {}}
		],
		"intel": {"noise_boxes": [{"center": [2, 2], "radius": 1, "turns_left": 1}], "pings": [], "identified": [], "tracked": [], "ghosts": [], "wreckages": [], "df_sectors": []},
		"zones": []
	}
	main.call("_on_snapshot_updated", stacked_snap)
	await process_frame
	main.call("_on_cell_clicked", Vector2i(6, 3), MOUSE_BUTTON_LEFT)
	await process_frame
	var sel1_id := str((main.get("_selected_unit") as Dictionary).get("id", ""))
	_check(sel1_id == "stk_host", "First click on stacked tile selects first unit (got %s)" % sel1_id)
	var switch_btn: Button = hud.get("_b_switch_stacked")
	_check(switch_btn != null and switch_btn.visible, "HUD shows stacked unit switch button when 2 units share tile")
	main.call("_on_cell_clicked", Vector2i(6, 3), MOUSE_BUTTON_LEFT)
	await process_frame
	var sel2_id := str((main.get("_selected_unit") as Dictionary).get("id", ""))
	_check(sel2_id == "stk_shield", "Second click on stacked tile cycles to attached shield (got %s)" % sel2_id)
	main.call("_on_switch_stacked_unit")
	await process_frame
	var sel3_id := str((main.get("_selected_unit") as Dictionary).get("id", ""))
	_check(sel3_id == "stk_host", "HUD switch button cycles back to host unit (got %s)" % sel3_id)

	# 2E. Verify Airstrike Banner, Tactical Card Callout Banner, Noise Box Hover Card, and Cut-In OFF Toggle!
	var air_banner: Control = hud.get("_airstrike_banner")
	_check(air_banner != null and air_banner.visible, "Airstrike warning banner is visible when pending_airstrike_alert is true")
	main.call("_on_events_dispatched", [{"type": "CARD_PLAYED", "player": 1, "card_id": "CRD-07"}], [])
	await process_frame
	var card_banner: Control = hud.get("_card_banner_panel")
	_check(card_banner != null and card_banner.visible, "Enemy Tactical Card triggers distinct Card Callout Banner")
	var hover_card: Control = main.get("_hover_card")
	if hover_card != null:
		hover_card.call("show_for_cell", Vector2i(2, 2), stacked_snap, Vector2(300, 300))
		var htitle: Label = hover_card.get("_title_lbl")
		_check(htitle != null and htitle.text.length() > 0 and hover_card.visible, "Hovering inside orange Noise Box shows Noise Box explanation")
	main.call("_on_hud_cutin_toggle")
	await process_frame
	_check(not bool(cutin.call("is_enabled")), "HUD Cut-In toggle disables Cut-In animations cleanly")
	cutin.call("play_cutin", "cutin_ast_02", 0, "OFF_TEST", "OFF_TEST")
	_check(not bool(cutin.call("is_playing")), "Disabled Cut-In does not show fullscreen overlay")
	main.call("_on_hud_cutin_toggle")
	_check(bool(cutin.call("is_enabled")), "HUD Cut-In toggle re-enables Cut-In animations")

	# 3. Test REPLAY mode (synced start_index, default Cut-In OFF, step list, jump to final frame, 0 time_scale drift!)
	main.call("_on_open_replay")
	await process_frame
	await process_frame
	var rmeta: Dictionary = session.call("get_replay_meta")
	var rtotal := int(rmeta.get("total_frames", 0))
	var rstart := int(rmeta.get("start_index", 0))
	_check(replay.visible, "ReplayUI opens cleanly")
	_check(rtotal > 0, "Replay loaded cleanly (frames=%d)" % rtotal)
	_check(int(replay.get("_current_idx")) == rstart, "ReplayUI current_idx synced to start_index (%d)" % rstart)
	_check(not bool(cutin.call("is_enabled")), "Replay defaults Cut-In animation to OFF")
	var step_btns: Array = replay.get("_step_buttons")
	_check(step_btns.size() == rtotal, "ReplayUI builds clickable button for every step (%d/%d)" % [step_btns.size(), rtotal])
	replay.call("_jump_to", rtotal - 1)
	await process_frame
	_check(int(session.get("_replay_index")) == rtotal - 1, "Replay reaches final frame cleanly (%d)" % (rtotal - 1))
	_check(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale remains 1.0 during Replay")

	# 4. Test LOBBY & SETTINGS modes
	main.call("_on_open_lobby", 0)
	await process_frame
	_check(lobby.visible, "LobbyUI opens cleanly")
	main.call("_open_settings", lobby)
	await process_frame
	_check(settings.visible, "SettingsUI modal opens cleanly")
	main.call("_close_settings")
	await process_frame
	_check(not settings.visible, "SettingsUI closes cleanly")

	# 5. Test PUZZLE menu & return to main menu
	main.call("_on_return_menu")
	await process_frame
	_check(main.get("_main_menu").visible, "Returns cleanly to MainMenu")

	print("REAL RUNTIME E2E: %d passed, %d failed" % [_passed, _failed])
	main.queue_free()
	quit(0 if _failed == 0 else 1)
