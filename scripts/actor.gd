class_name Actor extends CharacterBody3D
## Anything that walks. Origin is at the feet.
var world
var hp := 100
var alive := true
var height := Defs.STAND_H
var radius := Defs.RADIUS
var grounded := false
var step_smooth := 0.0      # camera eases over stairs with this
var shape := CapsuleShape3D.new()
var col := CollisionShape3D.new()
var burn_t := 0.0          # on fire for this long
var burn_by = null
var trail: Array = []       # [time, position, height] for lag compensation

func setup_body(h: float, r: float) -> void:
	height = h
	radius = r
	shape.radius = r
	shape.height = h
	col.shape = shape
	col.position.y = h / 2
	add_child(col)
	collision_layer = Defs.L_ACTOR
	collision_mask = Defs.L_WORLD | Defs.L_ACTOR
	floor_snap_length = 0.55
	floor_max_angle = deg_to_rad(50)
	safe_margin = 0.02

func set_height(h: float) -> void:
	height = h
	shape.height = h
	col.position.y = h / 2

func center() -> Vector3:
	return global_position + Vector3.UP * height * 0.55

func step_move(dt: float) -> void:
	## move_and_slide plus the ability to walk up ledges of Defs.STEP.
	var start := global_transform
	var v := velocity
	var was := grounded
	move_and_slide()
	grounded = is_on_floor()
	var m := Vector3(v.x, 0, v.z) * dt
	if not was or v.y > 0.1 or m.length() < 0.005:
		return
	if Vector2(velocity.x, velocity.z).length() > Vector2(v.x, v.z).length() * 0.8:
		return   # nothing slowed us down
	# Probe a little ahead of the body for a ledge we could stand on.
	var dir := m.normalized()
	for off: Vector3 in [dir, dir.rotated(Vector3.UP, 0.6), dir.rotated(Vector3.UP, -0.6)]:
		var from: Vector3 = Vector3(global_position.x, start.origin.y, global_position.z) + off * (radius + 0.12) + Vector3.UP * (Defs.STEP + 0.05)
		var hit: Dictionary = world.ray(from, from + Vector3.DOWN * (Defs.STEP + 0.02))
		if hit.is_empty() or hit.normal.y < 0.7:
			continue
		var rise: float = hit.position.y - start.origin.y
		if rise < -0.15 or rise > Defs.STEP:   # slightly below: already up, but caught on the edge
			continue
		var lift := maxf(rise + 0.03, 0.01)
		var up := start.translated(Vector3.UP * lift)
		if test_move(start, Vector3.UP * lift) or test_move(up, m):
			continue
		global_transform = up.translated(m)
		velocity = Vector3(v.x, 0, v.z)
		grounded = true
		step_smooth -= maxf(rise, 0)
		return

func remember(t: float) -> void:
	trail.append([t, global_position, height])
	while trail.size() > 40:
		trail.pop_front()

func rewound(t: float) -> Array:
	## Where this actor was at server time t: [position, height].
	for i in range(trail.size() - 1, 0, -1):
		if trail[i - 1][0] <= t:
			var a = trail[i - 1]
			var b = trail[i]
			var k := clampf((t - a[0]) / maxf(b[0] - a[0], 0.0001), 0, 1)
			return [a[1].lerp(b[1], k), b[2]]
	return [global_position, height]
