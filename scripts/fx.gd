class_name Fx extends Node3D
## Particles, tracers, decals and explosions. Purely cosmetic; does nothing on a headless server.
var world
var enabled := true
var decals: Array[Decal] = []
var live := 0
var torch_n := 0
static var hole: GradientTexture2D

func burst(pos: Vector3, n: int, col: Color, speed: float, life: float, size: float, grav := -14.0, glow := 0.0, dir := Vector3.UP, spread := 180.0) -> void:
	if not enabled or live > 40:
		return
	var p: CPUParticles3D = idle.pop_back() if idle else maker()
	var k := [col, size, glow]
	if not grains.has(k):
		var m := SphereMesh.new()
		m.radius = size * 0.5
		m.height = size
		m.radial_segments = 5
		m.rings = 2
		m.material = Models.mat(col, 0, 0.6, glow)
		grains[k] = m
	p.mesh = grains[k]
	p.amount = maxi(1, n)
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, grav, 0)
	p.global_position = pos
	p.visible = true
	p.restart()
	live += 1
	get_tree().create_timer(life + 0.2, false).timeout.connect(func():
		live -= 1
		p.emitting = false
		p.visible = false
		idle.append(p))

var idle: Array[CPUParticles3D] = []   # emitters are reused: building them was a cause of stutter
static var grains := {}
static var shrink: Curve
func maker() -> CPUParticles3D:
	if shrink == null:
		shrink = Curve.new()
		shrink.add_point(Vector2(0, 1))
		shrink.add_point(Vector2(1, 0))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.angular_velocity_max = 400
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	p.scale_amount_curve = shrink
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	return p

func spark(pos: Vector3, col: Color, n := 8) -> void:
	burst(pos, n, col, 5, 0.45, 0.045, -10, 5.0)

func gore(pos: Vector3, n: int) -> void:
	burst(pos, n * 2, Color(0.4, 0.008, 0.008), 3.2 + n * 0.08, 0.7, 0.035)
	if n > 20: burst(pos, n / 3, Color(0.35, 0.03, 0.02), 6.5, 1.1, 0.1 if n < 40 else 0.15)

func debris(pos: Vector3, col: Color, n: int) -> void:
	burst(pos, n, col, 7, 1.1, 0.2)

func puff(pos: Vector3, life: float) -> void:
	burst(pos, 2, Color(0.35, 0.33, 0.32, 0.4), 0.6, life, 0.16, 0.8)

func flash(pos: Vector3, col: Color, e: float, r: float, life: float) -> void:
	if not enabled:
		return
	var l := Models.light(self, col, e, r)
	l.global_position = pos
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, life)
	t.tween_callback(l.queue_free)

func boom(pos: Vector3, r: float, kind: String) -> void:
	Sfx.at("explode" if kind != "plasma" else "hit", pos, 4 if kind != "plasma" else -2)
	if not enabled:
		return
	if kind == "plasma":
		spark(pos, Color(0.35, 0.8, 1), 14)
		return
	flash(pos, Color(1, 0.6, 0.25), 9, r * 3, 0.45)
	burst(pos, 34, Color(1, 0.45, 0.08), r * 2.6, 0.55, 0.3, 2, 6.0)
	burst(pos, 22, Color(0.1, 0.09, 0.09, 0.75), r * 1.1, 1.3, 0.55, 1.5)
	burst(pos, 20, Color(1, 0.8, 0.3), r * 4, 0.8, 0.05, -12, 8.0)
	var b := Models.ball(self, 1.0, Vector3.ZERO, null)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(2.2, 1.3, 0.5, 0.8)
	b.material_override = m
	b.global_position = pos
	b.scale = Vector3.ONE * 0.3
	var t := b.create_tween().set_parallel()
	t.tween_property(b, "scale", Vector3.ONE * r * 0.5, 0.16)
	t.tween_property(m, "albedo_color:a", 0.0, 0.2)
	t.chain().tween_callback(b.queue_free)
	if world.view:
		world.view.shake(clampf(1.3 - world.view.eye_pos().distance_to(pos) / 16, 0, 1))

