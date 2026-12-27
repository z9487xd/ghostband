class_name MatchSession
extends Node

# Unified gameplay session facade consumed by UI and 3D views.
# Supports LOCAL_AI, ONLINE_HOST, ONLINE_JOIN, PUZZLE, and REPLAY modes.
# Emits only FogFilter-scrubbed snapshots and events (except God-View in REPLAY).

const Contracts = preload("res://scripts/core/contracts.gd")
const TacticalAI = preload("res://scripts/ai/tactical_ai.gd")
const NetProtocol = preload("res://scripts/net/protocol.gd")
const WSServer = preload("res://scripts/net/ws_server.gd")
const WSClient = preload("res://scripts/net/ws_client.gd")
const UPnPHelper = preload("res://scripts/net/upnp_helper.gd")

signal snapshot_updated(snapshot: Dictionary)
signal events_dispatched(events: Array, audio_cues: Array)
signal match_ended(summary: Dictionary)
signal network_status(status: String)
signal room_status_updated(status: Dictionary)
signal upnp_status_updated(result: Dictionary)
signal action_rejected(error_code: String, detail: String)
signal replay_frame_changed(index: int, total: int, has_graze: bool)

var mode: int = Contracts.SessionMode.LOCAL_AI
var local_player_id: int = Contracts.PlayerId.P1
var ai_difficulty: int = Contracts.AIDifficulty.STANDARD
var timer_enabled: bool = true

var _engine: RefCounted = null
var _ai: TacticalAI = null
var _recorder: RefCounted = null
var _ws_server: WSServer = null
var _ws_client: WSClient = null
var _upnp: UPnPHelper = null

var _last_snapshot: Dictionary = {}
var _turn_time_left: float = Contracts.TURN_TIME_LIMIT_SEC
var _ai_think_delay: float = 0.0
var _ai_pending: bool = false
var _ai_turn_steps: int = 0
var _ai_draft_roster: Array = []
var _match_over_emitted: bool = false
var _replay_data: Dictionary = {}
var _replay_index: int = 0
var _replay_view_mode: int = Contracts.ViewMode.GOD_VIEW
var _puzzle_id: String = ""
var _puzzle_max_turns: int = 1
var _puzzle_turns_used: int = 0


func _ready() -> void:
	_ws_server = WSServer.new()
	add_child(_ws_server)
	_ws_server.server_started.connect(func(p: int, rc: String) -> void:
		network_status.emit("HOSTING:%d:%s" % [p, rc])
	)
	_ws_server.peer_connected.connect(func(pid: int, _pname: String) -> void:
		network_status.emit("PEER_CONNECTED:%d" % pid)
	)
	_ws_server.peer_disconnected.connect(func(pid: int) -> void:
		network_status.emit("PEER_DISCONNECTED:%d" % pid)
	)
	_ws_server.match_started.connect(func() -> void:
		network_status.emit("MATCH_STARTED")
	)

	_ws_client = WSClient.new()
	add_child(_ws_client)
	_ws_client.welcomed.connect(func(pid: int, _rc: String, timer_on: bool) -> void:
		local_player_id = pid
		timer_enabled = timer_on
		network_status.emit("JOINED:%d" % pid)
	)
	_ws_client.connection_status_changed.connect(func(st: String) -> void:
		network_status.emit(st)
	)
	_ws_client.room_status_received.connect(func(st: Dictionary) -> void:
		room_status_updated.emit(st)
	)
	_ws_client.snapshot_received.connect(func(snap: Dictionary) -> void:
		_last_snapshot = snap
		_turn_time_left = float(snap.get("turn_time_left", _turn_time_left))
		snapshot_updated.emit(snap)
		_check_match_end(snap)
	)
	_ws_client.events_received.connect(func(evs: Array, cues: Array) -> void:
		events_dispatched.emit(evs, cues)
	)
	_ws_client.timer_synced.connect(func(_ph: int, _ap: int, t_left: float, t_on: bool) -> void:
		timer_enabled = t_on
		_turn_time_left = t_left
		if not _last_snapshot.is_empty():
			_last_snapshot["turn_time_left"] = t_left
			_last_snapshot["timer_enabled"] = t_on
	)
	_ws_client.action_result_received.connect(func(ok: bool, _seq: int, err: String, detail: String) -> void:
		if not ok:
			action_rejected.emit(err, detail)
	)
	_ws_client.error_received.connect(func(code: String, msg: String) -> void:
		action_rejected.emit(code, msg)
	)

	_upnp = UPnPHelper.new()
	_upnp.mapping_finished.connect(func(res: Dictionary) -> void:
		upnp_status_updated.emit(res)
	)


