class_name NetProtocol
extends RefCounted

# JSON-RPC message types and validators for GHOSTBAND authoritative WebSocket transport.

const PROTOCOL_VERSION := 1
const DEFAULT_PORT := 7777
const MAX_PACKET_BYTES := 262144
const MAX_ROOM_CODE_LEN := 16
const MAX_PLAYER_NAME_LEN := 32

# Client -> Server message types
const C2S_HELLO := "HELLO"
const C2S_ACTION := "ACTION"
const C2S_PING := "PING"
const C2S_REQUEST_SYNC := "REQUEST_SYNC"
const C2S_LEAVE := "LEAVE"

# Server -> Client message types
const S2C_WELCOME := "WELCOME"
const S2C_ROOM_STATUS := "ROOM_STATUS"
const S2C_STATE_SYNC := "STATE_SYNC"
const S2C_EVENT_BATCH := "EVENT_BATCH"
const S2C_TIMER_SYNC := "TIMER_SYNC"
const S2C_ACTION_RESULT := "ACTION_RESULT"
const S2C_ERROR := "ERROR"
const S2C_PONG := "PONG"

const VALID_ACTION_TYPES: Array[String] = [
	"SUBMIT_DRAFT",
	"SUBMIT_DEPLOY",
	"MOVE",
	"BASIC_ATTACK",
	"USE_SKILL",
	"PLAY_CARD",
	"END_TURN"
]


static func encode(msg: Dictionary) -> String:
	return JSON.stringify(msg)


static func decode(raw: String) -> Dictionary:
	if raw.is_empty() or raw.length() > MAX_PACKET_BYTES:
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed
	return {}


static func normalize_ws_url(address: String, default_port: int = DEFAULT_PORT) -> String:
	var trimmed := address.strip_edges()
	if trimmed.is_empty():
		return "ws://127.0.0.1:%d" % default_port
	if trimmed.begins_with("ws://") or trimmed.begins_with("wss://"):
		return trimmed
	if trimmed.begins_with("http://"):
		return "ws://" + trimmed.substr(7)
	if trimmed.begins_with("https://"):
		return "wss://" + trimmed.substr(8)
	if trimmed.find(":") == -1:
		return "ws://%s:%d" % [trimmed, default_port]
	return "ws://%s" % trimmed


static func generate_room_code(length: int = 6) -> String:
	const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var code := ""
	for i in range(length):
		code += ALPHABET[rng.randi_range(0, ALPHABET.length() - 1)]
	return code


static func sanitize_room_code(code: String) -> String:
	var cleaned := code.strip_edges().to_upper()
	if cleaned.length() > MAX_ROOM_CODE_LEN:
		cleaned = cleaned.substr(0, MAX_ROOM_CODE_LEN)
	var out := ""
	for i in range(cleaned.length()):
		var ch := cleaned.unicode_at(i)
		var is_alnum := (ch >= 48 and ch <= 57) or (ch >= 65 and ch <= 90) or ch == 45 or ch == 95
		if is_alnum:
			out += cleaned[i]
	return out


static func sanitize_player_name(name_in: String) -> String:
	var cleaned := name_in.strip_edges()
	if cleaned.length() > MAX_PLAYER_NAME_LEN:
		cleaned = cleaned.substr(0, MAX_PLAYER_NAME_LEN)
	if cleaned.is_empty():
		return "OPERATOR"
	return cleaned


static func validate_c2s(msg: Dictionary) -> Dictionary:
	if msg.is_empty():
		return {"ok": false, "error": "EMPTY_MESSAGE"}
	var msg_type := str(msg.get("type", ""))
	if msg_type.is_empty():
		return {"ok": false, "error": "MISSING_TYPE"}

	match msg_type:
		C2S_HELLO:
			var room := sanitize_room_code(str(msg.get("room_code", "")))
			if room.is_empty():
				return {"ok": false, "error": "MISSING_ROOM_CODE"}
			return {"ok": true, "type": C2S_HELLO}
		C2S_ACTION:
			var cmd: Variant = msg.get("cmd", {})
			if not (cmd is Dictionary):
				return {"ok": false, "error": "INVALID_CMD_PAYLOAD"}
			var check := validate_action_cmd(cmd)
			if not check.get("ok", false):
				return check
			return {"ok": true, "type": C2S_ACTION}
		C2S_PING, C2S_REQUEST_SYNC, C2S_LEAVE:
			return {"ok": true, "type": msg_type}
		_:
			return {"ok": false, "error": "UNKNOWN_MESSAGE_TYPE"}


