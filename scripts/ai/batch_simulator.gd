extends SceneTree

# Headless CLI batch simulator for GHOSTBAND AI-vs-AI balance auditing.
# Usage:
#   godot --headless --path . --script res://scripts/ai/batch_simulator.gd -- --matches=500 --seed=2026 --out=user://sim_report_500.json

const Contracts = preload("res://scripts/core/contracts.gd")
const TacticalAI = preload("res://scripts/ai/tactical_ai.gd")

const SPEC_OP_IDS: Array[String] = [
	"AST-01", "AST-02", "AST-03", "AST-04", "AST-05",
	"DEF-01", "DEF-02", "DEF-03", "DEF-04", "DEF-05",
	"SUP-01", "SUP-02", "SUP-03", "SUP-04", "SUP-05",
	"RCN-01", "RCN-02", "RCN-03", "RCN-04", "RCN-05"
]

var _matches: int = 500
var _seed_base: int = 2026
var _out_path: String = "user://sim_report_500.json"
var _difficulty: int = Contracts.AIDifficulty.HARD
var _max_actions_per_turn: int = 40


func _init() -> void:
	var cli := OS.get_cmdline_args()
	var is_cli_entry := false
	for i in range(cli.size()):
		if cli[i] == "--script" and i + 1 < cli.size() and cli[i + 1].ends_with("batch_simulator.gd"):
			is_cli_entry = true
			break
	if not is_cli_entry:
		return
	_parse_args()
	var report := run_batch(_matches, _seed_base, _difficulty)
	_save_report(report, _out_path)
	print(JSON.stringify(report, "  "))
	var crashes := int(report.get("crash_count", 0))
	quit(0 if crashes == 0 else 1)


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	for arg in args:
		if arg.begins_with("--matches="):
			_matches = maxi(1, int(arg.substr(10)))
		elif arg.begins_with("--seed="):
			_seed_base = int(arg.substr(7))
		elif arg.begins_with("--out="):
			_out_path = arg.substr(6)
		elif arg.begins_with("--diff="):
			var d := arg.substr(7).to_upper()
			_difficulty = Contracts.AIDifficulty.STANDARD if d == "STANDARD" else Contracts.AIDifficulty.HARD


