class_name UnitSprite2D
extends Node2D

# Animated 2.5D Cold War graphic-novel unit sprite for the 8x8 sandtable.
# Loads 4x4 animated sprite sheet (sheet_{id}_p{1|2}.png: Row 0 IDLE, Row 1 MOVE,
# Row 2 ACTION, Row 3 HURT) with real frame-by-frame limb/weapon animation,
# directional facing, diegetic HP/shield pips, and SUP-03 / DEF-05 buff rings.

const View2DContracts = preload("res://scripts/view2d/view2d_contracts.gd")

enum AnimState { IDLE = 0, MOVE = 1, ACTION = 2, HURT = 3 }

var unit_id: String = ""
var def_id: String = ""
var owner_id: int = 0
var is_attached: bool = false
var is_identified_enemy: bool = false
var is_selected: bool = false
var grid_pos: Vector2i = Vector2i(-1, -1)

var _body_pivot: Node2D
var _sprite: Sprite2D
var _shadow_poly: Polygon2D
var _pip_root: Node2D
var _select_ring: Line2D
var _buff_ring: Line2D
var _link_line: Line2D
var _shader_mat: ShaderMaterial = null
var _tween: Tween = null

var _uses_sheet: bool = false
var _anim_state: int = AnimState.IDLE
var _anim_timer: float = 0.0
var _anim_frame_col: int = 0
var _idle_phase: float = 0.0
var _has_free_move: bool = false
var _has_chrono_shield: bool = false
var _base_attached_offset: Vector2 = Vector2.ZERO
var _is_walking: bool = false


func setup(
	p_unit_id: String,
	p_def_id: String,
	p_owner: int,
	p_grid_pos: Vector2i,
	hp: int,
	max_hp: int,
	shield: int,
	attached_offset: Vector2 = Vector2.ZERO,
	p_identified_enemy: bool = false,
	statuses: Dictionary = {},
	free_move_turns: int = 0,
	chrono_shield_turns: int = 0
) -> void:
	unit_id = p_unit_id
	def_id = p_def_id
	owner_id = p_owner
	grid_pos = p_grid_pos
	is_identified_enemy = p_identified_enemy
	is_attached = attached_offset.length_squared() > 1.0
	_base_attached_offset = attached_offset
	_is_walking = false
	_idle_phase = float(abs(p_unit_id.hash()) % 100) * 0.02

	position = View2DContracts.cell_to_local(grid_pos)
	z_index = 10 + grid_pos.x

	_body_pivot = Node2D.new()
	_body_pivot.name = "BodyPivot"
	_body_pivot.position = attached_offset
	add_child(_body_pivot)

	# Grounded soft dark-ink cast shadow under boots/wheels.
	_shadow_poly = Polygon2D.new()
	_shadow_poly.name = "CastShadow"
	_shadow_poly.color = Color(0.03, 0.04, 0.07, 0.42)
	_shadow_poly.polygon = PackedVector2Array([
		Vector2(-24, 24),
		Vector2(26, 24),
		Vector2(30, 34),
		Vector2(-20, 34)
	])
	_body_pivot.add_child(_shadow_poly)

	# Selection outline ring on tile base.
	_select_ring = Line2D.new()
	_select_ring.name = "SelectRing"
	_select_ring.width = 4.0
	_select_ring.closed = true
	_select_ring.default_color = View2DContracts.COL_P1_ACCENT if owner_id == 0 else View2DContracts.COL_P2_MAIN
	_select_ring.points = PackedVector2Array([
		Vector2(-32, 16),
		Vector2(32, 16),
		Vector2(32, 34),
		Vector2(-32, 34)
	])
	_select_ring.visible = is_selected
	_body_pivot.add_child(_select_ring)

	# Diegetic buff ring (SUP-03 Free-Move Grid or DEF-05 Chrono-Anchor Shield).
	_buff_ring = Line2D.new()
	_buff_ring.name = "BuffRing"
	_buff_ring.width = 3.5
	_buff_ring.closed = true
	var ring_pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		ring_pts.append(Vector2(cos(a) * 34.0, 22.0 + sin(a) * 14.0))
	_buff_ring.points = ring_pts
	_buff_ring.visible = false
	_body_pivot.add_child(_buff_ring)

	# Main animated sprite (4x4 sheet if present, else static fallback).
	_sprite = Sprite2D.new()
	_sprite.name = "StandeeSprite"
	_sprite.centered = true
	_sprite.position = Vector2(0.0, -8.0)
	_sprite.scale = Vector2(0.37, 0.37) if is_attached else Vector2(0.42, 0.42)
	_sprite.flip_h = (owner_id == 1)
	var sheet_tex := _load_sheet_texture(def_id, owner_id)
	if sheet_tex != null:
		_sprite.texture = sheet_tex
		_sprite.hframes = 4
		_sprite.vframes = 4
		_sprite.frame = 0
		_uses_sheet = true
	else:
		var tex := _load_standee_texture(def_id, owner_id)
		if tex != null:
			_sprite.texture = tex
		_uses_sheet = false
	_apply_comic_shader()
	if is_identified_enemy:
		_sprite.modulate = Color(1.0, 0.85, 0.85, 0.90)
	_body_pivot.add_child(_sprite)

	# Attached link bracket line back to cell center.
	if is_attached:
		_link_line = Line2D.new()
		_link_line.name = "AttachLink"
		_link_line.width = 3.0
		_link_line.default_color = View2DContracts.COL_P1_ACCENT if owner_id == 0 else View2DContracts.COL_P2_MAIN
		_link_line.points = PackedVector2Array([Vector2(0.0, 26.0), attached_offset + Vector2(0.0, 26.0)])
		add_child(_link_line)

	# Diegetic HP and shield pips.
	_pip_root = Node2D.new()
	_pip_root.name = "VitalsPips"
	_pip_root.position = attached_offset + Vector2(0.0, -44.0)
	add_child(_pip_root)
	update_vitals(hp, max_hp, shield)
	update_statuses(statuses)
	update_buffs(free_move_turns, chrono_shield_turns)
	set_process(true)


