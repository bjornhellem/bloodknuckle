class_name Fist extends Control
## The bloody fist on the main menu. The picture comes from tools/bake_art.gd; the drops are drawn here.
const INK := Color(0.07, 0.024, 0.04)
const BLOOD := Color(0.66, 0.09, 0.14)
const LIGHT := Color(1, 0.62, 0.57)
const HANG := 0.62   # share of the time a drop hangs before it falls
# where (in the picture, 1000 wide), seconds from drop to drop, head start, radius, length of the thread
const FROM := [[372, 842, 3.7, 0.15, 13.0, 60.0], [478, 881, 2.9, 0.55, 17.0, 120.0], [566, 893, 4.3, 0.80, 11.0, 50.0], [602, 895, 3.1, 0.30, 15.0, 84.0], [696, 875, 3.5, 0.0, 18.0, 150.0]]
var art: Texture2D = null
var t := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists("res://assets/ui/fist.res"): art = load("res://assets/ui/fist.res")

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	t += dt
	queue_redraw()

static func drop(s: Array, at: float) -> Dictionary:
	## Thread length and drop position (below the finger), radius and whether it is falling.
	var u := fposmod(at / s[2] + s[3], 1.0)
	if u < HANG:
		var g := pow(u / HANG, 1.7)
		return {thread=s[5] * g, y=s[5] * g, r=s[4] * (0.35 + 0.65 * g), falls=false}
	var k: float = (u - HANG) * s[2]
	return {thread=s[5] * maxf(0, 1 - k / 0.3), y=s[5] + 900 * k * k, r=s[4], falls=true}

func blob(c: Vector2, r: float, tail: float) -> PackedVector2Array:
	var p := PackedVector2Array([c - Vector2(0, r + tail)])
	for i in 17:
		var a := -0.35 + (PI + 0.7) * i / 16
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

func smooth(p: PackedVector2Array, c: Color) -> void:
	draw_colored_polygon(p, c)
	p.append(p[0])
	draw_polyline(p, c, 1.2, true)

func thread(from: Vector2, l: float, w: float, more: float, c: Color) -> void:
	## Wide at the finger, thin at the drop. "more" is the ink around it.
	var neck := from + Vector2(0, l * 0.3)
	var end := from + Vector2(0, l)
	smooth(PackedVector2Array([from + Vector2(-w * 2.4 - more, -16), from + Vector2(w * 2.4 + more, -16), neck + Vector2(w * 1.1 + more, 0), end + Vector2(w * 0.7 + more, 0), end + Vector2(-w * 0.7 - more, 0), neck + Vector2(-w * 1.1 - more, 0)]), c)

func _draw() -> void:
	if art == null: return
	var k := size.y * 0.8 / 1000   # the arm comes in from the top edge
	draw_set_transform(Vector2((size.x - 1000 * k) / 2 - 20 * k, 0), 0, Vector2(k, k))
	for s in FROM:
		var d := drop(s, t)
		var from := Vector2(s[0], s[1])
		var c := from + Vector2(0, d.y)
		for pass_ in 2:   # first all the ink, then the blood: no line between thread and drop
			var more := 5.5 if pass_ == 0 else 0.0
			var col := INK if pass_ == 0 else BLOOD
			if d.thread > 6: thread(from, d.thread, s[4] * 0.36, more, col)
			smooth(blob(c, d.r + more, d.r * (1.4 if d.falls else 0.9) + more * 0.8), col)
		draw_circle(c + Vector2(d.r * 0.32, -d.r * 0.1), d.r * 0.24, LIGHT, true, -1, true)
	draw_texture_rect(art, Rect2(0, 0, 1000, 1000), false)
