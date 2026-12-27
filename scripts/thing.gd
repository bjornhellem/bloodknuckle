class_name Thing extends Node3D
## Anything placed in a level that is not a monster. `state` is all that travels over the
## network or into a save file: 1 = present/intact/armed, 0 = gone. Doors: 0 closed, 1 open.
var world
var id := 0
var type := ""
var o := {}
var state := 1
var hp := 0
var timer := 0.0
var solid: StaticBody3D = null
var model: Node3D = null
var slide := 0.0
var cd := 0.0

func setup(w, t: Dictionary) -> void:
	world = w
	o = t
	id = t.id
	type = t.type
	position = t.pos
	rotation.y = deg_to_rad(t.get("yaw", 0))
	match type:
		"door":
			state = 0
			var size := Vector3(0.35, 3.0, 2.0) if o.axis == "x" else Vector3(2.0, 3.0, 0.35)
			make_solid(size)
		"crack":
			hp = 1
			make_solid(Vector3(2.0, 2.6, 0.5) if o.axis == "z" else Vector3(0.5, 2.6, 2.0))
		"barrel":
			hp = 20
			make_solid(Vector3(0.7, 1.05, 0.7))
		"crate":
			hp = 25
			make_solid(Vector3(1.1, 1.1, 1.1))
		"slot":
			make_solid(Vector3(0.95, 1.95, 0.65), 0.65)
		"car":
			make_solid(Vector3(1.9, 1.3, 4.3))
		"prop":
			for q in Decor.solids(o): add_solid(q)
	set_process(type == "light" and o.get("power", false))
	if world.visuals:
		model = Models.thing(o)
		if model:
			(solid if solid else self).add_child(model)

func make_solid(size: Vector3, back := 0.0) -> void:
	solid = StaticBody3D.new()
	solid.collision_layer = Defs.L_WORLD
	solid.collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = Vector3(0, size.y / 2, -back)
	solid.add_child(c)
	solid.set_meta("thing", self)
	add_child(solid)

func add_solid(q: Array) -> void:
	## One piece of scenery you can stand on or hide behind: ["box", size, centre], ["cyl", radius, height, centre], ["ball", radius, centre]
	if solid == null:
		solid = StaticBody3D.new()
		solid.collision_layer = Defs.L_WORLD
		solid.collision_mask = 0
		add_child(solid)
	var c := CollisionShape3D.new()
	match q[0]:
		"box":
			c.shape = BoxShape3D.new()
			c.shape.size = q[1]
		"cyl":
			c.shape = CylinderShape3D.new()
			c.shape.radius = q[1]
			c.shape.height = q[2]
		"ball":
			c.shape = SphereShape3D.new()
			c.shape.radius = q[1]
	c.position = q[-1]
	solid.add_child(c)

func center() -> Vector3:
	return global_position + Vector3.UP * (0.6 if type in ["barrel", "crate"] else 1.2)

func solid_thing() -> bool:
	return state == 1 and type in ["barrel", "crate", "crack"]

func usable() -> bool:
	return type in ["door", "fountain", "exit", "lift", "slot", "zip"] or type == "switch" and state == 1

func set_state(s: int, instant: bool) -> void:
	var changed := s != state
	state = s
	match type:
		"door":
			if instant:
				slide = float(s)
				if solid: solid.position.y = slide * 2.95
			elif changed:
				Sfx.at("door", global_position, -3)
		"pickup":
			visible = s == 1
		"switch":
			if s == 0 and o.get("power", false) and not world.powered:
				world.powered = true
				if not instant: Sfx.at("power", global_position, 6)
		"light":
			pass
		"barrel", "crate", "crack":
			visible = s == 1
			solid.collision_layer = Defs.L_WORLD if s == 1 else 0
			if s == 0 and not instant:
				if type != "barrel":
					world.fx.debris(center(), Color(0.45, 0.3, 0.15) if type == "crate" else Color(0.4, 0.38, 0.36), 18 if type == "crate" else 40)
				Sfx.at("crack", global_position, -4 if type == "crate" else 0)