func _process(delta: float) -> void:
	_anim_timer += delta
	if _buff_ring != null and _buff_ring.visible:
		var pulse := 0.72 + 0.28 * sin((_anim_timer + _idle_phase) * 6.0)
		_buff_ring.modulate.a = pulse
	if not _uses_sheet or _sprite == null:
		return

	match _anim_state:
		AnimState.IDLE:
			var t := _anim_timer + _idle_phase
			var col := int(floor(t * 5.2)) % 4
			_sprite.frame = col
		AnimState.MOVE:
			var col := int(floor(_anim_timer * 12.0)) % 4
			_sprite.frame = 4 + col
		AnimState.ACTION:
			var col := int(floor(_anim_timer * 10.5))
			if col >= 4:
				_set_anim_state(AnimState.IDLE)
			else:
				_sprite.frame = 8 + col
		AnimState.HURT:
			var col := int(floor(_anim_timer * 11.0))
			if col >= 4:
				_set_anim_state(AnimState.IDLE)
			else:
				_sprite.frame = 12 + col


func _set_anim_state(next_state: int) -> void:
	_anim_state = next_state
	_anim_timer = 0.0
	_anim_frame_col = 0
	if _uses_sheet and _sprite != null:
		_sprite.frame = next_state * 4


func _load_sheet_texture(p_def_id: String, p_owner: int) -> Texture2D:
	var key := p_def_id.strip_edges().to_lower().replace("-", "_")
	var side := "p1" if p_owner == 0 else "p2"
	var path := "res://assets/sprites/units/sheet_%s_%s.png" % [key, side]
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var fallback := "res://assets/sprites/units/sheet_%s_p1.png" % key
	if ResourceLoader.exists(fallback):
		return load(fallback) as Texture2D
	return null


