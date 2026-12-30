class_name LocalView extends Node3D
## The human at this computer: input, camera, weapon in hand, HUD.
signal wants_reload
var world
var me: Player
var cam: Camera3D
var hand: Node3D
var gun: Node3D = null
var gun_id := -1
var boot: Node3D
var hud: Hud
var yaw := 0.0
var pitch := 0.0
var want := 1
var tap := 0
var active := true          # false while a menu or the chat box has the keyboard
var offset := Vector3.ZERO  # prediction corrections are smoothed out here
var bob := 0.0
var kick := 0.0
var flash_t := 0.0
var boot_t := 0.0
var fist: MeshInstance3D
var fist_t := 0.0
var torch: SpotLight3D
var base_fov := 60.0
var zoom := 0.0
var metres := -1.0     # range finder in the scope; keeps the last reading while you aim above the target
var metres_t := 0.0    # seconds since that reading
var dark := 0.0
var told_dark := false
var fill: OmniLight3D
var swap_t := 0.0
var shake_t := 0.0
var left: MeshInstance3D
var right: MeshInstance3D
var since_shot := 9.0
var land := 0.0
var fall_v := 0.0
var step_ph := 0.0
var pf_t := 0.0
var dead_t := 0.0
var muzzle_light: OmniLight3D
var flash_mesh: MeshInstance3D
var jet_snd: AudioStreamPlayer
var script_input = null     # tests drive the player through this Callable

func setup(w, p: Player) -> void:
	world = w
	me = p
	w.view = self
	cam = Camera3D.new()
	cam.fov = Cfg.fov
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.04
	cam.far = 420
	add_child(cam)
	cam.fov = rad_to_deg(2 * atan(tan(deg_to_rad(Cfg.fov) / 2) * 9.0 / 16.0))  # setting is horizontal at 16:9
	base_fov = cam.fov
	cam.current = true
	torch = Models.torch(cam)
	torch.position = Vector3(0.12, -0.12, 0)
	torch.visible = false
	torch.light_cull_mask = 0xFFFFF & ~2   # not on our own hands
	hand = Node3D.new()
	cam.add_child(hand)
	right = CharRig.mesh("hand_r")
	left = CharRig.mesh("hand_l")
	for m in [right, left]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand.add_child(m)
	fist = CharRig.mesh("hand_l")
	fist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fist.visible = false
	fist.layers = 2
	cam.add_child(fist)
	boot = Models.weapon(0)
	boot.visible = false
	boot.scale = Vector3.ONE * 1.5
	cam.add_child(boot)
	fill = Models.light(cam, Color(0.8, 0.85, 1), 0.35, 1.6)   # keeps the weapon readable in the dark
	fill.position = Vector3(-0.3, 0.35, 0.1)
	hand.scale = Vector3.ONE * 0.8
	muzzle_light = Models.light(cam, Color(1, 0.7, 0.35), 0, 9)
	muzzle_light.position = Vector3(0.1, 0.1, -1.6)
	flash_mesh = Models.flare(cam)
	flash_mesh.visible = false
	hud = Hud.new()
	hud.view = self
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)
	if not Sfx.off:
		jet_snd = AudioStreamPlayer.new()
		jet_snd.stream = Sfx.stream("jet")
		jet_snd.volume_db = -12
		add_child(jet_snd)

func look(y: float, p: float) -> void:
	yaw = y
	pitch = p

func nudge(d: Vector3) -> void:
	offset += d

func shake(a: float) -> void:
	shake_t = maxf(shake_t, a)

func eye_pos() -> Vector3:
	return cam.global_position

func muzzle() -> Vector3:
	return gun.get_node("Muzzle").global_position if gun else cam.global_position