func _process(_dt: float) -> void:
	if type == "light" and o.get("power", false) and visible != world.powered:
		visible = world.powered

func tick(dt: float) -> void:
	cd = maxf(0, cd - dt)
	if type == "door":
		var tgt := float(state)
		if slide != tgt:
			slide = move_toward(slide, tgt, dt * 2.2)
			solid.position.y = slide * 2.95
		if world.server and state == 1 and not o.has("gate"):
			timer -= dt
			if timer <= 0:
				if someone_near(1.7):
					timer = 0.5
				else:
					world.set_thing(id, 0)
		elif world.server and state == 0 and world.tick % 6 == id % 6:
			door_sense()
		return
	if type == "pickup" and visible and model:
		if world.view and world.view.me.global_position.distance_squared_to(global_position) < 900:
			model.rotation.y += dt * 1.8
			model.position.y = 0.45 + sin(world.time * 2.5 + id) * 0.07
	if not world.server:
		return
	match type:
		"pickup":
			if state == 1:
				for p in world.players.values():
					if p.alive and absf(p.global_position.x - global_position.x) < 1.0 and absf(p.global_position.z - global_position.z) < 1.0 and absf(p.global_position.y + 0.5 - global_position.y) < 1.4:
						if give(p):
							break
			elif timer > 0:
				timer -= dt
				if timer <= 0:
					world.set_thing(id, 1)
					world.emit("snd", ["spawn", global_position], false)
		"secret", "trigger":
			if state == 1:
				for p in world.players.values():
					if p.alive and p.brain == null and inside(p.global_position):
						world.set_thing(id, 0)
						if type == "trigger":
							world.fire_group(o.group)
						else:
							world.stats.secrets += 1
							world.emit("secret", [p.pid])
						break
		"barrel":
			if state == 1 and timer > 0:
				timer -= dt
				if timer <= 0:
					world.set_thing(id, 0)
					world.explode(center(), 85, 4.5, int(o.get("by", 0)), "barrel")

func inside(p: Vector3) -> bool:
	return absf(p.x - global_position.x) <= o.sw and absf(p.z - global_position.z) <= o.sd and absf(p.y - global_position.y) < 2.5

func someone_near(r: float) -> bool:
	for a in world.players.values() + world.monsters:
		if a.alive and Vector2(a.global_position.x - global_position.x, a.global_position.z - global_position.z).length() < r + a.radius:
			return true
	return false

func door_sense() -> void:
	## Bots and awake monsters open unlocked doors by walking up to them.
	if o.has("key") or o.has("gate"):
		return
	for a in world.monsters + world.players.values():
		if a.alive and (a is Monster and a.awake or a is Player and a.brain) and a.global_position.distance_to(global_position) < 2.2:
			open()
			return

func open() -> void:
	timer = 4.0
	world.set_thing(id, 1)
	# Side-by-side door panels act as one door.
	for t in world.things:
		if t and t != self and t.type == "door" and t.state == 0 and t.global_position.distance_to(global_position) < 2.1:
			t.timer = 4.0
			world.set_thing(t.id, 1)

