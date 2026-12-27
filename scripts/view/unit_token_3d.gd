class_name UnitToken3D
extends Node3D

var unit_id: String = ""
var def_id: String = ""
var owner_id: int = 0
var is_attached: bool = false
var is_identified_enemy: bool = false
var is_selected: bool = false

var _model_root: Node3D
var _pip_root: Node3D
var _bracket_mesh_node: MeshInstance3D
var _anim_node: Node
var _pip_quad: ArrayMesh
var _shader_materials: Array[ShaderMaterial] = []
var _std_materials: Array[StandardMaterial3D] = []
var _current_statuses: Dictionary = {}


func setup(
	p_unit_id: String,
	p_def_id: String,
	p_owner: int,
	hp: int,
	max_hp: int,
	shield: int,
	attached_offset: Vector3 = Vector3.ZERO,
	p_identified_enemy: bool = false,
	statuses: Dictionary = {}
) -> void:
	unit_id = p_unit_id
	def_id = p_def_id
	owner_id = p_owner
	is_identified_enemy = p_identified_enemy
	is_attached = attached_offset.length_squared() > 0.001
	_current_statuses = statuses.duplicate(true)
	_pip_quad = _create_pip_quad(0.11, 0.055)

	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	_model_root.position = attached_offset
	add_child(_model_root)

	var model_path := _def_to_model_path(def_id)
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			if inst != null:
				_model_root.add_child(inst)
				_apply_faction_materials(inst, owner_id, is_identified_enemy)

	# Attach optional W2 UnitAnim3D controller when available.
	_attach_unit_anim()

	# Tactical steel link bracket for attached units.
	if is_attached:
		_bracket_mesh_node = MeshInstance3D.new()
		_bracket_mesh_node.name = "AttachBracket"
		_bracket_mesh_node.mesh = _create_link_bracket_mesh(attached_offset)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = Color(0.78, 0.68, 0.34, 0.9) if owner_id == 0 else Color(0.76, 0.30, 0.24, 0.9)
		_bracket_mesh_node.material_override = bmat
		_bracket_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bracket_mesh_node)

	_pip_root = Node3D.new()
	_pip_root.name = "DiegeticPips"
	_pip_root.position = attached_offset + Vector3(0.0, 0.96, 0.0)
	add_child(_pip_root)
	update_vitals(hp, max_hp, shield)
	update_statuses(_current_statuses)


func _attach_unit_anim() -> void:
	const ANIM_PATH := "res://scripts/view/unit_anim_3d.gd"
	if not ResourceLoader.exists(ANIM_PATH):
		return
	var script_res: Script = load(ANIM_PATH)
	if script_res == null:
		return
	var anim_inst: Variant = script_res.new()
	if anim_inst is Node:
		_anim_node = anim_inst as Node
		_anim_node.name = "UnitAnim3D"
		add_child(_anim_node)
		if _anim_node.has_method("setup"):
			_anim_node.call("setup", _model_root, def_id)


func set_selected(selected: bool) -> void:
	is_selected = selected
	for smat in _shader_materials:
		smat.set_shader_parameter("selected_amount", 1.0 if selected else 0.0)


