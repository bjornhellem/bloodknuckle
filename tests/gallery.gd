extends Node3D
## Contact sheets of every model: godot --path . -- --gallery=/some/folder
func _ready() -> void:
	var dir: String = Cfg.args.gallery
	DirAccess.make_dir_recursive_absolute(dir)
	var l := LevelData.new()
	add_child(Models.environment(l))
	var fl := Models.box(self, Vector3(60, 0.1, 60), Vector3(0, -0.05, 0), Models.surface("concrete"))
	for p in [[Vector3(-4, 4, -4), Color(1, 0.85, 0.7), 5.0], [Vector3(5, 3, -3), Color(0.5, 0.65, 1), 4.0], [Vector3(0, 4, 4), Color(1, 0.4, 0.5), 4.0]]:
		var o := Models.light(self, p[1], p[2], 16, true)
		o.position = p[0]
	var cam := Camera3D.new()
	cam.fov = 38
	add_child(cam)
	cam.current = true
	var row: Array = []
	var x := -3.4
	for k in ["player", "scav", "welder", "suit", "brute", "foreman", "drone"]:
		var c: Node3D = Models.monster(k) if k != "player" else Models.humanoid(Color(0.15, 0.5, 1), false)
		add_child(c)
		c.position.x = x
		x += 1.15 if not k in ["suit", "brute", "foreman"] else 1.6
		row.append([c, k])
	for i in 30: step(row, Vector3.ZERO, 0.03)
	cam.look_at_from_position(Vector3(0.6, 1.7, -9.0), Vector3(0.6, 1.25, 0))
	await snap(dir + "/lineup.png")
	for i in 23: step(row, Vector3(0, 0, -7), 0.016)
	cam.look_at_from_position(Vector3(-5.0, 1.7, -5.2), Vector3(-1.6, 1.0, 0))
	await snap(dir + "/run.png")
	for i in 30: step(row, Vector3.ZERO, 0.03)
	for f in [["player", -3.4, 1.35], ["scav", -2.25, 1.35], ["brute", 1.65, 1.6], ["foreman", 3.25, 2.4]]:
		var at := Vector3(f[1], f[2], 0)
		cam.look_at_from_position(at + Vector3(-0.6, 0.15, -1.9 if f[0] != "foreman" else -3.3), at)
		await snap(dir + "/close_%s.png" % f[0])
	for i in 90:
		for c in row: c[0].die(0.016)
	cam.look_at_from_position(Vector3(0.0, 3.4, -7.0), Vector3(0.3, 0.4, 0))
	await snap(dir + "/dead.png")
	for c in row: c[0].queue_free()
	var team: Array = []
	for i in 4:
		var c := Models.fighter(i, Defs.COLORS[i])
		add_child(c)
		c.position.x = -1.8 + i * 1.2
		team.append([c, "player"])
	for i in 30: step(team, Vector3.ZERO, 0.03)
	cam.look_at_from_position(Vector3(0, 1.5, -5.6), Vector3(0, 1.0, 0))
	await snap(dir + "/fighters.png")
	for i in 4:
		cam.look_at_from_position(Vector3(-2.3 + i * 1.2, 1.6, -1.7), Vector3(-1.8 + i * 1.2, 1.4, 0))
		await snap(dir + "/fighter_%d.png" % i)
	for c in team: c[0].queue_free()
	var boss := Models.monster("landlord")
	add_child(boss)
	for i in 60: Models.pose(boss, 0, 0, Vector3.ZERO, false, true, false, 1, 0.03)
	cam.look_at_from_position(Vector3(-5, 4.2, -11), Vector3(0, 2.9, 0))
	await snap(dir + "/landlord.png")
	boss.queue_free()
	for i in 11:
		var w := Models.weapon(i)
		add_child(w)
		w.position = Vector3(-0.75 + (i % 3) * 0.95, 2.3 - (i / 3) * 0.32, 0)
		w.rotation.y = PI / 2
	cam.look_at_from_position(Vector3(0.0, 1.95, -2.3), Vector3(0.0, 1.8, 0))
	await snap(dir + "/weapons.png")
	get_tree().quit()

func step(row: Array, v: Vector3, dt: float) -> void:
	for c in row: Models.pose(c[0], 0, 0, v, false, true, false, 2 if c[1] in ["player", "scav"] else 1, dt)

func snap(p: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
