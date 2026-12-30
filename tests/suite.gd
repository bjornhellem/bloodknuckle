extends Node
## Run one test: godot --headless --path . --fixed-fps 60 -- --test=NAME   (all: tests/run.sh)
var main
var fails := 0
var checks := 0
var w: World
var p: Player
var cmd := [0, 0.0, 0.0, 0.0, 0.0, 0, 1, 0.0]

func _ready() -> void:
	seed(int(Cfg.args.get("seed", 1234)))
	run.call_deferred()

func run() -> void:
	var t: String = Cfg.args.test
	if not has_method("test_" + t):
		print("FAIL no such test: " + t)
		get_tree().quit(1)
		return
	await call("test_" + t)
	print("%s %s: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", t, checks, fails])
	get_tree().quit(0 if fails == 0 else 1)

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("  FAILED: ", what)

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func solo(level := "neon_gutter") -> void:
	main.new_game(1, level, false)
	w = main.world
	p = w.players[1]
	cmd = [0, 0.0, 0.0, 0.0, 0.0, 0, 1, 0.0]
	main.view.script_input = func():
		cmd[7] = w.time
		return cmd.duplicate()
	await ticks(3)

func clear_monsters() -> void:
	for m in w.monsters: m.queue_free()
	w.monsters.clear()

func put(pos: Vector3, yaw_deg := 0.0) -> void:
	p.global_position = pos + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	cmd[3] = deg_to_rad(yaw_deg)
	cmd[4] = 0.0
	await ticks(4)

func press(b: int) -> void:
	cmd[5] |= b
	await ticks(2)
	cmd[5] &= ~b
	await ticks(2)

func find(type: String, key := "", val = null) -> Thing:
	for t in w.things:
		if t and t.type == type and (key == "" or t.o.get(key) == val):
			return t
	return null

# --- Map logic: walk the grid with the player's real abilities and key rules ------------
func flood(l: LevelData, keys: Array, boom: bool, gates := [], from = null, jet := false) -> Dictionary:
	var blocked := {}
	for t in l.things:
		var c := l.cell_of(t.pos)
		if t.type == "door" and t.has("key") and not t.key in keys: blocked[c] = 1
		if t.type == "door" and t.has("gate") and not t.gate in gates: blocked[c] = 1
		if t.type == "crack" and not boom: blocked[c] = 1
	var start: Vector2i = from if from != null else l.cell_of(l.spawns[0][0])
	var seen := {start: 1}
	var q := [start]
	while q:
		var c: Vector2i = q.pop_back()
		var a := l.sec(c.x, c.y)
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			var b := l.sec(n.x, n.y)
			if b.is_empty() or seen.has(n) or blocked.has(n): continue
			var feet: float = maxf(a.f, a.water - 0.6)
			if (b.f - feet <= 1.301 or jet and a.sky and b.sky) and minf(a.c, b.c) - maxf(b.f, a.f) >= 1.1:
				seen[n] = 1
				q.append(n)
	return seen

func test_maps() -> void:
	for id in Defs.CAMPAIGN + Defs.ARENAS.keys() + Defs.SNIPER.keys():
		var l := LevelData.load_level(id)
		var nav := LevelBuild.nav(l)
		for t in l.things:
			if t.type in ["sign", "exit", "windows", "painting", "prop", "sun"]: continue
			var s := l.sec_at(t.pos)
			ok(not s.is_empty() and not s.gone, "%s: %s %s is inside a wall at %s" % [id, t.type, t.get("kind", ""), t.pos])
			if t.type == "pickup": ok(Defs.PICKUPS.has(t.kind), "unknown pickup " + t.kind)
			if t.type == "monster":
				var c := l.cell_of(t.pos)
				ok(nav.has_point(c.y * l.w + c.x), "%s: %s cannot walk at %s" % [id, t.kind, t.pos])
		for s in l.sectors:
			for m in [s.ft, s.wt, s.ct, s.st]:
				ok(m in ["", "lava"] or ResourceLoader.exists("res://assets/tex/%s_a.res" % m), "missing texture " + m)
	for wp in Defs.WEAPONS: ok(ResourceLoader.exists("res://assets/snd/%s.res" % wp.snd), "missing sound " + wp.snd)
	var l := LevelData.load_level("neon_gutter")
	var at := func(kind): return l.cell_of(l.things.filter(func(t): return t.get("kind") == kind)[0].pos)
	var none := flood(l, [], false)
	ok(none.has(at.call("red_key")), "red key reachable without keys")
	ok(not none.has(at.call("blue_key")), "blue key is gated by red")
	var red := flood(l, ["red"], false)
	ok(red.has(at.call("blue_key")), "blue key reachable with red")
	ok(not red.has(at.call("foreman")), "boss is gated by blue")
	var all := flood(l, ["red", "blue"], true)
	ok(all.has(at.call("foreman")), "boss reachable")
	for t in l.things:
		if t.type in ["pickup", "secret", "monster"]:
			ok(all.has(l.cell_of(t.pos)), "%s %s unreachable at %s" % [t.type, t.get("kind", ""), t.pos / 2])
	for id in Defs.CAMPAIGN: solve(id)
	for id in Defs.ARENAS:
		var a := LevelData.load_level(id)
		var nav := LevelBuild.nav(a)
		ok(a.title == Defs.ARENAS[id], id + " is listed under its own name")
		ok(a.spawns.size() >= 10 and a.areas.size() >= 7, id + " has enough spawns and named places")
		var hop := flood(a, [], true, [], null, true)   # on foot, jumping, or with the jetpack
		for s in a.spawns:
			var c := a.sec_at(s[0])
			ok(not c.is_empty() and not c.gone and c.hurt == 0 and c.water < c.f, "%s: bad spawn at %s" % [id, s[0] / 2])
			for t in a.things:
				if t.type == "pickup" and not a.water_at(t.pos + Vector3.UP * 0.5):
					ok(arrives(nav, s[0], t.pos) or t.pos.y > 1 and hop.has(a.cell_of(t.pos)), "%s: no route %s -> %s at %s" % [id, s[0] / 2, t.kind, t.pos / 2])
			for q in a.areas: ok(arrives(nav, s[0], a.areas[q]), "%s: no route to %s" % [id, q])
	for id in Defs.CAMPAIGN: ok(Story.title(id) != "" and Story.text(id).length() > 200, "story page for " + id)

func arrives(nav: AStar3D, from: Vector3, to: Vector3) -> bool:
	## A path that ends where it should, not just as close as it gets.
	var path := World.find_path(nav, from, to)
	return path.size() > 0 and Vector2(path[-1].x - to.x, path[-1].z - to.z).length() < 2.1 and absf(path[-1].y - to.y) < 1.3

func solve(id: String) -> void:
	## Play the map as a logic puzzle: collect keys, press switches, ride lifts until nothing new opens.
	var l := LevelData.load_level(id)
	var keys := []
	var gates := []
	var starts := [l.cell_of(l.spawns[0][0])]
	var seen := {}
	var order := []
	var jet := false   # once found, the jetpack may reach more, but must not skip progress
	for step in 20:
		seen = {}
		for s in starts: seen.merge(flood(l, keys, true, gates, s, jet))
		var news := false
		for t in l.things:
			if not seen.has(l.cell_of(t.pos)): continue
			if t.type == "pickup" and Defs.PICKUPS[t.kind].has("key") and not Defs.PICKUPS[t.kind].key in keys:
				keys.append(Defs.PICKUPS[t.kind].key); order.append(keys[-1]); news = true
			if t.get("kind", "") == "jetpack" and not jet: jet = true; news = true
			if t.type == "switch" and not t.target in gates:
				gates.append(t.target); order.append(t.target); news = true
			if t.type == "lift":
				var c := l.cell_of(l.at(t.to[0], t.to[1]))
				if not c in starts: starts.append(c); order.append("lift"); news = true
		if not news: break
	print("  %s opens in order: %s" % [id, order])
	for t in l.things:
		if t.type in ["pickup", "secret", "monster", "switch", "lift", "trigger"]:
			ok(seen.has(l.cell_of(t.pos)), "%s: %s %s unreachable at cell %s" % [id, t.type, t.get("kind", ""), t.pos / 2])
	if l.route: ok(order == l.route.filter(func(r): return r[0] in ["key", "switch", "lift"]).map(func(r): return "lift" if r[0] == "lift" else r[1]), "%s: progress order %s" % [id, order])

