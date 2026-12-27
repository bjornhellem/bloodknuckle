extends RefCounted
## Arena. A breakfast table, and you are the size of a sugar cube. No walls: the edge is the edge.
## Two islands across the gap, a knife and a ruler for bridges, toast that throws you onto the toaster.

static func build(l: LevelData) -> void:
	l.setup("BREAKFAST OF CHUMPS", 60, 44)
	l.fog = Color(0.62, 0.55, 0.42)
	l.haze = 0.0012
	l.ambient = 0.85
	l.shade = Color(0.72, 0.66, 0.6)
	l.abyss = -30.0
	l.weather = ["quake", "moon", "blackout"]
	l.sector("air", -90, 45, "", "", "", {gone=true})
	l.sector("rim", 0, 45, "wood", "wood", "", {under=-1.6})
	l.sector("cloth", 0, 45, "gingham", "gingham", "", {under=-1.6})
	l.sector("knife", 0, 45, "metal", "metal", "", {under=-0.3})
	l.sector("ruler", 0, 45, "crate", "wood", "", {under=-0.3, st="wood"})
	l.sector("board", 0, 45, "parquet", "wood", "", {under=-1.2, st="wood"})
	l.sector("step", 0, 45, "carpet", "pages", "", {st="pages", under=-1.6})
	l.sector("book", 3, 45, "carpet", "pages", "", {st="pages", under=-1.6})
	l.rect("air", 0, 0, 60, 44)
	l.rect("rim", 12, 11, 36, 22)
	l.rect("cloth", 14, 13, 32, 18)
	l.twin("board", 24, 2, 12, 5)
	l.rect("knife", 29, 7, 2, 4)
	l.rect("ruler", 29, 33, 2, 4)
	l.twin("book", 38, 12, 5, 4)
	l.twin_stairs("step", 32, 13, 6, 2, Vector2i(1, 0), 0.5, 0.5)
	l.thing("prop", 29.5, 21.5, {kind="kitchen", alt=0.0})
	l.thing("sun", 29.5, 21.5, {aim=Vector3(-42, 158, 0), col=Color(1, 0.88, 0.68), e=1.5})
	l.thing("prop", 29.5, 21.5, {kind="plate"})
	l.thing("prop", 17, 21.5, {kind="toaster"})
	l.thing("prop", 42, 21.5, {kind="cereal"})
	l.thing("prop", 20, 14.5, {kind="mug", yaw=-30})
	l.thing("prop", 39, 28.5, {kind="glass"})
	l.thing("prop", 34.5, 27.5, {kind="milk", r=5.2})
	l.slick = [[l.at(34.5, 27.5), 5.0]]
	l.thing("prop", 23.5, 18.5, {kind="phone", yaw=18})
	l.thing("prop", 36, 24.5, {kind="paper", yaw=-12})
	l.thing("prop", 24.5, 23.5, {kind="fork", yaw=4})
	l.thing("prop", 33, 3.5, {kind="loaf"})
	l.thing("prop", 26, 39.5, {kind="cheese"})
	l.thing("prop", 26.5, 13, {kind="shaker"})
	l.thing("prop", 32.5, 30, {kind="shaker", pepper=true})
	for q in [[26, 26.5, 20], [32.5, 17.5, -15], [14, 28, 40], [22, 25.5, 5], [45, 12.5, 70], [27, 5, 10]]: l.twin_thing("prop", q[0], q[1], {kind="sugar", yaw=q[2]})
	for q in [[22.5, 16.5, 17.5], [21.5, 21.5, 20.5], [31.5, 15.5, 15.0]]:
		l.twin_thing("prop", q[0], q[1], {kind="pad"})
		for p in [l.at(q[0], q[1]), l.at(59 - q[0], 43 - q[1])]: l.pads.append([p, 1.3, q[2]])
	# Two fans that blow you off the bridges
	l.thing("prop", 38.5, 8.5, {kind="fan", alt=0.0})
	l.thing("prop", 20.5, 34.5, {kind="fan", alt=0.0, yaw=180})
	l.fans = [[AABB(Vector3(46, -4, 14), Vector3(29, 12, 8)), Vector3(-3.0, 0, 0)], [AABB(Vector3(45, -4, 66), Vector3(29, 12, 8)), Vector3(3.0, 0, 0)]]
	for s in [[13, 12, -135], [13, 24, -90], [28, 16, 180], [36, 19, 130], [30, 3, 180], [45, 15, 90]]: l.twin_spawn(s[0], s[1], s[2])
	for p in [[25, 3, "w_rocket"], [40, 14, "w_chain"], [25, 28, "w_shotgun"], [13, 20, "w_flame"], [25, 16, "w_nade"], [40, 12.5, "armor"], [26, 21, "medbox"], [15, 13, "medbox"], [34, 20, "a_shells"],
			[30, 13, "a_chain"], [34, 6, "a_rockets"], [18, 12, "a_pipes"], [13, 17, "a_mines"], [46, 18, "medkit"], [32, 25, "stim"], [38, 18, "a_nades"], [22, 12, "a_fuel"], [24, 21, "a_pistol"], [28, 13, "a_slugs"]]:
		l.twin_thing("pickup", p[0], p[1], {kind=p[2]})
	l.thing("pickup", 31.5, 18.5, {kind="w_rail", y=0.4})
	l.thing("pickup", 29.5, 21.5, {kind="atomic", y=1.9})
	l.thing("pickup", 17, 21.5, {kind="jetpack", y=8.0})
	l.thing("pickup", 42, 21.5, {kind="armor", y=5.0})
	l.thing("pickup", 20, 14.5, {kind="w_rocket", y=5.6})
	for q in [[18.5, "stim"], [21.5, "w_shotgun"], [24.5, "medbox"]]: l.thing("pickup", 42, q[0], {kind=q[1]})
	l.thing("light", 42, 21.5, {y=3.6, col=Color(1, 0.7, 0.35), e=2.2, r=9, bare=true})
	l.areas = {plate=l.at(31.5, 18.5), cereal_box=l.at(42, 21), behind_toaster=l.at(13, 20), north_books=l.at(40, 14), south_books=l.at(19, 29), bread_board=l.at(25, 3), cheese_board=l.at(34, 40), milk_puddle=l.at(35, 28)}
