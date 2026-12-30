class_name World extends Node3D
## One running game. On the server (or in single-player) this is the whole simulation; on a
## client it predicts the local player and displays what the server reports.
signal finished(result: Dictionary)
signal round_done            # arena: the winner has been admired long enough

var level: LevelData
var level_id := ""
var mode := "solo"          # solo | arena
var skill := 1
var server := true
var visuals := true
var time := 0.0
var tick := 0
var nav: AStar3D
var players := {}           # pid -> Player
var monsters: Array = []
var projectiles := {}       # id -> Projectile
var things: Array = []      # Thing or null, indexed by thing id
var active: Array = []      # the things that have something to do every tick
var next_proj := 1
var next_bot := -1
var my_pid := 1
var view = null             # LocalView, absent on a dedicated server
var fx: Fx = null
var stats := {kills=0, total=0, secrets=0, secrets_total=0, time=0.0}
var over_t := 0.0
var frag_limit := 20
var coach = null            # ClaudeCoach
var used_colors := 0
var dedicated := false
var chaos: Chaos = null
var pull := 1.0             # gravity, changed by chaos events
var wind := Vector3.ZERO
var black := false          # all lights out
var dice := false           # everybody gets a random fighter, every life
var rotate := false         # a new map every round
var powered := false        # the lights came back on
var env: WorldEnvironment = null
# Client prediction
var pending: Array = []
var seq := 0
var clock_off := INF
var last_snap := -1.0
var corrections := 0
var errors: Array = []      # size of each correction, for the network test

func start(p_level: String, p_mode: String, p_skill: int, p_server: bool) -> void:
	level_id = p_level
	mode = p_mode
	skill = p_skill
	server = p_server
	visuals = DisplayServer.get_name() != "headless"
	level = LevelData.load_level(level_id)
	LevelBuild.build(level, self, visuals)
	nav = LevelBuild.nav(level)
	fx = Fx.new()
	fx.world = self
	fx.enabled = visuals
	add_child(fx)
	if visuals:
		env = Models.environment(level)
		add_child(env)
	for t in level.things:
		if t.type == "monster":
			things.append(null)
			if server and mode == "solo":
				add_monster(t.kind, t.pos, deg_to_rad(t.get("yaw", 0)), t.get("group", ""))
				stats.total += 1
			continue
		var n := Thing.new()
		add_child(n)
		n.setup(self, t)
		things.append(n)
		if t.type in ["door", "pickup", "secret", "trigger", "barrel", "fountain", "slot", "zip"]:
			active.append(n)
		if t.type == "secret":
			stats.secrets_total += 1
	if mode == "arena":
		chaos = Chaos.new()
		add_child(chaos)
		chaos.setup(self)
	Net.world = self

func _exit_tree() -> void:
	if Net.world == self:
		Net.world = null

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Defs.L_WORLD))

func sees(a: Vector3, b: Vector3) -> bool:
	return ray(a, b).is_empty()

func human_count() -> int:
	var n := 0
	for p in players.values():
		if p.brain == null:
			n += 1
	return n

# --- Players ---------------------------------------------------------------
func add_player(pid: int, pname: String, col := -1, cls := 0) -> Player:
	var p := Player.new()
	if col < 0:
		col = used_colors
		used_colors += 1
	p.setup(self, pid, pname, Defs.COLORS[col % Defs.COLORS.size()], cls)
	p.set_meta("col", col)
	add_child(p)
	players[pid] = p
	p.is_local = pid == my_pid and not dedicated
	dress(p)
	return p

func dress(p: Player) -> void:
	## The body other people see; replaced when the player becomes another fighter.
	if not visuals or p.is_local:
		return
	if p.body: p.body.queue_free()
	p.body = Models.fighter(p.cls, p.color)
	p.add_child(p.body)
	var tag := Label3D.new()
	tag.text = p.pname
	tag.modulate = p.color.lightened(0.4)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.004
	tag.font_size = 48
	tag.position.y = 2.15
	p.body.add_child(tag)

func add_bot(pname: String, bot_skill: float) -> Player:
	var p := add_player(next_bot, pname, -1, randi() % Defs.FIGHTERS.size())
	next_bot -= 1
	p.brain = BotBrain.new(self, p, bot_skill)
	respawn(p)
	emit("join", [p.pid, p.pname, p.get_meta("col"), p.cls])
	return p

func admit(pid: int, pname: String, cls := 0) -> void:
	if pname == "":
		pname = "Player"
	var taken := players.values().map(func(q): return q.pname)
	var base := pname
	var i := 2
	while pname in taken:
		pname = "%s %d" % [base.left(13), i]
		i += 1
	var p := add_player(pid, pname, -1, cls)
	Net.welcome.rpc_id(pid, info_for(pid))
	respawn(p)
	emit("join", [pid, pname, p.get_meta("col"), p.cls])
	if level.snipe and players.size() > SEATS:   # one roof each, and one to spare
		for q in players.values():
			if q.brain and not (coach and coach.bot == q):
				emit("leave", [q.pid])
				break
	emit("msg", [pname + " joined the brawl"])
	print("[server] %s joined (%d players)" % [pname, human_count()])