func _process(delta: float) -> void:
	if _upnp != null and _upnp.is_busy():
		_upnp.poll()

	if mode == Contracts.SessionMode.LOCAL_AI:
		_tick_local_ai(delta)
	elif mode == Contracts.SessionMode.PUZZLE:
		_tick_local_timer(delta)


func start_local_ai(difficulty: int = Contracts.AIDifficulty.STANDARD, p_timer_enabled: bool = true, seed_val: int = 0) -> void:
	shutdown()
	mode = Contracts.SessionMode.LOCAL_AI
	local_player_id = Contracts.PlayerId.P1
	ai_difficulty = difficulty
	timer_enabled = p_timer_enabled
	_match_over_emitted = false

	_engine = _create_engine()
	if _engine != null:
		var use_seed := seed_val if seed_val != 0 else int(Time.get_unix_time_from_system())
		if _engine.has_method("new_match"):
			_engine.call("new_match", use_seed, timer_enabled)
		elif _engine.has_method("reset"):
			_engine.call("reset", use_seed)
		if _engine.has_method("set_timer_enabled"):
			_engine.call("set_timer_enabled", timer_enabled)
		_ai = TacticalAI.new(Contracts.PlayerId.P2, difficulty, use_seed + 777)
		_recorder = _create_recorder()
		_turn_time_left = Contracts.DEPLOY_TIME_LIMIT_SEC
		_emit_local_snapshot()
	network_status.emit("LOCAL_AI_READY")


func start_online_host(port: int, room_code: String, p_timer_enabled: bool = true, use_upnp: bool = true, player_name: String = "HOST") -> int:
	shutdown()
	mode = Contracts.SessionMode.ONLINE_HOST
	timer_enabled = p_timer_enabled
	_match_over_emitted = false

	var rc := NetProtocol.sanitize_room_code(room_code)
	if rc.is_empty():
		rc = NetProtocol.generate_room_code(6)

	var err := _ws_server.start_server(port, rc, timer_enabled)
	if err != OK:
		action_rejected.emit("HOST_FAILED", "Could not listen on port %d" % port)
		return err

	if use_upnp:
		_upnp.request_tcp_mapping(port, "GHOSTBAND-" + rc)

	# Host joins its own authoritative server over loopback as P1.
	return _ws_client.connect_to_server("ws://127.0.0.1:%d" % port, rc, player_name)


func start_online_join(address: String, room_code: String, player_name: String = "OPERATOR", resume_token: String = "") -> int:
	shutdown()
	mode = Contracts.SessionMode.ONLINE_JOIN
	_match_over_emitted = false
	return _ws_client.connect_to_server(address, room_code, player_name, resume_token)


