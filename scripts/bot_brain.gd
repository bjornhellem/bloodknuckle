class_name BotBrain
## Plays a Player by producing the same commands a human client would send.
## `orders` lets a slower strategist (see ClaudeCoach) steer the reflexes below.
var world
var me: Player
var skill := 0.5
var orders := {}
var yaw := 0.0
var pitch := 0.0
var foe: Player = null
var foe_t := 0.0
var spotted := 0.0
var last_seen := Vector3.ZERO
var goal := Vector3.ZERO
var goal_t := 0.0
var path: PackedVector3Array = []
var path_t := 0.0
var strafe := 1.0
var strafe_t := 0.0
var err := Vector2.ZERO
var err_t := 0.0
var stuck := 0.0
var last := Vector3.ZERO
var scan := 0.0
var wpn := 1

func _init(w, p: Player, s: float) -> void:
	world = w
	me = p
	skill = s

func provoked(by: Player) -> void:
	if foe == null or randf() < 0.4:
		foe = by
		foe_t = 2.5
		last_seen = by.global_position

func usable_weapons() -> Array:
	return me.weapons.filter(func(i): return i in [1, 2, 3, 4, 7, 8, 9] and me.ammo[Defs.WEAPONS[i].ammo] > 0)

func choose_weapon(dist: float) -> int:
	var own := usable_weapons()
	var pref: int = orders.get("weapon", -1)
	if pref in own and not (pref in [4, 8] and dist < 4) and not (pref == 7 and dist > 9):
		return pref
	for i in ([9, 4, 3, 1, 2] if dist > 14 else ([7, 2, 3, 4, 1, 9] if dist < 7 else [8, 4, 3, 9, 2, 1])):
		if i in own and not (i in [4, 8] and dist < 5):
			return i
	return 0

func look_for_foe() -> void:
	var best: Player = null
	var score := INF
	for p: Player in world.players.values():
		if p == me or not p.alive or p.shield_t > 0:
			continue
		var d := p.global_position.distance_to(me.global_position)
		if d > ((300 if world.level.snipe else 45) if not world.black or p.light_on or world.time - p.shot_at < 0.6 else 13):
			continue
		var to := (p.global_position - me.global_position).normalized()
		if not world.level.snipe and d > p.din() and to.dot(Basis(Vector3.UP, yaw) * Vector3.FORWARD) < 0.1 and p != foe:
			continue
		if not world.sees(me.eye(), p.center()) and not (world.level.snipe and world.sees(me.eye(), p.eye())):
			continue
		if p.pid == orders.get("target", 0): d *= 0.3
		if p == foe: d *= 0.7
		if d < score:
			score = d
			best = p
	if best:
		if best != foe: spotted = 0
		foe = best
		foe_t = 1.5
		last_seen = best.global_position

func pick_goal() -> void:
	goal_t = randf_range(5, 9)
	var stance: String = orders.get("stance", "")
	if orders.has("goto") and world.level.areas.has(orders["goto"]) and randf() < 0.75:
		goal = world.level.areas[orders["goto"]]
		return
	if stance == "hunt":
		var t: Player = world.players.get(orders.get("target", 0))
		if t and t.alive:
			goal = t.global_position
			goal_t = 2
			return
	if world.chaos and world.chaos.live() and world.chaos.kind == "acid" and world.chaos.shelters:
		goal = world.chaos.shelter(me.global_position)
		goal_t = 2.5
		return
	var best := -INF
	for t in world.things:
		if t == null or t.type != "pickup" or t.state != 1:
			continue
		if world.level.water_at(t.global_position + Vector3.UP * 0.5):
			continue   # bots do not dive
		if not world.walkable(t): continue
		var k: Dictionary = Defs.PICKUPS[t.o.kind]
		var v := 0.0
		if k.has("hp"): v = (me.f.hp - me.hp) * 1.3 + (25 if k.cap > 100 else 0)
		if k.has("armor"): v = (100 - me.armor) * 0.5
		if k.has("weapon") and not k.weapon in [5, 6] and not k.weapon in me.weapons: v = 80
		elif k.has("ammo") and k.ammo in ["shells", "chain", "rockets"] and me.ammo[k.ammo] < 20: v = 22
		if stance == "collect": v *= 1.6
		v -= t.global_position.distance_to(me.global_position) * 0.9
		v += randf() * 18
		if v > best and v > 0:
			best = v
			goal = t.global_position
	if best == -INF:
		goal = world.level.spawns.pick_random()[0]

