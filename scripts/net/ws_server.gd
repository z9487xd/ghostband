class_name WSServer
extends Node

# Authoritative WebSocket game server over TCPServer + WebSocketPeer.
# Supports room codes, session resume tokens, authoritative turn/deploy timers,
# and strict FogFilter-scrubbed STATE_SYNC + EVENT_BATCH broadcasts.

const Contracts = preload("res://scripts/core/contracts.gd")
const NetProtocol = preload("res://scripts/net/protocol.gd")

signal server_started(port: int, room_code: String)
signal server_stopped()
signal peer_connected(player_id: int, player_name: String)
signal peer_disconnected(player_id: int)
signal match_started()
signal log_message(text: String)

var port: int = NetProtocol.DEFAULT_PORT
var room_code: String = "GHOST1"
var timer_enabled: bool = true
var bind_address: String = "*"

var _tcp := TCPServer.new()
var _running: bool = false
var _pending_peers: Array[Dictionary] = []
var _slots: Dictionary = {} # player_id (0 or 1) -> { "peer", "name", "token", "connected" }
var _engine: RefCounted = null
var _match_started: bool = false
var _turn_time_left: float = Contracts.TURN_TIME_LIMIT_SEC
var _last_timer_sync_accum: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func start_server(p_port: int = NetProtocol.DEFAULT_PORT, p_room_code: String = "", p_timer_enabled: bool = true, p_bind_address: String = "*") -> int:
	stop_server()
	port = p_port
	room_code = NetProtocol.sanitize_room_code(p_room_code)
	if room_code.is_empty():
		room_code = NetProtocol.generate_room_code(6)
	timer_enabled = p_timer_enabled
	bind_address = p_bind_address

	var err := _tcp.listen(port, bind_address)
	if err != OK:
		log_message.emit("Failed to listen on %s:%d (err %d)" % [bind_address, port, err])
		return err

	_running = true
	_slots.clear()
	_pending_peers.clear()
	_match_started = false
	_engine = _create_engine()
	if _engine != null and _engine.has_method("set_timer_enabled"):
		_engine.call("set_timer_enabled", timer_enabled)
	log_message.emit("WSServer listening on %s:%d room=%s timer=%s" % [bind_address, port, room_code, str(timer_enabled)])
	server_started.emit(port, room_code)
	return OK


func stop_server() -> void:
	if not _running:
		return
	for pid in _slots.keys():
		var slot: Dictionary = _slots[pid]
		var ws: WebSocketPeer = slot.get("peer", null)
		if ws != null:
			ws.close()
	for entry in _pending_peers:
		var ws: WebSocketPeer = entry.get("peer", null)
		if ws != null:
			ws.close()
	_slots.clear()
	_pending_peers.clear()
	_tcp.stop()
	_running = false
	_match_started = false
	log_message.emit("WSServer stopped")
	server_stopped.emit()


func is_running() -> bool:
	return _running


func get_connected_player_ids() -> Array:
	var out: Array = []
	for pid in _slots.keys():
		var slot: Dictionary = _slots[pid]
		if bool(slot.get("connected", false)):
			out.append(int(pid))
	out.sort()
	return out


func _process(delta: float) -> void:
	if not _running:
		return
	poll(delta)


func poll(delta: float = 0.016) -> void:
	if not _running:
		return

	# Accept new TCP connections and upgrade them to WebSocketPeer.
	while _tcp.is_connection_available():
		var stream := _tcp.take_connection()
		if stream == null:
			continue
		var ws := WebSocketPeer.new()
		var accept_err := ws.accept_stream(stream)
		if accept_err == OK:
			_pending_peers.append({"peer": ws, "age": 0.0})
		else:
			stream.disconnect_from_host()

	# Poll pending unauthenticated peers.
	var i := _pending_peers.size() - 1
	while i >= 0:
		var entry: Dictionary = _pending_peers[i]
		var ws: WebSocketPeer = entry["peer"]
		entry["age"] = float(entry["age"]) + delta
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			var handled := false
			while ws.get_available_packet_count() > 0:
				var raw := ws.get_packet().get_string_from_utf8()
				if _handle_pending_hello(ws, raw):
					_pending_peers.remove_at(i)
					handled = true
					break
			if not handled and float(entry["age"]) > 10.0:
				ws.close()
				_pending_peers.remove_at(i)
		elif st == WebSocketPeer.STATE_CLOSED or float(entry["age"]) > 10.0:
			_pending_peers.remove_at(i)
		i -= 1

	# Poll authenticated player slots.
	for pid in _slots.keys():
		var slot: Dictionary = _slots[pid]
		if not bool(slot.get("connected", false)):
			continue
		var ws: WebSocketPeer = slot["peer"]
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			while ws.get_available_packet_count() > 0:
				var raw := ws.get_packet().get_string_from_utf8()
				_handle_player_packet(int(pid), raw)
		elif st == WebSocketPeer.STATE_CLOSED:
			slot["connected"] = false
			peer_disconnected.emit(int(pid))
			_broadcast_room_status("PLAYER_%d_DISCONNECTED" % (int(pid) + 1))

	# Authoritative turn / deploy timers.
	if _match_started and timer_enabled and _engine != null:
		var phase := _get_phase()
		if phase == Contracts.Phase.DEPLOY or phase == Contracts.Phase.ACTION:
			_turn_time_left = maxf(0.0, _turn_time_left - delta)
			_last_timer_sync_accum += delta
			if _last_timer_sync_accum >= 0.5:
				_last_timer_sync_accum = 0.0
				_broadcast_timer_sync()
			if _turn_time_left <= 0.0:
				_handle_timeout(phase)