func _load_standee_texture(p_def_id: String, p_owner: int) -> Texture2D:
	var key := p_def_id.strip_edges().to_lower().replace("-", "_")
	var side := "p1" if p_owner == 0 else "p2"
	var path := "res://assets/sprites/units/unit_%s_%s.png" % [key, side]
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var fallback := "res://assets/sprites/units/unit_%s_p1.png" % key
	if ResourceLoader.exists(fallback):
		return load(fallback) as Texture2D
	return null


func _apply_comic_shader() -> void:
	const SHADER_PATH := "res://shaders/comic_cel_unit.gdshader"
	if not ResourceLoader.exists(SHADER_PATH):
		return
	var sh := load(SHADER_PATH) as Shader
	if sh == null:
		return
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = sh
	_sprite.material = _shader_mat


func get_sprite() -> Sprite2D:
	return _sprite


func get_texture() -> Texture2D:
	return _sprite.texture if _sprite != null else null


func set_selected(selected: bool) -> void:
	is_selected = selected
	if _select_ring != null:
		_select_ring.visible = selected
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("selected_amount", 1.0 if selected else 0.0)


func update_buffs(free_move_turns: int, chrono_shield_turns: int) -> void:
	_has_free_move = free_move_turns > 0
	_has_chrono_shield = chrono_shield_turns > 0
	if _buff_ring == null:
		return
	if _has_chrono_shield:
		_buff_ring.visible = true
		_buff_ring.default_color = View2DContracts.COL_DF
	elif _has_free_move:
		_buff_ring.visible = true
		_buff_ring.default_color = Color("#2EC4B6")
	else:
		_buff_ring.visible = false


func update_vitals(hp: int, max_hp: int, shield: int) -> void:
	if _pip_root == null:
		return
	for c in _pip_root.get_children():
		c.queue_free()

	var total := maxi(1, max_hp)
	var pip_w := 9.0
	var gap := 2.0
	var total_w := float(total) * pip_w + float(total - 1) * gap
	var start_x := -total_w * 0.5

	var back := Polygon2D.new()
	back.color = View2DContracts.COL_INK
	back.polygon = PackedVector2Array([
		Vector2(start_x - 3.0, -5.0),
		Vector2(start_x + total_w + 3.0, -5.0),
		Vector2(start_x + total_w + 3.0, 5.0),
		Vector2(start_x - 3.0, 5.0)
	])
	_pip_root.add_child(back)

	for i in range(total):
		var px := start_x + float(i) * (pip_w + gap)
		var pip := Polygon2D.new()
		if i < hp:
			pip.color = View2DContracts.COL_P1_MAIN if owner_id == 0 else View2DContracts.COL_P2_MAIN
		else:
			pip.color = Color(0.18, 0.22, 0.28, 0.9)
		pip.polygon = PackedVector2Array([
			Vector2(px, -3.0),
			Vector2(px + pip_w, -3.0),
			Vector2(px + pip_w, 3.0),
			Vector2(px, 3.0)
		])
		_pip_root.add_child(pip)

	if shield > 0:
		var sw := float(shield) * 9.0 + float(shield - 1) * 2.0
		var sx := -sw * 0.5
		for s in range(shield):
			var spx := sx + float(s) * 11.0
			var sp := Polygon2D.new()
			sp.color = View2DContracts.COL_DF
			sp.polygon = PackedVector2Array([
				Vector2(spx, -12.0),
				Vector2(spx + 9.0, -12.0),
				Vector2(spx + 9.0, -6.5),
				Vector2(spx, -6.5)
			])
			_pip_root.add_child(sp)


