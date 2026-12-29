extends RefCounted
## Modelling kit used by bake_models.gd. Soft shapes are blended distance fields turned into a
## mesh with surface nets; hard shapes are bevelled boxes, lathes and tubes with worn edges.
## Output meshes carry: COLOR.rgb albedo, COLOR.a occlusion, UV+UV2.x bind position for texturing.
const HIPS := 0; const CHEST := 1; const HEAD := 2
const ARM_R := 3; const FORE_R := 4; const HAND_R := 5
const ARM_L := 6; const FORE_L := 7; const HAND_L := 8
const THIGH_R := 9; const SHIN_R := 10; const FOOT_R := 11
const THIGH_L := 12; const SHIN_L := 13; const FOOT_L := 14

var skinned := true
var layers: Array = []
var cur: Dictionary
var occ: Array = []           # everything that casts occlusion
var surf := {}                # material -> arrays
var noise := FastNoiseLite.new()

func _init(p_skinned := true) -> void:
	skinned = p_skinned
	noise.frequency = 9.0
	noise.fractal_octaves = 3

# --- Soft shapes -----------------------------------------------------------
func layer(mat: String, vox: float, k: float, bump := 0.0, freq := 9.0) -> void:
	cur = {mat=mat, vox=vox, k=k, bump=bump, freq=freq, add=[], cut=[]}
	layers.append(cur)

func cone(bone: int, a: Vector3, b: Vector3, ra: float, rb: float, col: Color) -> void:
	put([0, bone, a, b, ra, rb, col, (a + b) / 2, a.distance_to(b) / 2 + maxf(ra, rb)])

