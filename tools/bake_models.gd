extends SceneTree
## Sculpts every character and weapon. godot --headless --path . -s tools/bake_models.gd [-- name...]
const K = preload("res://tools/sculpt.gd")
const SKIN := Color(0.72, 0.5, 0.38)
const BLACK := Color(0.08, 0.08, 0.09)
const STEEL := Color(0.5, 0.52, 0.55)
const GUN := Color(0.17, 0.175, 0.19)
const BRASS := Color(0.78, 0.56, 0.24)
const RUBBER := Color(0.11, 0.11, 0.115)
var done := {}
var lock := Mutex.new()

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/mdl")
	var t := Time.get_ticks_msec()
	var jobs := {player=player, scav=scav, brute=brute, foreman=foreman, drone=drone, welder=welder, suit=suit, landlord=landlord, mech=mech, mechleg=mechleg, mechshin=mechshin,
		hand_r=hand_r, hand_l=hand_l, w0=w0, w1=w1, w1_slide=w1_slide, w2=w2, w2_pump=w2_pump, w3=w3, w3_spin=w3_spin, w4=w4, w5=w5, w6=w6, w7=w7, w8=w8, w9=w9, w10=w10, w11=w11, heavy=heavy, sniper=sniper, runner=runner, jet=jet}
	var want := OS.get_cmdline_user_args()
	var names := jobs.keys().filter(func(n): return want.is_empty() or n in want)
	var g := WorkerThreadPool.add_group_task(func(i):
		var t0 := Time.get_ticks_msec()
		var s: K = jobs[names[i]].call()
		for l in s.layers: s.polygonise(l)
		for f in s.hard: f.call()
		s.layers.clear()
		s.hard.clear()
		lock.lock()
		done[names[i]] = [s, Time.get_ticks_msec() - t0]
		lock.unlock(), names.size())
	WorkerThreadPool.wait_for_group_task_completion(g)
	for n in done:
		var m: ArrayMesh = done[n][0].mesh()   # needs the main thread
		var v := 0
		for i in m.get_surface_count(): v += m.surface_get_array_len(i)
		ResourceSaver.save(m, "res://assets/mdl/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
		print("%-10s %6d vertices  %5d ms" % [n, v, done[n][1]])
	print("baked %d models in %d ms" % [done.size(), Time.get_ticks_msec() - t])
	quit()

static func m(v: Vector3, s: int) -> Vector3:
	return Vector3(v.x * s, v.y, v.z)

static func side(base_r: int, s: int) -> int:   # right-side bone -> matching bone on side s
	return base_r if s > 0 else base_r + 3

## Joint positions, shared with scripts/rig.gd. All characters stand facing -Z.
const Rig = preload("res://tools/rigdata.gd")

func limbs(k: K, r: Dictionary, sleeve: Color, trouser: Color, skin: Color, a := 1.0, l := 1.0) -> void:
	## Arms and legs with some anatomy; a and l are arm and leg thickness.
	for s in [-1, 1]:
		var sh := m(r.sh, s); var el := m(r.el, s); var ha := m(r.ha, s)
		var th := m(r.th, s); var kn := m(r.kn, s); var an := m(r.an, s)
		var A := side(K.ARM_R, s); var F := side(K.FORE_R, s); var T := side(K.THIGH_R, s); var S := side(K.SHIN_R, s)
		k.layer("skin" if sleeve == skin else "cloth", 0.013 * maxf(1, a * 0.8), 0.045 * a, 0.004, 14)
		k.ell(A, sh + Vector3(0.012 * s, -0.02, 0), Vector3(0.078, 0.09, 0.078) * a, sleeve)
		k.cone(A, sh + Vector3(0, -0.03, 0), el, 0.06 * a, 0.045 * a, sleeve)
		k.ell(A, sh.lerp(el, 0.5) + Vector3(0, 0, -0.022 * a), Vector3(0.042, 0.095, 0.042) * a, sleeve)
		k.ell(A, sh.lerp(el, 0.45) + Vector3(0, 0, 0.022 * a), Vector3(0.042, 0.1, 0.04) * a, sleeve)
		k.cone(F, el, ha, 0.045 * a, 0.031 * a, sleeve)
		k.ell(F, el.lerp(ha, 0.28) + Vector3(0.008 * s, 0, 0), Vector3(0.052, 0.085, 0.05) * a, sleeve)
		k.layer("cloth", 0.015 * maxf(1, l * 0.8), 0.05 * l, 0.007, 11)
		k.cone(T, th + Vector3(0, 0.02, 0), kn, 0.093 * l, 0.06 * l, trouser)
		k.ell(T, th.lerp(kn, 0.35) + Vector3(0, 0, -0.025), Vector3(0.082, 0.15, 0.075) * l, trouser)
		k.ell(K.HIPS, th + Vector3(-0.02 * s, 0.03, 0.03), Vector3(0.1, 0.11, 0.105) * l, trouser)
		k.cone(S, kn, an, 0.06 * l, 0.045 * l, trouser)
		k.ell(S, kn.lerp(an, 0.3) + Vector3(0, 0, 0.022), Vector3(0.058, 0.11, 0.058) * l, trouser)

func fist(k: K, r: Dictionary, col: Color, size := 1.0, mat := "leather") -> void:
	for s in [-1, 1]:
		var h := m(r.ha, s)
		var B := side(K.HAND_R, s)
		k.layer(mat, 0.008 * maxf(1, size * 0.75), 0.014 * size, 0.0015, 20)
		k.cone(side(K.FORE_R, s), h + Vector3(0, 0.07, 0), h + Vector3(0, 0.0, 0), 0.036 * size, 0.034 * size, col)
		k.ell(B, h + Vector3(0, -0.05, 0) * size, Vector3(0.026, 0.05, 0.045) * size, col)
		for i in 4:
			var z := (-0.033 + i * 0.022) * size
			var kn := h + Vector3(0.012 * s, -0.09, 0) * size + Vector3(0, 0, z)
			k.cone(B, kn, kn + Vector3(-0.012 * s, -0.032, 0) * size, 0.0135 * size, 0.0125 * size, col)
			k.cone(B, kn + Vector3(-0.012 * s, -0.032, 0) * size, kn + Vector3(-0.042 * s, -0.012, 0) * size, 0.0125 * size, 0.011 * size, col)
		k.cone(B, h + Vector3(-0.012 * s, -0.035, -0.04) * size, h + Vector3(-0.04 * s, -0.082, -0.03) * size, 0.0145 * size, 0.012 * size, col)

func boots(k: K, r: Dictionary, col: Color, size := 1.0, cap := false) -> void:
	for s in [-1, 1]:
		var an := m(r.an, s)
		var S := side(K.SHIN_R, s); var F := side(K.FOOT_R, s)
		k.layer("leather", 0.012 * maxf(1, size * 0.8), 0.03 * size, 0.003, 14)
		k.cone(S, an + Vector3(0, 0.17, 0.004) * size, an, 0.066 * size, 0.056 * size, col)
		k.ell(F, an + Vector3(0, -0.035, 0.012) * size, Vector3(0.055, 0.05, 0.065) * size, col)
		k.ell(F, an + Vector3(0, -0.05, -0.085) * size, Vector3(0.053, 0.042, 0.1) * size, col)
		k.plate(F, "rubber", Vector3(0.108, 0.026, 0.285) * size, an + Vector3(0, -0.087, -0.045) * size, RUBBER, Vector3.ZERO, 0.008)
		k.plate(F, "rubber", Vector3(0.1, 0.03, 0.08) * size, an + Vector3(0, -0.082, 0.058) * size, RUBBER)
		for i in 4:   # laces
			k.rod(S if i > 1 else F, "cloth", an + Vector3(-0.026, 0.0 + i * 0.035, -0.058 - (0.02 if i == 0 else 0.0)) * size, an + Vector3(0.026, 0.012 + i * 0.035, -0.058 - (0.02 if i == 0 else 0.0)) * size, 0.005 * size, Color(0.5, 0.45, 0.35), 6)
		k.hose(S, "leather", ring(an + Vector3(0, 0.165, 0.004) * size, 0.068 * size, 0.068 * size), 0.011 * size, col.lightened(0.12))
		if cap: k.plate(F, "metal", Vector3(0.1, 0.05, 0.07) * size, an + Vector3(0, -0.05, -0.155) * size, STEEL, Vector3(-12, 0, 0), 0.02)

func ring(c: Vector3, rx: float, rz: float, tilt := 0.0) -> Array:
	var p := []
	for i in 9: p.append(c + Vector3(cos(i * TAU / 8) * rx, sin(i * TAU / 8) * tilt, sin(i * TAU / 8) * rz))
	return p

func pouch(k: K, b: int, p: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	k.plate(b, "leather", size, p, col, rot, 0.01)
	var t := Transform3D(Basis.from_euler(rot * PI / 180), p)
	k.plate(b, "leather", Vector3(size.x * 1.06, size.y * 0.4, size.z * 1.12), t * Vector3(0, size.y * 0.33, 0), col.lightened(0.08), rot, 0.008)
	k.bolt(b, t * Vector3(0, size.y * 0.2, -size.z * 0.58), t.basis * Vector3.FORWARD, 0.006, BRASS)

func face(k: K, h: Vector3, skin: Color, s := 1.0) -> void:
	## Human head centred at h.
	var H := K.HEAD
	k.ell(H, h + Vector3(0, 0.035, 0.012) * s, Vector3(0.076, 0.09, 0.095) * s, skin)
	k.ell(H, h + Vector3(0, -0.035, -0.03) * s, Vector3(0.058, 0.07, 0.058) * s, skin)
	k.ell(H, h + Vector3(0, -0.092, -0.052) * s, Vector3(0.03, 0.022, 0.026) * s, skin)
	k.cone(H, h + Vector3(0, 0.015, -0.082) * s, h + Vector3(0, -0.022, -0.105) * s, 0.01 * s, 0.017 * s, skin.lightened(0.05))
	k.ell(H, h + Vector3(0, 0.03, -0.074) * s, Vector3(0.056, 0.013, 0.02) * s, skin.darkened(0.08))
	k.ell(H, h + Vector3(0, -0.057, -0.083) * s, Vector3(0.026, 0.008, 0.012) * s, skin.darkened(0.35))
	for e in [-1, 1]:
		k.ell(H, h + Vector3(0.076 * e, -0.005, 0.01) * s, Vector3(0.012, 0.03, 0.02) * s, skin.darkened(0.06))
		k.ell(H, h + Vector3(0.042 * e, -0.02, -0.065) * s, Vector3(0.02, 0.016, 0.018) * s, skin)
		k.carve(h + Vector3(0.03 * e, 0.01, -0.092) * s, Vector3(0.019, 0.011, 0.014) * s)

func eyes(k: K, h: Vector3, s: float, glow: Color, lit := false) -> void:
	for e in [-1, 1]:
		var p := h + Vector3(0.03 * e, 0.009, -0.069) * s
		k.lathe(K.HEAD, "glow" if lit else "gloss", dome(0.016 * s, Color(0.9, 0.88, 0.82) if not lit else glow), p, Color(0.9, 0.88, 0.82) if not lit else glow, Vector3(-90, 0, 0), 14)
		if not lit: k.lathe(K.HEAD, "gloss", dome(0.0075 * s, glow), p + Vector3(0, 0, -0.0105) * s, glow, Vector3(-90, 0, 0), 12)

func dome(r: float, _c := Color.WHITE) -> Array:
	var p := []
	for i in 7: p.append([r * cos(i * PI / 12), r * sin(i * PI / 12)])
	p[6][0] = 0.0001
	return p

func torso(k: K, r: Dictionary, col: Color, w := 1.0, d := 1.0, belly := 0.0, mat := "cloth", bump := 0.006) -> void:
	var hi: Vector3 = r.hips
	var ch: Vector3 = r.chest
	k.layer(mat, 0.016 * maxf(1, w * 0.7), 0.07 * w, bump, 10)
	k.ell(K.HIPS, hi + Vector3(0, 0.02, 0), Vector3(0.155 * w, 0.1, 0.115 * d), col)
	k.ell(K.HIPS, hi.lerp(ch, 0.45) + Vector3(0, 0, -belly * 0.6), Vector3(0.14 * w + belly * 0.5, 0.13, 0.1 * d + belly), col)
	k.ell(K.CHEST, ch + Vector3(0, 0.1, 0), Vector3(0.175 * w, 0.17, 0.12 * d), col)
	for s in [-1, 1]:
		k.ell(K.CHEST, ch + Vector3(0.075 * s * w, 0.14, -0.06 * d), Vector3(0.09 * w, 0.075, 0.055 * d), col)
		k.ell(K.CHEST, ch + Vector3(0.1 * s * w, 0.12, 0.055 * d), Vector3(0.085 * w, 0.12, 0.055 * d), col)
		k.cone(K.CHEST, ch + Vector3(0.03 * s, 0.29, 0.02), m(r.sh, s) + Vector3(-0.03 * s, 0.035, 0), 0.05 * w, 0.055 * w, col)

func neck(k: K, r: Dictionary, col: Color, w := 1.0) -> void:
	k.cone(K.CHEST, r.chest + Vector3(0, 0.25, 0.01), r.head + Vector3(0, 0.0, 0), 0.06 * w, 0.05 * w, col)
	k.cone(K.HEAD, r.head + Vector3(0, -0.01, 0), r.skull + Vector3(0, -0.03, 0.015), 0.05 * w, 0.05 * w, col)

# --- Menace ----------------------------------------------------------------
const BONE := Color(0.74, 0.68, 0.54)
const IRON := Color(0.2, 0.2, 0.215)
const EMBER := Color(0.55, 0.012, 0.0)
const P := Color(0.66, 0.66, 0.66)   # painted parts are tinted with the player's colour
const PAULDRON := [Vector2(-0.095, -0.05), Vector2(-0.11, 0.03), Vector2(-0.05, 0.09), Vector2(0.05, 0.09), Vector2(0.11, 0.03), Vector2(0.095, -0.05), Vector2(0, -0.085)]

static func big(p: Array, k: float) -> Array:
	return p.map(func(q): return q * k)

func pauldrons(k: K, r: Dictionary, w: float, spikes: int, col := P) -> void:
	## Overlapping shoulder plates with spikes.
	for s in [-1, 1]:
		var sh := m(r.sh, s)
		var B := side(3, s)
		k.layer("leather", 0.012 * maxf(1, w * 0.8), 0.02)
		k.ell(B, sh + Vector3(0.012 * s, 0.0, 0) * w, Vector3(0.082, 0.085, 0.09) * w, BLACK)
		for i in 3:
			k.shard(B, "paint" if i != 1 else "metal", big(PAULDRON, w * (1.0 - i * 0.12)), sh + Vector3((0.062 + i * 0.016) * s, 0.062 - i * 0.058, 0) * w, Vector3(38 - i * 21, -90 * s, 0), col.darkened(0.08 * i) if i != 1 else IRON, 0.04 * w, Vector2(0, 0.01) * w, 3.2 / w, s)
		for i in spikes:
			var z := (i - (spikes - 1) / 2.0) * 0.062 * w
			var a := sh + Vector3(0.075 * s * w, 0.095 * w, z)
			k.spike(B, "metal", a, a + Vector3(0.075 * s, 0.1, z * 0.5) * w, 0.018 * w, STEEL.lightened(0.1))

func greaves(k: K, r: Dictionary, w: float, col := P) -> void:
	## Shin plates, spiked knees and steel toes.
	for s in [-1, 1]:
		var kn := m(r.kn, s); var an := m(r.an, s)
		var S := side(10, s); var F := side(11, s)
		k.shard(S, "paint", big([Vector2(-0.058, 0.13), Vector2(0, 0.105), Vector2(0.058, 0.13), Vector2(0.066, 0.02), Vector2(0.044, -0.13), Vector2(0, -0.155), Vector2(-0.044, -0.13), Vector2(-0.066, 0.02)], w), kn.lerp(an, 0.5) + Vector3(0, -0.005, -0.052 * w), Vector3(-3, 0, 0), col, 0.036 * w, Vector2(0, 0.03) * w, 7.0 / w)
		k.shard(S, "metal", big([Vector2(-0.055, 0.035), Vector2(0, 0.075), Vector2(0.055, 0.035), Vector2(0.05, -0.035), Vector2(0, -0.07), Vector2(-0.05, -0.035)], w), kn + Vector3(0, 0.01, -0.062 * w), Vector3(6, 0, 0), IRON.lightened(0.05), 0.03 * w, Vector2.ZERO, 6.0 / w)
		k.spike(S, "metal", kn + Vector3(0, 0.01, -0.085 * w), kn + Vector3(0, 0.035, -0.15 * w), 0.016 * w, STEEL)
		k.hose(S, "leather", ring(kn.lerp(an, 0.25), 0.06 * w, 0.063 * w), 0.009 * w, BLACK)
		k.hose(S, "leather", ring(kn.lerp(an, 0.72), 0.052 * w, 0.054 * w), 0.009 * w, BLACK)
		k.layer("leather", 0.012 * maxf(1, w * 0.8), 0.045 * w, 0.003, 14)   # a proper foot in the boot
		k.ell(F, an + Vector3(0, -0.05, -0.1) * w, Vector3(0.066, 0.05, 0.1) * w, Color(0.1, 0.085, 0.08))
		k.ell(F, an + Vector3(0, -0.04, 0.02) * w, Vector3(0.06, 0.055, 0.07) * w, Color(0.1, 0.085, 0.08))
		k.slab(F, an + Vector3(0, -0.075, -0.045) * w, Vector3(0.06, 0.027, 0.146) * w, 0.026 * w, Color(0.06, 0.055, 0.055))
		k.shard(F, "metal", big([Vector2(-0.055, -0.03), Vector2(-0.045, 0.03), Vector2(0, 0.05), Vector2(0.045, 0.03), Vector2(0.055, -0.03)], w), an + Vector3(0, -0.05, -0.165) * w, Vector3(28, 0, 0), STEEL.darkened(0.3), 0.03 * w, Vector2.ZERO, 8.0 / w)

func gauntlets(k: K, r: Dictionary, w: float, col := P, knuckles := true) -> void:
	## Forearm plates and studded knuckles, as the name of the game demands.
	for s in [-1, 1]:
		var el := m(r.el, s); var ha := m(r.ha, s)
		k.shard(side(4, s), "paint", big([Vector2(-0.045, 0.09), Vector2(0, 0.13), Vector2(0.045, 0.09), Vector2(0.038, -0.075), Vector2(0, -0.1), Vector2(-0.038, -0.075)], w), el.lerp(ha, 0.52) + Vector3(0.036 * s * w, 0, 0), Vector3(-3, -90 * s, 0), col, 0.03 * w, Vector2(0, 0.02) * w, 9.0 / w, s)
		if knuckles:
			for i in 4:
				var q := ha + Vector3(0.018 * s, -0.095, 0) * w + Vector3(0, 0, (-0.033 + i * 0.022) * w)
				k.rod(side(5, s), "metal", q - Vector3(0.006 * s, 0, 0), q + Vector3(0.008 * s, -0.004, 0) * w, 0.0115 * w, STEEL.darkened(0.15), 8)
				k.spike(side(5, s), "metal", q + Vector3(0.004 * s, 0, 0), q + Vector3(0.036 * s, -0.016, 0) * w, 0.0085 * w, STEEL.lightened(0.15))
		k.blood.append([ha + Vector3(0, -0.07, 0) * w, 0.13 * w])

func brawn(k: K, r: Dictionary, skin: Color, a: float) -> void:
	## Bare arms with real muscles on them.
	for s in [-1, 1]:
		var sh := m(r.sh, s); var el := m(r.el, s); var ha := m(r.ha, s)
		k.layer("skin", 0.0115 * maxf(1, a * 0.75), 0.022 * a, 0.003, 14)
		k.ell(side(3, s), sh + Vector3(0.018 * s, -0.03, 0) * a, Vector3(0.068, 0.088, 0.074) * a, skin)
		k.cone(side(3, s), sh, el, 0.046 * a, 0.038 * a, skin)
		k.ell(side(3, s), sh.lerp(el, 0.56) + Vector3(0, 0, -0.03) * a, Vector3(0.042, 0.075, 0.038) * a, skin.lightened(0.04))
		k.ell(side(3, s), sh.lerp(el, 0.5) + Vector3(0.012 * s, 0, 0.03) * a, Vector3(0.042, 0.09, 0.036) * a, skin)
		k.cone(side(4, s), el, ha, 0.04 * a, 0.032 * a, skin)
		k.ell(side(4, s), el.lerp(ha, 0.24) + Vector3(0.016 * s, 0, -0.012) * a, Vector3(0.042, 0.085, 0.042) * a, skin)
		k.ell(side(4, s), el.lerp(ha, 0.28) + Vector3(-0.014 * s, 0, 0.012) * a, Vector3(0.034, 0.075, 0.036) * a, skin)

func scowl(k: K, h: Vector3, skin: Color, s: float) -> void:
	## On top of face(): low angry brows, cheekbones, a hard jaw and a mouth turned down.
	var H := K.HEAD
	k.slab(H, h + Vector3(0, -0.078, -0.035) * s, Vector3(0.056, 0.028, 0.05) * s, 0.02 * s, skin)
	for e in [-1, 1]:
		k.ell(H, h + Vector3(0.031 * e, 0.031, -0.086) * s, Vector3(0.034, 0.0105, 0.017) * s, skin.darkened(0.35), Vector3(0, 0, 24 * e))
		k.ell(H, h + Vector3(0.05 * e, -0.018, -0.066) * s, Vector3(0.024, 0.011, 0.022) * s, skin.lightened(0.05), Vector3(0, 0, 22 * e))
		k.ell(H, h + Vector3(0.018 * e, -0.063, -0.086) * s, Vector3(0.016, 0.006, 0.01) * s, skin.darkened(0.55), Vector3(0, 0, -28 * e))
		k.ell(H, h + Vector3(0.007 * e, 0.034, -0.09) * s, Vector3(0.004, 0.016, 0.01) * s, skin.darkened(0.4))

func skull(k: K, b: int, p: Vector3, size: float, dir := Vector3.FORWARD, col := BONE) -> void:
	## A small trophy skull facing dir.
	var t := Transform3D(Basis.looking_at(dir, Vector3.UP), p)
	var e := t.basis.get_euler() * 180 / PI
	k.layer("bone", maxf(0.0045, size * 0.12), size * 0.2)
	k.ell(b, t * (Vector3(0, 0.25, 0.1) * size), Vector3(0.62, 0.62, 0.72) * size, col, e)
	k.slab(b, t * (Vector3(0, -0.4, -0.25) * size), Vector3(0.36, 0.3, 0.3) * size, 0.1 * size, col.darkened(0.08), e)
	for s in [-1, 1]: k.carve(t * (Vector3(0.26 * s, 0.08, -0.62) * size), Vector3(0.19, 0.17, 0.3) * size, e)
	k.carve(t * (Vector3(0, -0.2, -0.6) * size), Vector3(0.08, 0.12, 0.16) * size, e)
	for i in 5: k.plate(b, "bone", Vector3(0.11, 0.2, 0.06) * size, t * (Vector3((i - 2) * 0.135, -0.62, -0.54) * size), col.lightened(0.12), e, 0.01 * size)

func chain(k: K, b: int, pts: Array, r := 0.011) -> void:
	## Links along a smooth curve.
	var path := []
	for i in pts.size() - 1:
		for j in 12: path.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], j / 12.0))
	path.append(pts[-1])
	var last: Vector3 = path[0]
	var n := 0
	for q: Vector3 in path:
		if q.distance_to(last) < r * 1.7: continue
		var d := (q - last).normalized()
		var up := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.UP).normalized()
		if n % 2: up = up.cross(d)
		var c := (q + last) / 2
		k.hose(b, "metal", [c + d * r * 1.25, c + up * r * 0.65, c - d * r * 1.25, c - up * r * 0.65, c + d * r * 1.25], r * 0.27, STEEL.darkened(0.1))
		last = q
		n += 1

