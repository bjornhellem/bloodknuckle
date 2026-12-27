class_name CharRig extends Node3D
## A sculpted character on a skeleton, animated in code. Cosmetic only: hits use the capsule.
const PARENT := [-1, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13]
const STYLE := {heavy="gun", sniper="gun", runner="gun", player="gun", scav="gun", suit="gun", welder="gun", brute="brawl", foreman="cannon", drone="float", landlord="mech"}
const SUPPORT := {0: Vector3(-0.1, 0, 0), 1: Vector3(-0.02, -0.03, 0.0), 2: Vector3(0, 0.03, -0.34), 3: Vector3(-0.02, 0.02, -0.14), 4: Vector3(0, -0.02, -0.22), 5: Vector3(-0.2, -0.1, 0.1), 6: Vector3(-0.09, 0, 0), 7: Vector3(-0.02, 0.0, -0.2), 8: Vector3(-0.02, 0.0, -0.24), 9: Vector3(-0.02, 0.0, -0.3), 11: Vector3(-0.02, 0.0, -0.3)}
var kind := ""
var style := ""
var r: Dictionary
var skel: Skeleton3D
var rest: Array[Vector3] = []
var gun: Node3D
var gun_id := -1
var jet: Node3D
var phase := 0.0
var lean := Vector2.ZERO
var flinch := 0.0
var flinch_dir := 1.0
var recoil := 0.0
var air := 0.0
var squat := 0.0
var dead_t := 0.0
var fall := 0
var swing := 0.0
var legs: Array = []        # the Landlord's mech legs
var throne: Node3D
var sz := 1.0

static func make(k: String, tint := Color.WHITE, scale_ := 1.0) -> CharRig:
	var c := CharRig.new()
	c.kind = k
	c.style = STYLE[k]
	c.sz = scale_
	c.fall = randi() % 3
	c.phase = randf() * TAU
	if c.style == "float":
		c.add_child(mesh("drone"))
		return c
	c.r = RigData.RIGS[k]
	c.skel = Skeleton3D.new()
	c.add_child(c.skel)
	var j: Array = [c.r.hips, c.r.chest, c.r.head, c.r.sh, c.r.el, c.r.ha, mir(c.r.sh), mir(c.r.el), mir(c.r.ha), c.r.th, c.r.kn, c.r.an, mir(c.r.th), mir(c.r.kn), mir(c.r.an)]
	for i in 15:
		c.rest.append(j[i])
		c.skel.add_bone("b%d" % i)
		if PARENT[i] >= 0:
			c.skel.set_bone_parent(i, PARENT[i])
		c.skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, j[i] - (j[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)))
	c.skel.reset_bone_poses()
	var m := mesh(k)
	c.skel.add_child(m)
	m.skin = c.skel.create_skin_from_rest_transforms()
	m.skeleton = NodePath("..")
	m.custom_aabb = AABB(Vector3(-1.4, -0.4, -1.4), Vector3(2.8, 3.0, 2.8))
	m.set_instance_shader_parameter("tint", tint)
	if c.style == "gun":
		c.gun = Node3D.new()
		c.gun.name = "Gun"
		c.add_child(c.gun)
	if k in ["player", "heavy", "sniper", "runner"]:
		c.jet = Node3D.new()
		c.jet.add_child(mesh("jet"))
		c.jet.visible = false
		c.add_child(c.jet)
	if c.style == "mech":
		c.build_mech()
	return c

static func mir(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)

static func mesh(n: String) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = load("res://assets/mdl/%s.res" % n)
	for s in i.mesh.get_surface_count():
		i.set_surface_override_material(s, Models.detail(i.mesh.surface_get_name(s), n[0] == "w" and n.length() < 9 and n != "welder" or n.begins_with("hand")))
	return i

# --- Posing ----------------------------------------------------------------
func rot(b: int, x: float, y := 0.0, z := 0.0) -> void:
	skel.set_bone_pose_rotation(b, Quaternion.from_euler(Vector3(x, y, z)))

