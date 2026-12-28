class_name Animals extends RefCounted
## How the animals think. Only the host runs this.

const WANTED := {"fernback": 10, "duskrunner": 3}      # around every player
const AROUND := 2200.0
const GONE := 3300.0
const FIRE_FEAR := 140.0

var main: Node2D
var rng := RandomNumberGenerator.new()
var next_id := -1
var refill := 3.0
var killed := []               # [kind, seconds until another may take its place, where]

func _init(m: Node2D) -> void:
	main = m
	rng.randomize()

func fill() -> void:
	for who: Actor in main.players():
		for k: String in WANTED:
			for i in WANTED[k] - count(k, who.position): spawn(k, who.position, 750.0 if k == "duskrunner" else 260.0)

func count(kind: String, at: Vector2) -> int:
	var n := killed.filter(func(d: Array) -> bool: return d[0] == kind and d[2].distance_to(at) < AROUND).size()
	for a: Actor in main.actors.values():
		if a.kind == kind and not a.dead and a.position.distance_to(at) < AROUND: n += 1
	return n

func spawn(kind: String, at: Vector2, away: float) -> void:
	for i in 10:
		var p: Vector2 = main.island.land_near(rng, at, away, AROUND)
		if p == Vector2.INF: return
		if main.players().any(func(a: Actor) -> bool: return a.position.distance_to(p) < away): continue
		var a: Actor = main.add_actor(next_id, kind, p)
		next_id -= 1
		a.meat = 3 if kind == "fernback" else 2
		a.mind = fresh_mind(rng.randf_range(30.0, 120.0))
		return

func fresh_mind(full: float) -> Dictionary:
	return {"way": Vector2.ZERO, "for": 0.0, "panic": 0.0, "bite": 0.0, "prey": 0, "full": full, "chase": 0.0, "tired": 0.0}

## An animal from a saved island: kind, place, health, dead, meat, time left as a body, how long it stays fed
func put_back(b: Array) -> void:
	var a: Actor = main.add_actor(next_id, b[0], b[1])
	next_id -= 1
	a.hp = b[2]
	a.dead = b[3]
	a.meat = b[4]
	a.back = b[5]
	a.mind = fresh_mind(b[6])

func gone(a: Actor) -> void:
	main.drop_actor(a.id)

func hurt(a: Actor, n: float, by: Actor) -> void:
	a.hp -= n
	main.tell_all("hurt", [a.id, a.position, roundi(n)])
	a.mind.panic = 7.0 if a.kind == "fernback" or a.hp < 18.0 else 0.0
	if a.kind == "duskrunner": a.mind.prey = by.id
	if a.hp > 0.0: return
	a.dead = true
	a.moving = false
	a.back = 120.0
	killed.append([a.kind, 90.0, a.position])

func step(dt: float) -> void:
	refill -= dt
	for k: Array in killed: k[1] -= dt
	killed = killed.filter(func(k: Array) -> bool: return k[1] > 0.0)
	if refill <= 0.0:      # animals stay behind as you travel, and new ones live further on
		refill = 3.0
		var people: Array = main.players()
		for a: Actor in main.actors.values():
			if a.kind != "player" and not people.any(func(p: Actor) -> bool: return p.position.distance_to(a.position) < GONE): gone(a)
		for who: Actor in people:
			for k: String in WANTED:
				for i in mini(3, WANTED[k] - count(k, who.position)): spawn(k, who.position, 1000.0)
	for a: Actor in main.actors.values():
		if a.kind == "player": continue
		if a.dead:
			a.back -= dt
			if a.back <= 0.0: gone(a)
			continue
		a.mind.panic = maxf(0.0, a.mind.panic - dt)
		if a.kind == "fernback": _fernback(a, dt)
		else: _duskrunner(a, dt)

func closest(a: Actor, kind: String, reach: float) -> Actor:
	var best: Actor = null
	for b: Actor in main.actors.values():
		if b.kind != kind or b.dead: continue
		var d := b.position.distance_to(a.position)
		if d < reach:
			reach = d
			best = b
	return best

func fire_near(p: Vector2, reach: float) -> Vector2:
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and f.position.distance_to(p) < reach: return f.position
	return Vector2.INF

func _fernback(a: Actor, dt: float) -> void:
	var threat := closest(a, "duskrunner", 170.0)
	if threat == null: threat = closest(a, "player", 260.0 if a.mind.panic > 0.0 else 62.0)
	if threat: _go(a, a.position - threat.position, 78.0, dt)
	else: _wander(a, 17.0, dt)

