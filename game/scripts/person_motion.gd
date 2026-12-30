extends RefCounted
## Secondary movement of one survivor, in metres. Uses the displacement we
## actually see on this screen, even for a friend sliding against a wall.

const SLANT := sin(0.87)
var previous := Vector2.ZERO
var lean := Vector3.ZERO
var impulse := Vector3.ZERO
var last_step := -1
var pivot := 0.0
var planted := PackedVector2Array([Vector2.INF, Vector2.INF])
var slope := Vector2.ZERO
var ground := Vector2.ZERO
var sampled := Vector2.INF
var breath := 0.0
var gaze := 0.0
var ready := 0.0
var weapon := ""
var pull := 0.0
var backwards := false
var seated := 0.0
var astride := false

## Horizontal changes of momentum shift weight over the leading leg. Each
## landing compresses the knees. Solve the spring analytically so a long
## frame can never add energy, even when watching a low-rate remote player.
func _balance(a: Actor, step: Vector2, dt: float) -> void:
	var velocity := (Vector2(step.x, step.y / (1.0 if a.spatial() else SLANT)) / (Art.M * maxf(0.001, dt))).limit_length(6.2)
	var beat := int(a.walk * 2.0)
	if step.length() > 60.0 or dt > 0.24:
		lean = Vector3.ZERO
		impulse = Vector3.ZERO
		previous = Vector2.ZERO
		planted.fill(Vector2.INF)
	else:
		var change := velocity - previous
		impulse += Vector3(change.x, 0, change.y) * 0.92
		if beat != last_step and last_step >= 0 and not a.traits.has("boat") and not a.traits.has("ride"):
			impulse.y -= lerpf(0.38, 0.94, a.run) * a.go
		previous = velocity
	last_step = beat
	var speed := impulse + lean * 10.0
	var s := sin(11.0 * dt) / 11.0
	var c := cos(11.0 * dt)
	var decay := exp(-10.0 * dt)
	impulse = (impulse * c - (speed * 10.0 + lean * 121.0) * s) * decay
	lean = (lean * c + speed * s) * decay
	breath = move_toward(breath, maxf(a.run * a.go, float(a.winded)), dt * (1.0 if a.running else 0.4))
	pivot = fposmod(pivot + absf(a.spin) * dt * 3.8, TAU)

func _terrain(a: Actor, dt: float) -> void:
	if a.main and a.main.island and sampled.distance_squared_to(a.position) > 25.0:
		sampled = a.position
		ground = Vector2.ZERO
		if sampled.x < Island.deep:
			var land: Island = a.main.island
			var x := Vector2(12, 0)
			var y := Vector2(0, 12 * SLANT)
			ground = Vector2(Figure.AnimalMotion._height(land, sampled + x) - Figure.AnimalMotion._height(land, sampled - x),
				Figure.AnimalMotion._height(land, sampled + y) - Figure.AnimalMotion._height(land, sampled - y)) * (Art.M / 24.0)
			ground = ground.limit_length(0.19)
	slope = slope.lerp(ground, 1.0 - exp(-12.0 * dt))

## Pin a heel on contact. Let it come free through toe-off and step around
## the supporting foot while turning in place. Re-solve the knees afterwards.
func _feet(a: Actor, p: Dictionary, right: Vector2, forward: Vector2, weight: float, dt: float) -> void:
	var j: PackedVector3Array = p.j
	var origin := a.position if a.spatial() else Vector2(a.position.x, a.position.y / SLANT)
	var turn := smoothstep(0.7, 4.5, absf(a.spin)) * (1.0 - a.go)
	var hill := Vector2(slope.dot(right), slope.dot(forward))
	var tilt := Quaternion(Vector3.BACK, hill.x * weight) * Quaternion(Vector3.RIGHT, -hill.y * weight)
	var hip := Basis(p.hips as Quaternion) * Vector3(0.09, 0, 0)
	var travel := previous.normalized()
	var feet: Array = p.feet.duplicate()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var n := 8 + i * 2
		var foot := j[n]
		var lift := maxf(0.0, sin(pivot + i * PI)) * turn
		foot.y += 0.095 * lift * weight
		# Aiming while moving can be a side-step or a backwards walk.
		if a.pose in Actor.FREE and a.go > 0.0 and not p.get("stride_solved", false):
			var step := weight * a.go * smoothstep(0.1, 0.8, previous.length())
			foot.x += clampf(travel.dot(right) * foot.z, -0.065, 0.065) * step
			foot.z *= lerpf(1.0, travel.dot(forward), step)
		var point := origin + (right * foot.x + forward * foot.z) * Art.M
		var contact := weight * (1.0 - smoothstep(0.077, 0.124, foot.y))
		if contact < 0.01: planted[i] = Vector2.INF
		elif planted[i] == Vector2.INF: planted[i] = point
		else:
			var slip := ((planted[i] - point) / Art.M).limit_length(0.105)
			# Once at rest, ease back out of a wide stance.
			if a.go < 0.01 and turn == 0.0: slip *= exp(-5.0 * dt)
			planted[i] = point + slip * Art.M
			foot.x += slip.dot(right) * contact
			foot.z += slip.dot(forward) * contact
		foot.y += hill.dot(Vector2(foot.x, foot.z)) * weight
		feet[i] = tilt * feet[i]
		j[n] = foot
		var root := j[0] + Vector3(hip.x * side, -0.02, hip.z * side)
		j[n - 1] = j[n - 1].lerp(Pose.two(root, foot, 0.42, 0.42, Vector3(side * 0.12, 0, 1)), weight)
	p.feet = feet
	p.j = j

