class_name AudioController2D
extends Node

# 2D tactical audio controller with strict Q6 blind-fire cue precedence:
# KILL_STATIC > SHIELD_SHATTER > ENEMY_THUD > WALL_RICOCHET > EMPTY_WHIFF

const Contracts = preload("res://scripts/core/contracts.gd")

const CUE_FILES := {
	Contracts.AudioCue.EMPTY_WHIFF: "res://assets/audio/sfx_empty_whiff.wav",
	Contracts.AudioCue.WALL_RICOCHET: "res://assets/audio/sfx_wall_ricochet.wav",
	Contracts.AudioCue.ENEMY_THUD: "res://assets/audio/sfx_enemy_thud.wav",
	Contracts.AudioCue.SHIELD_SHATTER: "res://assets/audio/sfx_shield_shatter.wav",
	Contracts.AudioCue.KILL_STATIC: "res://assets/audio/sfx_kill_static.wav",
	Contracts.AudioCue.APS_INTERCEPT: "res://assets/audio/sfx_aps_intercept.wav",
	Contracts.AudioCue.MINE_DETONATE: "res://assets/audio/sfx_mine_detonate.wav",
	Contracts.AudioCue.AIRSTRIKE_ALERT: "res://assets/audio/sfx_airstrike_alert.wav",
	Contracts.AudioCue.GRAZE_HEARTBEAT: "res://assets/audio/sfx_graze_heartbeat.wav",
	Contracts.AudioCue.RELAY_PULSE: "res://assets/audio/sfx_relay_capture.wav",
	Contracts.AudioCue.RADIO_CLICK: "res://assets/audio/sfx_ui_click.wav"
}

var _players: Array[AudioStreamPlayer] = []
var _amb_player: AudioStreamPlayer
var _next_idx: int = 0
var _muted: bool = false


func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(p)
		_players.append(p)

	_amb_player = AudioStreamPlayer.new()
	_amb_player.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	_amb_player.volume_db = -12.0
	_amb_player.finished.connect(func() -> void:
		if not _muted and DisplayServer.get_name() != "headless":
			_amb_player.play()
	)
	add_child(_amb_player)
	_start_ambience()


func _start_ambience() -> void:
	const AMB_PATH := "res://assets/audio/amb_war_room.wav"
	if not ResourceLoader.exists(AMB_PATH):
		return
	var stream := load(AMB_PATH) as AudioStream
	if stream != null:
		_amb_player.stream = stream
		if DisplayServer.get_name() != "headless":
			_amb_player.play()


func set_muted(muted: bool) -> void:
	_muted = muted
	if _amb_player != null:
		_amb_player.stream_paused = muted


func play_cue_batch(audio_cues: Array) -> void:
	if _muted or audio_cues.is_empty():
		return

	var best_blind_cue: int = -1
	var best_blind_prio: int = -1
	var layered_shield_tail: bool = false
	var others: Array[int] = []

	for item in audio_cues:
		var cue_id: int = -1
		if item is Dictionary:
			cue_id = int(item.get("cue", item.get("audio_cue", -1)))
			if bool(item.get("layered_shield_tail", false)):
				layered_shield_tail = true
		elif item is int:
			cue_id = item
		else:
			continue

		if Contracts.AUDIO_PRIORITY.has(cue_id):
			var pr: int = int(Contracts.AUDIO_PRIORITY[cue_id])
			if pr > best_blind_prio:
				best_blind_prio = pr
				best_blind_cue = cue_id
		elif cue_id >= 0:
			others.append(cue_id)

	if best_blind_cue >= 0:
		play_cue(best_blind_cue)
		if layered_shield_tail and best_blind_cue == Contracts.AudioCue.KILL_STATIC:
			play_cue(Contracts.AudioCue.SHIELD_SHATTER, -6.0)

	for c in others:
		play_cue(c)


func play_cue(cue_id: int, volume_db: float = 0.0) -> void:
	if _muted:
		return
	var path: String = str(CUE_FILES.get(cue_id, ""))
	if not path.is_empty():
		_play_path(path, volume_db)


func play_named(filename: String, volume_db: float = 0.0) -> void:
	if _muted:
		return
	var path := filename if filename.begins_with("res://") else ("res://assets/audio/" + filename)
	_play_path(path, volume_db)


func play_named_delayed(filename: String, delay_sec: float, volume_db: float = 0.0) -> void:
	if _muted or DisplayServer.get_name() == "headless":
		return
	if delay_sec <= 0.001:
		play_named(filename, volume_db)
		return
	get_tree().create_timer(delay_sec).timeout.connect(func() -> void: play_named(filename, volume_db))


func play_cue_delayed(cue_id: int, delay_sec: float, volume_db: float = 0.0) -> void:
	if _muted or DisplayServer.get_name() == "headless":
		return
	if delay_sec <= 0.001:
		play_cue(cue_id, volume_db)
		return
	get_tree().create_timer(delay_sec).timeout.connect(func() -> void: play_cue(cue_id, volume_db))


func play_cue_batch_delayed(audio_cues: Array, delay_sec: float) -> void:
	if _muted or audio_cues.is_empty():
		return
	if DisplayServer.get_name() == "headless" or delay_sec <= 0.001:
		play_cue_batch(audio_cues)
		return
	var copy_cues: Array = audio_cues.duplicate(true)
	get_tree().create_timer(delay_sec).timeout.connect(func() -> void: play_cue_batch(copy_cues))


func _play_path(path: String, volume_db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _players.is_empty() or not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.play()