func reach(b: int, target: Vector3, pole: Vector3) -> void:
	## Two-bone arm: put the hand of shoulder bone b on target (in rig space).
	var tc := skel.get_bone_global_pose(1)
	var s: Vector3 = tc * (rest[b] - rest[1])
	var u: Vector3 = rest[b + 1] - rest[b]
	var f: Vector3 = (rest[b + 2] - rest[b + 1]) * 1.2
	var a := u.length()
	var c := f.length()
	var d := target - s
	var l := clampf(d.length(), 0.05, (a + c) * 0.995)
	d = d.normalized()
	var x := (a * a - c * c + l * l) / (2 * l)
	var side := (pole - d * pole.dot(d)).normalized()
	var elbow := s + d * x + side * sqrt(maxf(a * a - x * x, 0))
	var pq := tc.basis.get_rotation_quaternion()
	var uq := Quaternion(u.normalized(), (elbow - s).normalized())
	var fq := Quaternion(f.normalized(), (s + d * l - elbow).normalized())
	skel.set_bone_pose_rotation(b, pq.inverse() * uq)
	skel.set_bone_pose_rotation(b + 1, uq.inverse() * fq)

func animate(yaw: float, pitch: float, vel: Vector3, crouch: bool, ground: bool, jetting: bool, wpn: int, dt: float, wind := 0.0) -> void:
	rotation = Vector3(0, yaw, 0)
	flinch = move_toward(flinch, 0, dt * 4)
	recoil = lerpf(recoil, 0, 1 - exp(-12 * dt))
	var local := Basis(Vector3.UP, -yaw) * vel / sz
	lean = lean.lerp(Vector2(local.x, local.z), 1 - exp(-7 * dt))
	if style == "float":
		rotation.x = lean.y * 0.05
		rotation.z = -lean.x * 0.05
		position.y = sin(phase) * 0.05
		phase += dt * 3
		return
	if style == "mech":
		walk_mech(yaw, dt)
	var sp := minf(Vector2(local.x, local.z).length(), 9.0)
	phase += dt * sp * 1.5 * (-1.0 if local.z > 1.0 and absf(local.z) > absf(local.x) else 1.0)
	air = move_toward(air, 0.0 if ground else 1.0, dt * 7)
	squat = move_toward(squat, 1.0 if crouch else 0.0, dt * 7)
	var amp := clampf(sp / 7.0, 0, 1) * (1 - air) * (1.0 - squat * 0.45)
	var breathe := sin(phase + Time.get_ticks_msec() * 0.0022) * 0.02
	var twist := sin(phase) * 0.16 * amp
	# Pelvis: bobs twice per stride, sinks when crouching
	var bob_ := absf(cos(phase)) * 0.055 * amp - 0.035 * amp
	skel.set_bone_pose_position(0, rest[0] + Vector3(sin(phase) * 0.015 * amp, bob_ - squat * 0.42, squat * 0.05))
	rot(0, -0.05 * amp - squat * 0.25, twist, -lean.x * 0.012)
	var hunch := {"brute": -0.18, "heavy": -0.08, "scav": -0.1}.get(kind, -0.03) as float
	rot(1, hunch - amp * 0.13 + breathe - squat * 0.2 + flinch * 0.35 + pitch * 0.3, -twist * 1.9 + flinch * 0.4 * flinch_dir + (-0.22 if style == "gun" else 0.0), 0)
	rot(2, pitch * 0.6 - hunch * 0.8 + squat * 0.35 + amp * 0.1 + flinch * 0.3, twist * 0.9 + (0.22 if style == "gun" else 0.0), 0)
	for s in 2:
		var ph := phase + s * PI
		var b := 9 + s * 3
		var side := 1.0 if s == 0 else -1.0
		var stride := sin(ph) * amp * 0.85
		var lift := maxf(0, cos(ph)) * amp * 1.45
		if style == "mech":   # seated
			rot(b, 1.45, 0, 0.25 * side)
			rot(b + 1, -1.5)
			continue
		var th := lerpf(stride + lift * 0.28, 0.75 if s == 0 else 0.15, air) + squat * 1.35
		var kn := lerpf(lift + 0.08, 1.1 if s == 0 else 0.6, air) + squat * 1.75
		rot(b, th, 0, (0.04 + squat * 0.12) * side - lean.x * 0.02 * amp)
		rot(b + 1, -kn)
		rot(b + 2, clampf(kn - th, -0.5, 0.6) * (1 - air) - air * 0.5)
	var tc := skel.get_bone_global_pose(1)
	match style:
		"gun":
			if wpn != gun_id and get_parent() != null:
				gun_id = wpn
				for c in gun.get_children(): c.queue_free()
				gun.add_child(Models.weapon({"welder": 7, "suit": 10}.get(kind, wpn)))
			var heavy := wpn in [2, 3, 7, 8, 9, 11] or kind == "welder"
			var hold := Vector3(0.1, 0.13, -0.33) if not heavy else Vector3(0.13, 0.06, -0.25)
			if wpn == 4: hold = Vector3(0.2, 0.2, -0.2)
			if wpn == 1 and kind != "suit": hold = Vector3(0.05, 0.19, -0.46)
			if wpn == 0: hold = Vector3(0.12, 0.05, -0.3)
			var up := Basis(Vector3.RIGHT, pitch * 0.85 + flinch * 0.5)
			var at := tc.origin + up * (hold + Vector3(0, sin(phase * 2) * 0.012 * amp, recoil * 0.09))
			gun.transform = Transform3D(up * Basis(Vector3.RIGHT, recoil * 0.12), at)
			reach(3, at + up * Vector3(0.02, -0.01, 0.04), Vector3(0.75, -0.8, 0.35))
			reach(6, gun.transform * (SUPPORT.get(wpn, Vector3.ZERO) + Vector3(-0.03, -0.03, 0.03)), Vector3(-0.6, -0.9, 0.2))
		"brawl":
			swing = move_toward(swing, 1.0 if wind > 0 else 0.0, dt * (7 if wind > 0 else 3.5))
			for s in 2:
				var side := 1.0 if s == 0 else -1.0
				var a := sin(phase + s * PI) * amp
				var up_ := swing if s == 0 or fall == 1 else swing * 0.35
				rot(3 + s * 3, -a * 0.8 + 0.25 + up_ * 2.4, 0, (0.28 + up_ * 0.3) * side)
				rot(4 + s * 3, 0.75 + maxf(0, -a) * 0.5 - up_ * 0.2)
		"cannon":
			swing = move_toward(swing, 1.0 if wind > 0 or recoil > 0.05 else 0.0, dt * 5)
			for s in 2:
				var a := sin(phase + s * PI) * amp
				rot(3 + s * 3, lerpf(-a * 0.5 + 0.35, 0.62 + pitch, swing) + recoil * 0.2, 0, (0.22 - swing * 0.12) * (1.0 if s == 0 else -1.0))
				rot(4 + s * 3, lerpf(0.6, 0.95, swing))
		"mech":
			swing = move_toward(swing, 1.0 if wind > 0 else 0.0, dt * 4)
			rot(3, 0.55 + swing * 1.9 + sin(phase * 0.5) * 0.05, 0, 0.35)
			rot(4, 0.9 - swing * 0.6)
			rot(6, 0.65, 0, -0.35)
			rot(7, 1.0)
	if jet:
		jet.visible = jetting
		if jetting: jet.transform = tc * Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0.2))

