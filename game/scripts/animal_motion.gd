extends RefCounted
## Secondary motion for one visible animal. The host supplies its actions. Each screen fits the
## same joints to the ground, turns the head and lets the tail follow through after a turn.
## No dice from the simulation, no persistent state and no changes to the actor.

const SLANT := sin(0.87)
const PAWS := [3, 4, 5, 6]
const TOES := [7, 10]
const BIRD_FEET := [9, 10]

var rig := ""
var planted := PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
var slope := Vector2.ZERO
var ground := Vector2.ZERO
var sampled := Vector2.INF
var sample_after := 0.0
var glance_after := 0.0
var watching := 0
var gaze := 0.0
var bend := 0.0
var follow := 0.0
var pivot := 0.0
var swimming := false
var swim := 0.0
var exertion := 0.0
var damp := 0.0
var shake := 0.0
var scratch := 0.0
var handler := 0
var recoil := Vector3.ZERO
var impulse := Vector3.ZERO
var was_pace := 0.0
var heave := 0.0               # -1 braking hard to 1 pushing off
var pull := 0.0                # how hard a turn throws it sideways, as a part of its weight

## Called on an offer, or when a tool actually hits. Only visible animals have
## a motion controller. The herd doesn't need to poll every player every frame.
static func react(main: Node2D, player: Actor) -> void:
	var act: Dictionary = player.hand_action
	if act.verb in ["tame_feed", "farm_milk"]:
		var animal: Actor = main.actors.get(act.id)
		if animal and not animal.dead and animal.figure and animal.figure.motion:
			animal.figure.motion.handler = player.id
		return
	if act.action not in ["chop", "mine"]: return
	var at: Vector2 = act.get("target", player.position)
	for a: Actor in main.actors.values():
		if a.person() or a.dead or not a.figure or a.low > 0.5: continue
		var d := a.position.distance_to(at)
		if d >= 125.0: continue
		var earshot := minf(125.0, Species.of(a.kind).hears)
		if d < earshot:
			var strength := (1.0 - smoothstep(0.0, earshot, d)) * (1.0 - a.go)
			a.figure.motion.impulse.y += 14.0 * strength

## The force stays in world space as the animal wheels away. A hit also
## interrupts a feeding gesture, without changing the simulation's decision.
func impact(a: Actor, source: Vector2, damage: float) -> void:
	handler = 0
	var d := a.position - source if source.is_finite() else -a.ahead()
	if not a.spatial(): d.y /= SLANT
	d = d.normalized()
	var strength := clampf(0.22 + 2.4 * damage / Species.of(a.kind).hp, 0.22, 1.0)
	impulse += Vector3(d.x, 0.85, d.y) * (38.0 * strength)

## Exact underdamped spring response. Heavy animals recover more slowly.
func _spring(dt: float, tempo: float) -> void:
	if impulse == Vector3.ZERO and recoil == Vector3.ZERO: return
	var t := dt * tempo
	var decay := exp(-12.0 * t)
	var c := cos(19.0 * t) * decay
	var s := sin(19.0 * t) * decay / 19.0
	var old := recoil
	recoil = old * (c + 12.0 * s) + impulse * s
	impulse = impulse * (c - 12.0 * s) - old * ((19.0 * 19.0 + 12.0 * 12.0) * s)
	if recoil.length_squared() < 0.000001 and impulse.length_squared() < 0.0004:
		recoil = Vector3.ZERO
		impulse = Vector3.ZERO

