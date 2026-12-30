class_name Hud extends Control
var view: LocalView
var font: Font
var lines: Array = []     # [text, color, seconds left]
var kills: Array = []
var quip_s := ""
var quip_t := 0.0
var big_s := ""
var big_c := Color.WHITE
var big_t := 0.0
var hurt_t := 0.0
var hurt_a := 0.0
var hit_t := 0.0
var pick_t := 0.0
var hp_show := 100.0
var fade := 0.0
var greet_s := ""
var greet_sub := ""
var greet_t := 0.0
var score_t := 0.0          # standings stay up this long after somebody goes down
var scorer := 0
var killer := ""
var roll_t := 0.0
var roll_to := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	font = heavy()

static func heavy() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Impact", "Haettenschweiler", "Anton", "Arial Black", "DejaVu Sans Condensed"])
	return f

func msg(s: String, c: Color, t := 4.0) -> void:
	lines.append([s, c, t])
	if lines.size() > 6: lines.pop_front()

func feed(s: String, c: Color) -> void:
	kills.append([s, c, 5.0])
	if kills.size() > 5: kills.pop_front()

func quip(s: String) -> void:
	quip_s = s
	quip_t = 3.2

func big(s: String, c: Color, t := 2.8) -> void:
	big_s = s
	big_c = c
	big_t = t

func greet(s: String, sub: String) -> void:
	greet_s = s
	greet_sub = sub
	greet_t = 1.9

func roll(cls: int) -> void:
	roll_to = cls
	roll_t = 3.0

func hurt(n: int, from: Vector3) -> void:
	hurt_t = clampf(hurt_t + n / 40.0, 0.25, 1.0)
	var to := from - view.me.global_position
	hurt_a = INF if to.length() < 0.5 else atan2(-to.x, -to.z)

func _process(dt: float) -> void:
	if is_instance_valid(view.me):
		var boss = view.world.boss()
		Sfx.play_music("landlord" if boss and boss.awake and boss.alive else "mix")
	for l in [lines, kills]:
		for e in l: e[2] -= dt
	lines = lines.filter(func(e): return e[2] > 0)
	kills = kills.filter(func(e): return e[2] > 0)
	quip_t -= dt
	big_t -= dt
	hurt_t = maxf(0, hurt_t - dt * 1.6)
	hit_t -= dt
	greet_t -= dt
	score_t -= dt
	roll_t -= dt
	pick_t = maxf(0, pick_t - dt)
	fade = maxf(0, fade - dt * 0.9)

func txt(s: String, p: Vector2, sz: int, c: Color, align := 0) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	p.x -= [0.0, w / 2, w][align]
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, maxi(4, sz / 6), Color(0, 0, 0, c.a * 0.85))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func plate(x: float, w: float, label: String) -> void:
	var y := size.y - 92
	draw_colored_polygon(PackedVector2Array([Vector2(x + 12, y), Vector2(x + w, y), Vector2(x + w - 12, y + 76), Vector2(x, y + 76)]), Color(0.03, 0.03, 0.05, 0.72))
	draw_line(Vector2(x + 12, y), Vector2(x + w, y), Color(0.85, 0.12, 0.08), 3)
	txt(label, Vector2(x + 20, y + 20), 14, Color(0.75, 0.7, 0.65))