func ell(bone: int, c: Vector3, r: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	put([1, bone, c, r, Basis.from_euler(rot * PI / 180).inverse(), 0, col, c, maxf(r.x, maxf(r.y, r.z))])

func slab(bone: int, c: Vector3, half: Vector3, rnd: float, col: Color, rot := Vector3.ZERO) -> void:
	put([2, bone, c, half, Basis.from_euler(rot * PI / 180).inverse(), rnd, col, c, half.length()])

func put(p: Array) -> void:
	cur.add.append(p)
	occ.append(p)

func carve(c: Vector3, r: Vector3, rot := Vector3.ZERO) -> void:
	cur.cut.append([1, 0, c, r, Basis.from_euler(rot * PI / 180).inverse(), 0, Color.BLACK, c, maxf(r.x, maxf(r.y, r.z))])

static func dist(p: Array, q: Vector3) -> float:
	match p[0]:
		0:
			var ab: Vector3 = p[3] - p[2]
			var t := clampf((q - p[2]).dot(ab) / maxf(ab.length_squared(), 1e-9), 0, 1)
			return q.distance_to(p[2] + ab * t) - lerpf(p[4], p[5], t)
		1:
			var l: Vector3 = p[4] * (q - p[2])
			var r: Vector3 = p[3]
			var k0 := (l / r).length()
			var k1 := (l / (r * r)).length()
			return k0 * (k0 - 1.0) / k1 if k1 > 1e-6 else -minf(r.x, minf(r.y, r.z))
		_:
			var l: Vector3 = (p[4] * (q - p[2])).abs() - p[3] + Vector3.ONE * p[5]
			return l.max(Vector3.ZERO).length() + minf(maxf(l.x, maxf(l.y, l.z)), 0) - p[5]
	return 0.0

func field(l: Dictionary, q: Vector3) -> float:
	var d := 1e3
	var k: float = l.k
	for p in l.add:
		if q.distance_to(p[7]) - p[8] > minf(d, 1.0) + k:
			continue
		var e := dist(p, q)
		var h := maxf(k - absf(d - e), 0) / k
		d = minf(d, e) - h * h * k * 0.25
	for p in l.cut:
		var e := -dist(p, q)
		var kk := k * 0.5
		var h := maxf(kk - absf(d - e), 0) / kk
		d = maxf(d, e) + h * h * kk * 0.25
	if l.bump > 0 and absf(d) < 0.06:
		d += noise.get_noise_3dv(q * l.freq / 9.0) * l.bump
	return d

func ao(q: Vector3, n: Vector3) -> float:
	var o := 0.0
	for s in [0.025, 0.06, 0.13]:
		var at: Vector3 = q + n * s
		var d: float = s
		for p in occ:
			if at.distance_to(p[7]) - p[8] < d:
				d = minf(d, dist(p, at))
		o += clampf((s - d) / s, 0, 1) * 0.36
	return clampf(1.0 - o, 0.18, 1.0)

func out(mat: String) -> Dictionary:
	if not surf.has(mat):
		surf[mat] = {v=PackedVector3Array(), n=PackedVector3Array(), c=PackedColorArray(), u=PackedVector2Array(), w=PackedVector2Array(), b=PackedInt32Array(), bw=PackedFloat32Array(), i=PackedInt32Array()}
	return surf[mat]

func vert(o: Dictionary, p: Vector3, n: Vector3, c: Color, bones: Array, wts: Array) -> int:
	o.v.append(p)
	o.n.append(n)
	o.c.append(c if dry or blood.is_empty() else stain(p, c))
	o.u.append(Vector2(p.x, p.y))
	o.w.append(Vector2(p.z, 0))
	if skinned:
		for j in 4:
			o.b.append(bones[j] if j < bones.size() else 0)
			o.bw.append(wts[j] if j < wts.size() else 0.0)
	return o.v.size() - 1

func polygonise(l: Dictionary) -> void:
	var lo := Vector3.ONE * 1e3
	var hi := -lo
	for p in l.add:
		lo = lo.min(p[7] - Vector3.ONE * p[8])
		hi = hi.max(p[7] + Vector3.ONE * p[8])
	var s: float = l.vox
	lo -= Vector3.ONE * s * 2
	hi += Vector3.ONE * s * 2
	var nx := int((hi.x - lo.x) / s) + 2
	var ny := int((hi.y - lo.y) / s) + 2
	var nz := int((hi.z - lo.z) / s) + 2
	var g := PackedFloat32Array()
	g.resize(nx * ny * nz)
	g.fill(1.0)
	# Sample blocks of 4 first and skip those far from any surface.
	var skip := s * 7.5
	for bz in range(0, nz, 4):
		for by in range(0, ny, 4):
			for bx in range(0, nx, 4):
				var c := field(l, lo + Vector3(bx + 1.5, by + 1.5, bz + 1.5) * s)
				var far: bool = absf(c) > skip + l.k * 0.3
				for z in range(bz, mini(bz + 4, nz)):
					for y in range(by, mini(by + 4, ny)):
						for x in range(bx, mini(bx + 4, nx)):
							g[(z * ny + y) * nx + x] = c if far else field(l, lo + Vector3(x, y, z) * s)
	var o := out(l.mat)
	var idx := {}
	var corner := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for z in nz - 1:
		for y in ny - 1:
			for x in nx - 1:
				var i := (z * ny + y) * nx + x
				var v := [g[i], g[i + 1], g[i + nx], g[i + nx + 1], g[i + nx * ny], g[i + nx * ny + 1], g[i + nx * ny + nx], g[i + nx * ny + nx + 1]]
				var m := 0
				for j in 8:
					if v[j] < 0: m += 1
				if m == 0 or m == 8:
					continue
				var sum := Vector3.ZERO
				var cnt := 0
				for e in edges:
					var a: float = v[e[0]]
					var b: float = v[e[1]]
					if (a < 0) != (b < 0):
						sum += Vector3(corner[e[0]]).lerp(Vector3(corner[e[1]]), a / (a - b))
						cnt += 1
				var p := lo + (Vector3(x, y, z) + sum / cnt) * s
				var h := s * 0.4
				var n := Vector3(field(l, p + Vector3(h, 0, 0)) - field(l, p - Vector3(h, 0, 0)), field(l, p + Vector3(0, h, 0)) - field(l, p - Vector3(0, h, 0)), field(l, p + Vector3(0, 0, h)) - field(l, p - Vector3(0, 0, h))).normalized()
				# Colour and skin weights fade between neighbouring shapes.
				var col := Color(0, 0, 0)
				var cw := 0.0
				var bw := {}
				for q in l.add:
					if p.distance_to(q[7]) - q[8] > 0.12: continue
					var d := maxf(dist(q, p), 0)
					var w := exp(-d / 0.008)
					col += q[6] * w
					cw += w
					var ww := exp(-d / 0.028)
					bw[q[1]] = bw.get(q[1], 0.0) + ww
				col = col / maxf(cw, 1e-9)
				var ks := bw.keys()
				ks.sort_custom(func(a, b): return bw[a] > bw[b])
				ks = ks.slice(0, 4)
				var tot := 0.0
				for k in ks: tot += bw[k]
				col = col.srgb_to_linear()
				col.a = ao(p, n)
				idx[i] = vert(o, p, n, col, ks, ks.map(func(k): return bw[k] / tot))
	for z in range(1, nz - 1):
		for y in range(1, ny - 1):
			for x in range(1, nx - 1):
				var i := (z * ny + y) * nx + x
				var inside := g[i] < 0
				for ax in 3:
					var st: int = [1, nx, nx * ny][ax]
					if inside == (g[i + st] < 0):
						continue
					var u: int = [nx, nx * ny, 1][ax]
					var w: int = [nx * ny, 1, nx][ax]
					var q := [idx.get(i - u - w, -1), idx.get(i - w, -1), idx.get(i, -1), idx.get(i - u, -1)]
					if -1 in q: continue
					o.i.append_array([q[0], q[2], q[1], q[0], q[3], q[2]] if inside else [q[0], q[1], q[2], q[0], q[2], q[3]])

# --- Hard shapes -----------------------------------------------------------
var hard: Array = []   # queued so occlusion sees everything first

func xf(pos: Vector3, rot: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * PI / 180), pos)

