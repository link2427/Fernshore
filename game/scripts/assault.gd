extends RefCounted
## How animals attack. The host carries the body along and lets the jaws, horns, tail or feet land only where they
## really are; every screen sees the same move worked out from the same clock.
## long: seconds for an animal of three units of mass; from, to: the part of it in which it can hurt; lunge: how far
## the body goes, in parts of its reach; harm: of its full damage; arc: half the angle it covers
const MOVES := {
	"snap": {"long": 0.74, "from": 0.36, "to": 0.60, "lunge": 0.75, "harm": 0.8, "arc": 0.55},
	"rake": {"long": 0.62, "from": 0.32, "to": 0.68, "lunge": 0.5, "harm": 0.6, "arc": 0.75},
	"kick": {"long": 0.80, "from": 0.38, "to": 0.60, "lunge": 0.4, "harm": 1.1, "arc": 0.5},
	"pounce": {"long": 1.0, "from": 0.40, "to": 0.70, "lunge": 0.0, "harm": 1.2, "arc": 0.7},
	"hook": {"long": 0.95, "from": 0.34, "to": 0.64, "lunge": 0.6, "harm": 1.0, "arc": 0.8},
	"ram": {"long": 0.88, "from": 0.36, "to": 0.62, "lunge": 0.9, "harm": 0.95, "arc": 0.6},
	"sweep": {"long": 1.10, "from": 0.32, "to": 0.68, "lunge": 0.0, "harm": 1.0, "arc": 0.5},
	"stomp": {"long": 1.35, "from": 0.48, "to": 0.58, "lunge": 0.3, "harm": 1.2, "arc": 1.25},
	"swoop": {"long": 0.70, "from": 0.40, "to": 0.66, "lunge": 0.8, "harm": 1.0, "arc": 0.7},
	"grip": {"long": 0.95, "from": 0.0, "to": 0.0, "lunge": 0.0, "harm": 0.25, "arc": 0.0},
}
const KNOWS := {
	"duskrunner": ["snap", "rake", "snap"], "palecrest": ["rake", "kick", "snap"], "gloomfang": ["snap", "rake"], "tidejaw": ["snap"], "rotback": ["snap"],
	"old_king": ["snap"], "nestrobber": ["rake"], "ashstrider": ["kick", "rake"], "bellower": ["ram", "stomp"], "fernback": ["ram"], "mirehorn": ["hook"],
	"thornwall": ["sweep"], "longshade": ["stomp"], "skyrake": ["swoop"],
}
const SWEEPS := ["old_king", "thornwall", "longshade", "tidejaw", "bellower"]      # a tail to reckon with
const LEAPS := ["duskrunner", "palecrest"]
const GRIPS := ["old_king", "tidejaw", "rotback", "gloomfang"]

static func long(move: String, a: Actor) -> float:
	return MOVES[move].long * clampf(pow(Species.of(a.kind).mass / 3.0, 0.15), 0.86, 1.4)

static func choose(a: Actor, d: Vector2, rng: RandomNumberGenerator) -> String:
	var s := Species.of(a.kind)
	if s.has("flies"): return "swoop"
	if s.rig in SWEEPS and s.blow != "tail" and absf(a.ahead().angle_to(d)) > 1.9: return "sweep"
	var list: Array = KNOWS.get(s.base, ["snap"])
	return list[rng.randi() % list.size()]

## u: how far through the move. Whether the part that strikes is where the other one stands
static func touches(a: Actor, move: String, u: float, side: float, d: Vector2, gap: float) -> bool:
	var m: Dictionary = MOVES[move]
	if u < m.from or u > m.to: return false
	var reach: float = Species.of(a.kind).reach
	var way := a.ahead()
	match move:
		"sweep":
			way = -way.rotated(side * lerpf(-1.35, 1.35, (u - m.from) / (m.to - m.from)))
			return gap <= reach and absf(way.angle_to(d)) <= m.arc
		"stomp": return gap <= reach * 0.6 and absf(way.angle_to(d)) <= m.arc
	return gap <= maxf(10.0, reach * 0.42) and absf(way.angle_to(d)) <= m.arc

## Metres above the ground in the middle of a leap
static func leap(move: String, swing: float) -> float:
	if move != "pounce" or swing <= 0.0: return 0.0
	return sin(clampf((1.0 - swing - 0.26) / 0.40, 0.0, 1.0) * PI) * 1.05

## Puts the move on top of the pose it is standing or running in. k runs from 0 to 4: 1 drawn back, 2 the blow, 3 carried on
static func pose(rig: String, p: Dictionary, move: String, k: float, side: float, time: float) -> void:
	if Gait.TWO.has(rig): _two(Gait.TWO[rig], p, move, k, side, time)
	elif Gait.FOUR.has(rig): _four(Gait.FOUR[rig], p, move, k, side, time)