func test_movement() -> void:
	await solo()
	clear_monsters()
	await ticks(12)
	ok(p.grounded, "player stands on the roof")
	await put(w.level.at(16, 10), 180)
	var z := p.global_position.z
	cmd[2] = -1.0
	await ticks(60)
	ok(absf(p.velocity.z - Defs.RUN) < 0.5, "runs at full speed, got %.1f" % p.velocity.z)
	ok(p.global_position.z - z > 6, "covers ground")
	cmd[2] = 0.0
	await ticks(30)
	ok(p.velocity.length() < 0.3, "stops")
	var y := p.global_position.y
	var top := y
	cmd[5] = Defs.B_JUMP
	for i in 40:
		await ticks(1)
		top = maxf(top, p.global_position.y)
	cmd[5] = 0
	ok(top - y > 1.2 and top - y < 1.7, "jump height %.2f" % (top - y))
	# Stairs up to the mezzanine
	await put(w.level.at(32.5, 16), -90)
	cmd[2] = -1.0
	var x := p.global_position.x
	for i in 100:
		await ticks(1)
		if Cfg.args.has("trace") and i > 15 and i < 60: print("%d x %.3f y %.3f v %s g %s wall %s" % [i, p.global_position.x, p.global_position.y, p.velocity, p.grounded, p.is_on_wall()])
	ok(p.global_position.x - x > 12.0, "keeps its speed on stairs, %.1f m in 100 ticks" % (p.global_position.x - x))
	await ticks(40)
	cmd[2] = 0.0
	ok(p.global_position.y > 2.9, "climbs stairs, y=%.2f x=%.1f" % [p.global_position.y, p.global_position.x / 2])
	# Vent only when crouched
	await put(w.level.at(4, 28), -90)
	cmd[2] = -1.0
	await ticks(50)
	ok(p.global_position.x < 10.0, "vent blocks a standing player")
	cmd[5] = Defs.B_CROUCH
	await ticks(110)
	cmd[5] = 0
	cmd[2] = 0.0
	await ticks(10)
	ok(p.global_position.x > 14.0 and not p.crouched, "crawls through vent, x=%.1f" % p.global_position.x)
	ok(w.stats.secrets == 1, "vent room counts as a secret")
	# Swimming: sink, then climb out of the canal
	await put(w.level.at(24, 48) + Vector3.UP * 0.5, 0)
	ok(p.in_water, "is in water")
	cmd[2] = -1.0
	cmd[5] = Defs.B_JUMP
	await ticks(150)
	cmd[2] = 0.0
	cmd[5] = 0
	await ticks(30)
	ok(p.global_position.y > -4.1 and not p.in_water, "climbs out of water, y=%.2f" % p.global_position.y)
	# Underwater secret tunnel
	await put(w.level.at(9, 48), 90)
	cmd[2] = -1.0
	cmd[4] = -0.1
	await ticks(100)
	cmd[4] = 0.9
	cmd[5] = Defs.B_JUMP
	await ticks(120)
	cmd[5] = 0
	cmd[2] = 0.0
	ok(p.global_position.x < 8.5 and p.global_position.y > -4.7, "swims into the grotto, at %s" % p.global_position)
	# Jetpack
	await put(w.level.at(16, 10), 0)
	p.jet_fuel = 100
	await press(Defs.B_JET)
	cmd[5] = Defs.B_JUMP
	await ticks(120)
	ok(p.global_position.y > 7, "jetpack climbs, y=%.1f" % p.global_position.y)
	ok(p.jet_fuel < 90, "jetpack burns fuel")
	cmd[5] = 0

func test_combat() -> void:
	await solo()
	clear_monsters()
	p.weapons = range(Defs.SLOTS)
	for a in p.ammo: p.ammo[a] = 20
	for i in Defs.WEAPONS.size():
		clear_monsters()
		await put(w.level.at(16, 8), 180)
		p.hp = 100
		var m := w.add_monster("foreman", w.level.at(16, 8) + Vector3(0, 0, 1.9 if i in [0, Defs.W.FIST] else 7.0), 0, "sleep")
		cmd[6] = i if i < Defs.SLOTS else 1
		cmd[4] = -0.02
		await ticks(20)
		var before := m.hp
		var am: String = Defs.WEAPONS[i].ammo
		var had: int = p.ammo.get(am, 0)
		if i == Defs.W.MINE:
			var q := Projectile.new()
			q.free()
			cmd[4] = -1.3
			await press(Defs.B_FIRE)
			ok(w.projectiles.size() == 1, "mine sticks to surface")
			p.collision_layer = 0
			await put(w.level.at(16, 20))
			m.group = ""
			m.global_position = w.level.at(16, 8) + Vector3(0, 0, 0.6)
			await ticks(80)
		else:
			await press(Defs.B_PUNCH if i == Defs.W.FIST else Defs.B_FIRE)
			await ticks(45)
			if i == Defs.W.PIPE:
				ok(m.hp == before, "tin can waits for the detonator")
				for q in w.projectiles.values(): q.position = m.global_position + Vector3(0, 0.5, -1.5)
				await press(Defs.B_ALT)
		ok(m.hp < before, "%s hurts (%d -> %d)" % [Defs.WEAPONS[i].name, before, m.hp])
		if am != "": ok(p.ammo[am] < had, "%s uses ammo" % Defs.WEAPONS[i].name)
		cmd[5] = 0
	clear_monsters()
	# Cracked wall: bullets no, explosives yes
	var crack := find("crack")
	crack.hurt(500, p, "gun")
	ok(crack.state == 1, "bullets leave the cracked wall standing")
	w.explode(crack.center() + Vector3(0, 0, -1), 100, 4, 1, "rocket")
	ok(crack.state == 0, "explosives open the cracked wall")
	# Barrels chain
	var barrel := find("barrel")
	barrel.hurt(50, p, "gun")
	await ticks(20)
	ok(barrel.state == 0, "barrel explodes")
	# Monsters notice and hurt the player
	await put(w.level.at(16, 8), 180)
	p.collision_layer = Defs.L_ACTOR
	for kind in ["scav", "drone", "brute", "welder", "suit", "foreman"]:
		clear_monsters()
		p.hp = 100
		p.armor = 0
		var m := w.add_monster(kind, w.level.at(16, 14), 0)
		await ticks(420)
		ok(m.awake, kind + " wakes up")
		ok(p.hp < 100 or not p.alive, kind + " deals damage")
		p.alive = true
		p.collision_layer = Defs.L_ACTOR
		await put(w.level.at(16, 8), 180)

func test_doors() -> void:
	await solo()
	clear_monsters()
	var red := find("door", "key", "red")
	await put(w.level.at(21, 9), -90)
	await press(Defs.B_USE)
	ok(red.state == 0, "red door stays shut without the key")
	find("pickup", "kind", "red_key").give(p)
	await press(Defs.B_USE)
	ok(red.state == 1, "red door opens with the key")
	await ticks(40)
	cmd[2] = -1.0
	await ticks(60)
	cmd[2] = 0.0
	ok(p.global_position.x > 47, "walks through the open door")
	await ticks(300)
	ok(red.state == 0, "door closes again")
	var exit := find("exit")
	var boss := w.add_monster("foreman", w.level.at(18, 60), 0, "sleep")
	exit.use(p)
	ok(w.over_t <= 0, "exit refuses while the boss lives")
	boss.group = ""
	w.damage(boss, 99999, p, Vector3.ZERO, "gun")
	exit.use(p)
	ok(w.over_t > 0, "exit works once the boss is dead")

func test_save() -> void:
	await solo()
	await put(w.level.at(16, 12), 45)
	p.hp = 63
	p.armor = 40
	p.weapons = [0, 1, 2]
	p.ammo.shells = 17
	p.keys = ["red"]
	var crate := find("crate")
	w.set_thing(crate.id, 0)
	w.damage(w.monsters[0], 9999, p, Vector3.ZERO, "gun")
	w.monsters[2].hp = 7
	var alive := w.monsters.filter(func(m): return m.alive).size()
	var pos := p.global_position
	var kills: int = w.stats.kills
	main.save_game("slot3")
	ok(SaveGame.newest() == "slot3", "newest save is found")
	await ticks(5)
	ok(main.load_game("slot3"), "loads")
	w = main.world
	p = w.players[1]
	ok(p.global_position.distance_to(pos) < 0.05, "position restored")
	ok(p.hp == 63 and p.armor == 40 and p.ammo.shells == 17 and p.weapons == [0, 1, 2] and p.keys == ["red"], "kit restored")
	ok(w.things[crate.id if is_instance_valid(crate) else 0] == null or find("crate") != null, "things exist")
	ok(w.things.filter(func(t): return t and t.type == "crate" and t.state == 0).size() == 1, "broken crate stays broken")
	ok(w.monsters.size() == alive, "dead monsters stay dead (%d vs %d)" % [w.monsters.size(), alive])
	ok(w.monsters.any(func(m): return m.hp == 7), "wounded monster stays wounded")
	ok(w.stats.kills == kills and kills == 1, "stats restored")
	ok(SaveGame.read("slot5").is_empty() and not main.load_game("slot5"), "empty slot is refused")
	var f := FileAccess.open(SaveGame.path("slot4"), FileAccess.WRITE)
	f.store_string("garbage that is not a save")
	f.close()
	ok(not main.load_game("slot4"), "damaged save is refused")
	for s in ["slot3", "slot4"]: DirAccess.remove_absolute(SaveGame.path(s))

func test_playthrough() -> void:
	await pilot("neon_gutter", [["key", "red"], ["key", "blue"], ["kill", "foreman"], ["exit", ""]])

func test_playthrough2() -> void:
	await pilot("dead_weight", [])

func test_playthrough3() -> void:
	await pilot("penthouse", [])

func test_playthrough4() -> void:
	await pilot("blackout", [])

func test_playthrough5() -> void:
	await pilot("house_edge", [])