func plate(bone: int, mat: String, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO, bev := 0.008, taper := Vector2.ONE) -> void:
	## Bevelled box. taper scales the -Z end, for wedge shapes.
	occ.append([2, bone, pos, size / 2, Basis.from_euler(rot * PI / 180).inverse(), 0.0, col, pos, size.length() / 2])
	hard.append(func():
		var h := size / 2
		bev = minf(bev, minf(h.x, minf(h.y, h.z)) * 0.9)
		var t := xf(pos, rot)
		var P := func(sx: int, sy: int, sz: int, ax: int) -> Vector3:
			var v := Vector3(sx * (h.x - (0.0 if ax == 0 else bev)), sy * (h.y - (0.0 if ax == 1 else bev)), sz * (h.z - (0.0 if ax == 2 else bev)))
			if sz < 0: v *= Vector3(taper.x, taper.y, 1)
			return t * v
		var worn := col.lightened(0.28)
		for s in [-1, 1]:
			face(bone, mat, [P.call(s, -1, -1, 0), P.call(s, 1, -1, 0), P.call(s, 1, 1, 0), P.call(s, -1, 1, 0)], t.basis.x * s, col)
			face(bone, mat, [P.call(-1, s, -1, 1), P.call(1, s, -1, 1), P.call(1, s, 1, 1), P.call(-1, s, 1, 1)], t.basis.y * s, col)
			face(bone, mat, [P.call(-1, -1, s, 2), P.call(1, -1, s, 2), P.call(1, 1, s, 2), P.call(-1, 1, s, 2)], t.basis.z * s, col)
			for r in [-1, 1]:
				face(bone, mat, [P.call(s, r, -1, 0), P.call(s, r, 1, 0), P.call(s, r, 1, 1), P.call(s, r, -1, 1)], t.basis * Vector3(s, r, 0), worn)
				face(bone, mat, [P.call(s, -1, r, 0), P.call(s, 1, r, 0), P.call(s, 1, r, 2), P.call(s, -1, r, 2)], t.basis * Vector3(s, 0, r), worn)
				face(bone, mat, [P.call(-1, s, r, 1), P.call(1, s, r, 1), P.call(1, s, r, 2), P.call(-1, s, r, 2)], t.basis * Vector3(0, s, r), worn)
				for q in [-1, 1]:
					face(bone, mat, [P.call(s, r, q, 0), P.call(s, r, q, 1), P.call(s, r, q, 2)], t.basis * Vector3(s, r, q), worn))

