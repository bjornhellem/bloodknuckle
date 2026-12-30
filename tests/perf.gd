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
	if Cfg.args.has("crowd"):
		await crowd()
		return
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

func crowd() -> void:
	## A match with bots, and what each effect costs: --host --map=cold_cuts --bots=6 --perf --crowd [--quality=2]
	Cfg.steady = Cfg.args.has("steady")
	for c in main.get_children():
		if c is Pace and not Cfg.steady: c.set_process(false)
	w.chaos.on = false
	var p: Player = w.players[w.my_pid]
	await get_tree().create_timer(3.0).timeout
	var e: Environment = w.env.environment
	var v := get_viewport()
	var lamps := w.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled)
	var lit := w.find_children("*", "Light3D", true, false).filter(func(l): return l.visible)
	var spots: Array = w.level.spawns.map(func(s): return s[0] if s is Array else s).slice(0, 4)
	print("perf %s quality %d picture %s, %d lamps with shadows" % [w.level_id, Cfg.quality, v.get_texture().get_size(), lamps.size()])
	var tests := {all=[func(): pass, func(): pass],
		"no players"=[func(): show_all(false), func(): show_all(true)],
		"no lamp shadows"=[func(): for l in lamps: if is_instance_valid(l): l.shadow_enabled = false, func(): for l in lamps: if is_instance_valid(l): l.shadow_enabled = true],
		"no lamps at all"=[func(): for l in lit: if is_instance_valid(l): l.visible = false, func(): for l in lit: if is_instance_valid(l): l.visible = true],
		"no wall grooves"=[func(): for m in Models.skins.values(): m.set_shader_parameter("depth_on", 0.0), func(): for m in Models.skins.values(): m.set_shader_parameter("depth_on", 1.0 if Cfg.quality > 0 else 0.0)],
		"no reflections"=[func(): e.ssr_enabled = false, func(): e.ssr_enabled = Cfg.quality > 1],
		"no fog light"=[func(): e.volumetric_fog_enabled = false, func(): e.volumetric_fog_enabled = Cfg.quality > 1],
		"no ssao"=[func(): e.ssao_enabled = false, func(): e.ssao_enabled = Cfg.quality > 0],
		"no glow"=[func(): e.glow_enabled = false, func(): e.glow_enabled = true],
		"coarser models"=[func(): v.mesh_lod_threshold = 3.0, func(): v.mesh_lod_threshold = 1.0],
		"all of them"=[func(): e.ssr_enabled = false; e.volumetric_fog_enabled = false; e.ssao_enabled = false; e.glow_enabled = false; v.msaa_3d = Viewport.MSAA_DISABLED,
			func(): e.ssr_enabled = Cfg.quality > 1; e.volumetric_fog_enabled = Cfg.quality > 1; e.ssao_enabled = Cfg.quality > 0; e.glow_enabled = true; v.msaa_3d = Viewport.MSAA_2X],
		"no msaa"=[func(): v.msaa_3d = Viewport.MSAA_DISABLED, func(): v.msaa_3d = Viewport.MSAA_2X],
		"3d at 77%"=[func(): v.scaling_3d_scale = 0.77, func(): v.scaling_3d_scale = 1.0]}
	# Each effect is switched off and on again in short turns, so a warm or busy computer disturbs all alike.
	var got := {}
	var turns := 2 if Cfg.args.has("quick") else 4
	for turn in turns:
		p.global_position = spots[turn % spots.size()] + Vector3.UP * 0.1
		for n in tests:
			if Cfg.args.has("quick") and n != "all": break
			for on in [true, false]:   # with, then without
				if not on: tests[n][0].call()
				var r := await turn_round(p, v)
				if not on: tests[n][1].call()
				if not got.has(n): got[n] = {true: [], false: []}
				got[n][on].append(r)
	for n in got:
		var a := mean(got[n][true])
		var b := mean(got[n][false])
		if n == "all" and Cfg.steady: print("perf steady: 3D size %.2f, reflections %s, ssao %s" % [v.scaling_3d_scale, e.ssr_enabled, e.ssao_enabled])
		if n == "all": print("perf all: frame %.1f ms, slowest 5%% %.1f | gpu %.1f, render-cpu %.1f | %d draws, %dk tris" % a)
		else: print("perf %-18s gpu %5.1f -> %5.1f ms (%+.1f), render-cpu %+.1f, %+d draws, %+dk tris" % [n, a[2], b[2], b[2] - a[2], b[3] - a[3], b[4] - a[4], b[5] - a[5]])
	get_tree().quit()

func mean(l: Array) -> Array:
	var o := []
	for k in l[0].size():
		var c: Array = l.map(func(r): return r[k])
		c.sort()
		o.append(c[c.size() / 2])
	return o

func turn_round(p: Player, v: Viewport) -> Array:
	var ts := []
	var sums := [0.0, 0.0, 0.0, 0.0]
	var rid := v.get_viewport_rid()
	for i in 22:
		p.hp = 100
		p.shield_t = 99
		main.view.look(i * TAU / 16, 0)
		var ring := 0
		for q in w.players.values():   # a crowd in front of us
			if q != p and q.alive and Cfg.args.has("close"):
				q.global_position = p.global_position + Basis(Vector3.UP, main.view.yaw) * Vector3((ring % 3 - 1) * 1.6, 0.05, -4 - ring / 3 * 2)
				ring += 1
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		if i < 6: continue   # the figures lag a few frames behind
		ts.append((Time.get_ticks_usec() - t) / 1000.0)
		for k in 4: sums[k] += [RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.viewport_get_measured_render_time_cpu(rid), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0][k]
	ts.sort()
	return [ts[ts.size() / 2], ts[-2]] + sums.map(func(x): return x / ts.size())

func show_all(on: bool) -> void:
	for q in w.players.values():
		if q.body:
			for m in q.body.find_children("*", "MeshInstance3D", true, false): m.visible = on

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
