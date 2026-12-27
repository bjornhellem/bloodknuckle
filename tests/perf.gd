extends Node
## Frame cost over a long fight: godot --path . -- --perf [--level=penthouse]. Uses the player's own graphics settings.
var main
var w: World
func start(m) -> void:
	main = m
	main.add_child(self)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	w = main.world
	if Cfg.args.has("pace"):
		await pace()
		return
	var p: Player = w.players[w.my_pid]
	var hub: Vector3 = {"penthouse": w.level.at(12, 52), "dead_weight": w.level.at(36, 14)}.get(w.level_id, p.global_position)
	p.global_position = hub
	p.weapons = [0, 1, 2, 3, 4]
	main.view.script_input = func(): return [0, 0.0, 0.0, main.view.yaw, 0.0, 0, 3, w.time]
	await get_tree().create_timer(4.0).timeout
	for q in w.monsters: q.group = "bench"      # asleep
	await sample("start, all asleep")
	for q in w.monsters.duplicate(): q.queue_free()
	w.monsters.clear()
	await sample("no enemies")
	for r in 3:
		for i in 12:
			var _m: Monster = w.add_monster(["scav", "suit", "brute", "welder"][i % 4], hub + Vector3((i % 4) * 1.5 - 3, 0, 5 + i / 4 * 1.5), 0, "bench")
		await sample("round %d: 12 idle enemies in view" % (r + 1))
		for q in w.monsters.duplicate():
			if q.alive: w.damage(q, q.hp + 1, p, Vector3.ZERO, "gun")
		await get_tree().create_timer(2.5).timeout
		await sample("round %d: dead, %d bodies" % [r + 1, w.monsters.size()])
	main.view.look(0, 0)
	await sample("looking away from the bodies")
	for i in 240:
		p.hp = 100; p.ammo.chain = 200
		if i % 4 == 0: w.fx.shot(0, 3, hub + Vector3.UP, [[hub + Vector3(0, 1, -4), 1, Vector3.BACK], [hub + Vector3(1, 1, -4), 2, Vector3.BACK]])
		await get_tree().process_frame
	await sample("during gunfire", true)
	await get_tree().create_timer(2.0).timeout
	await sample("after gunfire")
	get_tree().quit()

func pace() -> void:
	## Does the resolution step down when the graphics card cannot keep up? Run in a huge window: --perf --pace
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	get_viewport().msaa_3d = Viewport.MSAA_8X   # overload it on purpose
	var e: Environment = w.env.environment
	e.ssr_enabled = true
	e.volumetric_fog_enabled = true
	e.sdfgi_enabled = true
	for i in 16:
		await get_tree().create_timer(1.0).timeout
		print("perf second %2d: %3d fps, 3D scale %.2f, gpu %.1f ms, picture %s" % [i + 1, Engine.get_frames_per_second(), get_viewport().scaling_3d_scale,
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), get_viewport().get_visible_rect().size])
	get_tree().quit()

func sample(what: String, firing := false) -> void:
	if not what.begins_with("looking") and not "gunfire" in what: main.view.look(PI, 0)
	for i in 10: await get_tree().process_frame
	var ts := []
	var cpu := 0.0
	var gpu := 0.0
	var phys := 0.0
	var proc := 0.0
	var vp := get_viewport().get_viewport_rid()
	for i in 90:
		var t := Time.get_ticks_usec()
		if firing and i % 4 == 0: w.fx.shot(0, 3, main.view.me.eye(), [[main.view.me.eye() + Vector3(0, 0, -4), 1, Vector3.BACK], [main.view.me.eye() + Vector3(1, 0, -4), 2, Vector3.BACK]])
		await get_tree().process_frame
		ts.append((Time.get_ticks_usec() - t) / 1000.0)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000
	ts.sort()
	print("perf %-36s median %5.1f ms  95%% %5.1f ms | gpu %5.1f render-cpu %4.1f scripts %4.1f physics %4.1f | %4d draws %5dk tris %5d nodes" % [what, ts[45], ts[85], gpu / 90, cpu / 90, proc / 90, phys / 90,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