func hit(n: float) -> void:
	flinch = clampf(flinch + n / 30.0, 0.25, 1.0)
	flinch_dir = 1.0 if randf() < 0.5 else -1.0

func done() -> bool:
	return style == "float" or dead_t >= 1.0

func die(dt: float) -> void:
	## Knees go first, then the body topples backwards, forwards or sideways.
	if style == "float":
		return
	if style == "mech":   # legs splay, hull drops, landlord slumps
		dead_t = minf(dead_t + dt * 0.45, 1.0)
		var f := smoothstep(0.3, 1.0, dead_t)
		throne.position.y = lerpf(1.75, 0.72, f * f)
		throne.rotation = Vector3(f * 0.12, 0, f * 0.2)
		skel.position.y = throne.position.y - 0.42
		skel.rotation = throne.rotation
		rot(1, -f * 0.9, 0, f * 0.3)
		rot(2, -f * 0.6)
		rot(3, 0.2, 0, 0.3)
		rot(6, 0.2, 0, -0.3)
		for l in legs: place_leg(l)
		return
	dead_t = minf(dead_t + dt * (0.8 if style == "cannon" else 1.35), 1.0)
	var k := dead_t
	var drop := smoothstep(0.0, 0.55, k)
	var tip := smoothstep(0.2, 0.95, k)
	tip = tip * tip * (3 - 2 * tip)
	var back := fall != 1
	skel.set_bone_pose_position(0, rest[0].lerp(Vector3(0.1 if fall == 2 else 0.0, 0.17 * r.hips.y, 0.25 if back else -0.2), maxf(drop * 0.55, tip)))
	rot(0, tip * (1.45 if back else -1.5), tip * (0.9 if fall == 2 else 0.1), tip * (0.5 if fall == 2 else 0.0))
	rot(1, sin(k * PI) * (-0.6 if back else 0.5) + tip * 0.1, tip * 0.25)
	rot(2, -tip * 0.2 + sin(k * PI) * 0.4, tip * 0.5)
	var bend := drop * (1 - tip * 0.75)
	rot(9, bend * 1.1 + tip * 0.15, 0, tip * 0.25)
	rot(10, -bend * 1.9 - tip * 0.35)
	rot(12, bend * 0.8 + tip * 0.55, 0, -tip * 0.3)
	rot(13, -bend * 1.7 - tip * 1.0)
	rot(3, 0.6 * (1 - tip) + tip * 0.4, 0, 0.3 + tip * 1.0)
	rot(4, 0.7 * (1 - tip) + 0.3)
	rot(6, 0.4 * (1 - tip) - tip * 0.2, 0, -0.3 - tip * 1.3)
	rot(7, 0.5)
	if gun and gun.visible and k > 0.15:
		gun.position = gun.position.lerp(Vector3(0.7, 0.05, -0.5), dt * 6)
		gun.rotation.z = lerpf(gun.rotation.z, 1.5, dt * 6)