func rounds(k: K, a: Vector3, mid: Vector3, b: Vector3, n: int, size := 1.0) -> void:
	## Ammunition belt across the chest.
	k.hose(K.CHEST, "leather", [a, mid, b], 0.014 * size, Color(0.13, 0.09, 0.06))
	for i in n:
		var u := (i + 0.5) / n
		var q := a.lerp(mid, u * 2) if u < 0.5 else mid.lerp(b, u * 2 - 1)
		var d := ((mid - a) if u < 0.5 else (b - mid)).normalized().cross(Vector3.FORWARD).normalized()
		q += Vector3(0, 0, -0.022 * size)
		k.rod(K.CHEST, "metal", q - d * 0.03 * size, q + d * 0.016 * size, 0.0085 * size, BRASS, 8)
		k.spike(K.CHEST, "metal", q + d * 0.016 * size, q + d * 0.042 * size, 0.0075 * size, Color(0.5, 0.25, 0.14))

func rags(k: K, r: Dictionary, col: Color, w: float, long_: float, front := false) -> void:
	## Torn strips of cloth hanging from the belt.
	for i in 11:
		var an := lerpf(-0.75, PI + 0.75, i / 10.0)
		var p: Vector3 = r.hips + Vector3(cos(an) * 0.165 * w, 0.04, sin(an) * 0.13 * w)
		var s := 1 if p.x > 0 else -1
		var l := long_ * (0.72 + 0.28 * absf(sin(i * 2.4)))
		var B := side(9, s) if absf(p.x) > 0.05 else K.HIPS
		var cut := [Vector2(-0.034, 0.03) * w, Vector2(0.034, 0.03) * w, Vector2(0.036 * w, -l * 0.6), Vector2(0.012 * w, -l * 0.8), Vector2(0.004 * w, -l), Vector2(-0.016 * w, -l * 0.75), Vector2(-0.033 * w, -l * 0.86)]
		for f in [1, -1]:   # outside and inside; leaning out, clear of the legs
			k.shard(B, "cloth", cut, p, Vector3(-9 * f, -90 - an * 180 / PI + (0 if f > 0 else 180), 0), col.darkened(0.12 * (i % 3)), 0.006, Vector2(0, -l * 0.3), 0.0, f, 0.99)

# --- Characters ------------------------------------------------------------
func player() -> K:
	## Knox Harlan: horned skull helmet, bare arms, plate armour.
	var k := K.new()
	var r: Dictionary = Rig.RIGS.player
	var under := Color(0.1, 0.1, 0.11)
	var c: Vector3 = r.chest
	var h: Vector3 = r.skull
	var hi: Vector3 = r.hips
	torso(k, r, under, 1.1, 1.05)
	limbs(k, r, under, under.lightened(0.04), SKIN, 0.8, 1.08)
	brawn(k, r, SKIN.darkened(0.12), 1.2)
	fist(k, r, BLACK, 1.15)
	boots(k, r, Color(0.1, 0.085, 0.08), 1.1)
	k.layer("cloth", 0.014, 0.03, 0.003)
	neck(k, r, BLACK, 1.25)
	pauldrons(k, r, 1.16, 3)
	greaves(k, r, 1.08)
	gauntlets(k, r, 1.15)
	for s in [-1, 1]:
		k.shard(K.CHEST, "paint", [Vector2(0.004, 0.085), Vector2(0.09, 0.105), Vector2(0.155, 0.05), Vector2(0.135, -0.05), Vector2(0.055, -0.095), Vector2(0.004, -0.07)], c + Vector3(0, 0.165, -0.132), Vector3(9, 0, 0), P, 0.042, Vector2(0.075, 0.012), 3.0, s)
		k.shard(K.CHEST, "paint", [Vector2(0.005, 0.15), Vector2(0.12, 0.13), Vector2(0.15, 0.0), Vector2(0.08, -0.16), Vector2(0.005, -0.19)], c + Vector3(0, 0.12, 0.13), Vector3(0, 180, 0), P.darkened(0.1), 0.035, Vector2(0.07, 0.03), 2.5, -s)
		k.shard(side(9, s), "paint", [Vector2(-0.06, 0.1), Vector2(0.05, 0.12), Vector2(0.07, 0.0), Vector2(0.035, -0.12), Vector2(-0.045, -0.09)], m(r.th, s).lerp(m(r.kn, s), 0.48) + Vector3(0.03 * s, 0, -0.088), Vector3(4, -24 * s, 0), P.darkened(0.12), 0.032, Vector2(0.005, 0.02), 6.0, s)
		for y in [0.2, 0.1]: k.bolt(K.CHEST, c + Vector3(0.125 * s, y, -0.128), Vector3(0.3 * s, 0, -1).normalized(), 0.009)
	for i in 3:   # belly plates
		k.shard(K.HIPS if i else K.CHEST, "metal", big([Vector2(-0.09, 0.03), Vector2(0, 0.042), Vector2(0.09, 0.03), Vector2(0.075, -0.026), Vector2(0, -0.046), Vector2(-0.075, -0.026)], 1.0 - i * 0.1), c + Vector3(0, 0.035 - i * 0.066, -0.122 + i * 0.004), Vector3.ZERO, IRON, 0.022, Vector2.ZERO, 5.0)
	rounds(k, c + Vector3(-0.15, 0.26, -0.11), c + Vector3(-0.01, 0.11, -0.19), c + Vector3(0.14, -0.05, -0.115), 11)
	# Helmet: iron dome, brow like an axe, burning eyes, a jaw full of teeth, horns
	k.layer("metal", 0.0085, 0.016)
	k.ell(K.HEAD, h + Vector3(0, 0.03, 0.012), Vector3(0.1, 0.112, 0.122), IRON)
	k.slab(K.HEAD, h + Vector3(0, -0.055, -0.03), Vector3(0.068, 0.05, 0.07), 0.022, IRON)
	for s in [-1, 1]: k.carve(h + Vector3(0.042 * s, 0.006, -0.118), Vector3(0.034, 0.02, 0.045), Vector3(0, 0, 18 * s))
	for s in [-1, 1]:
		k.lathe(K.HEAD, "glow", dome(0.02), h + Vector3(0.042 * s, 0.006, -0.07), EMBER, Vector3(-90, 0, 0), 12)
		k.shard(K.HEAD, "paint", [Vector2(0.0, 0.03), Vector2(0.03, 0.125), Vector2(0.09, 0.08), Vector2(0.115, 0.03), Vector2(0.05, 0.004), Vector2(0.0, -0.03)], h + Vector3(0, 0.03, -0.122), Vector3(14, 0, 0), P, 0.02, Vector2(0.048, 0.045), 6.5, s)
		k.shard(K.HEAD, "bone", [Vector2(0.062, 0.03), Vector2(0.095, 0.05), Vector2(0.09, -0.04), Vector2(0.045, -0.075), Vector2(0.02, -0.07), Vector2(0.03, -0.02)], h + Vector3(0, -0.035, -0.112), Vector3(-6, 0, 0), BONE, 0.016, Vector2(0.06, -0.01), 6.0, s)
		var a := h + Vector3(0.085 * s, 0.07, -0.005)
		k.lathe(K.HEAD, "metal", [[0.036, -0.01], [0.038, 0.01], [0.03, 0.02]], a, STEEL.darkened(0.2), Vector3(0, 0, -62 * s), 14)
		k.rod(K.HEAD, "bone", a, a + Vector3(0.055, 0.03, -0.01) * Vector3(s, 1, 1), 0.026, Color(0.3, 0.25, 0.19), 12)
		k.spike(K.HEAD, "bone", a + Vector3(0.048 * s, 0.022, -0.008), a + Vector3(0.082 * s, 0.15, -0.075), 0.026, Color(0.5, 0.43, 0.32))
		for i in 4:   # teeth
			var x: float = (0.0085 + i * 0.0165) * s
			var z := -0.112 + i * i * 0.0025
			k.spike(K.HEAD, "bone", h + Vector3(x, -0.03, z), h + Vector3(x, -0.066, z - 0.004), 0.0088, BONE.lightened(0.15))
			k.spike(K.HEAD, "bone", h + Vector3(x + 0.004 * s, -0.098, z + 0.006), h + Vector3(x + 0.004 * s, -0.058, z - 0.002), 0.0088, BONE)
	# Belt, trophies, torn cloth
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.055, -0.002), 0.178, 0.135), 0.024, Color(0.13, 0.09, 0.06))
	skull(k, K.HIPS, hi + Vector3(0, 0.045, -0.155), 0.055)
	rags(k, r, Color(0.12, 0.05, 0.045), 1.08, 0.3)
	chain(k, K.HIPS, [hi + Vector3(-0.16, 0.05, -0.08), hi + Vector3(-0.12, -0.07, -0.16), hi + Vector3(-0.03, 0.03, -0.165)])
	pouch(k, K.HIPS, hi + Vector3(0.12, 0.03, -0.13), Vector3(0.065, 0.085, 0.038), Color(0.17, 0.13, 0.09), Vector3(0, -32, 0))
	k.blood.append_array([[c + Vector3(0.08, 0.14, -0.15), 0.12], [h + Vector3(0, -0.09, -0.1), 0.07], [m(r.kn, 1) + Vector3(0, -0.1, -0.06), 0.12]])
	return k

