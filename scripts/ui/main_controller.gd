class_name MainController
extends Node

@onready var _ui_layer: CanvasLayer = $UILayer
@onready var _modal_layer: CanvasLayer = $ModalLayer

var _main_menu: MainMenuUI
var _lobby: LobbyUI
var _draft: DraftUI
var _hud: HudUI
var _replay: ReplayUI
var _puzzle: PuzzleUI
var _settings: SettingsUI
var _hover_card: UnitHoverCard
var _help_drawer: HelpDrawerUI
var _cutin_overlay: Node
var _transition: ScreenTransition2D
var _session: Node
var _battle_2d: Node
var _last_snapshot: Dictionary = {}
var _units_db: Dictionary = {}
var _cards_db: Dictionary = {}

# Combat targeting state machine
var _target_mode: String = "IDLE" # IDLE, MOVE, ATTACK, SKILL, SKILL_STEP2, CARD
var _selected_unit: Dictionary = {}
var _active_skill_id: String = ""
var _skill_first_target: Vector2i = Vector2i(-1, -1)
var _active_card_id: String = ""
var _valid_target_cells: Array = []
var _multi_targets: Array = []
var _return_screen_from_settings: Control = null
var _user_cutin_enabled: bool = true
var _replay_cutin_enabled: bool = false

func _tr(key: String, fallback: String = "") -> String:
	if is_inside_tree() and get_tree().root.has_node("LocaleDB"):
		return str(get_tree().root.get_node("LocaleDB").call("t", key, fallback))
	return fallback if fallback != "" else key

func _ready() -> void:
	_load_databases()
	_build_screens()
	_init_session()
	_init_battle_2d()
	_init_cutin_overlay()
	_transition = ScreenTransition2D.new()
	add_child(_transition)
	if _battle_2d != null and _cutin_overlay != null and _battle_2d.has_method("set_cutin_overlay"):
		_battle_2d.call("set_cutin_overlay", _cutin_overlay)
	_show_only_immediate(_main_menu)