func _duskrunner(a: Actor, dt: float) -> void:
	a.mind.bite -= dt
	a.mind.full -= dt
	a.mind.tired -= dt
	var fire := fire_near(a.position, FIRE_FEAR)
	if fire != Vector2.INF:
		a.mind.prey = 0
		_go(a, a.position - fire, 80.0, dt)
		return
	if a.mind.panic > 0.0:
		var by := closest(a, "player", 500.0)
		if by:
			_go(a, a.position - by.position, 92.0, dt)
			return
	var sight := lerpf(190.0, 380.0, main.dark())      # they see best in the dark
	var prey: Actor = main.actors.get(a.mind.prey)
	if prey == null or prey.dead or prey.position.distance_to(a.position) > sight * 1.6: prey = closest(a, "player", sight)
	if prey == null and a.mind.full <= 0.0: prey = closest(a, "fernback", 320.0)
	if prey and fire_near(prey.position, FIRE_FEAR) != Vector2.INF: prey = null
	# It can only sprint for so long, so a player who keeps going gets away
	a.mind.chase = a.mind.chase + dt if prey else 0.0
	if a.mind.chase > 11.0:
		a.mind.chase = 0.0
		a.mind.tired = 6.0
	if a.mind.tired > 0.0 and prey and prey.position.distance_to(a.position) > 60.0: prey = null
	if prey == null:
		a.mind.prey = 0
		_wander(a, 27.0, dt)
		return
	a.mind.prey = prey.id
	var d := prey.position - a.position
	a.face(d)
	if d.length() > 34.0:
		_go(a, d, 88.0, dt)
		return
	_rest(a, dt)
	if a.mind.bite > 0.0: return
	a.mind.bite = 1.4
	main.tell_all("swing", a.id)
	a.mind.chase = 0.0
	if prey.kind == "player": main.harm(prey, 12.0)
	else:
		hurt(prey, 15.0, a)
		if prey.dead: a.mind.full = 150.0

func _wander(a: Actor, speed: float, dt: float) -> void:
	a.mind["for"] -= dt
	if a.mind["for"] <= 0.0:
		a.mind["for"] = rng.randf_range(3.0, 9.0)
		a.mind.way = Vector2.ZERO if rng.randf() < 0.45 else (a.ahead() if a.mind.way == Vector2.ZERO else a.mind.way).rotated(rng.randf_range(-1.6, 1.6))
	if a.mind.way == Vector2.ZERO: _rest(a, dt)
	elif not _go(a, a.mind.way, speed, dt): a.mind["for"] = 0.0

const GRIP := {"fernback": 60.0, "duskrunner": 130.0}

## Comes to a stop
func _rest(a: Actor, dt: float) -> void:
	a.moving = false
	if a.speed.length() < 0.5: return
	dt = minf(dt, 0.05)
	a.position = main.island.slide(a.position, a.push(Vector2.ZERO, GRIP[a.kind] * 1.3, dt) * dt, 12.0)
	a.goal = a.position

## Heads for `way`, turning aside at water, in curves instead of corners. Returns false when it is stuck.
func _go(a: Actor, way: Vector2, fast: float, dt: float) -> bool:
	way = way.normalized() if way.length() > 0.01 else Vector2.RIGHT
	dt = minf(dt, 0.05)
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var w := way.rotated(turn)
		if not main.island.walkable(a.position + w * 30.0): continue
		# it walks where it is looking, and slows down for a sharp turn
		var off := angle_difference(a.facing, w.angle())
		a.face(w)
		var heading := Vector2.from_angle(a.facing) if absf(off) > 0.25 else w
		var before := a.position
		var step := a.push(heading * fast * lerpf(1.0, 0.25, clampf((absf(off) - 0.4) / 1.6, 0.0, 1.0)), GRIP[a.kind], dt) * dt
		a.position = main.island.slide(before, step, 12.0)
		a.goal = a.position
		a.moving = true
		# held up by a tree or a rock: go around it
		if step.length() > 0.05 and a.position.distance_to(before) < step.length() * 0.35:
			a.speed = way.orthogonal() * fast * 0.5 * (1.0 if a.id % 2 == 0 else -1.0)
		return true
	_rest(a, dt)
	return false
