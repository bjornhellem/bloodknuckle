extends Node
## Program entry. Reads the command line, shows menus and starts or stops games.
var world: World = null
var view: LocalView = null
var menu: Menu = null
var ui: CanvasLayer
var chat: LineEdit = null
var ended := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Net.joined.connect(on_joined)
	Net.failed.connect(func(why): to_menu(why))
	Net.lost.connect(func(why): to_menu(why))
	if Cfg.args.has("test"):
		var suite: GDScript = load("res://tests/suite.gd")
		if suite == null or not suite.can_instantiate():
			get_tree().quit(1)   # does not compile: fail now instead of idling
			return
		var t: Node = suite.new()
		t.main = self
		add_child(t)
		return
	if Cfg.args.has("rehearse-update"):
		var u := Updater.new(Cfg.args["rehearse-update"])
		add_child(u)
		u.rehearse()
		return
	if Cfg.args.has("updated"):   # started by the rehearsal: leave a note and go
		await get_tree().create_timer(3.0).timeout
		Updater.tidy(false)
		var f := FileAccess.open("user://updated.txt", FileAccess.WRITE)
		if f: f.store_string(OS.get_executable_path())
		get_tree().quit()
		return
	if Cfg.args.has("server"):
		start_server()
		return
	if Cfg.args.has("gallery"):
		add_child(load("res://tests/gallery.gd").new())
		return
	build_ui()
	get_tree().create_timer(4.0).timeout.connect(Updater.tidy)
	if Cfg.args.has("level"):
		new_game(int(Cfg.args.get("skill", 1)), Cfg.args.level)
	elif Cfg.args.has("connect"):
		act("join", Cfg.args.connect)
	elif Cfg.args.has("host"):
		host_game()
	elif Cfg.args.has("lan"):
		act("lan", null)
	else:
		to_menu("")
	if Cfg.args.has("perf"):
		load("res://tests/perf.gd").new().start(self)
	if Cfg.args.has("shot"):
		load("res://tests/shots.gd").new().start(self)

func build_ui() -> void:
	apply_window()
	add_child(Pace.new())
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	menu = Menu.new()
	ui.add_child(menu)
	menu.pick.connect(act)
	chat = LineEdit.new()
	chat.placeholder_text = "Say something..."
	chat.max_length = 120
	chat.visible = false
	chat.position = Vector2(28, 250)
	chat.size = Vector2(620, 40)
	chat.text_submitted.connect(func(t): world.send_chat(t) if world else null; close_chat())
	ui.add_child(chat)

func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if Cfg.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

# --- Starting and stopping -------------------------------------------------
func drop_world() -> void:
	get_tree().paused = false
	ended = false
	if view:
		view.queue_free()
		view = null
	if world:
		if world.coach: world.coach.queue_free()
		Net.world = null
		world.free()
		world = null

func make_world(level: String, mode: String, skill: int, server: bool) -> World:
	drop_world()
	world = World.new()
	world.name = "World"
	add_child(world)
	world.start(level, mode, skill, server)
	world.finished.connect(on_finished)
	world.round_done.connect(func(): change_map.call_deferred(""))
	return world

func attach_view(p: Player) -> void:
	view = LocalView.new()
	add_child(view)
	view.setup(world, p)
	view.process_mode = PROCESS_MODE_PAUSABLE
	world.process_mode = PROCESS_MODE_PAUSABLE
	view.wants_reload.connect(func():
		var s := SaveGame.newest()
		if s != "": load_game.call_deferred(s))
	Sfx.play_music("mix")
	if menu:
		show_menu(false)

func new_game(skill: int, level := "neon_gutter", autosave := true, cls := Cfg.fighter) -> void:
	Net.close()
	make_world(level, "solo", skill, true)
	world.my_pid = 1
	var p := world.add_player(1, Defs.FIGHTERS[cls].name, -1, cls)
	attach_view(p)
	world.respawn(p)
	view.hud.big(world.level.title, Color(1, 0.3, 0.15))
	if level == Defs.CAMPAIGN[0]: view.hud.quip(Defs.QUIPS.start[0])
	if autosave:
		SaveGame.write("auto", world.to_save())

func next_level() -> void:
	## Weapons, ammunition and gear come along; keycards do not.
	var i := Defs.CAMPAIGN.find(world.level_id)
	if i < 0 or i + 1 >= Defs.CAMPAIGN.size():
		return
	var kit := world.players[1].pack_status() as Array
	var fuel: float = world.players[1].jet_fuel
	new_game(world.skill, Defs.CAMPAIGN[i + 1], false, world.players[1].cls)
	var p: Player = world.players[1]
	kit[0] = maxi(kit[0], int(p.f.hp) / 2)
	kit[6] = []
	p.unpack_status(kit)
	p.jet_fuel = fuel
	p.want_weapon = p.weapon
	view.want = p.weapon
	SaveGame.write("auto", world.to_save())

