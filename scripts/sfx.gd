extends Node
## Fire-and-forget sound playback with a small voice pool.
var bank := {}
var pool3: Array[AudioStreamPlayer3D] = []
var pool: Array[AudioStreamPlayer] = []
var i3 := 0
var i2 := 0
var music: AudioStreamPlayer
var off := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	off = DisplayServer.get_name() == "headless"
	if off:
		return
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7
		p.max_distance = 70
		add_child(p)
		pool3.append(p)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music = AudioStreamPlayer.new()
	add_child(music)
	apply()

func apply() -> void:
	if off:
		return
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Cfg.volume, 0.0001)))
	music.volume_db = linear_to_db(maxf(Cfg.music * 0.5, 0.0001))

func stream(n: String) -> AudioStream:
	if not bank.has(n):
		var p := "res://assets/snd/%s.res" % n
		bank[n] = load(p) if ResourceLoader.exists(p) else null
	return bank[n]

func at(n: String, pos: Vector3, vol := 0.0, vary := 0.08) -> void:
	if off or stream(n) == null:
		return
	var p := pool3[i3]
	i3 = (i3 + 1) % pool3.size()
	p.stream = stream(n)
	p.global_position = pos
	p.volume_db = vol
	p.pitch_scale = randf_range(1 - vary, 1 + vary)
	p.play()

func ui(n: String, vol := 0.0, vary := 0.05) -> void:
	if off or stream(n) == null:
		return
	var p := pool[i2]
	i2 = (i2 + 1) % pool.size()
	p.stream = stream(n)
	p.volume_db = vol
	p.pitch_scale = randf_range(1 - vary, 1 + vary)
	p.play()

func play_music(n: String) -> void:
	if off:
		return
	if n == "":
		music.stop()
	elif not music.playing:
		music.stream = stream(n)
		music.play()
