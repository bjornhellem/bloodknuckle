extends Node
## Player settings, stored in user://settings.cfg
const PATH := "user://settings.cfg"
var player_name := "Player"
var sens := 0.25
var fov := 95.0
var fighter := 0
var volume := 0.8
var music := 0.5
var song := "mix"     # or the name of one track, which then always plays
var quality := 1     # 0 low, 1 medium, 2 high
var fullscreen := false
var steady := true   # lower the 3D resolution when frames arrive late
var bots := 4
var bot_skill := 1
var claude := false  # let Claude steer one arena bot
var frag_limit := 20
var arena := "scrapyard"   # or "random"
var rotate := true         # the next map after every round
var chaos := true          # storms, blackouts and other surprises in deathmatch
var chaos_every := 75      # seconds of peace between two of them, on average
var sniper := false        # snipers only, on their own map
var dice := false          # my own fighter is rolled
var dice_all := false      # house rule: everybody rolls
var own := {}        # saved values that the command line covers for this run only: key -> [saved, given]
var args := {}       # command line: --key=value after "--"
const SAVED := ["player_name", "sens", "fov", "fighter", "volume", "music", "song", "quality", "steady", "fullscreen", "bots", "bot_skill", "claude", "frag_limit", "arena", "rotate", "chaos", "chaos_every", "sniper", "dice", "dice_all"]

func _enter_tree() -> void:
	var given := OS.get_cmdline_user_args()
	if OS.has_feature("template"):   # finished builds take options without the "--" in front
		given = OS.get_cmdline_args() + given
	if OS.has_feature("dedicated_server"): args["server"] = "1"
	for a in given:
		if not a.begins_with("--"): continue
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var c := ConfigFile.new()
	if not args.has("test") and c.load(PATH) == OK:
		for k in SAVED:
			var v = c.get_value("cfg", k, get(k))
			if typeof(v) == typeof(get(k)):
				set(k, v)
	var saved := [player_name, fighter]
	if args.has("fighter"):
		fighter = int(args.fighter)
	fighter = clampi(fighter, 0, Defs.FIGHTERS.size() - 1)
	if arena != "random" and not Defs.ARENAS.has(arena): arena = "scrapyard"
	if args.has("name"):
		player_name = args.name
	player_name = Defs.clean(player_name, 16)
	if args.has("name"): own.player_name = [saved[0], player_name]
	if args.has("fighter"): own.fighter = [saved[1], fighter]
	if args.has("quality"):
		own.quality = [quality, int(args.quality)]
		quality = int(args.quality)

func rule(key: String) -> bool:
	## A yes/no house rule; the command line wins: --chaos --chaos=off
	var v: String = str(args.get(key, "1" if get(key) else "0"))
	return not v in ["0", "off", "no", "false"]

func to_save(k: String):
	return own[k][0] if own.has(k) and get(k) == own[k][1] else get(k)

func save() -> void:
	if args.has("test"):
		return
	var c := ConfigFile.new()
	for k in SAVED:
		c.set_value("cfg", k, to_save(k))
	c.save(PATH)