func test_playthrough6() -> void:
	await pilot("hard_hat", [])

func test_playthrough7() -> void:
	await pilot("paper_trail", [])

func target(kind: String, dist: float) -> Monster:
	clear_monsters()
	await put(w.level.at(16, 8), 180)
	return w.add_monster(kind, w.level.at(16, 8) + Vector3(0, 0, dist), 0, "sleep")

func test_fighters() -> void:
	await solo()
	clear_monsters()
	var run := []
	for i in Defs.FIGHTERS.size():
		var f: Dictionary = Defs.FIGHTERS[i]
		p.become(i)
		p.hp = f.hp
		await put(w.level.at(16, 10), 180)
		cmd[2] = -1.0
		await ticks(50)
		run.append(absf(p.velocity.z))
		cmd[2] = 0.0
		await ticks(20)
		ok(absf(run[i] - Defs.RUN * f.speed) < 0.6, "%s runs at %.1f m/s" % [f.name, run[i]])
		# Second jump in the air only for the runner
		var y := p.global_position.y
		await press(Defs.B_JUMP)
		await ticks(14)
		await press(Defs.B_JUMP)
		var top := y
		for q in 40:
			await ticks(1)
			top = maxf(top, p.global_position.y)
		ok((top - y > 1.9) == (f.jumps > 1), "%s jumps %.2f m" % [f.name, top - y])
		await ticks(30)
		# Medkit heals up to this fighter's own maximum
		p.hp = 10
		find("pickup", "kind", "medbox").give(p)
		p.medkit = 100
		p.hp = f.hp - 5
		for q in 30: await press(Defs.B_MED)
		ok(p.hp == f.hp, "%s heals to %d, got %d" % [f.name, f.hp, p.hp])
	ok(run[1] < run[0] and run[3] > run[0], "heavy is slow, runner is fast")
	# Heavy punches harder
	var dealt := []
	for i in [0, 1]:
		p.become(i)
		await ticks(25)
		var m := await target("foreman", 1.8)
		var had := m.hp
		await press(Defs.B_PUNCH)
		await ticks(5)
		dealt.append(had - m.hp)
	ok(dealt[1] > dealt[0] and dealt[0] > 0, "heavy punches harder: %s" % [dealt])
	# Kick and punch are different buttons with different force
	p.become(0)
	var k := await target("foreman", 1.8)
	var before := k.hp
	await press(Defs.B_KICK)
	await ticks(5)
	ok(before - k.hp > dealt[0], "a kick (%d) beats a punch (%d)" % [before - k.hp, dealt[0]])
	# Scope: only the sniper zooms, and shots land closer together
	p.become(0)
	cmd[6] = 1
	cmd[5] = Defs.B_ZOOM
	await ticks(20)
	ok(not p.zoomed, "Knox has no scope")
	p.become(2)
	for wi in [1, 2, 3, 4, 7, 8, 9]:
		p.weapons = range(Defs.SLOTS)
		cmd[6] = wi
		await ticks(3)
		ok(p.zoomed, "scope works on " + Defs.WEAPONS[wi].name)
	cmd[5] = 0
	await ticks(3)
	var wide := spread_of(3)
	p.zoomed = true
	var tight := spread_of(3)
	p.zoomed = false
	ok(tight < wide * 0.4, "scoped spread %.4f, unscoped %.4f" % [tight, wide])
	# The choice survives saving, loading and the next level
	p.become(1)
	p.hp = 170
	main.save_game("slot2")
	ok(main.load_game("slot2") and main.world.players[1].cls == 1 and main.world.players[1].hp == 170, "save keeps the fighter")
	main.next_level()
	ok(main.world.players[1].cls == 1 and main.world.players[1].hp == 170, "next level keeps the fighter")
	for s in ["slot2", "auto"]: DirAccess.remove_absolute(SaveGame.path(s))

func spread_of(wi: int) -> float:
	## Mean angle between aim and bullet over many shots.
	var sum := [0.0, 0]
	var catch := func(type: String, a: Array):
		if type == "fire":
			for e in a[3]:
				sum[0] += p.aim().angle_to(e[0] - p.eye())
				sum[1] += 1
	w.happened.connect(catch)
	for i in 60: w.shoot(p, wi)
	w.happened.disconnect(catch)
	return sum[0] / maxi(1, sum[1])

func test_guns() -> void:
	await solo()
	clear_monsters()
	p.weapons = range(Defs.SLOTS)
	# Shotgun: at two metres the pattern is wider than a body, at arm's length it all lands
	var hits := []
	for dist in [1.5, 3.0, 6.0, 12.0]:
		var m := await target("scav", dist)
		m.hp = 100000
		cmd[4] = asin(clampf((m.center() - p.eye()).normalized().y, -1, 1))
		await ticks(3)
		for i in 40: w.shoot(p, 2)
		hits.append((100000 - m.hp) / 40.0)
	print("  shotgun damage per shot against a thug at 1.5, 3, 6, 12 m: %s (max %d)" % [hits, Defs.WEAPONS[2].dmg * Defs.WEAPONS[2].pellets])
	ok(hits[0] > hits[1] and hits[1] > hits[2], "shotgun fades with distance")
	var width := spread_of(2)
	ok(width > 0.07, "shotgun opens up, mean angle %.3f" % width)
	# Chaingun hits harder than before
	ok(Defs.WEAPONS[3].dmg > 7, "chaingun damage raised")
	# Rail: through one enemy into the next
	var a := await target("brute", 6)
	var b := w.add_monster("brute", w.level.at(16, 8) + Vector3(0, 0, 9), 0, "sleep")
	cmd[4] = -0.06
	await ticks(3)
	var ha := a.hp
	var hb := b.hp
	w.shoot(p, Defs.W.RAIL)
	ok(a.hp < ha and b.hp < hb, "rail slug goes through (%d and %d damage)" % [ha - a.hp, hb - b.hp])
	# Fire keeps burning, water puts it out, and it does not reach far
	var c := await target("foreman", 5)
	w.shoot(p, Defs.W.FLAME)
	var hc := c.hp
	await ticks(90)
	ok(c.hp < hc, "victim keeps burning")
	await ticks(120)
	hc = c.hp
	await ticks(60)
	ok(c.hp == hc, "fire goes out")
	var d := await target("foreman", 14)
	hc = d.hp
	for i in 10: w.shoot(p, Defs.W.FLAME)
	ok(d.hp == hc, "flames stop short of 14 m")
	# Grenade bounces, then goes off
	clear_monsters()
	cmd[4] = -0.6
	await ticks(3)
	w.shoot(p, Defs.W.NADE)
	await ticks(50)
	ok(w.projectiles.size() == 1, "grenade bounces on the floor")
	await ticks(90)
	ok(w.projectiles.is_empty(), "grenade explodes by itself")
	# Kits from version 0.2 know nothing about the new ammunition
	var kit: Array = p.pack_status()
	kit[4] = {pistol=30, shells=5, chain=0, rockets=1, pipes=0, mines=0}
	p.unpack_status(kit)
	ok(p.ammo.pistol == 30 and p.ammo.fuel == 0 and p.ammo.slugs == 0, "old kits load")

func arena(map := "scrapyard") -> void:
	main.make_world(map, "arena", 1, true)
	w = main.world
	w.my_pid = 1
	p = w.add_player(1, "Tester", -1, 0)
	main.attach_view(p)
	cmd = [0, 0.0, 0.0, 0.0, 0.0, 0, 1, 0.0]
	main.view.script_input = func():
		cmd[7] = w.time
		return cmd.duplicate()
	w.respawn(p)
	p.shield_t = 0.0
	await ticks(3)

func rival(pos: Vector3, yaw := PI) -> Player:
	var q := w.add_player(w.next_bot, "Rival", -1, 0)
	w.next_bot -= 1
	q.global_position = pos
	q.yaw = yaw
	q.hp = 1
	return q

func test_water() -> void:
	## Nobody hides under water for free.
	await arena("high_tide")
	var bed := w.level.at(13, 16)
	await put(bed)
	p.hp = 50
	cmd[5] = Defs.B_CROUCH
	for i in 300:
		p.global_position = bed + Vector3.UP * 0.1
		await ticks(1)
	ok(p.hp in [45, 46], "five seconds under water cost %d health" % (50 - p.hp))
	p.hp = 50
	p.armor = 100
	await ticks(130)
	ok(p.hp < 50 and p.armor == 100, "armor does not help")
	p.hp = 2
	await ticks(200)
	ok(not p.alive, "and it can kill")
	cmd[5] = 0
	await arena("high_tide")
	p.hp = 50
	await ticks(200)
	ok(p.hp == 50, "dry land costs nothing")

