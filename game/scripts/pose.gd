class_name Pose extends RefCounted
## Where every joint is at any moment, worked out from how far through a step somebody is. Nothing here is a fixed
## picture: standing, walking, running and hitting are mixed in any amount, so one always flows into the next.
## Metres; x to the figure's left hand side on the screen when it faces you, y up, z the way it faces.

const SWING := 4.0      # 0 rest, 1 drawn back, 2 strike, 3 follow through, 4 rest

# Hand and weapon at windup, contact and follow-through. The neutral keyframes
# come from the current stride, so a cut can begin on either foot.
const STRIKES := {
	"thrust": [[Vector3(0.32, 1.15, -0.17), Vector3(0.10, 1.30, 0.65), Vector3(0.20, 1.14, 0.47)],
		[Vector3(-0.21, 0.10, 1), Vector3(-0.02, -0.05, 1), Vector3(-0.15, -0.20, 1)]],
	"sweep": [[Vector3(0.61, 1.28, 0), Vector3(0, 1.16, 0.56), Vector3(-0.36, 1.05, 0.38)],
		[Vector3(1, 0.08, -0.18), Vector3(0.04, 0.04, 1), Vector3(-1, -0.25, 0.23)]],
	"chop": [[Vector3(0.41, 1.66, -0.05), Vector3(0.16, 1.26, 0.53), Vector3(-0.04, 0.91, 0.44)],
		[Vector3(0.32, 0.7, -0.61), Vector3(-0.14, 0.11, 1), Vector3(-0.28, -0.72, 0.65)]],
	"smash": [[Vector3(0.20, 1.84, -0.09), Vector3(0.14, 1.24, 0.55), Vector3(0.14, 0.78, 0.44)],
		[Vector3(0, 0.72, -0.76), Vector3(0, -0.04, 1), Vector3(0, -0.94, 0.36)]],
	"jab": [[Vector3(0.32, 1.14, 0.05), Vector3(0.13, 1.23, 0.62), Vector3(0.24, 1.28, 0.34)],
		[Vector3(-0.1, 0.54, 1), Vector3(0, 0.14, 1), Vector3(-0.18, 0.5, 1)]],
	"cut": [[Vector3(0.51, 1.50, 0.05), Vector3(0.03, 1.38, 0.57), Vector3(-0.25, 1.05, 0.30)],
		[Vector3(1, 0.48, -0.05), Vector3(-0.16, 0.16, 1), Vector3(-1, -0.24, 0.41)]],
	"throw": [[Vector3(0.34, 1.63, -0.29), Vector3(0.14, 1.54, 0.60), Vector3(-0.12, 1.03, 0.44)],
		[Vector3(-0.2, 0.28, 1), Vector3(-0.03, 0.1, 1), Vector3(0, -0.62, 1)]],
	"punch": [[Vector3(0.28, 1.32, 0.13), Vector3(0.10, 1.43, 0.62), Vector3(0.16, 1.23, 0.44)],
		[Vector3.UP, Vector3.BACK, Vector3.UP]],
	"bash": [[Vector3(0.31, 1.02, 0.33), Vector3(0.38, 1.1, -0.14), Vector3(0.30, 1.07, 0.06)],
		[Vector3(0, 1, 0.42), Vector3(0.42, 1, 0.34), Vector3(0.35, 1, 0.3)]],
}

## Where a foot is during a step: x forward, y up, z how far the heel is lifted (radians). While it carries weight it
## stays on one spot of the ground, moving back exactly as fast as the body moves on, so feet do not slide.
static func foot(t: float, reach: float, carry: float, lift: float, heel: float) -> Vector3:
	t = fposmod(t, 1.0)
	if t < carry:
		var k := t / carry
		var up := pow(maxf(0.0, (k - 0.6) / 0.4), 2.0)
		return Vector3(reach - 2.0 * reach * k, heel * up, up * 0.75)
	var k := (t - carry) / (1.0 - carry)
	return Vector3(-reach + 2.0 * reach * smoothstep(0.0, 1.0, k), lift * sin(k * PI) + heel * pow(1.0 - k, 2.0), 0.75 * pow(1.0 - k, 1.5) - 0.22 * sin(k * PI) * k)

## Knee or elbow between two points
static func two(root: Vector3, end: Vector3, a: float, b: float, bend: Vector3) -> Vector3:
	var d := end - root
	var l := clampf(d.length(), 0.01, a + b - 0.001)
	var x := (a * a - b * b + l * l) / (2.0 * l)
	var h := sqrt(maxf(0.0, a * a - x * x))
	var n := d.normalized()
	return root + n * x + (bend - n * bend.dot(n)).normalized() * h

static func along(keys: Array, k: float) -> Vector3:
	var i := clampi(int(k), 0, keys.size() - 2)
	return keys[i].lerp(keys[i + 1], smoothstep(0.0, 1.0, k - i))

