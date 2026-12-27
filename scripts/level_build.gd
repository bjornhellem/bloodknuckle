class_name LevelBuild
## Turns LevelData into meshes, collision and a walking graph.

## Skirting boards, cornices and ledges per wall material; walls not listed stay bare.
const TRIM := {wallpaper="wood", panel="wood", plaster="wood", brick="concrete", stone="concrete", concrete="metal", tile="metal", goretile="metal", ice="metal", metal="caution", rust="metal", server="metal", files="wood"}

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
			var by := [l.sec(x - 1, z), l.sec(x + 1, z), l.sec(x, z - 1), l.sec(x, z + 1)]
			var low := Color(0, 0, 0, 0)    # which sides of the floor meet a wall, and the same for the ceiling
			var high := Color(0, 0, 0, 0)
			for i in 4:
				low[i] = 1.0 if by[i].is_empty() else clampf((by[i].f - s.f) / 1.2, 0, 1)
				high[i] = 1.0 if by[i].is_empty() else clampf((s.c - by[i].c) / 1.2, 0, 1)
			if s.gone:   # nothing here but a long way down; the edge of the map is an invisible wall
				for q in [[by[0], x0, z0, x0, z1, Vector3.RIGHT], [by[1], x1, z0, x1, z1, Vector3.LEFT], [by[2], x0, z0, x1, z0, Vector3.BACK], [by[3], x0, z1, x1, z1, Vector3.FORWARD]]:
					if q[0].is_empty(): span({}, faces, "", Vector3(q[1], 0, q[2]), Vector3(q[3], 0, q[4]), l.abyss - 40, s.c, q[5], low, 0.0)
					elif not q[0].gone: span(batches, faces, q[0].st, Vector3(q[1], 0, q[2]), Vector3(q[3], 0, q[4]), maxf(q[0].under, l.abyss - 40), q[0].f, q[5], Color(0, 0, 0, 0), maxf(q[0].under, l.abyss - 40) - 2.0)
				continue
			if s.under > -INF: quad(batches, faces, s.st, [Vector3(x0, s.under, z0), Vector3(x1, s.under, z0), Vector3(x1, s.under, z1), Vector3(x0, s.under, z1)], Vector3.DOWN)
			quad(batches, faces, s.ft + ("~" if s.sky else ""), [Vector3(x0, s.f, z0), Vector3(x1, s.f, z0), Vector3(x1, s.f, z1), Vector3(x0, s.f, z1)], Vector3.UP, low)
			var top := [Vector3(x0, s.c, z0), Vector3(x1, s.c, z0), Vector3(x1, s.c, z1), Vector3(x0, s.c, z1)]
			quad(batches, faces, "" if s.sky else s.ct, top, Vector3.DOWN, high)
			if s.roof > -INF:  # free-standing building: give it a walkable lid
				quad(batches, faces, "metal~" if s.over == INF else "metal", [Vector3(x0, s.roof, z0), Vector3(x1, s.roof, z0), Vector3(x1, s.roof, z1), Vector3(x0, s.roof, z1)], Vector3.UP)
				var y := minf(s.over, 14.0)   # what hangs above the lid: open sky, or the hall around it
				quad(batches if s.over < INF else {}, faces, "concrete" if s.over < INF else "", [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], Vector3.DOWN)
			if s.water > s.f and s.water < s.c:
				quad(batches, PackedVector3Array(), "water", [Vector3(x0, s.water, z0), Vector3(x1, s.water, z0), Vector3(x1, s.water, z1), Vector3(x0, s.water, z1)], Vector3.UP)
			wall(batches, faces, s, by[2], Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3.BACK, low[0], low[1])
			wall(batches, faces, s, by[3], Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3.FORWARD, low[0], low[1])
			wall(batches, faces, s, by[0], Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3.RIGHT, low[2], low[3])
			wall(batches, faces, s, by[1], Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3.LEFT, low[2], low[3])
			if visuals and s.ct in ["ceiling", "concrete", "metal", "rust"] and s.c - s.f > 3.2 and x % 3 == 0 and not by[0].is_empty() and by[0].name == s.name:
				# ceiling beams
				bar(batches, "wood" if s.wt in ["wallpaper", "panel", "wood"] else "metal", Vector3(x0 - 0.15, s.c - 0.2, z0), Vector3(x0 + 0.15, s.c, z1), [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT])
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
		arr[Mesh.ARRAY_TEX_UV2] = b.uv2
		arr[Mesh.ARRAY_COLOR] = b.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, Models.skin(m))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if m == "water":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

