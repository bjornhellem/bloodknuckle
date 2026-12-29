class_name Updater extends Node
## Finds the newest release on GitHub, checks it, puts it in place of this one and starts it.
## SECURITY: the download address is built here from a strict version number, never taken from the reply.
## Nothing is installed unless its size and SHA-256 are the ones GitHub lists for that file.
signal progress(text: String)
const REPO := "bjornhellem/bloodknuckle"
const MAX_SIZE := 1 << 30
var latest := ""
var size := 0
var digest := ""
var trial := ""        # a server on this very computer, for tests/update.sh
var http: HTTPRequest = null
var busy := false
var place := ""         # where the new version was put

func _init(p_trial := "") -> void:
	if RegEx.create_from_string("^http://127\\.0\\.0\\.1:\\d{1,5}\\z").search(p_trial): trial = p_trial
	process_mode = PROCESS_MODE_ALWAYS

static func parse(tag: String) -> String:
	## "v1.2.3" -> "1.2.3"; anything else -> "".
	var r := RegEx.create_from_string("^v?(\\d{1,4}\\.\\d{1,4}\\.\\d{1,4})\\z").search(tag)
	return r.get_string(1) if r else ""

static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in 3:
		if int(x[i]) != int(y[i]): return int(x[i]) > int(y[i])
	return false

static func system() -> String:
	return {"macOS": "macos", "Windows": "windows-x64", "Linux": "linux-x64"}.get(OS.get_name(), "")

static func file_for(v: String) -> String:
	return "BloodKnuckle-%s-%s.%s" % [v, system(), "tar.gz" if system().begins_with("linux") else "zip"]

static func finished_build() -> bool:
	return OS.has_feature("template") and system() != "" and (OS.get_name() != "Linux" or OS.has_feature("x86_64"))

static func installed() -> String:
	## What gets replaced: the program, or on a Mac the whole app.
	var exe := OS.get_executable_path()
	return exe.get_base_dir().get_base_dir().get_base_dir() if OS.get_name() == "macOS" else exe

static func tidy(trash := true) -> void:
	## After an update: the previous version is no longer running, so it can go.
	if not finished_build(): return
	var old := installed() + ".old"
	if FileAccess.file_exists(old): DirAccess.remove_absolute(old)
	elif old.ends_with(".app.old") and DirAccess.dir_exists_absolute(old):
		if trash: OS.move_to_trash(old)
		else: wipe(old)

func fetch(url: String, to := "") -> Array:
	## [ok, body]. Large files go straight to disk.
	http = HTTPRequest.new()
	http.timeout = 0.0 if to else 15.0
	http.use_threads = true
	http.download_file = to
	http.body_size_limit = size + 1 if to else 1 << 21
	add_child(http)
	var r := http.request(url, ["Accept: application/vnd.github+json"] if to == "" else [])
	var out := [false, PackedByteArray()]
	if r == OK:
		var a: Array = await http.request_completed
		out = [a[0] == HTTPRequest.RESULT_SUCCESS and a[1] == 200, a[3]]
		if a[1] == 404: out[1] = "none".to_utf8_buffer()
	http.queue_free()
	http = null
	return out

func check() -> String:
	## "" when a newer version is ready to be installed, otherwise what to tell the player.
	latest = ""
	var r := await fetch(trial + "/latest.json" if trial else "https://api.github.com/repos/%s/releases/latest" % REPO)
	if not r[0]: return "Nothing has been released yet." if r[1].get_string_from_utf8() == "none" else "Could not reach GitHub. Are you online?"
	var d = JSON.parse_string(r[1].get_string_from_utf8())
	if not d is Dictionary: return "GitHub gave an answer that makes no sense."
	return read(d)

func read(d: Dictionary) -> String:
	var v := parse(str(d.get("tag_name", "")))
	if v == "": return "GitHub gave an answer that makes no sense."
	if not newer(v, Defs.VERSION): return "You have the latest version."
	var assets = d.get("assets")
	if assets is Array:
		for a in assets:
			if not a is Dictionary or a.get("name") != file_for(v): continue
			var h := str(a.get("digest", ""))
			var n := int(a.get("size", 0)) if a.get("size") is float else 0
			if RegEx.create_from_string("^sha256:[0-9a-f]{64}\\z").search(h) and n > 0 and n < MAX_SIZE:
				latest = v
				size = n
				digest = h.trim_prefix("sha256:")
				return ""
	return "Version %s is out, but not for this computer yet." % v

func _process(_dt: float) -> void:
	if http and http.download_file != "" and size > 0:
		progress.emit("Downloading %s: %d%%" % [latest, http.get_downloaded_bytes() * 100 / size])

const SIGNED := "-R=anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] and certificate leaf[subject.OU] = T2CZ3GSEG5"   # Developer ID
func run(program: String, args: Array) -> bool:
	## Arguments go directly to the program, not through a shell.
	var pid := OS.create_process(program, args)
	if pid <= 0: return false
	while OS.is_process_running(pid): await get_tree().create_timer(0.1).timeout
	return OS.get_process_exit_code(pid) == 0