static func mix(a: Array, b: Array, k: float) -> Array:
	if k <= 0.0: return a
	if k >= 1.0: return b
	var r := []
	for i in a.size(): r.append(lerp(a[i], b[i], k))
	return r

## go: 0 standing to 1 moving. run: 0 walking to 1 running. u: part of the step, 0 to 1. hit: 0 to 4, see SWING.
## Gives {j, twist, pitch}, with j as in art/bake/sculpt.gdshader.
static func person(u: float, go: float, run: float, hit := 0.0, time := 0.0, style := "") -> Dictionary:
	var c := cos(u * TAU)
	var air := sin(time * 1.7) * 0.006
	# pelvis, chest above it, left foot, right foot, left hand, right hand, tool, twist, heels
	var p := [Vector3(0, 0.90, 0), Vector3(0, 0.41 + air, 0.02), Vector3(-0.10, 0.07, 0.03), Vector3(0.105, 0.07, -0.02),
		Vector3(-0.285, 0.90 + air, 0.07), Vector3(0.285, 0.95 + air, 0.17), Vector3(0.12, 0.75, 0.62), 0.0, 0.0, 0.0]
	if go > 0.0:
		var side := -0.018 * cos((u - 0.3) * TAU)
		var a := foot(u, 0.33, 0.60, 0.08, 0.09)
		var b := foot(u + 0.5, 0.33, 0.60, 0.08, 0.09)
		var walk := [Vector3(side, 0.893 - 0.026 * c * c, 0), Vector3(-side * 0.6, 0.41, 0.035), Vector3(-0.085, 0.07 + a.y, a.x), Vector3(0.085, 0.07 + b.y, b.x),
			Vector3(-0.275, 0.90 + 0.03 * absf(c), 0.05 - 0.20 * c), Vector3(0.275, 0.96, 0.14 + 0.10 * c), Vector3(0.12, 0.75, 0.62), 0.13 * c, a.z, b.z]
		a = foot(u, 0.44, 0.36, 0.26, 0.16)
		b = foot(u + 0.5, 0.44, 0.36, 0.26, 0.16)
		var fast := [Vector3(0, 0.85 + 0.035 * cos((u - 0.43) * 2.0 * TAU), 0), Vector3(0, 0.40, 0.13), Vector3(-0.07, 0.07 + a.y, a.x), Vector3(0.07, 0.07 + b.y, b.x),
			Vector3(-0.24, 1.06 - 0.05 * c, 0.16 - 0.27 * c), Vector3(0.25, 1.06 + 0.03 * c, 0.22 + 0.17 * c), Vector3(0.12, 0.75, 0.62), 0.22 * c, a.z * 1.2, b.z * 1.2]
		p = mix(p, mix(walk, fast, run), go)
	if hit > 0.0 and hit < SWING:
		# A long gather, a fast release through the contact frame, then recovery.
		hit = remap(hit, 0, 1.4, 0, 1) if hit < 1.4 else remap(hit, 1.4, 2.0, 1, 2) if hit < 2.0 else remap(hit, 2.0, 2.55, 2, 3) if hit < 2.55 else remap(hit, 2.55, 4.0, 3, 4)
		var on := sin(hit / SWING * PI)
		var keys: Array = STRIKES.get(style, STRIKES.chop)
		p[5] = along([p[5]] + keys[0] + [p[5]], hit)
		p[6] = along([p[6]] + keys[1] + [p[6]], hit)
		p[1] += along([Vector3.ZERO, Vector3(0, 0, -0.05), Vector3(0, -0.03, 0.13), Vector3(0, -0.07, 0.14), Vector3.ZERO], hit)
		p[7] += along([Vector3.ZERO, Vector3(0.47, 0, 0), Vector3(-0.37, 0, 0), Vector3(-0.62, 0, 0), Vector3.ZERO], hit).x * (-1.0 if style == "bash" else 1.0)
		p[2].z += 0.17 * on * (1.0 - go)
		p[3].z -= 0.14 * on * (1.0 - go)
	return _person(p)

static func _person(p: Array) -> Dictionary:
	var pel: Vector3 = p[0]
	var ch: Vector3 = p[1] + pel
	var j := PackedVector3Array()
	j.resize(14)
	var arm := Basis(Vector3.UP, p[7]) * Vector3(0.19, 0.05, 0)
	var hip := Basis(Vector3.UP, -p[7] * 0.5) * Vector3(0.09, 0, 0)
	j[0] = pel
	j[1] = ch
	j[2] = ch + Vector3(0, 0.27, 0.03)
	j[4] = p[4]
	j[3] = two(ch + Vector3(-arm.x, 0.05, -arm.z), p[4], 0.27, 0.25, Vector3(-0.5, -0.2, -1))
	j[6] = p[5]
	j[5] = two(ch + arm, p[5], 0.27, 0.25, Vector3(0.6, -0.4, -1))
	j[8] = p[2]
	j[7] = two(pel + Vector3(-hip.x, -0.02, -hip.z), p[2], 0.42, 0.42, Vector3(-0.08, 0, 1))
	j[10] = p[3]
	j[9] = two(pel + Vector3(hip.x, -0.02, hip.z), p[3], 0.42, 0.42, Vector3(0.08, 0, 1))
	j[11] = p[6].normalized()
	return {"j": j, "twist": p[7], "pitch": [p[8], p[9]]}

