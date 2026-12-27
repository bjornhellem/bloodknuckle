class_name RigData
## Joint positions (metres, right side; the left mirrors) for each character body.
static func make(h: float, w: float, stoop := 0.0, arm := 1.0) -> Dictionary:
	var u := h / 1.8
	return {hips=Vector3(0, 0.95 * u, 0), chest=Vector3(0, 1.14 * u, -0.01 - stoop * 0.3), head=Vector3(0, 1.49 * u, -0.01 - stoop * 0.8), skull=Vector3(0, (1.62 - stoop * 0.3) * u, -0.02 - stoop),
		sh=Vector3(0.215 * w, 1.42 * u, 0.0 - stoop * 0.5), el=Vector3(0.262 * w, (1.42 - 0.285 * arm) * u, 0.015 - stoop * 0.5), ha=Vector3(0.285 * w, (1.42 - 0.545 * arm) * u, -0.01 - stoop * 0.5),
		th=Vector3(0.098 * w, 0.91 * u, 0), kn=Vector3(0.108 * w, 0.5 * u, -0.012), an=Vector3(0.112 * w, 0.1 * u, 0.012)}
static var RIGS := {
	player=make(1.8, 1.0), scav=make(1.76, 0.95, 0.06), brute=make(1.76, 1.5, 0.09, 1.12), foreman=make(1.76, 1.42, 0.04), welder=make(1.82, 1.18, 0.03),
	heavy=make(1.8, 1.42, 0.03, 1.05), sniper=make(1.83, 0.94, 0.02), runner=make(1.75, 0.9),
	suit=make(1.84, 1.05), landlord=make(1.8, 1.65, 0.05)}