func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = Cfg.sens * 0.008 * lerpf(1.0, 0.3 * 3.4 / power(), zoom)
		yaw = wrapf(yaw - e.relative.x * s, -PI, PI)
		pitch = clampf(pitch - e.relative.y * s, -1.54, 1.54)
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT: tap |= Defs.B_FIRE
			MOUSE_BUTTON_RIGHT: tap |= Defs.B_ALT
			MOUSE_BUTTON_WHEEL_UP: cycle(1)
			MOUSE_BUTTON_WHEEL_DOWN: cycle(-1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_CTRL: if CROUCH != KEY_CTRL: hud.msg("On a Mac, crouch with C or Option", Color(1, 0.85, 0.5))
			KEY_SPACE: tap |= Defs.B_JUMP
			KEY_E: tap |= Defs.B_USE
			KEY_Q: tap |= Defs.B_PUNCH
			KEY_F: tap |= Defs.B_KICK
			KEY_L: tap |= Defs.B_LIGHT
			KEY_J: tap |= Defs.B_JET
			KEY_H, KEY_M: tap |= Defs.B_MED
			_:
				var n: int = 9 if e.physical_keycode == KEY_0 else e.physical_keycode - KEY_1
				if n >= 0 and n < Defs.SLOTS and n in me.weapons:
					want = n

func power() -> float:   # of the scope
	return 7.5 if me.weapon == Defs.W.RIFLE else 3.4

func cycle(d: int) -> void:
	if world.level.snipe: return
	var n := Defs.SLOTS
	for i in n:
		want = posmod(want + d, n)
		if want in me.weapons and (Defs.WEAPONS[want].use == 0 or me.ammo[Defs.WEAPONS[want].ammo] > 0):
			return

# macOS turns Ctrl + click into a right click, so with Ctrl you could not shoot while crouching.
var CROUCH := KEY_ALT if OS.get_name() == "macOS" else KEY_CTRL

func make_cmd() -> Array:
	if script_input:
		return script_input.call()
	var m := Vector2.ZERO
	var b := 0
	if active:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): m.y -= 1
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): m.y += 1
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): m.x -= 1
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): m.x += 1
		if Input.is_physical_key_pressed(KEY_SPACE): b |= Defs.B_JUMP
		if Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(CROUCH): b |= Defs.B_CROUCH
		if Input.is_physical_key_pressed(KEY_SHIFT): b |= Defs.B_WALK
		if Input.is_physical_key_pressed(KEY_E): b |= Defs.B_USE
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): b |= Defs.B_FIRE
		if me.f.scope and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): b |= Defs.B_ZOOM
		b |= tap   # quick taps between two ticks still register
		if not me.alive and tap & (Defs.B_FIRE | Defs.B_JUMP) and world.mode == "solo" and dead_t > 1.0:
			wants_reload.emit()
	tap = 0
	return [0, m.x, m.y, yaw, pitch, b, want, world.time]

func predict_fire(c: Array, dt: float) -> void:
	## Clients play their own shots immediately instead of waiting for the server.
	pf_t = maxf(0, pf_t - dt)
	var w: Dictionary = Defs.WEAPONS[me.weapon]
	if c[5] & Defs.B_KICK and me.kick_t <= 0:
		me.kick_t = 0.5
		boot_t = 0.35
	if c[5] & Defs.B_PUNCH and me.punch_t <= 0:
		me.punch_t = 0.3
		fired(Defs.W.FIST)
	if c[5] & Defs.B_FIRE and w.auto and pf_t <= 0 and want == me.weapon and (w.use == 0 or me.ammo[w.ammo] > 0):
		pf_t = w.rate
		fired(me.weapon)

func fired(wi: int) -> void:
	if wi != 7 or world.fx.torch_n % 3 == 0: Sfx.ui(Defs.WEAPONS[wi].snd, -3)
	if wi == 0:
		boot_t = 0.35
		return
	if wi == Defs.W.FIST:
		fist_t = 0.26
		return
	kick = [0, 0.5, 1.3, 0.35, 1.5, 0.8, 0.6, 0.12, 1.0, 1.9, 0.0, 1.7][wi]
	since_shot = 0.0
	if wi in [1, 3]: world.fx.casing(cam.global_transform * Vector3(0.17, -0.13, -0.5), cam.global_transform.basis.x * 2.2 + Vector3.UP * 1.8 + me.velocity)
	if wi in [1, 2, 3, 4, 8, 9, 11]:
		flash_t = 0.05
		shake_t = maxf(shake_t, {1: 0.03, 2: 0.22, 3: 0.05, 4: 0.3, 8: 0.15, 9: 0.35, 11: 0.3}[wi])