func start_puzzle(puzzle_id: String) -> bool:
	shutdown()
	mode = Contracts.SessionMode.PUZZLE
	local_player_id = Contracts.PlayerId.P1
	timer_enabled = false
	_puzzle_id = puzzle_id
	_match_over_emitted = false

	_engine = _create_engine()
	if _engine == null:
		return false

	var puzzle_dict: Dictionary = {}
	if FileAccess.file_exists("res://data/puzzles.json"):
		var raw := FileAccess.get_file_as_string("res://data/puzzles.json")
		var parsed: Variant = JSON.parse_string(raw)
		var arr: Array = []
		if parsed is Array:
			arr = parsed
		elif parsed is Dictionary and parsed.has("puzzles") and parsed["puzzles"] is Array:
			arr = parsed["puzzles"]
		for item in arr:
			if item is Dictionary and str(item.get("id", "")) == puzzle_id:
				puzzle_dict = item
				break

	if puzzle_dict.is_empty():
		action_rejected.emit("PUZZLE_LOAD_FAILED", "Could not find puzzle %s" % puzzle_id)
		return false

	if _engine.has_method("load_puzzle"):
		_engine.call("load_puzzle", puzzle_dict)
	else:
		action_rejected.emit("PUZZLE_LOAD_FAILED", "Engine missing load_puzzle")
		return false

	_puzzle_max_turns = maxi(1, int(puzzle_dict.get("max_turns", 1)))
	_puzzle_turns_used = 0
	_recorder = _create_recorder()
	_emit_local_snapshot()
	network_status.emit("PUZZLE_READY:" + puzzle_id)
	return true


func host_online(port: int, room_code: String, p_timer_enabled: bool = true, use_upnp: bool = true, player_name: String = "HOST") -> int:
	return start_online_host(port, room_code, p_timer_enabled, use_upnp, player_name)


func join_online(address: String, room_code: String, player_name: String = "OPERATOR", resume_token: String = "") -> int:
	return start_online_join(address, room_code, player_name, resume_token)


func get_replay_meta() -> Dictionary:
	var frames: Array = _replay_data.get("frames", [])
	return {
		"total_frames": frames.size(),
		"start_index": _replay_index,
		"graze_indices": get_replay_graze_indices(),
		"frames": frames,
		"winner": int(_replay_data.get("winner", -1)),
		"win_reason": str(_replay_data.get("win_reason", ""))
	}


func get_replay_frame(index: int) -> Dictionary:
	var frames: Array = _replay_data.get("frames", [])
	if index < 0 or index >= frames.size():
		return {}
	var f: Variant = frames[index]
	return f if f is Dictionary else {}


func restart_puzzle() -> bool:
	if _puzzle_id.is_empty():
		return false
	return start_puzzle(_puzzle_id)


func start_replay(replay_dict: Dictionary, view_mode: int = Contracts.ViewMode.GOD_VIEW) -> void:
	shutdown()
	mode = Contracts.SessionMode.REPLAY
	_replay_data = replay_dict
	_replay_view_mode = view_mode
	_replay_index = 0
	var frames: Array = _replay_data.get("frames", [])
	for i in range(frames.size()):
		var f: Variant = frames[i]
		if f is Dictionary:
			var gsnap: Dictionary = f.get("god_snapshot", {})
			if int(gsnap.get("phase", 0)) >= Contracts.Phase.ACTION and not (gsnap.get("all_units", []) as Array).is_empty():
				_replay_index = i
				break
	_match_over_emitted = false
	seek_replay(_replay_index)
	network_status.emit("REPLAY_READY")


func set_replay_view_mode(view_mode: int) -> void:
	_replay_view_mode = view_mode
	if mode == Contracts.SessionMode.REPLAY:
		seek_replay(_replay_index)


func seek_replay(index: int) -> void:
	if mode != Contracts.SessionMode.REPLAY:
		return
	var frames: Array = _replay_data.get("frames", [])
	if frames.is_empty():
		return
	_replay_index = clampi(index, 0, frames.size() - 1)
	var frame: Dictionary = frames[_replay_index]
	var snap: Dictionary = {}
	match _replay_view_mode:
		Contracts.ViewMode.P1_FOG:
			snap = frame.get("p1_snapshot", frame.get("god_snapshot", {}))
		Contracts.ViewMode.P2_FOG:
			snap = frame.get("p2_snapshot", frame.get("god_snapshot", {}))
		_:
			snap = frame.get("god_snapshot", {})
	_last_snapshot = snap
	snapshot_updated.emit(snap)
	var has_graze := bool(frame.get("has_graze", false))
	var evs: Array = frame.get("raw_events", [])
	var cues: Array = []
	for ev in evs:
		if ev is Dictionary:
			if ev.has("audio_cue"):
				cues.append({
					"cue": int(ev["audio_cue"]),
					"layered_shield_tail": bool(ev.get("layered_shield_tail", false))
				})
			elif ev.has("cue"):
				cues.append(ev["cue"])
	events_dispatched.emit(evs, cues)
	replay_frame_changed.emit(_replay_index, frames.size(), has_graze)


