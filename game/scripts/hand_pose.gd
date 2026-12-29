extends RefCounted
## One normalized clock for the host's contact and the visible hands on every screen.
## Coordinates here are metres in the figure's frame, with +z pointing towards the target.
const CONTACT := 0.55

static func shows_tool(action: String, held_kind: String) -> bool:
	match action:
		"chop", "strike": return true
		"mine": return held_kind in ["pick", "axe", "hammer"]
		"dig": return held_kind in ["hoe", "shovel"]
		"cast": return held_kind == "rod"
	return false

static func apply(a: Actor, p: Dictionary, action: String, target: Vector2, phase: float) -> void:
	var many: int = a.hand_action.get("strokes", 1)
	if many > 1 and phase > 0.0 and phase < CONTACT:      # working strokes, and the last one ends in the contact
		var u := phase / CONTACT * many
		phase = fposmod(u, 1.0) * CONTACT if u >= many - 1 else 0.12 + 0.76 * fposmod(u, 1.0)
	if phase <= 0.0 or phase >= 1.0: return
	var d := (target - a.position) / Art.M
	var point := Basis(Vector3.UP, a.heading - PI / 2.0) * Vector3(d.x, 0, d.y if a.spatial() else d.y / sin(Actor.TILT))
	# The feet finish the turn. A small residual error is taken up by the wrists.
	point.x = clampf(point.x, -0.19, 0.19)
	var left: bool = p.get("mirror", false)
	if left:
		Pose.mirror_grip(p)
		point.x *= -1.0
	var tool := a.held_kind()
	match action:
		"eat": _eat(p, phase)
		"strike", "cast":
			if action == "cast" and a.hand_action.get("reeling", false): _reel(p, phase)
			elif a.hand_action.get("verb") == "food_spear": _spear_fish(p, phase, point)
			else: _strike(p, phase, tool, action == "cast")
		"chop", "mine", "dig":
			if shows_tool(action, tool): _swing(p, phase, point, action, tool, a.stature)
			else: _reach(p, phase, point, "mine" if action == "mine" else "work", a.stature)
		_: _reach(p, phase, point, action, a.stature)
	if left: Pose.mirror_grip(p)

## Sink the hips and hinge at the waist. The head keeps its own line of sight.
## A planted lead foot and a rising rear heel support the shift in weight.
static func _stance(p: Dictionary, w: float, hip: Vector3, bend: float, twist: float, gaze: float, step: float) -> void:
	var j: PackedVector3Array = p.j
	var chest := Quaternion(Vector3.RIGHT, bend) * Quaternion(Vector3.UP, twist)
	var hips := Quaternion(Vector3.RIGHT, bend * 0.30) * Quaternion(Vector3.UP, twist * 0.32)
	p.chest = p.chest.slerp(chest, w)
	p.hips = p.hips.slerp(hips, w)
	p.head = p.head.slerp(Quaternion(Vector3.RIGHT, gaze) * Quaternion(Vector3.UP, twist * 0.15), w)
	p.back = lerpf(p.back, bend, w)
	p.nod = lerpf(p.nod, gaze, w)
	j[0] = j[0].lerp(hip, w)
	var chest_position := hip + Basis(Vector3.RIGHT, bend) * Vector3(0, 0.41, 0.02)
	j[1] = j[1].lerp(chest_position, w)
	j[2] = j[2].lerp(chest_position + Basis(Vector3.RIGHT, lerpf(bend, gaze, 0.4)) * Vector3(0, 0.27, 0.03), w)
	var low := smoothstep(0.79, 0.45, hip.y)
	var feet := []
	for side: int in [-1, 1]:
		var i := 7 if side < 0 else 9
		var root := j[0] + Basis(p.hips as Quaternion) * Vector3(0.09 * side, 0, 0)
		root.y = j[0].y - 0.02
		var heel := low * 0.07 if side == 1 else 0.0
		var plant := Vector3(side * (0.14 + 0.06 * low), 0.07 + heel, -side * step)
		plant.y += 0.045 * sin(w * PI) if side == -1 else 0.0
		j[i + 1] = j[i + 1].lerp(plant, w)
		var knee := Pose.two(root, j[i + 1], 0.42, 0.42, Vector3(side * (0.15 + low * 0.57), 0, 1))
		j[i] = j[i].lerp(knee, minf(1.0, w * 3.0))
		var sole := Quaternion(Vector3.UP, side * (0.14 + low * 0.18)) * Quaternion(Vector3.RIGHT, heel * 6.0)
		feet.append(p.feet[feet.size()].slerp(sole, w))
	p.feet = feet
	p.j = j