func info_for(pid: int) -> Dictionary:
	var list := players.values().map(func(q): return [q.pid, q.pname, q.get_meta("col"), q.frags, q.deaths, q.cls])
	var projs := projectiles.values().map(func(q): return [q.id, q.kind, q.position, q.vel, q.owner_pid, q.normal])
	return {pid=pid, level=level_id, mode=mode, skill=skill, time=time, players=list, projs=projs, limit=frag_limit, dice=dice,
		chaos=chaos.state() if chaos else ["", 0.0, Vector3.ZERO, 0.0], things=things.map(func(t): return 0 if t == null else t.state)}

func on_welcome(info: Dictionary) -> void:
	my_pid = info.pid
	time = info.time
	frag_limit = info.limit
	dice = info.dice
	for q in info.players:
		if not players.has(q[0]):
			var p := add_player(q[0], q[1], q[2], q[5])
			p.frags = q[3]
			p.deaths = q[4]
	for i in things.size():
		if things[i] != null:
			things[i].set_state(info.things[i], true)
	for q in info.projs:
		on_event("proj", q)
	if chaos and info.chaos[0] != "": chaos.apply(info.chaos[0], info.chaos[1], info.chaos[2], minf(info.chaos[3], Chaos.LEAD - 0.1))

func drop_player(pid: int) -> void:
	if players.has(pid):
		print("[server] %s left" % players[pid].pname)
		emit("msg", [players[pid].pname + " chickened out"])
		emit("leave", [pid])

const SEATS := 9
func empty_roof(besides = null) -> Array:
	## Sniper maps: a place on a roof with nobody on it.
	var ok := level.spawns.filter(func(s): return players.values().all(func(q): return q == besides or not q.alive or q.global_position.distance_to(s[0]) > 17))
	if besides: ok = ok.filter(func(s): return besides.global_position.distance_to(s[0]) > 17)
	return ok.pick_random() if ok else []

func pick_spawn() -> Array:
	## Farthest-from-danger spawn point, with a bit of luck mixed in.
	if level.snipe:
		var roof := empty_roof()
		if roof: return roof
	var best: Array = level.spawns[0]
	var score := -INF
	for s in level.spawns:
		var near := 60.0
		for q in players.values():
			if q.alive:
				near = minf(near, q.global_position.distance_to(s[0]))
		near += randf() * 12
		if near > score:
			score = near
			best = s
	return best

func respawn(p: Player) -> void:
	var s := pick_spawn()
	if mode == "arena":
		var roll := dice or p.choice < 0
		var to := p.choice
		if roll: to = range(Defs.FIGHTERS.size()).filter(func(i): return i != p.cls).pick_random()
		if level.snipe:
			roll = false
			to = Defs.SHARP
		if roll or to != p.cls: emit("fighter", [p.pid, to, roll])
	p.reset_kit()
	p.crouched = false
	p.set_height(Defs.STAND_H)
	p.global_position = s[0]
	p.velocity = Vector3.ZERO
	p.yaw = s[1]
	p.pitch = 0
	p.collision_layer = Defs.L_ACTOR
	p.trail.clear()
	if mode == "arena":
		p.shield_t = 1.5
	emit("spawn", [p.pid, s[0], s[1]])

# --- Main loop -------------------------------------------------------------
func _physics_process(dt: float) -> void:
	tick += 1
	time += dt
	if server:
		if dedicated and human_count() == 0 and not Cfg.args.has("test"):
			return
		server_tick(dt)
	else:
		client_tick(dt)
	for q in projectiles.values():
		q.step(dt)
	for t in active:
		t.tick(dt)

func server_tick(dt: float) -> void:
	if mode == "solo" and over_t <= 0:
		stats.time += dt
	for p: Player in players.values():
		if p.brain:
			run_cmd(p, p.brain.think(dt), dt)
		elif p.is_local:
			if view:
				run_cmd(p, view.make_cmd(), dt)
		else:
			run_queue(p, dt)
		p.remember(time)
	if chaos: chaos.tick(dt)
	for m in monsters.duplicate():
		m.tick(dt)
	if tick % 15 == 0:
		for a in players.values() + monsters:
			if a.alive and a.burn_t > 0:
				if level.water_at(a.global_position + Vector3.UP * 0.5): a.burn_t = 0.0
				else: burn(a)
	if over_t > 0:
		over_t -= dt
		if over_t <= 0 and mode == "arena" and rotate:
			over_t = 0.5   # nobody gets hurt while the next map loads
			round_done.emit()
		elif over_t <= 0 and mode == "arena":
			for t in things:   # barrels and crates are back too
				if t and t.type in ["barrel", "crate"] and t.state == 0:
					t.hp = 20
					t.timer = 0.0
					set_thing(t.id, 1)
			for p in players.values():
				p.frags = 0
				p.deaths = 0
				respawn(p)
			emit("newround", [])
	if Net.online and tick % 2 == 0:
		send_snapshots()

