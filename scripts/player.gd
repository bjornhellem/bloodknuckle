class_name Player extends Actor
## A human or an arena bot. simulate() runs identically on the server and as client
## prediction, so everything it reads must be part of pack_move()/unpack_move().
var pid := 0
var pname := "Player"
var color := Color.WHITE
var brain = null            # BotBrain for bots
var yaw := 0.0
var pitch := 0.0
var crouched := false
var in_water := false
var jet_on := false
var jet_fuel := 0.0
var prev_b := 0
var kick_t := 0.0
var punch_t := 0.0
var light_on := false
var zoomed := false
var jumps := 0            # used since leaving the ground
var cls := 0
var f: Dictionary = Defs.FIGHTERS[0]
# Server-side state
var armor := 0
var ammo := {}
var weapons: Array = []
var weapon := 1
var want_weapon := 1
var keys: Array = []
var medkit := 0
var fire_t := 0.0
var frags := 0
var deaths := 0
var respawn_t := 0.0
var choice := 0             # fighter for the next life, -1 rolls the dice
var air_t := 0.0
var streak := 0
var multi := 0
var last_frag := -99.0
var shot_at := -99.0
var hit_by = null           # who touched us last, and when: they get the credit for a fall
var hit_at := -99.0
var shield_t := 0.0         # brief spawn protection
var queue: Array = []
var last_seq := 0
var starve := 0
var view_t := 0.0           # server time the shooter was looking at
var fire_seen := 0          # increments per shot so clients can animate
var last_hurt := -99.0
# Client-side presentation
var body: Node3D = null
var snaps: Array = []
var is_local := false
var stride := 0.0
var fall := 0.0
var steps := 0              # heard so far

func setup(p_world, id: int, n: String, c: Color, fighter := 0) -> void:
	world = p_world
	pid = id
	pname = n
	color = c
	name = "P%d" % id
	choice = clampi(fighter, -1, Defs.FIGHTERS.size() - 1)
	cls = maxi(0, choice)
	f = Defs.FIGHTERS[cls]
	setup_body(Defs.STAND_H, f.r)
	reset_kit()

func become(fighter: int) -> void:
	cls = clampi(fighter, 0, Defs.FIGHTERS.size() - 1)
	f = Defs.FIGHTERS[cls]
	radius = f.r
	shape.radius = f.r

static func no_ammo() -> Dictionary:
	var d := {}
	for k in Defs.AMMO_MAX: d[k] = 0
	return d

func reset_kit() -> void:
	hp = f.hp
	armor = 0
	ammo = no_ammo()
	ammo.pistol = 48
	light_on = false
	zoomed = false
	burn_t = 0.0
	air_t = 0.0
	streak = 0
	multi = 0
	weapons = [Defs.W.RIFLE] if world.level.snipe else [0, 1]
	weapon = weapons[-1]
	want_weapon = weapon
	hit_by = null
	medkit = 0
	jet_fuel = 0.0
	jet_on = false
	keys = []
	fire_t = 0.0
	prev_b = 0
	alive = true

func eye() -> Vector3:
	return global_position + Vector3.UP * (height - 0.18)

func aim() -> Vector3:
	return -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)).z

func simulate(cmd: Array, dt: float) -> int:
	## cmd: [seq, mx, mz, yaw, pitch, buttons, weapon, view_time]. Returns newly pressed buttons.
	yaw = cmd[3]
	pitch = clampf(cmd[4], -1.55, 1.55)
	var b: int = cmd[5]
	var pressed := b & ~prev_b
	prev_b = b
	kick_t = maxf(0, kick_t - dt)
	punch_t = maxf(0, punch_t - dt)
	zoomed = f.scope and (b & Defs.B_ZOOM) != 0 and weapon > 0 and not weapon in [Defs.W.PIPE, Defs.W.MINE]
	if pressed & Defs.B_LIGHT: light_on = not light_on
	if grounded: jumps = 0
	in_water = world.level.water_at(global_position + Vector3.UP * minf(1.0, height * 0.6))
	var crouch := (b & Defs.B_CROUCH) != 0 and not in_water and not jet_on
	if crouch and not crouched:
		crouched = true
		set_height(Defs.CROUCH_H)
	elif not crouch and crouched and not test_move(global_transform, Vector3.UP * (Defs.STAND_H - Defs.CROUCH_H + 0.03)):
		crouched = false
		set_height(Defs.STAND_H)
	if pressed & Defs.B_JET and jet_fuel > 0:
		jet_on = not jet_on
	var wish := Vector3(cmd[1], 0, cmd[2]).limit_length(1.0)
	if in_water:
		jet_on = false
		var dir := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * wish
		if b & Defs.B_JUMP: dir.y += 1
		if b & Defs.B_CROUCH: dir.y -= 1
		velocity = velocity.lerp(dir.limit_length(1.0) * Defs.SWIM, 1 - exp(-5 * dt))
		var surface: float = world.level.water_level(global_position)
		if b & Defs.B_JUMP and global_position.y + height * 0.6 > surface - 0.35:
			# Bob at the surface, or haul yourself out when there is a ledge ahead.
			var ahead := Basis(Vector3.UP, yaw) * wish
			velocity.y = Defs.JUMP * 1.25 if ahead.length() > 0.2 and test_move(global_transform, ahead * 0.5) else 3.0
	else:
		var speed: float = Defs.CROUCH_SPEED if crouched else (Defs.WALK if b & Defs.B_WALK or zoomed else Defs.RUN)
		speed *= f.speed
		var tgt := Basis(Vector3.UP, yaw) * wish * speed
		if world.wind != Vector3.ZERO and world.level.open_sky(global_position): tgt += world.wind * (1.0 if grounded else 1.7)
		if world.level.fans: tgt += world.level.gust(global_position)
		var accel := (1.3 if world.level.slick and world.level.slips(global_position) else 12.0) if grounded else (4.5 if wish.length() > 0.1 else 0.6)
		var h := Vector3(velocity.x, 0, velocity.z).lerp(tgt, 1 - exp(-accel * dt))
		velocity.x = h.x
		velocity.z = h.z
		if jet_on:
			var climb := 0.0
			if b & Defs.B_JUMP: climb = Defs.JET_SPEED
			if b & Defs.B_CROUCH: climb = -Defs.JET_SPEED
			velocity.y = lerpf(velocity.y, climb, 1 - exp(-6 * dt))
			jet_fuel = maxf(0, jet_fuel - Defs.JET_BURN * dt)
			if jet_fuel <= 0:
				jet_on = false
		else:
			velocity.y = maxf(velocity.y - Defs.GRAVITY * world.pull * dt, -30)
			if pressed & Defs.B_JUMP and (grounded or jumps > 0 and jumps < f.jumps):
				velocity.y = Defs.JUMP
				jumps += 1
				grounded = false
			if grounded:
				for q in world.level.pads:
					if absf(global_position.y - q[0].y) < 0.7 and Vector2(global_position.x - q[0].x, global_position.z - q[0].z).length() < q[1]:
						velocity.y = q[2]
						jumps = 1
						grounded = false
						if world.server: world.emit("snd", ["spring", q[0]], false)
	step_move(dt)
	return pressed