## Enforce finite arm lengths. With two hands on a handle, move the whole grip
## into the intersection of the two arm spans instead of letting one hand slide off.
static func _hands(p: Dictionary, w: float, right: Vector3, left: Vector3, grip := Basis.IDENTITY, spacing := 0.0) -> void:
	var j: PackedVector3Array = p.j
	var arm := Basis(p.chest as Quaternion) * Vector3(0.19, 0.05, 0)
	var shoulder := j[1] + arm
	var other := j[1] + Vector3(-arm.x, 0.05, -arm.z)
	if grip != Basis.IDENTITY:
		var d: Vector3 = p.tool
		p.grip = (Figure._grip(d) * Figure._grip(Vector3.UP).inverse()).slerp(grip, w)
		p.tool = p.grip.y
	if spacing != 0.0:
		var offset: Vector3 = grip.y * spacing
		for i in 2:
			right = other + (right + offset - other).limit_length(0.519) - offset
			right = shoulder + (right - shoulder).limit_length(0.519)
		left = right + offset
	right = j[6].lerp(right, w)
	left = j[4].lerp(left, w)
	j[6] = shoulder + (right - shoulder).limit_length(0.519)
	j[4] = other + (left - other).limit_length(0.519)
	# Keep the poles wide. A strong backward bias here makes the elbow flip
	# when a high wrist passes back across the shoulder on the downswing.
	j[5] = j[5].lerp(Pose.two(shoulder, j[6], 0.27, 0.25, Vector3(1.0, -0.20, -0.11)), minf(1.0, w * 3.0))
	j[3] = j[3].lerp(Pose.two(other, j[4], 0.27, 0.25, Vector3(-0.7, -0.3, -0.8)), minf(1.0, w * 3.0))
	p.j = j

static func _mouth(p: Dictionary) -> Vector3:
	return p.j[2] + Basis(p.head as Quaternion) * Vector3(0, -0.055, 0.146)

static func _eat(p: Dictionary, t: float) -> void:
	var bite := smoothstep(0.08, CONTACT, t) * (1.0 - smoothstep(0.63, 0.94, t))
	var w := smoothstep(0.0, 0.20, t) * (1.0 - smoothstep(0.76, 1.0, t))
	var chew := sin(maxf(0.0, t - CONTACT) * 36.0)
	p.head = p.head.slerp(Quaternion(Vector3.RIGHT, 0.32 - bite * 0.21 + chew * 0.07), w)
	var food := (p.j[0] as Vector3).lerp(_mouth(p), bite) + Vector3(0.26 * (1.0 - bite), 0, 0.20 * sin(bite * PI))
	_hands(p, w, food, p.j[1] + Vector3(-0.15, -0.22, 0.23))