func _load_databases() -> void:
	if FileAccess.file_exists("res://data/units.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
		if parsed is Dictionary:
			_units_db = parsed
	if FileAccess.file_exists("res://data/cards.json"):
		var parsed_c: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards.json"))
		if parsed_c is Dictionary:
			_cards_db = parsed_c

func _build_screens() -> void:
	_main_menu = _instantiate_ui("res://scenes/ui/main_menu_ui.tscn", "res://scenes/ui/main_menu.tscn", MainMenuUI) as MainMenuUI
	_main_menu.start_ai_requested.connect(_on_start_ai)
	_main_menu.open_lobby_requested.connect(_on_open_lobby)
	_main_menu.open_puzzles_requested.connect(func() -> void: _show_only(_puzzle))
	_main_menu.open_replay_requested.connect(_on_open_replay)
	_main_menu.open_settings_requested.connect(func() -> void: _open_settings(_main_menu))
	_main_menu.settings_changed.connect(_on_settings_changed)
	_ui_layer.add_child(_main_menu)

	_lobby = _instantiate_ui("res://scenes/ui/lobby_ui.tscn", "res://scenes/ui/lobby.tscn", LobbyUI) as LobbyUI
	_lobby.back_requested.connect(func() -> void: _show_only(_main_menu))
	_lobby.host_requested.connect(_on_host_requested)
	_lobby.join_requested.connect(_on_join_requested)
	_lobby.start_match_requested.connect(_on_start_network_match)
	_ui_layer.add_child(_lobby)

	_draft = _instantiate_ui("res://scenes/ui/draft_ui.tscn", "res://scenes/ui/draft.tscn", DraftUI) as DraftUI
	_draft.cancel_requested.connect(_on_return_menu)
	_draft.draft_submitted.connect(_on_draft_submitted)
	_draft.deploy_submitted.connect(_on_deploy_submitted)
	_draft.deploy_preview_changed.connect(_on_deploy_preview_changed)
	_ui_layer.add_child(_draft)

	_hud = _instantiate_ui("res://scenes/ui/hud_ui.tscn", "res://scenes/ui/hud.tscn", HudUI) as HudUI
	_hud.end_turn_requested.connect(_on_end_turn)
	_hud.camera_toggle_requested.connect(_on_camera_reset)
	_hud.hover_toggle_requested.connect(_on_hover_toggle)
	_hud.help_toggle_requested.connect(_on_help_toggle)
	_hud.settings_requested.connect(func() -> void: _open_settings(_hud))
	_hud.surrender_requested.connect(_on_return_menu)
	_hud.open_replay_requested.connect(_on_open_replay)
	_hud.return_menu_requested.connect(_on_return_menu)
	_hud.restart_puzzle_requested.connect(_on_restart_puzzle)
	_hud.move_mode_requested.connect(_on_move_mode_requested)
	_hud.attack_mode_requested.connect(_on_attack_mode_requested)
	_hud.skill_requested.connect(_on_skill_requested)
	_hud.card_selected.connect(_on_card_selected)
	_hud.switch_stacked_unit_requested.connect(_on_switch_stacked_unit)
	_hud.cutin_toggle_requested.connect(_on_hud_cutin_toggle)
	_ui_layer.add_child(_hud)

	_replay = _instantiate_ui("res://scenes/ui/replay_ui.tscn", "res://scenes/ui/replay.tscn", ReplayUI) as ReplayUI
	_replay.back_requested.connect(_on_return_menu)
	_replay.frame_requested.connect(_on_replay_frame)
	_replay.view_mode_changed.connect(_on_replay_view_mode)
	_replay.cutin_toggle_requested.connect(_on_replay_cutin_toggle)
	_ui_layer.add_child(_replay)

	_puzzle = _instantiate_ui("res://scenes/ui/puzzle_ui.tscn", "res://scenes/ui/puzzle.tscn", PuzzleUI) as PuzzleUI
	_puzzle.back_requested.connect(func() -> void: _show_only(_main_menu))
	_puzzle.start_puzzle_requested.connect(_on_start_puzzle)
	_puzzle.restart_puzzle_requested.connect(_on_restart_puzzle)
	_ui_layer.add_child(_puzzle)

	_settings = _instantiate_ui("res://scenes/ui/settings_ui.tscn", "", SettingsUI) as SettingsUI
	_settings.back_requested.connect(_close_settings)
	_settings.settings_changed.connect(_on_settings_changed)
	_modal_layer.add_child(_settings)

	if ResourceLoader.exists("res://scripts/ui/unit_hover_card.gd"):
		var hscript := load("res://scripts/ui/unit_hover_card.gd")
		if hscript != null:
			_hover_card = hscript.new()
			_ui_layer.add_child(_hover_card)

	if ResourceLoader.exists("res://scripts/ui/help_drawer_ui.gd"):
		var dscript := load("res://scripts/ui/help_drawer_ui.gd")
		if dscript != null:
			_help_drawer = dscript.new()
			_help_drawer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			_help_drawer.offset_left = -380
			_help_drawer.offset_right = -16
			_help_drawer.offset_top = -210
			_help_drawer.offset_bottom = 210
			_modal_layer.add_child(_help_drawer)

func _instantiate_ui(primary_path: String, fallback_path: String, script_class: Variant) -> Control:
	if primary_path != "" and ResourceLoader.exists(primary_path):
		var s := load(primary_path) as PackedScene
		if s != null:
			return s.instantiate() as Control
	if fallback_path != "" and ResourceLoader.exists(fallback_path):
		var s2 := load(fallback_path) as PackedScene
		if s2 != null:
			return s2.instantiate() as Control
	return script_class.new() as Control

func _init_session() -> void:
	if ResourceLoader.exists("res://scripts/net/match_session.gd"):
		var script := load("res://scripts/net/match_session.gd")
		if script != null:
			_session = script.new()
			if _session is Node:
				add_child(_session)
				if _session.has_signal("snapshot_updated"):
					_session.connect("snapshot_updated", Callable(self, "_on_snapshot_updated"))
				if _session.has_signal("events_dispatched"):
					_session.connect("events_dispatched", Callable(self, "_on_events_dispatched"))
				if _session.has_signal("network_status"):
					_session.connect("network_status", Callable(self, "_on_network_status"))
				if _session.has_signal("action_rejected"):
					_session.connect("action_rejected", Callable(self, "_on_action_rejected"))

func _init_battle_2d() -> void:
	if ResourceLoader.exists("res://scenes/battle_2d.tscn"):
		var scn := load("res://scenes/battle_2d.tscn") as PackedScene
		if scn != null:
			_battle_2d = scn.instantiate()
			add_child(_battle_2d)
			move_child(_battle_2d, 0)
			if _battle_2d.has_signal("cell_hovered"):
				_battle_2d.connect("cell_hovered", Callable(self, "_on_cell_hovered"))
			if _battle_2d.has_signal("cell_clicked"):
				_battle_2d.connect("cell_clicked", Callable(self, "_on_cell_clicked"))
			if _battle_2d.has_signal("unit_selected"):
				_battle_2d.connect("unit_selected", Callable(self, "_on_unit_selected"))

func _init_cutin_overlay() -> void:
	if ResourceLoader.exists("res://scenes/ui/cutin_overlay_2d.tscn"):
		var cscn := load("res://scenes/ui/cutin_overlay_2d.tscn") as PackedScene
		if cscn != null:
			_cutin_overlay = cscn.instantiate()
			add_child(_cutin_overlay)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			_on_hover_toggle()
		elif event.keycode == KEY_SLASH or event.keycode == KEY_QUESTION:
			_on_help_toggle()
		elif event.keycode == KEY_ESCAPE:
			if _settings != null and _settings.visible:
				_close_settings()
			else:
				_cancel_targeting()

func _show_only_immediate(target: Control) -> void:
	for c in [_main_menu, _lobby, _draft, _hud, _replay, _puzzle, _settings]:
		if c != null:
			c.visible = (c == target)

func _show_only(target: Control) -> void:
	if _transition != null and target != null and not target.visible:
		_transition.play_transition(func() -> void: _show_only_immediate(target))
	else:
		_show_only_immediate(target)

func _open_settings(from_screen: Control) -> void:
	_return_screen_from_settings = from_screen
	if _settings != null:
		_settings.visible = true

func _close_settings() -> void:
	if _settings != null:
		_settings.visible = false
	if _return_screen_from_settings != null and not _return_screen_from_settings.visible:
		_show_only(_return_screen_from_settings)

func _on_return_menu() -> void:
	_cancel_targeting()
	_selected_unit = {}
	if _hud != null and _hud.has_method("set_stacked_partner"):
		_hud.call("set_stacked_partner", {})
	if _battle_2d != null:
		if _battle_2d.has_method("set_replay_mode"):
			_battle_2d.call("set_replay_mode", false)
		if _battle_2d.has_method("clear_deploy_preview"):
			_battle_2d.call("clear_deploy_preview")
	if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
		_cutin_overlay.call("set_enabled", _user_cutin_enabled)
	if _session != null and _session.has_method("reset_session"):
		_session.call("reset_session")
	_show_only(_main_menu)

func _on_start_ai(difficulty: int, timer_enabled: bool) -> void:
	_cancel_targeting()
	_selected_unit = {}
	if _battle_2d != null and _battle_2d.has_method("set_replay_mode"):
		_battle_2d.call("set_replay_mode", false)
	if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
		_cutin_overlay.call("set_enabled", _user_cutin_enabled)
	if _hud != null:
		if _hud.has_method("set_puzzle_mode"):
			_hud.call("set_puzzle_mode", false)
		if _hud.has_method("clear_combat_log"):
			_hud.call("clear_combat_log")
		if _hud.has_method("set_stacked_partner"):
			_hud.call("set_stacked_partner", {})
	if _session != null and _session.has_method("start_local_ai"):
		_session.call("start_local_ai", difficulty, timer_enabled)
	_show_only(_draft)
	_draft.show_draft(0)

func _on_open_lobby(initial_tab: int) -> void:
	_lobby.set_initial_tab(initial_tab)
	_show_only(_lobby)

func _on_host_requested(port: int, room_code: String, timer_enabled: bool, use_upnp: bool) -> void:
	if _session != null and _session.has_method("start_online_host"):
		_session.call("start_online_host", port, room_code, timer_enabled, use_upnp)
	_lobby.set_status("%s %d (%s)" % [_tr("lobby.host_start"), port, room_code], false, true)

func _on_join_requested(address: String, room_code: String, callsign: String) -> void:
	if _session != null and _session.has_method("start_online_join"):
		_session.call("start_online_join", address, room_code, callsign)
	_lobby.set_status("%s %s..." % [_tr("lobby.connect"), address], false, false)

func _on_start_network_match() -> void:
	_show_only(_draft)
	_draft.show_draft(0)

func _on_draft_submitted(roster: Array) -> void:
	if _session != null and _session.has_method("submit_action"):
		_session.call("submit_action", {"type": "SUBMIT_DRAFT", "player": 0, "roster": roster})
	if _battle_2d != null:
		_battle_2d.visible = true
		if _battle_2d.has_method("reset_camera"):
			_battle_2d.call("reset_camera")
	_draft.show_deploy(0, roster)

func _on_deploy_submitted(placements: Array) -> void:
	if _session != null and _session.has_method("submit_action"):
		_session.call("submit_action", {"type": "SUBMIT_DEPLOY", "player": 0, "placements": placements})
	if _draft != null:
		_draft.visible = false
		_draft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_show_only(_hud)
	if _battle_2d != null:
		_battle_2d.visible = true
		if _battle_2d.has_method("clear_deploy_preview"):
			_battle_2d.call("clear_deploy_preview")
		if _battle_2d.has_method("reset_camera"):
			_battle_2d.call("reset_camera")
	if _session != null and _session.has_method("get_latest_snapshot"):
		var snap: Dictionary = _session.call("get_latest_snapshot")
		if not snap.is_empty():
			_on_snapshot_updated(snap)

func _on_deploy_preview_changed(placements: Array, valid_rows: Array) -> void:
	if _battle_2d != null and _battle_2d.has_method("set_deploy_preview"):
		_battle_2d.call("set_deploy_preview", placements, valid_rows)

func _on_end_turn() -> void:
	_cancel_targeting()
	_selected_unit = {}
	if _hud != null and _hud.has_method("set_selected_unit"):
		_hud.call("set_selected_unit", {})
	if _battle_2d != null and _battle_2d.has_method("set_selected_unit"):
		_battle_2d.call("set_selected_unit", "")
	if _session != null and _session.has_method("submit_action"):
		_session.call("submit_action", {"type": "END_TURN", "player": 0})

func _on_camera_reset() -> void:
	if _battle_2d != null and _battle_2d.has_method("reset_camera"):
		_battle_2d.call("reset_camera")

func _on_hover_toggle() -> void:
	if _hover_card != null and _hover_card.has_method("set_enabled"):
		var next_val := not bool(_hover_card.call("is_enabled"))
		_hover_card.call("set_enabled", next_val)
		if _hud != null and _hud.has_method("set_hover_button_state"):
			_hud.call("set_hover_button_state", next_val)

func _on_help_toggle() -> void:
	if _help_drawer != null and _help_drawer.has_method("toggle"):
		_help_drawer.call("toggle")

func _on_open_replay() -> void:
	_cancel_targeting()
	_selected_unit = {}
	if _battle_2d != null:
		if _battle_2d.has_method("set_replay_mode"):
			_battle_2d.call("set_replay_mode", true)
		if _battle_2d.has_method("clear_transient_vfx"):
			_battle_2d.call("clear_transient_vfx")
	if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
		_cutin_overlay.call("set_enabled", _replay_cutin_enabled)
	if _replay != null and _replay.has_method("set_cutin_enabled_visual"):
		_replay.call("set_cutin_enabled_visual", _replay_cutin_enabled)
	_show_only(_replay)
	var rdata: Dictionary = {}
	if _session != null:
		if _session.has_method("get_replay_data"):
			rdata = _session.call("get_replay_data")
		if rdata.is_empty() or (rdata.get("frames", []) as Array).is_empty():
			if _session.has_method("ensure_sample_replay"):
				rdata = _session.call("ensure_sample_replay")
		if not rdata.is_empty() and _session.has_method("start_replay"):
			_session.call("start_replay", rdata, Contracts.ViewMode.GOD_VIEW)
	if _battle_2d != null:
		_battle_2d.visible = true
		if _battle_2d.has_method("reset_camera"):
			_battle_2d.call("reset_camera")
	if _session != null and _session.has_method("get_replay_meta"):
		var meta: Dictionary = _session.call("get_replay_meta")
		_replay.load_replay_meta(
			int(meta.get("total_frames", 0)),
			meta.get("graze_indices", []),
			int(meta.get("start_index", 0)),
			meta.get("frames", []),
			int(meta.get("winner", -1)),
			str(meta.get("win_reason", ""))
		)

func _on_replay_frame(idx: int) -> void:
	if _battle_2d != null and _battle_2d.has_method("clear_transient_vfx"):
		_battle_2d.call("clear_transient_vfx")
	if _session != null and _session.has_method("seek_replay"):
		_session.call("seek_replay", idx)

func _on_replay_view_mode(view_mode: int) -> void:
	if _battle_2d != null and _battle_2d.has_method("clear_transient_vfx"):
		_battle_2d.call("clear_transient_vfx")
	if _session != null and _session.has_method("set_replay_view_mode"):
		_session.call("set_replay_view_mode", view_mode)

func _on_replay_cutin_toggle(enabled: bool) -> void:
	_replay_cutin_enabled = enabled
	if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
		_cutin_overlay.call("set_enabled", _replay_cutin_enabled)

func _on_hud_cutin_toggle() -> void:
	_user_cutin_enabled = not _user_cutin_enabled
	if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
		_cutin_overlay.call("set_enabled", _user_cutin_enabled)
	if _hud != null and _hud.has_method("set_cutin_button_state"):
		_hud.call("set_cutin_button_state", _user_cutin_enabled)
	if _settings != null and _settings.has_method("sync_cutin_enabled"):
		_settings.call("sync_cutin_enabled", _user_cutin_enabled)

func _on_start_puzzle(puzzle_id: String) -> void:
	_cancel_targeting()
	_selected_unit = {}
	if _battle_2d != null and _battle_2d.has_method("set_replay_mode"):
		_battle_2d.call("set_replay_mode", false)
	if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
		_cutin_overlay.call("set_enabled", _user_cutin_enabled)
	if _hud != null:
		if _hud.has_method("set_puzzle_mode"):
			_hud.call("set_puzzle_mode", true)
		if _hud.has_method("clear_combat_log"):
			_hud.call("clear_combat_log")
		if _hud.has_method("set_stacked_partner"):
			_hud.call("set_stacked_partner", {})
	if _session != null and _session.has_method("start_puzzle"):
		var ok := bool(_session.call("start_puzzle", puzzle_id))
		if not ok:
			return
	_show_only(_hud)
	if _battle_2d != null:
		_battle_2d.visible = true
		if _battle_2d.has_method("clear_deploy_preview"):
			_battle_2d.call("clear_deploy_preview")
		if _battle_2d.has_method("reset_camera"):
			_battle_2d.call("reset_camera")
	if _session != null and _session.has_method("get_latest_snapshot"):
		var snap: Dictionary = _session.call("get_latest_snapshot")
		if not snap.is_empty():
			_on_snapshot_updated(snap)

func _on_restart_puzzle() -> void:
	_cancel_targeting()
	_selected_unit = {}
	if _session != null and _session.has_method("restart_puzzle"):
		_session.call("restart_puzzle")
	if _session != null and _session.has_method("get_latest_snapshot"):
		var snap: Dictionary = _session.call("get_latest_snapshot")
		if not snap.is_empty():
			_on_snapshot_updated(snap)

func _on_settings_changed(settings: Dictionary) -> void:
	if settings.has("cutin_enabled"):
		_user_cutin_enabled = bool(settings["cutin_enabled"])
		if _replay == null or not _replay.visible:
			if _cutin_overlay != null and _cutin_overlay.has_method("set_enabled"):
				_cutin_overlay.call("set_enabled", _user_cutin_enabled)
		if _hud != null and _hud.has_method("set_cutin_button_state"):
			_hud.call("set_cutin_button_state", _user_cutin_enabled)
	if settings.has("fast_cutin") and _cutin_overlay != null and _cutin_overlay.has_method("set_fast_mode"):
		_cutin_overlay.call("set_fast_mode", bool(settings["fast_cutin"]))
	if settings.has("hover_card_enabled") and _hover_card != null and _hover_card.has_method("set_enabled"):
		var en := bool(settings["hover_card_enabled"])
		_hover_card.call("set_enabled", en)
		if _hud != null and _hud.has_method("set_hover_button_state"):
			_hud.call("set_hover_button_state", en)
	if settings.has("master_volume"):
		var mv := float(settings["master_volume"])
		AudioServer.set_bus_mute(0, mv <= 0.005)
		AudioServer.set_bus_volume_db(0, linear_to_db(clampf(mv, 0.001, 1.0)))
	if settings.has("sfx_volume"):
		var sv := float(settings["sfx_volume"])
		var sfx_db := linear_to_db(clampf(sv, 0.001, 1.0))
		for bname in ["SFX", "Radio"]:
			var bidx := AudioServer.get_bus_index(bname)
			if bidx >= 0:
				AudioServer.set_bus_mute(bidx, sv <= 0.005)
				AudioServer.set_bus_volume_db(bidx, sfx_db)

func _on_action_rejected(error_code: String, detail: String) -> void:
	var msg := _tr("err.%s" % error_code, error_code)
	if detail != "":
		msg += " (%s)" % detail
	if _hud != null and _hud.has_method("show_toast"):
		_hud.call("show_toast", msg, true)

# ============================================================================
# INTERACTIVE TARGETING & HIGHLIGHTING
# ============================================================================

func _cancel_targeting() -> void:
	_target_mode = "IDLE"
	_active_skill_id = ""
	_skill_first_target = Vector2i(-1, -1)
	_active_card_id = ""
	_valid_target_cells.clear()
	_multi_targets.clear()
	if _battle_2d != null and _battle_2d.has_method("set_highlights"):
		_battle_2d.call("set_highlights", [], [], "move")
	if _hud != null and _hud.has_method("set_targeting_hint"):
		_hud.call("set_targeting_hint", "")

func _find_own_unit(unit_id: String) -> Dictionary:
	for u_v in _last_snapshot.get("own_units", []):
		if u_v is Dictionary and str(u_v.get("id", "")) == unit_id:
			return u_v
	return {}

func _get_own_units_at(cell: Vector2i) -> Array:
	var out: Array = []
	for u_v in _last_snapshot.get("own_units", []):
		if u_v is Dictionary:
			var p := Contracts.arr_to_vec((u_v as Dictionary).get("pos", [-1, -1]))
			if p == cell:
				out.append(u_v)
	return out

func _get_stacked_partner(u: Dictionary) -> Dictionary:
	if u.is_empty():
		return {}
	var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	var uid := str(u.get("id", ""))
	for other in _get_own_units_at(pos):
		if str((other as Dictionary).get("id", "")) != uid:
			return other as Dictionary
	return {}

func _on_switch_stacked_unit() -> void:
	if _selected_unit.is_empty():
		return
	var partner := _get_stacked_partner(_selected_unit)
	if not partner.is_empty():
		_select_unit_dict(partner)

func _select_unit_dict(u: Dictionary) -> void:
	_selected_unit = u
	var uid := str(u.get("id", ""))
	if _hud != null:
		if _hud.has_method("set_selected_unit"):
			_hud.call("set_selected_unit", u)
		if _hud.has_method("set_stacked_partner"):
			_hud.call("set_stacked_partner", _get_stacked_partner(u))
	if _battle_2d != null and _battle_2d.has_method("set_selected_unit"):
		_battle_2d.call("set_selected_unit", uid)
	# Immediately show Move highlights if unit can still move!
	var can_move := (not bool(u.get("moved", false))) or int(u.get("extra_moves", 0)) > 0
	if can_move and _is_my_turn():
		_enter_move_mode(u)
	else:
		_target_mode = "IDLE"
		_valid_target_cells.clear()
		if _battle_2d != null and _battle_2d.has_method("set_highlights"):
			_battle_2d.call("set_highlights", [], [], "move")

func _is_my_turn() -> bool:
	var phase := int(_last_snapshot.get("phase", -1))
	var active := int(_last_snapshot.get("active_player", -1))
	var obs := int(_last_snapshot.get("observer", 0))
	return phase == Contracts.Phase.ACTION and active == obs

func _is_blocked_wall_snap(cell: Vector2i) -> bool:
	if BoardGeo.is_wall(cell):
		return true
	for tw in _last_snapshot.get("temp_walls", []):
		if tw is Dictionary:
			for c_arr in tw.get("cells", []):
				if Contracts.arr_to_vec(c_arr) == cell:
					return true
	return false

func _enter_move_mode(u: Dictionary) -> void:
	if u.is_empty():
		return
	var def_id := str(u.get("def_id", ""))
	var udef: Dictionary = _units_db.get(def_id, {})
	var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	var pattern_str := str(udef.get("move_pattern", "ORTH_1"))
	var pattern_enum: int = BoardGeo.parse_move_pattern(pattern_str)
	var free_move := int(u.get("free_move_turns", 0)) > 0
	var max_d := -1
	if bool(u.get("moved", false)) and int(u.get("extra_moves", 0)) > 0 and not free_move:
		max_d = 1
	var cands := BoardGeo.get_move_candidates(pos, pattern_enum, max_d)
	var has_attach := bool(udef.get("has_attach", false))
	var st: Dictionary = u.get("statuses", {})
	var jammed := bool(st.get("jammed", false))
	var crippled := bool(st.get("crippled", false))
	var move_cost := 0 if free_move else (int(udef.get("move_bw", 1)) + (1 if crippled else 0))
	if bool(st.get("stunned", false)) or int(_last_snapshot.get("bw", 0)) < move_cost:
		_target_mode = "IDLE"
		_valid_target_cells.clear()
		if _battle_2d != null and _battle_2d.has_method("set_highlights"):
			_battle_2d.call("set_highlights", [], [], "move")
		return

	# Build friendly occupancy map (never peeks at hidden enemies -> strictly anti-probe!)
	var occ_count: Dictionary = {}
	for ou_v in _last_snapshot.get("own_units", []):
		if ou_v is Dictionary:
			var op := Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))
			occ_count[op] = int(occ_count.get(op, 0)) + 1

	var valid: Array = []
	for c in cands:
		if _is_blocked_wall_snap(c):
			continue
		var ray_blocked := false
		for step_c in BoardGeo.get_ray_steps(pos, c):
			if _is_blocked_wall_snap(step_c):
				ray_blocked = true
				break
		if ray_blocked:
			continue
		var cnt := int(occ_count.get(c, 0))
		if cnt >= 2:
			continue
		if cnt == 1 and (not has_attach or jammed):
			continue
		valid.append(c)

	_target_mode = "MOVE"
	_valid_target_cells = valid
	if _battle_2d != null and _battle_2d.has_method("set_highlights"):
		_battle_2d.call("set_highlights", valid, [], "move")

