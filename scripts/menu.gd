class_name Menu extends Control
## All menus. Emits `pick` with an action name and a value; Main decides what to do.
signal pick(what: String, value)
var box: VBoxContainer
var title: Label
var note: Label
var in_game := false
var can_save := false
var arena := false
var chapter := ""
var host := false
var snipe := false
var busy := false
var hero := ""
var stage: SubViewportContainer = null   # turning 3D model on the fighter screen
var model: Node3D = null
var updater: Updater = null
var fist: Fist = null   # only on the front page

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var th := Theme.new()
	th.default_font = Hud.heavy()
	th.default_font_size = 26
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		var b := StyleBoxFlat.new()
		b.bg_color = {normal=Color(0.05, 0.05, 0.07, 0.85), hover=Color(0.6, 0.06, 0.04, 0.95), pressed=Color(0.85, 0.15, 0.05), focus=Color(0, 0, 0, 0), disabled=Color(0.05, 0.05, 0.05, 0.5)}[s]
		b.border_color = Color(0.85, 0.12, 0.08)
		b.border_width_left = 4 if s != "focus" else 0
		b.skew = Vector2(0.12, 0)
		b.set_content_margin_all(9)
		b.content_margin_left = 24
		b.content_margin_right = 24
		th.set_stylebox(s, "Button", b)
		if s in ["normal", "focus"]: th.set_stylebox(s, "LineEdit", b)
	theme = th
	var bg := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type canvas_item;
