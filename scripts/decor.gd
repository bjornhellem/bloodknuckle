class_name Decor
## Scenery that is more than a grid cell: what it looks like, and right next to it what you bump into.
## A level places it with thing("prop", x, z, {kind=...}).

static func solids(o: Dictionary) -> Array:
	## ["box", size, centre], ["cyl", radius, height, centre] or ["ball", radius, centre], relative to the thing.
	match o.get("kind", ""):
		"box": return [["box", o.size, Vector3(0, o.size.y / 2, 0)]]
		"plate": return [["cyl", 7.8, 0.4, Vector3(0, 0.2, 0)], ["ball", 4.0, Vector3(0, -2.1, 0)]]
		"mug": return [["cyl", 2.9, 5.6, Vector3(0, 2.8, 0)]]
		"glass": return [["cyl", 2.4, 6.4, Vector3(0, 3.2, 0)]]
		"toaster": return [["box", Vector3(9, 8, 15), Vector3(0, 4, 0)]]
		"cereal": return [["box", Vector3(0.4, 5, 16), Vector3(-4.3, 2.5, 0)], ["box", Vector3(0.4, 5, 16), Vector3(4.3, 2.5, 0)], ["box", Vector3(9, 0.4, 16), Vector3(0, 4.8, 0)]]
		"sugar": return [["box", Vector3(1.3, 1.3, 1.3), Vector3(-0.72, 0.65, 0)], ["box", Vector3(1.3, 1.3, 1.3), Vector3(0.72, 0.65, 0.1)], ["box", Vector3(1.3, 1.3, 1.3), Vector3(0.05, 1.95, 0)]]
		"shaker": return [["cyl", 1.25, 4.2, Vector3(0, 2.1, 0)]]
		"loaf": return [["box", Vector3(8, 4, 4.6), Vector3(0, 2, 0)]]
		"cheese": return [["box", Vector3(6, 3, 4), Vector3(0, 1.5, 0)]]
		"phone": return [["box", Vector3(4.6, 0.4, 9.4), Vector3(0, 0.2, 0)]]
		"shed": return [["box", Vector3(4.4, 0.16, 4.2), Vector3(0, 2.75, 0)], ["box", Vector3(4.2, 2.7, 0.16), Vector3(0, 1.35, 1.9)]] + posts()
		"tank": return [["cyl", 1.7, 3.2, Vector3(0, 4.2, 0)], ["cyl", 0.35, 2.7, Vector3(0, 1.35, 0)]]
		"chimney": return [["box", Vector3(1.6, 3.0, 1.0), Vector3(0, 1.5, 0)]]
		"cooler": return [["box", Vector3(2.0, 1.45, 1.4), Vector3(0, 0.72, 0)]]
		"dish": return [["cyl", 0.3, 1.8, Vector3(0, 0.9, 0)]]
		"dovecote": return [["box", Vector3(1.8, 2.1, 1.3), Vector3(0, 1.05, 0)]]
		"clock": return [["box", Vector3(13, 80, 13), Vector3(0, -14, 0)]]
		"hoarding": return [["box", Vector3(15, 8, 0.6), Vector3(0, 6, 0)], ["box", Vector3(5, 70, 4), Vector3(0, -33, 0)]]
	return []

static func posts() -> Array:
	var out := []
	for x in [-2.0, 2.0]: out.append(["box", Vector3(0.16, 2.7, 0.16), Vector3(x, 1.35, -1.9)])
	return out

static func tex(m: String, size: float, tint := Color.WHITE) -> StandardMaterial3D:
	## A surface that keeps its scale on any shape. size: metres one picture covers.
	var k := ["tri", m, size, tint]
	if not Models.mats.has(k):
		var t := (Models.surface(m) as StandardMaterial3D).duplicate() as StandardMaterial3D
		t.uv1_triplanar = true
		t.uv1_world_triplanar = true
		t.uv1_scale = Vector3.ONE / size
		t.albedo_color = tint
		Models.mats[k] = t
	return Models.mats[k]