func heavy() -> K:
	## Big Berta Lund: a wall of muscle with a mohawk, one eye and an iron jaw.
	var k := K.new()
	var r: Dictionary = Rig.RIGS.heavy
	var c: Vector3 = r.chest
	var h: Vector3 = r.skull
	var hi: Vector3 = r.hips
	var skin := SKIN.darkened(0.08)
	torso(k, r, Color(0.12, 0.105, 0.095), 1.42, 1.3, 0.02, "leather")
	limbs(k, r, skin, Color(0.13, 0.135, 0.15), skin, 1.2, 1.3)
	brawn(k, r, skin, 1.75)
	fist(k, r, Color(0.12, 0.08, 0.055), 1.55)
	boots(k, r, Color(0.1, 0.085, 0.08), 1.26)
	pauldrons(k, r, 1.62, 4)
	greaves(k, r, 1.32)
	gauntlets(k, r, 1.6)
	# A slab of riot armour, dented and riveted
	k.shard(K.CHEST, "paint", [Vector2(-0.17, 0.13), Vector2(-0.06, 0.1), Vector2(0.06, 0.1), Vector2(0.17, 0.13), Vector2(0.225, 0.02), Vector2(0.15, -0.12), Vector2(0, -0.165), Vector2(-0.15, -0.12), Vector2(-0.225, 0.02)], c + Vector3(0, 0.13, -0.178), Vector3(7, 0, 0), P, 0.05, Vector2(0, 0.0), 1.7)
	k.shard(K.CHEST, "paint", [Vector2(-0.2, 0.15), Vector2(0.2, 0.15), Vector2(0.23, -0.02), Vector2(0.1, -0.2), Vector2(-0.1, -0.2), Vector2(-0.23, -0.02)], c + Vector3(0, 0.13, 0.17), Vector3(0, 180, 0), P.darkened(0.12), 0.05, Vector2.ZERO, 1.6)
	skull(k, K.CHEST, c + Vector3(0, 0.145, -0.225), 0.072, Vector3.FORWARD, STEEL.lightened(0.1))
	for i in 2:
		k.shard(K.HIPS, "metal", big([Vector2(-0.17, 0.04), Vector2(0, 0.055), Vector2(0.17, 0.04), Vector2(0.14, -0.035), Vector2(0, -0.06), Vector2(-0.14, -0.035)], 1.0 - i * 0.08), c + Vector3(0, -0.045 - i * 0.078, -0.172), Vector3.ZERO, IRON, 0.025, Vector2.ZERO, 2.6)
	for s in [-1, 1]:
		for y in [0.05, 0.2]: k.bolt(K.CHEST, c + Vector3(0.17 * s, y, -0.148), Vector3(0.4 * s, 0, -1).normalized(), 0.015)
		k.hose(K.CHEST, "leather", [c + Vector3(0.13 * s, 0.24, -0.17), c + Vector3(0.15 * s, 0.36, -0.03), c + Vector3(0.13 * s, 0.25, 0.18)], 0.022, Color(0.13, 0.085, 0.055))
		k.spike(side(9, s), "metal", m(r.th, s).lerp(m(r.kn, s), 0.4) + Vector3(0.1 * s, 0, 0), m(r.th, s).lerp(m(r.kn, s), 0.4) + Vector3(0.18 * s, 0.03, 0), 0.02, STEEL)
	chain(k, K.CHEST, [c + Vector3(-0.2, 0.31, -0.06), c + Vector3(-0.04, 0.02, -0.262), c + Vector3(0.2, -0.05, -0.16)], 0.02)
	# Head
	k.layer("skin", 0.0082, 0.016)
	neck(k, r, skin, 1.7)
	face(k, h, skin, 1.08)
	scowl(k, h, skin, 1.08)
	k.ell(K.HEAD, h + Vector3(0.036, 0.01, -0.082), Vector3(0.036, 0.022, 0.018), Color(0.06, 0.04, 0.04))   # war paint
	eyes(k, h, 1.08, Color(0.75, 0.1, 0.05))
	k.shard(K.HEAD, "leather", [Vector2(-0.034, 0.02), Vector2(0.03, 0.028), Vector2(0.032, -0.012), Vector2(0, -0.036), Vector2(-0.03, -0.014)], h + Vector3(-0.034, 0.012, -0.102), Vector3(0, 14, 0), BLACK, 0.012, Vector2.ZERO, 5.0)
	k.hose(K.HEAD, "leather", [h + Vector3(-0.06, 0.03, -0.092), h + Vector3(0.0, 0.066, -0.1), h + Vector3(0.082, 0.085, -0.04), h + Vector3(0.09, 0.08, 0.05)], 0.006, BLACK)
	k.shard(K.HEAD, "metal", [Vector2(-0.082, 0.045), Vector2(-0.04, 0.006), Vector2(0.04, 0.006), Vector2(0.082, 0.045), Vector2(0.078, -0.02), Vector2(0.036, -0.05), Vector2(-0.036, -0.05), Vector2(-0.078, -0.02)], h + Vector3(0, -0.085, -0.108), Vector3(-10, 0, 0), STEEL.darkened(0.35), 0.022, Vector2(0, -0.02), 8.0)
	for s in [-1, 1]:
		k.spike(K.HEAD, "bone", h + Vector3(0.04 * s, -0.075, -0.112), h + Vector3(0.05 * s, -0.022, -0.128), 0.0105, BONE.lightened(0.1))
		for i in 2: k.spike(K.HEAD, "metal", h + Vector3((0.01 + i * 0.014) * s, -0.077, -0.124), h + Vector3((0.01 + i * 0.014) * s, -0.052, -0.128), 0.0065, STEEL)
		for i in 3: k.hose(K.HEAD, "metal", ring(h + Vector3(0.09 * s, -0.012 - i * 0.012, 0.01), 0.008, 0.008), 0.0025, STEEL)
	var hair := Color(0.42, 0.05, 0.02)
	k.layer("cloth", 0.009, 0.012, 0.005, 26)
	for i in 8:   # the mohawk
		var an := lerpf(-0.75, 1.75, i / 7.0)
		var d := Vector3(0, cos(an), sin(an))
		k.cone(K.HEAD, h + Vector3(0, 0.03, 0.01) + d * 0.085, h + Vector3(0, 0.03, 0.01) + d * (0.205 - absf(i - 3) * 0.012) + Vector3(0, 0, 0.02), 0.027, 0.006, hair.lightened(0.07 * (i % 2)))
	for i in 5: k.ell(K.HEAD if i < 2 else K.CHEST, h + Vector3(0, -0.02 - i * 0.055, 0.115 + i * 0.012), Vector3(0.03, 0.036, 0.03) * (1 - i * 0.08), hair)
	# Belt
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.05, -0.01), 0.24, 0.185), 0.034, Color(0.13, 0.085, 0.055))
	skull(k, K.HIPS, hi + Vector3(0, 0.045, -0.215), 0.07)
	rags(k, r, Color(0.13, 0.1, 0.08), 1.42, 0.24)
	for i in 5: k.rod(K.HIPS, "paint2", hi + Vector3(-0.22 + i * 0.025, 0.02, -0.12 - i * 0.017), hi + Vector3(-0.22 + i * 0.025, 0.11, -0.12 - i * 0.017), 0.011, Color(0.55, 0.06, 0.04), 10)
	k.blood.append_array([[c + Vector3(-0.09, 0.08, -0.22), 0.15], [h + Vector3(0.05, -0.03, -0.09), 0.045], [m(r.kn, -1) + Vector3(0, -0.12, -0.08), 0.15]])
	return k

func sniper() -> K:
	## Silas Quill: a hooded reaper with a skull mask and one burning lens.
	var k := K.new()
	var r: Dictionary = Rig.RIGS.sniper
	var coat := Color(0.085, 0.085, 0.08)
	var c: Vector3 = r.chest
	var h: Vector3 = r.skull
	var hi: Vector3 = r.hips
	torso(k, r, Color(0.13, 0.12, 0.11), 0.98, 0.98)
	limbs(k, r, coat.lightened(0.03), Color(0.1, 0.095, 0.09), SKIN, 1.06, 0.98)
	fist(k, r, BLACK, 1.05)
	boots(k, r, Color(0.12, 0.09, 0.07), 1.04)
	greaves(k, r, 1.0, P.darkened(0.15))
	gauntlets(k, r, 1.05)
	pauldrons(k, r, 0.98, 0)
	k.layer("cloth", 0.013, 0.03, 0.009, 13)
	for s in [-1, 1]:
		k.slab(K.CHEST, c + Vector3(0.115 * s, 0.09, -0.07), Vector3(0.058, 0.17, 0.045), 0.03, coat, Vector3(0, -24 * s, 4 * s))
	k.slab(K.CHEST, c + Vector3(0, 0.1, 0.095), Vector3(0.16, 0.2, 0.04), 0.035, coat)
	rags(k, r, coat.lightened(0.02), 1.12, 0.66)
	# Deep pointed hood; nothing human inside
	k.layer("cloth", 0.0125, 0.03, 0.003)
	neck(k, r, coat.darkened(0.4), 1.15)
	k.layer("cloth", 0.0095, 0.022, 0.005, 16)
	k.ell(K.HEAD, h + Vector3(0, 0.035, 0.02), Vector3(0.122, 0.135, 0.135), coat)
	k.cone(K.HEAD, h + Vector3(0, -0.02, 0.04), h + Vector3(0, -0.12, 0.05), 0.105, 0.11, coat)
	k.cone(K.HEAD, h + Vector3(0, 0.1, 0.03), h + Vector3(0, 0.165, -0.085), 0.075, 0.022, coat)
	for s in [-1, 1]:
		k.cone(K.HEAD, h + Vector3(0.03 * s, 0.14, -0.095), h + Vector3(0.092 * s, -0.01, -0.085), 0.026, 0.03, coat)
		k.cone(K.HEAD, h + Vector3(0.092 * s, -0.01, -0.085), h + Vector3(0.075 * s, -0.12, -0.04), 0.03, 0.035, coat)
	k.ell(K.CHEST, c + Vector3(0, 0.3, 0.05), Vector3(0.15, 0.075, 0.11), coat)
	k.carve(h + Vector3(0, 0.0, -0.105), Vector3(0.075, 0.108, 0.115))
	k.layer("bone", 0.0065, 0.01, 0.0015, 20)
	k.ell(K.HEAD, h + Vector3(0, 0.03, -0.02), Vector3(0.072, 0.082, 0.082), BONE)
	k.slab(K.HEAD, h + Vector3(0, -0.052, -0.05), Vector3(0.043, 0.036, 0.042), 0.014, BONE.darkened(0.1))
	for s in [-1, 1]:
		k.ell(K.HEAD, h + Vector3(0.046 * s, -0.016, -0.066), Vector3(0.023, 0.012, 0.024), BONE, Vector3(0, 0, 20 * s))
		k.ell(K.HEAD, h + Vector3(0.028 * s, 0.038, -0.09), Vector3(0.031, 0.01, 0.014), BONE.darkened(0.15), Vector3(0, 0, 22 * s))
		k.carve(h + Vector3(0.03 * s, 0.013, -0.106), Vector3(0.021, 0.018, 0.034), Vector3(0, 0, 14 * s))
	k.carve(h + Vector3(0, -0.02, -0.106), Vector3(0.0085, 0.014, 0.018))
	k.lathe(K.HEAD, "glow", dome(0.0095), h + Vector3(-0.03, 0.012, -0.08), EMBER, Vector3(-90, 0, 0), 12)
	k.lathe(K.HEAD, "metal", [[0, 0], [0.022, 0], [0.024, 0.01], [0.02, 0.03], [0.027, 0.05], [0.029, 0.066], [0.025, 0.068], [0.021, 0.06]], h + Vector3(0.031, 0.012, -0.082), GUN, Vector3(-90, 0, 0), 20)
	k.lathe(K.HEAD, "glow", [[0, 0], [0.021, 0]], h + Vector3(0.031, 0.012, -0.145), EMBER, Vector3(-90, 0, 0), 16)
	for i in 6:   # teeth
		var x: float = (i - 2.5) * 0.0125
		for q in [[-0.05, 0.0], [-0.068, 0.002]]: k.plate(K.HEAD, "bone", Vector3(0.0105, 0.016, 0.01), h + Vector3(x, q[0], -0.093 + absf(x) * 0.35 + q[1]), BONE.lightened(0.15), Vector3.ZERO, 0.003)
	# Ragged scarf in the player's colour
	k.layer("paint", 0.0105, 0.016, 0.012, 22)
	k.ell(K.CHEST, c + Vector3(0, 0.325, -0.015), Vector3(0.128, 0.04, 0.12), P)
	k.ell(K.CHEST, c + Vector3(0, 0.365, -0.03), Vector3(0.1, 0.034, 0.105), P.darkened(0.15), Vector3(0, 0, 7))
	for q in [[-0.06, 0.2, 8.0], [-0.015, 0.14, -4.0]]:
		k.shard(K.CHEST, "paint", [Vector2(-0.034, 0.02), Vector2(0.034, 0.02), Vector2(0.036, -q[1]), Vector2(0.016, -q[1] * 0.82), Vector2(0, -q[1] * 1.15), Vector2(-0.016, -q[1] * 0.86), Vector2(-0.036, -q[1] * 1.05)], c + Vector3(q[0], 0.29, -0.142), Vector3(-4, 0, q[2]), P.darkened(0.2), 0.012, Vector2(0, -q[1] * 0.4), 0.0, 1, 0.96)
	rounds(k, c + Vector3(-0.14, 0.2, -0.115), c + Vector3(0.0, 0.06, -0.15), c + Vector3(0.13, -0.08, -0.115), 9, 1.15)
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.055, 0), 0.172, 0.135), 0.021, Color(0.12, 0.08, 0.055))
	for i in 3: skull(k, K.HIPS, hi + Vector3(-0.115 + i * 0.075, 0.0 - (i % 2) * 0.015, -0.135 - (0.02 if i else 0.0)), 0.03)
	k.plate(side(9, 1), "leather", Vector3(0.03, 0.2, 0.05), m(r.th, 1) + Vector3(0.1, -0.1, -0.03), Color(0.1, 0.07, 0.05), Vector3(6, 0, 3))   # knife
	k.rod(side(9, 1), "wood", m(r.th, 1) + Vector3(0.1, 0.0, -0.04), m(r.th, 1) + Vector3(0.105, 0.09, -0.05), 0.014, Color(0.2, 0.12, 0.07), 10)
	k.blood.append_array([[c + Vector3(-0.05, 0.12, -0.16), 0.1], [h + Vector3(0.03, -0.05, -0.09), 0.04]])
	return k

func runner() -> K:
	## Dash Moreno: lean and mean. Demon mask, crest of dreads, blades on both arms.
	var k := K.new()
	var r: Dictionary = Rig.RIGS.runner
	var skin := Color(0.36, 0.215, 0.145)
	var c: Vector3 = r.chest
	var h: Vector3 = r.skull
	var hi: Vector3 = r.hips
	torso(k, r, Color(0.075, 0.075, 0.085), 0.98, 0.95)
	limbs(k, r, skin, Color(0.085, 0.085, 0.1), skin, 0.8, 0.98)
	brawn(k, r, skin, 1.14)
	fist(k, r, BLACK, 1.05)
	boots(k, r, Color(0.09, 0.085, 0.09), 1.0)
	greaves(k, r, 0.98)
	gauntlets(k, r, 1.02, P, false)
	for s in [-1, 1]:
		var ha := m(r.ha, s); var el := m(r.el, s); var sh := m(r.sh, s)
		for i in 2:   # blades along the forearm, past the knuckles
			var z := (i - 0.5) * 0.034
			k.plate(side(4, s), "metal", Vector3(0.007, 0.13, 0.02), el.lerp(ha, 0.72) + Vector3(0.068 * s, 0, z), IRON, Vector3.ZERO, 0.003)
			k.spike(side(4, s), "metal", el.lerp(ha, 0.8) + Vector3(0.068 * s, 0, z), ha + Vector3(0.062 * s, -0.24, z * 1.3), 0.0125, STEEL.lightened(0.25))
		# One light plate per shoulder, wraps round the arms
		k.shard(side(3, s), "paint", big(PAULDRON, 0.88), sh + Vector3(0.062 * s, 0.035, 0), Vector3(24, -90 * s, 0), P, 0.04, Vector2.ZERO, 4.0, s)
		k.spike(side(3, s), "metal", sh + Vector3(0.09 * s, 0.05, 0), sh + Vector3(0.17 * s, 0.11, 0), 0.016, STEEL)
		for i in 4: k.hose(side(3, s), "cloth", ring(sh.lerp(el, 0.62 + i * 0.07), 0.05, 0.053, 0.006), 0.009, Color(0.33, 0.28, 0.22))
		k.shard(K.CHEST, "paint", [Vector2(0.006, 0.07), Vector2(0.085, 0.1), Vector2(0.13, 0.03), Vector2(0.07, -0.06), Vector2(0.006, -0.14)], c + Vector3(0, 0.16, -0.118), Vector3(8, 0, 0), P, 0.036, Vector2(0.06, 0.02), 3.5, s)
		k.shard(K.CHEST, "paint", [Vector2(0.006, 0.12), Vector2(0.1, 0.1), Vector2(0.12, 0.0), Vector2(0.006, -0.16)], c + Vector3(0, 0.13, 0.115), Vector3(0, 180, 0), P.darkened(0.12), 0.03, Vector2(0.05, 0.02), 3.0, -s)
		k.shard(side(9, s), "metal", [Vector2(-0.05, 0.08), Vector2(0.045, 0.1), Vector2(0.05, -0.02), Vector2(0.01, -0.11), Vector2(-0.04, -0.05)], m(r.th, s).lerp(m(r.kn, s), 0.45) + Vector3(0.026 * s, 0, -0.08), Vector3(4, -26 * s, 0), IRON, 0.028, Vector2(0, 0.02), 6.0, s)
	# Head: glaring eyes over a demon's jaw
	k.layer("skin", 0.0078, 0.015)
	neck(k, r, skin, 1.12)
	face(k, h, skin, 0.96)
	scowl(k, h, skin, 0.96)
	eyes(k, h, 0.96, Color(0.6, 0.12, 0.0), true)
	for s in [-1, 1]:
		k.shard(K.HEAD, "paint", [Vector2(0.0, 0.03), Vector2(0.05, 0.022), Vector2(0.092, 0.05), Vector2(0.086, -0.03), Vector2(0.04, -0.03), Vector2(0.0, -0.012)], h + Vector3(0, -0.032, -0.108), Vector3(4, 0, 0), P, 0.022, Vector2(0.045, 0.004), 7.0, s)
		k.shard(K.HEAD, "paint", [Vector2(0.0, 0.0), Vector2(0.04, 0.004), Vector2(0.08, 0.02), Vector2(0.055, -0.035), Vector2(0.0, -0.05)], h + Vector3(0, -0.082, -0.1), Vector3(-14, 0, 0), P.darkened(0.2), 0.02, Vector2(0.03, -0.015), 7.0, s)
		k.spike(K.HEAD, "bone", h + Vector3(0.034 * s, -0.052, -0.118), h + Vector3(0.036 * s, -0.103, -0.134), 0.0095, BONE.lightened(0.15))
		k.spike(K.HEAD, "bone", h + Vector3(0.052 * s, -0.09, -0.1), h + Vector3(0.06 * s, -0.035, -0.12), 0.009, BONE.lightened(0.1))
		for i in 2: k.spike(K.HEAD, "bone", h + Vector3((0.008 + i * 0.013) * s, -0.054, -0.126), h + Vector3((0.008 + i * 0.013) * s, -0.078, -0.13), 0.0065, BONE.lightened(0.2))
	var hair := Color(0.03, 0.025, 0.025)
	k.layer("cloth", 0.0085, 0.01, 0.006, 34)
	k.ell(K.HEAD, h + Vector3(0, 0.07, 0.02), Vector3(0.06, 0.072, 0.09), hair)
	for i in 7:   # dreads swept back from the crest
		for s in [-1, 0, 1]:
			var a := h + Vector3(0.024 * s, 0.135 - i * i * 0.0024, -0.05 + i * 0.024)
			k.cone(K.HEAD, a, a + Vector3(0.026 * s, 0.045 - i * 0.013, 0.085 + i * 0.005), 0.0145, 0.006, hair if (i + s) % 3 else Color(0.3, 0.06, 0.03))
	k.hose(K.CHEST, "leather", [c + Vector3(0.13, 0.27, -0.05), c + Vector3(0.0, 0.06, -0.155), c + Vector3(-0.13, -0.06, -0.09)], 0.013, Color(0.12, 0.08, 0.055))
	for i in 4:   # throwing knives
		var q := (c + Vector3(0.085, 0.185, -0.155)).lerp(c + Vector3(-0.06, 0.005, -0.16), i / 3.0)
		k.spike(K.CHEST, "metal", q, q + Vector3(-0.028, -0.075, 0.0), 0.0095, STEEL.lightened(0.2))
		k.rod(K.CHEST, "leather", q, q + Vector3(0.013, 0.035, 0), 0.0065, BLACK, 8)
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.05, 0), 0.166, 0.125), 0.02, Color(0.1, 0.075, 0.055))
	skull(k, K.HIPS, hi + Vector3(0, 0.045, -0.142), 0.045)
	rags(k, r, Color(0.09, 0.085, 0.09), 1.0, 0.24)
	chain(k, K.HIPS, [hi + Vector3(0.16, 0.05, -0.06), hi + Vector3(0.12, -0.08, -0.15), hi + Vector3(0.03, 0.03, -0.15)], 0.009)
	k.blood.append_array([[h + Vector3(0, -0.08, -0.11), 0.06], [c + Vector3(0.06, 0.12, -0.14), 0.1]])
	for s in [-1, 1]: k.blood.append([m(r.ha, s) + Vector3(0.06 * s, -0.16, 0), 0.1])
	return k