func get_replay_graze_indices() -> Array[int]:
	var out: Array[int] = []
	var frames: Array = _replay_data.get("frames", [])
	for i in range(frames.size()):
		var f: Variant = frames[i]
		if f is Dictionary and bool(f.get("has_graze", false)):
			out.append(i)
	return out


func get_replay_data() -> Dictionary:
	if _recorder != null and _recorder.has_method("to_dict"):
		var d: Variant = _recorder.call("to_dict")
		if d is Dictionary and not (d.get("frames", []) as Array).is_empty():
			return d
	if not _replay_data.is_empty() and not (_replay_data.get("frames", []) as Array).is_empty():
		return _replay_data
	const LATEST_PATH := "user://replays/latest_match.json"
	if FileAccess.file_exists(LATEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LATEST_PATH))
		if parsed is Dictionary and not (parsed.get("frames", []) as Array).is_empty():
			_replay_data = parsed
			return parsed
	return _replay_data


func get_current_snapshot() -> Dictionary:
	return _last_snapshot


func get_latest_snapshot() -> Dictionary:
	return _last_snapshot


func get_room_code() -> String:
	if mode == Contracts.SessionMode.ONLINE_HOST and _ws_server != null:
		return _ws_server.room_code
	if _ws_client != null:
		return _ws_client.get_room_code()
	return ""


func submit_action(cmd: Dictionary) -> void:
	var enriched := cmd.duplicate(true)
	enriched["player"] = local_player_id

	if mode == Contracts.SessionMode.ONLINE_HOST or mode == Contracts.SessionMode.ONLINE_JOIN:
		_ws_client.send_action(enriched)
		return

	if mode == Contracts.SessionMode.LOCAL_AI or mode == Contracts.SessionMode.PUZZLE:
		_apply_local_action(enriched, true)


func _autosave_replay() -> void:
	if _recorder == null or not _recorder.has_method("to_dict"):
		return
	var d: Variant = _recorder.call("to_dict")
	if not (d is Dictionary) or (d.get("frames", []) as Array).is_empty():
		return
	_replay_data = d
	if DisplayServer.get_name() == "headless":
		return
	if _recorder.has_method("save_to_file"):
		DirAccess.make_dir_recursive_absolute("user://replays")
		_recorder.call("save_to_file", "user://replays/latest_match.json")


func reset_session() -> void:
	_autosave_replay()
	shutdown()
	_match_over_emitted = false
	_replay_index = 0
	_puzzle_id = ""
	_turn_time_left = Contracts.TURN_TIME_LIMIT_SEC


