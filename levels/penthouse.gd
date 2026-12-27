extends RefCounted
## Level 3. Plaza -> lobby (red) -> lift -> offices (switch, blue) -> lift -> suite (yellow) -> roof and the Landlord.

static func build(l: LevelData) -> void:
	l.setup("PENTHOUSE", 102, 70)
	l.fog = Color(0.17, 0.08, 0.17)
	l.sector("plaza", 0, 16, "concrete", "stone")
	l.sector("hedge", 1.1, 16, "rock", "concrete", "", {st="concrete"})
	l.sector("door", 0, 3, "metal", "metal", "metal")
	l.sector("lobby", 0, 7, "marble", "stone", "ceiling")
	l.sector("desk", 1.1, 7, "wood", "wood", "ceiling", {st="wood"})
	l.sector("guard", 0, 3.5, "tile", "panel", "ceiling")
	l.sector("hole", 0, 2.6, "rock", "rock", "rock")
	l.sector("stash", 0, 3.5, "rock", "rock", "rock")
	l.sector("lift", 0, 3, "carpet", "metal", "metal")
	l.sector("office", 0, 3.75, "carpet", "panel", "ceiling")
	l.sector("cube", 0.85, 3.75, "wood", "panel", "ceiling", {st="panel"})
	l.sector("board", 0, 4.5, "wood", "wallpaper", "ceiling")
	l.sector("table", 0.85, 4.5, "wood", "wood", "ceiling", {st="wood"})
	l.sector("servers", 0, 4.5, "plate", "metal", "metal")
	l.sector("rack", 2.9, 4.5, "metal", "server", "metal", {st="server"})
	l.sector("suite", 0, 6, "marble", "wallpaper", "ceiling")
	l.sector("lounge", 0.4, 6, "carpet", "wallpaper", "ceiling", {st="wood"})
	l.sector("pool", -2.5, 6, "tile", "tile", "ceiling", {water=-0.3, st="tile"})
	l.sector("bar", 1.15, 6, "marble", "wood", "ceiling", {st="wood"})
	l.sector("bedroom", 0, 4.5, "carpet", "wallpaper", "ceiling")
	l.sector("bed", 0.6, 4.5, "carpet", "carpet", "ceiling", {st="wood"})
	l.sector("stairhall", 0, 4, "concrete", "concrete", "ceiling")
	l.sector("roof", 0, 10, "asphalt", "brick", "", {parapet=1.1})
	l.sector("shaft", 0, 10, "asphalt", "brick", "")   # full-height walls that hide the rest of the building
	l.sector("pad", 0, 10, "plate", "brick", "")
	l.sector("vents", 1.6, 10, "metal", "metal", "", {st="metal"})

	# Plaza and lobby
	l.rect("plaza", 2, 2, 20, 12)
	l.rect("hedge", 5, 5, 3, 2)
	l.rect("hedge", 16, 5, 3, 2)
	l.rect("hedge", 10, 8, 4, 1)
	l.rect("door", 11, 14, 2, 2)
	l.rect("lobby", 4, 16, 16, 14)
	for p in [[7, 19], [15, 19], [7, 25], [15, 25]]:
		l.rect("", p[0], p[1], 2, 2)
	l.rect("desk", 10, 22, 4, 1)
	l.rect("door", 20, 21, 2, 1)
	l.rect("guard", 22, 18, 7, 7)
	l.rect("hole", 29, 24, 1, 1)
	l.rect("stash", 30, 23, 3, 3)
	l.rect("door", 11, 30, 2, 1)
	l.rect("lift", 10, 31, 4, 3)
	# Offices
	l.rect("lift", 10, 37, 4, 3)
	l.rect("door", 11, 40, 2, 1)
	l.rect("office", 2, 41, 32, 21)
	for z in [44, 49, 54, 58]:
		for x in [4, 9, 16, 21, 27]:
			l.rect("cube", x, z, 3, 1)
			if (x + z) % 2 == 0: l.rect("cube", x, z + 1, 1, 1)
	l.rect("door", 34, 46, 2, 1)
	l.rect("board", 36, 41, 12, 10)
	l.rect("table", 39, 45, 6, 2)
	l.rect("door", 34, 57, 2, 1)
	l.rect("servers", 36, 53, 12, 9)
	for z in [54, 57, 60]:
		l.rect("rack", 38, z, 3, 1)
		l.rect("rack", 43, z, 3, 1)
	l.rect("door", 17, 62, 2, 1)
	l.rect("lift", 16, 63, 4, 3)
	# Suite
	l.rect("lift", 40, 2, 4, 3)
	l.rect("door", 41, 5, 2, 1)
	l.rect("suite", 30, 6, 24, 16)
	l.rect("lounge", 31, 14, 5, 7)
	l.rect("pool", 38, 11, 8, 6)
	l.rect("bar", 48, 8, 1, 5)
	l.rect("hole", 29, 9, 1, 1)
	l.rect("stash", 25, 8, 4, 4)
	l.rect("door", 54, 10, 2, 1)
	l.rect("bedroom", 56, 6, 8, 10)
	l.rect("bed", 61, 9, 3, 3)
	l.rect("door", 50, 22, 2, 2)
	l.rect("stairhall", 48, 24, 16, 3)
	l.rect("door", 64, 25, 2, 1)
	# Roof
	l.rect("roof", 66, 10, 32, 32)
	l.rect("shaft", 66, 10, 1, 32)
	l.rect("shaft", 66, 10, 9, 1)
	l.rect("shaft", 66, 41, 14, 1)
	l.rect("pad", 77, 21, 10, 10)
	for p in [[70, 14], [92, 14], [70, 36], [92, 36], [81, 13], [81, 37], [71, 30], [92, 25]]:
		l.rect("vents", p[0], p[1], 2, 2)

	l.spawn(3, 12, -60)
	l.route = [["key", "red"], ["lift", 0], ["switch", "board"], ["key", "blue"], ["lift", 1], ["key", "yellow"], ["kill", "landlord"], ["exit", ""]]
	# --- Plaza
	for p in [[4, 4], [19, 4], [4, 12], [19, 12]]:
		l.thing("lamp", p[0], p[1], {col=Color(1, 0.8, 0.55)})
	l.thing("sign", 11.5, 13.45, {y=5.2, text="HARGROVE TOWER", col=Color(1, 0.75, 0.25), yaw=180, size=2.4})
	l.thing("sign", 11.5, 13.45, {y=3.9, text="LUXURY LIVING. TERMS APPLY.", col=Color(1, 0.4, 0.6), yaw=180, size=0.9})
	for p in [[6, 3], [17, 3], [2, 8], [21, 8]]:
		l.thing("plant", p[0], p[1])
	for p in [[14, 4, "suit"], [9, 11, "suit"], [19, 9, "scav"], [12, 6, "drone"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=90})
	l.thing("pickup", 3, 3, {kind="w_shotgun"})
	l.thing("pickup", 20, 3, {kind="a_shells"})
	l.thing("pickup", 20, 13, {kind="medbox"})
	# --- Lobby
	l.thing("door", 11, 14, {axis="z"})
	l.thing("door", 12, 14, {axis="z"})
	for p in [[11.5, 18], [5, 23], [18, 23], [11.5, 27]]:
		l.thing("light", p[0], p[1], {y=5.8, col=Color(1, 0.88, 0.65), e=3.2, r=14})
	l.thing("sign", 11.5, 29.45, {y=4.2, text="LIFTS", col=Color(0.4, 0.8, 1), yaw=180, size=1.6})
	l.thing("pc", 11, 22, {yaw=180})
	l.thing("pc", 13, 22, {yaw=180})
	for p in [[4, 16], [19, 16], [4, 29], [19, 29]]:
		l.thing("plant", p[0], p[1])
	l.thing("painting", 3.55, 22, {y=2.6, yaw=90})
	for p in [[11, 25, "suit"], [13, 25, "suit"], [5, 27, "suit"], [18, 18, "brute"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=0})
	l.thing("pickup", 5, 17, {kind="stim"})
	l.thing("pickup", 18, 28, {kind="a_chain"})
	# --- Guard room
	l.thing("door", 20, 21, {axis="x"})
	l.thing("light", 25, 21, {y=2.7, col=Color(0.6, 0.85, 1), e=2, r=10})
	l.thing("pickup", 27, 19, {kind="red_key"})
	l.thing("trigger", 27, 19, {sw=2, sd=2, group="lobby"})
	l.thing("monster", 25, 23, {kind="suit", yaw=90})
	for p in [[6, 23, "welder"], [17, 22, "suit"], [12, 19, "drone"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=-90, group="lobby"})
	l.thing("pickup", 23, 24, {kind="armor"})
	l.thing("pickup", 23, 18, {kind="w_chain"})
	l.thing("crack", 29, 24, {axis="x"})
	l.thing("pickup", 31, 24, {kind="w_rocket"})
	l.thing("pickup", 32, 23, {kind="atomic"})
	l.thing("light", 31, 24, {y=2.8, col=Color(1, 0.5, 0.2), e=1.5, r=7})
	l.thing("secret", 31, 24, {sw=3, sd=3})
	# --- Lift 1
	l.thing("door", 11, 30, {axis="z", key="red"})
	l.thing("door", 12, 30, {axis="z", key="red"})
	l.thing("lift", 11.5, 32.6, {yaw=180, to=[11.5, 38.2], face=180})
	l.thing("light", 11.5, 38, {y=2.3, col=Color(1, 0.93, 0.8), e=1.6, r=6})
	l.thing("door", 11, 40, {axis="z"})
	l.thing("door", 12, 40, {axis="z"})
	# --- Offices
	for x in [6, 14, 22, 30]:
		for z in [46, 56]:
			l.thing("light", x, z, {y=2.9, col=Color(0.85, 0.93, 1), e=2.2, r=11, flicker=x == 22 and z == 56})
	for z in [44, 49, 54, 58]:
		for x in [4, 9, 16, 21, 27]:
			l.thing("pc", x + 1, z, {yaw=180 if z % 4 else 0})
	l.thing("sign", 1.55, 51, {y=2.2, text="HANG IN THERE\nOR BE HANGED", col=Color(0.9, 0.9, 0.7), yaw=90, size=0.8})
	for p in [[7, 47, "suit"], [19, 47, "suit"], [30, 47, "suit"], [13, 52, "suit"], [25, 52, "brute"], [7, 56, "scav"], [30, 56, "suit"], [24, 60, "drone"], [14, 60, "drone"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=0})
	for p in [[2, 42, "medbox"], [33, 42, "a_shells"], [2, 61, "a_pipes"], [33, 61, "a_chain"], [14, 47, "stim"], [20, 52, "a_mines"], [25, 57, "medbox"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	l.thing("fountain", 33, 52, {yaw=-90})
	# Server room holds the switch, boardroom the key
	l.thing("door", 34, 57, {axis="x"})
	l.thing("sign", 33.45, 57, {y=3.3, text="SERVERS", col=Color(0.3, 1, 0.5), yaw=-90, size=0.5})
	for p in [[42, 55.5], [42, 58.6]]:
		l.thing("light", p[0], p[1], {y=3.7, col=Color(0.35, 0.6, 1), e=2.2, r=10})
	l.thing("switch", 47, 57, {yaw=-90, target="board", msg="The boardroom is unlocked"})
	for p in [[41.5, 56, "welder"], [46, 61, "suit"], [37, 61, "drone"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=90})
	l.thing("pickup", 47, 53, {kind="a_rockets"})
	l.thing("pickup", 47, 61, {kind="medkit"})
	l.thing("door", 34, 46, {axis="x", gate="board"})
	l.thing("sign", 33.45, 46, {y=3.3, text="BOARDROOM", col=Color(1, 0.75, 0.25), yaw=-90, size=0.5})
	l.thing("light", 41.5, 46, {y=3.6, col=Color(1, 0.8, 0.5), e=2.8, r=13})
	l.thing("painting", 47.45, 46, {y=2.4, yaw=-90})
	l.thing("pickup", 46.5, 45.5, {kind="blue_key"})
	l.thing("trigger", 46, 45.5, {sw=3, sd=3, group="meeting"})
	for p in [[38, 42, "suit", ""], [38, 49, "suit", ""], [31, 44, "brute", "meeting"], [32, 50, "suit", "meeting"], [37, 45, "welder", "meeting"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=90, group=p[3]})
	l.thing("pickup", 47, 41, {kind="armor"})
	# --- Lift 2
	l.thing("door", 17, 62, {axis="z", key="blue"})
	l.thing("door", 18, 62, {axis="z", key="blue"})
	l.thing("lift", 17.5, 64.6, {yaw=180, to=[41.5, 3.2], face=180})
	l.thing("light", 41.5, 3, {y=2.3, col=Color(1, 0.93, 0.8), e=1.6, r=6})
	l.thing("door", 41, 5, {axis="z"})
	l.thing("door", 42, 5, {axis="z"})
	# --- Suite
	for p in [[33, 9], [50, 9], [33, 18], [50, 18]]:
		l.thing("light", p[0], p[1], {y=4.8, col=Color(1, 0.8, 0.5), e=3.0, r=13})
	l.thing("light", 41.5, 13.5, {y=1.0, col=Color(0.2, 0.9, 1), e=2.6, r=10, bare=true})
	for p in [[36, 5.55, 0], [48, 5.55, 0], [38, 21.45, 180], [45, 21.45, 180]]:
		l.thing("painting", p[0], p[1], {y=2.6, yaw=p[2]})
	for p in [[30, 6], [53, 6], [30, 21], [53, 21]]:
		l.thing("plant", p[0], p[1])
	for p in [[35, 8, "suit"], [47, 15, "suit"], [33, 17, "brute"], [51, 12, "welder"], [44, 19, "suit"], [38, 9, "drone"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=0})
	for p in [[31, 20, "medbox"], [53, 14, "a_shells"], [49, 7, "a_chain"], [35, 21, "a_rockets"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	l.thing("pickup", 41.5, 13.5, {kind="atomic"})
	l.thing("crack", 29, 9, {axis="x"})
	for p in [[26, 8, "a_rockets"], [26, 11, "atomic"], [28, 11, "a_pipes"], [28, 8, "jetpack"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	l.thing("light", 26.5, 9.5, {y=2.8, col=Color(1, 0.5, 0.2), e=1.5, r=8})
	l.thing("secret", 26.5, 9.5, {sw=4, sd=4})
	l.thing("door", 54, 10, {axis="x"})
	l.thing("light", 59, 11, {y=3.5, col=Color(1, 0.35, 0.5), e=2.6, r=12})
	l.thing("painting", 63.45, 10, {y=2.6, yaw=-90})
	l.thing("pickup", 60, 14, {kind="yellow_key"})
	l.thing("trigger", 60, 14, {sw=4, sd=3, group="suite"})
	l.thing("pickup", 57, 7, {kind="medbox"})
	l.thing("monster", 58, 8, {kind="brute", yaw=90})
	for p in [[52, 10, "suit"], [50, 14, "suit"], [47, 9, "drone"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=-90, group="suite"})
	# --- Up to the roof
	l.thing("door", 50, 22, {axis="z", key="yellow"})
	l.thing("door", 51, 22, {axis="z", key="yellow"})
	for x in [51, 60]:
		l.thing("light", x, 25, {y=3.1, col=Color(1, 0.3, 0.2), e=2, r=9, flicker=x == 60})
	l.thing("sign", 57, 23.55, {y=2.4, text="ROOF: MANAGEMENT ONLY", col=Color(1, 0.3, 0.2), yaw=0, size=0.8})
	for p in [[53, 26, "armor"], [55, 26, "medbox"], [57, 26, "medkit"], [59, 26, "a_rockets"], [61, 26, "a_chain"], [62, 24, "a_shells"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	# --- The Landlord
	l.thing("door", 64, 25, {axis="x"})
	for p in [[69, 12], [94, 12], [69, 39], [94, 39]]:
		l.thing("lamp", p[0], p[1], {col=Color(1, 0.7, 0.4)})
	for i in 8:
		l.thing("light", 81.5 + cos(i * PI / 4) * 5.4, 25.5 + sin(i * PI / 4) * 5.4, {y=0.1, col=Color(1, 0.2, 0.15) if i % 2 else Color(0.3, 0.7, 1), e=1.4, r=5, bare=true})
	l.thing("light", 81.5, 25.5, {y=9.0, col=Color(0.75, 0.8, 1), e=5, r=26, bare=true})
	l.thing("monster", 84, 25.5, {kind="landlord", yaw=90})
	for p in [[67, 11, "a_rockets"], [97, 11, "a_rockets"], [67, 41, "a_rockets"], [97, 41, "a_rockets"], [81, 11, "medbox"], [81, 41, "medbox"], [97, 25, "atomic"], [67, 33, "a_chain"], [97, 33, "a_chain"],
			[75, 11, "a_shells"], [89, 41, "a_chain"], [75, 41, "medbox"], [89, 11, "medbox"], [97, 18, "armor"], [67, 18, "w_rocket"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	l.thing("car", 95, 29.5, {yaw=90, col=Color(0.75, 0.05, 0.04)})
	l.thing("sign", 97.3, 29.5, {y=3.2, text="IMPOUND LOT", col=Color(1, 0.75, 0.2), yaw=-90, size=1.4})
	l.thing("exit", 97.2, 27, {yaw=-90, need="landlord"})
	# Added in 0.3. Saves refer to things by number, so new ones go last.
	for p in [[36, 19, "w_rail"], [62, 26, "a_slugs"], [88, 41, "a_slugs"], [88, 11, "a_slugs"], [3, 61, "w_nade"], [60, 24, "a_nades"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
