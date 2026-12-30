class_name Monster extends Actor
var kind := ""
var d := {}
var tag := ""         # keeps the group name after waking, for "clear the room" exits
var phase := 1
var plan := ""
var group := ""       # dormant until this trigger group fires
var yaw := 0.0
var awake := false
var home := Vector3.ZERO
var body: Node3D = null
var path: PackedVector3Array = []
var repath := 0.0
var atk := 0.0        # time until next attack
var wind := 0.0       # attack wind-up
var stun := 0.0
var strafe := 0.0
var strafe_t := 0.0
var burst := 0
var seen_t := -99.0
var last_pos := Vector3.ZERO
var stuck := 0.0
var think := 0.0
var los := false
var aim_pitch := 0.0
var resting := false
var rest_t := 0.0
var anim_dt := 0.0

func setup(w, k: String, g: String) -> void:
	world = w
	kind = k
	group = g
	d = Defs.MONSTERS[k]
	hp = int(d.hp * Defs.SKILLS[world.skill].hp)
	setup_body(d.h, d.r)
	atk = randf_range(0.4, 1.0)
	if world.visuals:
		body = Models.monster(k)
		add_child(body)
	think = randf() * 0.2

func target() -> Player:
	var best: Player = null
	var dist := INF
	for p in world.players.values():
		if p.alive and p.global_position.distance_to(global_position) < dist:
			dist = p.global_position.distance_to(global_position)
			best = p
	return best

func hear() -> void:
	wake()

func wake() -> void:
	if awake:
		return
	awake = true
	atk = maxf(atk, randf_range(0.5, 1.0))
	world.emit("snd", ["drone" if d.has("fly") else ("growl" if not kind in ["scav", "suit"] else "alert"), global_position])
	if d.has("boss"):
		world.emit("bosswake", [kind])

func take_hit(n: int, by, how: String) -> void:
	hp -= n
	if body: (body as CharRig).hit(n)
	world.fx.gore(center(), 6 if hp > 0 else 24)
	group = ""
	wake()
	if kind == "landlord" and hp > 0:
		phase_check()
	if hp <= 0:
		alive = false
		collision_layer = 0
		collision_mask = Defs.L_WORLD
		world.stats.kills += 1
		var gib: bool = how in ["rocket", "pipe", "mine", "nade", "barrel"] and not d.has("boss") or hp < -d.hp * 0.8
		Sfx.at("die", global_position, 0, 0.2)
		if by is Player and randf() < 0.14:
			world.emit("quip", [by.pid, Defs.QUIPS["gib" if gib else "kill"].pick_random()])
		if d.has("boss"):
			world.explode(center(), 1, 6, 0, "barrel")
			world.emit("bossdead", [kind])
			if kind == "landlord":
				finale()
		world.tidy_bodies()
		if gib or d.has("fly"):
			world.fx.gore(center(), 70)
			world.monsters.erase(self)
			queue_free()
		return
	if randf() < d.pain:
		stun = 0.3
		wind = 0
		Sfx.at("pain", global_position, -4, 0.15)

