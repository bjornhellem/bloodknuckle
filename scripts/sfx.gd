extends Node
## Fire-and-forget sound playback with a small voice pool.
var bank := {}
var pool3: Array[AudioStreamPlayer3D] = []
var pool: Array[AudioStreamPlayer] = []
var feet: Array[AudioStreamPlayer3D] = []   # footsteps have their own voices, so gunfire cannot cut them off
var i3 := 0
var i_feet := 0
var i2 := 0
var music: AudioStreamPlayer
var off := false
## Tracks and how often each is played through before the next one. "landlord" is for the boss.
const MIX := {eviction=1, foreclosure=1, landlord=1, music=4}
var track := ""       # what was asked for: "", "mix" or the name of one track
var playing := ""
var left := 0.0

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
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 10
		p.max_distance = 60
		p.max_db = 0
		p.panning_strength = 1.6   # the project halves it, which is vague in headphones
		p.attenuation_filter_cutoff_hz = 20500   # stays crisp far away
		add_child(p)
		feet.append(p)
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
	music.volume_db = linear_to_db(maxf(Cfg.music * 0.5, 0.0001)) - (0.0 if playing == "music" else 4.0)   # the metal is mixed louder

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

func tread(pos: Vector3, vol: float, pitch: float) -> void:
	## Somebody else's footstep.
	if off: return
	var p := feet[i_feet]
	i_feet = (i_feet + 1) % feet.size()
	p.stream = stream("step%d" % (randi() % 4))
	p.global_position = pos
	p.volume_db = vol
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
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

static func chosen(n: String) -> String:
	## The track picked in the options goes before everything the game asks for, the boss included.
	return Cfg.song if n != "" and MIX.has(Cfg.song) else n

func play_music(n: String) -> void:
	if off:
		return
	n = chosen(n)
	if n == track: return
	track = n
	if n == "":
		music.stop()
	elif n == "mix": next_track()
	else: start(n)

func start(n: String) -> void:
	playing = n
	music.stream = stream(n)
	if music.stream == null: return
	left = music.stream.get_length() * MIX.get(n, 1)
	apply()
	music.play()

static func pick(last: String) -> String:
	return MIX.keys().filter(func(k): return k != last).pick_random()

func next_track() -> void:
	if off: return
	track = "mix"
	start(pick(playing))

func _process(dt: float) -> void:
	if track != "mix": return
	left -= dt
	if left <= 0: next_track()
