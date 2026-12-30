extends SceneTree
## Synthesises every sound. Run: godot --headless --path . -s tools/bake_sounds.gd
const SR := 22050
# name: [seconds, noise, noise lowpass 0..1, tone hz start, tone hz end, tone amount, decay, drive, square?]
const S := {
	pistol=[0.28, 1.0, 0.55, 320, 60, 0.7, 16, 3.0, 0], shotgun=[0.6, 1.2, 0.32, 180, 35, 1.0, 8, 4.0, 0],
	chain=[0.16, 1.0, 0.6, 240, 70, 0.6, 26, 3.0, 0], rocket=[0.8, 1.0, 0.18, 120, 50, 0.5, 4, 2.0, 0],
	explode=[1.5, 1.6, 0.1, 90, 22, 1.2, 3.2, 4.0, 0], kick=[0.22, 0.6, 0.12, 140, 50, 1.0, 18, 2.0, 0],
	throw=[0.2, 0.5, 0.3, 300, 500, 0.1, 14, 1.0, 0], hit=[0.14, 0.8, 0.2, 200, 80, 0.8, 24, 2.0, 0],
	pain=[0.3, 0.4, 0.2, 230, 130, 1.0, 9, 3.0, 1], die=[0.7, 0.5, 0.2, 260, 60, 1.0, 5, 3.0, 1],
	growl=[0.7, 0.7, 0.1, 80, 55, 1.0, 4, 5.0, 1], alert=[0.4, 0.3, 0.2, 170, 280, 1.0, 6, 4.0, 1],
	drone=[0.4, 0.2, 0.3, 700, 1100, 0.7, 7, 1.0, 1], plasma=[0.3, 0.3, 0.5, 1400, 240, 0.8, 10, 1.5, 1],
	pickup=[0.22, 0.0, 0.5, 660, 1320, 0.7, 10, 1.0, 1], weapon=[0.4, 0.5, 0.5, 220, 440, 0.7, 7, 2.0, 1],
	key=[0.5, 0.0, 0.5, 880, 1760, 0.6, 6, 1.0, 0], door=[0.7, 0.8, 0.08, 60, 90, 0.7, 3, 2.0, 1],
	locked=[0.3, 0.0, 0.5, 160, 130, 0.9, 7, 2.0, 1], secret=[1.0, 0.0, 0.5, 520, 1040, 0.6, 3, 1.0, 0],
	crack=[0.9, 1.4, 0.2, 80, 30, 0.8, 5, 3.0, 0], splash=[0.5, 0.9, 0.22, 300, 120, 0.2, 7, 1.0, 0],
	jump=[0.14, 0.4, 0.12, 180, 260, 0.4, 18, 1.0, 0], land=[0.16, 0.5, 0.08, 100, 50, 0.9, 20, 1.5, 0],
	click=[0.06, 0.5, 0.8, 1800, 900, 0.3, 60, 1.0, 0],
	drink=[0.6, 0.6, 0.15, 400, 700, 0.3, 5, 1.0, 0], spawn=[0.7, 0.2, 0.4, 200, 900, 0.7, 4, 1.5, 0],
	punch=[0.16, 0.9, 0.16, 170, 70, 1.0, 22, 2.5, 0], flame=[0.42, 1.3, 0.14, 90, 60, 0.3, 6, 2.0, 0], thunk=[0.3, 0.7, 0.2, 260, 70, 1.2, 14, 3.0, 0],
	rail=[0.9, 0.7, 0.6, 1900, 60, 1.1, 5, 3.0, 1], power=[1.4, 0.4, 0.1, 40, 120, 1.2, 1.6, 2.5, 1], slot=[0.7, 0.3, 0.7, 900, 1300, 0.6, 4, 1.5, 1],
	bounce=[0.08, 0.3, 0.6, 1500, 1200, 0.6, 40, 1.0, 0], siren=[1.6, 0.0, 0.5, 420, 760, 0.7, 0.6, 1.4, 1], thunder=[2.4, 1.9, 0.06, 70, 24, 1.0, 1.7, 4.0, 0],
	spring=[0.45, 0.05, 0.5, 170, 620, 1.0, 6, 1.6, 0], rifle=[1.5, 1.5, 0.3, 210, 30, 1.2, 4.2, 4.5, 0],
	frag=[0.35, 0.0, 0.5, 990, 660, 0.7, 8, 1.0, 1],
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/snd")
	var t := Time.get_ticks_msec()
	var keys := S.keys()
	for i in 4: tread(i)
	if "steps" in OS.get_cmdline_user_args():
		quit()
		return
	var g := WorkerThreadPool.add_group_task(func(i): one(keys[i]) if i < keys.size() else [jet, song, rain, rumble][i - keys.size()].call(), keys.size() + 4)
	WorkerThreadPool.wait_for_group_task_completion(g)
	print("baked %d sounds in %d ms" % [keys.size() + 4, Time.get_ticks_msec() - t])
	quit()

func write(n: String, f: PackedFloat32Array, loop := false) -> void:
	var b := PackedByteArray()
	b.resize(f.size() * 2)
	for i in f.size():
		b.encode_s16(i * 2, int(clampf(f[i], -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = f.size()
	ResourceSaver.save(w, "res://assets/snd/%s.res" % n, ResourceSaver.FLAG_COMPRESS)

func one(n: String) -> void:
	var p: Array = S[n]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n)
	var cnt := int(p[0] * SR)
	var out := PackedFloat32Array()
	out.resize(cnt)
	var lp := 0.0
	var ph := 0.0
	for i in cnt:
		var t := float(i) / SR
		var k := float(i) / cnt
		lp += (rng.randf_range(-1, 1) - lp) * p[2]
		ph += lerpf(p[3], p[4], sqrt(k)) / SR
		if n in ["key", "secret", "frag", "slot"]:  # little arpeggio
			ph += [0.0, 0.25, 0.5, 1.0][int(k * 4) % 4] * p[3] / SR
		var s := sin(ph * TAU)
		if p[8] == 1:
			s = signf(s) * 0.5 + s * 0.3
		var e := exp(-t * p[6]) * minf(1.0, i / 40.0) * minf(1.0, (cnt - i) / 200.0)
		out[i] = tanh((lp / sqrt(p[2]) * p[1] * 0.7 + s * p[5] * 0.7) * e * p[7]) * 0.8
	write(n, out)

func tread(n: int) -> void:
	## A boot on a hard floor: the heel, then the sole. The crackle between 1 and 5 kHz tells the ears where it is.
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + n
	var cnt := int(0.19 * SR)
	var out := PackedFloat32Array()
	out.resize(cnt)
	var knock := rng.randf_range(170, 230)
	var toe := rng.randf_range(0.055, 0.075)
	var hi := 0.0
	var lo := 0.0
	var top := 0.0
	for i in cnt:
		var t := float(i) / SR
		var x := rng.randf_range(-1, 1)
		hi += (x - hi) * 0.72
		lo += (hi - lo) * 0.24
		var u := t - toe
		var heel := exp(-t * 75) * minf(1, t * 1500)
		var sole := exp(-u * 48) * minf(1, u * 700) * 0.6 if u > 0 else 0.0
		var s := (hi - lo) * (heel * 1.5 + sole * 1.3) + sin(TAU * knock * t) * exp(-t * 48) * 0.65 + sin(TAU * (62 * t + 1.1 * (1 - exp(-t * 40)))) * exp(-t * 26) * 0.6
		if u > 0: s += sin(TAU * knock * 1.35 * u) * exp(-u * 60) * 0.3
		out[i] = tanh(s * 1.7) * minf(1, (cnt - i) / 300.0)
		top = maxf(top, absf(out[i]))
	for i in cnt: out[i] *= 0.95 / top
	write("step%d" % n, out)

func jet() -> void:
	var out := PackedFloat32Array()
	out.resize(SR)
	var rng := RandomNumberGenerator.new()
	var lp := 0.0
	for i in SR:
		lp += (rng.randf_range(-1, 1) - lp) * 0.12
		out[i] = lp * 1.6 + sin(i * TAU * 70 / SR) * 0.15
	write("jet", out, true)

func loop(n: String, secs: float, f: Callable) -> void:
	## The end fades into the beginning, so the loop has no click.
	var cnt := int(secs * SR)
	var fade := SR / 2
	var raw := PackedFloat32Array()
	raw.resize(cnt + fade)
	for i in cnt + fade: raw[i] = f.call(i)
	for i in fade: raw[i] = lerpf(raw[cnt + i], raw[i], float(i) / fade)
	raw.resize(cnt)
	write(n, raw, true)

func rain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var st := [0.0, 0.0, 0.0]
	loop("rain", 4.0, func(_i):
		var x := rng.randf_range(-1, 1)
		st[0] += (x - st[0]) * 0.45
		st[1] += (st[0] - st[1]) * 0.03
		if rng.randf() < 0.002: st[2] = rng.randf_range(0.2, 0.6)
		st[2] *= 0.985
		return (st[0] - st[1]) * 0.55 + st[2] * x * 0.6)

func rumble() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var st := [0.0, 0.0]
	loop("rumble", 4.0, func(i):
		st[0] += (rng.randf_range(-1, 1) - st[0]) * 0.035
		st[1] += (st[0] - st[1]) * 0.05
		return tanh((st[1] * 9.0 + sin(i * TAU * 31 / SR) * 0.25) * (1.2 + 0.5 * sin(i * TAU * 1.5 / SR))) * 0.85)

func song() -> void:
	## Eight bars of grimy industrial groove at 112 bpm, looped.
	var beat := 60.0 / 112.0
	var six := int(beat / 4 * SR)
	var steps := 128
	var out := PackedFloat32Array()
	out.resize(six * steps)
	var riff := [0, -1, 0, 12, 0, -1, 3, -1, 0, -1, 0, 10, -1, 5, 3, 1]
	var root := [0, 0, 0, 0, -4, -4, -2, -2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s in steps:
		var bar := s / 16
		var q := s % 16
		var note: int = riff[q]
		var hz := 55.0 * pow(2, (note + root[bar]) / 12.0)
		var kick := q in [0, 6, 8] or (q == 14 and bar % 2 == 1)
		var snare := q in [4, 12]
		var lp := 0.0
		var pad := 220.0 * pow(2, (root[bar] + [0, 3, 7, 10][(s / 2) % 4]) / 12.0)
		for i in six:
			var t := float(i) / SR
			var v := 0.0
			if note >= 0:
				var saw := fposmod(t * hz, 1.0) * 2 - 1 + fposmod(t * hz * 1.007, 1.0) * 2 - 1
				lp += (saw - lp) * (0.05 + 0.25 * exp(-t * 18))
				v += tanh(lp * 1.6) * 0.32 * exp(-t * 5)
			if kick: v += sin(TAU * (45 * t + 6 * (1 - exp(-t * 35)))) * exp(-t * 12) * 0.7
			if snare: v += rng.randf_range(-1, 1) * exp(-t * 18) * 0.35 + sin(t * TAU * 190) * exp(-t * 25) * 0.25
			if q % 2 == 0: v += rng.randf_range(-1, 1) * exp(-t * 90) * 0.12
			if bar >= 4: v += sin(TAU * pad * t) * 0.06 * exp(-t * 6)
			out[s * six + i] = v * 0.75 * minf(1.0, (six - i) / 60.0)
	write("music", out, true)