func _draw() -> void:
	if not is_instance_valid(view.me):   # the level is being swapped out
		return
	var me := view.me
	var c := size / 2
	if me.in_water and view.world.level.water_at(view.eye_pos()):
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.3, 0.2, 0.45))
	if hurt_t > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0, 0, hurt_t * 0.3))
		if hurt_a != INF:
			var a := hurt_a - view.yaw
			draw_arc(c, 120, -PI / 2 - a - 0.45, -PI / 2 - a + 0.45, 14, Color(1, 0.1, 0.05, hurt_t), 9)
	if pick_t > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.9, 0.5, pick_t * 0.3))
	if view.zoom > 0.6:
		var rad := size.y * 0.45
		draw_arc(c, rad + size.x * 0.5, 0, TAU, 72, Color(0, 0, 0, 1), size.x)
		draw_arc(c, rad, 0, TAU, 72, Color(0.12, 0.13, 0.14), 10, true)
		draw_line(c - Vector2(rad, 0), c - Vector2(16, 0), Color(0, 0, 0, 0.9), 2)
		draw_line(c + Vector2(16, 0), c + Vector2(rad, 0), Color(0, 0, 0, 0.9), 2)
		draw_line(c + Vector2(0, 16), c + Vector2(0, rad), Color(0, 0, 0, 0.9), 2)
		if me.weapon == Defs.W.RIFLE:   # where the bullet is after so many metres
			for m in range(20, 201, 20):
				var y := size.y / 2 * Defs.drop(m) / m / tan(deg_to_rad(view.cam.fov) / 2)
				if y > rad - 20: break
				var half := 14 if m % 40 == 0 else 7
				draw_line(c + Vector2(-half, y), c + Vector2(half, y), Color(0, 0, 0, 0.9), 2)
				if m % 40 == 0: txt(str(m), c + Vector2(22, y + 6), 16, Color(1, 0.95, 0.85))
		if view.metres >= 0:
			txt("%d m" % roundi(view.metres), c + Vector2(-70, -26), 26, Color(1, 0.35, 0.2, 1.0 if view.metres_t < 0.1 else 0.55), 2)
		else: txt("-- m", c + Vector2(-70, -26), 26, Color(1, 0.35, 0.2, 0.55), 2)
		draw_circle(c, 2.5, Color(1, 0.1, 0.05))
	# Crosshair
	elif me.alive:
		var gap := 7 + view.kick * 12
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * gap, c + d * (gap + 8), Color(0, 0, 0, 0.6), 4)
			draw_line(c + d * gap, c + d * (gap + 8), Color(0.5, 1, 0.6, 0.95), 2)
	if me.alive:
		if hit_t > 0:
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(c + d * 9, c + d * 18, Color(1, 0.25, 0.15), 3)
	# Status
	hp_show = lerpf(hp_show, me.hp, 0.25)
	var y := size.y - 28
	plate(24, 170, "HEALTH")
	txt(str(roundi(hp_show)), Vector2(46, y), 48, Color(1, 0.2, 0.15) if me.hp < me.f.hp * 0.3 else (Color(0.4, 1, 0.9) if me.hp > me.f.hp else Color.WHITE))
	plate(206, 150, "ARMOR")
	txt(str(me.armor), Vector2(228, y), 48, Color(0.55, 0.75, 1))
	var w: Dictionary = Defs.WEAPONS[me.weapon]
	plate(size.x - 376, 352, w.name)
	txt(str(me.ammo.get(w.ammo, 0)) if w.use > 0 else "--", Vector2(size.x - 46, y), 48, Color(1, 0.85, 0.4), 2)
	if view.world.level.snipe: txt("HOLD RIGHT MOUSE", Vector2(size.x - 352, y - 4), 20, Color(0.7, 0.7, 0.7))
	else: for i in Defs.SLOTS:
		var own := i in me.weapons
		txt(str((i + 1) % 10), Vector2(size.x - 352 + i * 22, y - 4), 22, Color(1, 0.3, 0.15) if i == me.weapon else (Color(0.85, 0.85, 0.85) if own else Color(0.35, 0.35, 0.35, 0.6)))
	var x := 372.0
	if me.medkit > 0:
		plate(x, 110, "MEDIC [H]")
		txt(str(me.medkit), Vector2(x + 22, y), 36, Color(1, 0.6, 0.6))
		x += 122
	if me.jet_fuel > 0:
		plate(x, 110, "JET [J]")
		txt(str(int(me.jet_fuel)), Vector2(x + 22, y), 36, Color(1, 0.8, 0.3) if me.jet_on else Color(0.7, 0.6, 0.4))
		x += 122
	if me.light_on:
		plate(x, 96, "LIGHT [L]")
		txt("ON", Vector2(x + 22, y), 36, Color(1, 0.95, 0.7))
		x += 108
	for k in me.keys:
		var kc: Color = Defs.PICKUPS[k + "_key"].col
		draw_rect(Rect2(x + 6, size.y - 74, 44, 28), kc)
		draw_rect(Rect2(x + 12, size.y - 68, 10, 10), Color.WHITE)
		x += 56
	# Messages
	for i in lines.size():
		var l: Array = lines[i]
		txt(l[0], Vector2(28, 40 + i * 28), 22, Color(l[1], minf(1, l[2])))
	var standings := corner() if view.world.mode == "arena" else 40.0
	for i in kills.size():
		var l: Array = kills[i]
		txt(l[0], Vector2(size.x - 28, (standings if view.world.mode == "arena" else 40.0) + i * 26), 20, Color(l[1].lightened(0.3), minf(1, l[2])), 2)
	if greet_t > 0 and me.alive:
		var a := minf(1, greet_t * 2)
		txt(greet_s, Vector2(c.x, c.y + 118), int(38 + 26 * maxf(0, greet_t - 1.72) / 0.18), Color(1, 0.62, 0.15, a), 1)
		txt(greet_sub, Vector2(c.x, c.y + 146), 20, Color(1, 0.95, 0.85, a * 0.9), 1)
	if me.alive and me.in_water and view.world.level.water_at(view.eye_pos()):
		txt("NO AIR   -1 HEALTH PER SECOND", Vector2(c.x, size.y - 168), 24, Color(0.6, 0.95, 1, 0.7 + 0.3 * sin(view.world.time * 6)), 1)
	chaos(c)
	if roll_t > 0: dice(c)
	if quip_t > 0:
		txt("\"%s\"" % quip_s, Vector2(c.x, size.y - 130), 28, Color(1, 0.92, 0.75, minf(1, quip_t)), 1)
	if big_t > 0:
		txt(big_s, Vector2(c.x, size.y * 0.27), 72, Color(big_c, minf(1, big_t)), 1)
	var boss = view.world.boss()
	if boss and boss.awake and boss.alive:
		var full: float = boss.d.hp * Defs.SKILLS[view.world.skill].hp
		draw_rect(Rect2(c.x - 302, 26, 604, 24), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(c.x - 300, 28, 600 * boss.hp / full, 20), Color(0.9, 0.25, 0.05))
		txt(boss.d.label, Vector2(c.x, 47), 20, Color.WHITE, 1)
	if not me.alive:
		var s := "PRESS FIRE TO GET BACK IN" if view.world.mode == "arena" else "PRESS FIRE TO LOAD LAST SAVE"
		txt("KNOCKED OUT", Vector2(c.x, c.y - 30), 80, Color(0.9, 0.08, 0.05), 1)
		txt(s, Vector2(c.x, c.y + 20), 26, Color.WHITE, 1)
		if killer: txt(killer, Vector2(c.x, c.y - 118), 26, Color(1, 0.8, 0.6), 1)
	if view.world.mode == "arena" and (Input.is_physical_key_pressed(KEY_TAB) or not me.alive or big_t > 3):
		scores(c)
	if fade > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, minf(1, fade * 1.6)))
	# Frames per second: small and faint, there for those who look for it
	draw_string(font, Vector2(c.x - 40, 15), "%d FPS" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(1, 1, 1, 0.38))