func on_event(type: String, a: Array) -> void:
	match type:
		"fire":
			if a[0] == me.pid and (world.server or not Defs.WEAPONS[a[1]].auto):
				fired(a[1])
		"empty":
			if a[0] == me.pid:
				Sfx.ui("click")
				for i in [3, 2, 8, 7, 1, 9, 4, 0]:
					if i in me.weapons and i != me.weapon and (i == 0 or me.ammo[Defs.WEAPONS[i].ammo] > 0):
						want = i
						break
		"spawn":
			if a[0] == me.pid:
				want = Defs.W.RIFLE if world.level.snipe else 1
				dead_t = 0
				offset = Vector3.ZERO
		"hurt":
			if a[0] == me.pid:
				hud.hurt(a[1], a[2])
				shake(minf(0.5, a[1] / 60.0))
				Sfx.ui("pain", -6)
				if me.hp < 30 and me.hp > 0 and randf() < 0.3: hud.quip(Defs.QUIPS.hurt.pick_random())
		"hitmark":
			if a[0] == me.pid:
				hud.hit_t = 0.12
		"pick":
			if a[0] == me.pid:
				var k: Dictionary = Defs.PICKUPS[a[1]]
				hud.msg(k.label, k.col)
				hud.pick_t = 0.25
				Sfx.ui("key" if k.has("key") else ("weapon" if k.has("weapon") else "pickup"), -5)
				if k.has("weapon"):
					if not k.weapon in [5, 6] and (k.weapon > want or want == 0): want = k.weapon
					if a[1].begins_with("w_") and randf() < 0.5: hud.quip(Defs.QUIPS.weapon.pick_random())
		"tell":
			if a[0] == me.pid: hud.msg(a[1], Color(1, 0.5, 0.2))
		"msg":
			hud.msg(a[0], Color(0.8, 0.85, 1))
		"chat":
			hud.msg("%s: %s" % [a[1], a[2]], Color(1, 0.95, 0.5), 9.0)
			Sfx.ui("click", -6)
		"quip":
			if a[0] == me.pid: hud.quip(a[1])
		"secret":
			if a[0] == me.pid:
				hud.big("SECRET FOUND", Color(0.3, 1, 0.8))
				Sfx.ui("secret")
				hud.quip(Defs.QUIPS.secret.pick_random())
		"bosswake":
			hud.big(Defs.MONSTERS[a[0]].label, Color(1, 0.4, 0.1))
			hud.quip(Defs.QUIPS["boss" if a[0] == "foreman" else "landlord"][0])
		"bossdead":
			hud.big("FOREMAN FIRED" if a[0] == "foreman" else "LANDLORD EVICTED", Color(0.4, 1, 0.4), 5)
			if a[0] == "landlord": hud.quip(Defs.QUIPS.evicted[0])
		"bossphase":
			hud.big("RENT IS DUE" if a[0] == 2 else "FINAL NOTICE", Color(1, 0.25, 0.1))
			Sfx.ui("growl", 2)
		"warp":
			if a[0] == me.pid:
				look(a[2], 0)
				offset = Vector3.ZERO
				hud.fade = 1.0
		"die":
			var v = world.players.get(a[0])
			var k = world.players.get(a[1])
			var how: String = Defs.HOW.get(a[2], a[2])
			if world.mode == "arena" and v:
				var alone: String = how if " " in how and a[2] != "pipe" and a[2] != "mine" else "defeated themselves"
				hud.feed("%s  [%s]  %s" % [k.pname, how, v.pname] if k else "%s %s" % [v.pname, alone], k.color if k else v.color)
				hud.scorer = a[1]
				if v == me: hud.killer = "%s got you: %s" % [k.pname, how] if k else "You " + alone.replace("themselves", "yourself").replace("was ", "were ")
			elif v == me: hud.killer = ""
			if a[1] == me.pid:
				Sfx.ui("frag", -4)
				cheer(a[2], v.pname if v else "", a[3], a[4])
		"score":
			hud.score_t = 6.0
		"down":
			if a[0] == me.pid: cheer(a[2], a[1], a[3], 0)
		"fighter":
			if a[0] == me.pid:
				if a[2]: hud.roll(a[1])
				else: hud.msg("You are now " + me.f.name, Color(1, 0.85, 0.5))
		"drown":
			if a[0] == me.pid:
				hud.hurt_t = maxf(hud.hurt_t, 0.3)
				hud.hurt_a = INF
				Sfx.ui("drink", -9, 0.2)
		"over":
			var k = world.players.get(a[0])
			if k: hud.big("%s WINS" % k.pname.to_upper(), k.color, 7)
		"newround":
			hud.big("NEW ROUND", Color.WHITE)

