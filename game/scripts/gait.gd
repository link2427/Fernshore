class_name Gait extends RefCounted
## How the other animals stand and move: all four-footed ones from one table, all two-footed ones from another, and the flyer.
## Every pose flows into the next, as in pose.gd. Places in sculpture units (see SIZE), y up, it faces z.
## j, four feet: 0 body 1 head 2 tail tip 3-6 feet (front left, front right, back left, back right) 7 tail middle 8 neck
## j, two feet: 0 body 1 neck 2 head 3 tail middle 4 tail tip 5,6,7 left knee, ankle, foot 8,9,10 right. As in art/bake/beasts.gdshader

## width of Jacob's picture in sculpture units and its ground point; room the live picture needs
const SIZE := {
	"thornwall": [4.5, 5.0, 0.60], "longshade": [5.6, 7.2, 0.62], "tidejaw": [4.5, 4.9, 0.56], "palecrest": [3.7, 3.7, 0.64], "gloomfang": [3.3, 3.6, 0.62], "skyrake": [4.0, 4.6, 0.58],
	"nestrobber": [3.0, 3.1, 0.66], "mirehorn": [4.2, 4.5, 0.60], "bellower": [4.3, 4.7, 0.62], "rotback": [3.4, 3.5, 0.62], "ashstrider": [3.7, 3.9, 0.70], "old_king": [4.0, 4.7, 0.62],
}
const FOUR := {
	"thornwall": {"high": 0.50, "front": [0.38, 0.50], "back": [0.38, -0.48], "step": 0.13, "lift": 0.08, "head": [0.36, 1.10], "walk": [0.40, 1.12], "mid": Vector3(0, 0.44, -1.10), "tip": Vector3(0, 0.40, -1.72),
		"hit": "tail", "wide": 0.42, "rest": 0.68, "threat": [0.30, 1.05], "rest_head": 0.17, "f": Vector3(0.36, -0.10, 0.48), "k": Vector3(0.36, -0.08, -0.48), "r": 0.38},
	"longshade": {"high": 0.80, "front": [0.17, 0.30], "back": [0.17, -0.26], "step": 0.17, "lift": 0.10, "head": [1.72, 1.72], "walk": [1.52, 1.86], "neck": [1.50, 1.22], "mid": Vector3(0, 0.76, -1.05), "tip": Vector3(0, 0.40, -2.25),
		"hit": "rear", "wide": 0.30, "rest": 0.40, "rest_head": 0.14, "feed_high": 0.14, "feed_far": 1.62, "threat": [2.15, 1.15], "threat_neck": [1.75, 0.92], "f": Vector3(0.16, -0.06, 0.27), "k": Vector3(0.165, -0.04, -0.25), "r": 0.24, "s": Vector3(0, 0.08, 0.38)},
	"tidejaw": {"high": 0.30, "front": [0.38, 0.38], "back": [0.38, -0.36], "step": 0.15, "lift": 0.07, "head": [0.30, 0.80], "walk": [0.31, 0.82], "mid": Vector3(0, 0.27, -1.00), "tip": Vector3(0.10, 0.20, -1.85),
		"hit": "bite", "wide": 0.27, "rest": 0.66, "threat": [0.38, 0.74], "f": Vector3(0.20, -0.04, 0.34), "k": Vector3(0.20, -0.04, -0.36), "r": 0.20, "jaw": [Vector3(0, -0.02, 0.12), 0.5, 0.0, 0.58]},
	"gloomfang": {"high": 0.52, "front": [0.34, 0.58], "back": [0.19, -0.46], "step": 0.20, "lift": 0.12, "head": [0.62, 0.86], "walk": [0.52, 0.92], "mid": Vector3(0, 0.40, -0.86), "tip": Vector3(0, 0.24, -1.28),
		"hit": "bite", "wide": 0.27, "rest": 0.50, "rest_head": 0.24, "feed_high": 0.24, "threat": [0.84, 0.74], "f": Vector3(0.22, 0.10, 0.34), "k": Vector3(0.13, -0.02, -0.42), "r": 0.20, "arms": true, "jaw": [Vector3(0, -0.05, 0.04), 0.8, 0.12, 0.24]},
	"mirehorn": {"high": 0.62, "front": [0.30, 0.44], "back": [0.30, -0.46], "step": 0.16, "lift": 0.09, "head": [0.62, 1.02], "walk": [0.58, 1.05], "mid": Vector3(0, 0.46, -0.98), "tip": Vector3(0, 0.26, -1.42),
		"hit": "gore", "wide": 0.38, "rest": 0.66, "rest_head": 0.30, "feed_high": 0.34, "threat": [0.46, 0.98], "f": Vector3(0.28, -0.10, 0.42), "k": Vector3(0.28, -0.08, -0.46), "r": 0.36},
	"bellower": {"high": 0.72, "front": [0.20, 0.42], "back": [0.24, -0.30], "step": 0.19, "lift": 0.11, "head": [1.12, 0.98], "walk": [0.95, 1.08], "neck": [0.98, 0.74], "mid": Vector3(0, 0.68, -1.02), "tip": Vector3(0, 0.50, -1.72),
		"hit": "jab", "wide": 0.32, "rest": 0.52, "rest_head": 0.32, "feed_far": 1.02, "feed_high": 0.32, "threat": [1.24, 0.80], "threat_neck": [1.05, 0.66], "f": Vector3(0.20, -0.12, 0.38), "k": Vector3(0.21, -0.04, -0.30), "r": 0.28, "s": Vector3(0, 0.05, 0.42), "bend": 0.12},
	"rotback": {"high": 0.55, "front": [0.22, 0.38], "back": [0.19, -0.44], "step": 0.18, "lift": 0.10, "head": [0.52, 0.80], "walk": [0.47, 0.83], "neck": [0.62, 0.60], "mid": Vector3(0, 0.40, -0.84), "tip": Vector3(0, 0.22, -1.18),
		"hit": "bite", "wide": 0.26, "rest": 0.50, "rest_head": 0.19, "feed_high": 0.20, "threat": [0.60, 0.80], "f": Vector3(0.20, 0.0, 0.32), "k": Vector3(0.18, -0.06, -0.42), "r": 0.24, "s": Vector3(0, 0.14, 0.40), "jaw": [Vector3(0, -0.05, 0.05), 0.7, 0.05, 0.30]},
}
const TWO := {
	"palecrest": {"high": 0.78, "wide": 0.15, "neck": [0.25, 0.48], "head": [0.38, 0.65], "mid": Vector3(0, 0.03, -0.68), "tip": Vector3(0, 0.02, -1.02), "leg": 0.33, "ankle": 0.23, "step": 0.35, "lift": 0.20, "fat": 0.26, "rest": 0.30, "rest_head": 0.06,
		"hp": Vector3(0.13, -0.02, -0.10), "r": 0.24, "jaw": [Vector3(0, -0.035, 0.08), 0.7, 0.0, 0.22], "stance": 0.115},
	"nestrobber": {"high": 0.72, "wide": 0.14, "neck": [0.36, 0.38], "head": [0.58, 0.48], "mid": Vector3(0, 0.10, -0.50), "tip": Vector3(0, 0.18, -0.78), "leg": 0.29, "ankle": 0.21, "step": 0.33, "lift": 0.19, "fat": 0.26, "rest": 0.29, "rest_head": 0.10, "dip": 0.36, "hip": -0.05,
		"hp": Vector3(0.13, -0.05, -0.05), "r": 0.24, "jaw": [Vector3(0, -0.05, 0.10), 0.6, 0.0, 0.16]},
	"ashstrider": {"high": 1.08, "wide": 0.13, "neck": [0.50, 0.44], "head": [0.80, 0.52], "mid": Vector3(0, 0.05, -0.6), "tip": Vector3(0, 0.05, -0.8), "leg": 0.44, "ankle": 0.36, "step": 0.42, "lift": 0.24, "fat": 0.24, "rest": 0.27, "rest_head": 0.35, "dip": 0.40, "hip": 0.0, "feed": 0.10,
		"hp": Vector3(0.12, -0.06, 0.0), "r": 0.21, "jaw": [Vector3(0, -0.02, 0.10), 0.6, 0.0, 0.18]},
	"old_king": {"high": 0.79, "wide": 0.18, "neck": [0.093, 0.60], "head": [0.109, 0.858], "mid": Vector3(0, 0.0, -0.86), "tip": Vector3(0, -0.089, -1.66), "leg": 0.32, "ankle": 0.21, "step": 0.34, "lift": 0.16, "fat": 0.32, "rest": 0.32, "rest_head": 0.12, "dip": 0.24,
		"hp": Vector3(0.155, -0.02, -0.10), "r": 0.26, "jaw": [Vector3(0, -0.067, 0.0), 0.62, 0.03, 0.50], "stance": 0.155},
}
const FLY_JAW := [Vector3(0, -0.02, 0.09), 0.55, 0.0, 0.38]
const AJAR := 0.55             # how far the mouth is open in the sculpture, so that the jaws are apart
const WALK_ON := 0.66          # part of a step a foot carries weight: walking and running, on four feet and on two
const RUN_ON := 0.46
const WALK_TWO := 0.62
const RUN_TWO := 0.36
static var still := {}

