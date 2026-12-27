class_name LevelBuild
## Turns LevelData into meshes, collision and a walking graph.

static func build(l: LevelData, parent: Node3D, visuals: bool) -> void:
	var batches := {}
	var faces := PackedVector3Array()
	for z in l.d:
		for x in l.w:
			var s := l.sec(x, z)
			if s.is_empty():
				continue
			var x0 := x * 2.0
			var z0 := z * 2.0
			var x1 := x0 + 2.0
			var z1 := z0 + 2.0
			quad(batches, faces, s.ft, [Vector3(x0, s.f, z0), Vector3(x1, s.f, z0), Vector3(x1, s.f, z1), Vector3(x0, s.f, z1)], Vector3.UP)
			var top := [Vector3(x0, s.c, z0), Vector3(x1, s.c, z0), Vector3(x1, s.c, z1), Vector3(x0, s.c, z1)]
			quad(batches, faces, "" if s.sky else s.ct, top, Vector3.DOWN)
			if s.roof > -INF:  # free-standing building: give it a walkable lid
				quad(batches, faces, "metal", [Vector3(x0, s.roof, z0), Vector3(x1, s.roof, z0), Vector3(x1, s.roof, z1), Vector3(x0, s.roof, z1)], Vector3.UP)
				var y := minf(s.over, 14.0)   # what hangs above the lid: open sky, or the hall around it
				quad(batches if s.over < INF else {}, faces, "concrete" if s.over < INF else "", [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], Vector3.DOWN)
			if s.water > s.f and s.water < s.c:
				quad(batches, PackedVector3Array(), "water", [Vector3(x0, s.water, z0), Vector3(x1, s.water, z0), Vector3(x1, s.water, z1), Vector3(x0, s.water, z1)], Vector3.UP)
			wall(l, batches, faces, s, l.sec(x, z - 1), Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3.BACK)
			wall(l, batches, faces, s, l.sec(x, z + 1), Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3.FORWARD)
			wall(l, batches, faces, s, l.sec(x - 1, z), Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3.RIGHT)
			wall(l, batches, faces, s, l.sec(x + 1, z), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3.LEFT)
	var body := StaticBody3D.new()
	body.name = "Geometry"
	body.collision_layer = Defs.L_WORLD
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	if not visuals:
		return
	for m in batches:
		if m == "":
			continue
		var b: Dictionary = batches[m]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v
		arr[Mesh.ARRAY_NORMAL] = b.n
		arr[Mesh.ARRAY_TANGENT] = b.t
		arr[Mesh.ARRAY_TEX_UV] = b.uv
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, Models.surface(m))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if m == "water":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

static func wall(_l: LevelData, batches: Dictionary, faces: PackedVector3Array, s: Dictionary, o: Dictionary, a: Vector3, b: Vector3, n: Vector3) -> void:
	if o.is_empty():
		if s.parapet > 0:   # open rooftop: a low wall to see over, an invisible one to stop you
			span(batches, faces, s.wt, a, b, s.f, s.f + s.parapet, n)
			span({}, faces, "", a, b, s.f + s.parapet, s.c, n)
			if s.skirt:   # the outside of the building, seen from the ground
				span(batches, PackedVector3Array(), s.st, a, b, 0.0, s.f + s.parapet, -n)
		else:
			span(batches, faces, s.wt, a, b, s.f, s.c, n)
		return
	if o.f > s.f:
		span(batches, faces, o.st, a, b, s.f, minf(o.f, s.c), n)
	if o.c < s.c:
		span(batches, faces, s.wt, a, b, maxf(o.c, s.f), s.c if o.roof == -INF else minf(o.roof, s.c), n)

static func span(batches: Dictionary, faces: PackedVector3Array, m: String, a: Vector3, b: Vector3, y0: float, y1: float, n: Vector3) -> void:
	if y1 - y0 < 0.001:
		return
	quad(batches, faces, m, [Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z)], n)

static func quad(batches: Dictionary, faces: PackedVector3Array, m: String, p: Array, n: Vector3) -> void:
	# Godot treats clockwise triangles as front facing.
	var order := [0, 1, 2, 0, 2, 3]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0:
		order = [0, 2, 1, 0, 3, 2]
	if not batches.has(m):
		batches[m] = {v=PackedVector3Array(), n=PackedVector3Array(), t=PackedFloat32Array(), uv=PackedVector2Array()}
	var b: Dictionary = batches[m]
	var tan := Vector3.RIGHT if absf(n.y) > 0.5 else Vector3(absf(n.z), 0, absf(n.x))
	var up := Vector3.BACK if absf(n.y) > 0.5 else Vector3.DOWN
	var sgn := 1.0 if n.cross(tan).dot(up) < 0 else -1.0
	for i in order:
		var v: Vector3 = p[i]
		faces.append(v)
		b.v.append(v)
		b.n.append(n)
		b.t.append_array([tan.x, tan.y, tan.z, sgn])
		b.uv.append(Vector2(v.dot(tan), v.dot(up)) / 3.0)

static func nav(l: LevelData) -> AStar3D:
	## Grid graph with one-way edges, so walkers may drop down but not climb back.
	var g := AStar3D.new()
	for z in l.d:
		for x in l.w:
			var s := l.sec(x, z)
			if not s.is_empty() and s.c - s.f >= 1.8 and s.water - s.f < 1.0:
				g.add_point(z * l.w + x, Vector3(x * 2 + 1, s.f, z * 2 + 1))
	for id in g.get_point_ids():
		var x := id % l.w
		var z := id / l.w
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			if not can_walk(l, g, x, z, x + o.x, z + o.y):
				continue
			if o.x != 0 and o.y != 0:
				# Diagonals only where both corner cells are level with us.
				var a := l.sec(x + o.x, z)
				var b := l.sec(x, z + o.y)
				var s := l.sec(x, z)
				if a.is_empty() or b.is_empty() or a.f != s.f or b.f != s.f or l.sec(x + o.x, z + o.y).f != s.f:
					continue
			g.connect_points(id, (z + o.y) * l.w + x + o.x, false)
	return g

static func can_walk(l: LevelData, g: AStar3D, x: int, z: int, nx: int, nz: int) -> bool:
	if nx < 0 or nz < 0 or nx >= l.w or nz >= l.d or not g.has_point(nz * l.w + nx):
		return false
	var a := l.sec(x, z)
	var b := l.sec(nx, nz)
	return b.f - a.f <= Defs.STEP and minf(a.c, b.c) - maxf(a.f, b.f) >= 1.8