func _arms(p: Dictionary, weight: float) -> void:
	var j: PackedVector3Array = p.j
	var shoulder := Basis(p.chest as Quaternion) * Vector3(0.19, 0.05, 0)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var n := 4 + i * 2
		var root := j[1] + (shoulder if i else Vector3(-shoulder.x, 0.05, -shoulder.z))
		j[n] = j[n].lerp(root + (j[n] - root).limit_length(0.519), weight)
		var bend := Vector3(0.65 * side, -0.5, -1.0)
		j[n - 1] = j[n - 1].lerp(Pose.two(root, j[n], 0.27, 0.25, bend), weight)
	p.j = j

## Shift the hips over the planted leg. Shoulders and load follow with
## different inertia. Keep the head level and look into a turn first.
func _torso(a: Actor, p: Dictionary, right: Vector2, forward: Vector2, weight: float) -> void:
	var j: PackedVector3Array = p.j
	var shift := Vector2(lean.x, lean.z).limit_length(0.093)
	var idle := (1.0 - a.go) * (1.0 - ready)
	var sway := idle * 0.023 * sin(a.since * 1.15)
	var side := shift.dot(right) - clampf(a.spin * a.go * 0.012, -0.075, 0.075)
	var push := shift.dot(forward) + slope.dot(forward) * 0.18 * a.go
	var load := a.pose in ["carry", "haul"]
	var sinking := clampf(lean.y, -0.04, 0.015)
	var hips := Vector3(side * 0.50 + sway, sinking - 0.28 * shift.length(), push * 0.38) * weight
	var shoulder := Vector3(side * 0.68 - sway * 0.5, breath * 0.011 * sin(a.since * 6.1), push * 0.70) * weight
	j[0] += hips
	j[1] += hips + shoulder
	j[2] += hips * 0.70 + shoulder * 1.23
	var yaw := gaze * weight
	p.chest = Quaternion(Vector3.UP, yaw * 0.34) * Quaternion(Vector3.BACK, -side * weight) * p.chest
	p.head = Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, (breath * 0.065 - push * 0.26) * weight) * p.head
	var lag := Vector3(-side * 0.56, -sinking * 0.50, -push * 0.8) * weight
	if load:
		lag.y += sin(a.walk * TAU * 2.0) * 0.026 * a.go * weight
	elif a.hold == "" and not a.traits.has("offhand") and a.pose in Actor.FREE:
		# When both hands are empty they swing equally far in opposition.
		j[6].z = lerpf(j[6].z, 0.14 + 0.22 * a.run - j[4].z, weight)
	for i in [4, 6]: j[i] += hips + lag
	if not load:
		var tip := Vector3(-side, -sinking, -push) + Vector3(0, 0.045 * a.go * cos(a.walk * TAU), 0)
		p.tool = (p.tool + tip * weight).normalized()
	p.j = j