func run_queue(p: Player, dt: float) -> void:
	if p.queue.is_empty():
		p.starve += 1
		if p.starve > 15:   # client is lagging: keep physics honest without input
			run_cmd(p, [p.last_seq, 0.0, 0.0, p.yaw, p.pitch, 0, p.want_weapon, time], dt)
		return
	p.starve = 0
	var n := 2 if p.queue.size() > 5 else 1
	for i in n:
		var c: Array = p.queue.pop_front()
		p.last_seq = c[0]
		run_cmd(p, c, dt)

func receive_cmds(pid: int, list: Array) -> void:
	var p: Player = players.get(pid)
	if p == null or p.is_local or list.size() > 8:
		return
	for c in list:
		# Never trust the wire: check shape, types and ranges.
		if not (c is Array) or c.size() != 8 or not (c[0] is int) or not (c[5] is int) or not (c[6] is int):
			continue
		var ok := true
		for i in [1, 2, 3, 4, 7]:
			if not (c[i] is float) or not is_finite(c[i]):
				ok = false
		var newest: int = p.queue.back()[0] if not p.queue.is_empty() else p.last_seq
		if ok and c[0] > newest and p.queue.size() < 12:
			c[1] = clampf(c[1], -1, 1)
			c[2] = clampf(c[2], -1, 1)
			c[6] = clampi(c[6], 0, Defs.WEAPONS.size() - 1)
			p.queue.append(c)

func run_cmd(p: Player, c: Array, dt: float) -> void:
	if not p.alive:
		p.yaw = c[3]
		p.pitch = c[4]
		var edge: int = c[5] & ~p.prev_b
		p.prev_b = c[5]
		p.respawn_t -= dt
		if mode == "arena" and p.respawn_t <= 0 and (p.brain or edge & (Defs.B_FIRE | Defs.B_JUMP)):
			respawn(p)
		return
	p.shield_t = maxf(0, p.shield_t - dt)
	p.view_t = clampf(c[7], time - 0.4, time)
	p.want_weapon = c[6]
	var pressed := p.simulate(c, dt)
	if p.global_position.y < level.abyss and over_t <= 0:
		p.shield_t = 0
		var by = p.hit_by if is_instance_valid(p.hit_by) and time - p.hit_at < 5 else null
		kill_player(p, by, "edge" if by else ("quake" if chaos and chaos.live() and chaos.kind == "quake" else "fall"))
		return
	var ground := level.sec_at(p.global_position)
	if not ground.is_empty() and ground.hurt > 0 and p.global_position.y < ground.f + 0.3 and tick % 20 == 0:
		damage(p, int(ground.hurt), null, Vector3.UP * 2.5, "lava")
		if not p.alive: return
	if level.water_at(p.eye()) and over_t <= 0:
		p.air_t += dt
		if p.air_t >= 1.0:   # no hiding down there: one health per second, armor does not help
			p.air_t -= 1.0
			p.hp -= 1
			emit("drown", [p.pid])
			if p.hp <= 0:
				kill_player(p, null, "drown")
				return
	weapons(p, c[5], pressed, dt)
	if pressed & Defs.B_USE:
		use(p)
	if pressed & Defs.B_MED and p.medkit > 0 and p.hp < p.f.hp:
		var n := mini(p.medkit, int(p.f.hp) - p.hp)
		p.hp += n
		p.medkit -= n
		emit("snd", ["drink", p.global_position])

# --- Weapons ---------------------------------------------------------------
func weapons(p: Player, b: int, pressed: int, dt: float) -> void:
	p.fire_t = maxf(0, p.fire_t - dt)
	if p.want_weapon != p.weapon and p.fire_t <= 0 and p.want_weapon in p.weapons:
		p.weapon = p.want_weapon
		p.fire_t = 0.22
	if pressed & Defs.B_KICK and p.kick_t <= 0:
		p.kick_t = 0.5
		shoot(p, Defs.W.BOOT)
	if pressed & Defs.B_PUNCH and p.punch_t <= 0:
		p.punch_t = 0.3
		shoot(p, Defs.W.FIST)
	if pressed & Defs.B_ALT and (not p.f.scope or p.weapon in [Defs.W.PIPE, Defs.W.MINE]):
		var boom := false
		for q in projectiles.values():
			if q.kind == "pipe" and q.owner_pid == p.pid and q.age > 0.15:
				boom = true
				detonate(q)
		if boom:
			emit("snd", ["click", p.global_position])
	var w: Dictionary = Defs.WEAPONS[p.weapon]
	if not (b & Defs.B_FIRE if w.auto else pressed & Defs.B_FIRE) or p.fire_t > 0:
		return
	if w.use > 0 and p.ammo[w.ammo] < w.use:
		p.fire_t = 0.3
		emit("empty", [p.pid])
		return
	if p.weapon == Defs.W.MINE and not plant_mine(p):
		p.fire_t = 0.3
		return
	p.fire_t = w.rate
	if w.use > 0:
		p.ammo[w.ammo] -= w.use
	p.fire_seen += 1
	p.shot_at = time
	p.shield_t = 0
	shoot(p, p.weapon)