static func _reach(p: Dictionary, t: float, point: Vector3, action: String, stature: float) -> void:
	var scoop := action == "drink"
	var low := scoop or action == "pickup"
	var brace := action in ["work", "mine"]
	var high := action == "reach"
	var sink := smoothstep(0.0, 0.48, t) * (1.0 - smoothstep(0.59, 1.0, t))
	var lift := smoothstep(0.57, 0.83, t)
	var depth := 0.32
	var height := 0.86
	if low:
		depth = 1.0
		height = 0.085
	elif brace:
		depth = 0.72
		height = 0.45 if action == "mine" else 0.37
	elif action == "pluck":
		depth = 0.55
		height = 0.55
	elif high:
		depth = 0.08
		height = 1.09
	var hip := Vector3(-0.034, 0.84 - 0.455 * depth, 0.095 - depth * 0.10)
	var nod := 0.34 + depth * 0.86
	if scoop: nod -= 0.92 * lift
	_stance(p, sink, hip, 0.36 + depth * 0.94, -0.34 if not scoop else 0.0, nod, 0.14 - 0.06 * depth)
	point.z = clampf(point.z - (0.19 if high else 0.35 if action == "mine" else 0.0), 0.23, 0.84)
	point.y = height / stature
	var pull := smoothstep(0.56, 0.74, t)
	var palm := point
	if scoop:
		palm = point.lerp(_mouth(p), lift) + Vector3(0.052, 0, 0.085 * sin(lift * PI))
	elif brace:
		# Brace with one hand and drive the other down into the work.
		palm += Vector3(0.07, 0.31, -0.11) * (1.0 - _drive(t))
		palm += Vector3(0.06, 0.16, -0.07) * pull
		if action == "mine": palm = palm.lerp(p.j[1] + Vector3(0.145, -0.13, 0.26), lift)
	else:
		var carry: Vector3 = p.j[1] + Vector3(0.145, -0.13, 0.26)
		palm = point.lerp(carry, lift)
		palm.y += 0.095 * sin(pull * PI)
	var support: Vector3 = p.j[7] + Vector3(-0.045, 0.085, 0.02)
	if scoop: support = palm - Vector3(0.104, 0, 0)
	elif brace: support = point + Vector3(-0.19, 0.02, -0.10)
	elif not low: support = p.j[1] + Vector3(-0.25, -0.19, 0.26)
	var reach := smoothstep(0.06, 0.43 if brace else CONTACT, t)
	_hands(p, reach * (1.0 - smoothstep(0.84 if scoop else 0.78, 1.0, t)), palm, support)

## Constant angular acceleration into the stop. After contact, the load kicks
## the handle back, then the wrists damp out the oscillation.
static func _drive(t: float) -> float:
	var u := clampf((t - 0.27) / (CONTACT - 0.27), 0.0, 1.0)
	return u * u

static func _spring(t: float) -> float:
	var elapsed := maxf(0.0, t - CONTACT)
	return sin(elapsed * 29.0) * exp(-12.0 * elapsed)

static func _grip(yaw: float, pitch: float, roll := 0.0) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, roll)

static func _swing(p: Dictionary, t: float, point: Vector3, action: String, tool: String, stature: float) -> void:
	var dig := action == "dig"
	var chop := action == "chop"
	var w := smoothstep(0.0, 0.30, t) * (1.0 - smoothstep(0.72, 1.0, t))
	var drive := _drive(t)
	var commit := smoothstep(0.20, 0.61, t)
	var recoil := _spring(t)
	var release := smoothstep(0.62, 0.90, t)
	var depth := 0.0 if chop else 1.0 if dig else 0.68
	var hip := Vector3(0.04, 0.80 - commit * (0.045 + 0.165 * depth) - recoil * 0.037, lerpf(-0.035, 0.11, commit))
	var bend := 0.04 + commit * (0.34 + 0.50 * depth) + recoil * 0.056
	_stance(p, w, hip, bend, lerpf(0.74, -0.14, commit), 0.32 + depth * 0.64, 0.18)
	# Contact is the cutting edge of the mesh in hands_gear.gd.
	var edge := Vector3(0, 0.36, 0.165)
	match tool:
		"pick": edge = Vector3(0, 0.37, 0.29)
		"hammer": edge = Vector3(0, 0.36, 0.10)
		"shovel": edge = Vector3(0, 0.83, 0.02)
		"hoe": edge = Vector3(0, 0.54, 0.17)
	var pitch := 1.12 if chop else 2.74 if dig else 2.08
	var contact := _grip(-0.11, pitch, -0.50 if chop else 0.0)
	var windup := _grip(-0.47, -0.68 if not dig else 0.95, -0.43)
	var grip := windup.slerp(contact, drive) * Basis(Vector3.RIGHT, -0.31 * recoil - 0.46 * release)
	point.y = (0.955 if chop else 0.06 if dig else 0.45) / stature
	point.z = clampf(point.z - (0.19 if chop else 0.0 if dig else 0.35), 0.56, 1.08)
	var raised := Vector3(0.28, 1.26, 0.36) if dig else Vector3(0.28, 1.61, 0.19)
	var right := raised.lerp(point - contact * edge, drive)
	right += Vector3(0.035, 0.11, 0.12) * sin(drive * PI) + Vector3(0.02, 0.06, -0.14) * release
	_hands(p, w, right, Vector3.ZERO, grip, -0.122 if not dig else -0.22)