func load_game(slot: String) -> bool:
	var d := SaveGame.read(slot)
	if d.is_empty() or d.things.size() > LevelData.load_level(d.level).things.size():
		return false   # missing, damaged, or from a different version of the map
	new_game(d.skill, d.level, false)
	world.from_save(d)
	view.hud.big_t = 0
	view.hud.msg("Loaded " + slot, Color(0.6, 1, 0.6))
	return true

func save_game(slot: String) -> void:
	if world and world.mode == "solo" and world.players[1].alive and not ended:
		var ok := SaveGame.write(slot, world.to_save())
		view.hud.msg("Game saved" if ok else "SAVING FAILED", Color(0.6, 1, 0.6) if ok else Color.RED)

func fill_arena() -> void:
	world.frag_limit = int(Cfg.args.get("frags", Cfg.frag_limit))
	house_rules()
	var n := clampi(int(Cfg.args.get("bots", Cfg.bots)), 0, 7)
	var s := clampi(int(Cfg.args.get("skill", Cfg.bot_skill)), 0, 3)
	if Cfg.claude or Cfg.args.has("claude"):
		var b := world.add_bot("Claude", Defs.SKILLS[s].bot)
		world.coach = ClaudeCoach.new()
		world.coach.world = world
		world.coach.bot = b
		add_child(world.coach)   # outlives the map
		n -= 1
	for i in n:
		world.add_bot(Defs.BOT_NAMES[i % Defs.BOT_NAMES.size()], Defs.SKILLS[s].bot)

func house_rules() -> void:
	world.dice = Cfg.rule("dice_all")
	world.rotate = Cfg.rule("rotate")
	world.chaos.on = Cfg.rule("chaos")
	world.chaos.pace(float(Cfg.args.get("chaos_every", Cfg.chaos_every)))

func first_map() -> String:
	var m: String = Cfg.args.get("map", Cfg.arena)
	if Cfg.rule("sniper") and not Cfg.args.has("map"): return Defs.SNIPER.keys().pick_random()
	return m if Defs.ARENAS.has(m) or Defs.SNIPER.has(m) else Defs.ARENAS.keys().pick_random()

func change_map(id: String) -> void:
	## Server: everybody moves on to the next arena without reconnecting.
	if world == null or not world.server or world.mode != "arena": return
	var all: Array = Defs.SNIPER.keys() if world.level.snipe else Defs.ARENAS.keys()
	if id == "": id = all[(all.find(world.level_id) + 1) % all.size()]
	var old := world
	var menu_open: bool = menu != null and menu.visible
	var people := old.players.values().map(func(p): return {pid=p.pid, name=p.pname, col=p.get_meta("col"), cls=p.cls, choice=p.choice, skill=p.brain.skill if p.brain else -1.0, yaw=p.yaw, seq=p.last_seq})
	var keep := {t=old.time, limit=old.frag_limit, bot=old.next_bot, me=old.my_pid, ded=old.dedicated, colors=old.used_colors, coach=old.coach}
	old.coach = null
	make_world(id, "arena", 1, true)
	world.time = keep.t       # clients order snapshots by time
	world.frag_limit = keep.limit
	world.next_bot = keep.bot
	world.my_pid = keep.me
	world.dedicated = keep.ded
	world.used_colors = keep.colors
	house_rules()
	for q in people:
		var p := world.add_player(q.pid, q.name, q.col, q.cls)
		p.choice = q.choice
		p.last_seq = q.seq
		if q.skill >= 0: p.brain = BotBrain.new(world, p, q.skill)
		if keep.coach and keep.coach.bot_pid == q.pid:
			keep.coach.move_to(world, p)
	if not world.dedicated: attach_view(world.players[world.my_pid])
	for id_ in multiplayer.get_peers():
		if world.players.has(id_): Net.welcome.rpc_id(id_, world.info_for(id_))
	for p in world.players.values(): world.respawn(p)
	if view: view.hud.big(world.level.title, Color(1, 0.5, 0.2))
	if menu_open:
		menu.in_game = true
		show_menu(true)
	print("[server] now playing " + world.level.title)

func start_server() -> void:
	## Dedicated server: no local player, no graphics needed.
	var err := Net.host()
	if err != OK:
		printerr("Cannot open UDP port %d: %s" % [Net.port, error_string(err)])
		get_tree().quit(1)
		return
	Engine.max_fps = 60
	Cfg.player_name = Cfg.args.get("name", "Dedicated")
	make_world(first_map(), "arena", 1, true)
	world.dedicated = true
	world.my_pid = 0
	fill_arena()
	print("%s %s server ready on UDP port %d (discovery on %d)" % [Defs.TITLE, Defs.VERSION, Net.port, Net.DISCOVERY])