uniform float dim = 1.0;
float n(vec2 p){ return fract(sin(dot(p,vec2(12.98,78.23)))*43758.5); }
float s(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(n(i),n(i+vec2(1,0)),f.x),mix(n(i+vec2(0,1)),n(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 u=UV; float q=0.0,a=0.5; vec2 p=u*vec2(5,3)+vec2(0,TIME*0.12);
	for(int i=0;i<5;i++){ q+=a*s(p); p=p*2.1+vec2(TIME*0.03,3.0); a*=0.5; }
	vec3 c=mix(vec3(0.015,0.01,0.02),vec3(0.55,0.04,0.02),smoothstep(0.35,0.95,q*(0.35+u.y)));
	c+=vec3(1.0,0.4,0.1)*pow(max(q*u.y-0.35,0.0),2.0)*4.0;
	COLOR=vec4(c,dim);
}"""
	bg.material = m
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.set_meta("bg", true)
	title = Label.new()
	title.position = Vector2(110, 60)
	title.add_theme_font_size_override("font_size", 120)
	title.add_theme_color_override("font_color", Color(0.92, 0.1, 0.06))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 20)
	add_child(title)
	box = VBoxContainer.new()
	box.position = Vector2(120, 240)
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	fist = Fist.new()
	add_child(fist)
	move_child(fist, 1)   # behind the title and the buttons
	fist.anchor_left = 0.45
	fist.anchor_right = 1.0
	fist.anchor_bottom = 1.0
	note = Label.new()
	note.add_theme_font_size_override("font_size", 20)
	note.add_theme_color_override("font_color", Color(1, 0.8, 0.5))
	add_child(note)
	note.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	note.offset_left = 120
	note.offset_top = -70
	note.offset_bottom = -30

func clear(t: String) -> void:
	title.text = t
	title.add_theme_font_size_override("font_size", 120)
	note.text = ""
	busy = false
	fist.visible = false
	if stage:
		stage.queue_free()
		stage = null
		model = null
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	(get_child(0).material as ShaderMaterial).set_shader_parameter("dim", 0.72 if in_game else 1.0)

func say(s: String) -> void:
	note.text = s

func button(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func(): Sfx.ui("click"); f.call())
	box.add_child(b)
	return b

func text(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.85, 0.82, 0.78))
	box.add_child(l)

func slider(t: String, key: String, lo: float, hi: float, step: float) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.custom_minimum_size.x = 330
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Cfg.get(key)
	s.custom_minimum_size = Vector2(230, 34)
	var show := func(v): l.text = "%s: %s" % [t, str(int(v)) if step >= 1 else str(snappedf(v, step))]
	show.call(s.value)
	s.value_changed.connect(func(v):
		Cfg.set(key, int(v) if typeof(Cfg.get(key)) == TYPE_INT else v)
		show.call(v)
		pick.emit("setting", key))
	h.add_child(l)
	h.add_child(s)
	box.add_child(h)

func toggle(t: String, key: String) -> void:
	var b := button("", func(): pass)
	var show := func(): b.text = "%s: %s" % [t, "ON" if Cfg.get(key) else "OFF"]
	show.call()
	b.pressed.connect(func(): Cfg.set(key, not Cfg.get(key)); show.call(); pick.emit("setting", key))

func choice(t: String, key: String, values: Array, names: Array) -> void:
	## A button that steps through a list.
	var b := button("", func(): pass)
	var show := func(): b.text = "%s: %s" % [t, names[maxi(0, values.find(Cfg.get(key)))]]
	show.call()
	b.pressed.connect(func(): Cfg.set(key, values[(values.find(Cfg.get(key)) + 1) % values.size()]); show.call(); pick.emit("setting", key))

func field(value: String, hint: String, f: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = hint
	e.max_length = 60
	e.text_changed.connect(f)
	box.add_child(e)
	return e

func main() -> void:
	clear(Defs.TITLE)
	if in_game:
		title.text = "PAUSED"
		button("RESUME", func(): pick.emit("resume", null))
		if can_save:
			button("SAVE GAME", saves.bind(true))
			button("LOAD GAME", saves.bind(false))
		if chapter:
			button("THE STORY SO FAR", story.bind(chapter, main, Callable(), "BACK"))
		if arena:
			if not snipe: button("CHANGE FIGHTER", fighters.bind(func(): pick.emit("choose", -1 if Cfg.dice else Cfg.fighter), true))
			if host: button("NEXT MAP", func(): pick.emit("nextmap", null))
		button("OPTIONS", options)
		button("LEAVE GAME", func(): pick.emit("leave", null))
		return
	button("NEW GAME", fighters.bind(difficulty))
	button("LOAD GAME", saves.bind(false))
	button("PLAY LAN", lan)
	button("OPTIONS", options)
	button("UPDATE THE GAME", update)
	button("CREDITS", credits)
	button("QUIT", func(): pick.emit("quit", null))
	note.text = "v%s" % Defs.VERSION
	fist.visible = true

func credits() -> void:
	clear("CREDITS")
	text(Defs.CREDITS)
	(box.get_child(0) as Label).add_theme_font_size_override("font_size", 44)
	text("Levels, models, textures and sounds are all made in code.\nBuilt with Godot Engine. Free and open source under the MIT license.\ngithub.com/bjornhellem/bloodknuckle")
	button("BACK", main).grab_focus()

func update() -> void:
	## Looks for a newer release and installs it when asked to.
	if updater == null:
		updater = Updater.new()
		add_child(updater)
		updater.progress.connect(func(t): say(t))
	clear("UPDATE")
	text("You have version %s." % Defs.VERSION)
	button("BACK", main)
	var here := box.get_child(0)
	say("Asking GitHub...")
	var why := await updater.check()
	if not is_instance_valid(here) or here.get_parent() != box: return   # left the page meanwhile
	say(why)
	if why: return
	if not Updater.finished_build():
		say("Version %s is out. This is the source version: get it with git pull." % updater.latest)
		return
	clear("UPDATE")
	text("Version %s is out. You have %s.\nThe download is %d MB. The game restarts when it is done.\nEverybody in a LAN game needs the same version." % [updater.latest, Defs.VERSION, updater.size / 1000000])
	button("DOWNLOAD AND INSTALL", get_update).grab_focus()
	button("NOT NOW", main)

func get_update() -> void:
	clear("UPDATE")
	text("Please leave the game open.")
	say("Starting the download")
	var why := await updater.install()
	if why == "":
		say("Done. Restarting...")
		updater.restart()
		return
	clear("UPDATE")
	text(why)
	button("TRY AGAIN", update)
	button("BACK", main)

func fighters(then: Callable, dice := false) -> void:
	clear("WHO'S ASKING?")
	stage = SubViewportContainer.new()
	stage.stretch = true
	add_child(stage)
	stage.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	stage.offset_left = -820
	stage.offset_top = 40
	stage.offset_bottom = -20
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	stage.add_child(v)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.5, 0.5, 0.65)
	e.environment.ambient_light_energy = 0.7
	e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.environment.tonemap_exposure = 1.5
	v.add_child(e)
	var lamps := Node3D.new()
	v.add_child(lamps)
	for q in [[Vector3(-1.8, 2.6, -2.4), Color(1, 0.85, 0.7), 4.5], [Vector3(2.2, 1.8, -1.2), Color(1, 0.25, 0.15), 4.0], [Vector3(0.5, 2.4, 2.2), Color(0.4, 0.6, 1), 5.0]]:
		Models.light(lamps, q[1], q[2], 8).position = q[0]
	var cam := Camera3D.new()
	cam.fov = 36
	v.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.25, -3.9), Vector3(0, 1.0, 0))
	var about := Label.new()
	var show := func(i: int):
		var f: Dictionary = Defs.FIGHTERS[i]
		about.text = "%s\n%s\n\nHealth %d     Speed %d%%" % [f.role, f.about, f.hp, roundi(f.speed * 100)]
		if model: model.queue_free()
		model = Models.fighter(i, Defs.COLORS[i])
		v.add_child(model)
	for i in Defs.FIGHTERS.size():
		var b := button(Defs.FIGHTERS[i].name.to_upper(), func():
			Cfg.fighter = i
			if dice: Cfg.dice = false
			pick.emit("setting", "fighter")
			then.call())
		b.mouse_entered.connect(show.bind(i))
		b.focus_entered.connect(show.bind(i))
	if dice:
		var r := button("ROLL THE DICE", func():
			Cfg.dice = true
			pick.emit("setting", "dice")
			then.call())
		var tease := func():
			show.call(randi() % Defs.FIGHTERS.size())
			about.text = "ANYBODY\nA new random fighter every life.\nNo favourites, no excuses."
		r.mouse_entered.connect(tease)
		r.focus_entered.connect(tease)
	about.add_theme_font_size_override("font_size", 22)
	about.add_theme_color_override("font_color", Color(1, 0.88, 0.7))
	about.custom_minimum_size.y = 170
	box.add_child(about)
	button("BACK", main)
	show.call(Cfg.fighter)

var page: Label = null
var typed := 0.0
func _process(dt: float) -> void:
	if is_instance_valid(page) and page.is_inside_tree() and page.visible_characters >= 0:
		typed += dt * 55
		page.visible_characters = int(typed) if typed < page.text.length() else -1
	if model:
		turn += dt * 0.6
		Models.pose(model, sin(turn) * 0.75, 0, Vector3.ZERO, false, true, false, [2, 3, 9, 1][[ "player", "heavy", "sniper", "runner"].find((model as CharRig).kind)], dt)

var turn := 0.0

func difficulty() -> void:
	clear("HOW ROUGH?")
	for i in Defs.SKILLS.size():
		button(Defs.SKILLS[i].name, func(): story(Defs.CAMPAIGN[0], func(): pick.emit("new", i), difficulty))
	button("BACK", main)

func saves(saving: bool) -> void:
	clear("SAVE" if saving else "LOAD")
	for s in SaveGame.SLOTS:
		if saving and s in ["auto", "quick"]:
			continue
		var d := SaveGame.read(s)
		var b := button("%s  -  %s" % [s.to_upper(), "empty" if d.is_empty() else "%s, %d:%02d, %s" % [d.title, int(d.stats.time) / 60, int(d.stats.time) % 60, d.when]],
			func(): pick.emit("save" if saving else "load", s))
		b.disabled = d.is_empty() and not saving
	button("BACK", main)

func lan() -> void:
	clear("PLAY LAN")
	text("Joins the first game found on your network.\nIf there is none, this computer starts one.")
	field(Cfg.player_name, "Your name", func(t): Cfg.player_name = Defs.clean(t, 16))
	button("FIGHTER: " + ("ROLL THE DICE" if Cfg.dice else Defs.FIGHTERS[Cfg.fighter].name.to_upper()), fighters.bind(lan, true))
	button("PLAY", func(): start_busy("Looking for a game..."); pick.emit("lan", null))
	var adr := field("", "Server address, for example 192.168.1.20", func(_t): pass)
	button("JOIN BY ADDRESS", func():
		if adr.text.strip_edges() != "":
			start_busy("Connecting...")
			pick.emit("join", adr.text))
	button("HOUSE RULES (WHEN YOU HOST)", rules)
	button("BACK", main)

func rules() -> void:
	clear("HOUSE RULES")
	text("These apply when this computer hosts the game.")
	choice("GAME", "sniper", [false, true], ["DEATHMATCH", "SNIPERS ONLY (OWN MAP)"])
	choice("DEATHMATCH MAP", "arena", Defs.ARENAS.keys() + ["random"], Defs.ARENAS.values() + ["SURPRISE ME"])
	toggle("NEW MAP EVERY ROUND", "rotate")
	toggle("CHAOS (STORMS, BLACKOUTS, ACID RAIN...)", "chaos")
	slider("Seconds between chaos", "chaos_every", 20, 240, 5)
	toggle("EVERYBODY ROLLS THE DICE FOR A FIGHTER", "dice_all")
	slider("Bots", "bots", 0, 7, 1)
	slider("Bot skill (0-3)", "bot_skill", 0, 3, 1)
	slider("Frag limit", "frag_limit", 5, 50, 5)
	toggle("PLAY AGAINST CLAUDE", "claude")
	button("BACK", lan)

func story(id: String, then: Callable, back := Callable(), go := "LET'S GO") -> void:
	## What happened so far, before the level starts. Any click shows the whole page at once.
	clear(Story.title(id))
	title.add_theme_font_size_override("font_size", 78)
	(get_child(0).material as ShaderMaterial).set_shader_parameter("dim", 0.93)
	var n := Defs.CAMPAIGN.find(id)
	var l := Label.new()
	l.text = "CHAPTER %d OF %d   -   %s" % [n + 1, Defs.CAMPAIGN.size(), LevelData.load_level(id).title]
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1, 0.55, 0.25))
	box.add_child(l)
	page = Label.new()
	page.text = Story.text(id)
	page.add_theme_font_size_override("font_size", 27)
	page.add_theme_constant_override("line_spacing", 7)
	page.add_theme_color_override("font_color", Color(0.95, 0.91, 0.84))
	page.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	page.add_theme_constant_override("outline_size", 6)
	page.visible_characters = 0
	page.custom_minimum_size.y = 420
	box.add_child(page)
	typed = 0.0
	button(go, then).grab_focus()
	if back.is_valid(): button("BACK", back)

func _input(e: InputEvent) -> void:
	if visible and is_instance_valid(page) and page.is_inside_tree() and page.visible_characters >= 0 and (e is InputEventMouseButton or e is InputEventKey) and e.pressed:
		if e is InputEventMouseButton and box.get_child_count() > 2 and (box.get_child(2) as Control).get_global_rect().has_point(e.position): return
		page.visible_characters = -1
		get_viewport().set_input_as_handled()

func start_busy(s: String) -> void:
	busy = true
	say(s)

func options() -> void:
	clear("OPTIONS")
	slider("Mouse sensitivity", "sens", 0.05, 1.0, 0.01)
	slider("Field of view", "fov", 70, 120, 1)
	slider("Volume", "volume", 0, 1, 0.05)
	slider("Music", "music", 0, 1, 0.05)
	choice("SONG", "song", ["mix"] + Defs.TRACKS.keys(), ["DEFAULT (ALL OF THEM)"] + Defs.TRACKS.values())
	slider("Graphics (0-2)", "quality", 0, 2, 1)
	toggle("Fullscreen", "fullscreen")
	toggle("Steady frame rate", "steady")
	text("WASD move   SPACE jump/climb   C crouch (silent), dive   SHIFT walk\nLMB fire   RMB detonate tin cans, or scope (Silas)   Q punch   F kick   E use\n1-0 / wheel weapons   L flashlight   J jetpack   H medic   T chat   TAB scores\nF6 quicksave   F9 quickload\nUnder water you lose 1 health per second.")
	button("BACK", main)

func results(s: Dictionary, next := "") -> void:
	clear("SHIFT COMPLETE" if next != "" else "PAID IN FULL")
	if next == "":
		text(Story.ENDING % (hero if hero else Defs.HERO))
	text("Time       %d:%02d\nKills      %d / %d\nSecrets   %d / %d" % [int(s.time) / 60, int(s.time) % 60, s.kills, s.total, s.secrets, s.secrets_total])
	if next == "": text(Defs.CREDITS.replace("\n", " "))
	if next != "":
		button("NEXT: " + LevelData.load_level(next).title, func(): story(next, func(): pick.emit("next", null)))
	button("MAIN MENU", func(): pick.emit("leave", null))