func tick(dt: float) -> void:
	if not alive:
		if resting: return
		velocity.x *= 0.9
		velocity.z *= 0.9
		velocity.y -= Defs.GRAVITY * dt
		move_and_slide()
		rest_t = rest_t + dt if is_on_floor() and Vector2(velocity.x, velocity.z).length() < 0.2 else 0.0
		if rest_t > 0.4:   # a body on the floor costs nothing from here on
			resting = true
			col.disabled = true
		return
	remember(world.time)
	var p := target()
	if p == null or group != "":
		settle(dt)
		return
	think -= dt
	if think <= 0:
		think = 0.15
		los = p.global_position.distance_to(global_position) < 60 and world.sees(center(), p.eye())
		if los and not awake:
			var to := (p.global_position - global_position).normalized()
			if to.dot(facing()) > 0.2 or global_position.distance_to(p.global_position) < 4 and not p.crouched:
				wake()
		if los:
			seen_t = world.time
	if not awake:
		settle(dt)
		return
	stun = maxf(0, stun - dt)
	atk -= dt
	var dist := p.global_position.distance_to(global_position)
	aim_pitch = lerpf(aim_pitch, atan2(p.center().y - center().y, maxf(dist, 1.0)) if los else 0.0, 1 - exp(-6 * dt))
	var move := Vector3.ZERO
	if stun <= 0:
		if wind > 0:
			face(p.global_position, dt, 6)
			wind -= dt
			if wind <= 0:
				attack(p, dist)
		elif los and atk <= 0 and dist < d.range:
			wind = 0.35 if d.attack != "melee" else 0.18
			if burst > 0 and atk > -0.05 and d.attack in ["gun", "flame", "landlord"] and burst % int(d.get("burst", {"gun": 3, "flame": 14}.get(d.attack, 1))) != 0:
				wind = 0.01   # mid-burst: no new wind-up
		else:
			move = steer(p, dist, dt)
	if d.has("fly"):
		var floor_y: float = global_position.y - 1.5
		var hit: Dictionary = world.ray(global_position, global_position + Vector3.DOWN * 8)
		if hit: floor_y = hit.position.y
		var want: float = maxf(floor_y + 1.3, p.global_position.y + 1.2 if los else -INF) + sin(world.time * 2 + get_index()) * 0.4
		var s: Dictionary = world.level.sec_at(global_position)
		if not s.is_empty(): want = minf(want, s.c - 1.3)
		move.y = clampf((want - global_position.y) * 2, -3, 3)
		velocity = velocity.lerp(move, 1 - exp(-4 * dt))
		move_and_slide()
	else:
		var h := Vector3(velocity.x, 0, velocity.z).lerp(move, 1 - exp(-8 * dt))
		velocity = Vector3(h.x, maxf(velocity.y - Defs.GRAVITY * dt, -30), h.z)
		step_move(dt)

func settle(dt: float) -> void:
	if d.has("fly"):
		return
	if not grounded:
		velocity = Vector3(0, velocity.y - Defs.GRAVITY * dt, 0)
		step_move(dt)

func facing() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD

func face(pos: Vector3, dt: float, rate := 10.0) -> void:
	var to := pos - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1 - exp(-rate * dt))

func steer(p: Player, dist: float, dt: float) -> Vector3:
	var speed: float = d.speed
	var level_: bool = absf(p.global_position.y - global_position.y) < 0.7 or d.has("fly")
	strafe_t -= dt
	if strafe_t <= 0:
		strafe_t = randf_range(0.6, 1.6)
		strafe = [-1.0, 0.0, 1.0].pick_random()
	if los and level_ and (d.attack != "melee" or dist < 5):
		face(p.global_position, dt)
		var f := facing()
		if d.attack == "melee":
			return f * speed if dist > 1.9 else Vector3.ZERO
		var side := f.cross(Vector3.UP) * strafe
		var far := minf(12.0, d.range * 0.6)   # close in until the weapon can reach
		var ahead := (1.0 if d.range < 12 else 0.7) if dist > far else (-0.6 if dist < minf(5.0, d.range * 0.35) else 0.0)
		return (f * ahead + side * 0.8).limit_length(1) * speed
	repath -= dt
	if repath <= 0 or path.is_empty():
		repath = randf_range(0.5, 0.8)
		path = world_path(p.global_position)
	# Nudge sideways when wedged on scenery.
	stuck = stuck + dt if last_pos.distance_to(global_position) < speed * dt * 0.2 else 0.0
	last_pos = global_position
	while path.size() > 0 and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < 0.6:
		path.remove_at(0)
	if path.is_empty():
		return Vector3.ZERO
	face(path[0], dt)
	var to := path[0] - global_position
	to.y = 0
	to = to.normalized()
	if stuck > 0.5:
		to = to.rotated(Vector3.UP, 1.2 * (1 if get_index() % 2 else -1))
		if stuck > 1.0: stuck = 0
	return to * speed

func world_path(to: Vector3) -> PackedVector3Array:
	return World.find_path(world.nav, global_position, to)