static func knows(kind: String) -> bool: return SIZE.has(kind)

## Units covered by one full step cycle, walking and running, in sculpture units
static func stride(kind: String) -> Array:
	if FOUR.has(kind): return [2.0 * FOUR[kind].step * 1.15 / WALK_ON, 2.0 * FOUR[kind].step * 1.6 / RUN_ON]
	if TWO.has(kind): return [2.0 * TWO[kind].step * 0.95 / WALK_TWO, 2.0 * TWO[kind].step * 1.35 / RUN_TWO]
	return [2.2, 4.4]

## Middle of the body, and its height when lying on its side
## Bones of the parts that can be cut from a carcass, in the order they go. The head stays
static func parts(kind: String) -> Array:
	var tail := 0
	var legs := []
	if FOUR.has(kind):
		tail = 3 + int(FOUR[kind].has("neck")) + int(FOUR[kind].has("jaw"))
		for n: int in [3, 1, 2, 0]: legs.append(range(tail + 2 + n * 3, tail + 5 + n * 3))
	elif TWO.has(kind):
		tail = 5
		for n: int in [1, 0]: legs.append(range(7 + n * 4, 11 + n * 4))
	else: return []
	legs.insert(legs.size() - 1, [tail, tail + 1])
	return legs

static func side(kind: String) -> Array:
	if FOUR.has(kind): return [FOUR[kind].high, FOUR[kind].wide]
	if TWO.has(kind): return [TWO[kind].high, TWO[kind].fat]
	return [0.42, 0.16]