func _aim(a: Actor, p: Dictionary, dt: float) -> void:
	if weapon != a.hold:
		weapon = a.hold
		ready = 0.0
		pull = 0.0
	if weapon == "" or a.swing > 0.0 or a.traits.has("offhand") or a.held_kind() == "shield":
		ready = 0.0
		return
	var bow := a.held_kind() == "bow"
	var drawing: bool = a.hold != "" and a.traits.has("drawing")
	var braced := a.traits.has("brace")
	if a.local and a.main:
		drawing = a.main.mod.hunt.draw >= 0.0
		braced = a.main.mod.hunt.brace
	var loose := a.pose == "bow" and a.doing == "bow"
	ready = move_toward(ready, 1.0 if drawing or braced or loose else 0.0, dt * 7.5)
	pull = minf(1.0, pull + dt / 0.75) if drawing and not loose else 0.0
	if ready <= 0.0 or not a.hand_action.is_empty(): return
	if p.get("mirror", false): Pose.mirror_grip(p)
	var j: PackedVector3Array = p.j
	var grip: Vector3
	var offhand: Vector3
	var axis: Vector3
	var load := smoothstep(0.07, 1.0, pull)
	if bow:
		var kick := sin(PI * a.doing_for / a.doing_all) if loose else 0.0
		var reach := 1.0 if loose else load
		p.chest = p.chest.slerp(Quaternion(Vector3.UP, -0.48), reach * ready)
		axis = Vector3.UP
		grip = j[1] + Vector3(0.090, 0.09 + 0.03 * kick, 0.41 + reach * 0.155)
		offhand = grip + Vector3(-0.21 * kick, 0, -0.155 - reach * 0.34 - 0.14 * kick)
		p.bow_pull = load
		p.nocked = drawing and not loose and ready > 0.95
	elif a.held_kind() == "spear":
		for i in 3: j[i].y -= 0.07 * ready
		j[8].z += 0.18 * ready
		j[10].z -= 0.16 * ready
		axis = Vector3(-0.30, 0.125, 1).normalized()
		grip = j[1] + Vector3(0.18, -0.29, -0.04)
		offhand = grip + axis * 0.40
	else:
		axis = Vector3(0.02, 0.92, -0.34).normalized()
		grip = j[1] + Vector3(0.34, 0.20 + 0.09 * load, -0.10)
		offhand = j[1] + Vector3(-0.23, -0.08, 0.35)
	var k := smoothstep(0.0, 1.0, ready)
	j[6] = j[6].lerp(grip, k)
	j[4] = j[4].lerp(offhand, k)
	p.tool = (p.tool as Vector3).slerp(axis, k)
	p.j = j
	if p.get("mirror", false): Pose.mirror_grip(p)

## Carry the existing tuck through a roll around the shoulders. Keep the
## lowest part on the ground, then open the legs to take the landing.
func _roll(a: Actor, p: Dictionary) -> void:
	var t := 1.0 - a.doing_for / a.doing_all
	if backwards:
		t = 1.0 - t
		var tuck_pose := Pose.framed(Actor.POSES.dodge[0], 2, t * 2.5, false)
		p.merge(Pose.between(Pose.full(Pose.person(a.walk, 0.0, 0.0)), tuck_pose, smoothstep(0.0, 0.24, t)), true)
	var angle: float = (TAU - p.back) * smoothstep(0.16, 0.94, t)
	var turn := Quaternion(Vector3.RIGHT, angle)
	var j: PackedVector3Array = p.j
	var centre := j[0].lerp(j[2], 0.5)
	var bottom := INF
	for i in 11:
		j[i] = centre + turn * (j[i] - centre)
		bottom = minf(bottom, j[i].y - (0.16 if i < 3 else 0.065))
	for i in 11: j[i].y -= bottom
	p.j = j
	# Let the belt follow the folded thighs. The torso can bend much farther
	# than the pelvis as the knees tuck up against the chest.
	var tuck := smoothstep(0.10, 0.36, t)
	var land := smoothstep(0.72, 1.0, t)
	p.hips = p.hips.slerp(Quaternion(Vector3.RIGHT, -0.65), tuck)
	p.limbs = Basis(turn.slerp(Quaternion.IDENTITY, land))
	for key in ["hips", "chest", "head"]: p[key] = turn * p[key]
	p.feet = [turn * p.feet[0], turn * p.feet[1]]
	if land > 0.0: p.merge(Pose.between(p, Pose.full(Pose.person(a.walk, 0.0, 0.0)), land), true)