func face(bone: int, mat: String, p: Array, dir: Vector3, col: Color) -> void:
	var o := out(mat)
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if n.length() < 1e-12: return
	n = n.normalized()
	var flip := n.dot(dir) > 0   # Godot: clockwise is front
	if not flip: n = -n
	var base := -1
	for v in p:
		var c := col.srgb_to_linear()
		c.a = ao(v, n)
		var k := vert(o, v, n, c, [bone], [1.0])
		if base < 0: base = k
	for j in range(1, p.size() - 1):
		o.i.append_array([base, base + j + 1, base + j] if flip else [base, base + j, base + j + 1])

func shard(bone: int, mat: String, pts: Array, pos: Vector3, rot: Vector3, col: Color, deep := 0.03, peak := Vector2.ZERO, curve := 0.0, mir := 1, rim := 0.8) -> void:
	## Faceted armour plate facing its own -Z: the outline pts, a steel edge and flat faces rising to a peak.
	## curve bends the sides back round the body; mir = -1 makes the left-hand one.
	var t := xf(pos, rot)
	var hw := 0.0
	var hh := 0.0
	for q: Vector2 in pts:
		hw = maxf(hw, absf(q.x)); hh = maxf(hh, absf(q.y))
	occ.append([2, bone, pos, Vector3(hw * 0.85, hh * 0.85, deep * 0.5), Basis.from_euler(rot * PI / 180).inverse(), 0.0, col, pos, hw + hh])
	hard.append(func():
		dry = true   # big flat faces smear the splashes
		var at := func(q: Vector2, z: float) -> Vector3: return t * Vector3(q.x * mir, q.y, z + curve * q.x * q.x)
		var n := pts.size()
		var top: Vector3 = at.call(peak, -deep)
		for i in n:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			var a2 := peak + (a - peak) * rim
			var b2 := peak + (b - peak) * rim
			var away := t.basis * Vector3((a.x + b.x) * mir, a.y + b.y, 0).normalized()
			var front := -t.basis.z
			var edge := Color(0.42, 0.41, 0.4)
			for q in [[a, b, 0.016, 0.016, a, b, 0.0, 0.0, away], [a, b, 0.0, 0.0, a2, b2, -deep * 0.55, -deep * 0.55, front]]:
				var p1: Vector3 = at.call(q[0], q[2]); var p2: Vector3 = at.call(q[1], q[3])
				var p3: Vector3 = at.call(q[5], q[7]); var p4: Vector3 = at.call(q[4], q[6])
				face(bone, "metal", [p1, p2, p3], q[8], edge)
				face(bone, "metal", [p1, p3, p4], q[8], edge)
			# two steps up to the peak, so the shading and the blood have something to hold on to
			var a3 := peak + (a - peak) * rim * 0.5
			var b3 := peak + (b - peak) * rim * 0.5
			var za := -deep * 0.8
			var m1: Vector3 = at.call(a2, -deep * 0.55); var m2: Vector3 = at.call(b2, -deep * 0.55)
			var m3: Vector3 = at.call(b3, za); var m4: Vector3 = at.call(a3, za)
			face(bone, mat, [m1, m2, m3], front, col)
			face(bone, mat, [m1, m3, m4], front, col)
			face(bone, mat, [m4, m3, top], front, col)
		dry = false)

var dry := false

var blood: Array = []   # [centre, radius]: vertices near it are splashed with blood
func stain(p: Vector3, c: Color) -> Color:
	for b in blood:
		var d: float = p.distance_to(b[0]) / b[1]
		if d < 1.0 and noise.get_noise_3dv(p * 5.0) * 1.6 > d * 0.9 - 0.45:
			c = Color(0.16, 0.004, 0.006, c.a)
	return c