func cheer(how: String, who: String, multi: int, streak: int) -> void:
	var line: String = Defs.GREETS.get(how, ["GOT THEM"]).pick_random()
	if multi > 1: line = Defs.MULTI[mini(multi, 5)]
	elif Defs.STREAKS.has(streak): line = "%s: %d IN A ROW" % [Defs.STREAKS[streak], streak]
	hud.greet(line, who)

func _process(dt: float) -> void:
	if me == null:
		return
	# Position between physics ticks so the camera is smooth at any frame rate.
	var ahead := Engine.get_physics_interpolation_fraction() * Defs.TICK - Defs.TICK
	offset = offset.lerp(Vector3.ZERO, 1 - exp(-12 * dt))
	me.step_smooth = lerpf(me.step_smooth, 0, 1 - exp(-14 * dt))
	var spd := Vector2(me.velocity.x, me.velocity.z).length() if me.grounded and me.alive else 0.0
	bob += dt * spd * 1.25
	if me.grounded and fall_v < -7:
		land = minf(0.25, -fall_v * 0.014)
		if not me.crouched: Sfx.ui("land", -6)
	fall_v = me.velocity.y if not me.grounded else 0.0
	land = lerpf(land, 0, 1 - exp(-9 * dt))
	step_ph += spd * dt
	if step_ph > 3.1:
		step_ph = 0
		if not me.crouched: Sfx.ui("step%d" % (randi() % 4), -19, 0.12)   # softer than everybody else's
	var eye := me.eye() + me.velocity * ahead + offset + Vector3.UP * (me.step_smooth - land + sin(bob * 2) * 0.025 * minf(1, spd / 6))
	if not me.alive:
		dead_t += dt
		eye = me.global_position + Vector3.UP * maxf(0.3, 1.5 - dead_t * 3)
	cam.global_position = eye
	shake_t = maxf(0, shake_t - dt * 1.6)
	var sh := shake_t * shake_t * 0.12
	var side := (Basis(Vector3.UP, -yaw) * me.velocity).x
	cam.rotation = Vector3(pitch + kick * 0.012 + randf_range(-sh, sh), yaw + randf_range(-sh, sh), -side * 0.0025 + (0.6 * minf(1, dead_t * 2) if not me.alive else 0.0))
	# Weapon
	if gun_id != me.weapon:
		if gun: gun.queue_free()
		gun_id = me.weapon
		gun = Models.weapon(gun_id) if gun_id != 0 else null
		swap_t = 1.0
		if gun:
			hand.add_child(gun)
			own_layer(hand)
			for g in gun.find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	swap_t = move_toward(swap_t, 0, dt * 5)
	kick = lerpf(kick, 0, 1 - exp(-11 * dt))
	var sway := Vector3(sin(bob) * 0.012, -absf(cos(bob)) * 0.012, 0) * minf(1, spd / 6)
	hand.position = Vector3(0.2, -0.24, -0.52) + sway + Vector3(0, -swap_t * 0.3 - land * 0.25, kick * 0.07)
	hand.rotation = Vector3(kick * 0.13 - swap_t * 0.6, 0.035, 0)
	look_around(dt)
	hand.visible = me.alive and zoom < 0.5
	animate_gun(dt)
	flash_t -= dt
	flash_mesh.visible = flash_t > 0 and gun != null and zoom < 0.5
	muzzle_light.light_energy = 2.5 if flash_t > 0 else 0.0
	if flash_mesh.visible:
		flash_mesh.global_position = muzzle()
		flash_mesh.scale = Vector3.ONE * randf_range(0.8, 1.3)
		flash_mesh.set_instance_shader_parameter("turn", randf() * TAU)
	boot_t = maxf(0, boot_t - dt)
	boot.visible = boot_t > 0
	if boot.visible:
		var k := sin((1 - boot_t / 0.35) * PI)
		boot.position = Vector3(-0.08, -0.62 + k * 0.38, -0.35 - k * 0.55)
		boot.rotation.x = 0.35 + k * 0.5
	fist_t = maxf(0, fist_t - dt)
	fist.visible = fist_t > 0 and me.alive
	if fist.visible:
		var k := sin((1 - fist_t / 0.26) * PI)
		fist.position = Vector3(-0.3 + k * 0.24, -0.34 + k * 0.2, -0.3 - k * 0.42)
		fist.rotation = Vector3(0.5 + k * 0.5, -0.5 + k * 0.2, -0.5)
	if jet_snd and jet_snd.playing != me.jet_on:
		jet_snd.playing = me.jet_on
	hud.queue_redraw()