# --- The Landlord's throne: body-relative feet that step when left behind --
func build_mech() -> void:
	throne = Node3D.new()
	throne.add_child(mesh("mech"))
	add_child(throne)
	for i in 4:
		var hip := Node3D.new()
		hip.add_child(mesh("mechleg"))
		var knee := Node3D.new()
		knee.add_child(mesh("mechshin"))
		throne.add_child(hip)
		throne.add_child(knee)
		var a := PI / 4 + i * PI / 2
		legs.append({hip=hip, knee=knee, dir=Vector3(cos(a), 0, sin(a)), foot=Vector3.INF, from=Vector3.ZERO, to=Vector3.ZERO, t=1.0})

func walk_mech(yaw: float, dt: float) -> void:
	# Everything here is in rig units; the whole rig is scaled up by sz.
	var h := 1.75 + sin(Time.get_ticks_msec() * 0.0016) * 0.04 - flinch * 0.08
	throne.position = Vector3(0, h, 0)
	throne.rotation = Vector3(lean.y * 0.02, 0, -lean.x * 0.02)
	skel.position = Vector3(0, h - 0.42, 0.25)
	for i in 4:
		var l: Dictionary = legs[i]
		var home: Vector3 = to_global(l.dir * 2.15)
		home.y = global_position.y
		if l.foot == Vector3.INF:
			l.foot = home
		if l.t < 1:
			l.t = minf(1, l.t + dt * 4.5)
			l.foot = l.from.lerp(l.to, l.t) + Vector3.UP * sin(l.t * PI) * 0.55 * sz
			if l.t >= 1: Sfx.at("land", l.foot, 5, 0.1)
		elif l.foot.distance_to(home) > 0.75 * sz and legs[(i + 1) % 4].t >= 1 and legs[(i + 3) % 4].t >= 1:
			l.from = l.foot
			l.to = home + (home - l.foot).limit_length(0.5 * sz)
			l.t = 0.0
		place_leg(l)

func place_leg(l: Dictionary) -> void:
		var root: Vector3 = l.dir * 1.15
		var foot: Vector3 = throne.global_transform.affine_inverse() * l.foot
		var d := foot - root
		var ln := clampf(d.length(), 0.8, 3.65)
		var x := (1.5 * 1.5 - 2.2 * 2.2 + ln * ln) / (2 * ln)
		var n := d.normalized()
		var up: Vector3 = Vector3.UP + l.dir * 0.4
		up = (up - n * up.dot(n)).normalized()
		var knee: Vector3 = root + n * x + up * sqrt(maxf(2.25 - x * x, 0))
		var ax: Vector3 = (knee - root).normalized()
		var z := ax.cross(Vector3.UP).normalized()
		l.hip.transform = Transform3D(Basis(ax, z.cross(ax), z), root)
		var dn := (knee - foot).normalized()
		var zz: Vector3 = z
		l.knee.transform = Transform3D(Basis(dn.cross(zz).normalized(), dn, zz).orthonormalized(), knee)
