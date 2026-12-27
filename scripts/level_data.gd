class_name LevelData extends RefCounted
## A level is a grid of 2 m cells. Every cell belongs to a sector with its own floor and
## ceiling height, in the spirit of the Build engine. Things (doors, items, monsters) sit on top.

const CELL := 2.0
var title := ""
var w := 0
var d := 0
var cells := PackedInt32Array()
var sectors: Array[Dictionary] = []
var names := {}
var things: Array[Dictionary] = []
var spawns: Array = []  # [Vector3, yaw]
var areas := {}         # name -> Vector3, used by the AI opponent
var fog := Color(0.12, 0.1, 0.2)
var music := "music"
var snipe := false       # snipers only: everybody has a rifle and a roof of their own
var abyss := -40.0       # falling past this height is the end
var haze := 0.008        # fog density
var ambient := 1.15
var shade := Color(0.5, 0.55, 0.75)   # colour of the light that comes from everywhere
var clouds := -INF       # height of a blanket of fog below
var weather: Array = []  # chaos events that fit here; empty means all of them
# Things that move you. They are part of the level, so client and server always agree on them.
var pads: Array = []     # [position, radius, launch speed]
var fans: Array = []     # [AABB, wind]
var slick: Array = []    # [position, radius]
var route: Array = []    # main path through the level, in order: used by the automatic playtest

func setup(p_title: String, width: int, depth: int) -> void:
	title = p_title
	w = width
	d = depth
	cells.resize(w * d)
	cells.fill(-1)

func sector(n: String, f: float, c: float, ft: String, wt: String, ct := "", o := {}) -> void:
	var s := {name=n, f=f, c=c, ft=ft, wt=wt, ct=ct, sky=ct == "", st=wt, water=-INF, roof=-INF, hurt=0, parapet=0.0, dark=false, over=INF, skirt=false, gone=false, under=-INF}
	s.merge(o, true)
	names[n] = sectors.size()
	sectors.append(s)

func rect(n: String, x: int, z: int, rw: int, rd: int) -> void:
	var idx: int = names.get(n, -1)
	for j in range(z, z + rd):
		for i in range(x, x + rw):
			cells[j * w + i] = idx

func stairs(base: String, x: int, z: int, rw: int, rd: int, dir: Vector2i, f0: float, step: float) -> void:
	## One step per cell along dir, starting at floor height f0.
	var n := rw if dir.x != 0 else rd
	for i in n:
		var s: Dictionary = sectors[names[base]].duplicate()
		var nm := "%s_%d_%d_%d" % [base, x, z, i]
		s.f = f0 + step * i
		s.name = nm
		if s.get("slope", false):
			s.c = s.f + 4.0
		names[nm] = sectors.size()
		sectors.append(s)
		var k := i if (dir.x + dir.y) > 0 else n - 1 - i
		if dir.x != 0:
			rect(nm, x + k, z, 1, rd)
		else:
			rect(nm, x, z + k, rw, 1)

func thing(type: String, x: float, z: float, o := {}) -> int:
	var t := {type=type, id=things.size(), pos=at(x, z)}
	t.pos.y += o.get("y", 0.0)
	if o.has("alt"): t.pos.y = o.alt   # height above zero instead of above the floor
	t.merge(o, true)
	things.append(t)
	return t.id

func at(x: float, z: float) -> Vector3:
	var s := sec(int(floor(x + 0.5)), int(floor(z + 0.5)))
	return Vector3((x + 0.5) * CELL, 0.0 if s.is_empty() else s.f, (z + 0.5) * CELL)

func spawn(x: float, z: float, yaw_deg: float) -> void:
	spawns.append([at(x, z) + Vector3.UP * 0.05, deg_to_rad(yaw_deg)])

func sec(x: int, z: int) -> Dictionary:
	if x < 0 or z < 0 or x >= w or z >= d:
		return {}
	var i := cells[z * w + x]
	return {} if i < 0 else sectors[i]

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))

func sec_at(p: Vector3) -> Dictionary:
	var c := cell_of(p)
	return sec(c.x, c.y)

func void_at(p: Vector3) -> bool:
	var s := sec_at(p)
	return s.is_empty() or s.gone

func gust(p: Vector3) -> Vector3:
	var v := Vector3.ZERO
	for q in fans:
		if (q[0] as AABB).has_point(p): v += q[1]
	return v

func slips(p: Vector3) -> bool:
	for q in slick:
		if absf(p.y - q[0].y) < 0.3 and Vector2(p.x - q[0].x, p.z - q[0].z).length() < q[1]: return true
	return false

func water_at(p: Vector3) -> bool:
	var s := sec_at(p)
	return not s.is_empty() and p.y < s.water

func water_level(p: Vector3) -> float:
	var s := sec_at(p)
	return -INF if s.is_empty() else s.water

func open_sky(p: Vector3) -> bool:
	## Is there nothing but weather above this point?
	var s := sec_at(p)
	return not s.is_empty() and (s.sky or s.roof > -INF and s.over == INF and p.y > s.roof - 0.2)

# Arenas are symmetric when turned half a circle: everything below is placed twice.
func twin(n: String, x: int, z: int, rw: int, rd: int) -> void:
	rect(n, x, z, rw, rd)
	rect(n, w - x - rw, d - z - rd, rw, rd)

func twin_stairs(base: String, x: int, z: int, rw: int, rd: int, dir: Vector2i, f0: float, step: float) -> void:
	stairs(base, x, z, rw, rd, dir, f0, step)
	stairs(base, w - x - rw, d - z - rd, rw, rd, -dir, f0, step)

func twin_thing(type: String, x: float, z: float, o := {}) -> void:
	thing(type, x, z, o)
	var p := o.duplicate()
	if p.has("yaw"): p.yaw += 180
	thing(type, w - 1 - x, d - 1 - z, p)

func twin_spawn(x: float, z: float, yaw_deg: float) -> void:
	spawn(x, z, yaw_deg)
	spawn(w - 1 - x, d - 1 - z, yaw_deg + 180)

static func load_level(id: String) -> LevelData:
	var l: LevelData = LevelData.new()
	if not id in Defs.CAMPAIGN + Defs.ARENAS.keys() + Defs.SNIPER.keys():
		id = "scrapyard"
	load("res://levels/%s.gd" % id).build(l)
	return l