func update_statuses(statuses: Dictionary) -> void:
	if _shader_mat == null:
		return
	_shader_mat.set_shader_parameter("burn_amount", 1.0 if int(statuses.get("burn", 0)) > 0 else 0.0)
	_shader_mat.set_shader_parameter("emp_amount", 1.0 if (bool(statuses.get("jammed", false)) or bool(statuses.get("stunned", false))) else 0.0)
	_shader_mat.set_shader_parameter("cloak_amount", 1.0 if int(statuses.get("cloak_turns", 0)) > 0 else 0.0)
	_shader_mat.set_shader_parameter("shield_amount", 1.0 if int(statuses.get("shield", 0)) > 0 else 0.0)


func play_move_hop(target_cell: Vector2i) -> void:
	play_walk_path(grid_pos, target_cell, false, Callable())


func is_walking() -> bool:
	return _is_walking


func update_in_place(
	hp: int,
	max_hp: int,
	shield: int,
	attached_offset: Vector2,
	statuses: Dictionary,
	free_move_turns: int,
	chrono_shield_turns: int
) -> void:
	_base_attached_offset = attached_offset
	is_attached = attached_offset.length_squared() > 1.0
	if _body_pivot != null and not _is_walking:
		_body_pivot.position = attached_offset
	if _sprite != null:
		_sprite.scale = Vector2(0.37, 0.37) if is_attached else Vector2(0.42, 0.42)
	if _pip_root != null:
		_pip_root.position = attached_offset + Vector2(0.0, -44.0)
	if is_attached:
		if _link_line == null:
			_link_line = Line2D.new()
			_link_line.name = "AttachLink"
			_link_line.width = 3.0
			_link_line.default_color = View2DContracts.COL_P1_ACCENT if owner_id == 0 else View2DContracts.COL_P2_MAIN
			add_child(_link_line)
		_link_line.visible = true
		_link_line.points = PackedVector2Array([Vector2(0.0, 26.0), attached_offset + Vector2(0.0, 26.0)])
	elif _link_line != null:
		_link_line.visible = false
	update_vitals(hp, max_hp, shield)
	update_statuses(statuses)
	update_buffs(free_move_turns, chrono_shield_turns)


func _spawn_footstep_dust(world_pos: Vector2) -> void:
	var par := get_parent()
	if par == null:
		return
	for i in range(2):
		var puff := Polygon2D.new()
		var ox := -10.0 + float(i) * 20.0
		puff.position = world_pos + Vector2(ox, 24.0)
		puff.color = Color(0.84, 0.88, 0.92, 0.72)
		puff.polygon = PackedVector2Array([
			Vector2(-7, -3), Vector2(0, -8), Vector2(8, -3), Vector2(6, 5), Vector2(-6, 5)
		])
		puff.z_index = z_index - 1
		par.add_child(puff)
		var tw := par.create_tween()
		tw.set_parallel(true)
		tw.tween_property(puff, "position", puff.position + Vector2(ox * 0.9, -10.0), 0.24)
		tw.tween_property(puff, "scale", Vector2(1.8, 1.4), 0.24)
		tw.tween_property(puff, "modulate:a", 0.0, 0.24)
		tw.chain().tween_callback(puff.queue_free)