func think(dt: float) -> Array:
	var b := 0
	if not me.alive:
		foe = null
		path.clear()
		goal_t = 0
		yaw = me.yaw
		return [0, 0.0, 0.0, yaw, 0.0, 0, 1, world.time]
	scan -= dt
	if scan <= 0:
		scan = 0.12
		look_for_foe()
	foe_t -= dt
	if foe and (foe_t <= 0 or not foe.alive or not world.players.has(foe.pid)):
		foe = null
	if world.level.snipe: return snipe(dt)
	goal_t -= dt
	if goal_t <= 0 or goal.distance_to(me.global_position) < 0.6:
		pick_goal()
		path_t = 0
	# --- Where to go
	var stance: String = orders.get("stance", "")
	var dist := foe.global_position.distance_to(me.global_position) if foe else INF
	var visible: bool = foe != null and foe_t > 1.2
	var hurt := me.hp < (60 if stance == "defensive" else 25)
	var fighting := visible and not hurt and stance != "collect"
	var move := Vector3.ZERO
	strafe_t -= dt
	if strafe_t <= 0:
		strafe_t = randf_range(0.35, 1.1)
		strafe = -strafe if randf() < 0.75 else strafe
	path_t -= dt
	if path_t <= 0:
		path_t = 0.7
		var wet: bool = world.chaos != null and world.chaos.kind == "acid" and world.chaos.live()
		path = World.find_path(world.nav, me.global_position, last_seen if foe and not hurt and not wet and stance != "collect" else goal)
	while path.size() > 0 and Vector2(path[0].x - me.global_position.x, path[0].z - me.global_position.z).length() < 0.7:
		path.remove_at(0)
	var way := Vector3.ZERO
	if path.size() > 0:
		way = path[0] - me.global_position
		way.y = 0
		way = way.normalized()
	elif foe == null and absf(goal.y - me.global_position.y) < 1.5 and goal.distance_to(me.global_position) < 3.5:
		way = goal - me.global_position   # the last steps, between two grid points
		way.y = 0
		way = way.limit_length(1)
	if fighting and absf(foe.global_position.y - me.global_position.y) < 2.5:
		var to := foe.global_position - me.global_position
		to.y = 0
		to = to.normalized()
		var want := 16.0 if stance == "defensive" else (5.0 if stance == "aggressive" else 9.0)
		var fwd := clampf((dist - want) * 0.3, -1, 1)
		move = to * fwd + to.cross(Vector3.UP) * strafe * lerpf(0.5, 1.0, skill)
		if fwd > 0.5: move = way + to.cross(Vector3.UP) * strafe * 0.5
		if world.ray(me.center(), me.center() + move.normalized() * 1.2): strafe = -strafe
		if randf() < 0.008 * (1 + skill): b |= Defs.B_JUMP
	else:
		move = way
	if move.length() > 0.2 and me.grounded:   # do not sidestep into the soup
		var ahead: Dictionary = world.level.sec_at(me.global_position + move.normalized() * 1.6)
		var here: Dictionary = world.level.sec_at(me.global_position)
		if not ahead.is_empty() and not here.is_empty() and here.hurt == 0 and (ahead.hurt > 0 or ahead.water - ahead.f > 1.0) and move != way:
			strafe = -strafe
			move = way if fighting and randf() < 0.5 else Vector3.ZERO
	if world.level.abyss > -40: move = mind_the_gap(move, way)
	# --- Getting unstuck
	stuck = stuck + dt if last.distance_to(me.global_position) < 0.02 and move.length() > 0.3 else maxf(0, stuck - dt * 2)
	last = me.global_position
	if stuck > 0.35: b |= Defs.B_JUMP
	if stuck > 1.0:
		stuck = 0
		goal_t = 0
		strafe = -strafe
	if me.in_water: b |= Defs.B_JUMP
	# --- Aiming
	var ty := yaw
	var tp := 0.0
	err_t -= dt
	if err_t <= 0:
		err_t = 0.3
		err = Vector2(randfn(0, 1), randfn(0, 1)) * lerpf(0.11, 0.018, skill)
	if foe:
		spotted += dt
		var aim_at: Vector3 = foe.center() if visible else last_seen + Vector3.UP
		wpn = choose_weapon(dist)
		if visible and wpn == 4:
			aim_at += foe.velocity * (dist / 27.0) * skill + Vector3.DOWN * 0.7
		if visible and wpn == 8:
			aim_at += foe.velocity * (dist / 21.0) * skill + Vector3.UP * (dist * dist * 0.02 - 1.2)
		var to := aim_at - me.eye()
		ty = atan2(-to.x, -to.z) + err.x
		tp = atan2(to.y, Vector2(to.x, to.z).length()) + err.y
	elif move.length() > 0.1:
		ty = atan2(-move.x, -move.z)
	var rate := 1 - exp(-lerpf(5, 16, skill) * dt)
	yaw = lerp_angle(yaw, ty, rate)
	pitch = lerpf(pitch, tp, rate)
	if visible and spotted > lerpf(0.55, 0.14, skill) and absf(angle_difference(yaw, ty)) < 0.12:
		if wpn > 0 or dist < 2.3:
			b |= Defs.B_FIRE
		if dist < 2.0: b |= Defs.B_KICK
	if me.kick_t > 0: b &= ~Defs.B_KICK
	if me.medkit > 0 and me.hp < 50: b |= Defs.B_MED
	if me.light_on != world.black: b |= Defs.B_LIGHT
	if world.tick % 2 == 0: b &= ~(Defs.B_JUMP | Defs.B_MED | Defs.B_LIGHT)   # these act on the press, so release them too
	var l := Basis(Vector3.UP, -yaw) * move.limit_length(1)
	return [0, l.x, l.z, yaw, pitch, b, wpn, world.time]

