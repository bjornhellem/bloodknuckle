extends SceneTree
## Turns the .wav files that tools/metal.cpp made (folder after "--") into compressed loops in assets/snd.
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() != "wav": continue
		var s := AudioStreamWAV.load_from_file(dir.path_join(f), {"compress/mode": 2, "edit/loop_mode": 2})
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(round(s.get_length() * s.mix_rate))
		ResourceSaver.save(s, "res://assets/snd/%s" % f.replace(".wav", ".res"), ResourceSaver.FLAG_COMPRESS)
		print("%s %.1f s, stereo %s, format %d, loop to %d" % [f, s.get_length(), s.stereo, s.format, s.loop_end])
	quit()