func _handle_pending_hello(ws: WebSocketPeer, raw: String) -> bool:
	var msg := NetProtocol.decode(raw)
	var v := NetProtocol.validate_c2s(msg)
	if not v.get("ok", false) or str(v.get("type", "")) != NetProtocol.C2S_HELLO:
		_send_ws(ws, NetProtocol.make_error(str(v.get("error", "INVALID_HELLO")), "Expected HELLO handshake."))
		ws.close()
		return true

	var req_room := NetProtocol.sanitize_room_code(str(msg.get("room_code", "")))
	if req_room != room_code:
		_send_ws(ws, NetProtocol.make_error("ROOM_MISMATCH", "Room code does not match server."))
		ws.close()
		return true

	var pname := NetProtocol.sanitize_player_name(str(msg.get("player_name", "OPERATOR")))
	var req_token := str(msg.get("resume_token", ""))

	# Resume existing slot by token if valid.
	var assigned_pid := -1
	if not req_token.is_empty():
		for pid in _slots.keys():
			var existing: Dictionary = _slots[pid]
			if str(existing.get("token", "")) == req_token:
				assigned_pid = int(pid)
				existing["peer"] = ws
				existing["name"] = pname
				existing["connected"] = true
				break

	if assigned_pid == -1:
		if not _slots.has(Contracts.PlayerId.P1):
			assigned_pid = Contracts.PlayerId.P1
		elif not _slots.has(Contracts.PlayerId.P2):
			assigned_pid = Contracts.PlayerId.P2
		else:
			_send_ws(ws, NetProtocol.make_error("ROOM_FULL", "Room already has 2 operators."))
			ws.close()
			return true
		var token := _generate_token()
		_slots[assigned_pid] = {
			"peer": ws,
			"name": pname,
			"token": token,
			"connected": true
		}

	var slot: Dictionary = _slots[assigned_pid]
	var match_id := _get_match_id()
	_send_ws(ws, NetProtocol.make_welcome(assigned_pid, room_code, str(slot["token"]), timer_enabled, match_id))
	peer_connected.emit(assigned_pid, pname)
	log_message.emit("Player %d (%s) joined room %s" % [assigned_pid, pname, room_code])

	if _slots.has(Contracts.PlayerId.P1) and _slots.has(Contracts.PlayerId.P2) and not _match_started:
		_match_started = true
		_reset_timer_for_phase(_get_phase())
		match_started.emit()
		_broadcast_room_status("MATCH_STARTED")
		_broadcast_all_snapshots()
	else:
		_broadcast_room_status("WAITING_FOR_OPPONENT")
		_send_snapshot_to(assigned_pid)
	return true


func _handle_player_packet(pid: int, raw: String) -> void:
	var msg := NetProtocol.decode(raw)
	var v := NetProtocol.validate_c2s(msg)
	var slot: Dictionary = _slots.get(pid, {})
	var ws: WebSocketPeer = slot.get("peer", null)
	if ws == null:
		return
	if not v.get("ok", false):
		_send_ws(ws, NetProtocol.make_error(str(v.get("error", "INVALID_PACKET"))))
		return

	var msg_type := str(v.get("type", ""))
	match msg_type:
		NetProtocol.C2S_PING:
			_send_ws(ws, NetProtocol.make_pong(int(msg.get("t", 0)), Time.get_ticks_msec()))
		NetProtocol.C2S_REQUEST_SYNC:
			_send_snapshot_to(pid)
		NetProtocol.C2S_LEAVE:
			slot["connected"] = false
			ws.close()
			peer_disconnected.emit(pid)
			_broadcast_room_status("PLAYER_%d_LEFT" % (pid + 1))
		NetProtocol.C2S_ACTION:
			var seq := int(msg.get("seq", 0))
			var cmd: Dictionary = msg.get("cmd", {}).duplicate(true)
			# Server strictly overrides player field with authenticated socket owner.
			cmd["player"] = pid
			_process_authoritative_action(pid, cmd, seq)


func _process_authoritative_action(pid: int, cmd: Dictionary, seq: int) -> void:
	var slot: Dictionary = _slots.get(pid, {})
	var ws: WebSocketPeer = slot.get("peer", null)
	if _engine == null:
		if ws != null:
			_send_ws(ws, NetProtocol.make_action_result(false, seq, "ENGINE_UNAVAILABLE"))
		return

	var prev_phase := _get_phase()
	var prev_active := _get_active_player()

	var result: Variant = _engine.call("apply_action", cmd)
	if not (result is Dictionary) or not bool(result.get("ok", false)):
		var err_code := "ILLEGAL_ACTION"
		if result is Dictionary:
			err_code = str(result.get("error", err_code))
		if ws != null:
			_send_ws(ws, NetProtocol.make_action_result(false, seq, err_code))
		return

	if ws != null:
		_send_ws(ws, NetProtocol.make_action_result(true, seq))

	var raw_events: Array = result.get("events", [])
	_broadcast_filtered_events(raw_events)

	var new_phase := _get_phase()
	var new_active := _get_active_player()
	if new_phase != prev_phase or new_active != prev_active:
		_reset_timer_for_phase(new_phase)
	_broadcast_all_snapshots()