static func turned(n: Node3D, prof: Array, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 48) -> void:
	## Anything made on a potter's wheel: [[radius, height], ...] from the bottom up.
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		var d := Vector2(b[0] - a[0], b[1] - a[1])
		if d.length() < 0.0001: continue
		var out := Vector2(d.y, -d.x).normalized()
		for j in seg:
			var q := []
			for c in [[a, j], [b, j], [b, j + 1], [a, j + 1]]:
				var an: float = c[1] * TAU / seg
				q.append([Vector3(cos(an) * c[0][0], c[0][1], sin(an) * c[0][0]), Vector3(cos(an) * out.x, out.y, sin(an) * out.x), Vector2(float(c[1]) / seg, c[0][1])])
			for c in [0, 2, 1, 0, 3, 2]:
				s.set_normal(q[c][1])
				s.set_uv(q[c][2])
				s.add_vertex(q[c][0])
	s.index()   # like the built-in shapes, or merging the two loses one of them
	s.generate_tangents()
	Models.add(n, s.commit(), pos, m, rot)

static func words(n: Node3D, s: String, pos: Vector3, size: float, c: Color, rot := Vector3.ZERO, wide := 0.0) -> void:
	var l := Label3D.new()
	l.text = s
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size / 96.0
	l.modulate = c
	l.position = pos
	l.rotation_degrees = rot
	l.double_sided = false
	if wide > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.width = wide / l.pixel_size
	n.add_child(l)