## Meet the palm with the muzzle, up to the neck's comfortable reach. The
## handler may move or abandon the offer before the jaws close.
func _offer(a: Actor, p: Dictionary, two: bool, free: float, forward: Vector2, right: Vector2) -> void:
	var person: Actor = a.main.actors.get(handler)
	if not person or person.dead or not is_same(person.hand_action.get("id"), a.id) or person.hand_action.get("verb") not in ["tame_feed", "farm_milk"]:
		handler = 0
		return
	var t: float = person.hand_action.phase
	var w := smoothstep(0.0, 0.48, t) * (1.0 - smoothstep(0.61, 1.0, t)) * free
	if w <= 0.0 or person.shown.is_empty(): return
	var hand: Vector3 = person.joints()[0][4 if person.shown.get("mirror", false) else 6]
	var d := (person.position - a.position) / Art.M
	if a.spatial():
		hand.y += a.main.wild.terrain.y_at(person.position) - a.main.wild.terrain.y_at(a.position)
	else: d.y /= SLANT
	d += Vector2(hand.x, hand.z)
	var palm := Vector3(d.dot(right), hand.y, d.dot(forward)) / (a.figure.proportions * a.figure.unit * a.scale.x)
	var j: PackedVector3Array = p.j
	var head := 2 if two else 1
	var feeding: bool = person.hand_action.verb == "tame_feed"
	var yaw := clampf(atan2(palm.x, maxf(0.1, palm.z)), -0.94, 0.94)
	var pitch := clampf((j[head].y - palm.y) * 0.8, -0.32, 0.55) if feeding else 0.12
	var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	p.look = p.look.slerp(look, w)
	if feeding:
		var reach: float = a.figure.snout.z - Figure.rest(rig)[a.figure.head_bone][0].z
		var shift := (palm - j[head] - look.z * reach).limit_length(0.22) * w
		j[head] += shift
		if two or rig == "skyrake" or Gait.FOUR[rig].has("neck"): j[1 if two else 8] += shift * 0.45
		p.open = lerpf(p.open, 0.43 * (1.0 - smoothstep(0.46, 0.60, t)), w)
		p.j = j

## Four samples of the actual relief, in metres. Only resample after moving.
static func _height(island: Island, point: Vector2) -> float:
	var h := island.height(point)
	return h * 1.5 + (island.relief(point, h) * 4.0 if island is World3 else 0.0)

func _terrain(a: Actor, span: float, s: Dictionary) -> void:
	if not a.main or not a.main.island or a.since < sample_after: return
	sample_after = a.since + 0.10
	var aquatic: bool = s.clade == "spinosaur" or (s.clade == "bird" and s.diet == "piscivore" and not s.has("flies"))
	if sampled.distance_squared_to(a.position) < 9.0 and not aquatic: return
	sampled = a.position
	var land: Island = a.main.island
	if aquatic: swimming = land.ground(sampled) in [Island.RIVER, Island.POND, Island.SHALLOW, Island.DEEP]
	if sampled.x > Island.deep or swimming:
		ground = Vector2.ZERO
		return
	var x := Vector2(span, 0)
	var y := Vector2(0, span)
	if a.spatial():
		var terrain: Node = a.main.wild.terrain
		ground = Vector2(terrain.y_at(sampled + x) - terrain.y_at(sampled - x),
				terrain.y_at(sampled + y) - terrain.y_at(sampled - y))
	else:
		y *= SLANT
		ground = Vector2(_height(land, sampled + x) - _height(land, sampled - x),
				_height(land, sampled + y) - _height(land, sampled - y))
	ground *= Art.M / (2.0 * span)
	ground = ground.limit_length(0.19)

## Look at people and passing animals in front. Moving targets can also be heard.
func _attention(a: Actor, forward: Vector2, right: Vector2) -> float:
	if not a.main: return 0.0
	var outside := a.spatial()
	if a.since > glance_after:
		glance_after = a.since + 0.45 + 0.13 * sin(a.since)
		var s := Species.of(a.kind)
		var best: float = minf(260.0, maxf(s.sees, s.hears))
		var choice := 0
		for other: Actor in a.main.actors.values():
			if other == a or other.dead or other.traits.has("hid"): continue
			if not other.moving and (not other.person() or s.sees == 0.0): continue
			var offset := other.position - a.position
			if not outside: offset.y /= SLANT
			if offset.dot(forward) < 0.0: continue
			var distance := offset.length() * (0.82 if other.id == watching else 1.0)
			if distance < best and distance <= maxf(s.sees, s.hears if other.moving else 0.0):
				choice = other.id
				best = distance
		watching = choice
	var target: Actor = a.main.actors.get(watching)
	if not target: return 0.0
	var d := target.position - a.position
	if not a.spatial(): d.y /= SLANT
	return clampf(atan2(d.dot(right), maxf(1.0, d.dot(forward))), -0.80, 0.80)