func test_score() -> void:
	## Greetings, headshots, streaks and the score corner.
	await arena()
	var died := []
	w.happened.connect(func(t, a): if t == "die": died.append(a))
	var hud: Hud = main.view.hud
	var at := w.level.at(12, 24)
	await put(at, 180)
	for c in [["head", 1.68], ["pistol", 0.9]]:
		var q := rival(at + Vector3(0, 0, 4))
		await ticks(2)
		cmd[4] = atan2(at.y + c[1] - p.eye().y, 4.0)
		await ticks(2)
		p.weapon = 1
		seed(5)
		w.shoot(p, 1)
		await ticks(2)
		ok(not q.alive and died and died[-1][2] == c[0], "a shot at %.2f m counts as %s, got %s" % [c[1], c[0], died])
		ok(hud.greet_t > 0 and hud.greet_sub == "Rival", "greeting: " + hud.greet_s)
		ok(hud.greet_s in Defs.GREETS[c[0]] or hud.greet_s in Defs.MULTI.values(), "with fitting words")
		w.emit("leave", [q.pid])
	ok(hud.score_t > 5 and hud.scorer == 1, "standings pop up")
	ok(p.frags == 2 and died[-1][3] == 2 and died[-1][4] == 2, "double kill and streak are counted: %s" % [died[-1]])
	var foe := rival(at + Vector3(0, 0, 4))
	w.explode(foe.center(), 100, 4, 1, "nade")
	ok(died[-1][2] == "nade", "bombs are named")
	var had := p.frags
	w.kill_player(p, null, "acid")
	ok(p.frags == had, "weather deaths cost no points")

func test_chaos() -> void:
	await arena("meltdown")
	var c: Chaos = w.chaos
	ok(c != null and c.open_air and not c.on, "chaos is off until the house rules switch it on")
	await ticks(60 * 65)
	ok(c.kind == "", "and stays off")
	var yard := w.level.at(13, 25)
	# Low gravity
	await put(yard)
	c.start("moon")
	await ticks(200)
	var y := p.global_position.y
	var top := y
	cmd[5] = Defs.B_JUMP
	for i in 100:
		await ticks(1)
		top = maxf(top, p.global_position.y)
	cmd[5] = 0
	ok(top - y > 3, "moon jump %.1f m" % (top - y))
	c.stop()
	ok(w.pull == 1.0, "gravity comes back")
	# Acid rain: outside hurts, inside does not
	await put(yard)
	p.hp = 100
	c.start("acid")
	await ticks(160)
	ok(p.hp == 100, "the siren gives time to run")
	await ticks(200)
	var hp := p.hp
	ok(hp < 97 and hp > 75, "acid burns outside, hp %d" % hp)
	await put(w.level.at(29, 5))
	hp = p.hp
	await ticks(200)
	ok(p.hp == hp, "a roof helps")
	ok(c.shelter(yard).distance_to(yard) < 40, "bots know where to hide")
	c.stop()
	# Storm: wind pushes, lightning strikes near people outside
	await put(yard)
	var hits := [0]
	w.happened.connect(func(t, _a): if t == "bolt": hits[0] += 1)
	c.start("storm")
	c.dir = Vector3.RIGHT
	await ticks(190)
	p.shield_t = 99
	var x := p.global_position.x
	await ticks(60)
	ok(absf(p.global_position.x - x) > 1.0, "wind moves you %.1f m in a second" % (p.global_position.x - x))
	for i in 400:
		p.global_position = yard
		await ticks(1)
	ok(hits[0] >= 2, "%d lightning strikes" % hits[0])
	c.stop()
	# Blackout and quake
	c.start("blackout")
	await ticks(200)
	ok(w.black, "lights go out")
	var lamps := w.things.filter(func(t): return t and t.type == "light").size()
	ok(lamps > 0, "there were lamps")
	c.start("quake")
	ok(not w.black, "one event at a time")
	await put(yard)
	var jolted := false
	for i in 400:
		await ticks(1)
		if p.velocity.length() > 2: jolted = true
	ok(jolted, "the ground throws people about")
	await ticks(60 * 14)
	ok(c.kind == "", "it ends by itself")
	# Late joiners hear about it
	c.start("acid")
	ok(w.info_for(1).chaos[0] == "acid", "newcomers are told")
	# No weather indoors
	await arena("cold_cuts")
	ok(not w.chaos.open_air, "no rain in the freezer")

func test_dice() -> void:
	await arena()
	ok(p.cls == 0, "your own choice counts")
	w.send_choice(2)
	ok(p.cls == 0, "a new choice waits for the next life")
	w.respawn(p)
	ok(p.cls == 2 and p.hp == 85, "then it applies, health included")
	w.send_choice(-1)
	var seen := {}
	var same := 0
	for i in 40:
		var was := p.cls
		w.respawn(p)
		seen[p.cls] = 1
		if p.cls == was: same += 1
	ok(seen.size() == 4 and same == 0, "own dice: every fighter turns up, never twice in a row")
	w.send_choice(1)
	w.dice = true
	seen = {}
	for i in 40:
		w.respawn(p)
		seen[p.cls] = 1
	ok(seen.size() == 4, "house rule beats a favourite")
	w.send_choice(99)
	ok(p.choice == 3, "nonsense from the network is clamped")
	# The match moves on to another map with everybody in it
	Cfg.dice_all = false
	Cfg.bots = 2
	main.fill_arena()
	p.frags = 7
	var names := w.players.values().map(func(q): return q.pname)
	var time := w.time
	main.change_map("")
	w = main.world
	ok(w.level_id == "meltdown" and w.time >= time, "next map, clock keeps running")
	ok(w.players.values().map(func(q): return q.pname) == names and w.players[1].frags == 0, "same people, fresh score")
	main.view.script_input = func(): return cmd.duplicate()
	await ticks(30)
	ok(w.players.values().all(func(q): return q.alive), "everybody spawned")
	for i in Defs.ARENAS.size() - 1: main.change_map("")
	ok(main.world.level_id == "scrapyard", "and round again")

func test_dark() -> void:
	await solo("blackout")
	clear_monsters()
	await put(w.level.at(28, 29))
	ok(w.level.sec_at(p.global_position).dark, "staff room is dark")
	ok(not w.level.sec_at(w.level.at(6, 6)).dark, "street is not")
	ok(not p.light_on, "flashlight starts off")
	await press(Defs.B_LIGHT)
	ok(p.light_on, "L turns it on")
	await press(Defs.B_LIGHT)
	ok(not p.light_on, "and off")
	await press(Defs.B_LIGHT)
	var lit := func(): return w.things.filter(func(t): return t and t.type == "light" and t.o.get("power", false) and t.visible).size()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(lit.call() == 0, "station lamps are off before the power is back")
	main.save_game("slot1")
	find("switch").use(p)
	await ticks(5)
	await get_tree().process_frame
	ok(w.powered and lit.call() > 8, "generator lights %d lamps" % lit.call())
	ok(find("door", "gate", "power").state == 1, "and opens the signal room")
	main.save_game("slot4")
	main.load_game("slot1")
	ok(not main.world.powered and main.world.players[1].light_on, "save remembers darkness and flashlight")
	main.load_game("slot4")
	ok(main.world.powered, "save remembers the power")
	for s in ["slot1", "slot4"]: DirAccess.remove_absolute(SaveGame.path(s))
	# Slot machines
	await solo("house_edge")
	clear_monsters()
	var m := find("slot")
	p.hp = 40
	var worth := func(): return p.hp + p.ammo.shells + p.ammo.chain + p.ammo.rockets + p.ammo.nades
	var was: int = worth.call()
	for i in 80:
		m.cd = 0.0
		m.use(p)
	ok(worth.call() > was and m.hp == 3, "slot machine pays out three times")