func w8() -> K:   # HOUSEWARMER: drum-fed grenade launcher
	var k := K.new(false)
	grip_panel(k, Color(0.3, 0.16, 0.08))
	guard(k)
	var od := Color(0.3, 0.36, 0.2)
	k.plate(0, "metal", Vector3(0.05, 0.06, 0.22), Vector3(0, 0.05, 0.0), GUN, Vector3.ZERO, 0.01)
	k.lathe(0, "paint2", [[0, 0], [0.068, 0], [0.075, 0.007], [0.075, 0.125], [0.068, 0.132], [0, 0.132]], Vector3(0, 0.05, -0.06), od, Vector3(-90, 0, 0), 26)
	for i in 6:
		var a := i * TAU / 6 + 0.5
		var q := Vector3(cos(a) * 0.045, 0.05 + sin(a) * 0.045, 0)
		k.rod(0, "metal", q + Vector3(0, 0, -0.056), q + Vector3(0, 0, -0.048), 0.018, BRASS, 14, 0.003)
		k.rod(0, "metal", q * Vector3(1.66, 1, 1) + Vector3(0, sin(a) * 0.03, -0.18), q * Vector3(1.66, 1, 1) + Vector3(0, sin(a) * 0.03, -0.075), 0.006, STEEL, 8, 0.002)
	k.lathe(0, "metal", [[0.026, 0], [0.036, 0], [0.036, 0.3], [0.044, 0.31], [0.044, 0.36], [0.04, 0.364], [0.028, 0.364], [0.027, 0.2], [0, 0.2]], Vector3(0, 0.07, -0.19), GUN.lightened(0.08), Vector3(-90, 0, 0), 24)
	k.plate(0, "metal", Vector3(0.018, 0.02, 0.42), Vector3(0, 0.125, -0.14), GUN, Vector3.ZERO, 0.004)
	k.plate(0, "metal", Vector3(0.008, 0.03, 0.012), Vector3(0, 0.145, -0.5), GUN, Vector3.ZERO, 0.002)
	k.layer("wood", 0.007, 0.02)
	k.slab(0, Vector3(0, 0.03, -0.29), Vector3(0.028, 0.022, 0.075), 0.02, Color(0.34, 0.18, 0.08))
	k.slab(0, Vector3(0, 0.02, 0.2), Vector3(0.02, 0.045, 0.1), 0.018, Color(0.34, 0.18, 0.08), Vector3(12, 0, 0))
	for s in [-1, 1]: k.text(0, "HOUSEWARMER", Vector3(0.0268 * s, 0.055, 0.045), Vector3(0, 90 * s, 0), 0.0095, Color(0.85, 0.8, 0.6))
	return k

func w9() -> K:   # LAST CALL: rail gun with glowing coils
	var k := K.new(false)
	grip_panel(k, BLACK)
	guard(k)
	var blue := Color(0.25, 0.65, 1)
	k.plate(0, "paint2", Vector3(0.062, 0.095, 0.34), Vector3(0, 0.055, 0.0), Color(0.78, 0.78, 0.74), Vector3.ZERO, 0.014)
	k.plate(0, "metal", Vector3(0.07, 0.05, 0.2), Vector3(0, 0.05, -0.02), GUN, Vector3.ZERO, 0.01)
	for y in [0.045, 0.105]:
		k.plate(0, "metal", Vector3(0.03, 0.02, 0.68), Vector3(0, y, -0.5), STEEL.darkened(0.25), Vector3.ZERO, 0.005)
	for i in 7:
		var z := -0.22 - i * 0.09
		k.lathe(0, "metal", [[0.036, 0], [0.05, 0], [0.053, 0.004], [0.053, 0.022], [0.05, 0.026], [0.036, 0.026]], Vector3(0, 0.075, z), BRASS.darkened(0.1), Vector3(-90, 0, 0), 20)
	k.rod(0, "glow", Vector3(0, 0.075, -0.16), Vector3(0, 0.075, -0.82), 0.008, blue, 10)
	for s in [-1, 1]:
		k.plate(0, "glow", Vector3(0.003, 0.012, 0.15), Vector3(0.0325 * s, 0.088, 0.05), blue, Vector3.ZERO, 0.001)
		k.text(0, "LAST CALL", Vector3(0.0362 * s, 0.05, -0.02), Vector3(0, 90 * s, 0), 0.018, Color(0.9, 0.85, 0.6))
		k.hose(0, "rubber", [Vector3(0.03 * s, 0.09, 0.12), Vector3(0.062 * s, 0.13, 0.0), Vector3(0.045 * s, 0.1, -0.2)], 0.008, RUBBER, true)
	k.lathe(0, "metal", [[0, 0], [0.042, 0], [0.046, 0.006], [0.046, 0.1], [0.04, 0.108], [0, 0.108]], Vector3(0, -0.005, -0.1), Color(0.2, 0.3, 0.4), Vector3(-90, 0, 0), 20)
	k.layer("rubber", 0.007, 0.02)
	k.slab(0, Vector3(0, 0.025, 0.24), Vector3(0.022, 0.055, 0.075), 0.018, RUBBER, Vector3(6, 0, 0))
	k.slab(0, Vector3(0, 0.02, -0.33), Vector3(0.028, 0.02, 0.07), 0.018, RUBBER)
	return k

func w11() -> K:   # LONG LEASE: bolt-action sniper rifle
	var k := K.new(false)
	grip_panel(k, Color(0.2, 0.12, 0.07))
	guard(k)
	var green := Color(0.24, 0.28, 0.2)
	k.plate(0, "metal", Vector3(0.045, 0.06, 0.34), Vector3(0, 0.07, -0.06), GUN, Vector3.ZERO, 0.01)
	k.lathe(0, "metal", [[0, 0], [0.021, 0], [0.021, 0.1], [0.014, 0.16], [0.0125, 0.72], [0.024, 0.73], [0.026, 0.84], [0.02, 0.85], [0, 0.85]], Vector3(0, 0.075, -0.23), GUN.lightened(0.05), Vector3(-90, 0, 0), 20)
	for i in 3: k.plate(0, "metal", Vector3(0.056, 0.01, 0.014), Vector3(0, 0.075, -0.985 - i * 0.03), BLACK, Vector3.ZERO, 0.002)
	k.lathe(0, "metal", [[0, 0], [0.03, 0], [0.033, 0.006], [0.033, 0.07], [0.02, 0.1], [0.02, 0.27], [0.036, 0.32], [0.036, 0.4], [0.032, 0.405], [0, 0.4]], Vector3(0, 0.155, 0.12), BLACK, Vector3(-90, 0, 0), 24)
	k.lathe(0, "visor", [[0, 0], [0.03, 0.002], [0, 0.005]], Vector3(0, 0.155, -0.279), Color(0.25, 0.4, 0.8), Vector3(-90, 0, 0), 24)
	for z in [0.03, -0.14]: k.plate(0, "metal", Vector3(0.022, 0.05, 0.03), Vector3(0, 0.12, z), STEEL.darkened(0.4), Vector3.ZERO, 0.004)
	k.rod(0, "metal", Vector3(0, 0.185, -0.05), Vector3(0, 0.2, -0.05), 0.013, GUN, 14)
	k.rod(0, "metal", Vector3(0.02, 0.08, 0.06), Vector3(0.075, 0.05, 0.075), 0.006, STEEL, 10)
	k.lathe(0, "metal", [[0, 0], [0.011, 0.004], [0.013, 0.013], [0.009, 0.023], [0, 0.026]], Vector3(0.07, 0.052, 0.074), BLACK, Vector3(0, 0, -118), 14)
	k.plate(0, "metal", Vector3(0.03, 0.08, 0.075), Vector3(0, 0.0, -0.13), GUN.darkened(0.2), Vector3(-6, 0, 0), 0.006)
	k.layer("paint2", 0.007, 0.02)
	k.slab(0, Vector3(0, 0.04, -0.28), Vector3(0.026, 0.024, 0.17), 0.018, green)
	k.slab(0, Vector3(0, 0.045, 0.2), Vector3(0.02, 0.035, 0.13), 0.016, green, Vector3(8, 0, 0))
	k.slab(0, Vector3(0, 0.02, 0.33), Vector3(0.022, 0.065, 0.035), 0.016, green)
	k.slab(0, Vector3(0, 0.1, 0.22), Vector3(0.019, 0.016, 0.07), 0.014, green)
	for s in [-1, 1]:
		k.rod(0, "metal", Vector3(0.018 * s, 0.03, -0.43), Vector3(0.022 * s, 0.022, -0.22), 0.006, STEEL.darkened(0.3), 8)
		k.text(0, "LONG LEASE", Vector3(0.0236 * s, 0.073, -0.06), Vector3(0, 90 * s, 0), 0.014, Color(0.85, 0.8, 0.6))
	return k

func scav() -> K:
	var k := K.new()
	var r: Dictionary = Rig.RIGS.scav
	var skin := Color(0.45, 0.52, 0.33)
	var coat := Color(0.33, 0.25, 0.16)
	torso(k, r, Color(0.3, 0.31, 0.24), 0.92, 0.95, 0.0, "cloth", 0.01)
	limbs(k, r, coat, Color(0.24, 0.26, 0.22), skin, 0.95, 0.95)
	fist(k, r, skin, 0.98, "skin")
	boots(k, r, Color(0.2, 0.15, 0.1), 1.0)
	var c: Vector3 = r.chest
	var hi: Vector3 = r.hips
	# Ragged open coat with a hood bunched behind the neck
	k.layer("cloth", 0.015, 0.04, 0.012, 13)
	for s in [-1, 1]:
		k.slab(K.CHEST, c + Vector3(0.115 * s, 0.09, -0.045), Vector3(0.06, 0.17, 0.09), 0.04, coat, Vector3(0, -20 * s, 0))
		k.slab(K.HIPS, hi + Vector3(0.14 * s, -0.05, 0.01), Vector3(0.038, 0.17, 0.11), 0.03, coat.darkened(0.1), Vector3(0, 0, 7 * s))
		k.slab(side(9, s), hi + Vector3(0.155 * s, -0.24, 0.03), Vector3(0.022, 0.1, 0.09), 0.018, coat.darkened(0.2), Vector3(0, 0, 9 * s))
	k.slab(K.CHEST, c + Vector3(0, 0.1, 0.085), Vector3(0.15, 0.19, 0.045), 0.04, coat)
	k.slab(K.HIPS, hi + Vector3(0, -0.06, 0.115), Vector3(0.13, 0.19, 0.03), 0.025, coat.darkened(0.12), Vector3(6, 0, 0))
	k.hose(K.CHEST, "cloth", ring(c + Vector3(0, 0.27, 0.0), 0.1, 0.098, -0.02), 0.036, coat.lightened(0.06))
	k.ell(K.CHEST, c + Vector3(0, 0.25, 0.1), Vector3(0.1, 0.075, 0.06), coat.lightened(0.05))
	# Head: bald, scarred, gas mask with two filters
	var h: Vector3 = r.skull
	k.layer("skin", 0.0085, 0.02, 0.002, 24)
	face(k, h, skin)
	neck(k, r, skin)
	k.layer("rubber", 0.0085, 0.018, 0.001)
	k.ell(K.HEAD, h + Vector3(0, -0.045, -0.065), Vector3(0.066, 0.058, 0.062), Color(0.17, 0.16, 0.14))
	k.cone(K.HEAD, h + Vector3(0, -0.05, -0.1), h + Vector3(0, -0.062, -0.155), 0.036, 0.03, Color(0.15, 0.14, 0.13))
	k.ell(K.HEAD, h + Vector3(0, 0.022, -0.06), Vector3(0.077, 0.036, 0.046), Color(0.17, 0.16, 0.14))
	for s in [-1, 1]:
		var e := h + Vector3(0.035 * s, 0.018, -0.094)
		k.lathe(K.HEAD, "metal", [[0.024, 0], [0.031, 0], [0.031, 0.016], [0.026, 0.02], [0.024, 0.02]], e, BRASS.darkened(0.25), Vector3(-90, -14 * s, 0), 18)
		k.lathe(K.HEAD, "glow", dome(0.025), e + Vector3(0, 0, -0.002), Color(1, 0.78, 0.18), Vector3(-90, -14 * s, 0), 16)
		var f := h + Vector3(0.05 * s, -0.075, -0.13)
		k.lathe(K.HEAD, "metal", [[0, 0], [0.034, 0], [0.036, 0.004], [0.036, 0.018], [0.032, 0.022], [0.036, 0.026], [0.036, 0.04], [0.03, 0.046], [0.012, 0.046], [0, 0.043]], f, Color(0.36, 0.38, 0.3), Vector3(-90, -50 * s, 0), 18)
		k.hose(K.HEAD, "leather", [h + Vector3(0.068 * s, 0.03, -0.055), h + Vector3(0.09 * s, 0.045, 0.02), h + Vector3(0.03 * s, 0.05, 0.108)], 0.008, Color(0.16, 0.11, 0.07))
	k.lathe(K.HEAD, "metal", [[0, 0], [0.024, 0], [0.026, 0.004], [0.02, 0.012], [0, 0.012]], h + Vector3(0, -0.062, -0.155), STEEL.darkened(0.4), Vector3(-80, 0, 0), 16)
	for i in 13:   # mohawk
		var a := -0.55 + i * 0.17
		var d := Vector3(0, cos(a), sin(a))
		var p := h + Vector3(0, 0.035, 0.012) + d * Vector3(0, 0.085, 0.09)
		k.spike(K.HEAD, "cloth", p + Vector3(0.004 * (i % 3 - 1), 0, 0), p + d * (0.085 + 0.02 * (i % 2)) + Vector3(0.012 * (i % 3 - 1), 0, 0.02), 0.014, Color(0.8, 0.13, 0.08))
	# Scrap armour and kit
	k.plate(3, "metal", Vector3(0.15, 0.02, 0.17), r.sh + Vector3(0.035, 0.075, 0), Color(0.45, 0.3, 0.2), Vector3(0, 0, -24), 0.008)
	k.plate(3, "metal", Vector3(0.13, 0.018, 0.16), r.sh + Vector3(0.085, 0.01, 0), Color(0.4, 0.27, 0.19), Vector3(0, 0, -55), 0.008)
	for i in 3: k.spike(3, "metal", r.sh + Vector3(0.045, 0.085, -0.05 + i * 0.05), r.sh + Vector3(0.085, 0.16, -0.05 + i * 0.05), 0.012, STEEL)
	k.hose(K.CHEST, "leather", [c + Vector3(0.14, 0.24, -0.07), c + Vector3(0.04, 0.12, -0.142), c + Vector3(-0.09, -0.02, -0.135), c + Vector3(-0.16, -0.1, -0.03)], 0.016, Color(0.17, 0.12, 0.08))
	for i in 6:   # shells in the bandolier
		var p := (c + Vector3(0.105, 0.2, -0.115)).lerp(c + Vector3(-0.09, -0.02, -0.15), i / 5.0) + Vector3(0, 0, -0.018)
		k.rod(K.CHEST, "paint2", p + Vector3(-0.018, 0.02, 0), p + Vector3(0.018, -0.02, 0), 0.0105, Color(0.65, 0.12, 0.08), 10)
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.05, 0), 0.155, 0.122), 0.018, Color(0.2, 0.14, 0.09))
	pouch(k, K.HIPS, hi + Vector3(-0.1, 0.02, -0.12), Vector3(0.07, 0.08, 0.04), Color(0.3, 0.24, 0.15), Vector3(0, 30, 0))
	for s in [-1, 1]:
		k.plate(side(10, s), "metal", Vector3(0.09, 0.12, 0.018), m(r.kn, s) + Vector3(0, -0.01, -0.07), Color(0.42, 0.33, 0.25), Vector3(-6, 0, 6 * s), 0.008)
		k.hose(side(4, s), "cloth", ring(m(r.el, s).lerp(m(r.ha, s), 0.72), 0.042, 0.042), 0.014, Color(0.55, 0.5, 0.42))
		k.hose(side(4, s), "cloth", ring(m(r.el, s).lerp(m(r.ha, s), 0.82), 0.039, 0.039), 0.013, Color(0.5, 0.46, 0.38))
	return k

func muscle(k: K, r: Dictionary, skin: Color, w: float) -> void:
	## Bare, heavily built upper body.
	var c: Vector3 = r.chest
	var hi: Vector3 = r.hips
	k.layer("skin", 0.017, 0.035, 0.004, 12)
	k.ell(K.HIPS, hi.lerp(c, 0.4), Vector3(0.165 * w, 0.16, 0.13 * w), skin)
	k.ell(K.CHEST, c + Vector3(0, 0.12, 0.02), Vector3(0.2 * w, 0.19, 0.13 * w), skin)
	for s in [-1, 1]:
		k.ell(K.CHEST, c + Vector3(0.095 * s * w, 0.155, -0.085 * w), Vector3(0.105 * w, 0.085, 0.06 * w), skin, Vector3(0, 0, 12 * s))
		k.ell(K.CHEST, c + Vector3(0.135 * s * w, 0.05, 0.05 * w), Vector3(0.075 * w, 0.16, 0.075 * w), skin, Vector3(0, 0, -12 * s))
		k.ell(K.CHEST, c + Vector3(0.085 * s * w, 0.18, 0.1 * w), Vector3(0.1 * w, 0.12, 0.06 * w), skin)
		k.cone(K.CHEST, c + Vector3(0.03 * s, 0.33, 0.04), m(r.sh, s) + Vector3(-0.02 * s, 0.05, 0.01), 0.075 * w, 0.075 * w, skin)
		for i in 3:
			k.ell(K.HIPS if i else K.CHEST, c + Vector3(0.04 * s * w, 0.015 - i * 0.078, -0.115 * w), Vector3(0.042 * w, 0.038, 0.03 * w), skin.lightened(0.03))
		for i in 3:
			k.ell(K.CHEST, c + Vector3(0.135 * s * w, 0.04 - i * 0.045, -0.07 * w), Vector3(0.03, 0.016, 0.04) * w, skin, Vector3(20, 0, 25 * s))

