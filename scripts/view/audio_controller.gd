class_name AudioController
extends Node

const AUDIO_DIR := "res://assets/audio/"

const CUE_FILES: Dictionary = {
	Contracts.AudioCue.EMPTY_WHIFF: "sfx_empty_whiff.wav",
	Contracts.AudioCue.WALL_RICOCHET: "sfx_wall_ricochet.wav",
	Contracts.AudioCue.ENEMY_THUD: "sfx_enemy_thud.wav",
	Contracts.AudioCue.SHIELD_SHATTER: "sfx_shield_shatter.wav",
	Contracts.AudioCue.KILL_STATIC: "sfx_kill_static.wav",
	Contracts.AudioCue.APS_INTERCEPT: "sfx_aps_intercept.wav",
	Contracts.AudioCue.MINE_DETONATE: "sfx_mine_detonate.wav",
	Contracts.AudioCue.AIRSTRIKE_ALERT: "sfx_airstrike_alert.wav",
	Contracts.AudioCue.GRAZE_HEARTBEAT: "sfx_graze_heartbeat.wav",
	Contracts.AudioCue.RELAY_PULSE: "sfx_relay_capture.wav",
	Contracts.AudioCue.RADIO_CLICK: "sfx_ui_click.wav"
}

var _ambience_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}

func _ready() -> void:
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	_ambience_player.volume_db = -10.0
	add_child(_ambience_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(p)
		_sfx_players.append(p)

	_preload_streams()
	_start_ambience()

func _preload_streams() -> void:
	for cue in CUE_FILES.keys():
		var path: String = AUDIO_DIR + String(CUE_FILES[cue])
		if ResourceLoader.exists(path):
			_streams[cue] = load(path)
	var extra_files: Array[String] = ["sfx_mortar_fire.wav", "sfx_sniper_shot.wav", "sfx_flashbang.wav", "sfx_df_ping.wav"]
	for fname in extra_files:
		var path: String = AUDIO_DIR + fname
		if ResourceLoader.exists(path):
			_streams[fname] = load(path)

func _start_ambience() -> void:
	var amb_path: String = AUDIO_DIR + "amb_war_room.wav"
	if ResourceLoader.exists(amb_path):
		var stream := load(amb_path) as AudioStream
		if stream != null:
			if stream is AudioStreamWAV:
				(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			_ambience_player.stream = stream
			_ambience_player.play()

func play_cue(cue: int, layered_shield_tail: bool = false) -> void:
	if not _streams.has(cue):
		return
	_play_stream(_streams[cue] as AudioStream, 0.0)
	# Q6 rule: KILL_STATIC with layered_shield_tail plays shield shatter tail briefly after
	if cue == Contracts.AudioCue.KILL_STATIC and layered_shield_tail:
		if _streams.has(Contracts.AudioCue.SHIELD_SHATTER):
			get_tree().create_timer(0.14).timeout.connect(func() -> void:
				_play_stream(_streams[Contracts.AudioCue.SHIELD_SHATTER] as AudioStream, -4.5)
			)

func play_cue_batch(cues: Array) -> void:
	if cues.is_empty():
		return
	var best_blind_cue: int = -1
	var best_prio: int = -1
	var layered_tail: bool = false
	var non_blind: Array = []

	for item in cues:
		var cue_id: int = -1
		var tail_flag: bool = false
		if item is Dictionary:
			cue_id = int(item.get("cue", -1))
			tail_flag = bool(item.get("layered_shield_tail", false))
		elif item is int:
			cue_id = item
		if cue_id < 0:
			continue
		if Contracts.AUDIO_PRIORITY.has(cue_id):
			var prio: int = int(Contracts.AUDIO_PRIORITY[cue_id])
			if prio > best_prio:
				best_prio = prio
				best_blind_cue = cue_id
				layered_tail = tail_flag
		else:
			non_blind.append(cue_id)

	if best_blind_cue >= 0:
		play_cue(best_blind_cue, layered_tail)
	for other_cue in non_blind:
		play_cue(int(other_cue), false)

func play_named(file_name: String, volume_db: float = 0.0) -> void:
	if _streams.has(file_name):
		_play_stream(_streams[file_name] as AudioStream, volume_db)

func _play_stream(stream: AudioStream, volume_db: float) -> void:
	if stream == null:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.play()
			return
	_sfx_players[0].stream = stream
	_sfx_players[0].volume_db = volume_db
	_sfx_players[0].play()