func pilot(id: String, route: Array) -> void:
	## Finishes a level with nothing but player commands. Health is topped up: this proves the
	## level can be completed, not that the pilot is any good.
	await solo(id)
	if route.is_empty(): route = w.level.route
	p.weapons = [0, 1, 2, 3, 4]
	var damage_taken := 0
	var at := 0
	var path: PackedVector3Array = []
	var stuck := 0
	var last := Vector3.ZERO
	var t := 0
	var lifts := w.things.filter(func(q): return q and q.type == "lift")
	while t < 60 * 600 and w.over_t <= 0:
		t += 1
		damage_taken += 1000 - p.hp
		p.hp = 1000
		for a in ["shells", "chain", "pistol", "rockets"]: p.ammo[a] = 40
		var task: Array = route[at]
		var goal := p.global_position
		var thing: Thing = null
		var done := false
		match task[0]:
			"key":
				thing = find("pickup", "kind", task[1] + "_key")
				done = task[1] in p.keys
			"switch":
				thing = find("switch", "target", task[1])
				done = thing.state == 0
			"lift":
				thing = lifts[task[1]]
				done = p.global_position.distance_to(w.level.at(thing.o.to[0], thing.o.to[1])) < 3
			"kill":
				var left := w.monsters.filter(func(m): return m.kind == task[1] and m.alive)
				done = left.is_empty()
				if left: goal = left[0].home
			"clear":
				var left := w.monsters.filter(func(m): return m.tag == task[1] and m.alive)
				done = left.is_empty()
				if left: goal = left[0].global_position if left[0].group == "" else find("trigger", "group", task[1]).global_position
			"exit": thing = find("exit")
		if thing: goal = thing.global_position
		if done:
			print("  %s %s at %d:%02d, %d kills" % [task[0], task[1], t / 3600, (t / 60) % 60, w.stats.kills])
			at += 1
			path.clear()
			stuck = 0
			continue
		var foe: Monster = null
		for m in w.monsters:
			if m.alive and m.group == "" and m.global_position.distance_to(p.global_position) < (60 if m.kind == "landlord" else 28) and w.sees(p.eye(), m.center()):
				if foe == null or m.global_position.distance_to(p.global_position) < foe.global_position.distance_to(p.global_position): foe = m
		if t % 20 == 1: path = World.find_path(w.nav, p.global_position, goal)
		while path.size() > 0 and Vector2(path[0].x - p.global_position.x, path[0].z - p.global_position.z).length() < 0.7: path.remove_at(0)
		var dir := (path[0] - p.global_position) if path.size() > 0 else goal - p.global_position
		dir.y = 0
		dir = dir.normalized()
		var b := 0
		var look := dir
		if foe:
			look = (foe.center() - p.eye()).normalized()
			b |= Defs.B_FIRE
			if foe.d.has("boss"): dir = (look.cross(Vector3.UP) * (1 if (t / 60) % 2 else -1) + look * 0.3).normalized()
		cmd[3] = atan2(-look.x, -look.z)
		cmd[4] = asin(clampf(look.y, -1, 1))
		stuck = stuck + 1 if last.distance_to(p.global_position) < 0.03 else maxi(0, stuck - 2)
		last = p.global_position
		if stuck > 12:   # a door, probably: look where we are going and press use
			cmd[3] = atan2(-dir.x, -dir.z)
			if t % 10 < 5: b |= Defs.B_USE
			if stuck > 60:
				b |= Defs.B_JUMP if t % 6 < 3 else 0
				dir = dir.rotated(Vector3.UP, 1.3 if (t / 40) % 2 else -1.3)
			if stuck > 100: stuck = 0
		if thing and thing.usable() and Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z).length() < 2.0:
			var to := goal - p.global_position
			cmd[3] = atan2(-to.x, -to.z)
			if t % 10 < 5: b |= Defs.B_USE
		var local := Basis(Vector3.UP, -float(cmd[3])) * dir
		cmd[1] = local.x
		cmd[2] = local.z
		cmd[5] = b
		var far := foe != null and foe.global_position.distance_to(p.global_position) > 7
		cmd[6] = 2 if not far else (4 if foe.d.has("boss") and (t / 300) % 2 else 3)
		if Cfg.args.has("trace") and t % 120 == 0: print("%d %s cell %s path %d foe %s stuck %d" % [t / 60, task, p.global_position / 2, path.size(), foe.kind if foe else "-", stuck])
		await ticks(1)
	print("  %s finished in %d:%02d, %d of %d kills, %d damage taken" % [id, t / 3600, (t / 60) % 60, w.stats.kills, w.stats.total, damage_taken])
	ok(w.over_t > 0, "level finished; stopped at '%s' in cell %s" % [route[mini(at, route.size() - 1)], p.global_position / 2])

func test_campaign() -> void:
	## Level changes carry the kit but not the keys, and the autosave belongs to the new level.
	await solo()
	p.weapons = [0, 1, 2, 4]
	p.ammo.rockets = 11
	p.keys = ["red"]
	p.hp = 12
	main.next_level()
	w = main.world
	p = w.players[1]
	ok(w.level_id == "dead_weight" and 4 in p.weapons and p.ammo.rockets == 11 and p.keys.is_empty() and p.hp == 50, "kit carries to level 2")
	ok(SaveGame.read("auto").level == "dead_weight", "autosave at the new level")
	main.next_level()
	w = main.world
	p = w.players[1]
	ok(w.level_id == "blackout", "level 3 follows")
	for i in 4: main.next_level()
	w = main.world
	p = w.players[1]
	ok(w.level_id == "penthouse", "the last level is still the Penthouse")
	await ticks(5)
	# Lifts, gates, switches
	clear_monsters()
	main.view.script_input = func():
		cmd[7] = w.time
		return cmd.duplicate()
	var gate := find("door", "gate", "board")
	gate.use(p)
	ok(gate.state == 0, "gate ignores hands")
	find("switch").use(p)
	await ticks(400)
	ok(gate.state == 1, "switch opens the gate for good")
	var lift := find("lift")
	lift.use(p)
	await ticks(3)
	ok(p.global_position.distance_to(w.level.at(lift.o.to[0], lift.o.to[1])) < 1, "lift moves the player")
	# The Landlord: phases, reinforcements, defeat, exit
	await put(w.level.at(70, 25), -90)
	p.hp = 5000
	var boss := w.add_monster("landlord", w.level.at(82, 25), PI / 2)
	await ticks(600)
	ok(p.hp < 5000 or not p.alive, "the Landlord attacks")
	p.shield_t = 999
	w.damage(boss, int(boss.hp * 0.5), p, Vector3.ZERO, "gun")
	ok(boss.phase == 2 and w.monsters.size() > 1, "phase 2 brings staff")
	w.damage(boss, int(boss.hp * 0.6), p, Vector3.ZERO, "gun")
	ok(boss.phase == 3, "phase 3")
	p.shield_t = 999
	await ticks(300)
	var exit := find("exit")
	exit.use(p)
	ok(w.over_t <= 0, "exit waits for the Landlord")
	w.damage(boss, 99999, p, Vector3.ZERO, "gun")
	await ticks(200)
	ok(w.monsters.all(func(m): return not m.alive), "his staff goes down with him")
	exit.use(p)
	ok(w.over_t > 0, "campaign can be completed")
	DirAccess.remove_absolute(SaveGame.path("auto"))
	# Molten floor burns; crates lead up to the containers
	main.new_game(1, "dead_weight", false)
	w = main.world
	p = w.players[1]
	clear_monsters()
	main.view.script_input = func():
		cmd[7] = w.time
		return cmd.duplicate()
	await put(w.level.at(21, 8), 0)
	for hop in 2:
		cmd[3] = deg_to_rad(90.0 * hop)   # north onto the crate, then west onto the container
		cmd[2] = -1.0
		await press(Defs.B_JUMP)
		await ticks(16 + hop * 8)
		cmd[2] = 0.0
		await ticks(30)
	ok(p.global_position.y > 2.5, "crate to container jump, at %s" % p.global_position)
	await put(w.level.at(36, 30))
	await ticks(60)
	ok(p.hp < 100, "molten floor hurts; hp %d shield %.1f at %s" % [p.hp, p.shield_t, p.global_position])

func test_arena() -> void:
	await brawl("scrapyard")

func test_arena2() -> void:
	await brawl("meltdown")

func test_arena3() -> void:
	await brawl("high_tide")

func test_arena4() -> void:
	await brawl("cold_cuts")

func test_arena5() -> void:
	await brawl("checkout")

func brawl(map: String) -> void:
	## Two and a half minutes of bots, with chaos and dice switched on.
	Cfg.chaos = true
	Cfg.dice_all = true
	Cfg.rotate = false
	Cfg.bots = 6
	Cfg.bot_skill = 2
	main.make_world(map, "arena", 1, true)
	w = main.world
	w.dedicated = true
	main.fill_arena()
	w.frag_limit = 15
	var moved := {}
	var last := {}
	var worst := 0
	var idle := {}
	var rounds := 0
	var how := {}
	var events := []
	var cast := {}
	w.happened.connect(func(type, a):
		if type == "die": how[a[2]] = how.get(a[2], 0) + 1
		if type == "chaos" and a[0] != "": events.append(a[0])
		if type == "fighter": cast[a[1]] = 1)
	for i in 60 * 150:
		await ticks(1)
		if w.over_t > 7.975: rounds += 1
		for q: Player in w.players.values():
			if last.has(q.pid):
				var d: float = last[q.pid].distance_to(q.global_position)
				if d < 2: moved[q.pid] = moved.get(q.pid, 0.0) + d
				idle[q.pid] = idle.get(q.pid, 0) + 1 if d < 0.01 and q.alive and not (w.chaos.live() and w.chaos.kind == "acid" and not w.level.open_sky(q.global_position)) else 0   # waiting under a roof is wise
				worst = maxi(worst, idle[q.pid])
			last[q.pid] = q.global_position
			if idle.get(q.pid, 0) == 90: print("  idle %s cell %s hp %d foe %s goal %s path %s" % [q.pname, q.global_position / 2, q.hp, q.brain.foe.pname + str(q.brain.foe.global_position / 2) if q.brain.foe else "-", q.brain.goal / 2, q.brain.path.slice(0, 2)])
			if q.global_position.y < w.level.abyss - 25 and w.over_t <= 0: ok(false, q.pname + " fell out of the map")
	var frags := 0
	for q in w.players.values(): frags += q.deaths
	print("  %s: ended by %s; chaos %s" % [map, how, events])
	ok(events.size() >= 1, "something chaotic happened")
	ok(cast.size() == Defs.FIGHTERS.size(), "the dice pick every fighter")
	print("  %d deaths since last round, %d rounds won, longest standstill %.1f s" % [frags, rounds, worst / 60.0])
	ok(frags + rounds * 15 > 12, "bots fight each other")
	ok(worst < 60 * 6, "no bot gets stuck")
	for q in w.players.values(): ok(moved.get(q.pid, 0) > 200, "%s moves around (%.0f m)" % [q.pname, moved.get(q.pid, 0)])

