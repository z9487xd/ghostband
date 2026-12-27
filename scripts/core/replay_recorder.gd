class_name ReplayRecorder
extends RefCounted

const REPLAY_DIR := "user://replays"

var match_id: String = ""
var seed: int = 0
var draft_p1: Array = []
var draft_p2: Array = []
var deploy_p1: Array = []
var deploy_p2: Array = []
var frames: Array = []
var winner: int = -1
var win_reason: String = ""

func start(p_match_id: String, p_seed: int) -> void:
	match_id = p_match_id
	seed = p_seed
	draft_p1 = []
	draft_p2 = []
	deploy_p1 = []
	deploy_p2 = []
	frames = []
	winner = -1
	win_reason = ""

func record_draft(player: int, roster: Array) -> void:
	if player == 0:
		draft_p1 = roster.duplicate(true)
	else:
		draft_p2 = roster.duplicate(true)

func record_deploy(player: int, placements: Array) -> void:
	if player == 0:
		deploy_p1 = placements.duplicate(true)
	else:
		deploy_p2 = placements.duplicate(true)

func record_step(state: Dictionary, actor: int, cmd: Dictionary, raw_events: Array) -> Dictionary:
	var has_graze := false
	for ev in raw_events:
		if bool(ev.get("graze", false)):
			has_graze = true
			break
	var frame := {
		"turn_idx": frames.size(),
		"round": int(state.get("round", 1)),
		"actor": actor,
		"cmd": cmd.duplicate(true),
		"raw_events": raw_events.duplicate(true),
		"god_snapshot": FogFilter.build_client_snapshot(state, Contracts.ViewMode.GOD_VIEW),
		"p1_snapshot": FogFilter.build_client_snapshot(state, Contracts.ViewMode.P1_FOG),
		"p2_snapshot": FogFilter.build_client_snapshot(state, Contracts.ViewMode.P2_FOG),
		"has_graze": has_graze
	}
	frames.append(frame)
	if int(state.get("winner", -1)) != -1:
		winner = int(state["winner"])
		win_reason = str(state.get("win_reason", ""))
	return frame

func get_graze_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(frames.size()):
		if bool(frames[i].get("has_graze", false)):
			out.append(i)
	return out

func get_frame_snapshot(index: int, view_mode: int) -> Dictionary:
	if index < 0 or index >= frames.size():
		return {}
	var frame: Dictionary = frames[index]
	match view_mode:
		Contracts.ViewMode.P1_FOG:
			return frame.get("p1_snapshot", {})
		Contracts.ViewMode.P2_FOG:
			return frame.get("p2_snapshot", {})
		_:
			return frame.get("god_snapshot", {})

func to_dict() -> Dictionary:
	return {
		"version": 1,
		"match_id": match_id,
		"seed": seed,
		"draft_p1": draft_p1,
		"draft_p2": draft_p2,
		"deploy_p1": deploy_p1,
		"deploy_p2": deploy_p2,
		"winner": winner,
		"win_reason": win_reason,
		"frames": frames
	}

func from_dict(data: Dictionary) -> void:
	match_id = str(data.get("match_id", ""))
	seed = int(data.get("seed", 0))
	draft_p1 = data.get("draft_p1", []).duplicate(true)
	draft_p2 = data.get("draft_p2", []).duplicate(true)
	deploy_p1 = data.get("deploy_p1", []).duplicate(true)
	deploy_p2 = data.get("deploy_p2", []).duplicate(true)
	winner = int(data.get("winner", -1))
	win_reason = str(data.get("win_reason", ""))
	frames = data.get("frames", []).duplicate(true)

func save_to_file(path: String = "") -> String:
	var target_path := path
	if target_path == "":
		DirAccess.make_dir_recursive_absolute(REPLAY_DIR)
		target_path = "%s/%s.json" % [REPLAY_DIR, match_id if match_id != "" else "replay_latest"]
	var file := FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		push_error("ReplayRecorder: failed to write %s" % target_path)
		return ""
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	return target_path

func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		from_dict(parsed)
		return true
	return false

static func list_saved_replays() -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(REPLAY_DIR):
		return out
	var dir := DirAccess.open(REPLAY_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			out.append("%s/%s" % [REPLAY_DIR, fname])
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out