func ground() -> Vector3:
	## Towards the nearest place that is certainly not over the edge.
	var n: AStar3D = world.nav
	var to: Vector3 = n.get_point_position(n.get_closest_point(me.global_position)) - me.global_position
	to.y = 0
	return to.normalized()

func mind_the_gap(move: Vector3, way: Vector3) -> Vector3:
	var l: LevelData = world.level
	var at := me.global_position
	var flat := Vector3(me.velocity.x, 0, me.velocity.z)
	if l.void_at(at) or l.void_at(at + flat * 0.32): return ground()
	if move != Vector3.ZERO and l.void_at(at + move.normalized() * 1.5):
		strafe = -strafe
		return way if move != way and not l.void_at(at + way * 1.2) else ground() * 0.7
	return move

var settle := 0.0
var duck := 0.0
func snipe(dt: float) -> Array:
	## Everybody has a roof to themselves: move between hiding places, look, breathe, shoot.
	var b := 0
	goal_t -= dt
	duck -= dt
	if world.time - me.last_hurt < 0.1 and duck < 0:
		duck = randf_range(0.8, 2.0)
		goal_t = 0
	if goal_t <= 0:
		goal_t = randf_range(3, 7)
		var near := []
		for id in world.nav.get_point_ids():
			var q: Vector3 = world.nav.get_point_position(id)
			if q.distance_to(me.global_position) < 16: near.append(q)
		if near: goal = near.pick_random()
		path = World.find_path(world.nav, me.global_position, goal)
	while path.size() > 0 and Vector2(path[0].x - me.global_position.x, path[0].z - me.global_position.z).length() < 0.5: path.remove_at(0)
	var move := Vector3.ZERO
	if path.size() > 0:
		move = path[0] - me.global_position
		move.y = 0
		move = move.normalized()
	var visible: bool = foe != null and foe_t > 1.2
	if visible and duck < 0:
		if spotted == 0.0: err = Vector2(randfn(0, 1), randfn(0, 1)) * lerpf(0.022, 0.006, skill)
		spotted += dt
		move = Vector3.ZERO
		b |= Defs.B_ZOOM
		var at: Vector3 = foe.center() if world.sees(me.eye(), foe.center()) else foe.eye() + Vector3.DOWN * 0.1
		var to: Vector3 = at - me.eye()
		to.y += Defs.drop(to.length())   # the bullet falls
		var ty := atan2(-to.x, -to.z) + err.x
		var tp := atan2(to.y, Vector2(to.x, to.z).length()) + err.y
		var rate := 1 - exp(-lerpf(4, 9, skill) * dt)
		yaw = lerp_angle(yaw, ty, rate)
		pitch = lerpf(pitch, tp, rate)
		settle = settle + dt if absf(angle_difference(yaw, ty)) + absf(pitch - tp) < 0.012 else 0.0
		if settle > lerpf(0.7, 0.2, skill) and me.fire_t <= 0:
			b |= Defs.B_FIRE
			settle = 0
			spotted = 0
			if randf() < 0.45:   # never twice from the same window
				duck = randf_range(0.8, 1.8)
				goal_t = 0
	else:
		if not visible: spotted = 0
		if move.length() > 0.1: yaw = lerp_angle(yaw, atan2(-move.x, -move.z), 1 - exp(-6 * dt))
		pitch = lerpf(pitch, 0, 0.05)
		if duck > 0 and move == Vector3.ZERO: b |= Defs.B_CROUCH
	stuck = stuck + dt if last.distance_to(me.global_position) < 0.02 and move.length() > 0.3 else 0.0
	last = me.global_position
	if stuck > 0.6:
		stuck = 0
		goal_t = 0
	if me.light_on != world.black and world.tick % 2: b |= Defs.B_LIGHT
	move = mind_the_gap(move, move)
	var l := Basis(Vector3.UP, -yaw) * move
	return [0, l.x, l.z, yaw, pitch, b, Defs.W.RIFLE, world.time]