static func _v(k: float, a: Vector3, b: Vector3, c: Vector3) -> Vector3: return Pose.along([Vector3.ZERO, a, b, c, Vector3.ZERO], k)
static func _jaws(k: float) -> float: return smoothstep(0.1, 0.9, k) * (1.0 - smoothstep(1.9, 2.15, k))

static func _two(o: Dictionary, p: Dictionary, move: String, k: float, side: float, time: float) -> void:
	var j: PackedVector3Array = p.j
	var h: float = o.high
	var body := Vector3.ZERO
	var neck := Vector3.ZERO
	var head := Vector3.ZERO
	var tail := Vector3.ZERO
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var arms := 0.0
	var on := pow(sin(clampf(k / 4.0, 0.0, 1.0) * PI), 0.5)
	match move:
		"snap":      # it coils, throws the head forward and shuts the jaws at the end of it
			body = _v(k, Vector3(0, -0.06, -0.12), Vector3(0, -0.09, 0.22), Vector3(0, -0.03, 0.08))
			neck = _v(k, Vector3(side * 0.06, 0.13, -0.13), Vector3(0, -0.10, 0.20), Vector3(-side * 0.04, 0.0, 0.08))
			head = _v(k, Vector3(side * 0.13, 0.22, -0.20), Vector3(-side * 0.03, -0.20, 0.34), Vector3(-side * 0.12, 0.04, 0.12))
			tail = _v(k, Vector3(-side * 0.10, -0.05, 0), Vector3(0, 0.24, 0), Vector3(side * 0.12, 0.08, 0))
			p.open = maxf(p.open, _jaws(k))
			arms = Gait.keys(k, 0.2, 0.7, 0.2)
		"rake":      # reared up, claws first
			body = _v(k, Vector3(0, 0.05, -0.08), Vector3(0, -0.02, 0.20), Vector3(0, -0.05, 0.06))
			neck = _v(k, Vector3(0, 0.12, -0.10), Vector3(0, 0.10, 0.04), Vector3(0, 0.0, 0.05))
			head = _v(k, Vector3(side * 0.08, 0.20, -0.12), Vector3(-side * 0.10, 0.12, 0.10), Vector3(0, -0.04, 0.10))
			tail = _v(k, Vector3(0, -0.10, 0), Vector3(-side * 0.14, 0.10, 0), Vector3(side * 0.08, 0.05, 0))
			arms = Gait.keys(k, 1.5, -0.7, 0.9)
			p.open = maxf(p.open, 0.6 * on)
		"kick":
			var f := 0 if side < 0.0 else 1
			body = _v(k, Vector3(0, 0.03, -0.04), Vector3(0, 0.05, -0.12), Vector3(0, -0.04, 0.05))
			neck = _v(k, Vector3(0, 0.04, -0.06), Vector3(0, 0.08, -0.12), Vector3(0, 0, 0))
			head = _v(k, Vector3(0, 0.05, -0.08), Vector3(0, 0.10, -0.14), Vector3(0, 0, 0.03))
			tail = _v(k, Vector3(0, 0.02, 0), Vector3(0, -0.16, 0), Vector3(0, 0.05, 0))
			feet[f] = _v(k, Vector3(0, 0.46, 0.08), Vector3(0, 0.62, 0.86), Vector3(0, 0.10, 0.34))
			arms = 0.7 * on
			p.open = maxf(p.open, 0.5 * on)
		"pounce":      # gathered, in the air with both feet forward, and down on it
			body = _v(k, Vector3(0, -0.30, -0.10), Vector3(0, 0.05, 0.06), Vector3(0, -0.22, 0.10))
			neck = _v(k, Vector3(0, 0.02, 0.04), Vector3(0, 0.12, -0.05), Vector3(0, -0.12, 0.08))
			head = _v(k, Vector3(0, 0.06, 0.05), Vector3(0, 0.16, -0.05), Vector3(0, -0.22, 0.12))
			tail = _v(k, Vector3(0, 0.05, 0), Vector3(0, 0.30, 0), Vector3(0, 0.12, 0))
			for i in 2: feet[i] = _v(k, Vector3.ZERO, Vector3(0, 0.34, 0.52 if i == 0 else 0.44), Vector3(0, 0, 0.16))
			arms = Gait.keys(k, 0.3, 1.4, 0.5)
			p.open = maxf(p.open, 0.85 * on)
		"grip":      # it has hold, and worries it from side to side
			var shake := sin(time * 19.0) * on
			body = Vector3(-shake * 0.06, -0.10 * on, 0.06 * on)
			neck = Vector3(shake * 0.10, -0.08 * on, 0.05 * on)
			head = Vector3(shake * 0.30, (-0.16 + 0.10 * absf(shake)) * on, 0.10 * on)
			tail = Vector3(-shake * 0.26, 0.16 * on, 0)
			p.open = maxf(p.open, 0.22 * on)
		"sweep":
			var x := Gait.keys(k, 0.75, -1.05, -0.5) * side
			body = Vector3(-x * 0.10, -0.06 * on, 0)
			neck = Vector3(-x * 0.10, 0, 0)
			head = Vector3(-x * 0.26, 0.04 * on, 0)
			tail = Vector3(x * 1.25, 0.05 * on, absf(x) * 0.5)
	j[0] += body * h
	j[1] += (body + neck) * h
	j[2] += (body + head) * h
	j[3] += (body + tail * 0.42) * h
	j[4] += (body + tail) * h
	for s in 2:
		j[7 + s * 3] += feet[s] * h
		Gait._leg(j, o, s, maxf(0.0, j[7 + s * 3].y - 0.035))
	p.arm_lift += Vector2(absf(arms) * 0.4, arms)
	p.j = j

