class_name VFXMeshFactory
extends RefCounted

# Pure procedural ArrayMesh generators (ZERO Godot built-in primitive meshes).

static func create_quad(width: float = 1.0, depth: float = 1.0) -> ArrayMesh:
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
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	return _build_mesh(verts, norms, uvs, indices)

static func create_annulus(r_in: float = 0.25, r_out: float = 0.5, segs: int = 24) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var b: int = verts.size()
		verts.append(Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in))
		verts.append(Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out))
		verts.append(Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out))
		verts.append(Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in))
		for _k in range(4):
			norms.append(Vector3.UP)
		uvs.append(Vector2(float(i) / float(segs), 0.0))
		uvs.append(Vector2(float(i) / float(segs), 1.0))
		uvs.append(Vector2(float(i + 1) / float(segs), 1.0))
		uvs.append(Vector2(float(i + 1) / float(segs), 0.0))
		indices.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	return _build_mesh(verts, norms, uvs, indices)

static func create_beam_ribbon(a: Vector3, b: Vector3, half_w: float = 0.03) -> ArrayMesh:
	var dir: Vector3 = (b - a)
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	var side: Vector3 = dir.normalized().cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized() * half_w
	var verts := PackedVector3Array([a - side, a + side, b + side, b - side])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0)
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	return _build_mesh(verts, norms, uvs, indices)

static func create_arc_ribbon(a: Vector3, b: Vector3, height: float = 2.4, half_w: float = 0.028, segs: int = 16) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var dir_flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
	if dir_flat.length_squared() < 0.001:
		dir_flat = Vector3.FORWARD
	var side: Vector3 = dir_flat.normalized().cross(Vector3.UP).normalized() * half_w
	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var p0: Vector3 = a.lerp(b, t0)
		p0.y += sin(t0 * PI) * height
		var p1: Vector3 = a.lerp(b, t1)
		p1.y += sin(t1 * PI) * height
		var bi: int = verts.size()
		verts.append(p0 - side)
		verts.append(p0 + side)
		verts.append(p1 + side)
		verts.append(p1 - side)
		for _k in range(4):
			norms.append(Vector3.UP)
		uvs.append(Vector2(t0, 0.0))
		uvs.append(Vector2(t0, 1.0))
		uvs.append(Vector2(t1, 1.0))
		uvs.append(Vector2(t1, 0.0))
		indices.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])
	return _build_mesh(verts, norms, uvs, indices)

static func create_lightning_strip(a: Vector3, b: Vector3, half_w: float = 0.035, segs: int = 10, jitter: float = 0.16) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var diff: Vector3 = b - a
	if diff.length_squared() < 0.0001:
		diff = Vector3.FORWARD
	var perp: Vector3 = diff.normalized().cross(Vector3.UP)
	if perp.length_squared() < 0.001:
		perp = Vector3.RIGHT
	perp = perp.normalized()
	var pts: Array[Vector3] = []
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = a.lerp(b, t)
		if i > 0 and i < segs:
			var offset: float = sin(float(i) * 3.7) * jitter
			p += perp * offset + Vector3(0.0, cos(float(i) * 5.1) * jitter * 0.6, 0.0)
		pts.append(p)
	var side: Vector3 = perp * half_w
	for i in range(segs):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var bi: int = verts.size()
		verts.append(p0 - side)
		verts.append(p0 + side)
		verts.append(p1 + side)
		verts.append(p1 - side)
		for _k in range(4):
			norms.append(Vector3.UP)
		uvs.append(Vector2(float(i) / float(segs), 0.0))
		uvs.append(Vector2(float(i) / float(segs), 1.0))
		uvs.append(Vector2(float(i + 1) / float(segs), 1.0))
		uvs.append(Vector2(float(i + 1) / float(segs), 0.0))
		indices.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])
	return _build_mesh(verts, norms, uvs, indices)

static func create_barrier_dome(radius: float = 0.52, segs: int = 12, rings: int = 5) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in range(rings):
		var phi0: float = float(r) / float(rings) * (PI * 0.5)
		var phi1: float = float(r + 1) / float(rings) * (PI * 0.5)
		for s in range(segs):
			var th0: float = float(s) / float(segs) * TAU
			var th1: float = float(s + 1) / float(segs) * TAU
			var v0 := Vector3(cos(th0) * cos(phi0) * radius, sin(phi0) * radius, sin(th0) * cos(phi0) * radius)
			var v1 := Vector3(cos(th1) * cos(phi0) * radius, sin(phi0) * radius, sin(th1) * cos(phi0) * radius)
			var v2 := Vector3(cos(th1) * cos(phi1) * radius, sin(phi1) * radius, sin(th1) * cos(phi1) * radius)
			var v3 := Vector3(cos(th0) * cos(phi1) * radius, sin(phi1) * radius, sin(th0) * cos(phi1) * radius)
			var bi: int = verts.size()
			verts.append_array([v0, v1, v2, v3])
			norms.append_array([v0.normalized(), v1.normalized(), v2.normalized(), v3.normalized()])
			uvs.append_array([
				Vector2(float(s) / float(segs), float(r) / float(rings)),
				Vector2(float(s + 1) / float(segs), float(r) / float(rings)),
				Vector2(float(s + 1) / float(segs), float(r + 1) / float(rings)),
				Vector2(float(s) / float(segs), float(r + 1) / float(rings))
			])
			indices.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])
	return _build_mesh(verts, norms, uvs, indices)

static func create_reticle_bracket(half_size: float = 0.44, thickness: float = 0.05) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var arm: float = half_size * 0.35
	var corners: Array = [
		Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)
	]
	for cv in corners:
		var sx: float = cv.x
		var sz: float = cv.y
		_append_rect(verts, norms, uvs, indices, Vector3(sx * (half_size - arm * 0.5), 0.0, sz * half_size), arm, thickness)
		_append_rect(verts, norms, uvs, indices, Vector3(sx * half_size, 0.0, sz * (half_size - arm * 0.5)), thickness, arm)
	return _build_mesh(verts, norms, uvs, indices)

static func _append_rect(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, center: Vector3, w: float, d: float) -> void:
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var bi: int = verts.size()
	verts.append(center + Vector3(-hw, 0.0, -hd))
	verts.append(center + Vector3(hw, 0.0, -hd))
	verts.append(center + Vector3(hw, 0.0, hd))
	verts.append(center + Vector3(-hw, 0.0, hd))
	for _k in range(4):
		norms.append(Vector3.UP)
	uvs.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	indices.append_array([bi, bi + 1, bi + 2, bi, bi + 2, bi + 3])

static func _build_mesh(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