func attack(p: Player, dist: float) -> void:
	if body: (body as CharRig).recoil = 1.0
	atk = d.rate * randf_range(0.8, 1.4)
	var from := center() + Vector3.UP * height * 0.12
	var to: Vector3 = p.center() - from
	match d.attack:
		"melee":
			if dist < d.range + 0.5 and los:
				world.damage(p, d.dmg, self, to.normalized() * 6, "claw")
				world.emit("snd", ["hit", global_position])
		"gun":
			var miss := 0.05 + p.velocity.length() * 0.006
			var dir := (to.normalized() + Vector3(randfn(0, miss), randfn(0, miss * 0.6), randfn(0, miss))).normalized()
			var h: Dictionary = world.hitscan(from, dir, 60, self, world.time)
			if h.kind == 2 and h.actor is Player:
				world.damage(h.actor, d.dmg, self, dir, "gun")
			elif h.kind == 3:
				h.thing.hurt(d.dmg, null, "gun")
			world.fx.shot(0, 3 if kind == "suit" else 1, from + facing() * 0.6, [[h.pos, h.kind, h.normal]])
			burst += 1
			if burst % int(d.get("burst", 3)) != 0:
				atk = 0.18 if kind != "suit" else 0.09
				wind = 0.0
		"flame":
			var dir := to.normalized()
			if los and dist < d.range and facing().dot(Vector3(dir.x, 0, dir.z).normalized()) > 0.8:
				world.damage(p, d.dmg, self, dir * 0.8, "fire")
			world.fx.flame(from + facing() * 0.9 + Vector3.DOWN * 0.25, dir)
			if burst % 4 == 0: world.emit("snd", ["rocket", from], false)
			burst += 1
			if burst % 14 != 0:
				atk = 0.08
		"landlord":
			boss_attack(p, dist, from, to)
		"plasma":
			world.launch("plasma", from, to.normalized() * 16, 0)
			Sfx.at("plasma", from)
		"rockets":
			if dist < 4.5:
				world.damage(p, 25, self, to.normalized() * 14 + Vector3.UP * 5, "stomp")
				world.emit("snd", ["hit", global_position])
				return
			var lead: Vector3 = to + p.velocity * (dist / 17.0) * 0.6
			var arm: Vector3 = from + facing().cross(Vector3.UP) * (0.9 if burst % 2 else -0.9)
			world.launch("mrocket", arm, (lead + from - arm).normalized() * 17, 0)
			Sfx.at("rocket", from)
			burst += 1
			if burst % 4 != 0:
				atk = 0.3

func _process(dt: float) -> void:
	if body:
		if not alive:
			(body as CharRig).die(dt)
			if resting and (body as CharRig).done(): set_process(false)
			return
		# Nobody sees it: skip the animation. Far away: a lower rate is plenty.
		anim_dt += dt
		var cam := get_viewport().get_camera_3d()
		if cam and not d.has("boss"):
			var far := cam.global_position.distance_to(global_position)
			if far > 7 and not cam.is_position_in_frustum(center()) and not cam.is_position_in_frustum(global_position): 
				anim_dt = minf(anim_dt, 0.05)
				return
			if anim_dt < (0.0 if far < 18 else (0.03 if far < 35 else 0.06)): return
		Models.pose(body, yaw, aim_pitch, velocity, false, true, false, 2 if kind == "scav" else 1, anim_dt, wind)
		anim_dt = 0.0