static func _four(o: Dictionary, p: Dictionary, move: String, k: float, side: float, time: float) -> void:
	var j: PackedVector3Array = p.j
	var h: float = maxf(0.5, o.high)
	var body := Vector3.ZERO
	var head := Vector3.ZERO
	var tail := Vector3.ZERO
	var front := [Vector3.ZERO, Vector3.ZERO]
	var on := pow(sin(clampf(k / 4.0, 0.0, 1.0) * PI), 0.5)
	match move:
		"snap", "rake":
			body = _v(k, Vector3(0, -0.05, -0.11), Vector3(0, -0.04, 0.20), Vector3(0, 0, 0.08))
			head = _v(k, Vector3(side * 0.16, 0.18, -0.20), Vector3(-side * 0.05, -0.14, 0.34), Vector3(-side * 0.18, 0.03, 0.12))
			tail = _v(k, Vector3(-side * 0.2, 0, 0), Vector3(side * 0.16, 0.10, 0), Vector3(side * 0.24, 0, 0))
			p.open = maxf(p.open, _jaws(k))
			if move == "rake": front[0 if side < 0.0 else 1] = _v(k, Vector3(0, 0.42, 0.10), Vector3(-side * 0.18, 0.34, 0.55), Vector3(-side * 0.16, 0.02, 0.2))
		"hook":      # horns low on one side, then up through whatever is there
			body = _v(k, Vector3(side * 0.07, -0.14, -0.14), Vector3(-side * 0.05, 0.12, 0.28), Vector3(-side * 0.04, 0.06, 0.08))
			head = _v(k, Vector3(side * 0.44, -0.52, -0.04), Vector3(-side * 0.06, 0.26, 0.40), Vector3(-side * 0.46, 0.50, 0.10))
			tail = _v(k, Vector3(-side * 0.2, 0.05, 0), Vector3(side * 0.2, 0.16, 0), Vector3.ZERO)
		"ram":      # the whole weight behind head and shoulder
			body = _v(k, Vector3(0, -0.06, -0.16), Vector3(side * 0.03, -0.02, 0.32), Vector3(0, 0.02, 0.10))
			head = _v(k, Vector3(0, -0.10, -0.12), Vector3(side * 0.10, -0.24, 0.20), Vector3(0, 0.06, 0.08))
			tail = _v(k, Vector3(0, 0.04, 0), Vector3(0, 0.20, 0), Vector3.ZERO)
		"sweep":
			var x := Gait.keys(k, 0.80, -1.10, -0.55) * side
			body = Vector3(-x * 0.12, -0.03 * on, 0)
			head = Vector3(-x * 0.16, 0, 0)
			tail = Vector3(x * 1.35, 0.12 * absf(x), absf(x) * 0.62)
		"stomp":      # up on the hind legs, and everything comes down at once
			var r := smoothstep(0.0, 1.5, k) * (1.0 - smoothstep(1.75, 2.05, k))
			var low := smoothstep(1.9, 2.1, k) * (1.0 - smoothstep(2.2, 3.4, k))
			body = Vector3(0, 0.26 * r - 0.08 * low, -0.08 * r)
			head = Vector3(0, 0.52 * r - 0.20 * low, -0.24 * r + 0.10 * low)
			tail = Vector3(0, -0.20 * r + 0.12 * low, 0)
			for i in 2: front[i] = Vector3(0, (0.72 - 0.12 * i) * r, 0.16 * r)
		"grip":
			var shake := sin(time * 16.0) * on
			body = Vector3(-shake * 0.08, -0.05 * on, 0.04 * on)
			head = Vector3(shake * 0.34, (-0.06 + 0.10 * absf(shake)) * on, 0.06 * on)
			tail = Vector3(-shake * 0.45, 0, 0)
			p.open = maxf(p.open, 0.24 * on)
	j[0] += body * h
	j[1] += (body + head) * h
	if o.has("neck"): j[8] += (body + head * 0.5) * h
	j[7] += (body + tail * 0.42) * h
	j[2] += (body + tail) * h
	for i in 2: j[3 + i] += front[i] * h
	p.j = j