static func build(n: Node3D, o: Dictionary) -> void:
	var box := Models.box
	var cyl := Models.cyl
	var mat := Models.mat
	var steel: Material = mat.call(Color(0.55, 0.57, 0.6), 0.9, 0.22)
	var dark: Material = mat.call(Color(0.05, 0.05, 0.06), 0.2, 0.45)
	var china: Material = mat.call(Color(0.86, 0.84, 0.78), 0.0, 0.18)
	match o.kind:
		"box":
			box.call(n, o.size, Vector3(0, o.size.y / 2, 0), tex(o.tex, 3.0))
		"plate":
			turned(n, [[0, 0.0], [5.0, 0.0], [7.8, 0.3], [7.85, 0.38], [7.7, 0.42], [5.3, 0.3], [5.0, 0.36], [0, 0.36]], china)
			turned(n, [[6.6, 0.385], [6.8, 0.4], [7.05, 0.42]], mat.call(Color(0.1, 0.2, 0.6), 0, 0.2))
			var white: Material = mat.call(Color(0.95, 0.93, 0.86), 0, 0.3)
			for q in [[0, 0, 4.3], [2.4, 1.2, 2.6], [-1.8, 2.3, 2.4], [-2.2, -1.6, 2.5], [1.2, -2.6, 2.2]]:
				turned(n, [[q[2], 0.36], [q[2] * 0.97, 0.45], [q[2] * 0.8, 0.5], [0, 0.52]], white, Vector3(q[0], 0, q[1]))
			var yolk := SphereMesh.new()
			yolk.radius = 4.0
			yolk.height = 8.0
			yolk.radial_segments = 48
			yolk.rings = 32
			Models.add(n, yolk, Vector3(0, -2.1, 0), mat.call(Color(1, 0.5, 0.02), 0, 0.12, 0.12))
			for s in [-1, 1]:   # bacon
				for i in 12:
					var c: Material = mat.call(Color(0.42, 0.08, 0.04) if i % 3 else Color(0.85, 0.6, 0.42), 0, 0.35)
					box.call(n, Vector3(0.62, 0.12, 1.5), Vector3(-3.4 + i * 0.6, 0.5 + sin(i * 1.3) * 0.1, 5.9 * s), c, Vector3(0, 0, cos(i * 1.3) * 14))
		"mug":
			var red: Material = mat.call(Color(0.6, 0.06, 0.05), 0, 0.15)
			turned(n, [[0, 0], [2.6, 0], [2.85, 0.2], [2.9, 0.6], [2.9, 5.5], [2.82, 5.62], [2.7, 5.5], [2.65, 5.25]], red)
			turned(n, [[2.75, 5.3], [0, 5.3]], mat.call(Color(0.12, 0.05, 0.02), 0, 0.05))
			turned(n, [[2.75, 5.5], [0, 5.5]], mat.call(Color(0.3, 0.16, 0.07, 0.35), 0, 0.05))
			var t := TorusMesh.new()
			t.inner_radius = 1.0
			t.outer_radius = 1.65
			Models.add(n, t, Vector3(3.0, 2.9, 0), red, Vector3(90, 0, 0))
			words(n, "WORLD'S BEST\nLANDLORD", Vector3(0, 3.0, -2.93), 0.62, Color(0.95, 0.9, 0.8), Vector3(0, 180, 0))
			words(n, "WORLD'S BEST\nLANDLORD", Vector3(0, 3.0, 2.93), 0.62, Color(0.95, 0.9, 0.8))
		"glass":
			turned(n, [[0, 0.3], [2.1, 0.3], [2.25, 4.9], [0, 4.9]], mat.call(Color(0.93, 0.92, 0.88), 0, 0.2))
			turned(n, [[0, 0], [2.2, 0], [2.4, 6.4], [2.28, 6.4], [2.1, 0.4]], mat.call(Color(0.7, 0.85, 0.95, 0.22), 0.1, 0.03))
		"milk":
			for i in 7:
				var a := i * 0.9
				var r: float = o.r * (0.62 if i else 0.8)
				turned(n, [[r, 0.01], [r * 0.985, 0.05], [0, 0.06 + i * 0.002]], mat.call(Color(0.92, 0.91, 0.87), 0, 0.06), Vector3(cos(a), 0, sin(a)) * (o.r * 0.38 if i else 0.0))
		"toaster":
			var red: Material = mat.call(Color(0.13, 0.42, 0.42), 0.3, 0.18)
			box.call(n, Vector3(8.6, 6.6, 14.6), Vector3(0, 4.3, 0), red)
			for x in [-1, 1]:
				cyl.call(n, 0.5, 14.6, Vector3(4.0 * x, 7.5, 0), steel, Vector3(90, 0, 0))
				box.call(n, Vector3(0.3, 0.5, 14.8), Vector3(4.35 * x, 1.6, 0), steel)
			box.call(n, Vector3(8.0, 0.4, 14.6), Vector3(0, 7.79, 0), steel)
			box.call(n, Vector3(9, 1.0, 15), Vector3(0, 0.5, 0), dark)
			for x in [-1.8, 1.8]:
				box.call(n, Vector3(1.7, 0.06, 11), Vector3(x, 7.98, 0), mat.call(Color(1, 0.25, 0.04), 0, 0.5, 1.6))
				for z in 9: box.call(n, Vector3(1.8, 0.05, 0.14), Vector3(x, 8.0, -4.8 + z * 1.2), dark)
			box.call(n, Vector3(1.6, 0.5, 0.9), Vector3(0, 5.0, -7.7), dark)
			box.call(n, Vector3(0.4, 4.2, 0.1), Vector3(0, 4.3, -7.32), dark)
			for x in [-2.6, 2.6]: cyl.call(n, 0.7, 0.5, Vector3(x, 2.3, -7.5), dark, Vector3(90, 0, 0))
			words(n, "EVICT-O-MATIC", Vector3(4.33, 4.6, 0), 1.5, Color(0.95, 0.9, 0.75), Vector3(0, 90, 0))
			words(n, "EVICT-O-MATIC", Vector3(-4.33, 4.6, 0), 1.5, Color(0.95, 0.9, 0.75), Vector3(0, -90, 0))
		"cereal":
			var card: Material = mat.call(Color(0.85, 0.62, 0.05), 0, 0.6)
			var inside: Material = mat.call(Color(0.42, 0.34, 0.25), 0, 0.9)
			for x in [-1, 1]:
				box.call(n, Vector3(0.2, 5, 16), Vector3(4.4 * x, 2.5, 0), card)
				box.call(n, Vector3(0.2, 4.6, 15.9), Vector3(4.2 * x, 2.5, 0), inside)
				words(n, "RENT-O's", Vector3(4.53 * x, 2.7, 0), 2.7, Color(0.65, 0.05, 0.05), Vector3(0, 90 * x, 0))
				words(n, "NOW WITH 40% LESS CEREAL", Vector3(4.53 * x, 0.9, 0), 0.75, Color(0.2, 0.08, 0.05), Vector3(0, 90 * x, 0))
			box.call(n, Vector3(9, 0.2, 16), Vector3(0, 4.9, 0), card)
			box.call(n, Vector3(8.6, 0.2, 15.9), Vector3(0, 4.7, 0), inside)
			words(n, "RENT-O's", Vector3(0, 5.03, 0), 3.4, Color(0.65, 0.05, 0.05), Vector3(-90, 90, 0))
			for s in [-1, 1]: box.call(n, Vector3(8.6, 0.12, 2.6), Vector3(0, 5.6, 9.0 * s), card, Vector3(-38 * s, 0, 0))
			for i in 26:   # what fell out
				var a := i * 2.4
				var t := TorusMesh.new()
				t.inner_radius = 0.16
				t.outer_radius = 0.46
				t.rings = 14
				t.ring_segments = 8
				Models.add(n, t, Vector3(cos(a) * (1 + i % 4), 0.16, (9 + (i * 7 % 10) * 0.55) * (1 if i % 2 else -1)), mat.call([Color(0.8, 0.5, 0.15), Color(0.75, 0.15, 0.1), Color(0.2, 0.5, 0.2)][i % 3], 0, 0.7), Vector3((i * 37) % 24, 0, 0))
		"sugar":
			var sweet: Material = mat.call(Color(0.93, 0.92, 0.9), 0, 0.85)
			for q in solids(o): box.call(n, q[1], q[2], sweet)
		"shaker":
			var pepper: bool = o.get("pepper", false)
			turned(n, [[0, 0], [1.25, 0], [1.1, 3.0], [0, 3.0]], mat.call(Color(0.08, 0.07, 0.07) if pepper else Color(0.93, 0.93, 0.93), 0, 0.5))
			turned(n, [[1.1, 3.0], [1.25, 3.05], [1.22, 3.7], [0.8, 4.15], [0, 4.25]], steel)
			for s in [-1, 1]: words(n, "PEPPER" if pepper else "SALT", Vector3(0, 1.6, 1.21 * s), 0.55, Color.WHITE if pepper else Color.BLACK, Vector3(0, 0 if s > 0 else 180, 0))
		"pad":   # a slice of toast on a spring
			var crust: Material = mat.call(Color(0.3, 0.14, 0.04), 0, 0.8)
			box.call(n, Vector3(2.7, 0.22, 2.5), Vector3(0, 0.3, 0), crust)
			box.call(n, Vector3(2.35, 0.24, 2.15), Vector3(0, 0.31, 0), mat.call(Color(0.78, 0.5, 0.2), 0, 0.85))
			turned(n, [[0.75, 0.43], [0.7, 0.5], [0, 0.52]], mat.call(Color(0.9, 0.05, 0.12), 0, 0.08, 0.7), Vector3.ZERO, Vector3.ZERO, 24)
			for i in 3:
				var t := TorusMesh.new()
				t.inner_radius = 0.72
				t.outer_radius = 0.82
				Models.add(n, t, Vector3(0, 0.05 + i * 0.08, 0), steel)
		"fan":   # stands on the kitchen floor and reaches just over the table
			cyl.call(n, 0.55, 48, Vector3(0, -23, 0), steel)
			var blue: Material = mat.call(Color(0.75, 0.78, 0.8), 0.1, 0.3)
			cyl.call(n, 1.3, 2.6, Vector3(0.9, 2, 0), blue, Vector3(0, 0, 90))
			for r in [1.4, 2.5, 3.6]:
				var t := TorusMesh.new()
				t.inner_radius = r - 0.07
				t.outer_radius = r
				Models.add(n, t, Vector3(-1.7, 2, 0), steel, Vector3(0, 0, 90))
			for i in 16: box.call(n, Vector3(0.06, 7.1, 0.06), Vector3(-1.75, 2, 0), steel, Vector3(i * 11.25, 0, 0))
			var hub := Models.pivot(n, "Blades", Vector3(-1.0, 2, 0))
			for i in 4: box.call(hub, Vector3(0.1, 2.9, 1.5), Basis(Vector3.RIGHT, i * PI / 2) * Vector3(0, 1.75, 0), mat.call(Color(0.1, 0.45, 0.5), 0.1, 0.3), Vector3(i * 90, 0, 0))
			hub.ready.connect(func(): hub.create_tween().set_loops().tween_property(hub, "rotation:x", TAU, 0.45).from(0.0))
		"loaf":
			var crust: Material = mat.call(Color(0.42, 0.2, 0.06), 0, 0.75)
			box.call(n, Vector3(6.6, 3.0, 4.4), Vector3(0.7, 1.5, 0), crust)
			cyl.call(n, 2.3, 6.6, Vector3(0.7, 2.4, 0), crust, Vector3(0, 0, 90)).scale = Vector3(0.72, 1, 1)
			for i in 2:
				box.call(n, Vector3(0.55, 3.6, 4.2), Vector3(-3.0 - i * 0.75, 1.8, 0), mat.call(Color(0.85, 0.68, 0.42), 0, 0.9), Vector3(0, 0, 6 + i * 5))
		"cheese":
			var p := PrismMesh.new()
			p.size = Vector3(4, 6, 3)
			p.left_to_right = 0.5
			box.call(n, Vector3(6, 3, 4), Vector3(0, 1.5, 0), mat.call(Color(0.95, 0.66, 0.12), 0, 0.4))
			for q in [[-1.6, 2.1, 0.5], [0.4, 1.1, 0.65], [1.9, 2.0, 0.4], [-0.5, 2.4, 0.3], [-2.3, 0.8, 0.35], [1.5, 0.6, 0.3]]:
				for s in [-1, 1]: cyl.call(n, q[2], 0.05, Vector3(q[0], q[1], 2.0 * s), mat.call(Color(0.62, 0.38, 0.04), 0, 0.6), Vector3(90, 0, 0))
		"phone":
			box.call(n, Vector3(4.6, 0.36, 9.4), Vector3(0, 0.18, 0), dark)
			box.call(n, Vector3(4.2, 0.02, 8.6), Vector3(0, 0.38, 0), mat.call(Color(0.05, 0.13, 0.25), 0, 0.08, 0.8))
			words(n, "07:04", Vector3(0, 0.41, -2.7), 1.5, Color(0.9, 0.95, 1), Vector3(-90, 0, 0))
			words(n, "LANDLORD\n14 missed calls", Vector3(0, 0.41, 0.2), 0.62, Color(1, 0.55, 0.4), Vector3(-90, 0, 0))
			words(n, "RENT DUE: YESTERDAY", Vector3(0, 0.41, 2.4), 0.42, Color(0.9, 0.95, 1), Vector3(-90, 0, 0))
		"paper":
			box.call(n, Vector3(9, 0.04, 7), Vector3(0, 0.02, 0), mat.call(Color(0.62, 0.6, 0.54), 0, 0.95))
			words(n, "THE DAILY EVICTION", Vector3(0, 0.06, -2.7), 0.85, Color(0.05, 0.05, 0.05), Vector3(-90, 0, 0))
			words(n, "RENT UP 40%", Vector3(0, 0.06, -1.1), 1.5, Color(0.05, 0.05, 0.05), Vector3(-90, 0, 0))
			for x in 3:
				for z in 8: box.call(n, Vector3(2.4, 0.01, 0.13), Vector3(-2.8 + x * 2.8, 0.045, 0.3 + z * 0.36), mat.call(Color(0.25, 0.25, 0.25), 0, 0.9))
		"fork":
			box.call(n, Vector3(0.7, 0.12, 8), Vector3(0, 0.1, 2.5), steel)
			box.call(n, Vector3(1.7, 0.12, 1.6), Vector3(0, 0.12, -2.2), steel)
			for i in 4: box.call(n, Vector3(0.22, 0.12, 3.0), Vector3(-0.74 + i * 0.49, 0.14, -4.4), steel)
		"kitchen": kitchen(n)
		"shed":
			var zinc := tex("container", 3.0)
			box.call(n, Vector3(4.6, 0.08, 4.4), Vector3(0, 2.8, 0), zinc, Vector3(2, 0, 0))
			box.call(n, Vector3(4.2, 2.7, 0.1), Vector3(0, 1.35, 1.9), zinc)
			for q in posts(): box.call(n, q[1], q[2], dark)
		"tank":
			cyl.call(n, 1.7, 3.2, Vector3(0, 4.2, 0), tex("wood", 3.0))
			cyl.call(n, 1.9, 1.1, Vector3(0, 6.3, 0), tex("rust", 3.0), Vector3.ZERO, 0.1)
			for y in [3.0, 4.2, 5.4]: cyl.call(n, 1.74, 0.08, Vector3(0, y, 0), dark)
			for i in 4: box.call(n, Vector3(0.14, 2.7, 0.14), Vector3(1.1 * (1 if i % 2 else -1), 1.35, 1.1 * (1 if i / 2 else -1)), dark)
			cyl.call(n, 0.35, 2.7, Vector3(0, 1.35, 0), dark)
		"chimney":
			box.call(n, Vector3(1.6, 3.0, 1.0), Vector3(0, 1.5, 0), tex("brick", 3.0))
			for x in [-0.4, 0.4]: cyl.call(n, 0.24, 0.7, Vector3(x, 3.3, 0), mat.call(Color(0.5, 0.2, 0.1), 0, 0.8))
		"cooler":
			box.call(n, Vector3(2.0, 1.4, 1.4), Vector3(0, 0.72, 0), mat.call(Color(0.5, 0.52, 0.52), 0.4, 0.5))
			cyl.call(n, 0.55, 0.06, Vector3(0, 1.44, 0), dark)
			for i in 7: box.call(n, Vector3(1.7, 0.05, 1.44), Vector3(0, 0.3 + i * 0.15, 0), dark)
		"dish":
			cyl.call(n, 0.3, 1.8, Vector3(0, 0.9, 0), dark, Vector3.ZERO, 0.12)
			turned(n, [[0, 0], [0.8, 0.12], [1.5, 0.55], [1.5, 0.5], [0.8, 0.05], [0, -0.06]], china, Vector3(0, 1.9, 0), Vector3(50, 0, 0), 28)
		"dovecote":
			box.call(n, Vector3(1.8, 1.9, 1.3), Vector3(0, 1.05, 0), tex("wood", 3.0))
			box.call(n, Vector3(2.1, 0.1, 1.7), Vector3(0, 2.1, 0), dark, Vector3(8, 0, 0))
			for i in 6: cyl.call(n, 0.17, 0.04, Vector3(-0.55 + (i % 3) * 0.55, 0.8 + (i / 3) * 0.6, -0.66), dark, Vector3(90, 0, 0))
		"mast":
			for i in 3: box.call(n, Vector3(0.08, 14, 0.08), Vector3(cos(i * TAU / 3) * 0.35, 7, sin(i * TAU / 3) * 0.35), steel)
			for i in 14: box.call(n, Vector3(0.7, 0.05, 0.05), Vector3(0, 0.5 + i, 0), steel, Vector3(0, i * 60, 0))
			Models.ball(n, 0.16, Vector3(0, 14.2, 0), mat.call(Color(1, 0.05, 0.03), 0, 0.4, 8.0))
		"facade":   # rows of windows on the sides of a building, going down into the fog
			var rng := RandomNumberGenerator.new()
			rng.seed = o.seed
			for side in 4:
				var wide: float = o.size.x if side % 2 == 0 else o.size.y
				var deep: float = o.size.y if side % 2 == 0 else o.size.x
				var b := Basis(Vector3.UP, side * PI / 2)
				var cols := int(wide / 2.6)
				for row in 7:
					for i in cols:
						var lit := rng.randf()
						var glass: Material = mat.call(Color(0.03, 0.04, 0.07), 0.6, 0.1)
						if lit < 0.16: glass = mat.call(Color(1, 0.72, 0.35), 0, 0.5, 1.4)
						box.call(n, Vector3(1.3, 1.9, 0.12), b * Vector3((i - (cols - 1) / 2.0) * 2.6, -2.6 - row * 3.6, deep / 2), glass, Vector3(0, side * 90, 0))
		"clock":
			var stone := tex("stone", 4.0)
			box.call(n, Vector3(13, 80, 13), Vector3(0, -14, 0), stone)
			for y in [-4.0, 8.0, 25.0]: box.call(n, Vector3(13.8, 0.7, 13.8), Vector3(0, y, 0), stone)
			cyl.call(n, 9.4, 11, Vector3(0, 31.5, 0), tex("rust", 4.0, Color(0.5, 0.8, 0.7)), Vector3(0, 45, 0), 0.1)
			for i in 4:
				var b := Basis(Vector3.UP, i * PI / 2)
				var turn := Vector3(90, 0, 0)
				var f := Node3D.new()
				f.rotation.y = i * PI / 2
				n.add_child(f)
				cyl.call(f, 4.7, 0.3, Vector3(0, 16.5, 6.6), dark, turn)
				cyl.call(f, 4.3, 0.3, Vector3(0, 16.5, 6.7), mat.call(Color(1, 0.86, 0.6), 0, 0.5, 1.3), turn)
				for h in 12: box.call(f, Vector3(0.2, 0.9, 0.1), Vector3(sin(h * TAU / 12) * 3.6, 16.5 + cos(h * TAU / 12) * 3.6, 6.9), dark, Vector3(0, 0, -h * 30))
				box.call(f, Vector3(0.3, 3.4, 0.1), Vector3(sin(-0.35) * 1.5, 16.5 + cos(-0.35) * 1.5, 6.92), dark, Vector3(0, 0, 20))
				box.call(f, Vector3(0.4, 2.4, 0.1), Vector3(sin(-0.7) * 1.0, 16.5 + cos(-0.7) * 1.0, 6.92), dark, Vector3(0, 0, 40))
				words(f, "TIME TO PAY", Vector3(0, 10.2, 6.6), 1.5, Color(1.6, 0.4, 0.2))
		"hoarding":
			box.call(n, Vector3(5, 70, 4), Vector3(0, -33, 0), tex("brick", 3.0))
			box.call(n, Vector3(15, 8, 0.4), Vector3(0, 6, 0), dark)
			for s in [-1, 1]:
				box.call(n, Vector3(14.4, 7.4, 0.05), Vector3(0, 6, 0.23 * s), mat.call(Color(o.col), 0, 0.6, 0.35))
				words(n, o.text, Vector3(0, 6, 0.29 * s), o.get("letters", 1.9), Color(0.98, 0.95, 0.85), Vector3(0, 0 if s > 0 else 180, 0), 14.0)

