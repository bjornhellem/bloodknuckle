extends RefCounted
## Arena. A harbour cut in two by a deep canal. Loot lies on the bottom, but nobody can stay there.

static func build(l: LevelData) -> void:
	l.setup("HIGH TIDE", 42, 32)
	l.fog = Color(0.06, 0.13, 0.2)
	l.sector("quay", 0, 14, "concrete", "container", "", {st="concrete"})
	l.sector("canal", -4, 14, "rock", "concrete", "", {water=-0.6, st="concrete"})
	l.sector("bridge", 0.5, 14, "wood", "wood", "", {st="wood"})
	l.sector("pier", 1.0, 14, "wood", "wood", "", {st="wood"})
	l.sector("step", 0.5, 14, "wood", "wood", "", {st="caution"})
	l.sector("deck", 3, 14, "metal", "rust", "", {st="rust"})
	l.sector("low", 1.25, 14, "container2", "container2", "", {st="container2"})
	l.sector("stack", 2.5, 14, "container", "container", "", {st="container"})
	l.sector("shed", 0, 4, "wood", "plaster", "ceiling", {roof=4.5})
	l.sector("shell", 4.5, 14, "metal", "brick", "", {st="brick"})
	l.sector("chest", 1.25, 4, "crate", "plaster", "ceiling", {st="crate", roof=4.5})
	l.sector("gap", 0, 3, "concrete", "concrete", "concrete", {roof=4.5})
	l.rect("quay", 1, 1, 40, 30)
	l.rect("canal", 1, 13, 40, 6)
	l.rect("pier", 17, 11, 8, 10)
	l.twin("step", 19, 10, 4, 1)
	l.twin("bridge", 8, 13, 2, 6)
	l.twin("shell", 3, 2, 11, 8)
	l.twin("shed", 4, 3, 9, 6)
	l.twin("gap", 8, 9, 2, 1)
	l.twin("gap", 13, 5, 1, 2)
	l.twin("deck", 33, 9, 6, 3)
	l.twin_stairs("step", 27, 10, 6, 2, Vector2i(1, 0), 0.5, 0.5)
	for r in [[18, 3, 4, 2], [28, 5, 2, 4], [35, 3, 2, 4]]: l.twin("stack", r[0], r[1], r[2], r[3])
	for r in [[22, 3, 2, 2], [30, 5, 1, 2], [34, 5, 1, 1], [19, 15, 1, 2]]: l.twin("low", r[0], r[1], r[2], r[3])
	for r in [[7, 5, 3, 1]]: l.twin("chest", r[0], r[1], r[2], r[3])
	for s in [[2, 11, -90], [16, 2, 180], [26, 3, 180], [39, 2, 135], [5, 8, -90], [32, 3, 180], [20, 13, 0]]: l.twin_spawn(s[0], s[1], s[2])
	for p in [[11, 4, "w_shotgun"], [37, 10, "w_rocket"], [20, 8, "w_chain"], [5, 4, "w_nade"], [32, 8, "w_flame"], [5, 7, "armor"], [15, 8, "medbox"], [38, 7, "medbox"], [34, 10, "a_rockets"], [11, 7, "a_shells"], [25, 7, "a_chain"],
			[17, 12, "stim"], [9, 15, "a_pistol"], [2, 2, "a_nades"], [24, 12, "a_fuel"], [39, 5, "a_mines"], [15, 11, "a_pipes"], [20, 4, "medkit"], [31, 2, "a_slugs"]]:
		l.twin_thing("pickup", p[0], p[1], {kind=p[2]})
	l.twin_thing("pickup", 13, 16, {kind="atomic"})      # on the canal bed
	l.twin_thing("pickup", 4, 15, {kind="w_rail"})
	l.thing("pickup", 20.5, 15.5, {kind="jetpack"})
	for b in [[16, 6], [26, 9], [2, 8], [23, 14]]: l.twin_thing("barrel", b[0], b[1])
	for p in [[15, 3], [25, 5], [40, 9]]: l.twin_thing("lamp", p[0], p[1], {col=Color(1, 0.82, 0.6)})
	l.twin_thing("light", 20.5, 12, {y=5.5, col=Color(0.5, 0.8, 1), e=3.6, r=16})
	l.twin_thing("light", 5, 16, {y=6.5, col=Color(0.3, 0.9, 0.8), e=3.2, r=15})   # over the water
	l.twin_thing("light", 8, 7, {y=3.0, col=Color(1, 0.75, 0.45), e=2.4, r=12})
	l.twin_thing("sign", 20.5, 0.55, {y=6, text="HIGH TIDE", col=Color(0.2, 0.75, 1), yaw=0, size=3.0})
	l.twin_thing("sign", 8.5, 9.6, {y=3.4, text="NO LIFEGUARD ON DUTY", col=Color(1, 0.8, 0.3), yaw=180, size=0.5})
	l.twin_thing("crane", 25, 1.4)
	l.areas = {pier=l.at(20.5, 16), north_shed=l.at(8, 7), south_shed=l.at(33, 24), north_deck=l.at(36, 10), south_deck=l.at(5, 21), west_bridge=l.at(9, 15), east_bridge=l.at(32, 16), north_containers=l.at(24, 7), south_containers=l.at(17, 24)}