func ranking() -> Array:
	var ps: Array = view.world.players.values()
	ps.sort_custom(func(a, b): return a.frags > b.frags or a.frags == b.frags and (a.deaths < b.deaths or a.deaths == b.deaths and a.pid > b.pid))
	return ps

func corner() -> float:
	## Upper right: your place at all times, and the standings after every elimination. Returns where the kill feed goes.
	var ps := ranking()
	var me := view.me
	var goal: int = view.world.frag_limit
	var x := size.x - 28
	var at := ps.find(me)
	var open := score_t > 0
	var rows: Array = range(ps.size()).filter(func(i): return i < 4 or i == at) if open else [at]
	var hgt := 34.0 + rows.size() * 26
	draw_rect(Rect2(x - 262, 20, 270, hgt), Color(0.02, 0.02, 0.04, 0.72))
	draw_rect(Rect2(x - 262, 20, 270, 3), Color(0.85, 0.12, 0.08))
	txt("FIRST TO %d" % goal, Vector2(x - 250, 44), 17, Color(0.75, 0.7, 0.65))
	if ps.size() > 1:
		var rival: Player = ps[1] if at == 0 else ps[0]
		var gap: int = me.frags - rival.frags
		txt("LEVEL" if gap == 0 else ("+%d" % gap if gap > 0 else "%d" % gap), Vector2(x - 4, 44), 17, Color(0.5, 1, 0.5) if gap > 0 else (Color(1, 0.45, 0.35) if gap < 0 else Color.WHITE), 2)
	for n in rows.size():
		var p: Player = ps[rows[n]]
		var y := 70.0 + n * 26
		if p == me: draw_rect(Rect2(x - 262, y - 20, 270, 25), Color(1, 1, 1, 0.1))
		if p.pid == scorer and open: draw_rect(Rect2(x - 262, y - 20, 270, 25), Color(1, 0.55, 0.1, 0.35 * minf(1, score_t / 3.0)))
		txt("%d" % (rows[n] + 1), Vector2(x - 250, y), 20, Color(0.75, 0.7, 0.65))
		txt(p.pname, Vector2(x - 224, y), 20, p.color.lightened(0.45))
		txt(str(p.frags), Vector2(x - 4, y), 21, Color.WHITE, 2)
	return 20 + hgt + 28