func shoot(p: Player, wi: int) -> void:
	var w: Dictionary = Defs.WEAPONS[wi]
	var from := p.eye()
	var dir := p.aim()
	if wi == Defs.W.ROCKET:
		launch("rocket", from + dir * 0.6 + Vector3.DOWN * 0.12, dir * 27, p.pid)
	elif wi == Defs.W.PIPE:
		launch("pipe", from + dir * 0.4, dir * 13 + Vector3.UP * 3.5 + p.velocity * 0.5, p.pid)
	elif wi == Defs.W.NADE:
		launch("nade", from + dir * 0.6 + Vector3.DOWN * 0.1, dir * 21 + Vector3.UP * 2.5 + p.velocity * 0.4, p.pid)
	var melee := wi == Defs.W.BOOT or wi == Defs.W.FIST
	var how := "kick" if wi == Defs.W.BOOT else ("punch" if melee else "gun")
	var spread: float = w.spread * p.f.spread * (p.f.zoom_spread if p.zoomed else 1.0)
	if wi == Defs.W.RIFLE and p.zoomed: spread = 0.0
	var dmg: int = int(w.dmg * (p.f.melee if melee else 1.0))
	var ends := []
	if wi == Defs.W.RAIL: ends = rail(p, from, dir, w)
	elif wi == Defs.W.FLAME: torch(p, from, dir, w)
	for i: int in int(w.pellets):
		var d := dir
		if w.pellets > 1:   # shot fills the whole circle evenly, so it opens up at arm's length too
			var a := i * 2.4 + randf() * 0.6
			var o: float = sqrt((i + 0.5) / w.pellets) * spread * 1.6 * randf_range(0.8, 1.15)
			d = (dir + Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, p.pitch) * Vector3(cos(a) * o, sin(a) * o, 0)).normalized()
		elif spread > 0:
			d = (dir + Basis(Vector3.UP, p.yaw) * Vector3(randfn(0, spread), randfn(0, spread), 0)).normalized()
		var h := lob(from, d, w.range, p, p.view_t) if wi == Defs.W.RIFLE else hitscan(from, d, w.range, p, p.view_t)
		ends.append([h.pos, h.kind, h.normal])
		if h.kind == 2:
			var top: float = h.actor.global_position.y + h.actor.height
			var head: bool = not melee and not (h.actor is Monster and h.actor.d.has("fly")) and h.pos.y > top - h.actor.height * 0.2
			if head and wi == Defs.W.RIFLE: dmg = 250
			damage(h.actor, dmg, p, d * (8.0 if wi == 0 else (3.0 if melee else 1.6)), "head" if head else how)
		elif h.kind == 3:
			h.thing.hurt(dmg, p, how)
	emit("fire", [p.pid, wi, from, ends], false)
	if not melee:
		noise(from, 20)

func rail(p: Player, from: Vector3, dir: Vector3, w: Dictionary) -> Array:
	## Goes through everybody in line; only walls stop it.
	var end: Vector3 = from + dir * w.range
	var hit := ray(from, end)
	if hit:
		end = hit.position
		if hit.collider.has_meta("thing"): hit.collider.get_meta("thing").hurt(w.dmg, p, "gun")
	var ends := [[end, 1 if hit else 0, hit.normal if hit else -dir]]
	for a in players.values() + monsters:
		if a == p or not a.alive: continue
		var r: Array = a.rewound(p.view_t)
		var t := capsule_hit(from, dir, from.distance_to(end), r[0], r[1], a.radius)
		if t >= 0:
			ends.append([from + dir * t, 2, -dir])
			damage(a, w.dmg, p, dir * 6, "rail")
	return ends

func torch(p: Player, from: Vector3, dir: Vector3, w: Dictionary) -> void:
	for a in players.values() + monsters:
		if a == p or not a.alive: continue
		var to: Vector3 = a.center() - from
		var far: float = maxf(0, to.length() - a.radius)
		if far > w.range or far > 1.0 and dir.dot(to.normalized()) < cos(0.16 + a.radius / to.length()) or not sees(from, a.center()): continue
		a.burn_t = 2.5
		a.burn_by = p
		damage(a, w.dmg, p, dir * 0.5, "fire")
	for t in things:
		if t and t.solid_thing() and t.type != "crack":
			var to: Vector3 = t.center() - from
			if to.length() < w.range and dir.dot(to.normalized()) > 0.95: t.hurt(w.dmg, p, "fire")

func burn(a) -> void:
	## Called every quarter second for anyone on fire.
	a.burn_t -= 0.25
	fx.burst(a.center(), 5, Color(1, 0.45, 0.08), 1.6, 0.5, 0.2, 4, 5.0)
	damage(a, 3, a.burn_by if is_instance_valid(a.burn_by) else null, Vector3.ZERO, "fire")

