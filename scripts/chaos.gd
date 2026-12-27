class_name Chaos extends Node3D
## Random trouble in deathmatch. The server decides what happens and when; "chaos" events tell
## every client, because wind and gravity must be the same in their prediction.
const LEAD := 3.0    # seconds of siren before it starts to hurt
const KINDS := {
	storm={title="THUNDERSTORM", hint="Hold on, and get away from the sparks", secs=24, sky=true, col=Color(0.6, 0.75, 1)},
	acid={title="ACID RAIN", hint="Get under a roof", secs=20, sky=true, col=Color(0.6, 1, 0.2)},
	blackout={title="BLACKOUT", hint="L is your flashlight. It also shows where you are", secs=25, sky=false, col=Color(1, 0.85, 0.5)},
	quake={title="EARTHQUAKE", hint="Stay away from the barrels", secs=14, sky=false, col=Color(1, 0.55, 0.25)},
	moon={title="LOW GRAVITY", hint="Jump. Regret it later", secs=22, sky=false, col=Color(0.8, 0.6, 1)},
}
var world
var on := false          # server: may start new events
var kind := ""
var left := 0.0
var age := 0.0
var dir := Vector3.ZERO
var wait := 40.0
var every := 75.0        # average quiet time between two events
var last := ""
var open_air := false    # does this map have enough sky for weather?
var shelters: Array = []
var bolts: Array = []    # [position, seconds until it strikes]
var beat := 0.0
var rain: GPUParticles3D = null
var hum: AudioStreamPlayer = null
var dimmed: Array = []

func setup(w) -> void:
	world = w
	pace(every)
	var sky := 0
	var all := 0
	var l: LevelData = w.level
	for z in l.d:
		for x in l.w:
			var s := l.sec(x, z)
			if s.is_empty() or s.gone: continue
			all += 1
			if s.sky: sky += 1
			elif w.nav.has_point(z * l.w + x): shelters.append(l.at(x, z))
	open_air = sky > all * 0.3

func pace(secs: float) -> void:
	every = clampf(secs, 5, 600)
	wait = every * randf_range(0.5, 0.9)

func live() -> bool:
	return kind != "" and age >= LEAD

func start(k: String) -> void:
	var a := randf() * TAU
	world.emit("chaos", [k, KINDS[k].secs + LEAD, Vector3(cos(a), 0, sin(a))])

func stop() -> void:
	if kind != "": world.emit("chaos", ["", 0.0, Vector3.ZERO])

func state() -> Array:
	return [kind, left, dir, age]

func apply(k: String, secs: float, d: Vector3, since := 0.0) -> void:
	## Runs on the server and on every client.
	if dimmed: lights(true)
	kind = k
	left = secs
	dir = d
	age = since
	bolts.clear()
	world.pull = 1.0
	world.wind = Vector3.ZERO
	world.black = false
	if rain: rain.emitting = false
	if hum: hum.stop()
	if k != "":
		last = k
		if since < 1: Sfx.ui("siren", -7, 0.0)

func begin() -> void:
	match kind:
		"moon": world.pull = 0.36
		"storm": world.wind = dir * 2.6
		"blackout":
			world.black = true
			if world.visuals: lights(false)
			Sfx.ui("power", -2)
	if not world.visuals: return
	if kind in ["storm", "acid"]: pour()
	if kind in ["storm", "acid", "quake"] and not Sfx.off:
		if hum == null:
			hum = AudioStreamPlayer.new()
			add_child(hum)
		hum.stream = Sfx.stream("rumble" if kind == "quake" else "rain")
		hum.volume_db = -3 if kind == "quake" else -11
		hum.play()

func tick(dt: float) -> void:
	if kind == "":
		if not world.server or not on or world.over_t > 0: return
		wait -= dt
		if wait <= 0:
			wait = every * randf_range(0.7, 1.3)
			start(KINDS.keys().filter(func(k): return (k != last and (open_air or not KINDS[k].sky) if world.level.weather.is_empty() else k in world.level.weather and (k != last or world.level.weather.size() == 1))).pick_random())
		return
	left -= dt
	var was := live()
	age += dt
	if live() and not was: begin()
	if left <= 0 or world.over_t > 0:
		if world.server: stop()
		return
	if not live(): return
	if kind == "quake" and world.view: world.view.shake(0.42)
	if world.server: trouble(dt)

func outside() -> Array:
	return world.players.values().filter(func(p): return p.alive and world.level.open_sky(p.global_position))