func run_batch(match_count: int, seed_base: int, diff: int = Contracts.AIDifficulty.HARD) -> Dictionary:
	var engine_script: Script = load("res://scripts/core/match_engine.gd")
	var fog_script: Script = load("res://scripts/core/fog_filter.gd")
	if engine_script == null:
		return {
			"ok": false,
			"error": "MISSING_MATCH_ENGINE",
			"matches": 0,
			"crash_count": 1
		}

	var p1_wins := 0
	var p2_wins := 0
	var draws := 0
	var total_rounds := 0
	var r18_tiebreaks := 0
	var crash_count := 0

	var spec_picks: Dictionary = {}
	var spec_wins: Dictionary = {}
	for sid in SPEC_OP_IDS:
		spec_picks[sid] = 0
		spec_wins[sid] = 0

	var t0 := Time.get_ticks_msec()

	for m in range(match_count):
		var m_seed := seed_base + m * 97 + 13
		var engine: Variant = engine_script.new()
		if engine == null:
			crash_count += 1
			continue

		if engine.has_method("new_match"):
			engine.call("new_match", m_seed)
		elif engine.has_method("reset"):
			engine.call("reset", m_seed)
		elif engine.has_method("set_seed"):
			engine.call("set_seed", m_seed)

		var ai_p1 := TacticalAI.new(Contracts.PlayerId.P1, diff, m_seed + 101)
		var ai_p2 := TacticalAI.new(Contracts.PlayerId.P2, diff, m_seed + 202)

		var draft_p1 := ai_p1.choose_draft()
		var draft_p2 := ai_p2.choose_draft()

		for id_v in draft_p1:
			var sid := str(id_v)
			if spec_picks.has(sid):
				spec_picks[sid] = int(spec_picks[sid]) + 1
		for id_v in draft_p2:
			var sid := str(id_v)
			if spec_picks.has(sid):
				spec_picks[sid] = int(spec_picks[sid]) + 1

		var ok_d1 := _call_apply(engine, {"type": "SUBMIT_DRAFT", "player": 0, "roster": draft_p1})
		var ok_d2 := _call_apply(engine, {"type": "SUBMIT_DRAFT", "player": 1, "roster": draft_p2})
		if not ok_d1 or not ok_d2:
			crash_count += 1
			continue

		var dep_p1 := ai_p1.choose_deploy(draft_p1, 0)
		var dep_p2 := ai_p2.choose_deploy(draft_p2, 1)
		var ok_p1 := _call_apply(engine, {"type": "SUBMIT_DEPLOY", "player": 0, "placements": dep_p1})
		var ok_p2 := _call_apply(engine, {"type": "SUBMIT_DEPLOY", "player": 1, "placements": dep_p2})
		if not ok_p1 or not ok_p2:
			crash_count += 1
			continue

		var step_guard := 0
		var actions_this_turn := 0
		var last_actor := -1
		var last_round := 0

		while step_guard < 2400:
			step_guard += 1
			var phase := _get_int(engine, "get_phase", Contracts.Phase.ACTION)
			if phase == Contracts.Phase.GAME_OVER:
				break
			var active := _get_int(engine, "get_active_player", 0)
			if active != last_actor:
				last_actor = active
				actions_this_turn = 0
			else:
				actions_this_turn += 1

			var view_mode := Contracts.ViewMode.P1_FOG if active == 0 else Contracts.ViewMode.P2_FOG
			var snap := _get_snapshot(engine, fog_script, view_mode)
			last_round = int(snap.get("round", last_round))

			var ai := ai_p1 if active == 0 else ai_p2
			var cmd: Dictionary
			if actions_this_turn >= _max_actions_per_turn:
				cmd = {"type": "END_TURN", "player": active}
			else:
				cmd = ai.choose_next_action(snap)

			var res := _apply_action_dict(engine, cmd)
			if not bool(res.get("ok", false)):
				# Fall back cleanly to END_TURN if AI proposed an action rejected by engine.
				if str(cmd.get("type", "")) != "END_TURN":
					var end_res := _apply_action_dict(engine, {"type": "END_TURN", "player": active})
					if not bool(end_res.get("ok", false)):
						crash_count += 1
						break
				else:
					crash_count += 1
					break
			else:
				var raw_events: Array = res.get("events", [])
				if fog_script != null and fog_script.has_method("filter_events"):
					var fev: Array = fog_script.call("filter_events", raw_events, active)
					ai.observe_events(fev)

		var final_snap := _get_snapshot(engine, fog_script, Contracts.ViewMode.GOD_VIEW)
		var winner := int(final_snap.get("winner", -1))
		var win_reason := str(final_snap.get("win_reason", ""))
		var final_round := int(final_snap.get("round", last_round))
		total_rounds += final_round

		if win_reason.find("R18") != -1 or win_reason.find("ROUND_18") != -1:
			r18_tiebreaks += 1

		if winner == Contracts.PlayerId.P1:
			p1_wins += 1
			for id_v in draft_p1:
				var sid := str(id_v)
				if spec_wins.has(sid):
					spec_wins[sid] = int(spec_wins[sid]) + 1
		elif winner == Contracts.PlayerId.P2:
			p2_wins += 1
			for id_v in draft_p2:
				var sid := str(id_v)
				if spec_wins.has(sid):
					spec_wins[sid] = int(spec_wins[sid]) + 1
		else:
			draws += 1

	var elapsed_ms := Time.get_ticks_msec() - t0
	var denom := float(maxi(1, match_count))
	var p1_wr := float(p1_wins) / denom
	var p2_wr := float(p2_wins) / denom
	var draw_r := float(draws) / denom
	var avg_rounds := float(total_rounds) / denom
	var r18_rate := float(r18_tiebreaks) / denom

	var spec_stats: Dictionary = {}
	for sid in SPEC_OP_IDS:
		var picks := int(spec_picks[sid])
		var wins := int(spec_wins[sid])
		spec_stats[sid] = {
			"picks": picks,
			"wins": wins,
			"pick_rate": snappedf(float(picks) / (denom * 2.0), 0.0001),
			"win_rate": snappedf(float(wins) / float(maxi(1, picks)), 0.0001)
		}

	return {
		"ok": crash_count == 0,
		"matches": match_count,
		"seed_base": seed_base,
		"difficulty": "HARD" if diff == Contracts.AIDifficulty.HARD else "STANDARD",
		"elapsed_ms": elapsed_ms,
		"p1_wins": p1_wins,
		"p2_wins": p2_wins,
		"draws": draws,
		"p1_win_rate": snappedf(p1_wr, 0.0001),
		"p2_win_rate": snappedf(p2_wr, 0.0001),
		"draw_rate": snappedf(draw_r, 0.0001),
		"p1_p2_delta": snappedf(absf(p1_wr - p2_wr), 0.0001),
		"avg_rounds": snappedf(avg_rounds, 0.01),
		"r18_tiebreak_rate": snappedf(r18_rate, 0.0001),
		"crash_count": crash_count,
		"spec_ops": spec_stats
	}


func _call_apply(engine: Variant, cmd: Dictionary) -> bool:
	var res := _apply_action_dict(engine, cmd)
	return bool(res.get("ok", false))


func _apply_action_dict(engine: Variant, cmd: Dictionary) -> Dictionary:
	if engine != null and engine.has_method("apply_action"):
		var res: Variant = engine.call("apply_action", cmd)
		if res is Dictionary:
			return res
	return {"ok": false, "error": "APPLY_FAILED"}


func _get_int(engine: Variant, method: String, fallback: int) -> int:
	if engine != null and engine.has_method(method):
		return int(engine.call(method))
	if engine != null and engine.get("state") is Dictionary:
		var st: Dictionary = engine.get("state")
		if method == "get_phase" and st.has("phase"):
			return int(st["phase"])
		if method == "get_active_player" and st.has("active_player"):
			return int(st["active_player"])
	return fallback


func _get_snapshot(engine: Variant, fog_script: Script, view_mode: int) -> Dictionary:
	if engine != null and engine.has_method("get_client_snapshot"):
		var snap: Variant = engine.call("get_client_snapshot", view_mode)
		if snap is Dictionary:
			return snap
	if fog_script != null and fog_script.has_method("build_client_snapshot"):
		var state: Variant = engine.get("state") if engine.get("state") != null else engine
		var snap2: Variant = fog_script.call("build_client_snapshot", state, view_mode)
		if snap2 is Dictionary:
			return snap2
	return {}


func _save_report(report: Dictionary, path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "  "))
		file.close()