func hitscan(from: Vector3, dir: Vector3, dist: float, shooter, at_t: float) -> Dictionary:
	## Returns {pos, normal, kind: 0 miss, 1 world, 2 actor, 3 thing}. Actors are tested where
	## the shooter saw them, so a well-aimed shot on a laggy link still counts.
	var out := {pos=from + dir * dist, normal=-dir, kind=0}
	var hit := ray(from, from + dir * dist)
	if hit:
		dist = from.distance_to(hit.position)
		out = {pos=hit.position, normal=hit.normal, kind=1}
		if hit.collider.has_meta("thing"):
			out.kind = 3
			out.thing = hit.collider.get_meta("thing")
	for a in players.values() + monsters:
		if a == shooter or not a.alive:
			continue
		var r: Array = a.rewound(at_t)
		var t := capsule_hit(from, dir, dist, r[0], r[1], a.radius)
		if t >= 0 and t < dist:
			dist = t
			out = {pos=from + dir * t, normal=-dir, kind=2, actor=a}
	return out

func lob(from: Vector3, dir: Vector3, dist: float, shooter, at_t: float) -> Dictionary:
	## A bullet that falls on its way: short straight pieces along the curve, until one of them hits.
	const PIECE := 5.0
	var a := from
	var out := {}
	for i in int(dist / PIECE):
		var b := Defs.arc(from, dir, (i + 1) * PIECE)
		out = hitscan(a, (b - a).normalized(), a.distance_to(b), shooter, at_t)
		if out.kind != 0: break
		a = b
	return out

func gauge(from: Vector3, dir: Vector3, me: Player) -> float:
	## The range finder: metres to whatever is in the middle of the scope, or -1 for open sky.
	var d := 400.0
	var hit := ray(from, from + dir * d)
	if hit: d = from.distance_to(hit.position)
	for a in players.values() + monsters:
		if a == me or not a.alive: continue
		var t := capsule_hit(from, dir, d, a.global_position, a.height, a.radius)
		if t >= 0: d = minf(d, t)
	var end := from + dir * d   # the walls around the map cannot be seen: that is sky too
	return d if d < 400 and end.x > 0.5 and end.z > 0.5 and end.x < level.w * 2 - 0.5 and end.z < level.d * 2 - 0.5 else -1.0

static func capsule_hit(from: Vector3, dir: Vector3, dist: float, feet: Vector3, h: float, r: float) -> float:
	var a := feet + Vector3.UP * minf(r, h / 2)
	var b := feet + Vector3.UP * maxf(h - r, h / 2 + 0.001)
	var c := Geometry3D.get_closest_points_between_segments(from, from + dir * dist, a, b)
	var gap := c[0].distance_to(c[1])
	if gap > r:
		return -1.0
	return maxf(0, from.distance_to(c[0]) - sqrt(r * r - gap * gap))

func plant_mine(p: Player) -> bool:
	var hit := ray(p.eye(), p.eye() + p.aim() * 2.6)
	if hit.is_empty() or hit.collider.has_meta("thing"):
		return false
	launch("mine", hit.position + hit.normal * 0.06, Vector3.ZERO, p.pid, hit.normal)
	return true

func launch(kind: String, pos: Vector3, vel: Vector3, owner_pid: int, normal := Vector3.UP) -> void:
	emit("proj", [next_proj, kind, pos, vel, owner_pid, normal])
	next_proj += 1

func detonate(q: Projectile) -> void:
	if not projectiles.has(q.id):
		return
	var pos := q.position
	emit("unproj", [q.id])
	var d: Dictionary = Projectile.KINDS[q.kind]
	explode(pos, d.dmg, d.radius, q.owner_pid, q.kind)

func explode(pos: Vector3, dmg: float, rad: float, owner_pid: int, kind: String) -> void:
	emit("boom", [pos, rad, kind])
	noise(pos, 26)
	var by = players.get(owner_pid)
	for a in players.values() + monsters:
		if not a.alive:
			continue
		var c: Vector3 = a.center()
		var gap: float = maxf(0, c.distance_to(pos) - a.radius)
		if gap > rad or not sees(pos, c):
			continue
		if a is Monster and kind in ["mrocket", "plasma"]:
			continue   # monsters shrug off friendly fire
		var k: float = 1.0 - 0.75 * gap / rad
		var amount := dmg * k * (0.5 if a == by else 1.0)
		var push: Vector3 = (c - pos).normalized() * 11 * k + Vector3.UP * 3 * k
		damage(a, int(amount), by, push, kind)
	for t in things:
		if t and t.solid_thing() and t.center().distance_to(pos) < rad + 0.8:
			t.hurt(dmg, by, "boom")

func noise(pos: Vector3, dist: float) -> void:
	for m in monsters:
		if not m.awake and m.group == "" and m.global_position.distance_to(pos) < dist and absf(m.global_position.y - pos.y) < 5:
			m.hear()

func damage(a, amount: int, by, push: Vector3, kind: String) -> void:
	if not a.alive or amount <= 0:
		return
	a.velocity += push * (a.f.push if a is Player else 1.0)
	if a is Monster:
		a.take_hit(amount, by, kind)
		if not a.alive and by is Player and not a.d.has("boss"):
			emit("down", [by.pid, a.d.label, method(by, kind), combo(by)])
		if by is Player:
			emit("hitmark", [by.pid], false)
		return
	var p: Player = a
	if p.shield_t > 0 or over_t > 0:
		return
	if not (by is Player) and mode == "solo":
		amount = maxi(1, int(amount * Defs.SKILLS[skill].dmg))
	var soak := mini(p.armor, int(amount * 0.5))
	p.armor -= soak
	p.hp -= amount - soak
	p.last_hurt = time
	if by is Player and by != p:
		p.hit_by = by
		p.hit_at = time
	emit("hurt", [p.pid, amount, by.global_position if by and by != p else p.global_position])
	if by is Player and by != p:
		emit("hitmark", [by.pid], false)
		if p.brain:
			p.brain.provoked(by)
	if p.hp <= 0:
		kill_player(p, by, kind)