func use(p: Player) -> void:
	match type:
		"door":
			if state == 1:
				return
			if o.has("gate"):
				world.emit("snd", ["locked", global_position])
				world.emit("tell", [p.pid, "This gate is opened from somewhere else"])
				return
			if o.has("key") and not o.key in p.keys:
				world.emit("snd", ["locked", global_position])
				world.emit("tell", [p.pid, "You need the %s keycard" % o.key.to_upper()])
				return
			open()
		"fountain":
			if p.hp < p.f.hp and cd <= 0:
				cd = 0.4
				p.hp = mini(p.f.hp, p.hp + 2)
				world.emit("snd", ["drink", global_position])
				if randf() < 0.1:
					world.emit("quip", [p.pid, Defs.QUIPS.fountain[0]])
		"slot":
			if cd > 0: return
			cd = 1.1
			world.emit("snd", ["slot", global_position])
			if randf() < 0.22 and hp < 3:   # each machine pays out three times
				hp += 1
				var win: String = ["shells", "chain", "rockets", "nades", "hp"].pick_random()
				if win == "hp": p.hp = mini(int(p.f.hp), p.hp + 15)
				else: p.ammo[win] = mini(Defs.AMMO_MAX[win], p.ammo[win] + {"shells": 6, "chain": 40, "rockets": 2, "nades": 3}[win])
				world.emit("tell", [p.pid, "JACKPOT: " + {"shells": "6 shells", "chain": "40 chain rounds", "rockets": "2 rockets", "nades": "3 grenades", "hp": "15 health"}[win]])
				world.emit("snd", ["secret", global_position])
				if randf() < 0.3: world.emit("quip", [p.pid, Defs.QUIPS.jackpot.pick_random()])
		"switch":
			world.set_thing(id, 0)
			world.emit("snd", ["key", global_position])
			for t in world.things:
				if t and t.type == "door" and t.o.get("gate", "") == o.target:
					world.set_thing(t.id, 1)
			world.emit("tell", [p.pid, o.get("msg", "Something opened")])
		"zip":
			if cd > 0:
				world.emit("tell", [p.pid, "The line is still swinging. Give it a moment"])
				return
			var roof: Array = world.empty_roof(p)
			if roof.is_empty():
				world.emit("tell", [p.pid, "Every other roof is taken"])
				return
			cd = 6.0
			world.emit("snd", ["door", global_position])
			p.global_position = roof[0]
			p.velocity = Vector3.ZERO
			p.trail.clear()
			world.emit("warp", [p.pid, roof[0], roof[1]])
		"lift":
			var to: Vector3 = world.level.at(o.to[0], o.to[1]) + Vector3.UP * 0.05
			world.emit("snd", ["door", global_position])
			p.global_position = to
			p.velocity = Vector3.ZERO
			world.emit("warp", [p.pid, to, deg_to_rad(o.get("face", 0))])
		"exit":
			if o.has("group") and world.monsters.any(func(m): return m.alive and m.tag == o.group):
				world.emit("snd", ["locked", global_position])
				world.emit("tell", [p.pid, "Not while they are still shooting at you"])
			elif o.has("need") and world.monsters.any(func(m): return m.alive and m.kind == o.need):
				world.emit("snd", ["locked", global_position])
				world.emit("tell", [p.pid, "Management is still in the building" if o.need == "foreman" else "The Landlord still has your keys"])
			else:
				world.emit("snd", ["kick", global_position])
				world.finish_level()

func hurt(n: float, by, how: String) -> void:
	if not solid_thing():
		return
	if type == "crack" and how != "boom":
		return   # cracked walls need explosives
	hp -= int(n)
	if hp > 0:
		return
	if type == "barrel":
		if timer <= 0:
			timer = 0.12
			o.by = by.pid if by is Player else 0
	else:
		world.set_thing(id, 0)

func give(p: Player) -> bool:
	var k: Dictionary = Defs.PICKUPS[o.kind]
	var took := false
	var cap: int = int(k.get("cap", 0) * p.f.hp / 100.0)
	if k.has("hp") and p.hp < cap:
		p.hp = mini(cap, p.hp + k.hp)
		took = true
	if k.has("armor") and p.armor < 100:
		p.armor = 100
		took = true
	if k.has("medkit") and p.medkit < 100:
		p.medkit = 100
		took = true
	if k.has("jet") and p.jet_fuel < 90:
		p.jet_fuel = 100
		took = true
	if k.has("key") and not k.key in p.keys:
		p.keys = p.keys + [k.key]
		took = true
	if k.has("weapon") and not k.weapon in p.weapons:
		p.weapons = p.weapons + [k.weapon]
		took = true
	if k.has("ammo") and p.ammo[k.ammo] < Defs.AMMO_MAX[k.ammo]:
		p.ammo[k.ammo] = mini(Defs.AMMO_MAX[k.ammo], p.ammo[k.ammo] + k.n)
		took = true
	if took:
		if world.mode == "arena" and k.respawn > 0:
			timer = k.respawn
		world.set_thing(id, 0)
		world.emit("pick", [p.pid, o.kind])
	return took