func install() -> String:
	## "" when the new version is in place and only a restart is left, otherwise what went wrong.
	if busy or latest == "": return "Nothing to install."
	if not finished_build(): return "This is the source version. Get the new one with git pull."
	busy = true
	var out := await replace()
	busy = false
	return out

func replace() -> String:
	var here := installed()
	if "/AppTranslocation/" in here: return "macOS runs new downloads from a locked place.\nMove BloodKnuckle to Applications, open it from there and try again."
	var stage := here.get_base_dir().path_join(".bloodknuckle-update-%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(stage) != OK: return "No permission to change files in\n" + here.get_base_dir()
	var why := await unpack(here, stage)
	sweep(stage)
	return why

func unpack(here: String, stage: String) -> String:
	var name_ := file_for(latest)
	var pack := stage.path_join(name_)
	var r := await fetch("%s/%s" % [trial if trial else "https://github.com/%s/releases/download/v%s" % [REPO, latest], name_], pack)
	if not r[0]: return "The download failed. Try again."
	progress.emit("Checking the download")
	await get_tree().process_frame
	var f := FileAccess.open(pack, FileAccess.READ)
	if f == null or f.get_length() != size: return "The download is incomplete. Try again."
	f.close()
	if FileAccess.get_sha256(pack) != digest: return "The download does not match what GitHub lists, so it was not installed."
	progress.emit("Installing")
	await get_tree().process_frame
	var folder := "BloodKnuckle-%s-%s" % [latest, system()]
	var fresh := stage.path_join(folder).path_join(here.get_file() if OS.get_name() != "macOS" else "BloodKnuckle.app")
	match OS.get_name():
		"macOS":
			if not await run("/usr/bin/ditto", ["-x", "-k", pack, stage]): return "Could not unpack the new version."
			if not await run("/usr/bin/codesign", ["--verify", "--deep", "--strict", fresh]): return "The new version is damaged, so it was not installed."
			# A signed game only makes way for one signed by the same developer. Home-made builds are not signed.
			if await run("/usr/bin/codesign", ["--verify", SIGNED, here]) and not await run("/usr/bin/codesign", ["--verify", SIGNED, fresh]):
				return "The new version is not signed by the maker of the game, so it was not installed."
		"Linux":
			fresh = stage.path_join(folder).path_join("BloodKnuckle")
			if not await run("/usr/bin/env", ["tar", "-xzf", pack, "-C", stage, folder + "/BloodKnuckle"]): return "Could not unpack the new version."
		"Windows":
			var z := ZIPReader.new()
			if z.open(pack) != OK: return "Could not unpack the new version."
			var data := z.read_file(folder + "/BloodKnuckle.exe")
			z.close()
			fresh = stage.path_join("BloodKnuckle.exe")
			var w := FileAccess.open(fresh, FileAccess.WRITE)
			if data.is_empty() or w == null or not w.store_buffer(data): return "Could not unpack the new version."
			w.close()
	if not FileAccess.file_exists(fresh) and not DirAccess.dir_exists_absolute(fresh): return "The new version is incomplete."
	# A running program may be renamed, also on Windows, but not overwritten.
	var old := here + ".old"
	tidy()
	if DirAccess.rename_absolute(here, old) != OK: return "No permission to replace the game."
	if DirAccess.rename_absolute(fresh, here) != OK:
		DirAccess.rename_absolute(old, here)
		return "Could not put the new version in place. The old one is still here."
	place = here
	return ""

func sweep(stage: String) -> void:
	## Only the folder made above, by name. Links are removed, never followed.
	if not stage.get_file().begins_with(".bloodknuckle-update-"): return
	wipe(stage)

static func wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	d.include_hidden = true
	for n in d.get_files(): d.remove(n)
	for n in d.get_directories():
		if d.is_link(n): d.remove(n)
		else: wipe(dir.path_join(n))
	DirAccess.remove_absolute(dir)

func restart(args := PackedStringArray()) -> void:
	# Not set_restart_on_exit: a running program that was renamed would start its old self again.
	if OS.get_name() == "macOS":
		var how := ["-n"]
		if args: how.append_array(["--env", "HOME=" + OS.get_environment("HOME")])   # the rehearsal has its own home
		OS.create_process("/usr/bin/open", how + [place, "--args"] + Array(args))
	else: OS.create_process(place, args)
	get_tree().quit()

func rehearse() -> void:
	## tests/update.sh: the whole thing without a menu, from a server on this computer.
	progress.connect(func(t): if not t.begins_with("Down"): print("[update] " + t))
	var why := await check()
	if why == "": why = await install()
	print("[update] " + ("installed " + latest if why == "" else "FAILED: " + why))
	if why: get_tree().quit(1)
	else: restart(["--headless", "--updated"])
