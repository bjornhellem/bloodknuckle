extends Node
## Takes screenshots from fixed spots: godot --path . -- --level=neon_gutter --shot=/some/folder
const SPOTS := {
	neon_gutter=[[4, 5, -90, 0, 1], [15, 6, 175, 3, 2], [16, 27, 20, 2, 3], [5, 15, 170, -2, 2], [26, 10, -95, 0, 3], [43, 14, 60, -12, 4], [15.5, 38, 180, -15, 2], [11, 45, -130, -8, 3], [18, 57, 180, 2, 4]],
	dead_weight=[[3, 3, -135, 2, 2], [22, 14, -90, 2, 3], [29, 15, -90, 0, 2], [31, 33, -90, -5, 4], [57, 34, -100, 0, 1], [41, 48, 200, 0, 3]],
	penthouse=[[4, 11, -140, 6, 3], [11.5, 17, 180, 2, 2], [12, 42, 180, 0, 3], [37, 58, -90, 0, 2], [41, 7, 170, -4, 1], [68, 25, -90, 4, 4], [90, 36, 30, 6, 3]],
	blackout=[[3, 6, -100, 3, 2], [10, 21, 180, 0, 8], [26, 22, 200, 0, 1, "light"], [6, 36, -80, -3, 7, "light"], [28, 41, -90, 0, 2, "light"], [6, 36, -80, -3, 9, "power"], [62, 44, 60, 0, 8], [20, 51, 180, 0, 3]],
	house_edge=[[4, 9, -130, 8, 1], [14, 14, 180, 0, 2], [4, 19, -90, -2, 8], [34, 13, -120, -4, 7], [34, 31, -90, 2, 9], [28, 38, 60, -3, 3], [19.5, 47, 180, 0, 9]],
	hard_hat=[[3, 3, -135, 8, 2], [20, 9, -110, 6, 3], [12, 24, 100, 0, 1], [43, 11, -90, -12, 8], [57, 31, 150, 0, 7], [30, 38, 90, 2, 9], [18, 32, 170, 8, 4], [4, 8, -90, 0, 3, "scope"]],
	paper_trail=[[4, 4, -120, 8, 2], [13, 13, 180, 4, 1], [26, 11, -135, -2, 3], [47, 17, -40, -2, 2], [17, 33, -90, 0, 4], [33, 29, 180, -6, 8], [52, 34, -95, 2, 9], [60.5, 38, -90, 0, 1], [51, 52, -125, 0, 3]],
	meltdown=[[2, 2, -130, 2, 4], [9, 16, -90, 2, 2], [32, 6, 100, 0, 3], [2, 15, -80, -8, 9]],
	high_tide=[[2, 11, -110, 3, 2], [18, 12, 60, -8, 4], [11, 7, 60, 0, 3], [36, 10, 110, -8, 8], [13, 15, -90, 8, 1]],
	cold_cuts=[[2, 9, -40, 0, 2], [31, 2, 130, 0, 7], [12, 13, -130, 0, 3], [2, 13, -160, 0, 1]],
	checkout=[[14, 3, -130, -8, 3], [7, 9, -150, 0, 2], [12, 12, -135, 0, 4], [2, 8, 180, 0, 1], [8, 25, 30, 0, 9]],
	breakfast=[[13, 12, -130, 0, 3], [23, 11.6, 160, 4, 2], [28, 16, 180, -4, 2], [30, 6.3, 180, -14, 4], [42, 25.8, 0, 2, 8], [21, 28, -60, -10, 3], [47.35, 30, -60, -38, 1], [40, 14, 130, -14, 9]],
	rooftops=[[70, 42, 90, 0, 11], [66, 59, 60, -3, 11], [51, 70, 20, -8, 11], [13, 42, -100, 0, 11], [70, 41, 70, 0, 11, "scope"], [31, 71, -20, 0, 11, "scope"]],
	scrapyard=[[3, 3, -135, 3, 1, "fist"], [2, 2, -135, 3, 2], [17.5, 17.5, 40, -10, 4], [30, 21, 60, 0, 3]],
}
var main
func start(m) -> void:
	main = m
	main.add_child(self)
	var dir: String = Cfg.args.shot
	DirAccess.make_dir_recursive_absolute(dir)
	if main.world == null:
		await get_tree().create_timer(1.5).timeout
		await snap(dir + "/menu.png")
		for k in 6:   # the dripping, a little at a time
			await get_tree().create_timer(0.35).timeout
			await snap("%s/drip_%d.png" % [dir, k])
		main.menu.options()
		var saved := [Cfg.song, Sfx.playing]
		for k in Defs.TRACKS:   # a press on SONG must be heard at once
			Cfg.song = k
			Sfx.play_music("mix")
			await get_tree().create_timer(0.3).timeout
			print("song %s: playing %s, at %.2f s" % [k, Sfx.playing if Sfx.music.playing else "nothing", Sfx.music.get_playback_position()])
		main.menu.options()
		await snap(dir + "/menu_options.png")
		Cfg.song = saved[0]
		main.menu.credits()
		await snap(dir + "/menu_credits.png")
		await main.menu.update()
		await snap(dir + "/menu_update.png")
		main.menu.fighters(main.menu.difficulty)
		for i in 4:
			main.menu.box.get_child(i).grab_focus()
			await get_tree().create_timer(0.5).timeout
			await snap("%s/menu_fighter_%d.png" % [dir, i])
		main.menu.lan()
		await snap(dir + "/menu_lan.png")
		main.menu.rules()
		await snap(dir + "/menu_rules.png")
		main.menu.fighters(main.menu.lan, true)
		await snap(dir + "/menu_dice.png")
		get_tree().quit()
		return
	if Cfg.args.has("flow"):
		await flow(dir)
		get_tree().quit()
		return
	var w: World = main.world
	var p: Player = w.players[w.my_pid]
	if not w.level.snipe: p.weapons = range(Defs.SLOTS)
	for a in p.ammo: p.ammo[a] = 40
	var i := 0
	if Cfg.args.has("glint"):
		await glints(dir)
		get_tree().quit()
		return
	if Cfg.args.has("event"):
		await events(dir)
		get_tree().quit()
		return
	await get_tree().create_timer(4.0).timeout   # let shaders compile
	for s in SPOTS[w.level_id]:
		p.hp = 100
		p.shield_t = 99
		p.global_position = w.level.at(s[0], s[1]) + Vector3.UP * 0.1
		p.velocity = Vector3.ZERO
		main.view.look(deg_to_rad(s[2]), deg_to_rad(s[3]))
		main.view.want = s[4]
		p.light_on = s.size() > 5 and s[5] == "light"
		if s.size() > 5 and s[5] == "power": w.powered = true
		if s.size() > 5 and s[5] == "scope":
			p.become(2)
			main.view.script_input = func(): return [0, 0.0, 0.0, main.view.yaw, main.view.pitch, Defs.B_ZOOM, s[4], w.time]
		for q in w.monsters: q.atk = maxf(q.atk, 1.2)
		if s.size() > 5 and s[5] == "scope" and w.level.snipe:   # find somebody to look at
			for t in 40:
				var seen: Array = w.players.values().filter(func(q): return q != p and q.alive and q.center().distance_to(p.eye()) > 40 and w.sees(p.eye(), q.center()))
				if seen:
					var to: Vector3 = seen[0].center() - p.eye()
					if i == 5: to.y += Defs.drop(to.length())
					main.view.look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
				await get_tree().create_timer(0.04).timeout
		else: await get_tree().create_timer(1.6).timeout
		var fps := Engine.get_frames_per_second()
		if i % 3 == 1:
			main.view.tap = Defs.B_FIRE
			await get_tree().create_timer(0.03).timeout
		if s.size() > 5 and s[5] == "fist":
			main.view.tap = Defs.B_PUNCH
			await get_tree().create_timer(0.12).timeout
		await snap("%s/%s_%d.png" % [dir, w.level_id, i])
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		await get_tree().create_timer(0.3).timeout
		print("shot %d at %.0f fps, gpu %.1f ms, %d draw calls" % [i, fps, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		i += 1
	get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func glints(dir: String) -> void:
	## Somebody on another roof looks past us, near us and at us through a scope: --map=rooftops --host --sniper --glint
	var w: World = main.world
	var p: Player = w.players[w.my_pid]
	var roofs: Array = w.level.areas.values()
	var q: Player = w.add_player(-900, "Glare", -1, Defs.SHARP)
	await get_tree().create_timer(4.0).timeout
	p.shield_t = 99
	q.shield_t = 99
	var best := []
	for a in roofs:
		for b in roofs:
			if a != b and w.sees(a + Vector3.UP * 1.6, b + Vector3.UP * 1.6): best.append([a, b])
	best.sort_custom(func(x, y): return x[0].distance_to(x[1]) < y[0].distance_to(y[1]))
	for s in [["near", best[0]], ["far", best[-1]]]:
		w.respawn(q)
		q.shield_t = 99
		p.global_position = s[1][0] + Vector3.UP * 0.1
		q.global_position = s[1][1] + Vector3.UP * 0.1
		var to: Vector3 = p.eye() - q.eye()
		main.view.look(atan2(to.x, to.z), atan2(-to.y, Vector2(to.x, to.z).length()))
		for off in [60.0, 12.0, 0.0]:
			for k in 40:
				q.want_weapon = q.weapon
				q.queue = [[q.last_seq + 1, 0.0, 0.0, atan2(-to.x, -to.z) + deg_to_rad(off), atan2(to.y, Vector2(to.x, to.z).length()), Defs.B_ZOOM, q.weapon, w.time]]
				await get_tree().physics_frame
			await snap("%s/glint_%s_%d.png" % [dir, s[0], off])
		print("glint %s: %.0f m, light %.2f" % [s[0], to.length(), q.aimed_at(main.view.cam.global_position)])

func events(dir: String) -> void:
	## Every chaos event, a kill greeting, the dice and the score corner.
	var w: World = main.world
	var s: Array = SPOTS[w.level_id][0]
	var p: Player = w.players[w.my_pid]
	await get_tree().create_timer(3.0).timeout
	for k in Chaos.KINDS:
		if Cfg.args.event != "1" and Cfg.args.event != k: continue
		p.hp = 100
		p.global_position = w.level.at(s[0], s[1]) + Vector3.UP * 0.1
		main.view.look(deg_to_rad(s[2]), deg_to_rad(s[3] + 6))
		w.chaos.start(k)
		await get_tree().create_timer(1.0).timeout
		w.emit("fighter", [p.pid, randi() % 4, true])
		await get_tree().create_timer(4.6).timeout
		if k == "blackout": p.light_on = true
		p.shield_t = 99
		for q in w.players.values():
			if q != p and q.alive:
				w.damage(q, 999, p, Vector3.ZERO, ["head", "rocket", "kick", "fire", "rail"][randi() % 5])
				break
		await get_tree().create_timer(0.3).timeout
		await snap("%s/event_%s.png" % [dir, k])
		print("shot event %s at %d fps, gpu %.1f ms" % [k, Engine.get_frames_per_second(), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
		p.light_on = false
	w.chaos.stop()

func flow(dir: String) -> void:
	## Plays the level changes through the real menu: finish, results, press NEXT, and the ending.
	for i in Defs.CAMPAIGN.size():
		await get_tree().create_timer(2.0).timeout
		print("flow: in %s, paused %s, weapons %s" % [main.world.level_id, get_tree().paused, main.world.players[1].weapons])
		main.world.players[1].weapons = [0, 1, 2, 3 + i % 6]
		main.world.players[1].cls = 2
		main.world.finish_level()
		await get_tree().create_timer(2.6).timeout
		await snap("%s/results_%d.png" % [dir, i])
		for b in main.menu.box.get_children():
			if b is Button and b.text.begins_with("NEXT"): b.pressed.emit()
		if main.menu.page and is_instance_valid(main.menu.page):
			await get_tree().create_timer(1.0).timeout
			main.menu.page.visible_characters = -1
			await snap("%s/story_%d.png" % [dir, i + 1])
			for b in main.menu.box.get_children():
				if b is Button and b.text == "LET'S GO": b.pressed.emit()
	print("flow: end, menu visible %s" % main.menu.visible)
