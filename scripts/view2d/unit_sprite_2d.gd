class_name UnitSprite2D
extends Node2D

# 2.5D comic standee sprite for a unit on the 8x8 sandtable.
# Loads assets/sprites/units/unit_{id}_p{1|2}.png, renders angled shadow,
# diegetic HP/shield pips, host+attached bracket, and kinetic animations.

const View2DContracts = preload("res://scripts/view2d/view2d_contracts.gd")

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
var _link_line: Line2D
var _shader_mat: ShaderMaterial = null
var _tween: Tween = null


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
	statuses: Dictionary = {}
) -> void:
	unit_id = p_unit_id
	def_id = p_def_id
	owner_id = p_owner
	grid_pos = p_grid_pos
	is_identified_enemy = p_identified_enemy
	is_attached = attached_offset.length_squared() > 1.0

	position = View2DContracts.cell_to_local(grid_pos)
	z_index = 10 + grid_pos.x

	_body_pivot = Node2D.new()
	_body_pivot.name = "BodyPivot"
	_body_pivot.position = attached_offset
	add_child(_body_pivot)

	# Soft angled dark-ink cast shadow under the 2.5D standee.
	_shadow_poly = Polygon2D.new()
	_shadow_poly.name = "CastShadow"
	_shadow_poly.color = Color(0.04, 0.05, 0.08, 0.46)
	_shadow_poly.polygon = PackedVector2Array([
		Vector2(-26, 22),
		Vector2(28, 22),
		Vector2(34, 34),
		Vector2(-18, 34)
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

	# Main comic standee sprite.
	_sprite = Sprite2D.new()
	_sprite.name = "StandeeSprite"
	_sprite.centered = true
	_sprite.position = Vector2(0.0, -6.0)
	_sprite.scale = Vector2(0.36, 0.36) if is_attached else Vector2(0.41, 0.41)
	var tex := _load_standee_texture(def_id, owner_id)
	if tex != null:
		_sprite.texture = tex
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

	# Dark ink backing bar.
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
	_shader_mat.set_shader_parameter("emp_amount", 1.0 if (int(statuses.get("jammed", 0)) > 0 or int(statuses.get("stunned", 0)) > 0) else 0.0)
	_shader_mat.set_shader_parameter("cloak_amount", 1.0 if int(statuses.get("cloaked", 0)) > 0 else 0.0)
	_shader_mat.set_shader_parameter("shield_amount", 1.0 if int(statuses.get("shield", 0)) > 0 else 0.0)


func play_move_hop(target_cell: Vector2i) -> void:
	grid_pos = target_cell
	var dest := View2DContracts.cell_to_local(target_cell)
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position", dest, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _body_pivot != null:
		var hop := create_tween()
		hop.tween_property(_body_pivot, "scale", Vector2(0.88, 1.14), 0.09)
		hop.tween_property(_body_pivot, "scale", Vector2(1.10, 0.90), 0.09)
		hop.tween_property(_body_pivot, "scale", Vector2.ONE, 0.06)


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
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector2(1.25, 0.12), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "modulate:a", 0.0, 0.26)
	_tween.chain().tween_callback(queue_free)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
