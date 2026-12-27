class_name Pace extends Node
## Keeps the frame rate steady: when frames keep arriving late because the graphics card is busy
## (a warm laptop, a big window), the 3D picture is drawn a little smaller. Text stays sharp.
const STEPS := [1.0, 0.85, 0.72, 0.6, 0.5]
var step := 0
var late := 0
var frames := 0
var calm := 0.0
var patience := 15.0
var clock := 0.0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func apply(i: int) -> void:
	step = i
	var v := get_viewport()
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if step > 0 else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = STEPS[step]

func _process(dt: float) -> void:
	if not Cfg.steady:
		if step > 0: apply(0)
		return
	var hz := DisplayServer.screen_get_refresh_rate()
	var goal := 1.0 / clampf(hz if hz > 0 else 60.0, 30, 60)
	frames += 1
	clock += dt
	if dt > goal * 1.35: late += 1
	if clock < 1.5:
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