func _handle_timeout(phase: int) -> void:
	if _engine == null:
		return
	if phase == Contracts.Phase.ACTION:
		var active := _get_active_player()
		_process_authoritative_action(active, {"type": "END_TURN", "player": active}, 0)
	elif phase == Contracts.Phase.DEPLOY:
		_reset_timer_for_phase(Contracts.Phase.DEPLOY)
		_broadcast_timer_sync()


func _reset_timer_for_phase(phase: int) -> void:
	if phase == Contracts.Phase.DEPLOY:
		_turn_time_left = Contracts.DEPLOY_TIME_LIMIT_SEC
	else:
		_turn_time_left = Contracts.TURN_TIME_LIMIT_SEC
	_last_timer_sync_accum = 0.0


func _broadcast_room_status(message: String = "") -> void:
	var msg := NetProtocol.make_room_status(room_code, get_connected_player_ids(), _get_phase(), _match_started, message)
	for pid in _slots.keys():
		var slot: Dictionary = _slots[pid]
		if bool(slot.get("connected", false)):
			_send_ws(slot["peer"], msg)


func _broadcast_timer_sync() -> void:
	var msg := NetProtocol.make_timer_sync(_get_phase(), _get_active_player(), _turn_time_left, timer_enabled)
	for pid in _slots.keys():
		var slot: Dictionary = _slots[pid]
		if bool(slot.get("connected", false)):
			_send_ws(slot["peer"], msg)


func _broadcast_all_snapshots() -> void:
	for pid in _slots.keys():
		_send_snapshot_to(int(pid))


func _send_snapshot_to(pid: int) -> void:
	var slot: Dictionary = _slots.get(pid, {})
	if not bool(slot.get("connected", false)):
		return
	var ws: WebSocketPeer = slot.get("peer", null)
	if ws == null:
		return
	var snap := _build_filtered_snapshot(pid)
	snap["timer_enabled"] = timer_enabled
	snap["turn_time_left"] = _turn_time_left
	_send_ws(ws, NetProtocol.make_state_sync(snap))


func _broadcast_filtered_events(raw_events: Array) -> void:
	if raw_events.is_empty():
		return
	for pid in _slots.keys():
		var slot: Dictionary = _slots[pid]
		if not bool(slot.get("connected", false)):
			continue
		var filtered := _filter_events_for_observer(raw_events, int(pid))
		if filtered.is_empty():
			continue
		var cues: Array = []
		for ev in filtered:
			if ev is Dictionary and ev.has("cue"):
				cues.append(ev["cue"])
		_send_ws(slot["peer"], NetProtocol.make_event_batch(filtered, cues))


func _build_filtered_snapshot(pid: int) -> Dictionary:
	if _engine == null:
		return {}
	var view_mode := Contracts.ViewMode.P1_FOG if pid == Contracts.PlayerId.P1 else Contracts.ViewMode.P2_FOG
	if _engine.has_method("get_client_snapshot"):
		return _engine.call("get_client_snapshot", view_mode)
	var fog_script: Script = load("res://scripts/core/fog_filter.gd")
	if fog_script != null and fog_script.has_method("build_client_snapshot"):
		var state: Variant = _engine.get("state") if _engine.get("state") != null else _engine
		return fog_script.call("build_client_snapshot", state, view_mode)
	return {}


func _filter_events_for_observer(raw_events: Array, pid: int) -> Array:
	var fog_script: Script = load("res://scripts/core/fog_filter.gd")
	if fog_script != null and fog_script.has_method("filter_events"):
		return fog_script.call("filter_events", raw_events, pid)
	return []


func _create_engine() -> RefCounted:
	var script_res: Script = load("res://scripts/core/match_engine.gd")
	if script_res != null:
		var inst: Variant = script_res.new()
		if inst is RefCounted:
			return inst
	return null


func _get_phase() -> int:
	if _engine != null and _engine.has_method("get_phase"):
		return int(_engine.call("get_phase"))
	return Contracts.Phase.DRAFT


func _get_active_player() -> int:
	if _engine != null and _engine.has_method("get_active_player"):
		return int(_engine.call("get_active_player"))
	return Contracts.PlayerId.P1


func _get_match_id() -> String:
	if _engine != null and _engine.has_method("get_match_id"):
		return str(_engine.call("get_match_id"))
	return room_code


func _send_ws(ws: WebSocketPeer, payload: Dictionary) -> void:
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(NetProtocol.encode(payload))


func _generate_token() -> String:
	return "%08x%08x" % [_rng.randi(), _rng.randi()]