## Add a short gesture every few seconds with time to settle between them.
func _face(a: Actor, p: Dictionary, two: bool, free: float, tempo: float, dt: float, forward: Vector2, right: Vector2) -> void:
	var j: PackedVector3Array = p.j
	var t := a.since * tempo
	var part := fposmod(t, 5.6)
	var pick := hash(Vector2i(a.id, floori(t / 5.6)))
	var side := 1.0 if pick & 8 else -1.0
	var idle := free * (1.0 - a.go) * (1.0 - swim) * (1.0 - a.air)
	# A wet animal shakes the water off, from its head down its back. Offset the
	# gesture by individual so the whole herd doesn't shake when a shower ends.
	var wet: float = a.main.mod.sky.rain if a.main and a.main.mod.has("sky") else 0.0
	damp = move_toward(damp, maxf(wet, swim), dt * (0.45 if wet > damp or swim > damp else 0.045))
	shake = smoothstep(0.90, 0.99, sin(t * 0.57)) * damp * idle
	idle *= 1.0 - shake
	scratch = 0.0
	var reach := smoothstep(0.0, 0.62, part) * (1.0 - smoothstep(1.6, 2.6, part)) * idle
	var yaw := clampf(angle_difference(a.aim, a.view), -0.54, 0.54) * free
	var pitch := 0.0
	var roll := 0.0
	var lift := 0.0
	var jaw := exertion * (0.14 + 0.06 * sin(t * 6.0)) * free
	if idle > 0.02: yaw += _attention(a, forward, right) * idle
	match posmod(pick, 6):
		0:      # lift the snout into the wind
			lift = 0.14 * reach
			pitch = -(0.23 + 0.05 * sin(12.0 * part)) * reach
			jaw += reach * 0.18
		1:      # ruffle feathers or flick away insects
			roll = sin(part * 10.0) * 0.20 * reach
			yaw += cos(part * 10.0) * 0.25 * reach
		2:      # inspect the ground, with two small pecks for the birds
			var peck := maxf(0.0, sin(part * 6.0)) if rig in ["ashstrider", "nestrobber", "skyrake"] else 0.0
			pitch = (0.24 + peck * 0.21) * reach
			lift = -(0.09 + peck * 0.13) * reach
			yaw += side * 0.29 * reach
		3:      # slowly open the mouth, then close it
			jaw += 0.64 * reach
			pitch = -0.17 * reach
			lift = 0.065 * reach
		4:      # cock the head and check a flank
			yaw += side * 0.68 * reach
			roll = side * 0.23 * reach
		_:      # preen a shoulder or scrape the ground with the near foot
			if rig in ["skyrake", "palecrest", "nestrobber", "ashstrider"]:
				yaw += side * 0.84 * reach
				pitch = 0.52 * reach
				lift = -(0.13 + 0.04 * sin(14.0 * part)) * reach
				jaw += 0.18 * reach * absf(sin(14.0 * part))
			else:
				scratch = side * reach
				yaw += side * 0.27 * reach
				pitch = 0.16 * reach
	roll += sin(t * 21.0) * 0.33 * shake
	yaw += cos(t * 21.0) * 0.65 * shake
	gaze = lerpf(gaze, clampf(yaw, -0.84, 0.84), 1.0 - exp(-10.0 * tempo * dt))
	var head := 2 if two else 1
	var neck := 1 if two else 8
	var pivot_point := j[0] + Vector3(0, 0, 0.30)
	var angle := gaze * free
	var offset := Vector3(0, lift - 0.018 * a.go * cos(a.walk * TAU * 2.0) * free, 0)
	if rig == "skyrake": offset.y = maxf(offset.y, -0.09)
	if two or rig == "skyrake" or Gait.FOUR[rig].has("neck"):
		j[neck] = pivot_point + Basis(Vector3.UP, angle * 0.26) * (j[neck] - pivot_point) + offset * 0.48
	j[head] = pivot_point + Basis(Vector3.UP, angle * 0.47) * (j[head] - pivot_point) + offset
	p.look = Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	p.open = maxf(p.open, jaw)
	p.j = j

## Rotate both segments about their own joints so the tail cannot lengthen in sharp turns.
func _tail(a: Actor, j: PackedVector3Array, two: bool, free: float, tempo: float) -> Basis:
	var mid := 3 if two else 7
	var tip := 4 if two else 2
	var offset := j[tip] - j[mid]
	var t := a.since * tempo
	var flick := smoothstep(0.62, 1.0, sin(t * 0.83)) * sin(t * 6.2) * (1.0 - a.go) + sin(t * 21.0 - 2.0) * shake
	var undulate := swim * (0.18 + a.go * 0.36)
	var pivot_point := j[0] + Vector3(0, 0, -0.36)
	j[mid] = pivot_point + Basis(Vector3.UP, (bend * 0.56 + flick * 0.11 + sin(t * 5.0) * undulate) * free) * (j[mid] - pivot_point)
	var turn := Basis(Vector3.UP, (follow + flick * 0.45 + sin(t * 5.0 - 1.1) * undulate * 1.5) * free)
	j[tip] = j[mid] + turn * offset
	return turn