func din() -> float:
	## How far a bot hears us, in metres. Crouching makes no sound at all.
	if crouched: return 0.0
	var v := Vector2(velocity.x, velocity.z).length()
	return 9.0 if v > 6 else (5.0 if v > 1 else 2.0)

func tread(dt: float) -> bool:
	## Footsteps and landings of somebody else: loud when running, soft when walking, none when crouching.
	var v := minf(Vector2(velocity.x, velocity.z).length(), 11.0)
	var landed := grounded and fall < -7
	fall = velocity.y if not grounded else 0.0
	if not alive or crouched or not grounded or in_water:
		stride = 1.2   # the first step comes soon after getting up
		return false
	stride += v * dt if v > 1 else 0.0
	if stride < (2.5 if v > 6 else 1.9) and not landed: return false
	stride = 0.0
	steps += 1
	var vol := 0.0 if v > 6 or landed else -11.0
	if world.view and not world.sees(world.view.cam.global_position, center()): vol -= 4.0   # through a wall
	Sfx.tread(global_position, vol, {"heavy": 0.78, "runner": 1.16}.get(f.id, 1.0) * (0.8 if landed else 1.0))
	return true

var glint: MeshInstance3D = null
func aimed_at(at: Vector3) -> float:
	## 0..1: how much of the light in our scope reaches somebody there. Full when it points right at them.
	if not zoomed or not alive: return 0.0
	var off := rad_to_deg(aim().angle_to(at - eye()))
	return maxf(smoothstep(6.0, 2.5, off), smoothstep(50.0, 8.0, off) * 0.35)

func show_glint(dt: float) -> void:
	## The glare of the scope, for those in front of it. It keeps its size at any distance.
	var cam: Camera3D = world.view.cam if world.view else null
	var want := aimed_at(cam.global_position) if cam else 0.0
	if want > 0 and not world.sees(cam.global_position, eye()): want = 0.0
	if glint == null:
		if want == 0: return
		glint = Models.glint(self)
	var now: float = move_toward(glint.get_meta("p", 0.0), want, dt * 6)
	glint.set_meta("p", now)
	glint.visible = now > 0.01
	if not glint.visible: return
	glint.global_position = eye() + aim() * 0.5
	glint.scale = Vector3.ONE * maxf(0.5, glint.global_position.distance_to(cam.global_position) * lerpf(0.05, 0.15, now))
	glint.set_instance_shader_parameter("power", now)

func pack_move() -> Array:
	return [global_position, velocity, crouched, grounded, jet_on, jet_fuel, prev_b, light_on, jumps]

func unpack_move(a: Array) -> void:
	global_position = a[0]
	velocity = a[1]
	if crouched != a[2]:
		crouched = a[2]
		set_height(Defs.CROUCH_H if crouched else Defs.STAND_H)
	grounded = a[3]
	jet_on = a[4]
	jet_fuel = a[5]
	prev_b = a[6]
	if a.size() > 8:   # saves from 0.2 are shorter
		light_on = a[7]
		jumps = a[8]

func pack_status() -> Array:
	return [hp, armor, weapon, weapons, ammo, medkit, keys, alive, respawn_t, snappedf(fire_t, 0.001)]

func unpack_status(a: Array) -> void:
	hp = a[0]
	armor = a[1]
	weapon = a[2]
	weapons = a[3]
	ammo = no_ammo()
	ammo.merge(a[4], true)
	medkit = a[5]
	keys = a[6]
	alive = a[7]
	respawn_t = a[8]

var torch: SpotLight3D = null
func show_torch() -> void:
	## Other players' flashlights.
	if light_on and torch == null:
		torch = Models.torch(self, false)
	if torch:
		torch.visible = light_on and alive
		torch.position = Vector3(0, height - 0.3, 0)
		torch.rotation = Vector3(pitch, yaw, 0)
