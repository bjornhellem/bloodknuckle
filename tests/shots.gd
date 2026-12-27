extends Node
## Takes screenshots from fixed spots: godot --path . -- --level=neon_gutter --shot=/some/folder
const SPOTS := {
	neon_gutter=[[4, 5, -90, 0, 1], [15, 6, 175, 3, 2], [16, 27, 20, 2, 3], [5, 15, 170, -2, 2], [26, 10, -95, 0, 3], [43, 14, 60, -12, 4], [15.5, 38, 180, -15, 2], [11, 45, -130, -8, 3], [18, 57, 180, 2, 4]],
	dead_weight=[[3, 3, -135, 2, 2], [22, 14, -90, 2, 3], [29, 15, -90, 0, 2], [31, 33, -90, -5, 4], [57, 34, -100, 0, 1], [41, 48, 200, 0, 3]],
	penthouse=[[4, 11, -140, 6, 3], [11.5, 17, 180, 2, 2], [12, 42, 180, 0, 3], [37, 58, -90, 0, 2], [41, 7, 170, -4, 1], [68, 25, -90, 4, 4], [90, 36, 30, 6, 3]],
	blackout=[[3, 6, -100, 3, 2], [10, 21, 180, 0, 8], [26, 22, 200, 0, 1, "light"], [6, 36, -80, -3, 7, "light"], [28, 41, -90, 0, 2, "light"], [6, 36, -80, -3, 9, "power"], [62, 44, 60, 0, 8], [20, 51, 180, 0, 3]],
	house_edge=[[4, 9, -130, 8, 1], [14, 14, 180, 0, 2], [4, 19, -90, -2, 8], [34, 13, -120, -4, 7], [34, 31, -90, 2, 9], [28, 38, 60, -3, 3], [19.5, 47, 180, 0, 9]],
	hard_hat=[[3, 3, -135, 8, 2], [20, 9, -110, 6, 3], [12, 24, 100, 0, 1], [43, 11, -90, -12, 8], [57, 31, 150, 0, 7], [30, 38, 90, 2, 9], [18, 32, 170, 8, 4], [4, 8, -90, 0, 3, "scope"]],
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
		main.menu.fighters(main.menu.difficulty)
		for i in 4:
			main.menu.box.get_child(i).grab_focus()
			await get_tree().create_timer(0.5).timeout
			await snap("%s/menu_fighter_%d.png" % [dir, i])
		main.menu.lan()
		await snap(dir + "/menu_lan.png")
		get_tree().quit()
		return
	if Cfg.args.has("flow"):
		await flow(dir)
		get_tree().quit()
		return
	var w: World = main.world
	var p: Player = w.players[w.my_pid]
	p.weapons = range(Defs.SLOTS)
	for a in p.ammo: p.ammo[a] = 40
	var i := 0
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
		await get_tree().create_timer(1.6).timeout
		var fps := Engine.get_frames_per_second()
		if i % 3 == 1:
			main.view.tap = Defs.B_FIRE
			await get_tree().create_timer(0.03).timeout
		if s.size() > 5 and s[5] == "fist":
			main.view.tap = Defs.B_PUNCH
			await get_tree().create_timer(0.12).timeout
		await snap("%s/%s_%d.png" % [dir, w.level_id, i])
		print("shot %d at %.0f fps, %d draw calls" % [i, fps, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		i += 1
	get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func flow(dir: String) -> void:
	## Plays the level changes through the real menu: finish, results, press NEXT, and the ending.
	for i in Defs.CAMPAIGN.size():
		await get_tree().create_timer(2.0).timeout
		print("flow: in %s, paused %s, weapons %s" % [main.world.level_id, get_tree().paused, main.world.players[1].weapons])
		main.world.players[1].weapons = [0, 1, 2, 3 + i]
		main.world.players[1].cls = 2
		main.world.finish_level()
		await get_tree().create_timer(2.6).timeout
		await snap("%s/results_%d.png" % [dir, i])
		for b in main.menu.box.get_children():
			if b is Button and b.text.begins_with("NEXT"): b.pressed.emit()
	print("flow: end, menu visible %s" % main.menu.visible)