## Where the supporting hand sits on each weapon; weapons not listed are held one-handed.
const LEFT := {2: Vector3(0, 0.045, -0.36), 3: Vector3(0, 0.035, -0.13), 4: Vector3(0.0, 0.0, -0.215), 7: Vector3(0, -0.03, -0.2), 8: Vector3(0, 0.035, -0.27), 9: Vector3(0, 0.03, -0.32), 11: Vector3(0, 0.02, -0.3)}

func own_layer(n: Node) -> void:
	for c in n.get_children(): own_layer(c)
	if n is VisualInstance3D and not n is Light3D: n.layers = 2

func look_around(dt: float) -> void:
	## Scope zoom, flashlight, and eyes in rooms without light.
	var z := 1.0 if me.zoomed and me.alive else 0.0
	zoom = move_toward(zoom, z, dt * 7)
	cam.fov = lerpf(base_fov, base_fov / power(), smoothstep(0.0, 1.0, zoom))
	metres_t += dt
	if zoom > 0.6:
		var m: float = world.gauge(cam.global_position, -cam.global_transform.basis.z, me)
		if m >= 0:
			metres = m
			metres_t = 0.0
		elif metres_t > 5: metres = -1.0
	else: metres = -1.0
	torch.visible = me.light_on and me.alive
	var s: Dictionary = world.level.sec_at(cam.global_position)
	var black: bool = world.black or not s.is_empty() and s.dark and not world.powered or world.black
	if black and not told_dark:
		told_dark = true
		if not me.light_on: hud.big("PRESS L FOR FLASHLIGHT", Color(1, 0.9, 0.6), 4)
		if world.mode == "solo": hud.quip(Defs.QUIPS.dark[0])
	var was := dark
	dark = move_toward(dark, 1.0 if black else 0.0, dt * 1.6)
	if dark != was and world.env:
		var e: Environment = world.env.environment
		e.ambient_light_energy = lerpf(world.level.ambient, 0.012, dark)
		e.fog_light_energy = lerpf(1.0, 0.02, dark)
		e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if dark > 0.5 else Environment.REFLECTION_SOURCE_SKY
		if world.black or e.background_energy_multiplier < 1: e.background_energy_multiplier = lerpf(1.0, 0.08, dark)
		fill.light_energy = lerpf(0.35, 0.06, dark)

func animate_gun(dt: float) -> void:
	since_shot += dt
	left.visible = LEFT.has(gun_id)
	right.position = Vector3(0.03, -0.035, 0.03) if gun_id in [5, 6] else Vector3.ZERO
	if gun == null:
		return
	var grab: Vector3 = LEFT.get(gun_id, Vector3.ZERO)
	match gun_id:
		1:   # slide snaps back and returns
			gun.get_node("Slide").position.z = 0.045 * clampf(1.0 - since_shot / 0.11, 0, 1)
		2:   # rack the pump after the recoil settles
			var k := clampf((since_shot - 0.26) / 0.42, 0, 1)
			var z := sin(k * PI) * 0.11
			gun.get_node("Pump").position.z = z
			grab.z += z
			hand.rotation.z = -sin(k * PI) * 0.09
			hand.rotation.x += sin(k * PI) * 0.06
			if since_shot - dt < 0.4 and since_shot >= 0.4:
				Sfx.ui("click", -4)
				for i in 1: world.fx.casing(cam.global_transform * Vector3(0.17, -0.13, -0.45), cam.global_transform.basis.x * 1.8 + Vector3.UP * 1.6 + me.velocity, true)
		3:
			gun.get_node("Spin").rotation.z += dt * (34.0 if since_shot < 0.15 else maxf(0.6, 34.0 * exp(-since_shot * 3)))
	if gun_id != 2: hand.rotation.z = 0.0
	left.position = grab
