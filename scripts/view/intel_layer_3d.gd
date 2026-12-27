class_name IntelLayer3D
extends Node3D

const SHADER_OVERLAY := preload("res://shaders/tactical_overlay.gdshader")
const SHADER_DF := preload("res://shaders/df_sector.gdshader")
const SHADER_SHRINK := preload("res://shaders/shrink_hatch.gdshader")

const CELL_SIZE := 1.0
const BOARD_SIZE := Contracts.BOARD_SIZE

var _quad_mesh_unit: ArrayMesh
var _mine_scene: PackedScene
var _wreckage_scene: PackedScene

func _ready() -> void:
	_quad_mesh_unit = _create_flat_quad_mesh(1.0, 1.0)
	var mine_path := "res://assets/models/prop_mine.glb"
	if ResourceLoader.exists(mine_path):
		_mine_scene = load(mine_path) as PackedScene
	var wreck_path := "res://assets/models/prop_wreckage.glb"
	if ResourceLoader.exists(wreck_path):
		_wreckage_scene = load(wreck_path) as PackedScene

func clear_overlays() -> void:
	for child in get_children():
		child.queue_free()

func render_snapshot(snapshot: Dictionary) -> void:
	clear_overlays()
	if snapshot.is_empty():
		return

	var shrink_phase: int = int(snapshot.get("shrink_phase", 0))
	if shrink_phase > 0:
		_render_shrink_zone(shrink_phase)

	var zones: Array = snapshot.get("zones", [])
	for z in zones:
		var ztype: String = String(z.get("type", ""))
		var center: Vector2i = Contracts.arr_to_vec(z.get("center", [-1, -1]))
		if center.x >= 0:
			_render_zone(ztype, center)

	var intel: Dictionary = snapshot.get("intel", {})
	for nb in intel.get("noise_boxes", []):
		var center: Vector2i = Contracts.arr_to_vec(nb.get("center", [-1, -1]))
		var radius: int = int(nb.get("radius", 1))
		if center.x >= 0:
			_render_noise_box(center, radius)

	for df in intel.get("df_sectors", []):
		var origin: Vector2i = Contracts.arr_to_vec(df.get("origin", [-1, -1]))
		var sector_idx: int = int(df.get("sector_idx", 0))
		var count: int = int(df.get("count", 1))
		if origin.x >= 0:
			_render_df_sector(origin, sector_idx, count)

	for ping in intel.get("pings", []):
		var pos: Vector2i = Contracts.arr_to_vec(ping.get("pos", [-1, -1]))
		var count: int = int(ping.get("count", 1))
		if pos.x >= 0:
			_render_ping(pos, count >= 2)

	for g in intel.get("ghosts", []):
		var pos: Vector2i = Contracts.arr_to_vec(g.get("pos", [-1, -1]))
		if pos.x >= 0:
			_render_ghost(pos)

	for tr in intel.get("tracked", []):
		var pos: Vector2i = Contracts.arr_to_vec(tr.get("pos", [-1, -1]))
		if pos.x >= 0:
			_render_ping(pos, false, Color(0.78, 0.54, 0.18, 0.90))

	for w in intel.get("wreckages", []):
		var pos: Vector2i = Contracts.arr_to_vec(w.get("pos", [-1, -1]))
		if pos.x >= 0:
			_spawn_prop(_wreckage_scene, pos, 0.0)

	for m in snapshot.get("own_mines", []):
		var pos: Vector2i = Contracts.arr_to_vec(m)
		if pos.x >= 0:
			_spawn_prop(_mine_scene, pos, 0.0)

func _grid_to_world(cell: Vector2i, y: float) -> Vector3:
	var half: float = float(BOARD_SIZE) * CELL_SIZE * 0.5
	return Vector3(
		-half + (float(cell.y) + 0.5) * CELL_SIZE,
		y,
		-half + (float(cell.x) + 0.5) * CELL_SIZE
	)

func _create_flat_quad_mesh(width: float, depth: float) -> ArrayMesh:
	var hw: float = width * 0.5
	var hd: float = depth * 0.5
	var verts := PackedVector3Array([
		Vector3(-hw, 0.0, -hd),
		Vector3(hw, 0.0, -hd),
		Vector3(hw, 0.0, hd),
		Vector3(-hw, 0.0, hd)
	])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0)
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _spawn_quad(pos: Vector3, scale_xz: Vector2, mat: Material, rot_y_rad: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_mesh_unit
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3(scale_xz.x, 1.0, scale_xz.y)
	mi.rotation.y = rot_y_rad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _render_shrink_zone(shrink_phase: int) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SHRINK
	for r in range(BOARD_SIZE):
		for c in range(BOARD_SIZE):
			var dist_edge: int = mini(mini(r, BOARD_SIZE - 1 - r), mini(c, BOARD_SIZE - 1 - c))
			if dist_edge < shrink_phase:
				_spawn_quad(_grid_to_world(Vector2i(r, c), 0.022), Vector2(0.98, 0.98), mat)

func _render_noise_box(center: Vector2i, radius: int) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_OVERLAY
	mat.set_shader_parameter("mode", 0)
	mat.set_shader_parameter("base_color", Color(0.784, 0.541, 0.180, 0.72))
	var size: float = float(radius * 2 + 1) * CELL_SIZE
	_spawn_quad(_grid_to_world(center, 0.032), Vector2(size, size), mat)

func _render_ping(cell: Vector2i, dual_ring: bool, col: Color = Color(0.722, 0.259, 0.200, 0.90)) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_OVERLAY
	mat.set_shader_parameter("mode", 2 if dual_ring else 1)
	mat.set_shader_parameter("base_color", col)
	_spawn_quad(_grid_to_world(cell, 0.048), Vector2(0.92, 0.92), mat)

func _render_ghost(cell: Vector2i) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_OVERLAY
	mat.set_shader_parameter("mode", 3)
	mat.set_shader_parameter("base_color", Color(0.835, 0.820, 0.773, 0.55))
	_spawn_quad(_grid_to_world(cell, 0.038), Vector2(0.84, 0.84), mat)

func _render_df_sector(origin: Vector2i, sector_idx: int, count: int) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_DF
	mat.set_shader_parameter("sector_color", Color(0.345, 0.608, 0.651, 0.24 if count < 2 else 0.38))
	var rot_y: float = -deg_to_rad(float(sector_idx) * 45.0)
	_spawn_quad(_grid_to_world(origin, 0.028), Vector2(10.0, 10.0), mat, rot_y)

func _render_zone(zone_type: String, center: Vector2i) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_OVERLAY
	if zone_type == "smoke":
		mat.set_shader_parameter("mode", 0)
		mat.set_shader_parameter("base_color", Color(0.62, 0.64, 0.60, 0.36))
	else:
		mat.set_shader_parameter("mode", 1)
		mat.set_shader_parameter("base_color", Color(0.345, 0.608, 0.651, 0.35))
	_spawn_quad(_grid_to_world(center, 0.052), Vector2(3.0, 3.0), mat)

func _spawn_prop(scene: PackedScene, cell: Vector2i, y: float) -> void:
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	if inst != null:
		inst.position = _grid_to_world(cell, y)
		add_child(inst)