func brute() -> K:
	var k := K.new()
	var r: Dictionary = Rig.RIGS.brute
	var skin := Color(0.62, 0.25, 0.2)
	muscle(k, r, skin, 1.25)
	limbs(k, r, skin, Color(0.2, 0.18, 0.17), skin, 1.75, 1.35)
	fist(k, r, skin.darkened(0.1), 1.65, "skin")
	boots(k, r, Color(0.15, 0.12, 0.1), 1.3, true)
	var c: Vector3 = r.chest
	var h: Vector3 = r.skull
	# Low head, huge underbite, tusks, horns
	k.layer("skin", 0.01, 0.03, 0.003, 20)
	k.cone(K.CHEST, c + Vector3(0, 0.28, 0.03), h + Vector3(0, -0.03, 0.03), 0.13, 0.1, skin)
	k.ell(K.HEAD, h + Vector3(0, 0.04, 0.02), Vector3(0.09, 0.09, 0.105), skin)
	k.ell(K.HEAD, h + Vector3(0, -0.05, -0.055), Vector3(0.088, 0.055, 0.078), skin.lightened(0.04))
	k.ell(K.HEAD, h + Vector3(0, 0.052, -0.075), Vector3(0.075, 0.02, 0.032), skin.darkened(0.12), Vector3(14, 0, 0))
	k.ell(K.HEAD, h + Vector3(0, 0.0, -0.105), Vector3(0.028, 0.022, 0.022), skin.lightened(0.05))
	k.carve(h + Vector3(0, -0.022, -0.135), Vector3(0.062, 0.012, 0.03))
	for s in [-1, 1]:
		k.carve(h + Vector3(0.036 * s, 0.03, -0.108), Vector3(0.021, 0.012, 0.02))
		k.ell(K.HEAD, h + Vector3(0.09 * s, 0.01, 0.02), Vector3(0.012, 0.03, 0.022), skin)
		k.lathe(K.HEAD, "glow", dome(0.015), h + Vector3(0.036 * s, 0.028, -0.084), Color(1, 0.62, 0.12), Vector3(-90, 0, 0), 12)
		k.spike(K.HEAD, "bone", h + Vector3(0.05 * s, -0.035, -0.12), h + Vector3(0.062 * s, 0.045, -0.145), 0.013, Color(0.85, 0.78, 0.6))
		for i in 3: k.spike(K.HEAD, "bone", h + Vector3((0.01 + i * 0.013) * s, -0.036, -0.128 + i * 0.003), h + Vector3((0.01 + i * 0.013) * s, -0.012, -0.131 + i * 0.003), 0.006, Color(0.85, 0.78, 0.6))
		var a := h + Vector3(0.065 * s, 0.09, 0.0)   # curved horns
		k.lathe(K.HEAD, "bone", [[0.038, 0], [0.038, 0.012], [0.031, 0.018], [0.027, 0.07]], a, Color(0.35, 0.28, 0.2), Vector3(0, 0, -58 * s), 14)
		k.spike(K.HEAD, "bone", a + Vector3(0.056 * s, 0.034, 0), a + Vector3(0.085 * s, 0.17, -0.05), 0.0265, Color(0.62, 0.53, 0.38))
	# Harness, chain, spiked gauntlets
	var hi: Vector3 = r.hips
	for s in [-1, 1]:
		k.hose(K.CHEST, "leather", [c + Vector3(0.0, 0.06, -0.185), c + Vector3(0.13 * s, 0.2, -0.17), c + Vector3(0.17 * s, 0.35, -0.02), c + Vector3(0.12 * s, 0.25, 0.17)], 0.022, Color(0.16, 0.1, 0.07))
		k.hose(K.CHEST, "leather", [c + Vector3(0.0, 0.06, -0.185), c + Vector3(0.15 * s, -0.02, -0.14), c + Vector3(0.22 * s, 0.0, 0.03), c + Vector3(0.08 * s, 0.06, 0.16)], 0.02, Color(0.16, 0.1, 0.07))
		var F := side(4, s)
		var el := m(r.el, s); var ha := m(r.ha, s)
		var ax := (ha - el).normalized()
		k.lathe(F, "metal", [[0.075, 0], [0.09, 0], [0.092, 0.008], [0.088, 0.02], [0.074, 0.15], [0.078, 0.158], [0.078, 0.172], [0.06, 0.172]], ha + Vector3(0, 0.02, 0), Color(0.36, 0.34, 0.33), Vector3.ZERO, 20)
		for i in 5:
			var an := i * TAU / 5
			var d := Vector3(cos(an), 0, sin(an))
			k.spike(F, "metal", ha + d * 0.078 + Vector3(0, 0.1, 0), ha + d * 0.165 + Vector3(0, 0.075, 0), 0.016, STEEL)
		k.plate(side(5, s), "metal", Vector3(0.05, 0.05, 0.16), ha + Vector3(0.03 * s, -0.15, 0), STEEL.darkened(0.2), Vector3.ZERO, 0.012)
		for i in 4: k.spike(side(5, s), "metal", ha + Vector3(0.03 * s, -0.165, -0.056 + i * 0.037), ha + Vector3(0.036 * s, -0.24, -0.06 + i * 0.04), 0.013, STEEL)
		k.lathe(side(3, s), "metal", [[0.0, 0.05], [0.05, 0.045], [0.1, 0.02], [0.125, -0.02], [0.128, -0.035], [0.118, -0.035]], m(r.sh, s) + Vector3(0.035 * s, 0.09, 0), Color(0.33, 0.31, 0.3), Vector3(0, 0, -30 * s), 20)
	k.lathe(K.CHEST, "metal", [[0, 0], [0.05, 0], [0.052, 0.006], [0.046, 0.018], [0.03, 0.02], [0.026, 0.014], [0, 0.014]], c + Vector3(0, 0.06, -0.178), BRASS.darkened(0.2), Vector3(-90, 0, 0), 18)
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.07, 0), 0.225, 0.185), 0.032, Color(0.2, 0.13, 0.08))
	k.lathe(K.HIPS, "bone", [[0, 0], [0.05, 0.0], [0.058, 0.012], [0.05, 0.03], [0.03, 0.042], [0, 0.045]], hi + Vector3(0, 0.07, -0.2), Color(0.8, 0.74, 0.6), Vector3(-90, 0, 0), 16)
	for i in 14:   # chain draped from the belt
		var t := i / 13.0
		var p := hi + Vector3(lerpf(-0.19, 0.03, t), 0.05 - sin(t * PI) * 0.13, -0.12 - sin(t * PI * 0.8) * 0.085)
		k.hose(K.HIPS, "metal", [p + Vector3(0.012, 0, 0), p + Vector3(0, 0.007 if i % 2 else 0.0, 0.0 if i % 2 else 0.007), p - Vector3(0.012, 0, 0), p - Vector3(0, 0.007 if i % 2 else 0.0, 0.0 if i % 2 else 0.007), p + Vector3(0.012, 0, 0)], 0.0035, STEEL)
	return k

func foreman() -> K:
	var k := K.new()
	var r: Dictionary = Rig.RIGS.foreman
	var skin := Color(0.66, 0.42, 0.32)
	var shirt := Color(0.24, 0.27, 0.34)
	var hiviz := Color(0.95, 0.42, 0.05)
	torso(k, r, shirt, 1.5, 1.45, 0.11)
	limbs(k, r, shirt, Color(0.25, 0.23, 0.2), skin, 1.55, 1.45)
	boots(k, r, Color(0.42, 0.28, 0.13), 1.4, true)
	var c: Vector3 = r.chest
	var hi: Vector3 = r.hips
	k.layer("cloth", 0.017, 0.03, 0.006)   # high-visibility vest
	for s in [-1, 1]:
		k.slab(K.CHEST, c + Vector3(0.15 * s, 0.07, -0.13), Vector3(0.095, 0.21, 0.075), 0.06, hiviz, Vector3(0, -20 * s, 0))
		k.slab(K.HIPS, hi + Vector3(0.17 * s, 0.13, -0.12), Vector3(0.09, 0.1, 0.09), 0.06, hiviz.darkened(0.08), Vector3(0, -22 * s, 0))
		k.slab(K.CHEST, c + Vector3(0.12 * s, 0.08, 0.13), Vector3(0.12, 0.23, 0.07), 0.05, hiviz)
		k.plate(K.CHEST, "paint2", Vector3(0.036, 0.3, 0.01), c + Vector3(0.155 * s, 0.1, -0.211), Color(0.75, 0.8, 0.55), Vector3(0, -20 * s, 0), 0.003)
	k.layer("skin", 0.0115, 0.026, 0.002, 18)
	var h: Vector3 = r.skull
	face(k, h, skin, 1.25)
	k.ell(K.HEAD, h + Vector3(0, -0.1, -0.03), Vector3(0.1, 0.06, 0.085), skin)
	neck(k, r, skin, 1.7)
	eyes(k, h, 1.25, Color(1, 0.35, 0.1), true)
	k.layer("cloth", 0.009, 0.016, 0.005, 26)   # moustache and stubble
	for s in [-1, 1]: k.cone(K.HEAD, h + Vector3(0.006 * s, -0.05, -0.132), h + Vector3(0.075 * s, -0.085, -0.105), 0.02, 0.009, Color(0.2, 0.12, 0.07))
	k.rod(K.HEAD, "leather", h + Vector3(0.028, -0.078, -0.11), h + Vector3(0.05, -0.09, -0.2), 0.011, Color(0.32, 0.19, 0.1), 10)
	k.rod(K.HEAD, "glow", h + Vector3(0.05, -0.09, -0.2), h + Vector3(0.0525, -0.0915, -0.212), 0.0115, Color(1, 0.4, 0.1), 10)
	# Hard hat
	var y := Color(0.96, 0.7, 0.05)
	k.lathe(K.HEAD, "paint2", [[0.17, 0], [0.176, 0.006], [0.17, 0.012], [0.135, 0.018], [0.13, 0.06], [0.112, 0.1], [0.075, 0.13], [0.03, 0.143], [0, 0.145]], h + Vector3(0, 0.06, 0.005), y, Vector3(4, 0, 0), 30)
	k.plate(K.HEAD, "paint2", Vector3(0.15, 0.012, 0.09), h + Vector3(0, 0.064, -0.17), y, Vector3(8, 0, 0), 0.006)
	for x in [-0.045, 0.0, 0.045]: k.hose(K.HEAD, "paint2", [h + Vector3(x, 0.09, -0.12), h + Vector3(x, 0.17, -0.07), h + Vector3(x, 0.2, 0.01), h + Vector3(x, 0.165, 0.09), h + Vector3(x, 0.09, 0.13)], 0.012, y.darkened(0.08))
	k.lathe(K.HEAD, "metal", [[0, 0], [0.03, 0], [0.034, 0.01], [0.03, 0.04], [0.024, 0.04]], h + Vector3(0, 0.12, -0.125), STEEL.darkened(0.3), Vector3(-80, 0, 0), 16)
	k.lathe(K.HEAD, "glow", dome(0.026), h + Vector3(0, 0.127, -0.162), Color(1, 0.95, 0.75), Vector3(-80, 0, 0), 14)
	# Reactor in the chest
	k.lathe(K.CHEST, "metal", [[0.055, 0], [0.105, 0], [0.108, 0.01], [0.1, 0.035], [0.08, 0.045], [0.066, 0.03], [0.055, 0.03]], c + Vector3(0, 0.05, -0.215), STEEL.darkened(0.35), Vector3(-90, 0, 0), 24)
	k.lathe(K.CHEST, "glow", dome(0.064), c + Vector3(0, 0.05, -0.22), Color(1, 0.36, 0.06), Vector3(-90, 0, 0), 20)
	for i in 8: k.bolt(K.CHEST, c + Vector3(cos(i * TAU / 8) * 0.093, 0.05 + sin(i * TAU / 8) * 0.093, -0.253), Vector3(0, 0, -1), 0.009)
	for s in [-1, 1]:
		k.hose(K.CHEST, "rubber", [c + Vector3(0.09 * s, 0.02, -0.23), c + Vector3(0.24 * s, -0.04, -0.2), c + Vector3(0.3 * s, 0.05, 0.02), c + Vector3(0.18 * s, 0.16, 0.2)], 0.023, RUBBER, true)
		# Rocket-launcher forearms
		var F := side(4, s)
		var e := m(r.el, s)
		var d := (m(r.ha, s) - e)
		k.lathe(F, "metal", [[0.06, 0.06], [0.105, 0.05], [0.112, 0.04], [0.112, -0.1], [0.118, -0.105], [0.118, -0.14], [0.112, -0.145], [0.108, -0.36], [0.122, -0.365], [0.122, -0.42], [0.112, -0.43], [0.085, -0.43], [0.085, -0.3], [0, -0.3]].map(func(q): return [q[0], -q[1]]), e, Color(0.38, 0.4, 0.36), Vector3(180, 0, 0), 24)
		k.lathe(F, "glow", [[0, 0], [0.08, 0]], e + Vector3(0, -0.31, 0), Color(1, 0.35, 0.05), Vector3(180, 0, 0), 18)
		for i in 6: k.bolt(F, e + Vector3(cos(i * TAU / 6) * 0.118, -0.122, sin(i * TAU / 6) * 0.118), Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6)), 0.009)
		k.plate(F, "paint2", Vector3(0.06, 0.16, 0.05), e + Vector3(0.1 * s, -0.24, 0), y, Vector3.ZERO, 0.012)
		k.hose(F, "rubber", [e + Vector3(0, -0.02, 0.1), e + Vector3(0, -0.12, 0.165), e + Vector3(0, -0.28, 0.12)], 0.018, RUBBER, true)
	k.hose(K.HIPS, "leather", ring(hi + Vector3(0, 0.05, -0.03), 0.25, 0.235), 0.032, Color(0.33, 0.21, 0.12))
	k.plate(K.HIPS, "metal", Vector3(0.1, 0.075, 0.02), hi + Vector3(0, 0.05, -0.29), BRASS)
	pouch(k, K.HIPS, hi + Vector3(0.2, 0.0, -0.16), Vector3(0.1, 0.12, 0.06), Color(0.35, 0.23, 0.13), Vector3(0, -50, 0))
	k.rod(K.HIPS, "wood", hi + Vector3(-0.24, 0.05, -0.08), hi + Vector3(-0.27, -0.18, -0.08), 0.014, Color(0.5, 0.33, 0.17))
	k.plate(K.HIPS, "metal", Vector3(0.04, 0.04, 0.12), hi + Vector3(-0.24, 0.08, -0.08), STEEL)
	return k

func welder() -> K:
	var k := K.new()
	var r: Dictionary = Rig.RIGS.welder
	var over := Color(0.22, 0.27, 0.36)
	var hide := Color(0.42, 0.26, 0.13)
	torso(k, r, over, 1.18, 1.15, 0.03)
	limbs(k, r, over, over.darkened(0.15), SKIN, 1.2, 1.12)
	fist(k, r, hide, 1.25)
	boots(k, r, Color(0.2, 0.15, 0.11), 1.12, true)
	var c: Vector3 = r.chest
	var hi: Vector3 = r.hips
	k.layer("leather", 0.015, 0.03, 0.006, 12)   # apron
	k.slab(K.CHEST, c + Vector3(0, 0.05, -0.135), Vector3(0.14, 0.17, 0.028), 0.024, hide)
	k.slab(K.HIPS, hi + Vector3(0, -0.03, -0.14), Vector3(0.165, 0.17, 0.028), 0.024, hide.darkened(0.08), Vector3(-3, 0, 0))
	k.slab(K.HIPS, hi + Vector3(0, -0.24, -0.142), Vector3(0.15, 0.09, 0.016), 0.014, hide.darkened(0.25), Vector3(-5, 0, 0))
	k.layer("cloth", 0.012, 0.03, 0.003)
	neck(k, r, BLACK, 1.3)
	var h: Vector3 = r.skull
	k.ell(K.HEAD, h + Vector3(0, 0.04, 0.02), Vector3(0.1, 0.1, 0.11), Color(0.3, 0.22, 0.15))
	# Welding mask: long shield, narrow glowing slot
	k.layer("metal", 0.0095, 0.02)
	k.slab(K.HEAD, h + Vector3(0, -0.01, -0.085), Vector3(0.1, 0.145, 0.055), 0.05, Color(0.2, 0.21, 0.22), Vector3(-6, 0, 0))
	k.cone(K.HEAD, h + Vector3(0, -0.1, -0.1), h + Vector3(0, -0.15, -0.09), 0.055, 0.035, Color(0.2, 0.21, 0.22))
	k.carve(h + Vector3(0, 0.035, -0.15), Vector3(0.075, 0.03, 0.022))
	k.plate(K.HEAD, "glow", Vector3(0.125, 0.036, 0.012), h + Vector3(0, 0.035, -0.128), Color(0.25, 0.9, 1), Vector3(-6, 0, 0), 0.004)
	for s in [-1, 1]:
		k.plate(K.HEAD, "metal", Vector3(0.014, 0.075, 0.016), h + Vector3(0.075 * s, 0.035, -0.142), STEEL.darkened(0.2), Vector3(-6, 0, 0))
		k.lathe(K.HEAD, "metal", [[0, 0], [0.026, 0], [0.026, 0.012], [0.016, 0.018], [0, 0.018]], h + Vector3(0.102 * s, 0.03, -0.01), BRASS, Vector3(0, 0, -90 * s), 14)
		# Gas bottles on the back
		k.lathe(K.CHEST, "paint2", [[0, 0], [0.06, 0], [0.075, 0.02], [0.075, 0.36], [0.066, 0.4], [0.03, 0.43], [0.022, 0.44], [0.022, 0.47], [0, 0.47]], c + Vector3(0.082 * s, -0.12, 0.23), Color(0.7, 0.12, 0.07) if s > 0 else Color(0.85, 0.6, 0.08), Vector3.ZERO, 20)
		k.hose(K.CHEST, "metal", ring(c + Vector3(0.082 * s, 0.02, 0.23), 0.077, 0.077), 0.008, STEEL)
		k.hose(K.CHEST, "metal", ring(c + Vector3(0.082 * s, 0.17, 0.23), 0.077, 0.077), 0.008, STEEL)
		k.hose(K.CHEST, "leather", [c + Vector3(0.1 * s, 0.2, -0.15), c + Vector3(0.13 * s, 0.31, -0.02), c + Vector3(0.1 * s, 0.24, 0.15)], 0.017, Color(0.2, 0.13, 0.08))
	k.hose(K.CHEST, "rubber", [c + Vector3(0.08, 0.34, 0.23), c + Vector3(0.24, 0.3, 0.2), c + Vector3(0.3, 0.05, 0.08), c + Vector3(0.22, -0.1, -0.12)], 0.016, Color(0.5, 0.1, 0.06), true)
	pouch(k, K.HIPS, hi + Vector3(-0.2, 0.0, 0.0), Vector3(0.09, 0.11, 0.05), hide, Vector3(0, 90, 0))
	return k

