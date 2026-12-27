extends SceneTree
## Generates every surface texture. Run: godot --headless --path . -s tools/bake_textures.gd
const N := 512
const LIST := ["asphalt", "brick", "concrete", "metal", "wood", "ceiling", "carpet", "panel", "caution", "tile", "rust", "plate", "crate", "rock", "container", "container2", "goretile", "stone", "marble", "wallpaper", "server"]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/tex")
	var t := Time.get_ticks_msec()
	var g := WorkerThreadPool.add_group_task(func(i): bake(LIST[i], i), LIST.size())
	WorkerThreadPool.wait_for_group_task_completion(g)
	for p in done:
		flush(done[p], p)
	print("baked %d materials in %d ms" % [LIST.size(), Time.get_ticks_msec() - t])
	quit()

func noise(sd: int, f: float, oct: int, type := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = f
	n.noise_type = type
	n.fractal_octaves = oct
	return n.get_seamless_image(N, N).get_data()

var done := {}
var lock := Mutex.new()

func save(img: Image, path: String) -> void:
	# Creating textures needs the main thread, so workers only queue their images.
	img.generate_mipmaps()
	lock.lock()
	done[path] = img
	lock.unlock()

func flush(img: Image, path: String) -> void:
	ResourceSaver.save(ImageTexture.create_from_image(img), path, ResourceSaver.FLAG_COMPRESS)

func bake(m: String, sd: int) -> void:
	var a := noise(sd * 7 + 1, 0.006, 4)
	var b := noise(sd * 7 + 2, 0.05, 3)
	var c := noise(sd * 7 + 3, 0.3, 2)
	var alb := PackedByteArray()
	alb.resize(N * N * 3)
	var hgt := PackedByteArray()
	hgt.resize(N * N)
	var rgh := PackedByteArray()
	rgh.resize(N * N)
	var i := 0
	for y in N:
		for x in N:
			var na := a[i] / 255.0
			var nb := b[i] / 255.0
			var nc := c[i] / 255.0
			var col := Color.GRAY
			var h := 0.5
			var r := 0.8
			match m:
				"asphalt":
					h = 0.4 + nc * 0.4
					col = Color(0.09, 0.09, 0.105) * (0.6 + nc * 0.8)
					r = 0.35 if na < 0.42 else 0.9  # puddles
					if na < 0.42: h = 0.35
				"brick":
					var row := y / 32
					var bx := (x + (32 if row % 2 else 0)) % N
					var ex := mini(bx % 64, 63 - bx % 64)
					var ey := mini(y % 32, 31 - y % 32)
					var e := mini(ex, ey)
					if e < 2:
						h = 0.2; col = Color(0.2, 0.19, 0.18) * (0.7 + nb * 0.5); r = 0.95
					else:
						var id := hash(Vector2i(bx / 64, row)) % 100 / 100.0
						h = 0.5 + minf(e, 5) * 0.05 + nb * 0.15
						col = Color(0.36, 0.15, 0.11).lerp(Color(0.22, 0.1, 0.09), id) * (0.65 + nb * 0.4 + na * 0.3)
				"concrete":
					h = 0.5 + nc * 0.08 + nb * 0.08
					col = Color(0.34, 0.34, 0.35) * (0.55 + na * 0.6 + nc * 0.15)
					if x % 256 < 3 or y % 256 < 3: h = 0.2; col *= 0.5
					r = 0.85
				"metal", "rust":
					var e := mini(mini(x % 128, 127 - x % 128), mini(y % 256, 255 - y % 256))
					h = 0.6 if e > 2 else 0.25
					col = Color(0.27, 0.3, 0.34) * (0.75 + nc * 0.15 + na * 0.3)
					r = 0.38 + nb * 0.2
					var rv := Vector2(x % 128 - 12 if x % 128 < 64 else x % 128 - 115, y % 64 - 32)
					if rv.length() < 4: h = 0.85
					var thr := 0.62 if m == "metal" else 0.42
					var k := smoothstep(thr - 0.12, thr + 0.3, na * 0.55 + nb * 0.3 + nc * 0.15)
					if m == "rust": col = col.lerp(Color(0.2, 0.13, 0.1), 0.55)
					col = col.lerp(Color(0.3, 0.15, 0.07) * (0.5 + nb * 0.8), k)
					r = lerpf(r, 0.95, k)
					h += nc * 0.1 * k
				"wood":
					var pl := x / 64
					var g := sin((y * 0.02 + a[(i + pl * 9000) % (N * N)] / 28.0) * 6.0) * 0.5 + 0.5
					col = Color(0.3, 0.17, 0.08).lerp(Color(0.18, 0.09, 0.04), g * 0.6) * (0.7 + (hash(pl) % 40) / 100.0)
					h = 0.6 + g * 0.05
					if x % 64 < 2: h = 0.1; col *= 0.3
					r = 0.45
				"ceiling":
					var e := mini(x % 128, y % 128)
					h = 0.4 + nc * 0.2; col = Color(0.3, 0.3, 0.3) * (0.7 + nc * 0.2 + na * 0.3)
					if e < 4: h = 0.75; col = Color(0.16, 0.16, 0.17)
				"carpet":
					h = nc; r = 1.0
					var dm: int = absi(x % 64 - 32) + absi(y % 64 - 32)
					col = (Color(0.28, 0.05, 0.09) if dm > 20 else Color(0.36, 0.2, 0.07)) * (0.5 + nc * 0.7)
				"panel":
					var ex := mini(x % 128, 127 - x % 128)
					h = 0.4 if ex < 6 else 0.6
					col = Color(0.21, 0.12, 0.07) * (0.7 + nb * 0.3 + sin(x * 0.7 + na * 20) * 0.08)
					if y > 420: h = 0.75; col *= 0.7
					r = 0.5
				"caution":
					var st := (x + y) % 128 < 64
					col = (Color(0.75, 0.5, 0.04) if st else Color(0.04, 0.04, 0.04)) * (0.6 + na * 0.4)
					if nb > 0.62: col = Color(0.2, 0.2, 0.21)
					r = 0.55
				"tile":
					var e := mini(mini(x % 64, 63 - x % 64), mini(y % 64, 63 - y % 64))
					h = 0.2 if e < 2 else 0.6 + minf(e, 4) * 0.03
					col = Color(0.4, 0.46, 0.44) * (0.75 + (hash(Vector2i(x / 64, y / 64)) % 20) / 100.0)
					if e < 2: col = Color(0.12, 0.12, 0.11)
					var k := smoothstep(0.5, 0.95, na * 0.7 + nb * 0.3)
					col = col.lerp(Color(0.17, 0.15, 0.08), k * 0.7)
					r = 0.15 + k * 0.6
				"plate":
					var px := x % 64; var py := y % 64
					var flip := (x / 64 + y / 64) % 2 == 0
					var u := (px - 32) + (py - 32) * (1 if flip else -1)
					var v := (px - 32) - (py - 32) * (1 if flip else -1)
					var on := absi(u) < 7 and absi(v) < 34
					h = 0.8 if on else 0.45
					col = Color(0.26, 0.27, 0.29) * ((1.1 if on else 0.75) + nb * 0.25)
					r = 0.4 + na * 0.3
				"crate":
					var e := mini(mini(x % 256, 255 - x % 256), mini(y % 256, 255 - y % 256))
					var g := sin(y * 0.35 + na * 30) * 0.5 + 0.5
					col = Color(0.42, 0.27, 0.12) * (0.6 + g * 0.2 + nb * 0.3)
					h = 0.4
					if e < 26 or absi(x % 256 - y % 256) < 16: h = 0.75; col *= 1.2
					elif y % 42 < 2: h = 0.1; col *= 0.4
				"container", "container2":
					var u := x % 64
					h = 0.75 if u < 26 else (0.3 if u > 32 and u < 58 else 0.5)
					col = (Color(0.1, 0.22, 0.3) if m == "container" else Color(0.42, 0.13, 0.05)) * (0.7 + nb * 0.3)
					var k := smoothstep(0.5, 0.8, na * 0.7 + nb * 0.3)
					col = col.lerp(Color(0.3, 0.14, 0.06), k * 0.8)
					r = 0.5 + k * 0.4
					if y < 14 or y > 497: h = 0.8; col = col * 0.7
				"goretile":
					var e := mini(mini(x % 64, 63 - x % 64), mini(y % 64, 63 - y % 64))
					h = 0.2 if e < 2 else 0.6 + minf(e, 4) * 0.03
					col = Color(0.6, 0.64, 0.64) * (0.8 + (hash(Vector2i(x / 64, y / 64)) % 16) / 100.0)
					if e < 2: col = Color(0.2, 0.2, 0.2)
					var k := smoothstep(0.63, 0.74, na * 0.75 + nb * 0.25)
					col = col.lerp(Color(0.24, 0.015, 0.015), k * 0.9)
					r = 0.18
				"stone":
					var v := 1.0 - minf(1.0, absf(na - 0.5) * 22)
					var e := mini(x % 256, y % 256)
					col = Color(0.4, 0.36, 0.31) * (0.85 + nb * 0.25)
					col = col.lerp(Color(0.22, 0.18, 0.15), v * 0.55)
					h = 0.6 if e > 2 else 0.2
					r = 0.2
				"marble":
					var e := mini(mini(x % 256, 255 - x % 256), mini(y % 256, 255 - y % 256))
					var v := 1.0 - minf(1.0, absf(na - 0.5) * 16)
					var v2 := 1.0 - minf(1.0, absf(nb - 0.5) * 8)
					var odd := (x / 256 + y / 256) % 2 == 0
					col = (Color(0.5, 0.48, 0.45) if odd else Color(0.1, 0.095, 0.1)).lerp(Color(0.62, 0.47, 0.25) if not odd else Color(0.26, 0.24, 0.24), v * 0.7 + v2 * 0.12)
					h = 0.6 if e > 1 else 0.3
					r = 0.09
				"wallpaper":
					var px: float = (x % 128 - 64) / 64.0
					var py: float = ((y + (64 if (x / 128) % 2 else 0)) % 128 - 64) / 64.0
					var rr := Vector2(px, py).length()
					var an := atan2(py, px)
					var on := absf(rr - 0.45 - 0.22 * cos(an * 4)) < 0.07 or rr < 0.1
					col = (Color(0.5, 0.33, 0.1) if on else Color(0.17, 0.03, 0.05)) * (0.75 + nb * 0.35)
					h = 0.65 if on else 0.5
					r = 0.35 if on else 0.8
					if y > 400:
						col = Color(0.14, 0.07, 0.035) * (0.8 + nb * 0.4); r = 0.35
						h = 0.8 if y < 412 or (x % 128 > 12 and x % 128 < 116 and y > 428) else 0.6
				"server":
					var yy := y % 32
					h = 0.3 if yy < 3 else 0.6
					col = Color(0.03, 0.032, 0.038)
					var id := hash(Vector3i(x / 12, y / 32, 3))
					if x % 256 > 10 and x % 256 < 150 and yy > 12 and yy < 17 and x % 12 < 5 and id % 5 < 3:
						col = [Color(0.05, 0.9, 0.3), Color(0.1, 0.5, 1), Color(1, 0.45, 0.05)][id % 3]
					elif x % 256 > 160 and x % 256 < 246 and yy > 6 and yy < 28 and x % 6 < 3: h = 0.2; col = Color(0.008, 0.008, 0.01)
					if x % 256 < 5: h = 0.9; col = Color(0.1, 0.1, 0.11)
					r = 0.4
				"rock":
					h = na * 0.6 + nb * 0.35
					col = Color(0.25, 0.22, 0.19) * (0.3 + na * 0.8 + nb * 0.3)
			alb[i * 3] = clampi(int(col.r * 255), 0, 255)
			alb[i * 3 + 1] = clampi(int(col.g * 255), 0, 255)
			alb[i * 3 + 2] = clampi(int(col.b * 255), 0, 255)
			hgt[i] = clampi(int(h * 255), 0, 255)
			rgh[i] = clampi(int(r * 255), 0, 255)
			i += 1
	save(Image.create_from_data(N, N, false, Image.FORMAT_RGB8, alb), "res://assets/tex/%s_a.res" % m)
	save(Image.create_from_data(N, N, false, Image.FORMAT_L8, rgh), "res://assets/tex/%s_r.res" % m)
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_L8, hgt)
	hi.convert(Image.FORMAT_RGBA8)
	hi.bump_map_to_normal_map(5.0)
	save(hi, "res://assets/tex/%s_n.res" % m)
