extends RefCounted
## Multiplayer arena. Rotationally symmetric so no spawn is favoured.

static func build(l: LevelData) -> void:
	l.setup("SCRAPYARD SLAM", 36, 36)
	l.fog = Color(0.2, 0.11, 0.08)
	l.sector("yard", 0, 14, "asphalt", "rust")
	l.sector("tower", 3, 14, "plate", "metal", "", {st="metal"})
	l.sector("step", 0, 14, "plate", "metal", "", {st="caution"})
	l.sector("deck", 2, 14, "metal", "rust", "", {st="rust"})
	l.sector("crates", 1.8, 14, "crate", "crate", "", {st="crate"})
	l.sector("tall", 3.8, 14, "crate", "crate", "", {st="crate"})
	l.sector("bunker", 0, 4, "concrete", "concrete", "ceiling", {roof=4.5})
	l.sector("shell", 4.5, 14, "metal", "concrete", "", {st="concrete"})
	l.sector("gap", 0, 3, "concrete", "concrete", "concrete", {roof=4.5})
	l.sector("pool", -3, 14, "rock", "rock", "", {water=-0.5})
	l.rect("yard", 1, 1, 34, 34)
	l.rect("tower", 14, 14, 8, 8)
	l.stairs("step", 17, 8, 2, 6, Vector2i(0, 1), 0.5, 0.5)
	l.stairs("step", 17, 22, 2, 6, Vector2i(0, -1), 0.5, 0.5)
	l.rect("deck", 4, 14, 3, 8)
	l.rect("deck", 29, 14, 3, 8)
	l.stairs("step", 4, 11, 3, 3, Vector2i(0, 1), 0.5, 0.5)
	l.stairs("step", 29, 22, 3, 3, Vector2i(0, -1), 0.5, 0.5)
	l.rect("pool", 24, 10, 3, 4)
	l.rect("pool", 9, 22, 3, 4)
	for b in [[4, 4], [26, 4], [4, 26], [26, 26]]:
		var x: int = b[0]
		var z: int = b[1]
		l.rect("shell", x, z, 6, 6)
		l.rect("bunker", x + 1, z + 1, 4, 4)
		l.rect("gap", x + (5 if x < 18 else 0), z + 2, 1, 2)
		l.rect("gap", x + 2, z + (5 if z < 18 else 0), 2, 1)
		l.thing("light", x + 2.5, z + 2.5, {y=3.2, col=Color(1, 0.7, 0.4), e=2.2, r=10})
	for c in [[12, 4, 2, 1], [22, 31, 2, 1], [1, 17, 1, 2], [34, 17, 1, 2], [12, 28, 1, 2], [23, 6, 1, 2]]:
		l.rect("crates", c[0], c[1], c[2], c[3])
	for c in [[10, 12], [25, 23], [22, 2], [13, 33]]:
		l.rect("tall", c[0], c[1], 1, 1)
	for s in [[2, 2, -135], [33, 2, 135], [2, 33, -45], [33, 33, 45], [18, 3, 180], [17, 32, 0], [2, 24, -90], [33, 11, 90], [6, 6, -135], [29, 29, 45]]:
		l.spawn(s[0], s[1], s[2])
	for p in [[17.5, 17.5, "w_rocket"], [15, 15, "a_rockets"], [20, 20, "a_rockets"], [5, 18, "w_chain"], [30, 17, "w_chain"], [6, 5, "w_shotgun"], [29, 30, "w_shotgun"],
			[29, 6, "armor"], [6, 29, "armor"], [25, 12, "atomic"], [10, 24, "atomic"], [17.5, 1, "medbox"], [17.5, 34, "medbox"], [1, 10, "medbox"], [34, 25, "medbox"],
			[13, 10, "a_shells"], [22, 25, "a_shells"], [10, 18, "a_chain"], [25, 17, "a_chain"], [27, 8, "a_pipes"], [8, 27, "a_pipes"], [12, 17, "a_mines"], [23, 18, "a_mines"],
			[24, 1, "jetpack"], [11, 34, "medkit"], [15, 25, "stim"], [20, 10, "stim"], [30, 20, "stim"], [5, 15, "stim"], [22, 3, "a_pistol"], [13, 32, "a_pistol"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
	for b in [[12, 13], [23, 22], [8, 11], [27, 24], [15, 30], [20, 5]]:
		l.thing("barrel", b[0], b[1])
	for p in [[17.5, 17.5, Color(1, 0.5, 0.2)], [12, 8, Color(0.4, 0.6, 1)], [23, 27, Color(0.4, 0.6, 1)], [32, 8, Color(1, 0.7, 0.4)], [3, 27, Color(1, 0.7, 0.4)], [5, 18, Color(0.4, 1, 0.6)], [30, 17, Color(0.4, 1, 0.6)]]:
		l.thing("light", p[0], p[1], {y=6.0, col=p[2], e=4.0, r=17})
	l.thing("sign", 17.5, 0.55, {y=6, text="SCRAPYARD SLAM", col=Color(1, 0.4, 0.1), yaw=0, size=3.0})
	l.thing("sign", 17.5, 34.45, {y=6, text="NO REFUNDS", col=Color(0.2, 0.9, 1), yaw=180, size=3.0})
	l.areas = {tower=l.at(17.5, 17.5), west_deck=l.at(5, 18), east_deck=l.at(30, 17), nw_bunker=l.at(6, 6), ne_bunker=l.at(29, 6), sw_bunker=l.at(6, 29), se_bunker=l.at(29, 29), north_gate=l.at(17, 3), south_gate=l.at(18, 32)}
	for p in [[18, 26, "w_flame"], [17, 9, "w_flame"], [2, 30, "w_nade"], [33, 5, "w_nade"], [5, 29, "w_rail"], [30, 6, "w_rail"], [31, 27, "a_fuel"], [4, 8, "a_fuel"], [9, 33, "a_nades"], [26, 2, "a_nades"]]:
		l.thing("pickup", p[0], p[1], {kind=p[2]})