static func validate_action_cmd(cmd: Dictionary) -> Dictionary:
	var action_type := str(cmd.get("type", ""))
	if not (action_type in VALID_ACTION_TYPES):
		return {"ok": false, "error": "INVALID_ACTION_TYPE"}

	match action_type:
		"SUBMIT_DRAFT":
			if not (cmd.get("roster", null) is Array):
				return {"ok": false, "error": "MISSING_ROSTER"}
		"SUBMIT_DEPLOY":
			if not (cmd.get("placements", null) is Array):
				return {"ok": false, "error": "MISSING_PLACEMENTS"}
		"MOVE":
			if str(cmd.get("unit_id", "")).is_empty():
				return {"ok": false, "error": "MISSING_UNIT_ID"}
			if not _is_vec_arr(cmd.get("target", null)):
				return {"ok": false, "error": "INVALID_TARGET"}
		"BASIC_ATTACK":
			if str(cmd.get("unit_id", "")).is_empty():
				return {"ok": false, "error": "MISSING_UNIT_ID"}
			if not _is_vec_arr(cmd.get("target", null)):
				return {"ok": false, "error": "INVALID_TARGET"}
		"USE_SKILL":
			if str(cmd.get("unit_id", "")).is_empty():
				return {"ok": false, "error": "MISSING_UNIT_ID"}
		"PLAY_CARD":
			if str(cmd.get("card_id", "")).is_empty():
				return {"ok": false, "error": "MISSING_CARD_ID"}
		"END_TURN":
			pass
	return {"ok": true}


static func _is_vec_arr(v: Variant) -> bool:
	return v is Array and v.size() >= 2


static func make_hello(room_code: String, player_name: String, resume_token: String = "") -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": C2S_HELLO,
		"room_code": sanitize_room_code(room_code),
		"player_name": sanitize_player_name(player_name),
		"resume_token": resume_token
	}


static func make_action(cmd: Dictionary, seq: int = 0) -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": C2S_ACTION,
		"seq": seq,
		"cmd": cmd
	}


static func make_ping(client_ms: int = 0) -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": C2S_PING,
		"t": client_ms
	}


static func make_request_sync() -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": C2S_REQUEST_SYNC
	}


static func make_leave() -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": C2S_LEAVE
	}


static func make_welcome(player_id: int, room_code: String, resume_token: String, timer_enabled: bool, match_id: String = "") -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_WELCOME,
		"player_id": player_id,
		"room_code": room_code,
		"resume_token": resume_token,
		"timer_enabled": timer_enabled,
		"match_id": match_id
	}


static func make_room_status(room_code: String, connected_players: Array, phase: int, match_started: bool, message: String = "") -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_ROOM_STATUS,
		"room_code": room_code,
		"connected_players": connected_players,
		"phase": phase,
		"match_started": match_started,
		"message": message
	}


static func make_state_sync(snapshot: Dictionary) -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_STATE_SYNC,
		"snapshot": snapshot
	}


static func make_event_batch(events: Array, audio_cues: Array = []) -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_EVENT_BATCH,
		"events": events,
		"audio_cues": audio_cues
	}


static func make_timer_sync(phase: int, active_player: int, time_left: float, timer_enabled: bool) -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_TIMER_SYNC,
		"phase": phase,
		"active_player": active_player,
		"time_left": time_left,
		"timer_enabled": timer_enabled
	}


static func make_action_result(ok: bool, seq: int, error_code: String = "", detail: String = "") -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_ACTION_RESULT,
		"ok": ok,
		"seq": seq,
		"error": error_code,
		"detail": detail
	}


static func make_error(code: String, message: String = "") -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_ERROR,
		"code": code,
		"message": message
	}


static func make_pong(client_ms: int, server_ms: int) -> Dictionary:
	return {
		"v": PROTOCOL_VERSION,
		"type": S2C_PONG,
		"t": client_ms,
		"st": server_ms
	}
