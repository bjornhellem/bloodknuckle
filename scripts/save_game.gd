class_name SaveGame
## Single-player saves, stored as plain engine variants (no objects, so files cannot run code).
const SLOTS := ["auto", "quick", "slot1", "slot2", "slot3", "slot4", "slot5"]

static func path(slot: String) -> String:
	return "user://%s/%s.sav" % ["test_saves/%s" % Cfg.args.get("test", "x").validate_filename() if Cfg.args.has("test") or Cfg.args.has("shot") or Cfg.args.has("perf") else "saves", slot]

static func write(slot: String, data: Dictionary) -> bool:
	data.when = Time.get_datetime_string_from_system(false, true)
	DirAccess.make_dir_recursive_absolute(path(slot).get_base_dir())
	# Write beside the old save and swap, so a crash cannot destroy it.
	var tmp := path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(data)
	f.close()
	return DirAccess.rename_absolute(tmp, path(slot)) == OK

static func read(slot: String) -> Dictionary:
	var f := FileAccess.open(path(slot), FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var d = f.get_var()
	return d if d is Dictionary and d.get("v") == 1 else {}

static func newest() -> String:
	var best := ""
	var t := 0
	for s in SLOTS:
		if FileAccess.file_exists(path(s)) and FileAccess.get_modified_time(path(s)) >= t:
			t = FileAccess.get_modified_time(path(s))
			best = s
	return best