func update_vitals(hp: int, max_hp: int, shield: int) -> void:
	if _pip_root == null:
		return
	for c in _pip_root.get_children():
		c.queue_free()

	var total_pips: int = maxi(1, max_hp)
	var spacing: float = 0.135
	var start_x: float = -float(total_pips - 1) * spacing * 0.5
	for i in range(total_pips):
		var mi := MeshInstance3D.new()
		mi.mesh = _pip_quad
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if i < hp:
			if is_identified_enemy:
				mat.albedo_color = Color(0.82, 0.30, 0.24)
			else:
				mat.albedo_color = Color(0.56, 0.70, 0.38) if owner_id == 0 else Color(0.76, 0.28, 0.22)
		else:
			mat.albedo_color = Color(0.16, 0.18, 0.16, 0.72)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mi.material_override = mat
		mi.position = Vector3(start_x + float(i) * spacing, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pip_root.add_child(mi)

	if shield > 0:
		for s in range(shield):
			var smi := MeshInstance3D.new()
			smi.mesh = _pip_quad
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.albedo_color = Color(0.36, 0.64, 0.70)
			smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			smi.material_override = smat
			smi.position = Vector3(-float(shield - 1) * 0.075 + float(s) * 0.15, 0.085, 0.0)
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_pip_root.add_child(smi)


func update_statuses(statuses: Dictionary) -> void:
	_current_statuses = statuses.duplicate(true)
	var burn := 1.0 if int(statuses.get("burn", 0)) > 0 else 0.0
	var emp := 1.0 if (int(statuses.get("jammed", 0)) > 0 or int(statuses.get("stunned", 0)) > 0) else 0.0
	var cloak := 1.0 if int(statuses.get("cloaked", 0)) > 0 else 0.0
	var shield_amt := 1.0 if int(statuses.get("shield", 0)) > 0 else 0.0
	for smat in _shader_materials:
		smat.set_shader_parameter("burn_amount", burn)
		smat.set_shader_parameter("emp_amount", emp)
		smat.set_shader_parameter("cloak_amount", cloak)
		smat.set_shader_parameter("shield_amount", shield_amt)


func get_model_root() -> Node3D:
	return _model_root


func _def_to_model_path(p_def_id: String) -> String:
	var key: String = p_def_id.strip_edges().to_lower().replace("-", "_")
	return "res://assets/models/unit_%s.glb" % key


func _apply_faction_materials(node: Node, p_owner: int, identified_enemy: bool) -> void:
	var base_col := Color(0.32, 0.38, 0.26) if p_owner == 0 else Color(0.30, 0.32, 0.35)
	var accent_col := Color(0.68, 0.56, 0.30) if p_owner == 0 else Color(0.72, 0.24, 0.20)
	if identified_enemy:
		base_col = Color(0.46, 0.24, 0.22)
		accent_col = Color(0.84, 0.34, 0.26)

	var unit_shader: Shader = null
	var outline_shader: Shader = null
	if ResourceLoader.exists("res://shaders/tactical_unit.gdshader"):
		unit_shader = load("res://shaders/tactical_unit.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/tactical_outline.gdshader"):
		outline_shader = load("res://shaders/tactical_outline.gdshader") as Shader

	_apply_mat_recursive(node, base_col, accent_col, unit_shader, outline_shader)


func _apply_mat_recursive(
	node: Node,
	base_col: Color,
	accent_col: Color,
	unit_shader: Shader,
	outline_shader: Shader
) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var lname: String = mi.name.to_lower()
		var is_accent: bool = (
			lname.contains("trim")
			or lname.contains("accent")
			or lname.contains("dish")
			or lname.contains("ring")
			or lname.contains("optic")
			or lname.contains("chevron")
		)
		var col := accent_col if is_accent else base_col

		if unit_shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = unit_shader
			smat.set_shader_parameter("base_color", col)
			smat.set_shader_parameter("faction_tint", accent_col)
			smat.set_shader_parameter("roughness_value", 0.68 if is_accent else 0.86)
			smat.set_shader_parameter("metallic_value", 0.42 if is_accent else 0.14)
			smat.set_shader_parameter("selected_amount", 1.0 if is_selected else 0.0)
			smat.set_shader_parameter("cloak_amount", 0.35 if is_identified_enemy else 0.0)
			if outline_shader != null:
				var omat := ShaderMaterial.new()
				omat.shader = outline_shader
				omat.set_shader_parameter("outline_color", Color(0.06, 0.07, 0.06, 1.0))
				smat.next_pass = omat
			mi.material_override = smat
			_shader_materials.append(smat)
		else:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.68 if is_accent else 0.86
			mat.metallic = 0.42 if is_accent else 0.14
			if is_identified_enemy:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = 0.80
			mi.material_override = mat
			_std_materials.append(mat)
	for child in node.get_children():
		_apply_mat_recursive(child, base_col, accent_col, unit_shader, outline_shader)


func _create_pip_quad(w: float, h: float) -> ArrayMesh:
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var verts := PackedVector3Array([
		Vector3(-hw, -hh, 0.0),
		Vector3(hw, -hh, 0.0),
		Vector3(hw, hh, 0.0),
		Vector3(-hw, hh, 0.0)
	])
	var norms := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _create_link_bracket_mesh(offset: Vector3) -> ArrayMesh:
	var dir := offset.normalized()
	var perp := Vector3(-dir.z, 0.0, dir.x) * 0.035
	var y := 0.03
	var p0 := Vector3(0.0, y, 0.0)
	var p1 := Vector3(offset.x, y, offset.z)
	var verts := PackedVector3Array([
		p0 - perp,
		p0 + perp,
		p1 + perp,
		p1 - perp
	])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