static func person_rest() -> Dictionary:
	return _person([Vector3(0, 0.90, 0), Vector3(0, 0.41, 0.02), Vector3(-0.15, 0.07, 0), Vector3(0.15, 0.07, 0), Vector3(-0.52, 1.02, 0.03), Vector3(0.52, 1.02, 0.03), Vector3(0, 1, 0), 0.0, 0.0, 0.0])

static func fernback(u: float, go: float, run: float, _hit := 0.0, time := 0.0, dip := 0.0, low := 0.0) -> Dictionary:
	var w := u * TAU
	var graze := sin(time * 0.9) * 0.02 + sin(time * 2.3) * 0.008
	# body, head, tail middle, tail tip, feet, heels
	var p := [Vector3(0, 0.66 + sin(time * 1.3) * 0.004, 0), Vector3(sin(time * 0.37) * 0.10, 0.28 + graze, 0.95), Vector3(0, 0.60, -1.06), Vector3(0.05 + sin(time * 0.8) * 0.07, 0.38, -1.62),
		Vector3(-0.27, 0.05, 0.46), Vector3(0.27, 0.05, 0.40), Vector3(-0.27, 0.05, -0.48), Vector3(0.27, 0.05, -0.41)]
	if go > 0.0:
		var walk := [Vector3(sin(w) * 0.025, 0.66 - 0.012 * cos(w * 2.0), 0), Vector3(sin(w - 0.6) * 0.045, 0.42 + 0.015 * sin(w * 2.0), 1.0), Vector3(-sin(w - 0.5) * 0.09, 0.60, -1.06), Vector3(-sin(w - 1.4) * 0.22, 0.42, -1.62)]
		var fast := [Vector3(sin(w) * 0.02, 0.66 - 0.025 * cos(w * 2.0), 0), Vector3(sin(w - 0.6) * 0.03, 0.60, 1.0), Vector3(-sin(w - 0.5) * 0.07, 0.62, -1.06), Vector3(-sin(w - 1.4) * 0.18, 0.50, -1.62)]
		for n in 4:      # walking: one foot after the other. Fleeing: opposite corners together
			var x := -0.27 if n % 2 == 0 else 0.27
			var z := 0.43 if n < 2 else -0.44
			var a := foot(u + [0.75, 0.25, 0.0, 0.5][n], 0.19, 0.68, 0.075, 0.02)
			var b := foot(u + [0.0, 0.5, 0.5, 0.0][n], 0.25, 0.46, 0.13, 0.03)
			walk.append(Vector3(x, 0.05 + a.y, z + a.x))
			fast.append(Vector3(x, 0.05 + b.y, z + b.x))
		p = mix(p, mix(walk, fast, run), go)
	if dip > 0.0:      # grazing or drinking
		var k := smoothstep(0.0, 1.0, dip)
		p[1] = p[1].lerp(Vector3(sin(time * 0.8) * 0.10, 0.13 + absf(sin(time * 4.0)) * 0.025, 0.95), k)
	if low > 0.0:      # lying down to sleep
		var k := smoothstep(0.0, 1.0, low)
		var to := [Vector3(0, 0.37 + sin(time * 1.1) * 0.010, 0), Vector3(0.10, 0.16, 0.93), Vector3(0.05, 0.27, -1.06), Vector3(0.30, 0.10, -1.55), Vector3(-0.36, 0.05, 0.56), Vector3(0.36, 0.05, 0.52), Vector3(-0.36, 0.05, -0.34), Vector3(0.36, 0.05, -0.30)]
		for i in 8: p[i] = p[i].lerp(to[i], k)
	var j := PackedVector3Array()
	j.resize(14)
	j[0] = p[0]; j[1] = p[1]; j[7] = p[2]; j[2] = p[3]
	for n in 4: j[3 + n] = p[4 + n]
	return {"j": j, "twist": 0.0, "pitch": [0.0, 0.0]}

