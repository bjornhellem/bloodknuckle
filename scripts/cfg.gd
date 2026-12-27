extends Node
## Player settings, stored in user://settings.cfg
const PATH := "user://settings.cfg"
var player_name := "Player"
var sens := 0.25
var fov := 95.0
var fighter := 0
var volume := 0.8
var music := 0.5
var quality := 1     # 0 low, 1 medium, 2 high
var fullscreen := false
var steady := true   # lower the 3D resolution when frames arrive late
var bots := 4
var bot_skill := 1
var claude := false  # let Claude steer one arena bot
var frag_limit := 20
var args := {}       # command line: --key=value after "--"
const SAVED := ["player_name", "sens", "fov", "fighter", "volume", "music", "quality", "steady", "fullscreen", "bots", "bot_skill", "claude", "frag_limit"]

func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var c := ConfigFile.new()
	if not args.has("test") and c.load(PATH) == OK:
		for k in SAVED:
			var v = c.get_value("cfg", k, get(k))
			if typeof(v) == typeof(get(k)):
				set(k, v)
	if args.has("fighter"):
		fighter = int(args.fighter)
	fighter = clampi(fighter, 0, Defs.FIGHTERS.size() - 1)
	if args.has("name"):
		player_name = args.name
	player_name = Defs.clean(player_name, 16)

func save() -> void:
	if args.has("test"):
		return
	var c := ConfigFile.new()
	for k in SAVED:
		c.set_value("cfg", k, get(k))
	c.save(PATH)