## Passing scenery moves these people without a single footfall. The animal's
## stride lifts the saddle, while changes of speed rock a passenger's shoulders.
func _seat(a: Actor, p: Dictionary, forward: Vector2, right: Vector2) -> void:
	var seat := Pose.framed(Actor.POSES.sit[0], 1, 0.0)
	var j: PackedVector3Array = seat.j
	var offset := Vector2(lean.x, lean.z).limit_length(0.085)
	var lag := Vector3(-offset.dot(right), 0, -offset.dot(forward))
	if astride:
		var mount: Actor = a.main.actors.get(a.traits.get("ride", 0)) if a.main else null
		var stride := (mount.walk if mount else a.walk) * TAU
		var saddle := Vector3(0.032 * sin(stride) * a.go, 0.57 - 0.046 * cos(stride * 2.0) * a.go, 0.14)
		for i in 7: j[i] += saddle
		for side: int in [-1, 1]:
			var n := 8 if side < 0 else 10
			j[n] = Vector3(side * 0.32, 0.11 + saddle.y - 0.57, 0.02)
			j[n - 1] = Pose.two(j[0] + Vector3(side * 0.09, -0.02, 0), j[n], 0.42, 0.42, Vector3(side, 0, 1))
			seat.feet[0 if side < 0 else 1] = Quaternion(Vector3.UP, side * 0.22)
	else:
		lag.x += 0.018 * sin(a.since * 2.7)
	j[1] += lag * 0.60
	j[2] += lag
	seat.head = Quaternion(Vector3.UP, gaze) * seat.head
	seat.j = j
	p.merge(Pose.between(p, seat, smoothstep(0.0, 1.0, seated)), true)

func adjust(a: Actor, p: Dictionary, dt: float, step: Vector2) -> void:
	if a.portrait: return
	_balance(a, step, dt)
	var forward := Vector2.from_angle(a.heading)
	var right := Vector2(forward.y, -forward.x)
	var look := clampf(angle_difference(a.aim, a.view), -0.68, 0.68)
	look += (1.0 - a.go) * (1.0 - ready) * 0.25 * sin(a.since * 0.83) * smoothstep(0.0, 0.9, sin(a.since * 1.23))
	gaze = lerpf(gaze, look, 1.0 - exp(-14.0 * dt))
	var weight := smoothstep(0.0, 1.0, a.mixed)
	var free := a.pose in Actor.FREE or a.pose in ["sneak", "crouch", "carry", "haul", "bow", "draw", "aim"]
	if free and p.get("saddled", false):
		# Pose.saddle has locked the hips to the mount. Preserve the wind-up
		# and follow-through of attacks while the shoulders react to its stride.
		planted.fill(Vector2.INF)
		var shift := Vector3(lean.x, 0.0, lean.z).limit_length(0.075).rotated(Vector3.UP, a.heading - PI * 0.5)
		for i in range(1, 7): p.j[i] -= shift * (0.65 if i == 1 else 1.0)
		_aim(a, p, dt)
		_arms(p, weight)
		return
	if not free or a.dead:
		planted.fill(Vector2.INF)
		ready = 0.0
		pull = 0.0
		if a.pose == "dodge" and a.doing == "dodge":
			if a.doing_for >= a.doing_all - dt - 0.001: backwards = not a.moving if step.is_zero_approx() else step.dot(a.ahead()) < 0.0
			_roll(a, p)
		elif a.pose == "swim":
			var kick := sin(a.since * (14.0 if a.moving else 5.5)) * weight
			p.j[8].y += kick * 0.12
			p.j[10].y -= kick * 0.12
			p.j[2].y += weight * (0.026 * sin(a.since * 3.5) + 0.036)
			p.chest = Quaternion(Vector3.BACK, kick * 0.16) * p.chest
		elif a.pose == "climb":
			var heave := weight * sin(a.walk * TAU)
			for i in 3: p.j[i] += Vector3(heave * 0.022, -0.04 * heave * heave, -0.027 * heave)
			_arms(p, weight)
		return
	var aboard := a.traits.has("ride") or a.traits.has("boat")
	if aboard: astride = a.traits.has("ride")
	seated = move_toward(seated, 1.0 if aboard else 0.0, 4.0 * dt)
	if seated > 0.0:
		planted.fill(Vector2.INF)
		_seat(a, p, forward, right)
		_aim(a, p, dt)
		_arms(p, weight)
		return
	if a.spatial():
		# The island already samples the actual terrain at each ankle in Actor.
		slope = Vector2.ZERO
	else: _terrain(a, dt)
	var blend := weight * (1.0 - sin(a.swing * PI)) if a.pose == "hit" else weight
	_torso(a, p, right, forward, blend)
	_aim(a, p, dt)
	_arms(p, maxf(blend, ready))
	_feet(a, p, right, forward, blend, dt)