static func duskrunner(u: float, go: float, run: float, hit := 0.0, time := 0.0, dip := 0.0, low := 0.0) -> Dictionary:
	var w := u * TAU
	var on := sin(clampf(hit / SWING, 0.0, 1.0) * PI)
	var gape := 0.06 + 0.60 * sin(clampf(hit / 2.2, 0.0, 1.0) * PI)
	# body, neck, head (both from the body), tail middle, tail tip, feet, heels
	var p := [Vector3(0, 0.83 + sin(time * 1.9) * 0.005, 0), Vector3(sin(time * 0.6) * 0.03, 0.27, 0.52), Vector3(sin(time * 0.6) * 0.09, 0.47 + sin(time * 1.9) * 0.008, 0.66), Vector3(sin(time * 0.7) * 0.03, 0.05, -0.82), Vector3(sin(time * 0.7 - 0.8) * 0.12, 0.10, -1.52),
		Vector3(-0.13, 0.035, 0.16), Vector3(0.13, 0.035, 0.02), 0.0, 0.0]
	if go > 0.0:
		var bob := -0.018 * cos(w * 2.0)
		var a := foot(u, 0.34, 0.62, 0.13, 0.07)
		var b := foot(u + 0.5, 0.34, 0.62, 0.13, 0.07)
		var walk := [Vector3(-0.015 * cos(w - 1.9), 0.83 + bob, 0), Vector3(0, 0.27 - bob * 0.6, 0.52 + 0.01 * sin(w * 2.0)), Vector3(0, 0.47 - bob, 0.66 + 0.03 * sin(w * 2.0)), Vector3(-sin(w - 0.4) * 0.05, 0.05, -0.82), Vector3(-sin(w - 1.3) * 0.17, 0.10, -1.52),
			Vector3(-0.13, 0.035 + a.y, 0.04 + a.x), Vector3(0.13, 0.035 + b.y, 0.04 + b.x), a.z, b.z]
		bob = 0.030 * cos((u - 0.43) * 2.0 * TAU)
		a = foot(u, 0.46, 0.36, 0.27, 0.12)
		b = foot(u + 0.5, 0.46, 0.36, 0.27, 0.12)
		var fast := [Vector3(0, 0.83 + bob, 0), Vector3(0, 0.21 - bob * 0.6, 0.59), Vector3(0, 0.31 - bob, 0.79), Vector3(-sin(w - 0.4) * 0.04, 0.06, -0.82), Vector3(-sin(w - 1.3) * 0.12, 0.13, -1.52),
			Vector3(-0.12, 0.035 + a.y, 0.04 + a.x), Vector3(0.12, 0.035 + b.y, 0.04 + b.x), a.z, b.z]
		p = mix(p, mix(walk, fast, run), go)
	p[1] += Vector3(0, -0.12, 0.12) * on
	p[2] += Vector3(0, -0.30, 0.22) * on
	if dip > 0.0:
		var k := smoothstep(0.0, 1.0, dip)
		var tug := sin(time * 5.0) * 0.03
		p[0] = p[0].lerp(Vector3(0, 0.68, 0), k)
		p[1] = p[1].lerp(Vector3(0, -0.12, 0.62), k)
		p[2] = p[2].lerp(Vector3(tug, -0.47 + absf(tug), 0.84), k)
		p[3] = p[3].lerp(Vector3(0, 0.16, -0.80), k)
		gape += 0.16 * k * maxf(0.0, sin(time * 5.0))
	if low > 0.0:
		var k := smoothstep(0.0, 1.0, low)
		var to := [Vector3(0, 0.32 + sin(time * 1.2) * 0.008, 0), Vector3(0.06, 0.05, 0.55), Vector3(0.14, -0.14, 0.78), Vector3(0.08, -0.12, -0.80), Vector3(0.40, -0.22, -1.38), Vector3(-0.17, 0.035, 0.22), Vector3(0.17, 0.035, 0.20)]
		for i in 7: p[i] = p[i].lerp(to[i], k)
	return _duskrunner(p, gape)

static func _duskrunner(p: Array, gape: float) -> Dictionary:
	var b: Vector3 = p[0]
	var j := PackedVector3Array()
	j.resize(14)
	j[0] = b
	for i in 4: j[1 + i] = b + p[1 + i]
	for s in 2:
		var ft: Vector3 = p[5 + s]
		var up := maxf(0.0, ft.y - 0.035)
		var an := ft + Vector3(0, 0.23 - up * 0.25, -0.13 - up * 0.35)
		j[5 + s * 3] = two(b + Vector3(-0.113 if s == 0 else 0.113, -0.02, -0.12), an, 0.36, 0.36, Vector3(0, 0, 1))
		j[6 + s * 3] = an
		j[7 + s * 3] = ft
	j[11] = Vector3(gape, 0, 0)
	return {"j": j, "twist": 0.0, "pitch": [p[7], p[8]]}

static func fernback_rest() -> Dictionary:
	var r := fernback(0.0, 0.0, 0.0)
	r.j[1] = Vector3(0, 0.44, 1.0)
	r.j[2] = Vector3(0, 0.42, -1.62)
	r.j[3].z = 0.43; r.j[4].z = 0.43; r.j[5].z = -0.44; r.j[6].z = -0.44
	return r

static func duskrunner_rest() -> Dictionary:
	return _duskrunner([Vector3(0, 0.83, 0), Vector3(0, 0.27, 0.52), Vector3(0, 0.47, 0.66), Vector3(0, 0.05, -0.82), Vector3(0, 0.10, -1.52), Vector3(-0.15, 0.035, 0.04), Vector3(0.15, 0.035, 0.04), 0.0, 0.0], 0.42)