func play_walk_path(from_cell: Vector2i, to_cell: Vector2i, is_leap: bool = false, step_cb: Callable = Callable()) -> void:
	if from_cell == to_cell:
		position = View2DContracts.cell_to_local(to_cell)
		grid_pos = to_cell
		return

	var start_pos := position
	var end_pos := View2DContracts.cell_to_local(to_cell)
	if _sprite != null and absf(end_pos.x - start_pos.x) > 4.0:
		_sprite.flip_h = (end_pos.x < start_pos.x)

	grid_pos = to_cell
	_is_walking = true
	_set_anim_state(AnimState.MOVE)
	_kill_tween()
	_tween = create_tween()

	if is_leap:
		# Acrobatic Knight-jump / tactical leap with parabolic height arc
		var leap_dur := 0.34
		_spawn_footstep_dust(start_pos)
		if step_cb.is_valid():
			step_cb.call()
		_tween.set_parallel(true)
		_tween.tween_property(self, "position", end_pos, leap_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		if _body_pivot != null:
			var jump_tw := create_tween()
			jump_tw.tween_property(_body_pivot, "position:y", _base_attached_offset.y - 36.0, leap_dur * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			jump_tw.tween_property(_body_pivot, "position:y", _base_attached_offset.y, leap_dur * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.chain().tween_callback(func() -> void:
			z_index = 10 + grid_pos.x
			_is_walking = false
			if _body_pivot != null:
				_body_pivot.position = _base_attached_offset
			_spawn_footstep_dust(end_pos)
			if step_cb.is_valid():
				step_cb.call()
			_set_anim_state(AnimState.IDLE)
		)
		return

	# Step-by-step tile walking path (never teleports!)
	var dr := to_cell.x - from_cell.x
	var dc := to_cell.y - from_cell.y
	var n_steps := maxi(1, maxi(absi(dr), absi(dc)))
	var waypoints: Array[Vector2i] = []
	for s in range(1, n_steps + 1):
		var frac := float(s) / float(n_steps)
		var wc := Vector2i(
			from_cell.x + int(round(float(dr) * frac)),
			from_cell.y + int(round(float(dc) * frac))
		)
		if waypoints.is_empty() or waypoints[waypoints.size() - 1] != wc:
			waypoints.append(wc)
	if waypoints.is_empty() or waypoints[waypoints.size() - 1] != to_cell:
		waypoints.append(to_cell)

	var step_dur := 0.175
	var prev_world := start_pos
	for wcell in waypoints:
		var next_world := View2DContracts.cell_to_local(wcell)
		var step_pos_capture := prev_world
		var w_row := wcell.x
		_tween.tween_callback(func() -> void:
			if _sprite != null and absf(next_world.x - position.x) > 4.0:
				_sprite.flip_h = (next_world.x < position.x)
			z_index = 10 + w_row
			_spawn_footstep_dust(step_pos_capture)
			if step_cb.is_valid():
				step_cb.call()
			if _body_pivot != null:
				var bob := create_tween()
				bob.tween_property(_body_pivot, "position:y", _base_attached_offset.y - 12.0, step_dur * 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
				bob.tween_property(_body_pivot, "position:y", _base_attached_offset.y, step_dur * 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		)
		_tween.tween_property(self, "position", next_world, step_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		prev_world = next_world

	_tween.tween_callback(func() -> void:
		position = end_pos
		z_index = 10 + grid_pos.x
		_is_walking = false
		if _body_pivot != null:
			_body_pivot.position = _base_attached_offset
		_set_anim_state(AnimState.IDLE)
	)


func play_action_anim(target_cell: Vector2i = Vector2i(-1, -1)) -> void:
	if _sprite != null and target_cell.x >= 0:
		var tpos := View2DContracts.cell_to_local(target_cell)
		if absf(tpos.x - position.x) > 4.0:
			_sprite.flip_h = (tpos.x < position.x)
	_set_anim_state(AnimState.ACTION)


func play_hurt_anim() -> void:
	_set_anim_state(AnimState.HURT)
	play_hit_flash()


func play_recoil(dir: Vector2) -> void:
	if _body_pivot == null:
		return
	var kick := (-dir.normalized() if dir.length_squared() > 0.01 else Vector2.LEFT) * 10.0
	var base_pos := _body_pivot.position
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_body_pivot, "position", base_pos + kick, 0.06)
	_tween.tween_property(_body_pivot, "position", base_pos, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_hit_flash() -> void:
	if _sprite == null:
		return
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("hit_flash", 1.0)
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_sprite, "modulate", Color(2.0, 2.0, 1.8, 1.0), 0.05)
	_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.14)
	_tween.tween_callback(func() -> void:
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("hit_flash", 0.0)
	)


func play_death_collapse() -> void:
	_set_anim_state(AnimState.HURT)
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 0.0, 0.25)
	if _body_pivot != null:
		_tween.tween_property(_body_pivot, "scale", Vector2(1.25, 0.18), 0.25)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