func test_arena6() -> void:
	await brawl("breakfast")

func test_edges() -> void:
	## The breakfast table: falling, being pushed, toast, wind and milk.
	await arena("breakfast")
	var deaths := []
	w.happened.connect(func(type, a): if type == "die": deaths.append(a))
	await put(w.level.at(13, 25), 90)
	cmd[2] = -1.0
	for i in 60 * 6:
		await ticks(1)
		if not p.alive: break
	cmd[2] = 0.0
	ok(not p.alive and deaths[-1][2] == "fall" and p.frags == -1, "walking off the table costs a point")
	w.respawn(p)
	var foe := w.add_player(7, "Pusher")
	w.respawn(foe)
	await put(w.level.at(13, 25), 0)
	p.shield_t = 0
	foe.shield_t = 0
	w.damage(p, 5, foe, Vector3(-14, 5, 0), "kick")
	for i in 60 * 6:
		await ticks(1)
		if not p.alive: break
	ok(not p.alive and deaths[-1][2] == "edge" and foe.frags == 1, "whoever pushed gets the point (%s)" % [deaths[-1]])
	w.drop_player(7)
	w.respawn(p)
	await ticks(100)
	for q in w.level.pads:
		await put(q[0] + Vector3(4, 0, 0), 0)
		p.global_position = q[0] + Vector3.UP * 0.1
		var top := 0.0
		for i in 90:
			await ticks(1)
			top = maxf(top, p.global_position.y)
		ok(top > q[2] * q[2] / 40 - 0.6 and top < q[2] * q[2] / 40 + 0.6, "toast throws you %.1f m up" % top)
	ok(20.5 * 20.5 / 40 > 8.8, "high enough for the toaster")
	await put(w.level.at(29.5, 8.5), 0)
	var x := p.global_position.x
	await ticks(30)
	ok(p.global_position.x < x - 0.8, "the fan blows you sideways on the knife, %.1f m" % (p.global_position.x - x))
	var glide := []
	for at in [w.level.at(34, 27), w.level.at(15, 15)]:
		await put(at, 180)
		p.velocity = Vector3(0, 0, -7)
		var z := p.global_position.z
		await ticks(40)
		glide.append(z - p.global_position.z)
	ok(glide[0] > glide[1] * 2.5, "milk is slippery: %.1f m against %.1f m" % glide)
	for i in 30:
		w.chaos.last = ""
		w.chaos.on = true
		w.chaos.wait = 0
		await ticks(2)
		ok(w.chaos.kind in w.level.weather, "indoor chaos only: " + w.chaos.kind)
		w.chaos.stop()
	w.chaos.on = false

func test_snipe() -> void:
	## Snipers only: the rules of the map, then bots at work.
	var l := LevelData.load_level("rooftops")
	var nav := LevelBuild.nav(l)
	var roofs := l.areas.values()
	var gap := INF
	var cells := []
	for r in roofs:
		var own := []
		for id in nav.get_point_ids():
			if nav.get_point_position(id).distance_to(r) < 17: own.append(nav.get_point_position(id))
		cells.append(own)
	for i in roofs.size():
		ok(cells[i].size() > 12, "roof %d has room to move: %d cells" % [i, cells[i].size()])
		for j in i:
			ok(not arrives(nav, roofs[i], roofs[j]), "no way on foot from roof %d to %d" % [i, j])
	for x in l.w:
		for z in l.d:
			if l.sec(x, z).gone: continue
			var me: String = l.sec(x, z).name.split("_")[0]
			for i in range(-9, 10):
				for j in range(-9, 10):
					var o := l.sec(x + i, z + j)
					if not o.is_empty() and not o.gone and o.name.split("_")[0] != me: gap = minf(gap, Vector2(maxi(0, absi(i) - 1), maxi(0, absi(j) - 1)).length() * 2)
	ok(gap >= 14, "roofs are at least %.0f m apart; the longest jump is 7" % minf(gap, 99))
	await arena("rooftops")
	ok(p.f.id == "sniper" and p.weapons == [Defs.W.RIFLE] and p.weapon == Defs.W.RIFLE, "everybody is a sharpshooter with a rifle")
	w.choose(p.pid, 1)
	w.respawn(p)
	ok(p.f.id == "sniper", "and nobody can choose otherwise")
	var see := []
	for i in roofs.size():
		var n := 0
		for j in roofs.size():
			if i == j: continue
			var hit := false
			for a in cells[i]:
				for b in cells[j]:
					if not hit and w.sees(a + Vector3.UP * 1.6, b + Vector3.UP * 1.6): hit = true
			n += int(hit)
		see.append(n)
	ok(see.min() >= 5, "every roof has targets: %s" % [see])
	var foe := w.add_player(7, "Target")
	w.respawn(foe)
	ok(foe.global_position.distance_to(p.global_position) > 17, "two players never share a roof")
	for shot in [["body", 0.9, true, 1.62, 1.0], ["head", 1.72, false, 1.62, 1.0], ["crouched, over the low wall", 0.9, true, 0.87, 1.0], ["straight, without allowing for the drop", 0.9, null, 1.62, 0.0]]:
		var a := l.at(66.0, 42.0)
		var found := false
		var e: Vector3 = Vector3.UP * shot[3]
		for u in cells[0]:
			for v in cells[3 if shot[2] == null else 1]:   # straight: at somebody far away
				if found: break
				if shot[3] < 1 and w.ray(u + Vector3.UP * 0.5, u + Vector3.UP * 0.5 + (v - u).normalized() * 2.5).is_empty(): continue
				if w.sees(u + e, v + Vector3.UP * 0.9) and w.sees(u + e, v + Vector3.UP * 1.72):
					found = true
					p.global_position = u + Vector3.UP * 0.05
					foe.global_position = v + Vector3.UP * 0.05
		ok(found, "a clear line between two roofs")
		if not foe.alive:
			var there := foe.global_position
			w.respawn(foe)
			foe.global_position = there
		foe.trail.clear()
		foe.hp = foe.f.hp
		foe.shield_t = 0
		p.fire_t = 0
		var low: int = Defs.B_CROUCH if shot[3] < 1 else 0
		cmd[5] = low
		await ticks(20)
		var to: Vector3 = foe.global_position + Vector3.UP * shot[1] - p.eye()
		var away := to.length()
		var read := w.gauge(p.eye(), to.normalized(), p)
		ok(absf(read - away) < 1.0, "the range finder says %.0f m, it is %.0f" % [read, away])
		to.y += Defs.drop(away) * shot[4]
		cmd[3] = atan2(-to.x, -to.z)
		cmd[4] = atan2(to.y, Vector2(to.x, to.z).length())
		cmd[5] = Defs.B_ZOOM | low
		await ticks(20)
		cmd[5] = Defs.B_ZOOM | Defs.B_FIRE | low
		await ticks(3)
		cmd[5] = 0
		if shot[2] == null:
			ok(foe.hp == foe.f.hp and Defs.drop(away) > 1, "%s: at %.0f m the bullet falls %.1f m and misses" % [shot[0], away, Defs.drop(away)])
			continue
		ok(p.crouched == (low != 0), "crouched or not")
		ok(foe.alive == shot[2] and foe.hp < foe.f.hp, "%s shot at %.0f m leaves %d health" % [shot[0], to.length(), foe.hp])
	w.respawn(foe)
	for q in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0.7, 0.3, 0.6).normalized(), Vector3.UP]:
		var hit := w.ray(Vector3(84, 40, 84), Vector3(84, 40, 84) + q * 400)
		ok(w.gauge(Vector3(84, 40, 84), q, p) < 0, "no distance to the sky: %s %s" % [q, hit.get("position")])
	var zip: Thing = null
	for t in w.things:
		if t and t.type == "zip" and (zip == null or t.global_position.distance_to(p.global_position) < zip.global_position.distance_to(p.global_position)): zip = t
	var was := p.global_position
	zip.use(p)
	ok(p.global_position.distance_to(was) > 17 and p.global_position.distance_to(foe.global_position) > 17, "the zip line leads to an empty roof")
	# Eight bots and a crowd
	Cfg.args["bots"] = "7"
	Cfg.args["skill"] = "3"
	main.fill_arena()
	w.chaos.on = true
	w.chaos.wait = 20
	w.frag_limit = 99
	var how := {}
	w.happened.connect(func(type, a): if type == "die": how[a[2]] = how.get(a[2], 0) + 1)
	var near := INF
	for i in 60 * 120:
		await ticks(1)
		if i % 15: continue
		var all: Array = w.players.values().filter(func(q): return q.alive)
		for q in all:
			for o in all:
				if q != o: near = minf(near, q.global_position.distance_to(o.global_position))
	print("  how they went: %s; closest two players ever: %.1f m; scores %s" % [how, near, w.players.values().map(func(q): return q.frags)])
	ok(near > 14, "nobody ever gets close")
	ok(how.get("rifle", 0) + how.get("head", 0) >= 10, "snipers find each other")
	ok(how.get("fall", 0) <= 3, "bots stay on their roofs")
	ok(not how.has("kick") and not how.has("punch"), "no fist fights")
	for i in 5: w.admit(50 + i, "Late%d" % i, 0)
	ok(w.players.size() <= World.SEATS and w.empty_roof().size() > 0, "bots make room for people: %d players" % w.players.size())