static func keys(k: float, a: float, b: float, c: float) -> float:
	return Pose.along([Vector3.ZERO, Vector3(a, 0, 0), Vector3(b, 0, 0), Vector3(c, 0, 0), Vector3.ZERO], k).x

static func of(kind: String, u: float, go: float, run: float, hit: float, time: float, dip: float, low: float, threat: float) -> Dictionary:
	if FOUR.has(kind): return four(FOUR[kind], u, go, run, hit, time, dip, low, threat)
	if TWO.has(kind): return two(TWO[kind], u, go, run, hit, time, dip, low, threat)
	return flyer(u, go, hit, time, dip, low, threat)

static func rest(kind: String) -> Dictionary:
	var p := of(kind, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0) if kind != "skyrake" else flyer(0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	p.open = AJAR
	if TWO.has(kind):
		p.j[7].z = 0.04
		p.j[10].z = 0.04
		for s in 2: _leg(p.j, TWO[kind], s)
	return p

static func four(o: Dictionary, u: float, go: float, run: float, hit: float, time: float, dip: float, low: float, threat: float) -> Dictionary:
	var w := u * TAU
	var slow: float = 1.6 / (0.6 + o.high)
	var b := Vector3(sin(w) * 0.02 * go, o.high + sin(time * slow) * 0.005 - 0.014 * cos(w * 2.0) * go * (1.0 + run), 0)
	var head := Vector3(sin(time * 0.37) * 0.07 * (1.0 - go) + sin(w - 0.6) * 0.03 * go, lerpf(o.head[0], o.walk[0], go) + sin(time * slow) * 0.008 + sin(w * 2.0) * 0.012 * go, lerpf(o.head[1], o.walk[1], go) + 0.04 * run * go)
	var mid: Vector3 = o.mid + Vector3(sin(time * 0.7) * 0.03 * (1.0 - go) - sin(w - 0.5) * 0.08 * go, 0.03 * run * go, 0)
	var tip: Vector3 = o.tip + Vector3(sin(time * 0.7 - 0.8) * 0.10 * (1.0 - go) - sin(w - 1.4) * 0.19 * go, 0.07 * run * go, 0)
	var has_neck: bool = o.has("neck")
	var neck := Vector3(head.x * 0.5, o.neck[0] + (head.y - o.head[0]) * 0.4, o.neck[1] + (head.z - o.head[1]) * 0.4) if has_neck else Vector3.ZERO
	var open := 0.0
	var feet := []
	for n in 4:
		var g := -1.0 if n % 2 == 0 else 1.0
		var at: Array = o.front if n < 2 else o.back
		var ft := Vector3(g * at[0], 0.05, at[1])
		if go > 0.0:
			var a := Pose.foot(u + [0.75, 0.25, 0.0, 0.5][n], o.step * 1.15, WALK_ON, o.lift, 0.015)
			var f := Pose.foot(u + [0.0, 0.5, 0.5, 0.0][n], o.step * 1.6, RUN_ON, o.lift * 1.6, 0.03)
			ft += Vector3(0, lerpf(a.y, f.y, run), lerpf(a.x, f.x, run)) * go
		feet.append(ft)
	if threat > 0.0:
		var t: Array = o.get("threat", o.head)
		var k := smoothstep(0.0, 1.0, threat)
		head = head.lerp(Vector3(sin(time * 2.3) * 0.05, t[0] + sin(time * 5.0) * 0.012, t[1]), k)
		if has_neck and o.has("threat_neck"): neck = neck.lerp(Vector3(0, o.threat_neck[0], o.threat_neck[1]), k)
		tip += Vector3(0.22 * sin(time * 2.6), 0.14, 0.05) * k
		open = 0.85 * k
	if hit > 0.0 and hit < Pose.SWING:
		var k := keys(hit, -0.35, 1.0, 0.45)
		match o.hit:
			"jab", "bite":
				head += Vector3(0, -0.10 * k, 0.20 * k)
				b.z += 0.06 * k
				if o.hit == "bite": open = maxf(open, keys(hit, 1.0, 0.75, 0.15))
			"gore": head += Vector3(0, keys(hit, -0.20, 0.02, 0.14), 0.16 * k)
			"tail":
				var side := keys(hit, 0.75, -0.95, -0.55)
				mid.x += side * 0.36
				tip += Vector3(side * 0.95, 0.10 * absf(side), absf(side) * 0.38)
				b.x -= side * 0.05
			"rear":
				var r := keys(hit, 0.9, 0.55, 0.0)
				b.y += 0.10 * r
				head.y += 0.22 * r
				neck.y += 0.18 * r
				for n in 2: feet[n] += Vector3(0, 0.36 * r, 0.10 * r)
	if dip > 0.0:
		var k := smoothstep(0.0, 1.0, dip)
		head = head.lerp(Vector3(sin(time * 0.8) * 0.09, o.get("feed_high", 0.15) + absf(sin(time * 3.4)) * 0.03, o.get("feed_far", o.head[1])), k)
		if has_neck: neck = neck.lerp(Vector3(head.x * 0.5, lerpf(o.high, head.y, 0.45), lerpf(0.4, head.z, 0.55)), k)
		open = maxf(open, 0.35 * k * maxf(0.0, sin(time * 5.0)))
	if low > 0.0:
		var k := smoothstep(0.0, 1.0, low)
		b = b.lerp(Vector3(0, o.high * o.rest + sin(time * 1.1) * 0.010, 0), k)
		head = head.lerp(Vector3(0.10, o.get("rest_head", 0.13), o.head[1] * 0.97), k)
		if has_neck: neck = neck.lerp(Vector3(0.05, lerpf(o.high * o.rest, head.y, 0.45), lerpf(0.4, head.z, 0.55)), k)
		mid = mid.lerp(Vector3(0.12, o.mid.y * 0.55, o.mid.z), k)
		tip = tip.lerp(Vector3(0.45, 0.07, o.tip.z * 0.86), k)
		for n in 4: feet[n] = (feet[n] as Vector3).lerp(Vector3((-1.12 if n % 2 == 0 else 1.12) * (o.front if n < 2 else o.back)[0], 0.05, (o.front if n < 2 else o.back)[1] + (0.10 if n < 2 else 0.12)), k)
	var j := PackedVector3Array()
	j.resize(14)
	j[0] = b; j[1] = head; j[2] = tip; j[7] = mid; j[8] = neck
	for n in 4: j[3 + n] = feet[n]
	return {"j": j, "open": open}

static func _leg(j: PackedVector3Array, o: Dictionary, s: int, up := 0.0) -> void:
	var g := -1.0 if s == 0 else 1.0
	j[6 + s * 3] = j[7 + s * 3] + Vector3(0, o.ankle - up * 0.25, -0.13 - up * 0.35)
	j[5 + s * 3] = Pose.two(j[0] + Vector3(g * o.wide * 0.87, -0.02, o.get("hip", -0.10)), j[6 + s * 3], o.leg, o.leg, Vector3(0, 0, 1))

static func two(o: Dictionary, u: float, go: float, run: float, hit: float, time: float, dip: float, low: float, threat: float) -> Dictionary:
	var w := u * TAU
	var look := sin(time * 0.6) * 0.5 + sin(time * 0.23) * 0.5
	var b := Vector3(-0.012 * cos(w - 1.9) * go, o.high + sin(time * 1.9) * 0.005 * (1.0 - go) + go * lerpf(-0.022 * cos(w * 2.0) - 0.01, 0.035 * cos((u - 0.43) * 2.0 * TAU), run), 0)
	var k := keys(hit, -0.35, 1.0, 0.4) if hit > 0.0 and hit < Pose.SWING else 0.0
	var bob: float = (b.y - o.high) * 0.6
	var neck := Vector3(look * 0.03 * (1.0 - go), o.neck[0] - k * 0.10 - go * (0.02 + 0.07 * run) - bob, o.neck[1] + k * 0.12 + go * (0.04 + 0.05 * run))
	var head := Vector3(look * 0.10 * (1.0 - go), o.head[0] - k * o.get("dip", 0.28) - go * (0.05 + 0.14 * run) - bob, o.head[1] + k * 0.22 + go * (0.05 + 0.10 * run) + 0.03 * sin(w * 2.0) * go * (1.0 - run))
	var mid: Vector3 = o.mid + Vector3(sin(time * 0.7) * 0.03 * (1.0 - go) - sin(w - 0.4) * 0.05 * go, 0.02 * run * go, 0)
	var tip: Vector3 = o.tip + Vector3(sin(time * 0.7 - 0.8) * 0.09 * (1.0 - go) - sin(w - 1.3) * 0.15 * go, 0.05 * run * go, 0)
	var open := keys(hit, 0.9, 0.7, 0.1) if k != 0.0 else 0.0
	var feet := []
	var heels := [0.0, 0.0]
	for s in 2:
		var stagger: float = o.get("stance", 0.12 if s == 0 else 0.0)
		var ft := Vector3(o.wide * (-1.1 if s == 0 else 1.1), 0.035, 0.04 + (stagger if s == 0 else -stagger) * (1.0 - go))
		if go > 0.0:
			var a := Pose.foot(u + s * 0.5, o.step * 0.95, WALK_TWO, o.lift * 0.7, 0.07)
			var f := Pose.foot(u + s * 0.5, o.step * 1.35, RUN_TWO, o.lift * 1.3, 0.12)
			ft += Vector3(0, lerpf(a.y, f.y, run), lerpf(a.x, f.x, run)) * go
			heels[s] = lerpf(a.z, f.z, run) * go
		feet.append(ft)
	if threat > 0.0:
		var t := smoothstep(0.0, 1.0, threat)
		neck += Vector3(0, 0.05, -0.05) * t
		head += Vector3(sin(time * 2.1) * 0.05, 0.03 + sin(time * 5.0) * 0.012, 0.02) * t
		tip += Vector3(sin(time * 2.6) * 0.12, 0.14, 0) * t
		open = maxf(open, t)
	if dip > 0.0:
		var t := smoothstep(0.0, 1.0, dip)
		var tug := sin(time * 5.0) * 0.03
		b.y -= 0.05 * t
		neck = neck.lerp(Vector3(0.02, -o.high * 0.14, o.neck[1] + 0.10), t)
		head = head.lerp(Vector3(tug, 0.14 - o.high + absf(tug), o.head[1] + o.get("feed", 0.16)), t)
		mid.y += 0.08 * t
		open = maxf(open, (0.25 + 0.25 * maxf(0.0, sin(time * 5.0))) * t)
	if low > 0.0:
		var t := smoothstep(0.0, 1.0, low)
		b = b.lerp(Vector3(0, o.rest + sin(time * 1.2) * 0.008, 0), t)
		neck = neck.lerp(Vector3(0.05, o.neck[0] * 0.45, o.neck[1] * 1.05), t)
		head = head.lerp(Vector3(0.12, 0.12 - o.rest + o.get("rest_head", 0.0), o.head[1] * 1.12), t)
		mid = mid.lerp(Vector3(0, 0.12 - o.rest, o.mid.z), t)
		tip = tip.lerp(Vector3(0.38, 0.05 - o.rest, o.tip.z * 0.86), t)
		for s in 2: feet[s] = (feet[s] as Vector3).lerp(Vector3(o.wide * (-1.5 if s == 0 else 1.5), 0.035, 0.16), t)
	var j := PackedVector3Array()
	j.resize(14)
	j[0] = b; j[1] = b + neck; j[2] = b + head; j[3] = b + mid; j[4] = b + tip
	for s in 2:
		j[7 + s * 3] = feet[s]
		_leg(j, o, s, maxf(0.0, feet[s].y - 0.035))
		if low > 0.0: j[6 + s * 3] = j[6 + s * 3].lerp(Vector3(o.wide * (-1.5 if s == 0 else 1.5), 0.07, -0.12), smoothstep(0.0, 1.0, low))
	var spread := threat * (0.92 + 0.082 * sin(time * 5.0)) + go * (0.17 + run * 0.22 + 0.091 * sin(w * 2.0))
	return {"j": j, "open": open, "pitch": heels, "arm_lift": Vector2(spread, low * 0.98 + k * 0.55 + threat * 0.28)}

## A bird walks on its feet, folds the wrists against its flanks and trails the toes in flight.
static func flyer(u: float, go: float, hit: float, time: float, dip: float, low: float, threat: float, walking := 0.0) -> Dictionary:
	var w := u * TAU
	var glide := smoothstep(0.2, 0.7, sin(time * 0.45))      # it beats for a while and then sails
	var beat := lerpf(sin(w), 0.35, glide * 0.9)
	var after := lerpf(sin(w - 0.7), 0.25, glide * 0.9)
	var k := keys(hit, 0.55, 0.15, 0.35) if hit > 0.0 and hit < Pose.SWING else 0.0
	var b := Vector3(0, lerpf(0.42 + sin(time * 1.8) * 0.005 - walking * cos(w * 2.0) * 0.014, 0.62 - beat * 0.05, go), 0)
	if low > 0.0: b.y = lerpf(b.y, 0.22, low)
	var j := PackedVector3Array()
	j.resize(14)
	j[0] = b
	j[8] = (b + Vector3(0, 0.12, 0.36)).lerp(b + Vector3(0.05, 0.03, 0.34), low).lerp(b + Vector3(0, -0.02, 0.38), dip)
	j[1] = (b + Vector3(sin(time * 0.7) * 0.05 * (1.0 - go), 0.13 + keys(hit, 0.09, -0.27, -0.11), 0.56)).lerp(Vector3(0.14, 0.16, 0.50), low).lerp(Vector3(0.0, 0.22 + 0.03 * absf(sin(time * 4.0)), 0.60), dip)
	j[2] = b + Vector3(0, 0.0, -0.42)
	for s in 2:
		var g := -1.0 if s == 0 else 1.0
		var wrist := b + Vector3(g * 0.23, 0.08, 0.20).lerp(Vector3(g * 0.55, 0.22, 0.20), threat)
		var tip := b + Vector3(g * 0.19, -0.01, -0.62).lerp(Vector3(g * 1.35, 0.62, -0.15), threat)
		var step := Pose.foot(u + s * 0.5, 0.14, WALK_TWO, 0.075, 0.03) * walking
		var foot := Vector3(g * 0.09, 0.036 + step.y, -0.075 + step.x)
		j[5 + s] = wrist.lerp(b + Vector3(g * 0.62, 0.12 + beat * 0.20, 0.30), go) + Vector3(0, k * 0.3, -k * 0.1)
		j[3 + s] = tip.lerp(b + Vector3(g * 1.60, 0.10 + after * 0.55, -0.12), go) + Vector3(0, k * 0.8, -k * 0.2)
		j[9 + s] = foot.lerp(b + Vector3(g * 0.10, -0.10, -0.39), go) + Vector3(0, -0.2 * k, 0.5 * k)
	return {"j": j, "open": maxf(0.9 * threat, keys(hit, 0.9, 0.5, 0.05) if k > 0.0 else 0.0),
		"fold": (1.0 - go) * (1.0 - threat), "trail": go * (1.0 - k)}

static func _wing(direction: Vector3, side: float, fold: float) -> Basis:
	# Rotate trailing edges under the forearm as the wing closes.
	var x := direction.normalized() * side
	var z := x.cross(Vector3.UP).normalized()
	var frame := Basis(x, z.cross(x), z) * Basis(Vector3.RIGHT, -fold * 1.30)
	frame.z *= 1.0 - 0.48 * fold
	return frame

# ------------------------------------------------------------ bones
static func head_look(kind: String, p: Dictionary) -> Basis:
	var look: Basis = p.get("look", Basis.IDENTITY)
	# Tip the bill down as it reaches the grass so the long crest clears the neck.
	if kind == "bellower":
		var nod := clampf((p.j[0].y - p.j[1].y + 0.15) * 1.23, 0.0, 0.69)
		look *= Basis(Vector3.RIGHT, nod)
	return look

## As in Pose.bones. A fifth value tells which way a block reaches, for deciding what belongs to it
static func bones(kind: String, p: Dictionary) -> Array:
	var j: PackedVector3Array = p.j
	var b := j[0]
	var trunk: Basis = p.get("trunk", Basis.IDENTITY)
	var look := head_look(kind, p)
	var flex: Vector4 = p.get("flex", Vector4.ZERO)
	var list := []
	if FOUR.has(kind):
		var o: Dictionary = FOUR[kind]
		var hd := j[1]
		list.append([b - trunk.z * 0.32, b + trunk.z * 0.32, o.r, trunk])
		if o.has("neck"):
			list.append([b + trunk * o.s, j[8], 0.12, Basis()])
			list.append([j[8], hd - look.z * 0.03, 0.07, Basis()])
		else: list.append([b + trunk.z * 0.55, hd - look.z * 0.06, 0.14, Basis()])
		list.append([hd, hd, 0.09, look, Vector3(0, 0, 0.30 if kind != "tidejaw" else 0.62)])
		if o.has("jaw"): list.append(_jaw(hd, o.jaw, p.open, look))
		list.append([b + trunk.z * o.k.z * 1.35, j[7], 0.13, Basis()])
		list.append([j[7], j[2], 0.05, Basis()])
		var r: Array = _rest_legs(kind)
		for n in 4:
			var g := -1.0 if n % 2 == 0 else 1.0
			var hip: Vector3 = b + trunk * ((o.f if n < 2 else o.k) * Vector3(g, 1, 1))
			var ft := j[3 + n] + Vector3(0, 0.04, 0)
			var knee := _knee(o, n, hip, j[3 + n])
			if not r.is_empty(): knee = Pose.two(hip, ft, r[n][0], r[n][1], r[n][2])
			list.append([hip, knee, 0.10 * (1.0 + flex[n]), Basis()])
			list.append([knee, ft, 0.07, Basis()])
			list.append([j[3 + n], j[3 + n], 0.05, Basis(), Vector3(0, -0.01, 0.10)])
		return list
	if TWO.has(kind):
		var o: Dictionary = TWO[kind]
		var hd := j[2]
		list.append([b - trunk.z * 0.26, b + trunk.z * 0.26, o.r, trunk])
		list.append([b + trunk * Vector3(0, 0.08, 0.32), j[1], 0.12, Basis()])
		list.append([j[1], hd - look.z * 0.06, 0.08, Basis()])
		list.append([hd, hd, 0.09, look, Vector3(0, 0, 0.22 if kind != "old_king" else 0.45)])
		list.append(_jaw(hd, o.jaw, p.open, look))
		list.append([b + trunk * Vector3(0, 0.03, -0.36), j[3], 0.12, Basis()])
		# Small bipeds extend past the old tail joint. Swing the whole distal
		# section so a resting animal does not double its tail back.
		var reach := 0.56 if kind == "palecrest" else 0.0
		var tip: Basis = p.get("tip_turn", Basis.IDENTITY)
		list.append([j[3], j[4] - tip.z * reach, 0.06, Basis()])
		var heel: Array = p.get("pitch", [0.0, 0.0])
		for s in 2:
			var q := 5 + s * 3
			list.append([b + trunk * (o.hp * Vector3(-1.0 if s == 0 else 1.0, 1, 1)), j[q], o.hp.x * 0.8 * (1.0 + flex[s]), Basis()])
			list.append([j[q], j[q + 1], 0.05, Basis()])
			list.append([j[q + 1], j[q + 2], 0.035, Basis()])
			list.append([j[q + 2], j[q + 2], 0.03, Basis(Vector3.RIGHT, heel[s] * 0.8), Vector3(0, 0, 0.12)])
		if kind in ["ashstrider", "nestrobber"]:
			# Unfold the forearms for balance and display, tuck the hands clear of the feet to rest.
			var lift: Vector2 = p.arm_lift
			for s in 2:
				var side := -1.0 if s == 0 else 1.0
				var pivot := b + trunk * Vector3(side * 0.129, 0.077, 0.256)
				list.append([pivot, pivot, 0.038, trunk * Basis(Vector3.BACK, side * lift.x) * Basis(Vector3.RIGHT, -lift.y)])
		elif kind in ["palecrest", "old_king"]:
			var small := kind == "palecrest"
			var lift: Vector2 = p.arm_lift
			for s in 2:
				var side := -1.0 if s == 0 else 1.0
				var pivot := b + trunk * (Vector3(side * 0.142, -0.022, 0.264) if small else Vector3(side * 0.169, -0.127, 0.357))
				# Long primaries sweep out from the flank. Large theropods keep the hands close to the breast.
				var turn := Basis(Vector3.UP, -side * lift.x * (0.65 if small else 0.08))
				turn *= Basis(Vector3.BACK, side * lift.x * (0.41 if small else 0.16))
				turn *= Basis(Vector3.RIGHT, -lift.y * (0.45 if small else 0.76))
				list.append([pivot, pivot, 0.043, trunk * turn])
		return list
	var hd := j[1]
	list = [[b - trunk.z * 0.2, b + trunk.z * 0.16, 0.10, trunk], [b + trunk * Vector3(0, 0.03, 0.18), j[8], 0.06, Basis()], [j[8], hd - look.z * 0.03, 0.05, Basis()], [hd, hd, 0.05, look, Vector3(0, 0, 0.45)], _jaw(hd, FLY_JAW, p.open, look), [b - trunk.z * 0.2, j[2], 0.03, Basis()]]
	for s in 2:
		var g := -1.0 if s == 0 else 1.0
		var hip := b + trunk * Vector3(g * 0.06, -0.04, -0.20)
		var knee := hip.lerp(j[9 + s], 0.5) + Vector3(g * 0.03, 0, 0.05)
		var shoulder := b + trunk * Vector3(g * 0.09, 0.05, 0.15)
		list.append([shoulder, j[5 + s], 0.04, _wing(j[5 + s] - shoulder, g, p.fold)])
		list.append([j[5 + s], j[3 + s], 0.02, _wing(j[3 + s] - j[5 + s], g, p.fold)])
		list.append([hip, knee, 0.035, Basis()])
		list.append([knee, j[9 + s], 0.02, Basis()])
	for s in 2: list.append([j[9 + s], j[9 + s], 0.02, Basis(Vector3.RIGHT, p.trail * 2.72)])
	return list

static func _jaw(head: Vector3, d: Array, open: float, look: Basis) -> Array:
	var hinge: Vector3 = head + look * d[0]
	return [hinge, hinge, 0.02, look * Basis(Vector3.RIGHT, open * d[1] + d[2]), Vector3(0, -0.02, d[3])]

static func _knee(o: Dictionary, n: int, hip: Vector3, ft: Vector3) -> Vector3:
	var g := -1.0 if n % 2 == 0 else 1.0
	if n < 2 and o.has("arms"): return hip.lerp(ft, 0.45) + Vector3(g * 0.24, 0.17, -0.16)
	return hip.lerp(ft, 0.48) + Vector3(g * 0.03, 0, (-0.05 if not o.has("bend") else -0.04) if n < 2 else o.get("bend", 0.12 if o.has("arms") else 0.09))

## How long the upper and lower leg are and which way the knee bends, from the way it stands
static func _rest_legs(kind: String) -> Array:
	if not still.has(kind):
		var o: Dictionary = FOUR[kind]
		var j: PackedVector3Array = rest(kind).j
		var out := []
		for n in 4:
			var hip: Vector3 = j[0] + (o.f if n < 2 else o.k) * Vector3(-1.0 if n % 2 == 0 else 1.0, 1, 1)
			var ft := j[3 + n] + Vector3(0, 0.04, 0)
			var knee := _knee(o, n, hip, j[3 + n])
			var line := (ft - hip).normalized()
			out.append([hip.distance_to(knee), knee.distance_to(ft), (knee - hip) - line * (knee - hip).dot(line)])
		still[kind] = out
	return still[kind]