func host_game() -> void:
	var err := Net.host()
	if err != OK:
		to_menu("Could not start a server: port %d is in use." % Net.port)
		return
	make_world(first_map(), "arena", 1, true)
	world.my_pid = 1
	var p := world.add_player(1, Cfg.player_name if Cfg.player_name else "Player", -1, -1 if Cfg.dice else Cfg.fighter)
	attach_view(p)
	fill_arena()
	world.respawn(p)
	view.hud.big("YOU ARE HOSTING", Color(1, 0.5, 0.2))
	var ips := Array(IP.get_local_addresses()).filter(func(a): return a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."))
	view.hud.msg("Friends can pick PLAY LAN" + (", or join %s" % ips[0] if ips else ""), Color(0.8, 0.9, 1), 12)

func on_joined(info: Dictionary) -> void:
	# The same message moves us to the next map; command numbers must keep counting up then.
	var seq: int = world.seq if world else 0
	var menu_open: bool = world != null and menu != null and menu.visible
	make_world(info.level, info.mode, info.skill, false)
	world.seq = seq
	world.on_welcome(info)
	attach_view(world.players[info.pid])
	view.hud.big(world.level.title, Color(1, 0.5, 0.2))
	if menu_open:
		menu.in_game = true
		show_menu(true)

func on_finished(stats: Dictionary) -> void:
	var done_id := world.get_instance_id()
	await get_tree().create_timer(1.6).timeout
	if world == null or world.get_instance_id() != done_id:   # quit or loaded a save meanwhile
		return
	ended = true
	get_tree().paused = true
	if menu:
		menu.in_game = true
		show_menu(true)
		var i := Defs.CAMPAIGN.find(world.level_id)
		menu.hero = world.players[world.my_pid].f.name
		menu.results(stats, Defs.CAMPAIGN[i + 1] if i >= 0 and i + 1 < Defs.CAMPAIGN.size() else "")

func to_menu(why: String) -> void:
	Net.close()
	drop_world()
	if menu == null:
		if why: print(why)
		return
	menu.in_game = false
	menu.arena = false
	menu.chapter = ""
	show_menu(true)
	menu.say(why)

func show_menu(on: bool) -> void:
	menu.visible = on
	if on:
		menu.main()
	if view:
		view.active = not on
	if world:
		get_tree().paused = on and world.mode == "solo"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on or Cfg.args.has("shot") else Input.MOUSE_MODE_CAPTURED

# --- Menu actions ----------------------------------------------------------
func act(what: String, v) -> void:
	match what:
		"new": new_game(v)
		"next": next_level()
		"choose":
			Cfg.save()
			if world: world.send_choice(v)
			show_menu(false)
		"nextmap":
			show_menu(false)
			change_map("")
		"load": load_game(v)
		"save":
			save_game(v)
			show_menu(false)
		"resume": show_menu(false)
		"leave": to_menu("")
		"quit":
			Cfg.save()
			get_tree().quit()
		"setting":
			Sfx.apply()
			if v == "fullscreen": apply_window()
			if v == "song": Sfx.play_music("mix")   # hear it at once
			Cfg.save()
		"join":
			Cfg.save()
			if Net.join(v) != OK:
				to_menu("That address does not work.")
		"lan":
			Cfg.save()
			# A random pause settles who hosts when two people press PLAY together.
			await get_tree().create_timer(randf() * 0.4).timeout
			var games := await Net.find_games()
			games = games.filter(func(g): return g.players < g.max)
			if games.is_empty():
				host_game()
			else:
				Net.join(games[0].address)

func close_chat() -> void:
	chat.visible = false
	chat.text = ""
	if view: view.active = not menu.visible

func _unhandled_input(e: InputEvent) -> void:
	if menu == null or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	match e.physical_keycode:
		KEY_ESCAPE:
			if world == null or ended:
				return
			menu.in_game = true
			menu.arena = world.mode == "arena"
			menu.host = world.server
			menu.snipe = world.level.snipe
			menu.chapter = world.level_id if world.mode == "solo" and Story.CHAPTERS.has(world.level_id) else ""
			menu.can_save = world.mode == "solo" and world.players[world.my_pid].alive
			show_menu(not menu.visible)
		KEY_T:
			if world and world.mode == "arena" and not menu.visible:
				view.active = false
				chat.visible = true
				chat.grab_focus.call_deferred()
				get_viewport().set_input_as_handled()
		KEY_F6:
			if world and not menu.visible: save_game("quick")
		KEY_F9:
			if world and world.mode == "solo" and not ended: load_game("quick")

func _input(e: InputEvent) -> void:
	if chat and chat.visible and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		close_chat()
		get_viewport().set_input_as_handled()

func _notification(n: int) -> void:
	if n == NOTIFICATION_WM_CLOSE_REQUEST:
		Cfg.save()