static func _strike(p: Dictionary, t: float, tool: String, cast: bool) -> void:
	var spear := tool == "spear"
	var w := smoothstep(0.0, 0.26, t) * (1.0 - smoothstep(0.65, 1.0, t))
	var commit := smoothstep(0.19, 0.60, t)
	var drive := _drive(t)
	var shock := _spring(t)
	var twist := lerpf(0.62, 0.11 if spear else -0.56, commit)
	_stance(p, w, Vector3(0.015, 0.79, lerpf(-0.04, 0.12, commit)), commit * 0.39, twist, 0.18, 0.19)
	if spear:
		var spear_hand := Vector3(0.23, 1.04, -0.14).lerp(Vector3(0.09, 1.13, 0.44), drive)
		spear_hand.z -= 0.095 * shock
		_hands(p, w, spear_hand, Vector3.ZERO, _grip(-0.13, 1.49 + 0.10 * drive), lerpf(0.43, 0.22, drive))
		return
	var raised := cast or tool not in ["", "knife"]
	var chamber := Vector3(0.34, 1.54 if raised else 1.21, 0.12)
	var strike := Vector3(0.16, 1.17, 0.61) if cast else Vector3(0.05, 1.11, 0.81)
	var hand := chamber.lerp(strike, drive)
	if cast: hand.z += 0.16 * sin(drive * PI)
	hand.z -= 0.075 * shock
	var grip := _grip(-0.20, lerpf(-0.60 if raised else 0.95, 1.31 if cast else 1.56, drive) + 0.31 * shock)
	_hands(p, w, hand, Vector3(-0.24, 1.21, 0.34 - 0.24 * commit), grip)

static func _spear_fish(p: Dictionary, t: float, point: Vector3) -> void:
	var w := smoothstep(0.0, 0.29, t) * (1.0 - smoothstep(0.71, 1.0, t))
	var commit := smoothstep(0.21, 0.58, t)
	_stance(p, w, Vector3(0.02, 0.77 - commit * 0.13, 0.09), commit * 0.66, 0.33, 0.83, 0.19)
	# With the point at water level, solve for the shaft angle that keeps
	# the grip just ahead of the chest. Slide both hands down the same line.
	point.z = clampf(point.z, 0.74, 1.25)
	var forward := (point.z - 0.49) / 1.10
	var grip := _grip(-0.13, PI - asin(forward))
	var right := point - grip.y * (0.65 + 0.45 * _drive(t) - 0.12 * _spring(t))
	_hands(p, w, right, Vector3.ZERO, grip, 0.23)

static func _reel(p: Dictionary, t: float) -> void:
	var w := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.76, 1.0, t))
	var tug := smoothstep(0.20, CONTACT, t) - _spring(t) * 0.18
	_stance(p, w, Vector3(0, 0.79, -0.06 * tug), 0.29 - 0.38 * tug, 0.36, 0.27, 0.14)
	var rod := _grip(-0.16, 1.26 - 0.66 * tug)
	var right := Vector3(0.09, 1.05 + tug * 0.22, 0.47 - tug * 0.24)
	var turn := t * TAU * 2.0
	var left := right + Vector3(-0.13, cos(turn) * 0.072, sin(turn) * 0.072)
	_hands(p, w, right, left, rod)
