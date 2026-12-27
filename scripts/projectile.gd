class_name Projectile extends Node3D
## Rockets, plasma, pipe bombs and trip mines. Motion is deterministic, so clients simulate it
## from the spawn event; only the server decides what gets hit.
const KINDS := {
	rocket={dmg=95, radius=4.5, life=5.0}, mrocket={dmg=38, radius=3.6, life=6.0}, plasma={dmg=12, radius=1.1, life=4.0},
	nade={dmg=100, radius=4.6, life=1.9}, pipe={dmg=110, radius=5.0, life=60.0}, mine={dmg=120, radius=5.0, life=120.0},
}
var world
var id := 0
var kind := ""
var vel := Vector3.ZERO
var owner_pid := 0
var normal := Vector3.UP
var age := 0.0
var beam_end := Vector3.ZERO
var beam: MeshInstance3D = null
var trail_t := 0.0

func setup(w, a: Array) -> void:
	world = w
	id = a[0]
	kind = a[1]
	position = a[2]
	vel = a[3]
	owner_pid = a[4]
	normal = a[5]
	if world.visuals:
		add_child(Models.projectile(kind, normal))

func step(dt: float) -> void:
	age += dt
	if age > KINDS[kind].life:
		if world.server:
			world.detonate(self)
		return
	if kind == "mine":
		mine()
		return
	if kind in ["pipe", "nade"]:
		if vel != Vector3.ZERO:
			vel.y -= Defs.GRAVITY * dt
	elif world.visuals:
		if vel.length() > 0.1:
			look_at(position + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.RIGHT)
		trail_t -= dt
		if trail_t <= 0 and kind != "plasma":
			trail_t = 0.03
			world.fx.puff(position, 0.5)
	var to := position + vel * dt
	var hit: Dictionary = world.ray(position, to) if to != position else {}
	if world.server and kind != "pipe":
		var len_: float = position.distance_to(hit.position if hit else to)
		for a in world.players.values() + world.monsters:
			if not a.alive or (a is Player and a.pid == owner_pid) or (a is Monster and owner_pid == 0):
				continue
			var t: float = World.capsule_hit(position, vel.normalized(), len_, a.global_position, a.height, a.radius + 0.12)
			if t >= 0:
				position += vel.normalized() * t
				if kind == "rocket":
					world.damage(a, 25, world.players.get(owner_pid), vel.normalized() * 3, "rocket")
				world.detonate(self)
				return
	if hit:
		if kind in ["pipe", "nade"]:
			position = hit.position + hit.normal * 0.08
			vel = vel.bounce(hit.normal) * (0.42 if kind == "pipe" else 0.55)
			if vel.length() < 1.2 and hit.normal.y > 0.7:
				vel = Vector3.ZERO
			else:
				Sfx.at("bounce", position, -8)
		elif world.server:
			position = hit.position + hit.normal * 0.1
			world.detonate(self)
		else:
			vel = Vector3.ZERO   # wait here for the server's verdict
			position = hit.position
	else:
		position = to

func mine() -> void:
	if age < 1.0:
		return
	if beam_end == Vector3.ZERO:
		var hit: Dictionary = world.ray(position, position + normal * 14)
		beam_end = hit.position if hit else position + normal * 14
		Sfx.at("click", position)
		if world.visuals:
			beam = Models.beam(position, beam_end, Color(1, 0.1, 0.2), 0.012)
			world.add_child(beam)
			tree_exiting.connect(beam.queue_free)
	if world.server:
		var dir := (beam_end - position).normalized()
		for a in world.players.values() + world.monsters:
			if a.alive and World.capsule_hit(position, dir, position.distance_to(beam_end), a.global_position, a.height, a.radius) >= 0:
				world.detonate(self)
				return
