extends SceneTree

# Dedicated headless WebSocket server CLI launcher for VPS / cloud / tunnel hosting.
# Usage:
#   godot --headless --path . --script res://scripts/net/dedicated_server.gd -- --server --port=7777 --room=GHOST1 --timer=1

const NetProtocol = preload("res://scripts/net/protocol.gd")
const WSServer = preload("res://scripts/net/ws_server.gd")

var _server: WSServer = null
var _port: int = NetProtocol.DEFAULT_PORT
var _room_code: String = "GHOST1"
var _timer_enabled: bool = true
var _bind_address: String = "*"
var _last_msec: int = 0


func _init() -> void:
	_parse_args()
	_server = WSServer.new()
	_server.log_message.connect(func(msg: String) -> void:
		print("[DEDICATED] ", msg)
	)
	_server.peer_connected.connect(func(pid: int, pname: String) -> void:
		print("[DEDICATED] Operator connected: P%d (%s)" % [pid + 1, pname])
	)
	_server.peer_disconnected.connect(func(pid: int) -> void:
		print("[DEDICATED] Operator disconnected: P%d" % [pid + 1])
	)
	_server.match_started.connect(func() -> void:
		print("[DEDICATED] Match started in room %s" % _room_code)
	)

	var err := _server.start_server(_port, _room_code, _timer_enabled, _bind_address)
	if err != OK:
		print("[DEDICATED] ERROR: failed to bind port %d (err=%d)" % [_port, err])
		quit(1)
		return
	_last_msec = Time.get_ticks_msec()
	print("[DEDICATED] Ready on ws://%s:%d room=%s timer=%s" % [_bind_address, _port, _room_code, str(_timer_enabled)])


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	for arg in args:
		if arg.begins_with("--port="):
			_port = clampi(int(arg.substr(7)), 1, 65535)
		elif arg.begins_with("--room="):
			_room_code = NetProtocol.sanitize_room_code(arg.substr(7))
		elif arg.begins_with("--timer="):
			var val := arg.substr(8).to_lower()
			_timer_enabled = (val == "1" or val == "true" or val == "yes")
		elif arg.begins_with("--bind="):
			_bind_address = arg.substr(7).strip_edges()
	if _room_code.is_empty():
		_room_code = "GHOST1"


func _process(delta: float) -> bool:
	if _server != null and _server.is_running():
		var now := Time.get_ticks_msec()
		var dt := clampf(float(now - _last_msec) / 1000.0, 0.001, 0.25) if _last_msec > 0 else delta
		_last_msec = now
		_server.poll(dt)
	return false


func _finalize() -> void:
	if _server != null:
		_server.stop_server()