func shot(pid: int, wi: int, from: Vector3, ends: Array) -> void:
	var mine: bool = pid == world.my_pid and world.view != null
	if not mine and world.players.has(pid) and world.players[pid].body:
		(world.players[pid].body as CharRig).recoil = 1.0
	var melee: bool = wi == 0 or wi == Defs.W.FIST
	torch_n += 1
	if not mine and (wi != 7 or torch_n % 3 == 0):
		Sfx.at(Defs.WEAPONS[wi].snd, from)
	if not enabled:
		return
	var src := from
	if mine:
		src = world.view.muzzle()
	if wi == Defs.W.FLAME:
		if not mine: src = from + Vector3.DOWN * 0.25
		var who = world.players.get(pid)
		if who: flame(src, who.aim(), torch_n % 3 == 0)
		return
	if wi == Defs.W.RIFLE:   # the trail hangs in the air for a moment: now they know where you are
		var end: Vector3 = ends[0][0]
		var d := src.distance_to(end)
		var way := (end + Vector3.UP * Defs.drop(d) - src) / maxf(d, 0.01)
		var n := clampi(int(d / 8), 1, 16)
		var at := src
		var mat: StandardMaterial3D = null
		var b := Node3D.new()
		add_child(b)
		for i in n:
			var next := Defs.arc(src, way, d * (i + 1) / n)
			var part := Models.beam(at, next, Color(1, 0.85, 0.6), 0.03)
			if mat == null:
				mat = part.material_override.duplicate()
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			part.material_override = mat
			b.add_child(part)
			at = next
		var t := b.create_tween().set_parallel()
		t.tween_property(mat, "albedo_color:a", 0.0, 0.8)
		t.tween_property(mat, "emission_energy_multiplier", 0.0, 0.8)
		t.chain().tween_callback(b.queue_free)
	if wi == Defs.W.RAIL:
		var b := Models.beam(src, ends[0][0], Color(0.4, 0.75, 1), 0.035)
		b.material_override = b.material_override.duplicate()
		b.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		add_child(b)
		var t := b.create_tween().set_parallel()
		t.tween_property(b.material_override, "albedo_color:a", 0.0, 0.45)
		t.tween_property(b.material_override, "emission_energy_multiplier", 0.0, 0.45)
		t.chain().tween_callback(b.queue_free)
		flash(ends[0][0], Color(0.4, 0.75, 1), 4, 7, 0.3)
	if not mine and not melee:
		src = from + Vector3.DOWN * 0.25
		flash(src, Color(1, 0.75, 0.35), 3, 6, 0.08)
	for e in ends:
		if not melee and wi != 9 and wi != 11 and randf() < (0.5 if ends.size() > 3 else 0.9) and src.distance_to(e[0]) > 1.5:
			var b := Models.beam(src.lerp(e[0], 0.05), e[0], Color(1, 0.8, 0.45), 0.008)
			add_child(b)
			get_tree().create_timer(0.045).timeout.connect(b.queue_free)
		match e[1]:
			1, 3:
				spark(e[0], Color(1, 0.75, 0.35), 5)
				if not melee and e[1] == 1: mark(e[0], e[2])
				if melee: Sfx.at("hit", e[0])
			2:
				gore(e[0], 7)
				if melee: Sfx.at("hit", e[0])