func lathe(bone: int, mat: String, prof: Array, pos: Vector3, col: Color, rot := Vector3.ZERO, seg := 24, arc := 1.0) -> void:
	## prof: [radius, height] pairs, bottom to top, spun around local Y.
	var top := 0.0
	var r := 0.0
	var bot := 1e3
	for q in prof:
		top = maxf(top, q[1]); bot = minf(bot, q[1]); r = maxf(r, q[0])
	var t := xf(pos, rot)
	occ.append([0, bone, t * Vector3(0, bot + minf(r, (top - bot) / 2), 0), t * Vector3(0, top - minf(r, (top - bot) / 2), 0), r * 0.9, r * 0.9, col, t * Vector3(0, (top + bot) / 2, 0), (top - bot) / 2 + r])
	hard.append(func():
		var o := out(mat)
		for j in prof.size() - 1:
			var a := Vector2(prof[j][0], prof[j][1])
			var b := Vector2(prof[j + 1][0], prof[j + 1][1])
			var d := b - a
			if d.length() < 1e-6: continue
			var nn := Vector2(d.y, -d.x).normalized()
			var c := col.lightened(0.25) if d.length() < 0.012 and mat != "glow" else col   # short segments are edges: worn
			if prof[j].size() > 2: c = prof[j][2]
			var first: int = o.v.size()
			for i in seg + 1:
				var an := i * TAU * arc / seg
				var dir := Vector3(cos(an), 0, sin(an))
				for q in [a, b]:
					var p: Vector3 = t * (dir * q.x + Vector3(0, q.y, 0))
					var n := (t.basis * (dir * nn.x + Vector3(0, nn.y, 0))).normalized()
					var cc := c.srgb_to_linear()
					cc.a = ao(p, n) if i % 3 == 0 or i == seg else o.c[o.c.size() - 2].a
					vert(o, p, n, cc, [bone], [1.0])
			for i in seg:
				var k: int = first + i * 2
				o.i.append_array([k, k + 2, k + 1, k + 2, k + 3, k + 1]))

func rod(bone: int, mat: String, a: Vector3, b: Vector3, r: float, col: Color, seg := 14, bev := 0.004) -> void:
	var d := b - a
	var q := Quaternion(Vector3.UP, d.normalized()) if absf(d.normalized().y) < 0.9999 else (Quaternion.IDENTITY if d.y > 0 else Quaternion(Vector3.RIGHT, PI))
	var h := d.length()
	bev = minf(bev, r * 0.6)
	lathe(bone, mat, [[0, 0], [r - bev, 0], [r, bev], [r, h - bev], [r - bev, h], [0, h]], a, col, Basis(q).get_euler() * 180 / PI, seg)

func hose(bone: int, mat: String, pts: Array, r: float, col: Color, ribs := false) -> void:
	## Smooth tube through the points; ribs gives corrugated cable.
	var path: Array = []
	for i in pts.size() - 1:
		for j in 8:
			path.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], j / 8.0))
	path.append(pts[-1])
	hard.append(func():
		var o := out(mat)
		var first: int = o.v.size()
		for i in path.size():
			var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			var y := d.cross(x)
			var rr := r * (0.78 if ribs and i % 2 else 1.0)
			for k in 11:
				var n := x * cos(k * TAU / 10) + y * sin(k * TAU / 10)
				var p: Vector3 = path[i] + n * rr
				var c := (col.darkened(0.4) if ribs and i % 2 else col).srgb_to_linear()
				c.a = ao(p, n) if k % 3 == 0 else o.c[-1].a
				vert(o, p, n, c, [bone], [1.0])
		for i in path.size() - 1:
			for k in 10:
				var a: int = first + i * 11 + k
				o.i.append_array([a, a + 11, a + 1, a + 11, a + 12, a + 1]))

func bolt(bone: int, pos: Vector3, dir: Vector3, r := 0.008, col := Color(0.55, 0.53, 0.5)) -> void:
	rod(bone, "metal", pos - dir * r * 0.4, pos + dir * r * 0.7, r, col, 6, r * 0.25)