# --- The Landlord ----------------------------------------------------------
func boss_attack(p: Player, dist: float, from: Vector3, to: Vector3) -> void:
	var speed_up := 1.0 - (phase - 1) * 0.22
	if burst <= 0:   # choose the next move; the player can learn to read them
		var moves := ["gatling", "rockets"]
		if phase > 1: moves += ["ring"]
		if phase > 2: moves += ["ring", "rockets"]
		moves.erase(plan)
		plan = "stomp" if dist < 7.5 else moves.pick_random()
		burst = {"gatling": 22, "rockets": 6 + phase * 2, "ring": phase - 1, "stomp": 1}[plan]
		if plan != "gatling": world.emit("snd", ["growl", from])
	burst -= 1
	match plan:
		"gatling":
			var muzzle := global_position + Vector3.UP * 1.9 + facing() * 2.2 + facing().cross(Vector3.UP) * (0.9 if burst % 2 else -0.9)
			var dir: Vector3 = (p.center() - muzzle).normalized()
			var miss := 0.035 + p.velocity.length() * 0.007
			dir = (dir + Vector3(randfn(0, miss), randfn(0, miss * 0.5), randfn(0, miss))).normalized()
			var h: Dictionary = world.hitscan(muzzle, dir, 90, self, world.time)
			if h.kind == 2 and h.actor is Player: world.damage(h.actor, 5, self, dir, "gun")
			elif h.kind == 3: h.thing.hurt(8, null, "gun")
			world.fx.shot(0, 3, muzzle, [[h.pos, h.kind, h.normal]])
			atk = 0.085
		"rockets":
			var side := 1.0 if burst % 2 else -1.0
			var pod := global_position + Vector3.UP * 3.8 + facing().cross(Vector3.UP) * 1.85 * side + facing() * 0.8
			var aim: Vector3 = p.center() + p.velocity * randf_range(0.1, 0.8) + Vector3(randfn(0, 1.6), 0, randfn(0, 1.6))
			world.launch("mrocket", pod, (aim - pod).normalized() * 18, 0)
			world.emit("snd", ["rocket", pod], false)
			atk = 0.2
		"ring":   # low plasma wave: jump it
			for i in 28:
				var a := i * TAU / 28 + burst * 0.11
				var d_ := Vector3(cos(a), 0, sin(a))
				world.launch("plasma", global_position + d_ * 2.3 + Vector3.UP * 0.55, d_ * 13, 0)
			world.emit("snd", ["plasma", from])
			atk = 0.75
		"stomp":
			world.fx.boom(global_position + facing() * 2, 5.0, "stomp")
			for q in world.players.values():
				if q.alive and q.global_position.distance_to(global_position) < 9 and q.global_position.y < global_position.y + 1.0:
					world.damage(q, 30, self, (q.global_position - global_position).normalized() * 16 + Vector3.UP * 7, "stomp")
	if burst <= 0:
		atk = d.rate * randf_range(0.8, 1.3) * speed_up

func phase_check() -> void:
	var f: float = hp / (d.hp * Defs.SKILLS[world.skill].hp)
	var now := 1 if f > 0.66 else (2 if f > 0.33 else 3)
	if now <= phase:
		return
	phase = now
	burst = 0
	atk = 1.2
	world.emit("bossphase", [phase])
	# Call in the staff, but never bury the player in them.
	var staff: Array = ["suit", "drone", "suit"] if phase == 2 else ["welder", "drone", "suit", "drone"]
	for i in staff.size():
		if world.monsters.filter(func(m): return m.alive).size() > 6:
			break
		var a := i * TAU / staff.size() + yaw
		var spot := global_position + Vector3(cos(a), 0, sin(a)) * 9
		var s: Dictionary = world.level.sec_at(spot)
		if s.is_empty() or s.sky == false or s.f > global_position.y + 0.7:
			spot = global_position + Vector3(cos(a), 0, sin(a)) * 3.5
		spot.y = global_position.y
		var m: Monster = world.add_monster(staff[i], spot, yaw)
		world.stats.total += 1
		m.wake()
		world.fx.spark(m.center(), Color(1, 0.7, 0.2), 30)

func finale() -> void:
	## A chain of explosions, then the throne gives out.
	for m in world.monsters.duplicate():
		if m != self and m.alive: m.take_hit(9999, null, "rocket")
	for i in 9:
		var t := get_tree().create_timer(i * 0.22, false)
		t.timeout.connect(func():
			if is_inside_tree():
				world.fx.boom(global_position + Vector3(randf_range(-2, 2), randf_range(1, 5), randf_range(-2, 2)), 4.0, "rocket"))