func mark(pos: Vector3, n: Vector3) -> void:
	if hole == null:
		hole = GradientTexture2D.new()
		hole.width = 32
		hole.height = 32
		hole.fill = GradientTexture2D.FILL_RADIAL
		hole.fill_from = Vector2(0.5, 0.5)
		hole.fill_to = Vector2(1, 0.5)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0, 0.45, 1])
		g.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0.03, 0.03, 0.03, 0.8), Color(0.1, 0.1, 0.1, 0)])
		hole.gradient = g
	var d := Decal.new()
	d.texture_albedo = hole
	d.size = Vector3(0.16, 0.2, 0.16)
	d.distance_fade_enabled = true
	d.distance_fade_begin = 18
	d.distance_fade_length = 6
	add_child(d)
	d.global_position = pos
	if absf(n.y) < 0.95:
		d.basis = Basis(Quaternion(Vector3.UP, n))
	decals.append(d)
	if decals.size() > 48:
		decals.pop_front().queue_free()

func warn(pos: Vector3) -> void:
	## Lightning is about to hit here.
	Sfx.at("slot", pos, -4, 0.3)
	if not enabled: return
	for i in 4:
		get_tree().create_timer(i * 0.26, false).timeout.connect(func():
			burst(pos + Vector3.UP * 0.1, 16, Color(0.55, 0.8, 1), 4.5, 0.4, 0.05, 6, 9.0)
			flash(pos + Vector3.UP * 0.5, Color(0.5, 0.75, 1), 2.0 + i, 5, 0.2))

func bolt(pos: Vector3) -> void:
	Sfx.at("thunder", pos + Vector3.UP * 4, 8)
	if not enabled: return
	var at := pos + Vector3(randf_range(-6, 6), 34, randf_range(-6, 6))
	for i in 9:   # a ragged line from the clouds
		var to := at.lerp(pos, 1.0 / (9 - i)) + (Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6)) if i < 8 else Vector3.ZERO)
		var b := Models.beam(at, to, Color(0.7, 0.85, 1), 0.06)
		b.material_override = Models.mat(Color(0.75, 0.88, 1), 0, 0.5, 14.0)
		add_child(b)
		get_tree().create_timer(0.16 + randf() * 0.1).timeout.connect(b.queue_free)
		at = to
	flash(pos + Vector3.UP * 5, Color(0.7, 0.82, 1), 16, 45, 0.35)

var casings := 0
func casing(pos: Vector3, vel: Vector3, shell := false) -> void:
	## Ejected brass: a simple hop, one bounce, then gone.
	if not enabled or casings > 24:
		return
	casings += 1
	var c := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.009 if shell else 0.005
	m.bottom_radius = m.top_radius
	m.height = 0.055 if shell else 0.024
	m.radial_segments = 8
	c.mesh = m
	c.material_override = Models.mat(Color(0.7, 0.1, 0.06) if shell else Color(0.85, 0.62, 0.25), 0.2 if shell else 0.9, 0.35)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	c.global_position = pos
	var hit: Dictionary = world.ray(pos, pos + Vector3.DOWN * 4)
	var ground: float = hit.position.y + 0.01 if hit else pos.y - 4.0
	var st := {v=vel + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.5), randf_range(-0.4, 0.4)), n=0}
	var spin := Vector3(randf_range(-20, 20), randf_range(-9, 9), randf_range(-20, 20))
	var t := c.create_tween()
	t.tween_method(func(_x):
		var dt := get_process_delta_time()
		if st.n > 1: return
		st.v.y -= 12 * dt
		c.global_position += st.v * dt
		c.rotation += spin * dt
		if c.global_position.y < ground:
			c.global_position.y = ground
			st.v = Vector3(st.v.x * 0.4, -st.v.y * 0.35, st.v.z * 0.4)
			st.n += 1
			if st.n == 1: Sfx.at("bounce", c.global_position, -20, 0.3), 0.0, 1.0, 2.2)
	t.tween_callback(func(): casings -= 1; c.queue_free())

func flame(pos: Vector3, dir: Vector3, lit := true) -> void:
	burst(pos, 7, Color(1, 0.42, 0.06), 15, 0.5, 0.26, 3, 5.0, dir, 7)
	if lit: flash(pos + dir * 1.5, Color(1, 0.5, 0.15), 2.5, 7, 0.15)