static func wall(batches: Dictionary, faces: PackedVector3Array, s: Dictionary, o: Dictionary, a: Vector3, b: Vector3, n: Vector3, left: float, right: float) -> void:
	var tone := Color(left, right, 0, clampf((s.c - s.f) / 16.0, 0, 1) if not s.sky else 0.0)
	if o.is_empty():
		if s.parapet > 0:   # open rooftop: a low wall to see over, an invisible one to stop you
			span(batches, faces, s.wt, a, b, s.f, s.f + s.parapet, n, tone, s.f)
			span({}, faces, "", a, b, s.f + s.parapet, s.c, n, tone, s.f)
			if s.skirt:   # the outside of the building, seen from the ground
				span(batches, PackedVector3Array(), s.st, a, b, 0.0, s.f + s.parapet, -n, Color(0, 0, 0, 0), 0.0)
		else:
			span(batches, faces, s.wt, a, b, s.f, s.c, n, tone, s.f)
			if TRIM.has(s.wt) and s.c - s.f > 2.5 and not s.name.begins_with("door"):
				var t: String = TRIM[s.wt]
				var lo := Vector3(minf(a.x, b.x), 0, minf(a.z, b.z))
				var hi := Vector3(maxf(a.x, b.x), 0, maxf(a.z, b.z))
				var strips := [[s.f, s.f + 0.16, 0.05]]
				if s.sky: strips.append([s.f + 4.0, s.f + 4.22, 0.07])   # a ledge breaks up tall facades
				else: strips.append([s.c - 0.14, s.c, 0.1])
				for q in strips:
					var c0: Vector3 = lo + Vector3.UP * q[0]
					var c1: Vector3 = hi + Vector3.UP * q[1]
					if n.x + n.z > 0: c1 += n * q[2]
					else: c0 += n * q[2]
					bar(batches, t, c0, c1, [n, Vector3.UP, Vector3.DOWN])
		return
	if o.gone: return
	if o.f > s.f:
		span(batches, faces, o.st, a, b, s.f, minf(o.f, s.c), n, tone, s.f)
	if o.c < s.c:
		span(batches, faces, s.wt, a, b, maxf(o.c, s.f), s.c if o.roof == -INF else minf(o.roof, s.c), n, tone, s.f)

static func bar(batches: Dictionary, m: String, lo: Vector3, hi: Vector3, sides: Array) -> void:
	## A box, only the faces asked for. For looks: it has no collision.
	var none := PackedVector3Array()
	for n: Vector3 in sides:
		var p := []
		if n.y != 0:
			var y := hi.y if n.y > 0 else lo.y
			p = [Vector3(lo.x, y, lo.z), Vector3(hi.x, y, lo.z), Vector3(hi.x, y, hi.z), Vector3(lo.x, y, hi.z)]
		elif n.x != 0:
			var x := hi.x if n.x > 0 else lo.x
			p = [Vector3(x, lo.y, lo.z), Vector3(x, lo.y, hi.z), Vector3(x, hi.y, hi.z), Vector3(x, hi.y, lo.z)]
		else:
			var z := hi.z if n.z > 0 else lo.z
			p = [Vector3(lo.x, lo.y, z), Vector3(hi.x, lo.y, z), Vector3(hi.x, hi.y, z), Vector3(lo.x, hi.y, z)]
		quad(batches, none, m, p, n, Color(0, 0, 0, 0), lo.y - 1.0)

static func span(batches: Dictionary, faces: PackedVector3Array, m: String, a: Vector3, b: Vector3, y0: float, y1: float, n: Vector3, tone: Color, ground: float) -> void:
	if y1 - y0 < 0.001:
		return
	quad(batches, faces, m, [Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z)], n, tone, ground)

static func quad(batches: Dictionary, faces: PackedVector3Array, m: String, p: Array, n: Vector3, tone := Color(0, 0, 0, 0), ground := 0.0) -> void:
	## tone and the second UV set tell the shader where the neighbouring surfaces are, for corner shadows:
	## floors carry a flag per side, walls carry left, right and (in alpha) their height.
	# Godot treats clockwise triangles as front facing.
	var order := [0, 1, 2, 0, 2, 3]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0:
		order = [0, 2, 1, 0, 3, 2]
	if not batches.has(m):
		batches[m] = {v=PackedVector3Array(), n=PackedVector3Array(), t=PackedFloat32Array(), uv=PackedVector2Array(), uv2=PackedVector2Array(), c=PackedColorArray()}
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
		b.uv2.append(Vector2(v.x - p[0].x, v.z - p[0].z) if absf(n.y) > 0.5 else Vector2((v - p[0]).dot(tan), v.y - ground))
		b.c.append(tone)

static func nav(l: LevelData) -> AStar3D:
	## Grid graph with one-way edges, so walkers may drop down but not climb back.
	var g := AStar3D.new()
	var solid := []   # [centre, turn, half size, bottom, top] of everything to walk around
	for t in l.things:
		if t.type == "prop":
			for q in Decor.solids(t):
				var half: Vector2 = Vector2(q[1].x, q[1].z) / 2 if q[0] == "box" else Vector2.ONE * q[1] * 0.9
				var high: float = q[1].y if q[0] == "box" else (q[2] if q[0] == "cyl" else q[1])
				var turn := deg_to_rad(t.get("yaw", 0.0))
				var c: Vector3 = t.pos + Basis(Vector3.UP, turn) * q[-1]
				var foot: float = c.y - (high if q[0] == "ball" else high / 2)
				solid.append([c, turn, half + Vector2.ONE * 0.5, foot, foot + high * (2 if q[0] == "ball" else 1)])
	var free := func(p: Vector3) -> bool:
		for q in solid:
			if q[4] < p.y + 0.56 or q[3] > p.y + 1.7: continue
			var v: Vector3 = Basis(Vector3.UP, -q[1]) * (p - q[0])
			if absf(v.x) < q[2].x and absf(v.z) < q[2].y: return false
		return true
	for z in l.d:
		for x in l.w:
			var s := l.sec(x, z)
			if not s.is_empty() and not s.gone and s.c - s.f >= 1.8 and free.call(Vector3(x * 2 + 1, s.f, z * 2 + 1)) and s.water - s.f < 1.0:
				g.add_point(z * l.w + x, Vector3(x * 2 + 1, s.f, z * 2 + 1), 40.0 if s.hurt > 0 else 1.0)   # around the molten floor, not through it
	for id in g.get_point_ids():
		var x := id % l.w
		var z := id / l.w
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			if not can_walk(l, g, x, z, x + o.x, z + o.y):
				continue
			if solid and not free.call((g.get_point_position(id) + g.get_point_position((z + o.y) * l.w + x + o.x)) / 2): continue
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
