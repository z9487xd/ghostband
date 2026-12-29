class_name Contracts
extends RefCounted

enum PlayerId { P1 = 0, P2 = 1 }
enum Phase { DRAFT, DEPLOY, SUPPLY, ACTION, RESOLUTION, GAME_OVER }
enum Division { NONE, COMMANDER, REGULAR, ASSAULT, DEFENSE, SUPPORT, RECON }
enum MovePattern { CROSS_4, DIAG_1, AROUND_8, ORTH_1, ORTH_1_2, ORTH_DIAG_1_2, KNIGHT_L }
enum TargetMode { NONE, SELF, CELL, UNIT_ALLY, AREA_3X3, AREA_2X2, AREA_4X4, LINE_DIR, ROW_OR_COL, MULTI_ALLY_2, MULTI_CELL_2, QUADRANT_SWAP, GLOBAL }
enum AudioCue {
	EMPTY_WHIFF,
	WALL_RICOCHET,
	ENEMY_THUD,
	SHIELD_SHATTER,
	KILL_STATIC,
	APS_INTERCEPT,
	MINE_DETONATE,
	AIRSTRIKE_ALERT,
	GRAZE_HEARTBEAT,
	RELAY_PULSE,
	RADIO_CLICK
}
enum IntelType { NOISE, PINGED, IDENTIFIED, TRACKED, WRECKAGE, DF_SECTOR }
enum ViewMode { P1_FOG, P2_FOG, GOD_VIEW }
enum SessionMode { LOCAL_AI, ONLINE_HOST, ONLINE_JOIN, PUZZLE, REPLAY }
enum AIDifficulty { STANDARD, HARD }

const BOARD_SIZE := 8
const MAX_BW := 20
const MAX_HAND := 4
const MAX_ROUNDS := 18
const TURN_TIME_LIMIT_SEC := 45.0
const DEPLOY_TIME_LIMIT_SEC := 45.0

const RELAY_CELLS: Array[Vector2i] = [Vector2i(3, 1), Vector2i(4, 6)]
const WALL_CELLS: Array[Vector2i] = [Vector2i(3, 4), Vector2i(4, 3), Vector2i(4, 1), Vector2i(3, 6)]

const AUDIO_PRIORITY: Dictionary = {
	AudioCue.EMPTY_WHIFF: 0,
	AudioCue.WALL_RICOCHET: 1,
	AudioCue.ENEMY_THUD: 2,
	AudioCue.SHIELD_SHATTER: 3,
	AudioCue.KILL_STATIC: 4
}

# ActionCommand dictionary schema (Client -> Server / MatchSession):
# { "type": "SUBMIT_DRAFT" | "SUBMIT_DEPLOY" | "MOVE" | "BASIC_ATTACK" | "USE_SKILL" | "PLAY_CARD" | "END_TURN",
#   "player": 0|1, "unit_id": String, "card_id": String, "target": [r, c],
#   "target2": [r, c], "dir": [dr, dc], "axis": "row"|"col", "roster": Array, "placements": Array }

# ClientViewSnapshot dictionary schema (FogFilter -> UI / 3D View / Network Wire):
# { "match_id": String, "observer": 0|1|2, "phase": int, "round": int, "active_player": 0|1,
#   "shrink_phase": 0|1|2, "bw": int, "enemy_bw_known": false, "hand": Array[String],
#   "deck_count": int, "discard_count": int, "card_played_this_turn": bool,
#   "timer_enabled": bool, "turn_time_left": float, "global_silence_active": bool,
#   "relays": [{ "pos": [r,c], "my_streak": int, "enemy_streak_hidden": true }],
#   "own_units": [{ "id", "def_id", "pos": [r,c], "hp", "max_hp", "shield", "cd",
#     "moved", "acted", "extra_moves", "attached_to", "attached_unit", "statuses": {},
#     "cmd_scan_used", "cmd_cloak_used", "aps_vigilant", "reflect_charges" }],
#   "own_mines": [[r,c]], "zones": [{ "type": "smoke"|"jammer", "center": [r,c], "owner": 0|1, "turns_left": int }],
#   "intel": { "noise_boxes": [{ "center": [r,c], "radius": int, "turns_left": int }],
#     "pings": [{ "pos": [r,c], "count": int, "turns_left": int }],
#     "identified": [{ "pos": [r,c], "units": [{ "def_id", "hp", "max_hp", "shield", "statuses" }], "turns_left": int }],
#     "tracked": [{ "target_token": String, "pos": [r,c], "turns_left": int }],
#     "ghosts": [{ "pos": [r,c] }],
#     "wreckages": [{ "pos": [r,c], "turns_left": int }],
#     "df_sectors": [{ "origin": [r,c], "sector_idx": int, "count": int, "turns_left": int }] },
#   "enemy_alive_count": int, "pending_airstrike_alert": bool,
#   "winner": -1|0|1|2, "win_reason": String }

static func vec_to_arr(v: Vector2i) -> Array:
	return [v.x, v.y]

static func arr_to_vec(a: Variant) -> Vector2i:
	if a is Vector2i:
		return a
	if a is Array and a.size() >= 2:
		return Vector2i(int(a[0]), int(a[1]))
	if a is String:
		var cleaned := (a as String).strip_edges().trim_prefix("(").trim_suffix(")")
		var parts := cleaned.split(",")
		if parts.size() >= 2:
			return Vector2i(int(parts[0].strip_edges()), int(parts[1].strip_edges()))
	return Vector2i(-1, -1)