static func of(kind: String, u: float, go: float, run: float, hit := 0.0, time := 0.0, dip := 0.0, low := 0.0, threat := 0.0) -> Dictionary:
	if Gait.knows(kind): return Gait.of(kind, u, go, run, hit, time, dip, low, threat)
	match kind:
		"fernback": return _rear_up(fernback(u, go, run, hit, time, dip, low), 1, Vector3(0, 0.36, -0.03), threat)
		"duskrunner": return _rear_up(duskrunner(u, go, run, hit, time, dip, low), 2, Vector3(0, -0.24, 0.12), threat)
	return person(u, go, run, hit, time)

## Threatening somebody: the head up or stretched out, the tail lashing, the mouth open
static func _rear_up(p: Dictionary, head: int, by: Vector3, threat: float) -> Dictionary:
	if threat <= 0.0: return p
	var j: PackedVector3Array = p.j
	var time := Time.get_ticks_msec() * 0.001
	j[head] += (by + Vector3(sin(time * 2.2) * 0.04, sin(time * 5.0) * 0.012, 0)) * threat
	if head == 2:
		j[1] += by * 0.5 * threat
		j[4] += Vector3(sin(time * 2.6) * 0.15, 0.20, 0) * threat
		j[11].x = maxf(j[11].x, 0.7 * threat)
	else: j[2] += Vector3(sin(time * 2.6) * 0.25, 0.18, 0) * threat
	p.j = j
	return p

static func rest(kind: String) -> Dictionary:
	if Gait.knows(kind): return Gait.rest(kind)
	match kind:
		"fernback": return fernback_rest()
		"duskrunner": return duskrunner_rest()
	return person_rest()

# ------------------------------------------------------------ people in the other poses of art/person.json, and from one pose into another
## How hips, chest, head and feet are turned, for a pose made here
static func full(p: Dictionary) -> Dictionary:
	p.hips = Quaternion(Vector3.UP, -p.twist * 0.5)
	p.chest = Quaternion(Vector3.UP, p.twist)
	p.head = Quaternion(Vector3.UP, p.twist * 0.25)
	p.feet = [Quaternion(Vector3.RIGHT, p.pitch[0]), Quaternion(Vector3.RIGHT, p.pitch[1])]
	p.tool = p.j[11]
	p.back = 0.06
	p.nod = 0.05
	return p

static var frames := []

static func _frame(i: int) -> Dictionary:
	if frames.is_empty():
		for w: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://art/person.json")):
			var j := PackedVector3Array()
			for k in 14: j.append(Vector3(w.j[k * 3], w.j[k * 3 + 1], w.j[k * 3 + 2]))
			var feet := []
			for s in 2:
				var z := j[11 + s].normalized()
				var y := z.cross(Vector3.RIGHT).normalized()
				feet.append(Basis(y.cross(z), y, z).orthonormalized().get_rotation_quaternion())
			var trunk := Vector3(0, cos(w.back), sin(w.back))
			var thighs := (j[0] - (j[7] + j[9]) * 0.5).normalized()
			var up := (trunk * 0.75 + thighs * (0.9 if absf(w.back) < 1.0 else 0.35)).normalized()
			frames.append({"j": j, "hips": Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up).normalized()).orthonormalized().get_rotation_quaternion(), "chest": Quaternion(Vector3.RIGHT, w.back), "head": Quaternion(Vector3.RIGHT, w.head),
				"feet": feet, "tool": Vector3(w.tool[0], w.tool[1], w.tool[2]).normalized(), "back": float(w.back), "nod": float(w.head)})
	return frames[i]

## Some of the frames as one flowing movement. round: the last one leads back to the first
static func framed(first: int, many: int, at: float, round_again := true) -> Dictionary:
	if many == 1:
		# Breathing, foot placement and hand actions edit these in place. Leave
		# the cached joints untouched for the next frame and the next player.
		var single := _frame(first).duplicate()
		single.j = single.j.duplicate()
		single.feet = single.feet.duplicate()
		return single
	if not round_again: at = clampf(at, 0.0, many - 1.001)
	var i := int(floorf(at))
	var k := at - i
	var pick := func(n: int) -> Dictionary: return _frame(first + (posmod(n, many) if round_again else clampi(n, 0, many - 1)))
	var a: Dictionary = pick.call(i)
	var b: Dictionary = pick.call(i + 1)
	var p := between(a, b, k)
	if round_again and many > 2:      # through all the points instead of from corner to corner
		var before: Dictionary = pick.call(i - 1)
		var after: Dictionary = pick.call(i + 2)
		for n in 11: p.j[n] = (a.j[n] as Vector3).cubic_interpolate(b.j[n], before.j[n], after.j[n], k)
	return p

