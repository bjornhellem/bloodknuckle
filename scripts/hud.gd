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

func hurt(n: int, from: Vector3) -> void:
	hurt_t = clampf(hurt_t + n / 40.0, 0.25, 1.0)
	var to := from - view.me.global_position
	hurt_a = INF if to.length() < 0.5 else atan2(-to.x, -to.z)

func _process(dt: float) -> void:
	for l in [lines, kills]:
		for e in l: e[2] -= dt
	lines = lines.filter(func(e): return e[2] > 0)
	kills = kills.filter(func(e): return e[2] > 0)
	quip_t -= dt
	big_t -= dt
	hurt_t = maxf(0, hurt_t - dt * 1.6)
	hit_t -= dt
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
		for i in range(1, 6): draw_line(c + Vector2(-9, i * rad / 6), c + Vector2(9, i * rad / 6), Color(0, 0, 0, 0.9), 2)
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
	for i in Defs.SLOTS:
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
	for i in kills.size():
		var l: Array = kills[i]
		txt(l[0], Vector2(size.x - 28, 40 + i * 26), 20, Color(l[1].lightened(0.3), minf(1, l[2])), 2)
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
	if view.world.mode == "arena" and (Input.is_physical_key_pressed(KEY_TAB) or not me.alive or big_t > 3):
		scores(c)
	if fade > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, minf(1, fade * 1.6)))
	if Cfg.args.has("fps"):
		txt("%d fps" % Engine.get_frames_per_second(), Vector2(c.x, 24), 18, Color.WHITE, 1)

func scores(c: Vector2) -> void:
	var ps: Array = view.world.players.values()
	ps.sort_custom(func(a, b): return a.frags > b.frags)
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