func chaos(c: Vector2) -> void:
	var q: Chaos = view.world.chaos
	if q == null or q.kind == "": return
	var k: Dictionary = Chaos.KINDS[q.kind]
	var y := 40.0
	if not q.live():
		txt("%s IN %d" % [k.title, ceili(Chaos.LEAD - q.age)], Vector2(c.x, y + 6), 40, Color(k.col, 0.6 + 0.4 * sin(q.age * 14)), 1)
	else:
		txt(k.title, Vector2(c.x, y), 28, k.col, 1)
		draw_rect(Rect2(c.x - 110, y + 10, 220, 5), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(c.x - 110, y + 10, 220 * clampf(q.left / k.secs, 0, 1), 5), k.col)
	txt(k.hint, Vector2(c.x, y + 38), 19, Color(1, 1, 1, 0.85), 1)

func dice(c: Vector2) -> void:
	## A tumbling die, then the name it landed on.
	var spin := maxf(0, roll_t - 2.0)
	var n := roll_to + 1 if spin <= 0 else 1 + int(roll_t * 14) % 6
	var at := Vector2(c.x, size.y * 0.42 - absf(sin(spin * 9)) * 50 * spin)
	var a := minf(1, roll_t * 2)
	draw_set_transform(at, spin * 9.0 + 0.12, Vector2.ONE)
	draw_rect(Rect2(-34, -34, 68, 68), Color(0.93, 0.9, 0.84, a))
	draw_rect(Rect2(-34, -34, 68, 68), Color(0.35, 0.05, 0.03, a), false, 5)
	for p in [[], [[0, 0]], [[-1, -1], [1, 1]], [[-1, -1], [0, 0], [1, 1]], [[-1, -1], [1, -1], [-1, 1], [1, 1]], [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 0]], [[-1, -1], [1, -1], [-1, 1], [1, 1], [-1, 0], [1, 0]]][n]:
		draw_circle(Vector2(p[0], p[1]) * 18, 7, Color(0.75, 0.06, 0.04, a))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var f: Dictionary = Defs.FIGHTERS[roll_to if spin <= 0 else int(roll_t * 14) % Defs.FIGHTERS.size()]
	txt(f.name.to_upper(), Vector2(c.x, size.y * 0.42 + 84), 42, Color(1, 0.85, 0.5, a), 1)
	if spin <= 0: txt(f.role, Vector2(c.x, size.y * 0.42 + 110), 20, Color(1, 1, 1, a), 1)

func scores(c: Vector2) -> void:
	var ps := ranking()
	var top := c.y + 50
	draw_rect(Rect2(c.x - 240, top, 480, 44 + ps.size() * 28), Color(0.02, 0.02, 0.04, 0.8))
	txt("FIRST TO %d" % view.world.frag_limit, Vector2(c.x - 220, top + 28), 20, Color(0.8, 0.7, 0.6))
	txt("FRAGS   DEATHS", Vector2(c.x + 220, top + 28), 20, Color(0.8, 0.7, 0.6), 2)
	for i in ps.size():
		var p: Player = ps[i]
		var yy := top + 58 + i * 28
		txt(p.pname, Vector2(c.x - 220, yy), 22, p.color.lightened(0.6 if p == view.me else 0.2))
		txt(str(p.frags), Vector2(c.x + 110, yy), 22, Color.WHITE, 2)
		txt(str(p.deaths), Vector2(c.x + 200, yy), 22, Color(0.7, 0.7, 0.7), 2)