static func between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	if k >= 1.0: return b
	var j := PackedVector3Array()
	for i in 14: j.append(a.j[i].lerp(b.j[i], k))
	var tool: Vector3 = a.tool.lerp(b.tool, k)
	return {"j": j, "hips": a.hips.slerp(b.hips, k), "chest": a.chest.slerp(b.chest, k), "head": a.head.slerp(b.head, k), "feet": [a.feet[0].slerp(b.feet[0], k), a.feet[1].slerp(b.feet[1], k)],
		"tool": tool.normalized() if tool.length() > 0.05 else b.tool, "back": lerpf(a.back, b.back, k), "nod": lerpf(a.nod, b.nod, k)}

# ------------------------------------------------------------ bones
## Every bone as [from, to, thickness, turn]. A bone whose ends are the same is a block that is only moved and turned.
static func bones(kind: String, p: Dictionary) -> Array:
	if Gait.knows(kind): return Gait.bones(kind, p)
	var j: PackedVector3Array = p.j
	var b := j[0]
	var trunk: Basis = p.get("trunk", Basis.IDENTITY)
	var look: Basis = p.get("look", Basis.IDENTITY)
	var flex: Vector4 = p.get("flex", Vector4.ZERO)
	if kind == "fernback":
		var tail := b + trunk * Vector3(0, 0.10, -0.62)
		var list := [[b + trunk * Vector3(0, 0.05, -0.35), b + trunk.z * 0.35, 0.30, trunk], [b + trunk.z * 0.50, j[1] - look.z * 0.10, 0.12, Basis()], [j[1], j[1], 0.10, look], [tail, j[7], 0.15, Basis()], [j[7], j[2], 0.06, Basis()]]
		for n in 4:
			var s := -1.0 if n % 2 == 0 else 1.0
			var hip := b + trunk * (Vector3(0.21 * s, -0.10, 0.40) if n < 2 else Vector3(0.20 * s, 0.04, -0.40))
			var knee := (b + Vector3(0.25 * s, -0.10, 0.40)).lerp(j[3 + n], 0.48) + Vector3(0.055 * s, 0, -0.06) if n < 2 else (b + Vector3(0.26 * s, 0, -0.40)).lerp(j[3 + n], 0.50) + Vector3(0.02 * s, 0, 0.10)
			var ank := j[3 + n] + Vector3(0, 0.10, -0.015)
			list.append_array([[hip, knee, 0.12 * (1.0 + flex[n]), Basis()], [knee, ank, 0.09, Basis()], [j[3 + n], j[3 + n], 0.09, Basis()]])
		return list
	if kind == "duskrunner":
		var hinge := j[2] + look * Vector3(0, -0.045, 0.02)
		var open := look * Basis(Vector3.RIGHT, j[11].x)
		var list := [[b + trunk * Vector3(0, 0.04, -0.30), b + trunk.z * 0.32, 0.17, trunk], [b + trunk * Vector3(0, 0.05, 0.30), j[1], 0.09, Basis()], [j[1], j[2] - look.z * 0.06, 0.07, Basis()], [j[2], j[2], 0.075, look], [hinge, hinge, 0.02, open], [b + trunk * Vector3(0, 0.06, -0.34), j[3], 0.09, Basis()], [j[3], j[4], 0.03, Basis()]]
		for s in 2:
			var k := 5 + s * 3
			list.append_array([[b + trunk * Vector3(-0.095 if s == 0 else 0.095, 0.02, -0.15), j[k], 0.08 * (1.0 + flex[s]), Basis()], [j[k], j[k + 1], 0.04, Basis()], [j[k + 1], j[k + 2], 0.028, Basis()], [j[k + 2], j[k + 2], 0.03, Basis(Vector3.RIGHT, p.pitch[s] * 0.8)]])
		return list
	if not p.has("chest"): full(p)
	var turn := Basis(p.chest as Quaternion)
	var hips := Basis(p.hips as Quaternion)
	# Carry the local limb axes through a somersault. Otherwise a shin
	# or thigh can twist through 180 degrees as the body passes vertical.
	var limbs: Basis = p.get("limbs", Basis.IDENTITY)
	var arm := turn * Vector3(0.19, 0.05, 0)
	var hip := hips * Vector3(0.09, 0, 0)
	var list := [[b, b, 0.15, hips], [b.lerp(j[1], 0.4), j[1], 0.15, turn], [j[2], j[2], 0.10, Basis(p.head as Quaternion)],
		[j[1] + Vector3(-arm.x, 0.05, -arm.z), j[3], 0.05, limbs], [j[3], j[4], 0.04, limbs], [j[1] + arm, j[5], 0.05, limbs], [j[5], j[6], 0.04, limbs]]
	for s in 2:
		var k := 7 + s * 2
		var side := -1.0 if s == 0 else 1.0
		list.append_array([[b + Vector3(hip.x * side, -0.02, hip.z * side), j[k], 0.08, limbs], [j[k], j[k + 1], 0.06, limbs], [j[k + 1], j[k + 1], 0.05, Basis(p.feet[s] as Quaternion)]])
	return list