func suit() -> K:
	var k := K.new()
	var r: Dictionary = Rig.RIGS.suit
	var cl := Color(0.13, 0.14, 0.18)
	var shirt := Color(0.85, 0.84, 0.8)
	torso(k, r, cl, 1.08, 1.0, 0.0, "cloth", 0.003)
	limbs(k, r, cl, cl, SKIN, 1.05, 0.98)
	fist(k, r, Color(0.1, 0.1, 0.1), 1.0)
	boots(k, r, Color(0.07, 0.06, 0.06), 0.96)
	var c: Vector3 = r.chest
	var hi: Vector3 = r.hips
	k.layer("cloth", 0.012, 0.02, 0.0015)
	k.slab(K.CHEST, c + Vector3(0, 0.12, -0.1), Vector3(0.05, 0.15, 0.03), 0.02, shirt)
	k.cone(K.CHEST, c + Vector3(0, 0.24, -0.02), c + Vector3(0, 0.3, 0.0), 0.075, 0.066, shirt)
	k.layer("cloth", 0.011, 0.014, 0.002)
	for s in [-1, 1]:
		k.slab(K.CHEST, c + Vector3(0.062 * s, 0.14, -0.13), Vector3(0.028, 0.13, 0.012), 0.01, cl.lightened(0.08), Vector3(0, -12 * s, 14 * s))
		k.slab(K.HIPS, hi + Vector3(0.09 * s, -0.03, -0.09), Vector3(0.08, 0.13, 0.04), 0.03, cl, Vector3(0, -14 * s, 4 * s))
		k.slab(K.HIPS, hi + Vector3(0.09 * s, -0.04, 0.09), Vector3(0.085, 0.14, 0.04), 0.03, cl)
		k.rod(side(4, s), "cloth", m(r.ha, s) + Vector3(0, 0.03, 0), m(r.ha, s) + Vector3(0, 0.055, 0), 0.041, shirt, 18)
	k.slab(K.CHEST, c + Vector3(0, 0.08, -0.137), Vector3(0.02, 0.13, 0.008), 0.007, Color(0.55, 0.05, 0.05))
	k.slab(K.CHEST, c + Vector3(0, 0.225, -0.128), Vector3(0.018, 0.016, 0.013), 0.01, Color(0.5, 0.05, 0.05))
	var h: Vector3 = r.skull
	k.layer("skin", 0.0085, 0.02, 0.001, 20)
	face(k, h, SKIN)
	neck(k, r, SKIN, 1.15)
	k.layer("cloth", 0.0085, 0.02, 0.003, 30)
	k.ell(K.HEAD, h + Vector3(0, 0.062, 0.022), Vector3(0.08, 0.072, 0.092), Color(0.1, 0.07, 0.05))
	k.carve(h + Vector3(0, 0.02, -0.08), Vector3(0.075, 0.055, 0.06))
	for s in [-1, 1]:   # sunglasses with a lit edge, earpiece
		k.plate(K.HEAD, "gloss", Vector3(0.055, 0.032, 0.01), h + Vector3(0.033 * s, 0.01, -0.1), BLACK, Vector3(-4, -10 * s, 0), 0.006)
		k.plate(K.HEAD, "glow", Vector3(0.05, 0.004, 0.012), h + Vector3(0.033 * s, 0.0, -0.1), Color(1, 0.12, 0.1), Vector3(-4, -10 * s, 0), 0.001)
		k.rod(K.HEAD, "rubber", h + Vector3(0.062 * s, 0.018, -0.09), h + Vector3(0.082 * s, 0.012, 0.01), 0.004, BLACK, 6)
	k.hose(K.HEAD, "rubber", [h + Vector3(0.084, -0.01, 0.015), h + Vector3(0.075, -0.06, 0.04), h + Vector3(0.05, -0.11, 0.05)], 0.004, Color(0.8, 0.8, 0.8), true)
	k.plate(K.CHEST, "metal", Vector3(0.03, 0.018, 0.006), c + Vector3(-0.115, 0.18, -0.118), BRASS, Vector3(0, 18, 0), 0.003)
	return k

func landlord() -> K:
	var k := K.new()
	var r: Dictionary = Rig.RIGS.landlord
	var skin := Color(0.72, 0.5, 0.42)
	var velvet := Color(0.36, 0.05, 0.12)
	torso(k, r, velvet, 1.75, 1.7, 0.16, "cloth", 0.005)
	limbs(k, r, velvet, Color(0.12, 0.11, 0.12), skin, 1.6, 1.4)
	fist(k, r, Color(0.88, 0.86, 0.82), 1.6)
	var c: Vector3 = r.chest
	var h: Vector3 = r.skull
	k.layer("cloth", 0.014, 0.03, 0.002)
	k.ell(K.CHEST, c + Vector3(0, 0.0, -0.2), Vector3(0.13, 0.26, 0.09), Color(0.85, 0.82, 0.75))
	k.layer("cloth", 0.013, 0.02, 0.012, 22)   # fur collar
	for s in [-1, 1]: k.hose(K.CHEST, "cloth", [c + Vector3(0.1 * s, -0.05, -0.28), c + Vector3(0.17 * s, 0.14, -0.22), c + Vector3(0.17 * s, 0.3, -0.06), c + Vector3(0.0, 0.33, 0.12)], 0.052, Color(0.86, 0.82, 0.72))
	k.cone(K.CHEST, c + Vector3(0, 0.29, 0.08), c + Vector3(0, 0.31, 0.06), 0.09, 0.09, Color(0.8, 0.76, 0.66))
	k.layer("skin", 0.0105, 0.028, 0.0015, 16)
	face(k, h, skin, 1.3)
	for s in [-1, 1]: k.ell(K.HEAD, h + Vector3(0.062 * s, -0.062, -0.055), Vector3(0.05, 0.052, 0.05), skin.lightened(0.03))
	k.ell(K.HEAD, h + Vector3(0, -0.125, -0.02), Vector3(0.115, 0.05, 0.1), skin)
	neck(k, r, skin, 2.0)
	eyes(k, h, 1.3, Color(0.2, 0.3, 0.15))
	k.layer("cloth", 0.008, 0.012, 0.002, 26)
	for s in [-1, 1]:
		k.cone(K.HEAD, h + Vector3(0.008 * s, -0.05, -0.138), h + Vector3(0.07 * s, -0.058, -0.128), 0.014, 0.01, Color(0.75, 0.72, 0.68))
		k.cone(K.HEAD, h + Vector3(0.07 * s, -0.058, -0.128), h + Vector3(0.1 * s, -0.02, -0.115), 0.01, 0.004, Color(0.75, 0.72, 0.68))
	k.hose(K.HEAD, "metal", ring(Vector3.ZERO, 0.03, 0.03).map(func(p): return h + Vector3(0.039 + p.x, 0.012 + p.z, -0.118)), 0.004, BRASS)
	k.hose(K.HEAD, "metal", [h + Vector3(0.069, 0.01, -0.118), h + Vector3(0.12, -0.12, -0.12), c + Vector3(0.12, 0.12, -0.27)], 0.003, BRASS)
	# Top hat
	k.lathe(K.HEAD, "cloth", [[0.13, 0], [0.205, 0.0], [0.21, 0.006], [0.205, 0.012], [0.128, 0.016], [0.122, 0.12], [0.138, 0.29], [0.134, 0.297], [0, 0.297]], h + Vector3(0, 0.085, 0.005), Color(0.07, 0.065, 0.075), Vector3(7, 0, -5), 32)
	k.lathe(K.HEAD, "cloth", [[0.1275, 0], [0.131, 0.002], [0.13, 0.042], [0.1235, 0.044]], h + Vector3(0, 0.103, 0.005), Color(0.6, 0.08, 0.12), Vector3(7, 0, -5), 32)
	for i in 3: k.lathe(K.CHEST, "metal", dome(0.014), c + Vector3(0, 0.12 - i * 0.12, -0.288 + absf(i - 1) * 0.012), BRASS, Vector3(-90, 0, 0), 12)
	k.text(K.CHEST, "RENT", c + Vector3(0.0, 0.2, -0.29), Vector3(-10, 180, 0), 0.045, BRASS)
	return k

func drone() -> K:
	var k := K.new(false)
	var C := Vector3(0, 0.45, 0)
	var shell := Color(0.46, 0.48, 0.5)
	k.layer("metal", 0.012, 0.03, 0.0)
	k.ell(0, C + Vector3(0, 0.03, 0.03), Vector3(0.3, 0.21, 0.33), shell)
	k.ell(0, C + Vector3(0, 0.12, 0.12), Vector3(0.14, 0.14, 0.22), shell.darkened(0.15))
	k.carve(C + Vector3(0, 0.0, -0.33), Vector3(0.17, 0.13, 0.14))
	k.carve(C + Vector3(0, 0.25, 0.1), Vector3(0.012, 0.07, 0.4))
	k.lathe(0, "metal", [[0.08, 0], [0.15, 0], [0.156, 0.01], [0.15, 0.06], [0.13, 0.08], [0.112, 0.06], [0.1, 0.03]], C + Vector3(0, 0, -0.2), GUN, Vector3(-90, 0, 0), 28)
	k.lathe(0, "glow", dome(0.1), C + Vector3(0, 0, -0.2), Color(1, 0.12, 0.08), Vector3(-90, 0, 0), 24)
	k.lathe(0, "gloss", dome(0.042), C + Vector3(0, 0, -0.27), BLACK, Vector3(-90, 0, 0), 16)
	for i in 8: k.bolt(0, C + Vector3(cos(i * TAU / 8) * 0.14, sin(i * TAU / 8) * 0.14, -0.268), Vector3(0, 0, -1), 0.009)
	for s in [-1, 1]:
		# Ducted rotors on arms
		k.plate(0, "metal", Vector3(0.2, 0.035, 0.08), C + Vector3(0.35 * s, 0.07, 0), GUN, Vector3(0, 0, 10 * s), 0.01)
		k.lathe(0, "metal", [[0.12, 0], [0.165, 0], [0.172, 0.012], [0.172, 0.075], [0.16, 0.09], [0.135, 0.09], [0.125, 0.06], [0.12, 0]], C + Vector3(0.5 * s, 0.05, 0), shell.darkened(0.1), Vector3(0, 0, 8 * s), 26)
		k.lathe(0, "glow", [[0.01, 0], [0.118, 0], [0.118, 0.012]], C + Vector3(0.5 * s, 0.052, 0), Color(0.25, 0.65, 1), Vector3(180, 0, 8 * s), 22)
		for i in 3: k.plate(0, "metal", Vector3(0.24, 0.006, 0.03), C + Vector3(0.5 * s, 0.1, 0), STEEL, Vector3(14, i * 60, 0), 0.002)
		k.hose(0, "rubber", [C + Vector3(0.18 * s, 0.14, 0.1), C + Vector3(0.32 * s, 0.24, 0.1), C + Vector3(0.45 * s, 0.13, 0.08)], 0.014, RUBBER, true)
		# Under-slung plasma guns
		k.plate(0, "metal", Vector3(0.06, 0.07, 0.24), C + Vector3(0.16 * s, -0.19, -0.08), GUN, Vector3.ZERO, 0.012)
		k.rod(0, "metal", C + Vector3(0.16 * s, -0.19, -0.18), C + Vector3(0.16 * s, -0.19, -0.42), 0.02, STEEL)
		k.lathe(0, "metal", [[0.018, 0], [0.03, 0], [0.034, 0.01], [0.034, 0.05], [0.028, 0.06], [0.018, 0.06]], C + Vector3(0.16 * s, -0.19, -0.38), GUN, Vector3(-90, 0, 0), 16)
		k.rod(0, "glow", C + Vector3(0.16 * s, -0.19, -0.435), C + Vector3(0.16 * s, -0.19, -0.441), 0.017, Color(0.35, 0.8, 1))
		k.plate(0, "paint2", Vector3(0.012, 0.09, 0.16), C + Vector3(0.292 * s, 0.03, 0.08), Color(0.85, 0.55, 0.06), Vector3(0, 6 * s, -8 * s), 0.005)
		k.rod(0, "rubber", C + Vector3(0.07 * s, 0.22, 0.2), C + Vector3(0.12 * s, 0.46, 0.26), 0.005, BLACK, 6)
		k.lathe(0, "glow", dome(0.012), C + Vector3(0.12 * s, 0.46, 0.26), Color(1, 0.15, 0.1), Vector3.ZERO, 10)
	for i in 5: k.plate(0, "rubber", Vector3(0.16, 0.012, 0.02), C + Vector3(0, 0.1 - i * 0.03, 0.345 - absf(i - 1.5) * 0.006), BLACK)
	return k

func mech() -> K:
	## The Landlord's walking throne. Built at 1:1, origin at the hull centre.
	var k := K.new(false)
	var hull := Color(0.2, 0.2, 0.23)
	k.lathe(0, "metal", [[0, -0.7], [0.55, -0.68], [0.95, -0.42], [1.25, -0.1], [1.32, 0.0], [1.32, 0.14], [1.24, 0.24], [0.95, 0.42], [0.86, 0.44], [0.8, 0.4], [0.72, 0.1], [0, 0.1]], Vector3.ZERO, hull, Vector3.ZERO, 40)
	k.lathe(0, "metal", [[1.3, 0], [1.37, 0.02], [1.37, 0.09], [1.3, 0.11]], Vector3(0, 0.01, 0), BRASS, Vector3.ZERO, 40)
	k.lathe(0, "glow", [[0, 0], [0.4, 0.0], [0.46, 0.05]], Vector3(0, -0.76, 0), Color(1, 0.3, 0.08), Vector3.ZERO, 28)
	for i in 20:
		var d := Vector3(cos(i * TAU / 20), 0, sin(i * TAU / 20))
		k.bolt(0, d * 1.37 + Vector3(0, 0.065, 0), d, 0.028)
	# Throne back
	k.plate(0, "leather", Vector3(1.05, 1.5, 0.22), Vector3(0, 1.05, 0.66), Color(0.42, 0.06, 0.08), Vector3(-8, 0, 0), 0.06)
	for s in [-1, 1]:
		k.plate(0, "metal", Vector3(0.12, 1.7, 0.28), Vector3(0.58 * s, 1.08, 0.66), BRASS.darkened(0.1), Vector3(-8, 0, 0), 0.03)
		k.lathe(0, "metal", [[0, 0], [0.07, 0], [0.09, 0.04], [0.1, 0.1], [0.07, 0.18], [0, 0.21]], Vector3(0.58 * s, 1.92, 0.78), BRASS, Vector3.ZERO, 20)
		k.plate(0, "metal", Vector3(0.24, 0.16, 0.8), Vector3(0.7 * s, 0.56, 0.05), hull.lightened(0.05), Vector3.ZERO, 0.04)
		# Shoulder rocket pods
		k.plate(0, "metal", Vector3(0.62, 0.62, 0.85), Vector3(1.28 * s, 0.9, 0.12), Color(0.3, 0.31, 0.28), Vector3.ZERO, 0.05)
		k.plate(0, "metal", Vector3(0.2, 0.5, 0.3), Vector3(1.05 * s, 0.45, 0.12), GUN, Vector3(0, 0, -20 * s), 0.03)
		k.plate(0, "paint2", Vector3(0.64, 0.1, 0.5), Vector3(1.28 * s, 1.2, 0.12), Color(0.85, 0.55, 0.05), Vector3.ZERO, 0.02)
		for x in 3:
			for y in 3:
				var p := Vector3(1.28 * s + (x - 1) * 0.19, 0.9 + (y - 1) * 0.19, -0.31)
				k.lathe(0, "metal", [[0.055, 0], [0.08, 0], [0.085, 0.01], [0.085, 0.05], [0.075, 0.06], [0.06, 0.06], [0.055, 0.02]], p, STEEL.darkened(0.25), Vector3(-90, 0, 0), 14)
				k.lathe(0, "paint2", [[0.05, 0], [0.03, 0.03], [0, 0.045]], p, Color(0.85, 0.2, 0.05), Vector3(-90, 0, 0), 12)
		# Belly gatlings
		k.lathe(0, "metal", [[0, 0], [0.15, 0], [0.17, 0.03], [0.17, 0.4], [0.14, 0.45], [0, 0.45]], Vector3(0.62 * s, -0.5, -0.55), GUN, Vector3(-90, 0, 0), 22)
		for i in 6:
			var d := Vector3(cos(i * TAU / 6), sin(i * TAU / 6), 0) * 0.085
			k.rod(0, "metal", Vector3(0.62 * s, -0.5, -0.95) + d, Vector3(0.62 * s, -0.5, -1.6) + d, 0.032, STEEL.darkened(0.15), 10)
		k.lathe(0, "metal", [[0.05, 0], [0.13, 0], [0.135, 0.01], [0.135, 0.05], [0.05, 0.06]], Vector3(0.62 * s, -0.5, -1.45), GUN, Vector3(-90, 0, 0), 20)
		k.hose(0, "rubber", [Vector3(0.7 * s, -0.4, -0.5), Vector3(1.1 * s, -0.5, -0.2), Vector3(0.9 * s, -0.35, 0.5)], 0.06, RUBBER, true)
		k.lathe(0, "glow", dome(0.09), Vector3(0.5 * s, 0.12, -1.22), Color(1, 0.9, 0.65), Vector3(-90, -18 * s, 0), 16)
		k.lathe(0, "metal", [[0.09, 0], [0.12, 0], [0.12, 0.08], [0.095, 0.09]], Vector3(0.5 * s, 0.12, -1.21), BRASS, Vector3(-90, -18 * s, 0), 18)
		k.lathe(0, "metal", [[0.06, 0], [0.11, 0], [0.11, 0.65], [0.13, 0.67], [0.13, 0.75], [0.08, 0.75], [0.08, 0.5]], Vector3(0.36 * s, 0.35, 1.0), GUN, Vector3(18, 0, -8 * s), 16)
	k.text(0, "NO PETS", Vector3(0, 0.05, -1.375), Vector3(0, 180, 0), 0.11, Color(0.95, 0.8, 0.4))
	return k