static func kitchen(n: Node3D) -> void:
	## The room around the table. You are three centimetres tall; the floor is 45 metres down.
	var box := Models.box
	var mat := Models.mat
	var wall: Material = mat.call(Color(0.72, 0.6, 0.36), 0, 0.9)
	var wood := tex("wood", 40.0)
	var white: Material = mat.call(Color(0.8, 0.8, 0.76), 0, 0.4)
	var teal: Material = mat.call(Color(0.12, 0.36, 0.36), 0, 0.45)
	var steel: Material = mat.call(Color(0.55, 0.57, 0.6), 0.8, 0.3)
	box.call(n, Vector3(250, 1, 220), Vector3(0, -45.5, 0), tex("marble", 60.0, Color(0.9, 0.85, 0.8)))
	box.call(n, Vector3(250, 1, 220), Vector3(0, 85, 0), white)
	for s in [-1, 1]:
		box.call(n, Vector3(250, 131, 1), Vector3(0, 20, 110 * s), wall)
		box.call(n, Vector3(1, 131, 220), Vector3(125 * s, 20, 0), wall)
	box.call(n, Vector3(250, 32, 0.6), Vector3(0, 14, -109.4), tex("tile", 26.0, Color(1.3, 1.3, 1.2)))
	for s in [-1, 1]: box.call(n, Vector3(248, 5, 2), Vector3(0, -42.5, 109 * s), white)
	# The window behind the sink, morning outside
	box.call(n, Vector3(92, 62, 1.5), Vector3(0, 40, -109), white)
	for x in [-1, 1]: box.call(n, Vector3(41, 54, 1), Vector3(22 * x, 40, -108), mat.call(Color(0.75, 0.88, 1), 0, 0.5, 1.9))
	box.call(n, Vector3(96, 3, 9), Vector3(0, 8, -105), white)
	for i in 3:
		Models.cyl(n, 5, 9, Vector3(-28 + i * 27, 14, -105), mat.call(Color(0.6, 0.26, 0.12), 0, 0.8), Vector3.ZERO, 6.5)
		for k in 7: box.call(n, Vector3(1.6, 16, 0.3), Vector3(-28 + i * 27 + cos(k * 2.4) * 3, 25, -105 + sin(k * 2.4) * 3), mat.call(Color(0.1, 0.35, 0.1), 0, 0.6), Vector3(sin(k * 2.4) * 25, k * 50, -cos(k * 2.4) * 25))
	# Counter, cupboards, stove
	box.call(n, Vector3(250, 42, 32), Vector3(0, -24, -94), teal)
	box.call(n, Vector3(250, 3, 35), Vector3(0, -2.5, -93), tex("marble", 45.0))
	for i in 7:
		box.call(n, Vector3(31, 34, 1), Vector3(-105 + i * 35, -24, -77.5), teal)
		box.call(n, Vector3(10, 1.2, 1.5), Vector3(-105 + i * 35, -11, -76.5), steel)
	for x in [-1, 1]:
		box.call(n, Vector3(66, 46, 22), Vector3(88 * x, 50, -98), teal)
		for k in [-1, 1]: box.call(n, Vector3(1.2, 9, 1.5), Vector3(88 * x + 4 * k, 34, -86.5), steel)
	# The fridge, with the usual paperwork
	box.call(n, Vector3(42, 112, 60), Vector3(-104, 11, 20), white)
	box.call(n, Vector3(1, 0.8, 60), Vector3(-83, 30, 20), mat.call(Color(0.1, 0.1, 0.1)))
	for y in [22, 42]: box.call(n, Vector3(2, 14, 1.6), Vector3(-81.5, y, 44), steel)
	box.call(n, Vector3(0.3, 17, 13), Vector3(-82.7, 12, 12), mat.call(Color(0.9, 0.88, 0.8), 0, 0.9))
	words(n, "FINAL\nNOTICE", Vector3(-82.4, 13, 12), 4.2, Color(0.75, 0.05, 0.05), Vector3(0, 90, 0))
	# A door left open a crack, a clock, chairs pushed back from the table
	box.call(n, Vector3(1.5, 104, 48), Vector3(124, 7, 40), wood)
	Models.ball(n, 2.2, Vector3(121, 2, 22), mat.call(Color(0.8, 0.6, 0.2), 0.9, 0.2))
	Models.cyl(n, 13, 2, Vector3(123, 50, -40), white, Vector3(0, 0, 90))
	box.call(n, Vector3(2.4, 9, 0.9), Vector3(121.8, 53, -40), mat.call(Color(0.05, 0.05, 0.05)))
	box.call(n, Vector3(2.4, 0.9, 7), Vector3(121.8, 50, -43), mat.call(Color(0.05, 0.05, 0.05)))
	for c in [[-56, 0, 90], [58, 6, -90], [-18, 52, 0], [30, -46, 180]]:
		var p := Node3D.new()
		p.position = Vector3(c[0], 0, c[1])
		p.rotation_degrees.y = c[2]
		n.add_child(p)
		box.call(p, Vector3(26, 2.5, 24), Vector3(0, -18, 3), wood)
		for x in [-1, 1]:
			box.call(p, Vector3(2.4, 64, 2.4), Vector3(11.5 * x, -13, 14), wood)
			box.call(p, Vector3(2.4, 26, 2.4), Vector3(11.5 * x, -32, -7), wood)
		for y in [2, 9, 16]: box.call(p, Vector3(22, 4, 1.4), Vector3(0, y, 14), wood)
		Models.merge(p)
	for x in [-1, 1]:   # our own table's legs
		for z in [-1, 1]: box.call(n, Vector3(4, 44, 4), Vector3(33 * x, -23.5, 19 * z), wood)
	# The lamp above the table
	Models.cyl(n, 0.4, 40, Vector3(0, 65, 0), mat.call(Color(0.05, 0.05, 0.05)))
	Models.cyl(n, 13, 9, Vector3(0, 42, 0), mat.call(Color(0.75, 0.2, 0.08), 0.2, 0.4), Vector3.ZERO, 3)
	Models.ball(n, 5, Vector3(0, 37.5, 0), mat.call(Color(1, 0.85, 0.6), 0, 0.5, 2.5))

static func zip(n: Node3D) -> void:
	var dark := Models.mat(Color(0.06, 0.06, 0.07), 0.4, 0.5)
	Models.cyl(n, 0.09, 3.2, Vector3(0, 1.6, 0), dark)
	Models.box(n, Vector3(0.5, 0.7, 0.3), Vector3(0, 1.25, 0), Models.surface("caution"))
	Models.box(n, Vector3(0.7, 0.07, 0.07), Vector3(0, 2.3, 0), Models.mat(Color(0.8, 0.5, 0.05), 0.4, 0.4))
	Models.ball(n, 0.11, Vector3(0, 3.3, 0), Models.mat(Color(0.2, 1, 0.35), 0, 0.4, 5.0))
	Models.text3(n, "ZIP LINE [E]", Vector3(0, 1.85, 0.2), Color(0.4, 1, 0.5))
	Models.light(n, Color(0.3, 1, 0.45), 1.0, 5).position = Vector3(0, 3.0, 0)