func kill_player(p: Player, by, kind: String) -> void:
	p.alive = false
	p.hp = 0
	p.deaths += 1
	p.streak = 0
	p.multi = 0
	var n := 0
	var run := 0
	p.respawn_t = 2.0
	p.collision_layer = 0
	p.velocity = Vector3.ZERO
	p.jet_on = false
	var k := 0
	if by is Player and by != p:
		by.frags += 1
		by.streak += 1
		n = combo(by)
		run = by.streak
		k = by.pid
	elif (by is Player or by == null) and not kind in Defs.WEATHER:
		p.frags -= 1 if mode == "arena" else 0
	kind = method(by, kind)
	p.hit_by = null
	emit("die", [p.pid, k, kind, n, run])
	for q in projectiles.values():
		if q.owner_pid == p.pid and q.kind == "pipe":
			emit("unproj", [q.id])
	emit("score", players.values().map(func(q): return [q.pid, q.frags, q.deaths]))
	if by is Player and by != p and randf() < 0.35:
		emit("quip", [by.pid, Defs.QUIPS.kill.pick_random()])
	if coach:
		coach.note("%s was killed by %s (%s)" % [p.pname, by.pname if by is Player and by != p else "their own stupidity", kind])
	if mode == "arena" and by is Player and by.frags >= frag_limit and over_t <= 0:
		over_t = 8.0
		emit("over", [by.pid])

func method(by, kind: String) -> String:
	## "gun" says little: name the weapon that did it.
	if kind != "gun" or not by is Player: return kind
	return {Defs.W.PISTOL: "pistol", Defs.W.SHOTGUN: "shotgun", Defs.W.CHAIN: "chain", Defs.W.RIFLE: "rifle"}.get(by.weapon, "pistol")

func combo(by: Player) -> int:
	## How many in quick succession, this one included.
	by.multi = by.multi + 1 if time - by.last_frag < 3.5 else 1
	by.last_frag = time
	return by.multi

func choose(pid: int, cls: int) -> void:
	## Another fighter for the next life.
	if players.has(pid) and mode == "arena":
		players[pid].choice = clampi(cls, -1, Defs.FIGHTERS.size() - 1)

func send_choice(cls: int) -> void:
	if server: choose(my_pid, cls)
	else: Net.pick.rpc_id(1, cls)

# --- Things ----------------------------------------------------------------
func use(p: Player) -> void:
	## Use whatever is in reach and roughly in front of the player.
	var best = null
	var score := 2.7
	for t in things:
		if t == null or not t.usable():
			continue
		var to: Vector3 = t.center() - p.eye()
		var flat := Vector3(to.x, 0, to.z)
		if absf(to.y) > 2.2 or flat.length() > score:
			continue
		if flat.length() > 0.9 and flat.normalized().dot(Basis(Vector3.UP, p.yaw) * Vector3.FORWARD) < 0.35:
			continue
		score = flat.length()
		best = t
	if best:
		best.use(p)
	else:
		emit("snd", ["throw", p.global_position], false)

func set_thing(id: int, state: int) -> void:
	emit("thing", [id, state])

func fire_group(g: String) -> void:
	for m in monsters:
		if m.group == g:
			m.group = ""
			m.wake()
			fx.spark(m.center(), Color(0.4, 0.8, 1), 24)

func add_monster(kind: String, pos: Vector3, yaw: float, group := "") -> Monster:
	var m := Monster.new()
	m.setup(self, kind, group)
	m.tag = group
	add_child(m)
	m.global_position = pos + Vector3.UP * (1.3 if m.d.has("fly") else 0.05)
	m.yaw = yaw
	m.home = m.global_position
	monsters.append(m)
	return m

func tidy_bodies() -> void:
	## Long fights: the oldest bodies nobody is looking at make room for new ones.
	var dead := monsters.filter(func(m): return not m.alive)
	var cam := get_viewport().get_camera_3d() if visuals else null
	for m in dead:
		if dead.size() <= 20: return
		if m.d.has("boss") or not m.resting or cam and cam.is_position_in_frustum(m.global_position) and cam.global_position.distance_to(m.global_position) < 30: continue
		dead.erase(m)
		monsters.erase(m)
		m.queue_free()

func boss():
	var b = null
	for m in monsters:
		if m.d.has("boss") and m.alive and (b == null or m.awake and not b.awake):
			b = m
	return b

func finish_level() -> void:
	if over_t > 0:
		return
	over_t = 1.0
	emit("quip", [my_pid, Defs.QUIPS.exit[maxi(0, Defs.CAMPAIGN.find(level_id))]])
	finished.emit(stats)

