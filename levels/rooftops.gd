extends RefCounted
## Snipers only. Ten roofs around a clock tower, each with room for one, none within jumping distance
## of another. The fog hides the street. A zip line takes you to an empty roof.

const HIGH := [0.0, 4.0, -3.0, 6.0, 1.0, -4.0, 5.0, -2.0, 3.0, -1.0]
const LOOK := [["brick", "asphalt"], ["concrete", "concrete"], ["stone", "plate"], ["brick", "wood"], ["rust", "metal"], ["concrete", "asphalt"], ["stone", "concrete"], ["brick", "plate"], ["plaster", "asphalt"], ["rust", "wood"]]
const MARK := ["tank", "mast", "dovecote", "dish", "chimney", "tank", "dish", "mast", "chimney", "dovecote"]

static func build(l: LevelData) -> void:
	l.setup("ROOM WITH A VIEW", 84, 84)
	l.snipe = true
	l.fog = Color(0.55, 0.27, 0.2)
	l.haze = 0.0016
	l.clouds = -12.0
	l.abyss = -24.0
	l.weather = ["storm", "blackout"]
	l.sector("air", -90, 45, "", "", "", {gone=true})
	l.rect("air", 0, 0, 84, 84)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 10:
		var a := i * TAU / 10
		var x := 42 + roundi(cos(a) * 30) - 3
		var z := 42 + roundi(sin(a) * 30) - 2
		var f: float = HIGH[i]
		var flip := i % 2 == 1
		for k in 4: l.sector("r%d_%d" % [i, k], f + k * 0.5, 45, LOOK[i][1], LOOK[i][0], "", {})
		# From one end to the other: roof, two steps, a raised deck
		for c in 7: l.rect("r%d_%d" % [i, [0, 0, 0, 1, 2, 3, 3][6 - c if flip else c]], x + c, z, 1, 5)
		var at := func(c: float, d: float) -> Vector2: return Vector2(x + (6 - c if flip else c), z + d)
		# Low walls to shoot over, also crouched (eyes at 0.87), here and there missing
		for c in 7:
			for d in 5:
				for e in [[c == 0, Vector2(-0.42, 0), 90], [c == 6, Vector2(0.42, 0), 90], [d == 0, Vector2(0, -0.42), 0], [d == 4, Vector2(0, 0.42), 0]]:
					if e[0] and rng.randf() > 0.2:
						l.thing("prop", x + c + e[1].x, z + d + e[1].y, {kind="box", size=Vector3(2.0, 0.72 if rng.randf() < 0.8 else 1.7, 0.3), tex=LOOK[i][0], yaw=e[2]})
		var out := z + 2 > 42   # the shed turns its back to the outside
		var s: Vector2 = at.call(0.75, 3.3 if out else 0.7)
		l.thing("prop", s.x, s.y, {kind="shed", yaw=0 if out else 180})
		s = at.call(5.6, 0.8 if out else 3.2)
		l.thing("prop", s.x, s.y, {kind=MARK[i], yaw=rng.randi_range(0, 3) * 90})
		s = at.call(2.4, 1.4 if out else 2.6)
		l.thing("prop", s.x, s.y, {kind="cooler", yaw=rng.randi_range(-20, 20)})
		s = at.call(6, 4 if out else 0)
		l.thing("zip", s.x, s.y, {yaw=0 if out else 180})
		s = at.call(2, 4 if out else 0)
		l.thing("barrel", s.x, s.y)
		s = at.call(0, 4 if out else 0)
		l.thing("pickup", s.x, s.y, {kind="medbox"})
		var mid := l.at(x + 3, z + 2)
		l.thing("prop", x + 3, z + 2, {kind="facade", alt=f, size=Vector2(14, 10), seed=i + 3})
		var yaw := rad_to_deg(atan2(mid.x - 85, mid.z - 85))
		for q in [[1, 2], [5, 2.6 if out else 1.4]]:
			s = at.call(q[0], q[1])
			l.spawn(s.x, s.y, yaw)
		s = at.call(1, 2)
		l.areas["roof_%d" % i] = l.at(s.x, s.y)
		l.thing("light", s.x, s.y, {y=2.3, col=[Color(1, 0.75, 0.45), Color(0.5, 0.8, 1)][i % 2], e=2.4, r=11, bare=true})
	l.thing("prop", 42, 42, {kind="clock", alt=0.0})
	var ads := [["RENT IS\nA FEELING", Color(0.5, 0.05, 0.06)], ["HARGROVE\nTOWERS", Color(0.04, 0.12, 0.3)], ["YOU COULD\nBE HOME NOW", Color(0.05, 0.28, 0.2)], ["VIEW NOT\nINCLUDED", Color(0.4, 0.2, 0.02)]]
	for k in 4:
		var a := deg_to_rad(45 + k * 90)
		l.thing("prop", 42 + cos(a) * 15, 42 + sin(a) * 15, {kind="hoarding", alt=float([1, -2, 2, 0][k]), yaw=45 - k * 90 + 90, text=ads[k][0], col=ads[k][1]})
	l.thing("sun", 42, 42, {aim=Vector3(-16, 35, 0), col=Color(1, 0.62, 0.4), e=1.1})