func _on_move_mode_requested(unit_id: String) -> void:
	var u := _find_own_unit(unit_id)
	if not u.is_empty():
		_selected_unit = u
		_enter_move_mode(u)

func _on_attack_mode_requested(unit_id: String) -> void:
	var u := _find_own_unit(unit_id)
	if u.is_empty():
		return
	_selected_unit = u
	var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))
	var own_occ: Dictionary = {}
	for ou_v in _last_snapshot.get("own_units", []):
		if ou_v is Dictionary:
			own_occ[Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))] = true
	var valid: Array = []
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			if dr == 0 and dc == 0:
				continue
			var t := pos + Vector2i(dr, dc)
			if BoardGeo.in_bounds(t) and not BoardGeo.is_wall(t) and not own_occ.has(t):
				valid.append(t)
	_target_mode = "ATTACK"
	_valid_target_cells = valid
	if _battle_2d != null and _battle_2d.has_method("set_highlights"):
		_battle_2d.call("set_highlights", valid, [], "attack")
	if _hud != null and _hud.has_method("set_targeting_hint"):
		_hud.call("set_targeting_hint", _tr("hud.attack"))

func _on_skill_requested(unit_id: String, req_skill_id: String = "") -> void:
	var u := _find_own_unit(unit_id)
	if u.is_empty():
		return
	_selected_unit = u
	var def_id := str(u.get("def_id", ""))
	var udef: Dictionary = _units_db.get(def_id, {})
	var skill_id := req_skill_id if not req_skill_id.is_empty() else str(udef.get("skill_id", ""))
	if skill_id.is_empty():
		return

	var pos := Contracts.arr_to_vec(u.get("pos", [-1, -1]))

	# Instant self-cast skills (no target click needed!)
	if skill_id in ["reflect_shield", "wideband_jammer", "aps_vigilance", "df_dual_band", "shock_ram", "rappel_relay", "em_siphon", "med_sweep_wave"]:
		_submit_and_refresh({"type": "USE_SKILL", "player": 0, "unit_id": unit_id, "skill_id": skill_id})
		return

	var valid: Array = []
	if skill_id == "ap_sniper":
		var dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
		for d in dirs:
			var cur: Vector2i = pos + d
			while BoardGeo.in_bounds(cur) and not _is_blocked_wall_snap(cur):
				valid.append(cur)
				cur += d
	elif skill_id == "cmd_cloak":
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				valid.append(Contracts.arr_to_vec(ou_v.get("pos", [-1, -1])))
	elif skill_id == "cmd_scan":
		for r in range(8):
			for c in range(8):
				valid.append(Vector2i(r, c))
	elif skill_id == "medic_heal":
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				var op := Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))
				if BoardGeo.d1(pos, op) <= 1:
					valid.append(op)
	elif skill_id == "drone_repair":
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				var op := Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))
				if BoardGeo.d_inf(pos, op) <= 2:
					valid.append(op)
	elif skill_id == "chrono_anchor":
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				var op := Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))
				if BoardGeo.d_inf(pos, op) <= 3:
					valid.append(op)
	elif skill_id == "he_mortar":
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				var d := BoardGeo.d_inf(pos, t)
				if d >= 2 and d <= 5:
					valid.append(t)
	elif skill_id == "flashbang_breach":
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				if BoardGeo.d_inf(pos, t) <= 2:
					valid.append(t)
	elif skill_id == "claymore_mine":
		var own_occ: Dictionary = {}
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				own_occ[Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))] = true
		var own_mines: Dictionary = {}
		for m_v in _last_snapshot.get("own_mines", []):
			own_mines[Contracts.arr_to_vec(m_v)] = true
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var t: Vector2i = pos + d
			if BoardGeo.in_bounds(t) and not _is_blocked_wall_snap(t) and not own_occ.has(t) and not own_mines.has(t):
				valid.append(t)
	elif skill_id == "em_tag":
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				if not _is_blocked_wall_snap(t) and BoardGeo.d_inf(pos, t) <= 3:
					valid.append(t)
	elif skill_id == "remote_jam_lock":
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				var rd := BoardGeo.d_inf(pos, t)
				if rd >= 1 and rd <= 5 and not _is_blocked_wall_snap(t):
					valid.append(t)
	elif skill_id == "sar_strip_scan":
		for i in range(8):
			if i != pos.y:
				valid.append(Vector2i(pos.x, i))
			if i != pos.x:
				valid.append(Vector2i(i, pos.y))
	elif skill_id == "shadow_blink":
		var own_occ_sb: Dictionary = {}
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				own_occ_sb[Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))] = true
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				var bd := BoardGeo.d_inf(pos, t)
				if bd >= 1 and bd <= 3 and not _is_blocked_wall_snap(t) and not own_occ_sb.has(t):
					valid.append(t)
	elif skill_id == "tac_extraction":
		var own_occ_te: Dictionary = {}
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				own_occ_te[Contracts.arr_to_vec(ou_v.get("pos", [-1, -1]))] = true
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				if not _is_blocked_wall_snap(t) and not own_occ_te.has(t):
					valid.append(t)
	elif skill_id == "high_alt_sweep":
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				if BoardGeo.d_inf(pos, t) <= 4:
					valid.append(t)

	_target_mode = "SKILL"
	_active_skill_id = skill_id
	_skill_first_target = Vector2i(-1, -1)
	_valid_target_cells = valid
	if _battle_2d != null and _battle_2d.has_method("set_highlights"):
		_battle_2d.call("set_highlights", valid, [], "skill")
	if _hud != null and _hud.has_method("set_targeting_hint"):
		var sname := _tr("skill.%s.name" % skill_id, _tr("hud.skill"))
		_hud.call("set_targeting_hint", sname)