## Pin toes in world space until the heel comes up. Keep the correction within reach even
## after a network correction or a sudden pivot. Resolve the knees against the moved ankles.
func _feet(a: Actor, p: Dictionary, two: bool, feet: Array, right: Vector2, forward: Vector2, scale: float, free: float, t: float) -> void:
	var j: PackedVector3Array = p.j
	var origin := a.position if a.spatial() else Vector2(a.position.x, a.position.y / SLANT)
	var proportions := a.figure.proportions if a.figure else Vector3.ONE
	var turn := smoothstep(0.15, 2.0, absf(a.spin)) * (1.0 - a.go) * free
	var contact := (1.0 - a.air) * (1.0 - swim) * (1.0 - a.low)
	var flex := Vector4.ZERO
	for i in feet.size():
		var k: int = feet[i]
		var base := j[k]
		var ft := base
		var lift := maxf(0.0, sin(pivot + (PI if i in [1, 2] else 0.0))) * turn
		ft.y += 0.085 * lift
		if i < 2 and scratch * base.x > 0.0:
			ft.z += sin(t * 7.4) * 0.115 * absf(scratch)
			ft.y += maxf(0.0, cos(t * 7.4)) * 0.080 * absf(scratch)
		var point := origin + (right * ft.x * proportions.x + forward * ft.z * proportions.z) * scale
		var rest := 0.035 if two or rig == "skyrake" else 0.05
		var weight := (1.0 - smoothstep(rest + 0.003, rest + 0.055, ft.y)) * contact
		# Load the shoulder or thigh on the supporting leg, then relax as the foot lifts.
		flex[i] = weight * (0.034 * a.go + 0.036 * a.run + 0.025 * turn)
		if weight < 0.01: planted[i] = Vector2.INF
		elif planted[i] == Vector2.INF: planted[i] = point
		else:
			var slip := ((planted[i] - point) / scale).limit_length(0.095 if two else 0.075)
			planted[i] = point + slip * scale
			ft.x += slip.dot(right) * weight / proportions.x
			ft.z += slip.dot(forward) * weight / proportions.z
		var relative := right * ft.x * proportions.x + forward * ft.z * proportions.z
		ft.y += clampf(slope.dot(relative) / proportions.y, -0.085, 0.085) * contact
		if swim > 0.0:
			var paddle := a.walk * TAU + i * PI
			var reach := -0.22 if rig == "skyrake" else -0.30
			ft = ft.lerp(Vector3(base.x * 0.84, 0.19 + 0.03 * cos(paddle), reach + 0.11 * sin(paddle)), swim)
		j[k] = ft
		if two:
			var side := -1.0 if i == 0 else 1.0
			var hip: Vector3 = Gait.TWO[rig].hp
			var length: float = Gait.TWO[rig].leg
			j[k - 1] += ft - base
			hip = j[0] + p.trunk * (hip * Vector3(side, 1, 1))
			j[k - 2] = j[k - 2].lerp(Pose.two(hip, j[k - 1], length, length, Vector3.BACK), (1.0 - a.air) * (1.0 - a.low))
	p.flex = flex
	p.j = j