func spike(bone: int, mat: String, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var d := b - a
	var q := Quaternion(Vector3.UP, d.normalized()) if absf(d.normalized().y) < 0.9999 else (Quaternion.IDENTITY if d.y > 0 else Quaternion(Vector3.RIGHT, PI))
	lathe(bone, mat, [[0, 0], [r, 0], [r * 0.8, d.length() * 0.35], [r * 0.35, d.length() * 0.8], [0.0005, d.length()]], a, col, Basis(q).get_euler() * 180 / PI, 10)

func text(bone: int, s: String, pos: Vector3, rot: Vector3, height: float, col: Color, mat := "metal") -> void:
	## Raised lettering, traced as thin plates on a 5x7 dot font.
	const F := {A="0E11111F111111", B="1E11111E11111E", C="0E11101010110E", D="1E11111111111E", E="1F10101E10101F", G="0E11101711110E", H="1111111F111111", I="0E04040404040E", K="11121418141211", L="1010101010101F", M="111B1515111111", N="11191513111111", O="0E11111111110E", P="1E11111E101010", R="1E11111E141211", S="0F10100E01011E", T="1F040404040404", U="1111111111110E", W="11111115151B11", X="11110A040A1111", Y="11110A04040404", "7"="1F010204080808", "1"="040C040404040E", "3"="1E01010E01011E"}
	var px := height / 7.0
	var t := xf(pos, rot)
	var x := -(s.length() * 6 - 1) * px / 2
	for ch in s:
		if F.has(ch):
			for r in 7:
				var bits := ("0x" + (F[ch] as String).substr(r * 2, 2)).hex_to_int()
				var c := 0
				while c < 5:
					if bits & (16 >> c):
						var e := c
						while e < 5 and bits & (16 >> e): e += 1
						var a := t * Vector3(x + c * px, (3.5 - r) * px, 0)
						var b := t * Vector3(x + e * px, (3.5 - r) * px, 0)
						var up := t.basis.y * px
						var lift := t.basis.z * 0.0012
						hard.append(func(): face(bone, mat, [a + lift, b + lift, b - up + lift, a - up + lift], t.basis.z, col))
						c = e
					else: c += 1
		x += 6 * px

static func thin(a: Array, keep: float) -> Array:
	## Fewer triangles for the same silhouette, with the unused vertices dropped.
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60, 25, [])
	var best: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var goal := best.size() * keep
	for i in im.get_surface_lod_count(0):
		var ix := im.get_surface_lod_indices(0, i)
		if absf(ix.size() - goal) < absf(best.size() - goal): best = ix
	var to := {}
	var order := PackedInt32Array()
	var idx := PackedInt32Array()
	for v in best:
		if not to.has(v):
			to[v] = order.size()
			order.append(v)
		idx.append(to[v])
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var r := []
	r.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX: continue
		var w: int = a[k].size() / n
		var o = a[k].duplicate()
		o.resize(order.size() * w)
		for i in order.size():
			for j in w: o[i * w + j] = a[k][order[i] * w + j]
		r[k] = o
	r[Mesh.ARRAY_INDEX] = idx
	return r

func mesh() -> ArrayMesh:
	for l in layers: polygonise(l)
	for f in hard: f.call()
	var m := ImporterMesh.new()
	for k in surf:
		var s: Dictionary = surf[k]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s.v
		a[Mesh.ARRAY_NORMAL] = s.n
		a[Mesh.ARRAY_COLOR] = s.c
		a[Mesh.ARRAY_TEX_UV] = s.u
		a[Mesh.ARRAY_TEX_UV2] = s.w
		a[Mesh.ARRAY_INDEX] = s.i
		if skinned:
			a[Mesh.ARRAY_BONES] = s.b
			a[Mesh.ARRAY_WEIGHTS] = s.bw
		if skinned and s.i.size() > 3000: a = thin(a, 0.4)
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, k)
	m.generate_lods(60, 25, [])   # the renderer picks a lighter version with distance
	return m.get_mesh()