# --- Events ----------------------------------------------------------------
signal happened(type: String, args: Array)

func emit(type: String, a: Array, reliable := true) -> void:
	if not server:
		return
	happened.emit(type, a)
	on_event(type, a)
	if Net.online and not multiplayer.get_peers().is_empty():
		if reliable:
			Net.ev.rpc(type, a)
		else:
			Net.fx.rpc(type, a)

func on_event(type: String, a: Array) -> void:
	match type:
		"proj":
			var q := Projectile.new()
			q.setup(self, a)
			add_child(q)
			projectiles[q.id] = q
		"unproj":
			if projectiles.has(a[0]):
				projectiles[a[0]].queue_free()
				projectiles.erase(a[0])
		"thing":
			things[a[0]].set_state(a[1], false)
		"join":
			if not players.has(a[0]):
				add_player(a[0], a[1], a[2], a[3])
		"leave":
			if players.has(a[0]):
				players[a[0]].queue_free()
				players.erase(a[0])
		"spawn":
			var p: Player = players.get(a[0])
			if p:
				if not server:
					p.snaps.clear()
					p.alive = true
					if p.is_local:
						pending.clear()
				p.global_position = a[1]
				if p.is_local and view:
					view.look(a[2], 0)
				fx.spark(a[1] + Vector3.UP, p.color, 20)
				Sfx.at("spawn", a[1], -6)
		"die":
			var p: Player = players.get(a[0])
			if p:
				p.alive = false
				fx.gore(p.global_position + Vector3.UP, 60 if a[2] in ["rocket", "pipe", "mine", "nade", "barrel", "lightning"] else 26)
				Sfx.at("die", p.global_position)
		"fighter":
			var p: Player = players.get(a[0])
			if p and a[1] != p.cls:
				p.become(a[1])
				dress(p)
		"chaos":
			if chaos: chaos.apply(a[0], a[1], a[2])
		"warn":
			fx.warn(a[0])
		"bolt":
			fx.bolt(a[0])
		"warp":
			if players.has(a[0]):
				players[a[0]].global_position = a[1]
		"score":
			for s in a:
				if players.has(s[0]):
					players[s[0]].frags = s[1]
					players[s[0]].deaths = s[2]
		"boom":
			fx.boom(a[0], a[1], a[2])
		"fire":
			fx.shot(a[0], a[1], a[2], a[3])
		"snd":
			Sfx.at(a[0], a[1])
	if view:
		view.on_event(type, a)

func chat(pid: int, text: String) -> void:
	text = Defs.clean(text, 120)
	if text == "" or not players.has(pid):
		return
	emit("chat", [pid, players[pid].pname, text])
	if coach and players[pid].brain == null:
		coach.heard(players[pid].pname, text)

func send_chat(text: String) -> void:
	if server:
		chat(my_pid, text)
	else:
		Net.say.rpc_id(1, text)

# --- Snapshots -------------------------------------------------------------
func send_snapshots() -> void:
	var all := []
	for p: Player in players.values():
		var f := (1 if p.alive else 0) | (2 if p.crouched else 0) | (4 if p.jet_on else 0) | (8 if p.grounded else 0) | (16 if p.shield_t > 0 else 0) | (32 if p.light_on else 0) | (64 if p.zoomed else 0)
		all.append([p.pid, p.global_position, snappedf(p.yaw, 0.001), snappedf(p.pitch, 0.001), p.weapon, f])
	for id in multiplayer.get_peers():
		if players.has(id):
			var p: Player = players[id]
			Net.snap.rpc_id(id, [time, p.last_seq, p.pack_move(), p.pack_status(), all])

func on_snapshot(s: Array) -> void:
	if server or s[0] <= last_snap:
		return
	last_snap = s[0]
	var now := Time.get_ticks_msec() / 1000.0
	var off: float = s[0] - now
	clock_off = off if clock_off == INF or absf(off - clock_off) > 0.5 else (off if off > clock_off else lerpf(clock_off, off, 0.02))
	for o in s[4]:
		var p: Player = players.get(o[0])
		if p == null or p.is_local:
			continue
		p.snaps.append([s[0], o[1], o[2], o[3]])
		if p.snaps.size() > 20:
			p.snaps.pop_front()
		p.weapon = o[4]
		p.alive = o[5] & 1
		p.jet_on = o[5] & 4
		p.grounded = o[5] & 8
		p.light_on = o[5] & 32
		p.zoomed = o[5] & 64
		if p.crouched != bool(o[5] & 2):
			p.crouched = not p.crouched
			p.set_height(Defs.CROUCH_H if p.crouched else Defs.STAND_H)
	var me: Player = players.get(my_pid)
	if me == null:
		return
	me.unpack_status(s[3])
	# Compare the server's result with what we predicted for the same command.
	var predicted = null
	while not pending.is_empty() and pending[0][0][0] <= s[1]:
		predicted = pending.pop_front()
	if predicted == null:
		return   # nothing new was acknowledged since the last snapshot
	if predicted[1].distance_to(s[2][0]) < 0.06 and predicted[2] == s[2][4]:
		me.jet_fuel = maxf(me.jet_fuel, s[2][5]) if s[2][5] > me.jet_fuel + 5 else me.jet_fuel
		return
	corrections += 1
	var before := me.global_position
	me.unpack_move(s[2])
	if me.alive:
		for c in pending:
			me.simulate(c[0], Defs.TICK)
			c[1] = me.global_position
			c[2] = me.jet_on
	errors.append(before.distance_to(me.global_position))
	if view and before.distance_to(me.global_position) < 2.0:
		view.nudge(before - me.global_position)