func walk(q: Player, secs: float, forward: float, buttons := 0) -> int:
	## Somebody else walks for a while. Returns the steps and landings that could be heard.
	var was := q.steps
	for i in int(secs * 60):
		w.receive_cmds(q.pid, [[q.last_seq + 1, 0.0, -forward if i / 60 % 2 == 0 else forward, 0.0, 0.0, buttons, 1, w.time]])
		await ticks(1)
		if not w.visuals: q.tread(Defs.TICK)   # without a screen nobody listens
	return q.steps - was

func test_sneak() -> void:
	## Footsteps, silence when crouching, bots that listen, and the glare of a scope.
	await arena()
	for i in 4: ok(ResourceLoader.exists("res://assets/snd/step%d.res" % i), "step sound %d" % i)
	w.chaos.on = false
	var q := rival(p.global_position, 0)
	q.hp = 100
	q.shield_t = 0
	await walk(q, 0.5, 0)
	var still := await walk(q, 2, 0)
	var run := await walk(q, 4, 1)
	var soft := await walk(q, 4, 1, Defs.B_WALK)
	await walk(q, 0.5, 0, Defs.B_CROUCH)
	var low := await walk(q, 4, 1, Defs.B_CROUCH)
	q.global_position.y += 1.2   # and a drop
	low += await walk(q, 1.5, 0, Defs.B_CROUCH)
	print("  heard in 4 s: %d running, %d walking, %d crouching" % [run, soft, low])
	ok(still == 0, "standing still is silent")
	ok(run >= 9 and run <= 18, "running is heard")
	ok(soft >= 5 and soft < run, "walking is heard less")
	ok(low == 0, "crouching is completely silent")
	# A bot with its back to us
	await walk(q, 0.5, 0)
	var spot := p.global_position + Vector3(0, 0, -4)   # away from the wall
	var bot := rival(spot, 0)
	bot.brain = null
	var ears := BotBrain.new(w, bot, 0.5)
	q.global_position = spot + Vector3(0, 0, 3.5)   # facing -Z, so this is behind
	p.alive = false
	for how in [[false, 8.0, true, "a runner behind it is heard"], [false, 4.0, true, "a walker close behind it is heard"], [true, 3.0, false, "somebody crouching behind it is not"]]:
		ears.foe = null
		q.crouched = how[0]
		q.velocity = Vector3(how[1], 0, 0)
		ears.look_for_foe()
		ok((ears.foe == q) == how[2], how[3])
	ears.foe = null
	q.global_position = spot + Vector3(0, 0, -3.5)
	ears.look_for_foe()
	ok(ears.foe == q, "but it is seen from the front")
	# The scope
	var eye := q.eye()
	q.yaw = 0
	q.pitch = 0
	q.zoomed = false
	ok(q.aimed_at(eye + Vector3(0, 0, -50)) == 0, "no glare without aiming")
	q.zoomed = true
	var full := q.aimed_at(eye + Vector3(0, 0, -50))
	var near := q.aimed_at(eye + Vector3(12, 0, -50))
	ok(full > 0.95, "full glare for the target")
	ok(near > 0.1 and near < 0.4, "a glimmer beside it: %.2f" % near)
	ok(q.aimed_at(eye + Vector3(0, 0, 50)) == 0, "nothing behind the rifle")
	q.alive = false
	ok(q.aimed_at(eye + Vector3(0, 0, -50)) == 0, "nor from the dead")

func test_music() -> void:
	for s in Fist.FROM:   # drops hang, let go without a jump, and are below the screen before the next one
		var edge: float = s[2] * (Fist.HANG - s[3])
		var a := Fist.drop(s, edge - 0.001)
		var b := Fist.drop(s, edge + 0.001)
		ok(not a.falls and b.falls and absf(a.y - b.y) < 1.0, "a drop lets go smoothly")
		ok(s[1] + Fist.drop(s, edge + s[2] * (1 - Fist.HANG) - 0.001).y > 1280, "and leaves the screen: %.0f" % (s[1] + Fist.drop(s, edge + s[2] * (1 - Fist.HANG) - 0.001).y))
	ok(FileAccess.get_file_as_bytes("res://assets/ui/fist.res").size() > 50000, "the fist on the main menu is really there")
	for n in Sfx.MIX:
		var s: AudioStreamWAV = load("res://assets/snd/%s.res" % n)
		ok(s != null and s.get_length() > 15 and s.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(float(s.loop_end) / s.mix_rate - s.get_length()) < 0.01, "%s loops from end to end" % n)
		ok(Defs.TRACKS.has(n), "%s has a name" % n)
		for i in 20: ok(Sfx.pick(n) != n, "never the same track twice in a row")

	var was := Cfg.song
	Cfg.song = "mix"
	ok(Sfx.chosen("landlord") == "landlord" and Sfx.chosen("mix") == "mix", "default: a mix, and the boss has a track")
	Cfg.song = "foreclosure"
	ok(Sfx.chosen("landlord") == "foreclosure" and Sfx.chosen("mix") == "foreclosure" and Sfx.chosen("") == "", "a chosen song always plays")
	Cfg.song = "gone"
	ok(Sfx.chosen("mix") == "mix", "an unknown song means default")
	Cfg.song = was

func test_update() -> void:
	var was := Cfg.player_name
	Cfg.own.player_name = ["Mine", "Guest"]
	Cfg.player_name = "Guest"
	ok(Cfg.to_save("player_name") == "Mine", "a name from the command line is not saved")
	Cfg.player_name = "Typed"
	ok(Cfg.to_save("player_name") == "Typed", "a name typed in the menu is saved")
	Cfg.own.clear()
	Cfg.player_name = was
	## Which answers from GitHub are believed. tests/update.sh installs a real build.
	ok(Updater.parse("v0.5.0") == "0.5.0" and Updater.parse("12.0.3") == "12.0.3", "reads version numbers")
	for bad in ["", "latest", "v1.2", "v1.2.3/../..", "v1.2.3\n", "v1.2.3 -x", "1.2.3.4"]: ok(Updater.parse(bad) == "", "refuses " + bad.c_escape())
	ok(Updater.newer("0.10.0", "0.9.9") and Updater.newer("1.0.0", "0.99.0") and not Updater.newer("0.5.0", "0.5.0") and not Updater.newer("0.4.9", "0.5.0"), "knows newer from older")
	for bad in ["http://evil.example", "http://127.0.0.1:1@evil.example", "http://127.0.0.1:80/x"]:
		var e := Updater.new(bad)
		ok(e.trial == "", "tests can only point at this computer: " + bad)
		e.free()
	var u := Updater.new("http://127.0.0.1:27977")
	ok(u.trial != "", "tests can point at this computer")
	var asset := {name=Updater.file_for("99.0.0"), size=1000.0, digest="sha256:" + "ab".repeat(32)}
	ok(u.read({tag_name="v99.0.0", assets=[asset]}) == "" and u.latest == "99.0.0", "accepts a proper release")
	u.latest = ""
	for q in [{digest=""}, {digest="sha256:zz"}, {digest=null}, {size=0.0}, {size="9"}, {size=9e12}, {name="other.zip"}]:
		ok(u.read({tag_name="v99.0.0", assets=[asset.merged(q, true)]}) != "" and u.latest == "", "refuses %s" % [q])
	ok(u.read({tag_name="v" + Defs.VERSION, assets=[asset]}) == "You have the latest version.", "same version")
	ok(u.read({}) != "" and u.read({tag_name="v99.0.0", assets="x"}) != "", "survives nonsense")
	ok(await u.install() != "", "never installs over the source")
	u.free()

func test_claude() -> void:
	## The strategist against a stand-in for the claude command. No tokens used.
	Cfg.bots = 3
	Cfg.args["claude"] = "1"
	Cfg.args["claude-bin"] = ProjectSettings.globalize_path("res://tests/fake_claude.sh")
	main.make_world("scrapyard", "arena", 1, true)
	w = main.world
	main.fill_arena()
	w.my_pid = 99
	w.add_player(99, "Tester")
	w.respawn(w.players[99])
	var c: ClaudeCoach = w.coach
	ok(c.bot.pname == "Claude" and w.players.size() == 4, "Claude takes one bot seat")
	ok(JSON.parse_string(c.report()) is Dictionary, "match report is valid JSON")
	ok(not c.apply("no json here"), "prose is rejected")
	ok(c.apply('{"stance":"rm -rf","goto":"mars","weapon":"nuke","target":"nobody","say":""}') and c.bot.brain.orders.is_empty(), "unknown orders are ignored")
	var trap := ProjectSettings.globalize_path("user://PWNED")
	DirAccess.remove_absolute(trap)
	w.chat(99, "$(touch '%s') `touch '%s'` '; touch \"%s\" #" % [trap, trap, trap])
	w.coach.note("$(touch '%s') `touch '%s'` \"; touch '%s'; '" % [trap, trap, trap])
	c.wait = 0
	var end := Time.get_ticks_msec() + 8000
	while c.turns == 0 and Time.get_ticks_msec() < end: await get_tree().process_frame
	ok(not FileAccess.file_exists(trap), "chat text never reaches a shell")
	ok(c.turns == 1, "asks the command and gets an answer: " + c.status)
	ok(c.bot.brain.orders.get("stance") == "hunt" and c.bot.brain.orders.get("target") == 99 and c.bot.brain.orders.get("goto") == "tower" and c.bot.brain.orders.get("weapon") == 4, "orders reach the bot: %s" % c.bot.brain.orders)