## Returns the bank of the entire animal in flight. On land the body leans and the feet stay put.
func adjust(a: Actor, p: Dictionary, dt: float, unit: float) -> float:
	var scale := unit * Art.M * maxf(0.1, a.scale.x)
	if a.main and a.main.island and a.air < 0.95 and a.since > sample_after + 0.25: planted.fill(Vector2.INF)
	var s := Species.of(a.kind)
	rig = s.rig
	var tempo := clampf(1.38 / pow(s.mass, 0.24), 0.58, 1.55)
	var forward := Vector2.from_angle(a.heading)
	var right := Vector2(forward.y, -forward.x)
	var two := Gait.TWO.has(rig)
	var flyer := rig == "skyrake"
	var free := 1.0 - maxf(maxf(a.low, a.threat), maxf(a.dip, smoothstep(0.0, 0.4, a.swing)))
	if a.air < 0.95: _terrain(a, maxf(12.0, scale * 0.38), s)
	slope = slope.lerp(ground, 1.0 - exp(-12.0 * dt))
	swim = move_toward(swim, 1.0 if swimming else 0.0, dt * 3.0)
	exertion = move_toward(exertion, a.run * a.go, dt * (1.3 if a.running else 0.4))
	bend = lerpf(bend, clampf(a.spin * 0.16 / tempo, -0.66, 0.66), 1.0 - exp(-7.0 * tempo * dt))
	follow = lerpf(follow, bend, 1.0 - exp(-4.5 * tempo * dt))
	pivot = fposmod(pivot + absf(a.spin) * dt * 4.0, TAU)
	_spring(dt, tempo)
	_face(a, p, two, free, tempo, dt, forward, right)
	if handler != 0: _offer(a, p, two, free, forward, right)
	var j: PackedVector3Array = p.j
	if not flyer: p.tip_turn = _tail(a, j, two, free, tempo)
	# What the ground does to the body: it leans into a turn against its own momentum,
	# drops its chest to push off and sits back on its haunches to stop.
	if dt > 0.0: heave = lerpf(heave, clampf((a.pace - was_pace) / dt / Animals.push_of(s), -1.3, 1.3), 1.0 - exp(-6.0 * dt))
	was_pace = a.pace
	pull = lerpf(pull, clampf(a.pace * a.spin / (Art.M * 9.8), -0.6, 0.6), 1.0 - exp(-7.0 * dt))
	var heavy := clampf(sqrt(s.mass) * 0.18, 0.2, 1.0)
	var beats := 2.0 if two else lerpf(4.0, 2.0, a.run)
	var land := pow(1.0 - fposmod(a.walk * beats, 1.0), 3.0) * smoothstep(0.0, 0.12, fposmod(a.walk * beats, 1.0))      # the weight comes down on each foot
	var sway := sin(a.walk * TAU) * a.go * free * (1.0 - a.air)
	var lean := (bend * 0.10 + pull * 0.62) * a.go * free
	var breath := 0.018 * sin(a.since * tempo * 1.95) + exertion * 0.013 * sin(a.since * tempo * 6.0)
	var tilt := (1.0 - a.low) * (1.0 - a.air) * (1.0 - swim)
	var roll := lean + slope.dot(right) * tilt * 0.68 + sin(a.since * tempo * 21.0 - 1.0) * 0.11 * shake + sway * 0.045 * heavy
	var pitch := -slope.dot(forward) * tilt * 0.84 + heave * (0.10 if two else 0.075) * free * (1.0 - a.air)
	j[0] += Vector3(0, -land * (0.012 + 0.020 * a.run) * heavy * a.go - maxf(0.0, -heave) * 0.035, -maxf(0.0, -heave) * 0.03) * free * (1.0 - a.air)
	var nod := Vector3(0, -heave * 0.05 - land * 0.016 * heavy * a.go, 0) * free * (1.0 - a.air)      # the head follows a moment later
	j[2 if two else 1] += nod
	if recoil != Vector3.ZERO:
		var push := Vector2(recoil.x, recoil.z).limit_length(1.0)
		var side := push.dot(right)
		var back := push.dot(forward)
		var lift := clampf(recoil.y, -0.2, 1.0)
		roll -= side * 0.13
		pitch += back * 0.09
		j[0] += Vector3(side, -0.58 * lift, back) * 0.055
		var flinch := Vector3(side, lift, back) * 0.11
		j[2 if two else 1] += flinch
		if two or flyer or Gait.FOUR[rig].has("neck"): j[1 if two else 8] += flinch * 0.42
		p.look = Basis(Vector3.RIGHT, -0.28 * lift) * Basis(Vector3.UP, side * 0.25) * p.look
		p.open = maxf(p.open, lift * 0.38)
	p.trunk = Basis(Vector3.UP, sway * (0.07 if two else 0.045)) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3(1.0 + breath, 1.0 + breath * 0.52, 1.0))
	j[0].x -= lean * j[0].y * 0.60 + scratch * 0.055
	if flyer:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			j[3 + i].y += side * bend * 0.20 * a.air
			j[5 + i].y += side * bend * 0.08 * a.air
	p.j = j
	_feet(a, p, two, BIRD_FEET if flyer else TOES if two else PAWS, right, forward, scale, free, a.since * tempo)
	return bend * 0.50 * a.air if flyer else 0.0
