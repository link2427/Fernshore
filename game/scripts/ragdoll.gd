class_name Ragdoll extends RefCounted
## A dead animal goes limp. The trunk rolls over (Figure.pose), legs, neck and tail hang from it as chains of joints:
## they keep the length of their bones, fall, and come to rest against the ground, the body and each other.
## Everything is worked out in the space of the figure, where the ground is at height 0, and only on this computer.

const TIGHT := 5               # rounds of keeping lengths and gaps
const STILL := 1.1             # seconds after the trunk has landed until nothing moves any more
var points := []               # [joint, place, place before, joint or root it hangs from, length, radius, leg number or -1, how stiff]
var landed := 0.0              # how long the trunk has lain still
var trunk_was := Transform3D.IDENTITY
var hips := []

static func fits(rig: String) -> bool: return Gait.FOUR.has(rig) or Gait.TWO.has(rig)

## Where each chain starts, in the resting animal: [root, joints on it, radius, leg number, stiffness]
static func chains(rig: String, p: Dictionary) -> Array:
	var bones := Pose.bones(rig, p)
	var list := []
	if Gait.FOUR.has(rig):
		var o: Dictionary = Gait.FOUR[rig]
		var tail := 3 + int(o.has("neck")) + int(o.has("jaw"))
		list.append([bones[1][0], [8, 1] if o.has("neck") else [1], 0.10, -1, 2.6])
		list.append([bones[tail][0], [7, 2], 0.05, -1, 2.2])
		for n in 4: list.append([bones[tail + 2 + n * 3][0], [3 + n], 0.09, n, 0.5])
	else:
		list.append([bones[1][0], [1, 2], 0.10, -1, 2.6])
		list.append([bones[5][0], [3, 4], 0.05, -1, 2.2])
		for s in 2: list.append([bones[7 + s * 4][0], [5 + s * 3, 6 + s * 3, 7 + s * 3], 0.07, s, 0.5])
	return list

func start(rig: String, p: Dictionary, at: Transform3D) -> void:
	points.clear()
	hips.clear()
	landed = 0.0
	trunk_was = at
	for c: Array in chains(rig, p):
		var from: Vector3 = c[0]
		hips.append(from)
		var before := -hips.size()      # below 0: a root
		for k: int in c[1]:
			var here: Vector3 = at * p.j[k]
			points.append([k, here, here, before, (at.basis * (p.j[k] - from)).length(), c[2], c[3], c[4], from.direction_to(p.j[k]), hips.size() - 1])
			from = p.j[k]
			before = points.size() - 1

## Moves the joints of p. `at` is how the trunk lies now.
func step(rig: String, p: Dictionary, at: Transform3D, dt: float) -> void:
	if points.is_empty(): start(rig, p, at)
	var j: PackedVector3Array = p.j
	var trunk: Array = Pose.bones(rig, p)[0]
	var left := minf(dt, 0.1)
	var whole := left
	var from := trunk_was
	var moves := not from.is_equal_approx(at)
	while left > 0.0001 and (moves or landed < STILL):
		var t := minf(left, 1.0 / 120.0)
		left -= t
		landed = 0.0 if moves else landed + t
		var now := from.interpolate_with(at, 1.0 - left / whole) if moves else at
		_tick(now, now * trunk[0], now * trunk[1], trunk[2] * now.basis.x.length(), t)
	trunk_was = at
	var back := at.affine_inverse()
	for o: Array in points: j[o[0]] = back * o[1]
	p.j = j

func _tick(at: Transform3D, a: Vector3, b: Vector3, thick: float, t: float) -> void:
	# What swings loses its speed soon after the trunk has come down
	var keeps := 0.994 * (1.0 - smoothstep(0.0, STILL * 0.6, landed))
	for o: Array in points:
		var here: Vector3 = o[1]
		var v: Vector3 = (here - o[2]) * keeps
		o[2] = here
		here += v.limit_length(0.05) + Vector3.DOWN * 8.0 * t * t * (1.0 if landed == 0.0 else maxf(keeps, 0.35))
		var root: Vector3 = at * hips[-1 - o[3]] if o[3] < 0 else points[o[3]][1]
		here = here.lerp(root + (at.basis * o[8]).normalized() * o[4], (1.0 - exp(-t * o[7])) * maxf(keeps, 0.0))      # joints do not bend freely
		o[1] = here
	for i in TIGHT:
		for o: Array in points:
			var root: Vector3 = at * hips[-1 - o[3]] if o[3] < 0 else points[o[3]][1]
			var way: Vector3 = o[1] - root
			var long := way.length()
			# A leg drawn as one piece folds at the knee, so it may also be shorter
			var folds: bool = o[6] >= 0 and points.size() > 6 and o[3] < 0 and Gait.FOUR.size() > 0 and _one_piece(o)
			var want: float = clampf(long, o[4] * 0.62, o[4] * 1.04) if folds else o[4]
			if long > 0.0001: o[1] = root + way * (want / long)
			_clear(o, a, b, thick, at)
		for n in points.size():
			for m in range(n + 1, points.size()):
				var one: Array = points[n]
				var two: Array = points[m]
				if one[6] < 0 or two[6] < 0 or one[6] == two[6]: continue
				var gap: Vector3 = one[1] - two[1]
				var need: float = one[5] + two[5] + 0.03
				if gap.length() >= need: continue
				var shove := (gap.normalized() if gap.length() > 0.001 else Vector3.UP) * (need - gap.length()) * 0.5
				one[1] += shove
				two[1] -= shove

	# Whatever touches the ground or the body stops there. A correction must never throw a limb
	for o: Array in points:
		var here: Vector3 = o[1]
		var moved: Vector3 = here - o[2]
		var touches: bool = here.y <= o[5] + 0.004
		if o[6] >= 0 and not touches: touches = here.distance_to(Geometry3D.get_closest_point_to_segment(here, a, b)) <= thick + o[5] + 0.004
		o[2] = here - moved * (0.25 if touches else 1.0)

func _one_piece(o: Array) -> bool:
	for q: Array in points: if q[6] == o[6] and q != o: return false
	return true

## Out of the trunk and above the ground
func _clear(o: Array, a: Vector3, b: Vector3, thick: float, at: Transform3D) -> void:
	var here: Vector3 = o[1]
	if o[6] >= 0:
		var on := Geometry3D.get_closest_point_to_segment(here, a, b)
		var out := here - on
		var need: float = thick + o[5]
		if out.length() < need: here = on + (out.normalized() if out.length() > 0.001 else Vector3.UP) * need
		# Hips and shoulders bend towards the belly, never over the back
		var belly := -at.basis.y.normalized()
		var past: float = (here - at * hips[o[9]]).dot(belly) - o[4] * (0.55 if o[3] < 0 else 0.45)
		if past < 0.0: here -= belly * past
	here.y = maxf(here.y, o[5])
	o[1] = here
