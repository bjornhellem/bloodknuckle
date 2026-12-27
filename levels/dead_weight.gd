extends RefCounted
## Level 2. Container yard -> customs office (red) -> freezer -> rendering hall (blue) -> control room -> dock.

static func build(l: LevelData) -> void:
	l.setup("DEAD WEIGHT", 66, 66)
	l.fog = Color(0.08, 0.13, 0.17)
	l.sector("yard", 0, 14, "asphalt", "concrete")
	l.sector("box1", 2.6, 14, "container", "container", "", {st="container"})
	l.sector("box2", 5.2, 14, "container2", "container2", "", {st="container2"})
	l.sector("box3", 2.6, 14, "container2", "container2", "", {st="container2"})
	l.sector("hop", 1.3, 14, "crate", "crate", "", {st="crate"})
	l.sector("door", 0, 3, "metal", "metal", "metal")
	l.sector("office", 0, 3.75, "wood", "panel", "ceiling")
	l.sector("desk", 0.9, 3.75, "wood", "wood", "ceiling", {st="wood"})
	l.sector("hole", 0, 2.6, "rock", "rock", "rock")
	l.sector("stash", 0, 3.5, "rock", "rock", "rock")
	l.sector("cold", 0, 5, "goretile", "goretile", "ceiling")
	l.sector("slab", 0.9, 5, "metal", "goretile", "ceiling", {st="metal"})
	l.sector("vent", 0, 1.25, "metal", "metal", "metal")
	l.sector("hall", 0, 9, "plate", "rust", "rust")
	l.sector("vat", -1.2, 9, "lava", "rust", "rust", {st="rust", hurt=9})
	l.sector("bridge", 0, 9, "caution", "rust", "rust", {st="rust"})
	l.sector("isle", 0.5, 9, "plate", "rust", "rust", {st="caution"})
	l.sector("tank", 4.5, 9, "metal", "rust", "rust", {st="metal"})
	l.sector("control", 0, 4, "tile", "panel", "ceiling")
	l.sector("dock", 0, 14, "concrete", "brick")
	l.sector("sea", -4, 14, "rock", "concrete", "", {water=-0.8, st="concrete"})
	l.sector("pier", 0, 14, "wood", "wood", "", {st="wood"})
	l.sector("tunnel", -4, -1.0, "rock", "rock", "rock", {water=-0.8})
	l.sector("cavepool", -4, 3, "rock", "rock", "rock", {water=-0.8})
	l.sector("cave", -0.7, 3, "rock", "rock", "rock")

	l.rect("yard", 2, 2, 24, 20)
	for r in [[6, 6, 2, 5, 1], [6, 13, 5, 2, 2], [11, 3, 2, 6, 1], [15, 7, 6, 2, 3], [14, 12, 2, 6, 2], [18, 12, 5, 2, 1], [18, 17, 2, 4, 3], [23, 3, 2, 5, 2]]:
		l.rect("box%d" % r[4], r[0], r[1], r[2], r[3])
	l.rect("hop", 21, 7, 1, 1)
	l.rect("hop", 13, 5, 1, 1)
	l.rect("door", 5, 22, 1, 2)
	l.rect("office", 2, 24, 9, 9)
	l.rect("desk", 4, 27, 3, 1)
	l.rect("desk", 4, 30, 3, 1)
	l.rect("hole", 11, 28, 1, 1)
	l.rect("stash", 12, 27, 3, 3)
	l.rect("door", 26, 14, 2, 1)
	l.rect("cold", 28, 8, 18, 14)
	for r in [[31, 11, 4, 1], [38, 11, 4, 1], [31, 17, 4, 1], [38, 17, 4, 1]]:
		l.rect("slab", r[0], r[1], r[2], r[3])
	l.rect("vent", 43, 6, 1, 2)
	l.rect("cold", 41, 3, 5, 3)
	l.rect("door", 36, 22, 2, 2)
	l.rect("hall", 28, 24, 26, 20)
	l.rect("vat", 34, 28, 14, 11)
	l.rect("bridge", 34, 33, 5, 1)
	l.rect("isle", 39, 31, 4, 5)
	for r in [[30, 26, 2, 2], [50, 26, 2, 2], [30, 40, 2, 2], [50, 40, 2, 2]]:
		l.rect("tank", r[0], r[1], r[2], r[3])
	l.rect("door", 54, 33, 2, 1)
	l.rect("control", 56, 29, 7, 9)
	l.rect("door", 40, 44, 2, 2)
	l.rect("dock", 24, 46, 34, 10)
	l.rect("sea", 24, 56, 34, 8)
	l.rect("pier", 39, 56, 4, 6)
	for r in [[28, 48, 5, 2], [48, 50, 5, 2], [34, 52, 2, 3]]:
		l.rect("box1", r[0], r[1], r[2], r[3])
	l.rect("tunnel", 20, 60, 4, 1)
	l.rect("cavepool", 19, 58, 1, 5)
	l.rect("cave", 15, 58, 4, 5)

	l.spawn(3, 3, -135)
	l.route = [["key", "red"], ["key", "blue"], ["switch", "dock"], ["clear", "dock"], ["exit", ""]]
	# --- Yard
	for p in [[4, 10], [10, 11], [17, 4], [22, 10], [12, 20], [24, 20]]:
		l.thing("lamp", p[0], p[1], {col=Color(0.75, 0.9, 1)})
	l.thing("sign", 5, 21.45, {y=4.2, text="CUSTOMS\nNOTHING TO DECLARE", col=Color(0.3, 0.8, 1), yaw=180, size=1.0})
	l.thing("sign", 25.45, 14, {y=4.4, text="GRISTLE & SONS", col=Color(1, 0.2, 0.2), yaw=-90, size=1.7})
	for p in [[9, 9, "scav"], [10, 17, "scav"], [16, 10, "scav"], [21, 15, "scav"], [4, 18, "scav"], [18, 10, "drone"], [13, 10, "drone"], [22, 19, "brute"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=60})
	for p in [[3, 7, "a_pistol"], [12, 13, "a_shells"], [20, 7.5, "w_shotgun"], [11.5, 5, "jetpack"], [24, 10, "medbox"], [3, 20, "stim"], [17, 20, "a_chain"], [8, 13.5, "a_rockets"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	for p in [[9, 5], [17, 14], [23, 15], [8, 19]]:
		l.thing("barrel", p[0], p[1])
	# --- Customs office
	l.thing("door", 5, 22, {axis="z"})
	l.thing("light", 6, 28, {y=2.8, col=Color(1, 0.85, 0.6), e=2.4, r=12})
	l.thing("pc", 4.5, 27, {yaw=180})
	l.thing("pc", 5.5, 30, {})
	l.thing("plant", 10, 24.2)
	l.thing("pickup", 9, 31, {kind="red_key"})
	l.thing("trigger", 9, 31, {sw=3, sd=2, group="customs"})
	for p in [[3, 32, "scav", ""], [8, 29, "scav", ""], [3, 25, "scav", "customs"], [9, 25, "brute", "customs"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=180, group=p[3]})
	l.thing("pickup", 2, 28, {kind="a_pipes"})
	l.thing("pickup", 2, 32, {kind="medbox"})
	l.thing("crack", 11, 28, {axis="x"})
	l.thing("pickup", 13, 28, {kind="w_rocket"})
	l.thing("pickup", 14, 27, {kind="atomic"})
	l.thing("light", 13, 28, {y=2.8, col=Color(1, 0.5, 0.2), e=1.5, r=7})
	l.thing("secret", 13, 28, {sw=3, sd=3})
	# --- Freezer
	l.thing("door", 26, 14, {axis="x", key="red"})
	for p in [[32, 14], [41, 14], [36, 9.5], [36, 19.5]]:
		l.thing("light", p[0], p[1], {y=4.0, col=Color(0.7, 0.9, 1), e=2.6, r=13, flicker=p[0] == 41})
	for x in 6:
		for z in [9.4, 13.6, 14.9, 19.6]:
			l.thing("carcass", 30 + x * 2.7, z, {yaw=(x * 47 + int(z) * 31) % 360})
	for p in [[33, 9, "scav"], [43, 13, "welder"], [34, 20, "brute"], [44, 20, "scav"], [40, 9, "scav"], [37, 14, "brute"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=90})
	for p in [[29, 9, "a_shells"], [29, 21, "medbox"], [45, 9, "w_chain"], [45, 21, "a_chain"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	l.thing("pickup", 42, 4, {kind="atomic"})
	l.thing("pickup", 44, 4, {kind="armor"})
	l.thing("pickup", 45, 3, {kind="a_mines"})
	l.thing("light", 43, 4, {y=4.0, col=Color(0.3, 0.7, 1), e=1.8, r=8})
	l.thing("secret", 43, 4, {sw=5, sd=3})
	# --- Rendering hall
	l.thing("door", 36, 22, {axis="z"})
	l.thing("door", 37, 22, {axis="z"})
	for p in [[31, 33], [51, 33], [41, 26], [41, 41]]:
		l.thing("light", p[0], p[1], {y=7.4, col=Color(1, 0.8, 0.55), e=3.4, r=15})
	for p in [[36, 30], [45, 30], [36, 37], [45, 37]]:
		l.thing("light", p[0], p[1], {y=0.5, col=Color(1, 0.4, 0.08), e=3.0, r=10, bare=true})
	l.thing("sign", 41, 23.55, {y=5.6, text="RENDERING. MIND THE SOUP.", col=Color(1, 0.6, 0.1), yaw=0, size=1.7})
	for p in [[31, 30, "welder", ""], [51, 30, "scav", ""], [33, 42, "scav", ""], [47, 42, "brute", ""], [41, 30, "drone", ""], [52, 37, "scav", ""],
			[38, 26, "drone", "vat"], [44, 41, "drone", "vat"], [29, 33, "welder", "vat"], [29, 37, "scav", "vat"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=0, group=p[3]})
	l.thing("pickup", 41, 33, {kind="blue_key"})
	l.thing("trigger", 41, 33, {sw=3, sd=3, group="vat"})
	for p in [[29, 25, "a_shells"], [53, 25, "medbox"], [29, 43, "a_rockets"], [53, 43, "armor"], [41, 42, "a_chain"], [39.5, 31.5, "a_pipes"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	for p in [[32, 29], [49, 38], [44, 26]]:
		l.thing("barrel", p[0], p[1])
	# --- Control room
	l.thing("door", 54, 33, {axis="x", key="blue"})
	l.thing("light", 59, 33, {y=3.0, col=Color(0.5, 1, 0.7), e=2.2, r=11})
	l.thing("switch", 62, 33, {yaw=-90, target="dock", msg="The dock gate is open"})
	l.thing("sign", 62.45, 33, {y=2.5, text="DOCK GATE", col=Color(0.3, 1, 0.4), yaw=-90, size=0.8})
	for p in [[58, 30, "suit"], [60, 36, "suit"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=90})
	for p in [[57, 37, "medbox"], [57, 29, "medkit"], [62, 29, "a_chain"], [62, 37, "a_shells"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	# --- Dock
	l.thing("door", 40, 44, {axis="z", gate="dock"})
	l.thing("door", 41, 44, {axis="z", gate="dock"})
	for p in [[27, 47], [36, 47], [46, 47], [55, 47], [38, 55], [44, 55]]:
		l.thing("lamp", p[0], p[1], {col=Color(1, 0.75, 0.45)})
	l.thing("trigger", 40.5, 48, {sw=6, sd=2, group="dock"})
	for p in [[31, 54, "welder"], [50, 54, "welder"], [27, 53, "brute"], [55, 53, "brute"], [36, 50, "drone"], [46, 53, "drone"], [44, 50, "suit"], [37, 55, "suit"]]:
		l.thing("monster", p[0], p[1], {kind=p[2], yaw=0, group="dock"})
	for p in [[25, 47, "a_rockets"], [57, 47, "atomic"], [25, 55, "medbox"], [57, 55, "medbox"], [30, 48.5, "armor"], [50, 48, "a_chain"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	for p in [[33, 50], [47, 49], [53, 54]]:
		l.thing("barrel", p[0], p[1])
	l.thing("pickup", 16, 60, {kind="atomic"})
	l.thing("pickup", 16, 62, {kind="a_rockets"})
	l.thing("pickup", 16, 58, {kind="medkit"})
	l.thing("light", 17, 60, {y=2.6, col=Color(0.2, 1, 0.8), e=2, r=8})
	l.thing("secret", 16.5, 60, {sw=4, sd=5})
	l.thing("sign", 40.5, 62.4, {y=2.8, text="WATER TAXI", col=Color(0.3, 0.9, 1), yaw=180, size=1.4})
	l.thing("exit", 40.5, 61.2, {yaw=180, group="dock"})