## How each bone has moved since the rest pose, as three rows of a matrix for the shader
static func moves(rest_bones: Array, now: Array) -> PackedVector4Array:
	var out := PackedVector4Array()
	out.resize(60)
	for i in now.size():
		var r: Array = rest_bones[i]
		var n: Array = now[i]
		var m: Basis = n[3] * (r[3] as Basis).inverse()
		var was: Vector3 = r[1] - r[0]
		var is_now: Vector3 = n[1] - n[0]
		if was.length() > 0.001:
			var a := was.normalized()
			var b := is_now.normalized()
			var turned := m * a
			m = Basis(Quaternion(turned, b)) * m if turned.dot(b) > -0.999 else m
			# Stretch along the bone to meet the next joint. Muscles can thicken
			# across the bone without displacing either endpoint.
			var width: float = n[2] / r[2]
			var s := is_now.length() / was.length() - width
			m = m * Basis(Vector3(width, 0, 0) + a * a.x * s, Vector3(0, width, 0) + a * a.y * s, Vector3(0, 0, width) + a * a.z * s)
		var o: Vector3 = n[0] - m * r[0]
		for k in 3: out[i * 3 + k] = Vector4(m.x[k], m.y[k], m.z[k], o[k])
	return out

## Layer hand targets and weight shifts over the gait. Elbows and knees are solved
## again after each layer, allowing a player to guard and strafe at the same time.
## Work poses are authored right-handed. Reflect the arm pair, torso twist
## and tool frame together, leaving stance, gaze and travel direction intact.
static func mirror_grip(p: Dictionary) -> void:
	var j: PackedVector3Array = p.j
	for i in [3, 4]:
		var swap := j[i]
		j[i] = j[i + 2]
		j[i + 2] = swap
	for i in range(3, 7): j[i].x *= -1.0
	p.j = j
	p.tool.x *= -1.0
	p.chest.y *= -1.0
	p.chest.z *= -1.0
	if p.has("grip"): p.grip = Basis.FLIP_X * p.grip * Basis.FLIP_X