func mechleg() -> K:   # hip at origin, knee 1.5 along +X
	var k := K.new(false)
	var c := Color(0.26, 0.26, 0.3)
	k.lathe(0, "metal", [[0, -0.2], [0.2, -0.2], [0.23, -0.16], [0.23, 0.16], [0.2, 0.2], [0, 0.2]], Vector3.ZERO, GUN, Vector3(90, 0, 0), 24)
	k.plate(0, "metal", Vector3(1.4, 0.3, 0.26), Vector3(0.75, 0, 0), c, Vector3.ZERO, 0.05)
	k.plate(0, "paint2", Vector3(0.8, 0.08, 0.3), Vector3(0.75, 0.16, 0), Color(0.85, 0.55, 0.05), Vector3.ZERO, 0.02)
	for s in [-1, 1]:
		k.rod(0, "metal", Vector3(0.15, -0.14, 0.17 * s), Vector3(1.0, -0.2, 0.17 * s), 0.05, STEEL)
		k.rod(0, "metal", Vector3(0.9, -0.19, 0.17 * s), Vector3(1.4, -0.12, 0.17 * s), 0.032, Color(0.75, 0.76, 0.78))
		for i in 3: k.bolt(0, Vector3(0.4 + i * 0.35, 0, 0.13 * s), Vector3(0, 0, s), 0.035)
	return k

func mechshin() -> K:   # knee at origin, foot 2.2 along -Y
	var k := K.new(false)
	var c := Color(0.26, 0.26, 0.3)
	k.lathe(0, "metal", [[0, -0.18], [0.17, -0.18], [0.2, -0.15], [0.2, 0.15], [0.17, 0.18], [0, 0.18]], Vector3.ZERO, BRASS.darkened(0.15), Vector3(90, 0, 0), 24)
	k.plate(0, "metal", Vector3(0.3, 1.3, 0.24), Vector3(0, -0.7, 0), c, Vector3.ZERO, 0.05)
	k.plate(0, "metal", Vector3(0.12, 1.0, 0.3), Vector3(0.14, -0.65, 0), c.lightened(0.08), Vector3(0, 0, -3), 0.03)
	k.lathe(0, "metal", [[0.03, 0], [0.09, 0.3], [0.13, 0.7], [0.15, 0.95], [0.1, 1.0]], Vector3(0, -2.2, 0), STEEL.darkened(0.2), Vector3.ZERO, 16)
	k.rod(0, "metal", Vector3(-0.17, -0.1, 0), Vector3(-0.08, -1.4, 0), 0.04, Color(0.75, 0.76, 0.78))
	k.hose(0, "rubber", [Vector3(0, -0.1, 0.15), Vector3(-0.05, -0.7, 0.24), Vector3(0, -1.3, 0.1)], 0.035, RUBBER, true)
	return k

# --- First-person hands: grip centre at the origin, weapon points to -Z ----
func arm(k: K, wrist: Vector3, elbow: Vector3, side_: int) -> void:
	k.layer("skin", 0.0065, 0.02, 0.0012, 26)
	k.cone(0, wrist, wrist.lerp(elbow, 0.25), 0.026, 0.031, SKIN)
	k.cone(0, wrist.lerp(elbow, 0.2), elbow, 0.032, 0.05, SKIN)
	k.ell(0, wrist.lerp(elbow, 0.7) + Vector3(0.008 * side_, -0.004, 0), Vector3(0.044, 0.046, 0.09), SKIN)
	k.layer("cloth", 0.008, 0.02, 0.005, 18)
	k.cone(0, wrist.lerp(elbow, 0.78), elbow + (elbow - wrist) * 0.4, 0.056, 0.075, Color(0.5, 0.09, 0.07))
	k.hose(0, "cloth", ring_on(wrist.lerp(elbow, 0.78), (elbow - wrist).normalized(), 0.056), 0.012, Color(0.45, 0.08, 0.06))

func ring_on(c: Vector3, ax: Vector3, r: float) -> Array:
	var x := ax.cross(Vector3.UP).normalized()
	var y := ax.cross(x)
	var p := []
	for i in 9: p.append(c + (x * cos(i * TAU / 8) + y * sin(i * TAU / 8)) * r)
	return p

func finger(k: K, pts: Array, r: float, glove: Color) -> void:
	for i in pts.size() - 1:
		var last := i == pts.size() - 2
		k.cone(0, pts[i], pts[i + 1], r * (1.0 - i * 0.07), r * (0.93 - i * 0.07), SKIN.lightened(0.03) if last else glove)

func hand_r() -> K:
	var k := K.new(false)
	var g := Color(0.16, 0.13, 0.11)
	var wrist := Vector3(0.026, -0.022, 0.082)
	k.layer("leather", 0.0045, 0.012, 0.0008, 30)
	k.ell(0, Vector3(0.028, 0.0, 0.018), Vector3(0.017, 0.044, 0.036), g)
	k.ell(0, Vector3(0.012, 0.018, 0.04), Vector3(0.024, 0.026, 0.02), g)
	k.cone(0, Vector3(0.026, -0.008, 0.045), wrist, 0.027, 0.028, g)
	for i in 3:
		var y := 0.008 - i * 0.0205
		finger(k, [Vector3(0.034, y, -0.012), Vector3(0.027, y - 0.002, -0.043), Vector3(-0.012, y - 0.003, -0.05), Vector3(-0.032, y - 0.002, -0.022)], 0.0108, g)
	finger(k, [Vector3(0.034, 0.03, -0.012), Vector3(0.033, 0.033, -0.05), Vector3(0.012, 0.033, -0.074)], 0.0105, g)
	finger(k, [Vector3(0.004, 0.036, 0.038), Vector3(-0.024, 0.04, 0.018), Vector3(-0.031, 0.042, -0.018)], 0.0125, g)
	k.hose(0, "leather", ring_on(wrist, Vector3(0.1, -0.3, 1).normalized(), 0.03), 0.007, g.lightened(0.15))
	for i in 4: k.lathe(0, "metal", dome(0.0062), Vector3(0.042, 0.03 - i * 0.0205, -0.012), BRASS, Vector3(0, 0, -80), 10)
	arm(k, wrist, Vector3(0.075, -0.13, 0.36), 1)
	return k

func hand_l() -> K:
	var k := K.new(false)
	var g := Color(0.16, 0.13, 0.11)
	var wrist := Vector3(-0.045, -0.075, 0.06)
	k.layer("leather", 0.0045, 0.012, 0.0008, 30)
	k.ell(0, Vector3(-0.012, -0.05, 0.004), Vector3(0.036, 0.016, 0.044), g, Vector3(0, 0, -14))
	k.cone(0, Vector3(-0.024, -0.056, 0.03), wrist, 0.026, 0.028, g)
	for i in 4:
		var z := -0.036 + i * 0.021
		finger(k, [Vector3(0.012, -0.05, z), Vector3(0.042, -0.034, z), Vector3(0.05, 0.0, z - 0.002), Vector3(0.036, 0.02, z - 0.004)], 0.0106, g)
	finger(k, [Vector3(-0.03, -0.045, 0.012), Vector3(-0.05, -0.018, -0.008), Vector3(-0.046, 0.016, -0.03)], 0.0125, g)
	k.hose(0, "leather", ring_on(wrist, Vector3(-0.3, -0.5, 1).normalized(), 0.03), 0.007, g.lightened(0.15))
	arm(k, wrist, Vector3(-0.16, -0.23, 0.33), -1)
	k.hose(0, "leather", ring_on(wrist.lerp(Vector3(-0.16, -0.23, 0.33), 0.2), Vector3(-0.115, -0.155, 0.27).normalized(), 0.034), 0.008, BLACK)
	k.lathe(0, "metal", [[0, 0], [0.02, 0], [0.021, 0.003], [0.019, 0.009], [0, 0.009]], wrist.lerp(Vector3(-0.16, -0.23, 0.33), 0.2) + Vector3(-0.01, 0.034, 0.008), STEEL, Vector3(20, 0, 10), 18)
	return k

# --- Weapons: grip at the origin, barrel along -Z --------------------------
func screws(k: K, pts: Array, r := 0.0045) -> void:
	for p in pts:
		for s in [-1, 1]: k.bolt(0, Vector3(p.x * s, p.y, p.z), Vector3(s, 0, 0), r, STEEL.lightened(0.1))

func barrel(k: K, p: Vector3, len_: float, r: float, bore: float, col := STEEL) -> void:
	k.lathe(0, "metal", [[r * 0.98, 0], [r, 0.004], [r, len_ - 0.004], [r - 0.003, len_], [bore, len_], [bore, len_ - 0.05], [0, len_ - 0.05]], p, col, Vector3(-90, 0, 0), 22)

func grip_panel(k: K, col := Color(0.36, 0.17, 0.07)) -> void:
	k.plate(0, "metal", Vector3(0.026, 0.12, 0.05), Vector3(0, -0.03, 0.008), GUN, Vector3(-14, 0, 0), 0.008)
	for s in [-1, 1]:
		k.plate(0, "wood", Vector3(0.013, 0.1, 0.044), Vector3(0.015 * s, -0.032, 0.0085), col, Vector3(-14, 0, 0), 0.007)
		k.bolt(0, Vector3(0.022 * s, -0.012, 0.004), Vector3(s, 0, 0), 0.005, BRASS)

func guard(k: K) -> void:
	k.hose(0, "metal", [Vector3(0, 0.03, -0.03), Vector3(0, -0.004, -0.045), Vector3(0, -0.006, -0.08), Vector3(0, 0.032, -0.096)], 0.0042, GUN)
	k.hose(0, "metal", [Vector3(0, 0.032, -0.055), Vector3(0, 0.014, -0.062), Vector3(0, 0.003, -0.056)], 0.0038, STEEL)

func w0() -> K:   # boot and trouser leg, toe towards -Z
	var k := K.new(false)
	var c := Color(0.22, 0.13, 0.07)
	k.layer("leather", 0.007, 0.03, 0.002, 16)
	k.ell(0, Vector3(0, 0.0, 0.02), Vector3(0.055, 0.055, 0.075), c)
	k.ell(0, Vector3(0, -0.008, -0.1), Vector3(0.053, 0.046, 0.11), c)
	k.cone(0, Vector3(0, 0.03, 0.035), Vector3(0, 0.22, 0.07), 0.056, 0.068, c)
	k.layer("cloth", 0.01, 0.03, 0.007, 12)
	k.cone(0, Vector3(0, 0.2, 0.068), Vector3(0, 0.6, 0.17), 0.078, 0.11, Color(0.18, 0.22, 0.32))
	k.plate(0, "rubber", Vector3(0.112, 0.03, 0.33), Vector3(0, -0.053, -0.045), RUBBER, Vector3.ZERO, 0.01)
	for i in 6: k.plate(0, "rubber", Vector3(0.116, 0.014, 0.022), Vector3(0, -0.07, -0.18 + i * 0.05), RUBBER)
	k.layer("metal", 0.0065, 0.01)
	k.ell(0, Vector3(0, -0.01, -0.155), Vector3(0.056, 0.05, 0.062), STEEL)
	for i in 5:
		var y := 0.045 + i * 0.034
		var z := -0.03 + i * 0.004 - (0.02 if i == 0 else 0.0)
		k.hose(0, "cloth", [Vector3(-0.032, y - 0.008, z + 0.006), Vector3(0, y, z - 0.006), Vector3(0.032, y + 0.008, z + 0.006)], 0.0045, Color(0.75, 0.68, 0.5))
	return k

func w1() -> K:
	var k := K.new(false)
	grip_panel(k)
	guard(k)
	k.plate(0, "metal", Vector3(0.03, 0.03, 0.2), Vector3(0, 0.045, -0.06), GUN, Vector3.ZERO, 0.005)
	k.plate(0, "metal", Vector3(0.022, 0.02, 0.13), Vector3(0, 0.026, -0.12), GUN, Vector3.ZERO, 0.004)
	k.plate(0, "metal", Vector3(0.03, 0.012, 0.055), Vector3(0, -0.092, 0.024), STEEL, Vector3(-14, 0, 0), 0.004)
	barrel(k, Vector3(0, 0.076, -0.16), 0.075, 0.0125, 0.007)
	k.plate(0, "metal", Vector3(0.008, 0.024, 0.014), Vector3(0, 0.09, 0.062), GUN, Vector3(-25, 0, 0), 0.003)
	screws(k, [Vector3(0.015, 0.045, 0.02), Vector3(0.015, 0.045, -0.13)])
	k.plate(0, "metal", Vector3(0.008, 0.008, 0.03), Vector3(-0.018, 0.05, 0.01), STEEL)
	return k

func w1_slide() -> K:
	var k := K.new(false)
	k.plate(0, "metal", Vector3(0.036, 0.036, 0.235), Vector3(0, 0.078, -0.062), STEEL, Vector3.ZERO, 0.007)
	k.plate(0, "metal", Vector3(0.024, 0.01, 0.2), Vector3(0, 0.098, -0.07), STEEL.darkened(0.25), Vector3.ZERO, 0.003)
	for i in 7:
		for s in [-1, 1]: k.plate(0, "metal", Vector3(0.003, 0.026, 0.0035), Vector3(0.0185 * s, 0.077, 0.044 - i * 0.0075), GUN, Vector3(12, 0, 0), 0.001)
	k.plate(0, "metal", Vector3(0.004, 0.016, 0.05), Vector3(0.0175, 0.084, -0.045), GUN, Vector3.ZERO, 0.001)
	k.plate(0, "metal", Vector3(0.006, 0.013, 0.012), Vector3(0, 0.108, -0.165), GUN, Vector3.ZERO, 0.002)
	k.rod(0, "glow", Vector3(0, 0.111, -0.1585), Vector3(0, 0.111, -0.1575), 0.0025, Color(0.3, 1, 0.4), 8, 0.0004)
	for s in [-1, 1]:
		k.plate(0, "metal", Vector3(0.007, 0.012, 0.01), Vector3(0.007 * s, 0.108, 0.045), GUN, Vector3.ZERO, 0.002)
		k.rod(0, "glow", Vector3(0.007 * s, 0.11, 0.0505), Vector3(0.007 * s, 0.11, 0.0515), 0.0022, Color(0.3, 1, 0.4), 8, 0.0004)
		k.text(0, "SIDEWINDER", Vector3(0.0182 * s, 0.079, -0.1), Vector3(0, 90 * s, 0), 0.0095, BRASS)
	return k

func w2() -> K:
	var k := K.new(false)
	for s in [-1, 1]: barrel(k, Vector3(0.0195 * s, 0.07, -0.05), 0.62, 0.0195, 0.0145, STEEL.darkened(0.12))
	k.plate(0, "metal", Vector3(0.012, 0.007, 0.6), Vector3(0, 0.09, -0.36), GUN, Vector3.ZERO, 0.002)
	k.lathe(0, "metal", dome(0.0055), Vector3(0, 0.093, -0.65), BRASS, Vector3.ZERO, 10)
	k.plate(0, "metal", Vector3(0.062, 0.075, 0.17), Vector3(0, 0.055, 0.01), GUN.lightened(0.05), Vector3.ZERO, 0.01)
	k.plate(0, "metal", Vector3(0.084, 0.05, 0.03), Vector3(0, 0.07, -0.07), GUN, Vector3.ZERO, 0.008)
	k.plate(0, "metal", Vector3(0.018, 0.012, 0.05), Vector3(0.004, 0.098, 0.05), STEEL, Vector3(8, 14, 0), 0.004)
	for s in [-1, 1]:
		k.lathe(0, "metal", [[0, 0], [0.016, 0], [0.017, 0.002], [0.014, 0.005], [0, 0.005]], Vector3(0.031 * s, 0.06, 0.035), STEEL, Vector3(0, 0, -90 * s), 16)
		k.text(0, "DOORBELL", Vector3(0.0312 * s, 0.075, -0.01), Vector3(0, 90 * s, 0), 0.012, BRASS)
		k.plate(0, "metal", Vector3(0.008, 0.026, 0.014), Vector3(0.012 * s, 0.1, 0.09), STEEL, Vector3(-35, 0, 0), 0.003)
	k.layer("wood", 0.0075, 0.02, 0.001)
	k.cone(0, Vector3(0, 0.03, 0.07), Vector3(0, -0.03, 0.045), 0.024, 0.022, Color(0.42, 0.2, 0.08))
	k.cone(0, Vector3(0, 0.035, 0.09), Vector3(0, -0.02, 0.3), 0.024, 0.036, Color(0.42, 0.2, 0.08))
	k.slab(0, Vector3(0, -0.045, 0.32), Vector3(0.022, 0.066, 0.05), 0.02, Color(0.42, 0.2, 0.08))
	guard(k)
	screws(k, [Vector3(0.031, 0.036, 0.07), Vector3(0.031, 0.036, -0.05)])
	k.plate(0, "leather", Vector3(0.012, 0.05, 0.12), Vector3(0.037, 0.02, 0.24), Color(0.2, 0.12, 0.07), Vector3(-14, 0, 0), 0.004)
	for i in 4:
		var p := Vector3(0.046, 0.033 - i * 0.007, 0.195 + i * 0.028)
		k.rod(0, "paint2", p + Vector3(0, -0.022, 0), p + Vector3(0, 0.016, 0), 0.0098, Color(0.7, 0.1, 0.07), 12)
		k.rod(0, "metal", p + Vector3(0, 0.014, 0), p + Vector3(0, 0.026, 0), 0.0102, BRASS, 12)
	return k

