class_name Pace extends Node
## Keeps the frame rate steady: when frames keep arriving late because the graphics card is busy
## (a warm laptop, a big window), first the costly effects go, one by one, and then the 3D picture
## is drawn a little smaller. Text stays sharp. Windows in the background draw slowly.
const STEPS := [   # size of the 3D picture, how many effects are left out
	[1.0, 0], [1.0, 1], [0.85, 1], [0.77, 2], [0.67, 2], [0.58, 2], [0.5, 2]]
var step := 0
var late := 0
var frames := 0
var calm := 0.0
var patience := 15.0
var clock := 0.0
var env: Environment = null

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func apply(i: int) -> void:
	step = i
	var v := get_viewport()
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if STEPS[step][0] < 1 else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = STEPS[step][0]
	effects()

func effects() -> void:
	var v := get_viewport()
	v.mesh_lod_threshold = [4.0, 2.5, 1.5][Cfg.quality]        # distant figures get simpler
	v.positional_shadow_atlas_size = 4096 if Cfg.quality > 1 else 2048
	env = v.find_world_3d().environment
	if env == null: return
	var less: int = STEPS[step][1]
	env.ssr_enabled = Cfg.quality > 1 and less < 1
	env.volumetric_fog_enabled = Cfg.quality > 1 and less < 1
	env.ssao_enabled = Cfg.quality > 0 and less < 2

func rest() -> bool:
	## Nobody is looking at a window in the background; it should not slow down the one in front.
	var away: bool = not DisplayServer.window_is_focused() and not ["perf", "shot", "test", "server"].any(func(a): return Cfg.args.has(a))
	var online: bool = Net.multiplayer.multiplayer_peer is ENetMultiplayerPeer and not Net.multiplayer.get_peers().is_empty()
	Engine.max_fps = (30 if online else 10) if away else 0
	return away

func _process(dt: float) -> void:
	if DisplayServer.get_name() == "headless": return
	if rest():
		clock = 0.0
		late = 0
		frames = 0
		return
	if get_viewport().find_world_3d().environment != env: effects()   # a new level
	if not Cfg.steady:
		if step > 0: apply(0)
		return
	var hz := DisplayServer.screen_get_refresh_rate()
	var goal := 1.0 / clampf(hz if hz > 0 else 60.0, 30, 60)
	frames += 1
	clock += dt
	if dt > goal * 1.35: late += 1
	if clock < (0.75 if step < 3 else 1.5):
		return
	var share := maxf(float(late) / frames, 1.0 - frames * goal / clock)   # hitches, or evenly too slow
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 1000.0
	if share > 0.06 and gpu > goal * 0.6 and step < STEPS.size() - 1:
		if calm < 6.0 and calm > 0: patience = minf(patience * 2, 120)   # going sharper was premature
		calm = 0.0
		apply(step + 1)
	elif share < 0.02:
		calm += clock
		if step > 0 and calm > patience and gpu < goal * 0.5:
			calm = 0.01
			apply(step - 1)
	clock = 0.0
	late = 0
	frames = 0