func _on_card_selected(card_id: String) -> void:
	if card_id.is_empty():
		_cancel_targeting()
		return
	if not _is_my_turn():
		return
	var cdef: Dictionary = _cards_db.get(card_id, {})
	var tmode := str(cdef.get("target_mode", "CELL"))
	if tmode == "GLOBAL":
		_submit_and_refresh({"type": "PLAY_CARD", "player": 0, "card_id": card_id})
		return

	var valid: Array = []
	if tmode == "UNIT_ALLY" or tmode == "MULTI_ALLY_2":
		for ou_v in _last_snapshot.get("own_units", []):
			if ou_v is Dictionary:
				valid.append(Contracts.arr_to_vec(ou_v.get("pos", [-1, -1])))
	elif tmode == "AREA_2X2":
		for r in range(7):
			for c in range(7):
				valid.append(Vector2i(r, c))
	elif tmode == "AREA_4X4":
		for r in range(5):
			for c in range(5):
				valid.append(Vector2i(r, c))
	elif tmode == "QUADRANT_SWAP" or tmode == "ROW_OR_COL":
		for r in range(8):
			for c in range(8):
				valid.append(Vector2i(r, c))
	else:
		for r in range(8):
			for c in range(8):
				var t := Vector2i(r, c)
				if not _is_blocked_wall_snap(t) or tmode.begins_with("AREA"):
					valid.append(t)

	_target_mode = "CARD"
	_active_card_id = card_id
	_multi_targets.clear()
	_valid_target_cells = valid
	if _battle_2d != null and _battle_2d.has_method("set_highlights"):
		_battle_2d.call("set_highlights", valid, [], "card")
	if _hud != null and _hud.has_method("set_targeting_hint"):
		_hud.call("set_targeting_hint", _tr("card.%s.name" % card_id, card_id))