static func stance(p: Dictionary, a: Actor, direction: Vector2, incline: float) -> void:
	var j: PackedVector3Array = p.j
	var bow := a.held_kind() == "bow"
	var gear: String = a.traits.get("offhand", "")
	var status: Dictionary = a.traits.get("body_look", {})
	var guard := a.traits.has("brace")
	var hit: String = a.get_meta("swing_style", "") if a.swing > 0.0 else ""
	var time := clampf(1.0 - a.doing_for / maxf(0.01, a.doing_all), 0.0, 1.0)
	var beat := sin(time * PI)
	var swing := sin(a.swing * PI)
	var solve := a.pose in Actor.FREE or a.pose in ["crouch", "sneak", "haul", "carry", "aim", "draw"]
	if not solve: return
	var moving := a.go * (1.0 if a.pose != "aim" else 0.5)
	var change := Vector3.ZERO
	# Local forward is +Z. Feet still travel along velocity when the body turns.
	if direction.length() > 0.5 and moving > 0.0 and a.pose in Actor.FREE:
		p.feet = p.feet.duplicate()
		for i in 2:
			var k := i * 2 + 8
			var forward: float = j[k].z * moving
			j[k].z += forward * (direction.y - 1.0)
			j[k].x += forward * direction.x
			p.feet[i] = Quaternion(Vector3.UP, direction.x * 0.6) * p.feet[i]
	var tired: float = status.get("tired", 0.0)
	if a.winded: tired = 1.0
	var sigh := tired * (0.8 + 0.2 * sin(a.since * 6.5))
	var lean := maxf(-0.14, incline * 0.52) + 0.21 * sigh
	j[1] += Vector3(0, -absf(lean) * 0.078, lean * 0.28)
	j[2] += Vector3(0, -absf(lean) * 0.14, lean * 0.36)
	p.chest = Quaternion(Vector3.RIGHT, lean) * p.chest
	p.head = Quaternion(Vector3.RIGHT, sigh * 0.23) * p.head
	if gear == "shield" or a.held_kind() == "shield":
		var i := 4 if gear == "shield" else 6
		var side := -1.0 if i == 4 else 1.0
		j[i] = j[1] + Vector3(side * 0.30, -0.24, 0.22)
		if guard: j[i] = j[1] + Vector3(side * 0.13, -0.05, 0.4)
		if hit == "bash": j[i] = j[1] + Vector3(side * 0.12, -0.04, 0.23 + 0.28 * pow(swing, 5.0))
		if i == 6: p.tool = Vector3.UP
	if gear == "torch":
		j[4] = j[1] + Vector3(-0.41, -0.045 + 0.026 * cos(a.walk * TAU) * moving, 0.30)
	elif gear == "basket": j[4] = j[1] + Vector3(-0.39, -0.37, 0.08 - 0.14 * cos(a.walk * TAU) * moving)
	if a.held_kind() == "torch" and hit == "":
		j[6] = j[1] + Vector3(0.38, -0.04, 0.3)
		p.tool = Vector3(0.12, 1.0, 0.15).normalized()
	if bow and a.pose == "draw":
		j[6] = j[1] + Vector3(0.09, 0.085, 0.49)
		j[4] = j[1] + Vector3(0.05 - 0.12 * a.draw_strength, 0.132, 0.28 - 0.225 * a.draw_strength)
		p.tool = Vector3.UP
	if a.held_kind() == "spear" and hit not in ["throw", "bash"]:
		var idle := j[1] + Vector3(0.29, -0.23, 0.09 + moving * 0.07 * cos(a.walk * TAU))
		var ready := j[1] + Vector3(0.19, -0.16, 0.12)
		var pole := Vector3(-0.49, 0.45, 0.85).normalized() if gear == "" else Vector3(0.24, 0.90, 0.44).normalized()
		if guard: pole = Vector3(-0.31 if gear == "" else -0.05, 0.09, 0.95).normalized()
		var extend := smoothstep(0.0, 0.68, swing)
		j[6] = (ready if guard else idle).lerp(j[6], extend)
		p.tool = pole.slerp(p.tool, extend).normalized()
		if gear == "": j[4] = j[6] + p.tool * (0.40 - 0.61 * pow(swing, 5.0))
	if a.traits.has("drag") or a.traits.has("pull") or a.traits.has("grip"):
		var push := a.traits.has("grip")
		for i in 2:
			j[4 + i * 2] = j[1] + Vector3(-0.21 if i == 0 else 0.21, -0.36, 0.34 if push else -0.28)
		j[2].z += 0.07
	if a.doing == "vault":
		change = Vector3(0.06 * beat, beat * 0.44, 0)
		j[1].z += beat * 0.19
		j[2].z += beat * 0.22
		j[8] += Vector3(-0.22, 0.45, 0.21) * beat
		j[10] += Vector3(0.06, 0.28, -0.36) * beat
		j[4] = j[4].lerp(Vector3(-0.26, 0.74, 0.21), beat)
		j[6] = j[6].lerp(Vector3(0.32, 1.40, -0.12), beat)
	elif a.doing in ["lift", "plant", "drop", "pass", "receive", "throw"]:
		var low := a.doing in ["lift", "plant", "drop"]
		var reach := 0.37 if low else 0.49
		change = Vector3(0, -0.48 * beat if low else -0.04 * beat, 0)
		j[1].z += beat * (0.21 if low else 0.10)
		j[2].z += beat * (0.29 if low else 0.12)
		for i in 2:
			var target := Vector3(0.16 if i == 1 else -0.16, 0.85 if low else 1.14, reach)
			if a.doing == "throw": target.y += 0.32
			j[4 + 2 * i] = j[4 + 2 * i].lerp(target, beat)
	for i in 7: j[i] += change
	if a.doing == "vault":
		j[8] += change
		j[10] += change
	if status.get("left", false):
		p.j = j
		mirror_grip(p)
		j = p.j
	for i in 2:
		var k := 3 + 2 * i
		var side := -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = j[1] + p.chest * Vector3(0.19 * side, 0.05, 0.0)
		j[k + 1] = shoulder + (j[k + 1] - shoulder).limit_length(0.54)
		j[k] = two(shoulder, j[k + 1], 0.27, 0.25, Vector3(0.68 * side, -0.75, -1.0))
	p.j = j

static func plant(p: Dictionary, rises: Vector2) -> void:
	var j: PackedVector3Array = p.j
	var sink := minf(0, minf(rises[0], rises[1])) * 0.60
	for i in 7: j[i].y += sink
	for i in 2:
		var k := 7 + i * 2
		var side := -1.0 if i == 0 else 1.0
		var root: Vector3 = j[0] + p.hips * Vector3(0.09 * side, -0.02, 0)
		j[k + 1].y += rises[i]
		j[k] = two(root, j[k + 1], 0.42, 0.42, Vector3(side * 0.08, 0, 1))
	p.j = j

static func saddle(p: Dictionary, cycle: float, moving: float) -> void:
	var j: PackedVector3Array = p.j
	p.feet = p.feet.duplicate()
	var bob := absf(sin(cycle * TAU)) * moving * 0.065
	var lower := Vector3(0, 0.19 + bob, 0) - j[0]
	for i in 7: j[i] += lower
	for i in 2:
		var k := 7 + i * 2
		var side := -1.0 if i == 0 else 1.0
		j[k] = Vector3(0.34 * side, -0.04, 0.26)
		j[k + 1] = Vector3(0.37 * side, -0.43 + bob * 0.5, 0.10)
		p.feet[i] = Quaternion(Vector3.UP, 0.36 * side)
	p.j = j
