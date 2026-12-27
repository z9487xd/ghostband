class_name WSClient
extends Node

# WebSocket client supporting ip:port, ws://, and wss:// URLs with room-code handshake
# and automatic snapshot/event/status signal dispatch.

const NetProtocol = preload("res://scripts/net/protocol.gd")

signal snapshot_received(snapshot: Dictionary)
signal events_received(events: Array, audio_cues: Array)
signal timer_synced(phase: int, active_player: int, time_left: float, timer_enabled: bool)
signal room_status_received(status: Dictionary)
signal action_result_received(ok: bool, seq: int, error_code: String, detail: String)
signal connection_status_changed(status: String)
signal error_received(code: String, message: String)
signal welcomed(player_id: int, room_code: String, timer_enabled: bool)

var _peer := WebSocketPeer.new()
var _connected: bool = false
var _connecting: bool = false
var _hello_sent: bool = false
var _url: String = ""
var _room_code: String = ""
var _player_name: String = "OPERATOR"
var _resume_token: String = ""
var _player_id: int = -1
var _seq: int = 0


func connect_to_server(address: String, room_code: String, player_name: String = "OPERATOR", resume_token: String = "") -> int:
	disconnect_from_server()
	_url = NetProtocol.normalize_ws_url(address, NetProtocol.DEFAULT_PORT)
	_room_code = NetProtocol.sanitize_room_code(room_code)
	_player_name = NetProtocol.sanitize_player_name(player_name)
	_resume_token = resume_token
	_peer = WebSocketPeer.new()
	_hello_sent = false
	_connected = false
	_connecting = true
	connection_status_changed.emit("CONNECTING")
	var err := _peer.connect_to_url(_url)
	if err != OK:
		_connecting = false
		connection_status_changed.emit("ERROR")
		error_received.emit("CONNECT_FAILED", "Could not connect to %s (err %d)" % [_url, err])
		return err
	return OK


func disconnect_from_server(send_leave: bool = true) -> void:
	if _connected and send_leave and _peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_dict(NetProtocol.make_leave())
	if _peer.get_ready_state() == WebSocketPeer.STATE_OPEN or _peer.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		_peer.close()
	_connected = false
	_connecting = false
	_hello_sent = false
	_player_id = -1


func is_ws_connected() -> bool:
	return _connected


func get_player_id() -> int:
	return _player_id


func get_resume_token() -> String:
	return _resume_token


func get_room_code() -> String:
	return _room_code


func send_action(cmd: Dictionary) -> int:
	if not _connected:
		error_received.emit("NOT_CONNECTED", "Cannot send action while disconnected.")
		return -1
	_seq += 1
	_send_dict(NetProtocol.make_action(cmd, _seq))
	return _seq


func request_sync() -> void:
	if _connected:
		_send_dict(NetProtocol.make_request_sync())


func send_ping() -> void:
	if _connected:
		_send_dict(NetProtocol.make_ping(Time.get_ticks_msec()))


func _process(_delta: float) -> void:
	poll()


func poll() -> void:
	if not _connecting and not _connected:
		return
	_peer.poll()
	var state := _peer.get_ready_state()
	match state:
		WebSocketPeer.STATE_OPEN:
			if not _hello_sent:
				_connected = true
				_connecting = false
				_hello_sent = true
				connection_status_changed.emit("CONNECTED")
				_send_dict(NetProtocol.make_hello(_room_code, _player_name, _resume_token))
			while _peer.get_available_packet_count() > 0:
				var raw := _peer.get_packet().get_string_from_utf8()
				_handle_message(raw)
		WebSocketPeer.STATE_CLOSED:
			var was_active := _connected or _connecting
			_connected = false
			_connecting = false
			_hello_sent = false
			if was_active:
				connection_status_changed.emit("DISCONNECTED")


func _send_dict(payload: Dictionary) -> void:
	if _peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_peer.send_text(NetProtocol.encode(payload))


func _handle_message(raw: String) -> void:
	var msg := NetProtocol.decode(raw)
	if msg.is_empty():
		return
	var msg_type := str(msg.get("type", ""))
	match msg_type:
		NetProtocol.S2C_WELCOME:
			_player_id = int(msg.get("player_id", -1))
			_room_code = str(msg.get("room_code", _room_code))
			_resume_token = str(msg.get("resume_token", _resume_token))
			var timer_on := bool(msg.get("timer_enabled", true))
			welcomed.emit(_player_id, _room_code, timer_on)
			connection_status_changed.emit("IN_ROOM")
		NetProtocol.S2C_ROOM_STATUS:
			room_status_received.emit(msg)
		NetProtocol.S2C_STATE_SYNC:
			var snap: Variant = msg.get("snapshot", {})
			if snap is Dictionary:
				snapshot_received.emit(snap)
		NetProtocol.S2C_EVENT_BATCH:
			var evs: Variant = msg.get("events", [])
			var cues: Variant = msg.get("audio_cues", [])
			events_received.emit(
				evs if evs is Array else [],
				cues if cues is Array else []
			)
		NetProtocol.S2C_TIMER_SYNC:
			timer_synced.emit(
				int(msg.get("phase", 0)),
				int(msg.get("active_player", 0)),
				float(msg.get("time_left", 0.0)),
				bool(msg.get("timer_enabled", false))
			)
		NetProtocol.S2C_ACTION_RESULT:
			action_result_received.emit(
				bool(msg.get("ok", false)),
				int(msg.get("seq", 0)),
				str(msg.get("error", "")),
				str(msg.get("detail", ""))
			)
		NetProtocol.S2C_ERROR:
			error_received.emit(str(msg.get("code", "ERROR")), str(msg.get("message", "")))
		NetProtocol.S2C_PONG:
			pass