func _submit_and_refresh(cmd: Dictionary) -> void:
	_cancel_targeting()
	if _session != null and _session.has_method("submit_action"):
		_session.call("submit_action", cmd)

func _on_cell_hovered(cell: Vector2i) -> void:
	if _hover_card != null:
		var allow_hover := ((_hud != null and _hud.visible) or (_replay != null and _replay.visible)) and cell.x >= 0
		if not allow_hover:
			_hover_card.hide_card()
		else:
			_hover_card.show_for_cell(cell, _last_snapshot, get_viewport().get_mouse_position())

	# Update AoE / Line preview highlights while targeting
	if _target_mode in ["SKILL", "CARD"] and cell in _valid_target_cells:
		var preview := _compute_preview_cells(cell)
		if _battle_2d != null and _battle_2d.has_method("set_highlights"):
			var m := "skill" if _target_mode == "SKILL" else "card"
			_battle_2d.call("set_highlights", _valid_target_cells, preview, m)

func _compute_preview_cells(cell: Vector2i) -> Array:
	var tmode := ""
	var origin := Contracts.arr_to_vec(_selected_unit.get("pos", [-1, -1]))
	if _target_mode == "SKILL":
		var udef: Dictionary = _units_db.get(str(_selected_unit.get("def_id", "")), {})
		tmode = str(udef.get("target_mode", ""))
	elif _target_mode == "CARD":
		var cdef: Dictionary = _cards_db.get(_active_card_id, {})
		tmode = str(cdef.get("target_mode", ""))
	var out: Array = []
	if tmode == "AREA_3X3":
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				var t := cell + Vector2i(dr, dc)
				if BoardGeo.in_bounds(t):
					out.append(t)
	elif tmode == "AREA_2X2":
		for dr in range(2):
			for dc in range(2):
				var t := cell + Vector2i(dr, dc)
				if BoardGeo.in_bounds(t):
					out.append(t)
	elif tmode == "AREA_4X4":
		for t in BoardGeo.get_area_4x4(cell):
			out.append(t)
	elif tmode == "ROW_OR_COL" and _target_mode == "CARD":
		for t in BoardGeo.get_wall_line_5(cell, "row"):
			out.append(t)
	elif tmode == "QUADRANT_SWAP":
		var q := BoardGeo.get_quadrant_idx(cell)
		var qo := BoardGeo.get_quadrant_origin(q)
		for dr in range(4):
			for dc in range(4):
				out.append(qo + Vector2i(dr, dc))
	elif tmode == "LINE_DIR" and origin.x >= 0:
		var d := Vector2i(signi(cell.x - origin.x), signi(cell.y - origin.y))
		var cur := origin + d
		while BoardGeo.in_bounds(cur) and not _is_blocked_wall_snap(cur):
			out.append(cur)
			cur += d
	else:
		out.append(cell)
	return out