func w2_pump() -> K:
	var k := K.new(false)
	k.layer("wood", 0.006, 0.012, 0.0008)
	k.slab(0, Vector3(0, 0.038, -0.36), Vector3(0.041, 0.026, 0.1), 0.02, Color(0.42, 0.2, 0.08))
	for i in 9: k.plate(0, "wood", Vector3(0.084, 0.034, 0.007), Vector3(0, 0.034, -0.28 - i * 0.02), Color(0.3, 0.13, 0.05), Vector3.ZERO, 0.003)
	k.plate(0, "metal", Vector3(0.086, 0.03, 0.012), Vector3(0, 0.046, -0.465), STEEL, Vector3.ZERO, 0.004)
	k.plate(0, "metal", Vector3(0.086, 0.03, 0.012), Vector3(0, 0.046, -0.255), STEEL, Vector3.ZERO, 0.004)
	return k

func w3() -> K:
	var k := K.new(false)
	var od := Color(0.27, 0.3, 0.19)
	grip_panel(k, Color(0.12, 0.12, 0.12))
	guard(k)
	k.plate(0, "metal", Vector3(0.1, 0.11, 0.24), Vector3(0, 0.08, -0.03), GUN.lightened(0.03), Vector3.ZERO, 0.014)
	k.plate(0, "paint2", Vector3(0.104, 0.05, 0.16), Vector3(0, 0.1, -0.03), od, Vector3.ZERO, 0.008)
	k.lathe(0, "metal", [[0.03, 0], [0.07, 0], [0.074, 0.006], [0.074, 0.05], [0.066, 0.058], [0.062, 0.1], [0.05, 0.106]], Vector3(0, 0.08, -0.14), GUN, Vector3(-90, 0, 0), 26)
	for i in 8:
		var a := i * TAU / 8
		k.plate(0, "rubber", Vector3(0.012, 0.004, 0.03), Vector3(cos(a) * 0.068, 0.08 + sin(a) * 0.068, -0.215), BLACK, Vector3(0, 0, rad_to_deg(a) + 90), 0.001)
	# Drum and belt
	k.lathe(0, "paint2", [[0, 0], [0.07, 0], [0.076, 0.006], [0.076, 0.085], [0.07, 0.092], [0.045, 0.092], [0.04, 0.086], [0, 0.086]], Vector3(-0.055, 0.0, -0.04), od, Vector3(0, 0, 90), 26)
	k.text(0, "7", Vector3(-0.142, 0.0, -0.04), Vector3(0, -90, 0), 0.04, Color(0.9, 0.85, 0.6))
	for i in 7:
		var a := i / 6.0
		var p := Vector3(-0.09 + sin(a * PI) * -0.03 + a * 0.045, 0.06 + a * 0.05, -0.04)
		k.rod(0, "metal", p + Vector3(0, 0, 0.03), p + Vector3(0, 0, -0.014), 0.0062, BRASS, 10)
		k.lathe(0, "metal", [[0.0058, 0], [0.004, 0.012], [0.0005, 0.02]], p + Vector3(0, 0, -0.014), Color(0.7, 0.36, 0.2), Vector3(-90, 0, 0), 10)
	# Carry handle, motor, stock
	k.hose(0, "metal", [Vector3(0, 0.13, 0.05), Vector3(0, 0.185, 0.03), Vector3(0, 0.185, -0.09), Vector3(0, 0.13, -0.11)], 0.008, GUN)
	k.hose(0, "rubber", [Vector3(0, 0.186, 0.02), Vector3(0, 0.189, -0.03), Vector3(0, 0.186, -0.08)], 0.0125, RUBBER, true)
	k.lathe(0, "metal", [[0, 0], [0.03, 0], [0.034, 0.005], [0.034, 0.075], [0.028, 0.082], [0, 0.082]], Vector3(0.045, 0.135, 0.04), STEEL.darkened(0.2), Vector3(-90, 0, 0), 20)
	k.hose(0, "rubber", [Vector3(0.045, 0.15, 0.04), Vector3(0.06, 0.13, 0.1), Vector3(0.03, 0.07, 0.1)], 0.008, Color(0.55, 0.08, 0.05), true)
	k.plate(0, "metal", Vector3(0.05, 0.075, 0.09), Vector3(0, 0.06, 0.13), GUN, Vector3.ZERO, 0.014)
	for s in [-1, 1]: k.text(0, "SEWING MACHINE", Vector3(0.0525 * s, 0.1, -0.03), Vector3(0, 90 * s, 0), 0.0095, Color(0.9, 0.85, 0.6))
	screws(k, [Vector3(0.05, 0.045, 0.07), Vector3(0.05, 0.045, -0.13), Vector3(0.05, 0.125, 0.07)], 0.006)
	return k

func w3_spin() -> K:   # spins around its own Z axis
	var k := K.new(false)
	for i in 6:
		var d := Vector3(cos(i * TAU / 6), sin(i * TAU / 6), 0) * 0.036
		barrel(k, d, 0.5, 0.0125, 0.0075, STEEL.darkened(0.1))
	for z in [0.1, 0.3, 0.46]:
		k.lathe(0, "metal", [[0.01, 0], [0.05, 0], [0.053, 0.003], [0.053, 0.015], [0.05, 0.018], [0.01, 0.018]], Vector3(0, 0, -z), GUN, Vector3(-90, 0, 0), 24)
		for i in 6: k.bolt(0, Vector3(cos((i + 0.5) * TAU / 6), sin((i + 0.5) * TAU / 6), 0) * 0.043 + Vector3(0, 0, -z - 0.018), Vector3(0, 0, -1), 0.004)
	return k

func w4() -> K:
	var k := K.new(false)
	var od := Color(0.26, 0.31, 0.2)
	grip_panel(k, Color(0.14, 0.13, 0.12))
	guard(k)
	k.lathe(0, "paint2", [[0.066, 0], [0.07, 0.004], [0.07, 0.66], [0.066, 0.664]], Vector3(0, 0.115, 0.26), od, Vector3(-90, 0, 0), 30)
	k.lathe(0, "metal", [[0.056, 0], [0.07, 0], [0.086, 0.02], [0.092, 0.05], [0.09, 0.09], [0.086, 0.094], [0.066, 0.094], [0.06, 0.05], [0.056, -0.1], [0, -0.1]], Vector3(0, 0.115, -0.4), GUN, Vector3(-90, 0, 0), 30)
	k.lathe(0, "metal", [[0, -0.02], [0.06, -0.02], [0.088, -0.066], [0.098, -0.064], [0.095, -0.058], [0.07, 0]], Vector3(0, 0.115, 0.27), GUN, Vector3(-90, 0, 0), 30)
	for z in [0.16, -0.06, -0.3]: k.lathe(0, "metal", [[0.07, 0], [0.076, 0.002], [0.076, 0.02], [0.07, 0.022]], Vector3(0, 0.115, z), BRASS, Vector3(-90, 0, 0), 30)
	k.lathe(0, "paint2", [[0.05, 0], [0.05, 0.03], [0.036, 0.075], [0.012, 0.1], [0, 0.102]], Vector3(0, 0.115, -0.38), Color(0.75, 0.12, 0.05), Vector3(-90, 0, 0), 22)
	# Scope, front grip, stencils
	k.plate(0, "metal", Vector3(0.02, 0.03, 0.05), Vector3(-0.06, 0.18, -0.06), GUN, Vector3(0, 0, 35), 0.004)
	k.lathe(0, "metal", [[0.016, 0], [0.022, 0], [0.024, 0.003], [0.024, 0.03], [0.017, 0.04], [0.017, 0.12], [0.026, 0.135], [0.026, 0.17], [0.022, 0.172], [0.02, 0.16]], Vector3(-0.08, 0.205, 0.02), GUN, Vector3(-90, 0, 0), 20)
	k.lathe(0, "glow", [[0, 0], [0.017, 0]], Vector3(-0.08, 0.205, 0.0215), Color(1, 0.25, 0.1), Vector3(90, 0, 0), 16)
	k.plate(0, "metal", Vector3(0.05, 0.03, 0.09), Vector3(0, 0.04, -0.22), GUN, Vector3.ZERO, 0.008)
	k.layer("rubber", 0.006, 0.012, 0.0)
	k.cone(0, Vector3(0, 0.03, -0.22), Vector3(0, -0.06, -0.21), 0.019, 0.017, RUBBER)
	k.plate(0, "metal", Vector3(0.045, 0.045, 0.12), Vector3(0, 0.045, 0.0), GUN, Vector3.ZERO, 0.008)
	for s in [-1, 1]:
		k.plate(0, "paint2", Vector3(0.006, 0.05, 0.2), Vector3(0.069 * s, 0.115, -0.18), od.darkened(0.15), Vector3.ZERO, 0.002)
		k.text(0, "POSTMAN", Vector3(0.0722 * s, 0.115, -0.18), Vector3(0, 90 * s, 0), 0.026, Color(0.9, 0.86, 0.7))
	k.hose(0, "leather", [Vector3(0.05, 0.05, 0.2), Vector3(0.06, -0.06, 0.06), Vector3(0.05, 0.03, -0.24)], 0.007, Color(0.25, 0.17, 0.1))
	return k

func w5() -> K:   # tin can bomb
	var k := K.new(false)
	k.lathe(0, "metal", [[0, 0], [0.034, 0], [0.037, 0.003], [0.035, 0.007], [0.035, 0.03], [0.0335, 0.033], [0.035, 0.036], [0.035, 0.05], [0.0335, 0.053], [0.035, 0.056], [0.035, 0.1], [0.037, 0.104], [0.034, 0.108], [0, 0.106]], Vector3(0, -0.05, 0), STEEL.lightened(0.05), Vector3.ZERO, 26)
	k.lathe(0, "paint2", [[0.0355, 0], [0.0358, 0.001], [0.0358, 0.036], [0.0355, 0.037]], Vector3(0, 0.008, 0), Color(0.75, 0.1, 0.06), Vector3.ZERO, 26)
	k.text(0, "BEANS", Vector3(0, 0.026, 0.0362), Vector3.ZERO, 0.014, Color(0.95, 0.88, 0.65), "paint2")
	k.plate(0, "rubber", Vector3(0.032, 0.016, 0.026), Vector3(0, 0.065, 0), BLACK, Vector3.ZERO, 0.004)
	k.lathe(0, "glow", dome(0.0065), Vector3(0, 0.073, 0.004), Color(1, 0.12, 0.08), Vector3.ZERO, 12)
	k.rod(0, "metal", Vector3(0.01, 0.07, -0.006), Vector3(0.022, 0.125, -0.01), 0.0016, STEEL, 6, 0.0005)
	k.hose(0, "rubber", [Vector3(-0.012, 0.07, 0), Vector3(-0.032, 0.078, 0.004), Vector3(-0.038, 0.04, 0.002), Vector3(-0.034, 0.0, 0)], 0.0025, Color(0.8, 0.1, 0.05))
	k.hose(0, "rubber", [Vector3(-0.012, 0.07, 0.006), Vector3(-0.026, 0.084, 0.014), Vector3(-0.034, 0.05, 0.016), Vector3(-0.032, 0.0, 0.014)], 0.0025, Color(0.1, 0.3, 0.8))
	return k

func w6() -> K:   # trip mine, business end towards +Z
	var k := K.new(false)
	var c := Color(0.86, 0.22, 0.55)
	k.plate(0, "paint2", Vector3(0.19, 0.13, 0.05), Vector3.ZERO, c, Vector3.ZERO, 0.014)
	k.plate(0, "metal", Vector3(0.21, 0.15, 0.014), Vector3(0, 0, -0.026), GUN, Vector3.ZERO, 0.005)
	k.lathe(0, "metal", [[0.014, 0], [0.032, 0], [0.034, 0.004], [0.034, 0.018], [0.03, 0.022], [0.018, 0.022], [0.014, 0.012]], Vector3(0.045, 0.01, 0.024), STEEL.darkened(0.2), Vector3(90, 0, 0), 20)
	k.lathe(0, "glow", dome(0.014), Vector3(0.045, 0.01, 0.034), Color(1, 0.1, 0.18), Vector3(90, 0, 0), 14)
	k.plate(0, "gloss", Vector3(0.07, 0.036, 0.008), Vector3(-0.042, 0.024, 0.026), Color(0.05, 0.12, 0.06), Vector3.ZERO, 0.003)
	k.text(0, "RSVP", Vector3(-0.042, 0.024, 0.031), Vector3.ZERO, 0.018, Color(0.3, 1, 0.45), "glow")
	k.text(0, "PARTY CRASHER", Vector3(-0.01, -0.044, 0.0252), Vector3.ZERO, 0.011, Color(1, 0.93, 0.8), "paint2")
	for i in 3: k.rod(0, "paint2", Vector3(-0.068 + i * 0.024, -0.016, 0.024), Vector3(-0.068 + i * 0.024, -0.016, 0.03), 0.007, [Color(0.9, 0.75, 0.1), Color(0.15, 0.6, 0.9), Color(0.2, 0.75, 0.3)][i], 12, 0.002)
	for x in [-1, 1]:
		for y in [-1, 1]: k.bolt(0, Vector3(0.094 * x, 0.064 * y, -0.018), Vector3(0, 0, 1), 0.006)
	k.hose(0, "rubber", [Vector3(0.075, 0.02, 0.02), Vector3(0.1, 0.04, 0.03), Vector3(0.09, 0.066, 0.0)], 0.004, Color(0.9, 0.75, 0.1))
	return k

func w7() -> K:   # the Welder's flamethrower
	var k := K.new(false)
	grip_panel(k, Color(0.15, 0.13, 0.12))
	guard(k)
	k.plate(0, "metal", Vector3(0.07, 0.08, 0.26), Vector3(0, 0.05, -0.04), GUN, Vector3.ZERO, 0.012)
	k.lathe(0, "metal", [[0.02, 0], [0.032, 0.0], [0.032, 0.36], [0.05, 0.4], [0.052, 0.5], [0.044, 0.52], [0.03, 0.5]], Vector3(0, 0.05, -0.16), STEEL.darkened(0.2), Vector3(-90, 0, 0), 20)
	k.lathe(0, "glow", dome(0.02), Vector3(0, 0.05, -0.655), Color(0.3, 0.75, 1), Vector3(-90, 0, 0), 14)
	k.lathe(0, "paint2", [[0, 0], [0.04, 0], [0.048, 0.01], [0.048, 0.17], [0.03, 0.2], [0, 0.2]], Vector3(0, -0.03, -0.1), Color(0.8, 0.15, 0.06), Vector3(-90, 0, 0), 20)
	k.hose(0, "rubber", [Vector3(0.03, 0.05, 0.08), Vector3(0.1, -0.02, 0.2), Vector3(0.12, -0.2, 0.3)], 0.014, RUBBER, true)
	k.hose(0, "metal", [Vector3(0.03, 0.08, -0.05), Vector3(0.05, 0.1, -0.3), Vector3(0.03, 0.09, -0.6)], 0.006, BRASS)
	return k

func w10() -> K:   # compact machine pistol for the suits
	var k := K.new(false)
	grip_panel(k, BLACK)
	guard(k)
	k.plate(0, "metal", Vector3(0.048, 0.062, 0.3), Vector3(0, 0.055, -0.08), GUN, Vector3.ZERO, 0.009)
	k.plate(0, "metal", Vector3(0.028, 0.18, 0.045), Vector3(0, -0.06, -0.13), STEEL.darkened(0.45), Vector3(8, 0, 0), 0.006)
	k.lathe(0, "metal", [[0.008, 0], [0.024, 0], [0.026, 0.004], [0.026, 0.17], [0.022, 0.176], [0.008, 0.176]], Vector3(0, 0.055, -0.23), BLACK, Vector3(-90, 0, 0), 18)
	k.plate(0, "metal", Vector3(0.016, 0.02, 0.14), Vector3(0, 0.095, -0.06), STEEL, Vector3.ZERO, 0.004)
	k.lathe(0, "glow", dome(0.006), Vector3(0, 0.1, -0.13), Color(1, 0.1, 0.1), Vector3(-90, 0, 0), 10)
	k.hose(0, "metal", [Vector3(0, 0.05, 0.07), Vector3(0, 0.055, 0.2), Vector3(0, 0.0, 0.25), Vector3(0, -0.05, 0.25)], 0.007, STEEL)
	return k

func jet() -> K:
	var k := K.new(false)
	k.plate(0, "metal", Vector3(0.2, 0.3, 0.06), Vector3(0, 0, 0), GUN, Vector3.ZERO, 0.015)
	for s in [-1, 1]:
		k.lathe(0, "paint2", [[0, -0.2], [0.05, -0.2], [0.075, -0.17], [0.078, 0.12], [0.06, 0.19], [0.02, 0.225], [0, 0.225]], Vector3(0.1 * s, 0.02, 0.075), Color(0.85, 0.5, 0.08), Vector3.ZERO, 24)
		k.lathe(0, "metal", [[0.03, -0.01], [0.06, -0.09], [0.066, -0.09], [0.045, 0], [0.03, 0]], Vector3(0.1 * s, -0.17, 0.075), STEEL.darkened(0.3), Vector3.ZERO, 20)
		k.lathe(0, "glow", [[0.002, -0.42], [0.028, -0.26], [0.05, -0.08], [0.045, 0]], Vector3(0.1 * s, -0.26, 0.075), Color(1, 0.55, 0.12), Vector3.ZERO, 16)
		k.hose(0, "rubber", [Vector3(0.1 * s, 0.2, 0.09), Vector3(0.04 * s, 0.26, 0.08), Vector3(0, 0.16, 0.05)], 0.012, RUBBER, true)
	return k