func view_time() -> float:
	return time if server or clock_off == INF else Time.get_ticks_msec() / 1000.0 + clock_off - 0.1

func client_tick(dt: float) -> void:
	if chaos: chaos.tick(dt)
	var me: Player = players.get(my_pid)
	if me == null or view == null:
		return
	var c: Array = view.make_cmd()
	seq += 1
	c[0] = seq
	c[7] = view_time()
	if me.alive:
		me.simulate(c, dt)
		view.predict_fire(c, dt)
	pending.append([c, me.global_position, me.jet_on])
	if pending.size() > 120:
		pending.pop_front()
	# Resend recent commands so one lost packet costs nothing.
	Net.cmds.rpc_id(1, pending.slice(-3).map(func(q): return q[0]))

func _process(dt: float) -> void:
	if not visuals and server:
		return
	var t := view_time()
	for p: Player in players.values():
		if p.is_local:
			continue
		if not server and p.snaps.size() > 0:
			while p.snaps.size() > 2 and p.snaps[1][0] <= t:
				p.snaps.pop_front()
			var a: Array = p.snaps[0]
			var b: Array = p.snaps[1] if p.snaps.size() > 1 else a
			var k := clampf((t - a[0]) / maxf(b[0] - a[0], 0.001), 0, 1)
			var was := p.global_position
			p.global_position = a[1].lerp(b[1], k)
			p.velocity = p.velocity.lerp((p.global_position - was) / maxf(dt, 0.001), 0.3)
			p.yaw = lerp_angle(a[2], b[2], k)
			p.pitch = lerpf(a[3], b[3], k)
			p.in_water = level.water_at(p.global_position + Vector3.UP * minf(1.0, p.height * 0.6))
		if p.body:
			p.body.visible = p.alive
			Models.pose(p.body, p.yaw, p.pitch, p.velocity, p.crouched, p.grounded, p.jet_on, p.weapon, dt)
			p.show_torch()
			p.show_glint(dt)
		p.tread(dt)

# --- Save games ------------------------------------------------------------
func to_save() -> Dictionary:
	var p: Player = players[my_pid]
	return {v=1, level=level_id, title=level.title, skill=skill, stats=stats, time=time,
		player={move=p.pack_move(), kit=p.pack_status(), yaw=p.yaw, pitch=p.pitch, cls=p.cls},
		things=things.map(func(t): return [0, 0, 0.0] if t == null else [t.state, t.hp, t.timer]),
		monsters=monsters.filter(func(m): return m.alive).map(func(m): return [m.kind, m.global_position, m.yaw, m.hp, m.awake, m.group, m.home, m.tag])}

func from_save(s: Dictionary) -> void:
	stats = s.stats
	time = s.time
	for m in monsters:
		m.queue_free()
	monsters.clear()
	for q in s.monsters:
		var m := add_monster(q[0], q[1], q[2], q[5])
		m.global_position = q[1]
		m.home = q[6]
		m.hp = q[3]
		m.awake = q[4]
		m.tag = q[7] if q.size() > 7 else q[5]
	for i in mini(things.size(), s.things.size()):   # levels only ever gain things at the end
		if things[i]:
			things[i].hp = s.things[i][1]
			things[i].set_state(s.things[i][0], true)
			things[i].timer = s.things[i][2]
	var p: Player = players[my_pid]
	p.become(s.player.get("cls", 0))
	p.unpack_move(s.player.move)
	p.unpack_status(s.player.kit)
	p.want_weapon = p.weapon
	p.yaw = s.player.yaw
	p.pitch = s.player.pitch
	if view:
		view.look(p.yaw, p.pitch)
		view.want = p.weapon

var walk := {}
func walkable(t: Thing) -> bool:
	## Can you get there without jumping or flying? Worked out once per item, for the bots.
	if not walk.has(t.id):
		var path := find_path(nav, level.spawns[0][0], t.global_position)
		walk[t.id] = path.size() > 0 and Vector2(path[-1].x - t.global_position.x, path[-1].z - t.global_position.z).length() < 2.1 and absf(path[-1].y - t.global_position.y) < 1.3
	return walk[t.id]

static func find_path(g: AStar3D, from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := g.get_closest_point(from)
	var b := g.get_closest_point(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	var path := g.get_point_path(a, b, true)
	# Do not walk back to the middle of our own cell when already on the way to the next.
	if path.size() > 1 and from.distance_to(path[1]) < path[0].distance_to(path[1]) + 0.3:
		path.remove_at(0)
	return path