func _on_cell_clicked(cell: Vector2i, button_index: int) -> void:
	# Handle Deploy Phase clicks directly on the 2D board!
	if _draft != null and _draft.is_deploy_mode():
		if button_index == MOUSE_BUTTON_LEFT:
			_draft.handle_board_click(cell)
		return

	if _hud == null or not _hud.visible:
		return
	if button_index == MOUSE_BUTTON_RIGHT:
		_cancel_targeting()
		return
	if not _is_my_turn():
		return

	# Execute active targeting mode if clicked a valid highlighted tile
	if _target_mode == "MOVE" and cell in _valid_target_cells and not _selected_unit.is_empty():
		var uid := str(_selected_unit.get("id", ""))
		_submit_and_refresh({"type": "MOVE", "player": 0, "unit_id": uid, "target": [cell.x, cell.y]})
		return

	if _target_mode == "ATTACK" and cell in _valid_target_cells and not _selected_unit.is_empty():
		var uid := str(_selected_unit.get("id", ""))
		_submit_and_refresh({"type": "BASIC_ATTACK", "player": 0, "unit_id": uid, "target": [cell.x, cell.y]})
		return

	if _target_mode == "SKILL" and cell in _valid_target_cells and not _selected_unit.is_empty():
		var uid := str(_selected_unit.get("id", ""))
		var origin := Contracts.arr_to_vec(_selected_unit.get("pos", [-1, -1]))
		var cmd: Dictionary = {"type": "USE_SKILL", "player": 0, "unit_id": uid, "skill_id": _active_skill_id, "target": [cell.x, cell.y]}
		if _active_skill_id == "ap_sniper":
			cmd["dir"] = [signi(cell.x - origin.x), signi(cell.y - origin.y)]
		elif _active_skill_id == "sar_strip_scan":
			cmd["axis"] = "row" if cell.x == origin.x else "col"
		_submit_and_refresh(cmd)
		return

	if _target_mode == "CARD" and cell in _valid_target_cells and _active_card_id != "":
		var cdef: Dictionary = _cards_db.get(_active_card_id, {})
		var tmode := str(cdef.get("target_mode", ""))
		if tmode == "MULTI_ALLY_2" or tmode == "MULTI_CELL_2" or tmode == "QUADRANT_SWAP":
			if _multi_targets.size() == 1:
				var prev := Contracts.arr_to_vec(_multi_targets[0])
				if tmode == "MULTI_CELL_2" and prev == cell:
					return
				if tmode == "QUADRANT_SWAP" and BoardGeo.get_quadrant_idx(prev) == BoardGeo.get_quadrant_idx(cell):
					return
			_multi_targets.append([cell.x, cell.y])
			if _multi_targets.size() >= 2:
				var cmd := {
					"type": "PLAY_CARD",
					"player": 0,
					"card_id": _active_card_id,
					"target": _multi_targets[0],
					"target2": _multi_targets[1]
				}
				_submit_and_refresh(cmd)
			return
		var card_cmd := {"type": "PLAY_CARD", "player": 0, "card_id": _active_card_id, "target": [cell.x, cell.y]}
		if tmode == "ROW_OR_COL":
			card_cmd["axis"] = "row"
		_submit_and_refresh(card_cmd)
		return

	# Otherwise, select or cycle stacked friendly units on the clicked cell!
	var own_on_cell := _get_own_units_at(cell)
	if not own_on_cell.is_empty():
		if own_on_cell.size() >= 2 and not _selected_unit.is_empty():
			var cur_id := str(_selected_unit.get("id", ""))
			for idx in range(own_on_cell.size()):
				if str((own_on_cell[idx] as Dictionary).get("id", "")) == cur_id:
					var next_idx := (idx + 1) % own_on_cell.size()
					_select_unit_dict(own_on_cell[next_idx] as Dictionary)
					return
		_select_unit_dict(own_on_cell[0] as Dictionary)
		return

	# Clicking an empty non-highlighted tile clears selection
	_cancel_targeting()