func trouble(dt: float) -> void:
	beat -= dt
	match kind:
		"acid":
			if beat <= 0:
				beat = 0.66
				for p in outside():
					if not world.level.water_at(p.eye()): world.damage(p, 2, null, Vector3.ZERO, "acid")
		"storm":
			if beat <= 0:
				beat = randf_range(1.0, 1.9)
				var who := outside()
				if who:
					var a := randf() * TAU
					var at: Vector3 = who.pick_random().global_position + Vector3(cos(a), 0, sin(a)) * randf_range(0.5, 5.0)
					if world.level.open_sky(at + Vector3.UP * 20):
						var hit: Dictionary = world.ray(Vector3(at.x, world.level.sec_at(at).c - 0.3, at.z), Vector3(at.x, -10, at.z))
						if hit:
							bolts.append([hit.position, 1.1])
							world.emit("warn", [hit.position])
			for b in bolts.duplicate():
				b[1] -= dt
				if b[1] <= 0:
					bolts.erase(b)
					world.emit("bolt", [b[0]])
					world.explode(b[0] + Vector3.UP * 0.4, 65, 3.4, 0, "lightning")
		"quake":
			if beat <= 0:
				beat = randf_range(0.7, 1.2)
				for p in world.players.values():
					if p.alive and p.grounded:
						var a := randf() * TAU
						p.velocity += Vector3(cos(a) * 5, 3.2, sin(a) * 5)
				var b: Array = world.things.filter(func(t): return t and t.type == "barrel" and t.state == 1)
				if b and randf() < 0.3: b.pick_random().hurt(999, null, "boom")

func shelter(from: Vector3) -> Vector3:
	var best := from
	var d := INF
	for s in shelters:
		if s.distance_squared_to(from) < d:
			d = s.distance_squared_to(from)
			best = s
	return best

# --- What it looks like ----------------------------------------------------
func lights(yes: bool) -> void:
	## Every lamp and sign in the map, off and on again.
	if yes:
		for q in dimmed:
			if not is_instance_valid(q[0]): continue
			if q[1] < 0: q[0].visible = true
			else: q[0].set_surface_override_material(q[1], null)
		dimmed.clear()
		return
	for t in world.things:
		if t == null or not t.type in ["light", "lamp", "sign", "windows", "prop", "sun"]: continue
		for n in t.find_children("*", "Node3D", true, false):
			if n is Light3D or n is Label3D:
				n.visible = false
				dimmed.append([n, -1])
			elif n is MeshInstance3D:
				for i in n.mesh.get_surface_count():
					var m = n.mesh.surface_get_material(i)
					if m is StandardMaterial3D and m.emission_enabled:
						n.set_surface_override_material(i, Models.mat(Color(0.05, 0.05, 0.05)))
						dimmed.append([n, i])

func pour() -> void:
	if rain == null:
		var box := GPUParticlesCollisionHeightField3D.new()   # keeps the rain out of the houses
		box.size = Vector3(world.level.w * 2, 34, world.level.d * 2)
		box.position = Vector3(world.level.w, 6, world.level.d)
		box.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
		add_child(box)
		rain = GPUParticles3D.new()
		rain.amount = 2600 if Cfg.quality > 0 else 1200
		rain.lifetime = 0.95
		rain.local_coords = false
		rain.visibility_aabb = AABB(Vector3(-30, -40, -30), Vector3(60, 60, 60))
		rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(17, 1, 17)
		pm.gravity = Vector3.ZERO
		pm.spread = 1.5
		pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
		rain.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.014, 0.75)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material = m
		rain.draw_pass_1 = q
		add_child(rain)
	var acid := kind == "acid"
	var slant := dir * (0.12 if acid else 0.42)
	(rain.process_material as ParticleProcessMaterial).direction = (Vector3.DOWN + slant).normalized()
	(rain.process_material as ParticleProcessMaterial).initial_velocity_min = 22.0
	(rain.process_material as ParticleProcessMaterial).initial_velocity_max = 27.0
	((rain.draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_color = Color(0.5, 1, 0.15, 0.5) if acid else Color(0.65, 0.75, 0.95, 0.32)
	rain.set_meta("slant", slant)
	rain.emitting = true
	rain.restart()

var wet := 0.0
func _exit_tree() -> void:
	Models.soak(0.0)

func _process(dt: float) -> void:
	var to := 1.0 if live() and kind in ["storm", "acid"] else 0.0
	if wet != to and world.visuals:
		wet = move_toward(wet, to, dt * (0.25 if to > 0 else 0.06))   # quick to soak, slow to dry
		Models.soak(wet)
	if rain and rain.emitting and world.view:
		var c: Vector3 = world.view.eye_pos()
		rain.global_position = Vector3(c.x, c.y + 13.0, c.z) - rain.get_meta("slant") * 13.0 + world.view.me.velocity * 0.4 * Vector3(1, 0, 1)