func ensure_sample_replay() -> Dictionary:
	const SAMPLE_PATH := "user://replays/sample_demo_replay.json"
	if FileAccess.file_exists(SAMPLE_PATH):
		var raw := FileAccess.get_file_as_string(SAMPLE_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary and parsed.has("frames") and not (parsed["frames"] as Array).is_empty():
			return parsed

	var eng := _create_engine()
	if eng == null:
		return {}
	if eng.has_method("new_match"):
		eng.call("new_match", 2026, false)
	elif eng.has_method("reset"):
		eng.call("reset", 2026)

	var fog_script: Script = load("res://scripts/core/fog_filter.gd")
	var ai1 := TacticalAI.new(Contracts.PlayerId.P1, Contracts.AIDifficulty.HARD, 101)
	var ai2 := TacticalAI.new(Contracts.PlayerId.P2, Contracts.AIDifficulty.HARD, 202)
	var rec := _create_recorder()

	var d1 := ai1.choose_draft()
	var d2 := ai2.choose_draft()
	eng.call("apply_action", {"type": "SUBMIT_DRAFT", "player": 0, "roster": d1})
	eng.call("apply_action", {"type": "SUBMIT_DRAFT", "player": 1, "roster": d2})
	eng.call("apply_action", {"type": "SUBMIT_DEPLOY", "player": 0, "placements": ai1.choose_deploy(d1, 0)})
	eng.call("apply_action", {"type": "SUBMIT_DEPLOY", "player": 1, "placements": ai2.choose_deploy(d2, 1)})

	var frames: Array = []
	for step in range(20):
		var st: Dictionary = eng.get("state")
		var phase := int(st.get("phase", Contracts.Phase.ACTION))
		if phase == Contracts.Phase.GAME_OVER:
			break
		var active := int(st.get("active_player", 0))
		var vm := Contracts.ViewMode.P1_FOG if active == 0 else Contracts.ViewMode.P2_FOG
		var snap: Dictionary = fog_script.call("build_client_snapshot", st, vm) if fog_script != null else {}
		var ai := ai1 if active == 0 else ai2
		var cmd := ai.choose_next_action(snap)
		var res: Variant = eng.call("apply_action", cmd)
		var evs: Array = res.get("events", []) if res is Dictionary else []
		var st_after: Dictionary = eng.get("state")
		if rec != null and rec.has_method("record_step"):
			rec.call("record_step", st_after, active, cmd, evs)
		var has_graze := false
		for ev in evs:
			if ev is Dictionary and bool(ev.get("graze", false)):
				has_graze = true
				break
		frames.append({
			"turn_idx": step,
			"round": int(st_after.get("round", 1)),
			"actor": active,
			"cmd": cmd,
			"raw_events": evs,
			"god_snapshot": fog_script.call("build_client_snapshot", st_after, Contracts.ViewMode.GOD_VIEW) if fog_script != null else {},
			"p1_snapshot": fog_script.call("build_client_snapshot", st_after, Contracts.ViewMode.P1_FOG) if fog_script != null else {},
			"p2_snapshot": fog_script.call("build_client_snapshot", st_after, Contracts.ViewMode.P2_FOG) if fog_script != null else {},
			"has_graze": has_graze
		})

	var replay_dict: Dictionary = {}
	if rec != null and rec.has_method("to_dict"):
		var rd: Variant = rec.call("to_dict")
		if rd is Dictionary and not (rd.get("frames", []) as Array).is_empty():
			replay_dict = rd
	if replay_dict.is_empty():
		replay_dict = {
			"match_id": "SAMPLE_DEMO_2026",
			"seed": 2026,
			"frames": frames
		}

	DirAccess.make_dir_recursive_absolute("user://replays")
	var f := FileAccess.open(SAMPLE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(replay_dict))
		f.close()
	return replay_dict


func shutdown() -> void:
	if _ws_client != null:
		_ws_client.disconnect_from_server(true)
	if _ws_server != null:
		_ws_server.stop_server()
	if _upnp != null:
		_upnp.release_mapping()
	_engine = null
	_ai = null
	_ai_pending = false
	_ai_draft_roster = []
	_ai_think_delay = 0.0
	_last_snapshot = {}


func _apply_local_action(cmd: Dictionary, by_human: bool) -> bool:
	if _engine == null:
		action_rejected.emit("NO_ENGINE", "Match engine is not initialized.")
		return false

	var actor := int(cmd.get("player", local_player_id))
	var res: Variant = _engine.call("apply_action", cmd)
	if not (res is Dictionary) or not bool(res.get("ok", false)):
		var err_code := "ILLEGAL_ACTION"
		if res is Dictionary:
			err_code = str(res.get("reason", res.get("error", err_code)))
		if by_human:
			action_rejected.emit(err_code, "")
		return false

	var raw_events: Array = res.get("events", [])
	var fog_events := _filter_events(raw_events, local_player_id)
	var cues: Array = []
	for ev in fog_events:
		if ev is Dictionary:
			if ev.has("audio_cue"):
				cues.append({
					"cue": int(ev["audio_cue"]),
					"layered_shield_tail": bool(ev.get("layered_shield_tail", false))
				})
			elif ev.has("cue"):
				cues.append(ev["cue"])
	if not fog_events.is_empty():
		events_dispatched.emit(fog_events, cues)

	if mode == Contracts.SessionMode.LOCAL_AI and _ai != null and actor == Contracts.PlayerId.P2:
		var ai_events := _filter_events(raw_events, Contracts.PlayerId.P2)
		_ai.observe_events(ai_events)

	if _recorder != null and _recorder.has_method("record_step"):
		_recorder.call("record_step", _engine.state, actor, cmd, raw_events)
		if mode == Contracts.SessionMode.LOCAL_AI and int(_engine.state.get("phase", 0)) >= Contracts.Phase.ACTION:
			_autosave_replay()

	# In LOCAL_AI, auto-submit AI draft/deploy right after human submits.
	if mode == Contracts.SessionMode.LOCAL_AI and by_human and _ai != null:
		var ctype := str(cmd.get("type", ""))
		if ctype == "SUBMIT_DRAFT":
			_ai_draft_roster = _ai.choose_draft()
			_apply_local_action({"type": "SUBMIT_DRAFT", "player": Contracts.PlayerId.P2, "roster": _ai_draft_roster}, false)
		elif ctype == "SUBMIT_DEPLOY":
			if _ai_draft_roster.is_empty():
				_ai_draft_roster = _ai.choose_draft()
			_apply_local_action({"type": "SUBMIT_DEPLOY", "player": Contracts.PlayerId.P2, "placements": _ai.choose_deploy(_ai_draft_roster, Contracts.PlayerId.P2)}, false)

	# In PUZZLE mode, never leave control stuck on P2 (there is no AI in puzzle mode).
	if mode == Contracts.SessionMode.PUZZLE and _engine != null:
		var st_puz: Dictionary = _engine.get("state")
		if int(st_puz.get("phase", -1)) == Contracts.Phase.ACTION and int(st_puz.get("active_player", 0)) == Contracts.PlayerId.P2:
			_puzzle_turns_used += 1
			if _puzzle_turns_used >= _puzzle_max_turns:
				st_puz["phase"] = Contracts.Phase.GAME_OVER
				st_puz["winner"] = Contracts.PlayerId.P2
				st_puz["win_reason"] = "PUZZLE_TURN_LIMIT"
			else:
				_engine.call("apply_action", {"type": "END_TURN", "player": Contracts.PlayerId.P2})

	_emit_local_snapshot()
	_check_ai_turn()
	return true


func _tick_local_ai(delta: float) -> void:
	_tick_local_timer(delta)
	if not _ai_pending or _ai == null or _engine == null:
		return
	_ai_think_delay -= delta
	if _ai_think_delay > 0.0:
		return

	var phase := _get_phase()
	var active := _get_active_player()
	if phase != Contracts.Phase.ACTION or active != Contracts.PlayerId.P2:
		_ai_pending = false
		_ai_turn_steps = 0
		return

	_ai_turn_steps += 1
	if _ai_turn_steps > 24:
		_ai_turn_steps = 0
		_apply_local_action({"type": "END_TURN", "player": Contracts.PlayerId.P2}, false)
		return

	var p2_snap := _build_snapshot(Contracts.ViewMode.P2_FOG)
	var cmd := _ai.choose_next_action(p2_snap)
	var ok := _apply_local_action(cmd, false)
	if not ok and str(cmd.get("type", "")) != "END_TURN":
		_apply_local_action({"type": "END_TURN", "player": Contracts.PlayerId.P2}, false)
	_ai_think_delay = 0.25


func _tick_local_timer(delta: float) -> void:
	if not timer_enabled or _engine == null:
		return
	var phase := _get_phase()
	if phase == Contracts.Phase.ACTION or phase == Contracts.Phase.DEPLOY:
		_turn_time_left = maxf(0.0, _turn_time_left - delta)
		if not _last_snapshot.is_empty():
			_last_snapshot["turn_time_left"] = _turn_time_left
		if _turn_time_left <= 0.0 and phase == Contracts.Phase.ACTION:
			var active := _get_active_player()
			_apply_local_action({"type": "END_TURN", "player": active}, false)
			_turn_time_left = Contracts.TURN_TIME_LIMIT_SEC


func _check_ai_turn() -> void:
	if mode != Contracts.SessionMode.LOCAL_AI or _engine == null:
		_ai_pending = false
		return
	var phase := _get_phase()
	var active := _get_active_player()
	if phase == Contracts.Phase.ACTION and active == Contracts.PlayerId.P2:
		if not _ai_pending:
			_ai_turn_steps = 0
		_ai_pending = true
		_ai_think_delay = 0.30
	else:
		_ai_pending = false
		_ai_turn_steps = 0


func _emit_local_snapshot() -> void:
	var view_mode := Contracts.ViewMode.P1_FOG if local_player_id == Contracts.PlayerId.P1 else Contracts.ViewMode.P2_FOG
	var snap := _build_snapshot(view_mode)
	snap["timer_enabled"] = timer_enabled
	snap["turn_time_left"] = _turn_time_left
	_last_snapshot = snap
	snapshot_updated.emit(snap)
	_check_match_end(snap)


func _check_match_end(snap: Dictionary) -> void:
	if _match_over_emitted:
		return
	if int(snap.get("phase", -1)) == Contracts.Phase.GAME_OVER:
		_autosave_replay()
		_match_over_emitted = true
		match_ended.emit({
			"winner": int(snap.get("winner", -1)),
			"win_reason": str(snap.get("win_reason", "")),
			"round": int(snap.get("round", 0)),
			"has_replay": (_recorder != null or not _replay_data.is_empty())
		})


func _build_snapshot(view_mode: int) -> Dictionary:
	if _engine == null:
		return {}
	if _engine.has_method("get_client_snapshot"):
		return _engine.call("get_client_snapshot", view_mode)
	var fog_script: Script = load("res://scripts/core/fog_filter.gd")
	if fog_script != null and fog_script.has_method("build_client_snapshot"):
		var state: Variant = _engine.get("state") if _engine.get("state") != null else _engine
		return fog_script.call("build_client_snapshot", state, view_mode)
	return {}


func _filter_events(raw_events: Array, observer: int) -> Array:
	var fog_script: Script = load("res://scripts/core/fog_filter.gd")
	if fog_script != null and fog_script.has_method("filter_events"):
		return fog_script.call("filter_events", raw_events, observer)
	return raw_events


func _get_phase() -> int:
	if _engine == null:
		return Contracts.Phase.DRAFT
	if _engine.has_method("get_phase"):
		return int(_engine.call("get_phase"))
	var st: Variant = _engine.get("state")
	if st is Dictionary:
		return int((st as Dictionary).get("phase", Contracts.Phase.DRAFT))
	return Contracts.Phase.DRAFT


func _get_active_player() -> int:
	if _engine == null:
		return Contracts.PlayerId.P1
	if _engine.has_method("get_active_player"):
		return int(_engine.call("get_active_player"))
	var st: Variant = _engine.get("state")
	if st is Dictionary:
		return int((st as Dictionary).get("active_player", Contracts.PlayerId.P1))
	return Contracts.PlayerId.P1


func _create_engine() -> RefCounted:
	var script_res: Script = load("res://scripts/core/match_engine.gd")
	if script_res != null:
		var inst: Variant = script_res.new()
		if inst is RefCounted:
			return inst
	return null


func _create_recorder() -> RefCounted:
	var script_res: Script = load("res://scripts/core/replay_recorder.gd")
	if script_res != null:
		var inst: Variant = script_res.new()
		if inst is RefCounted:
			return inst
	return null