func _on_unit_selected(unit_id: String) -> void:
	var u := _find_own_unit(unit_id)
	if not u.is_empty():
		_select_unit_dict(u)

func _on_snapshot_updated(snapshot: Dictionary) -> void:
	_last_snapshot = snapshot
	var in_replay := (_replay != null and _replay.visible)
	if not in_replay and _hud != null and _hud.has_method("update_from_snapshot"):
		_hud.call("update_from_snapshot", snapshot)
	if _battle_2d != null and _battle_2d.has_method("apply_snapshot"):
		_battle_2d.call("apply_snapshot", snapshot)
	# Keep selected unit data refreshed if still alive
	if not in_replay and not _selected_unit.is_empty():
		var refreshed := _find_own_unit(str(_selected_unit.get("id", "")))
		_selected_unit = refreshed
		if _hud != null:
			if _hud.has_method("set_selected_unit"):
				_hud.call("set_selected_unit", refreshed)
			if _hud.has_method("set_stacked_partner"):
				_hud.call("set_stacked_partner", _get_stacked_partner(refreshed))

func _on_events_dispatched(events: Array, audio_cues: Array) -> void:
	var in_replay := (_replay != null and _replay.visible)
	if not in_replay and _hud != null:
		var obs := int(_last_snapshot.get("observer", 0))
		for ev_v in events:
			if not (ev_v is Dictionary):
				continue
			var ev: Dictionary = ev_v
			var etype := str(ev.get("type", ""))
			if etype == "CARD_PLAYED":
				var cid := str(ev.get("card_id", ""))
				var owner_id := int(ev.get("player", 0))
				var is_enemy := (owner_id != obs)
				var cname := _tr("card.%s.name" % cid, cid)
				var cdesc := _tr("card.%s.desc" % cid, "")
				if _hud.has_method("show_card_banner"):
					_hud.call("show_card_banner", is_enemy, cname, cdesc)
				if _hud.has_method("push_colored_log"):
					var lkey := "hud.card_log_enemy" if is_enemy else "hud.card_log_own"
					var lcol := Color("#FDA4AF") if is_enemy else Color("#D8B4FE")
					_hud.call("push_colored_log", _tr(lkey) % [cname, cdesc], lcol)
			elif etype == "AIRSTRIKE_ALERT":
				if _hud.has_method("push_colored_log"):
					_hud.call("push_colored_log", "%s %s" % [_tr("hud.airstrike_banner_title"), _tr("hud.airstrike_banner_desc")], Theme2XKO.COL_CRIMSON)
			elif etype == "TURN_CHANGED":
				if _transition != null and _hud.visible:
					_transition.show_turn_banner(int(ev.get("active_player", 0)), int(ev.get("round", 1)), obs)
		if _hud.has_method("push_audio_cue"):
			for cue in audio_cues:
				if cue is Dictionary:
					_hud.call("push_audio_cue", int(cue.get("cue", 0)), bool(cue.get("layered_shield_tail", false)))
				elif cue is int:
					_hud.call("push_audio_cue", cue, false)
	if _battle_2d != null and _battle_2d.has_method("play_events"):
		_battle_2d.call("play_events", events, audio_cues)

func _on_network_status(status: Variant) -> void:
	if _lobby != null:
		if status is Dictionary:
			_lobby.set_status(str(status.get("message", "")), bool(status.get("error", false)), bool(status.get("connected", false)))
			if status.has("can_start"):
				_lobby.set_can_start(bool(status["can_start"]))
			if status.has("upnp_message"):
				_lobby.set_upnp_status(str(status["upnp_message"]), str(status.get("ws_url", "")))
		else:
			_lobby.set_status(str(status), false, str(status).begins_with("JOINED") or str(status).begins_with("HOSTING"))