# --- Network: these run in real time, one process per role -------------------------------
func test_netclient() -> void:
	var info = null
	var why := [""]
	Net.failed.connect(func(x): why[0] = x)
	Net.join("127.0.0.1")
	for i in 60 * 10:
		await ticks(1)
		if main.world: break
	if main.world == null:
		ok(false, "connects " + why[0])
		return
	w = main.world
	p = w.players[w.my_pid]
	ok(w.players.size() >= 4, "sees the bots")
	main.view.script_input = func(): return cmd.duplicate()
	var other: Player = null
	var seen := 0.0
	var last := Vector3.ZERO
	var spawned_far := 0
	var fired := 0
	w.corrections = 0
	w.errors.clear()
	for i in 60 * 14:
		if i % 40 == 0:
			cmd[1] = randf_range(-1, 1)
			cmd[2] = randf_range(-1, 0.2)
			cmd[3] = wrapf(cmd[3] + randf_range(-1, 1), -PI, PI)
		cmd[5] = (Defs.B_JUMP if i % 90 < 3 else 0) | (Defs.B_FIRE if i % 60 < 20 else 0)
		await ticks(1)
		for q in w.players.values():
			if q != p and q.brain == null and q.pid > 0 and q.snaps.size() > 1:
				if other == q and last.distance_to(q.global_position) < 2: seen += last.distance_to(q.global_position)
				other = q
				last = q.global_position
	w.errors.sort()
	var big := w.errors.filter(func(e): return e > 0.3).size()
	if w.errors: print("  %s: correction size median %.3f m, 90%% %.3f m, worst %.2f m, %d above 0.3 m" % [p.pname, w.errors[w.errors.size() / 2], w.errors[w.errors.size() * 9 / 10], w.errors[-1], big])
	print("  %s: %d corrections, saw the other human move %.0f m, hp %d, ammo %d" % [p.pname, w.corrections, seen, p.hp, p.ammo.pistol])
	ok(w.last_snap > 0, "receives snapshots")
	ok(seen > 15, "sees the other client move")
	ok(other != null and other.steps > 5, "hears their footsteps")
	ok(p.ammo.pistol < 48 or p.deaths > 0, "server registers our shots")
	ok(big < 25, "prediction agrees with the server (%d visible corrections in 14 s)" % big)

func test_movehost() -> void:
	## The other half of test_moveclient: a host that changes map and gravity while people play.
	Net.host()
	Cfg.bots = 2
	main.make_world("scrapyard", "arena", 1, true)
	main.world.dedicated = true
	main.world.my_pid = 0
	main.fill_arena()
	main.world.chaos.on = false
	for i in 60 * 15:
		await ticks(1)
		if main.world.human_count() == 2: break
	ok(main.world.human_count() == 2, "both arrived")
	await ticks(60 * 3)
	main.change_map("")
	await ticks(60 * 3)
	main.world.chaos.start("moon")
	await ticks(60 * 7)
	main.world.chaos.stop()
	main.change_map("high_tide")
	ok(main.world.human_count() == 2, "nobody was lost on the way")
	await ticks(60 * 3)
	ok(main.world.players.values().filter(func(q): return q.brain == null).all(func(q): return q.cls == 1), "they play the fighter they asked for")

func test_moveclient() -> void:
	Net.join("127.0.0.1")
	for i in 60 * 10:
		await ticks(1)
		if main.world: break
	if main.world == null:
		ok(false, "connects")
		return
	w = main.world
	w.send_choice(1)
	var maps := {}
	var moon := 0
	var walked := {}
	var last := Vector3.ZERO
	var big := 0
	for i in 60 * 14:
		await ticks(1)
		if main.world == null: break
		if main.world != w or i == 0:
			w = main.world
			main.view.script_input = func(): return cmd.duplicate()
			last = Vector3.ZERO
		if i % 40 == 0:
			cmd[1] = randf_range(-1, 1)
			cmd[2] = randf_range(-1, 0.2)
			cmd[3] = wrapf(cmd[3] + randf_range(-1, 1), -PI, PI)
		cmd[5] = Defs.B_JUMP if i % 90 < 3 else 0
		p = w.players[w.my_pid]
		maps[w.level_id] = 1
		big += w.errors.filter(func(e): return e > 0.3).size()
		w.errors.clear()
		if w.pull < 1: moon += 1
		if last != Vector3.ZERO and last.distance_to(p.global_position) < 1: walked[w.level_id] = walked.get(w.level_id, 0.0) + last.distance_to(p.global_position)
		last = p.global_position
	print("  maps %s, metres walked %s, low gravity for %.1f s, %d visible corrections" % [maps.keys(), walked, moon / 60.0, big])
	ok(maps.size() == 3, "follows the server to two new maps")
	ok(walked.size() == 3 and walked.values().all(func(m): return m > 2), "can move in each of them")
	ok(moon > 150, "feels the low gravity")
	ok(big < 25, "prediction still agrees with the server")

func test_edgehost() -> void:
	## Hosts the breakfast table, then the sniper roofs, for test_edgeclient.
	Net.host()
	Cfg.bots = 2
	main.make_world("breakfast", "arena", 1, true)
	main.world.dedicated = true
	main.world.my_pid = 0
	main.fill_arena()
	main.world.chaos.on = false
	for i in 60 * 15:
		await ticks(1)
		if main.world.human_count() == 2: break
	ok(main.world.human_count() == 2, "both arrived")
	var pad: Array = main.world.level.pads.map(func(q): return q[0])
	for spots in [[pad[0], pad[1]], [Vector3(60, 0, 17), Vector3(60, 0, 71)], [Vector3(68, 0, 55), Vector3(72, 0, 57)], [pad[2], pad[3]]]:   # toast, fans, milk, toast
		for q in main.world.players.values():
			if q.brain: continue
			if not q.alive: main.world.respawn(q)
			q.global_position = spots.pop_back() + Vector3.UP * 0.1
			q.velocity = Vector3.ZERO
			q.shield_t = 99
		await ticks(60 * 2)
	main.change_map("rooftops")
	await ticks(60 * 4)
	var people: Array = main.world.players.values().filter(func(q): return q.brain == null)
	ok(people.size() == 2 and people.all(func(q): return q.cls == Defs.SHARP and q.weapon == Defs.W.RIFLE), "both are snipers now")
	ok(people.any(func(q): return q.fire_seen > 0), "and their rifles work")
	await ticks(60 * 5)

func test_edgeclient() -> void:
	Net.join("127.0.0.1")
	for i in 60 * 10:
		await ticks(1)
		if main.world: break
	if main.world == null:
		ok(false, "connects")
		return
	w = main.world
	main.view.script_input = func(): return cmd.duplicate()
	var top := 0.0
	var big := []
	var maps := {}
	var up_there := 0
	var glare := 0
	var got := []
	for i in 60 * 40:
		await ticks(1)
		if main.world == null or up_there > 60 * 6: break
		if main.world != w:
			w = main.world
			main.view.script_input = func(): return cmd.duplicate()
		p = w.players[w.my_pid]
		maps[w.level_id] = 1
		if i % 30 == 0:
			cmd[1] = randf_range(-0.6, 0.6)
			cmd[2] = randf_range(-0.6, 0.6)
		cmd[6] = p.weapon
		if w.level.snipe:
			cmd[1] = 0.0
			cmd[2] = 0.0
			cmd[5] = Defs.B_ZOOM | (Defs.B_FIRE if i % 90 < 10 else 0)
			up_there += 1
			if p.alive and p.zoomed: got = [p.cls, p.weapon]
			for q in w.players.values():
				if q != p and q.brain == null and q.zoomed: glare += 1
		else: top = maxf(top, p.global_position.y)
		big += w.errors.filter(func(e): return e > 0.3 and e < 3)   # more than that is the host moving us
		w.errors.clear()
	print("  highest %.1f m, %d visible corrections, maps %s, fighter and weapon %s" % [top, big.size(), maps.keys(), got])
	ok(maps.size() == 2, "sees both maps")
	ok(top > 6, "toast works for guests")
	ok(big.size() < 25, "pads, wind and milk are predicted correctly")
	ok(got == [Defs.SHARP, Defs.W.RIFLE], "a sniper with a working scope")
	ok(glare > 60, "sees that others are aiming")

func test_discover() -> void:
	var g := await Net.find_games(3.0)
	ok(g.size() == 1, "finds exactly one game, got %d" % g.size())
	if g: print("  found '%s' at %s, %d players" % [g[0].name, g[0].address, g[0].players])
