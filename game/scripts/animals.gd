class_name Animals extends RefCounted
## How the animals live. Only the host runs this. Every animal gets hungry, thirsty, tired and out of breath, and does
## what it needs most. They breed, grow up, grow old, and their numbers follow from that.

const REGION := 1600.0         # every square of this size gets its first animals when somebody comes near, and only once
const NEAR := 2600.0           # closer than this to a player they live
const GONE := 3300.0           # further than this they are put aside until somebody returns
const FIRE_FEAR := 140.0
const MOST := {"fernback": 34, "duskrunner": 9}      # around one player; nothing is born above that
const DAY := 900.0
const GRASS_FOOD := 42.0       # what a cell full of grass is worth
const MEAT_FOOD := 40.0
const GROWN := 2.0             # days until they are full-grown

## Needs all run from 0 (desperate) to 100. Per second.
const USES := {
	"fernback": {"food": 0.085, "water": 0.11, "rest": 0.14, "run": 6.5, "carry": 0.45},
	"duskrunner": {"food": 0.050, "water": 0.09, "rest": 0.15, "run": 8.0, "carry": 0.8},
}
const GRIP := {"fernback": 60.0, "duskrunner": 130.0}

var main: Node2D
var rng := RandomNumberGenerator.new()
var next_id := -1
var refill := 3.0
var visited := {}              # regions that had their first animals
var away := []                 # animals far from everybody, packed
var coming := {"fernback": 300.0, "duskrunner": 500.0}      # seconds until newcomers may wander in where none are left
var count_births := 0
var count_deaths := {}

func _init(m: Node2D) -> void:
	main = m
	rng.randomize()

# ------------------------------------------------------------ who is there
func fill() -> void:
	var who: Actor = main.me
	herd("fernback", who.position, 260.0, 800.0, 4)
	herd("duskrunner", who.position, 1000.0, 1900.0, 2)
	visited[region(who.position)] = true
	_populate(260.0, 800.0)

func region(p: Vector2) -> Vector2i: return Vector2i((p / REGION).floor())

func _populate(least_f: float, least_d: float) -> void:
	for who: Actor in main.players():
		var mid := region(who.position)
		for x in range(-2, 3):
			for y in range(-2, 3):
				var r := mid + Vector2i(x, y)
				var p := (Vector2(r) + Vector2(0.5, 0.5)) * REGION
				if visited.has(r) or p.distance_to(who.position) > NEAR: continue
				visited[r] = true
				var green: float = main.nature._facts(main.island.cell_of(p))[1]
				if r == mid or rng.randf() < 0.30 + 0.25 * green: herd("fernback", p, 0.0, 700.0, rng.randi_range(2, 5), least_f)
				if rng.randf() < 0.30: herd("duskrunner", p, 0.0, 700.0, 1 if rng.randf() < 0.6 else 2, least_d)

## A few of a kind together
func herd(kind: String, at: Vector2, least: float, most: float, n: int, clear := 200.0) -> void:
	for tries in 12:
		var p: Vector2 = main.island.land_near(rng, at, least, most)
		if p == Vector2.INF: return
		if main.players().any(func(a: Actor) -> bool: return a.position.distance_to(p) < clear): continue
		for i in n:
			var q: Vector2 = main.island.land_near(rng, p, 0.0, 130.0)
			if q == Vector2.INF: q = p
			var a := born(kind, q, rng.randf_range(1.0, 7.0))
			a.mind.female = i % 2 == 0
		return

func born(kind: String, at: Vector2, age: float) -> Actor:
	var a: Actor = main.add_actor(next_id, kind, at)
	next_id -= 1
	a.mind = fresh_mind(rng.randf_range(55.0, 95.0))
	a.mind.age = age
	a.mind.female = rng.randf() < 0.5
	a.mind.water = rng.randf_range(55.0, 95.0)
	a.mind.rest = rng.randf_range(55.0, 95.0)
	_size(a)
	a.hp = Actor.FULL[kind] * a.size
	return a

func _size(a: Actor) -> void:
	a.size = lerpf(0.42, 1.0, clampf(a.mind.age / GROWN, 0.0, 1.0))
	if not a.dead: a.meat = maxi(1, roundi((4.0 if a.kind == "fernback" else 2.0) * a.size))

func fresh_mind(food: float) -> Dictionary:
	return {"way": Vector2.ZERO, "for": 0.0, "panic": 0.0, "bite": 0.0, "prey": 0, "food": clampf(food, 0.0, 100.0), "water": 80.0, "rest": 80.0, "wind": 100.0, "winded": false,
		"sleep": false, "age": 4.0, "span": rng.randf_range(10.0, 16.0), "female": false, "young": 0.0, "wait": rng.randf_range(0.0, 0.8), "goal": Vector2.INF, "look": 0.0, "quit": 0.0, "lag": 0.0, "care": 0}

const KEEP := ["food", "water", "rest", "wind", "sleep", "age", "span", "female", "young", "wait"]
func pack(a: Actor) -> Array:
	return [a.kind, a.position, a.hp, a.dead, a.meat, a.back, KEEP.map(func(k: String) -> Variant: return a.mind[k])]

## An animal from a saved island. Before version 0.6 the last number was how long it stayed fed.
func put_back(b: Array) -> Actor:
	var a: Actor = main.add_actor(next_id, b[0], b[1])
	next_id -= 1
	a.mind = fresh_mind(80.0)
	if b[6] is Array:
		for i in KEEP.size(): a.mind[KEEP[i]] = b[6][i]
	_size(a)
	a.hp = b[2]
	a.dead = b[3]
	a.meat = b[4]
	a.back = b[5]
	if a.dead: a.fall = 1.0
	return a

func gone(a: Actor) -> void:
	main.drop_actor(a.id)

func count(kind: String, at: Vector2, reach := NEAR) -> int:
	var n := 0
	for a: Actor in main.actors.values():
		if a.kind == kind and not a.dead and a.position.distance_to(at) < reach: n += 1
	return n

func _watch_borders() -> void:
	var people: Array = main.players()
	for a: Actor in main.actors.values():
		if a.kind == "player" or people.any(func(p: Actor) -> bool: return p.position.distance_to(a.position) < GONE): continue
		if not a.dead: away.append(pack(a))
		gone(a)
	if away.size() > 600: away = away.slice(away.size() - 600)
	for i in range(away.size() - 1, -1, -1):
		var b: Array = away[i]
		if not people.any(func(p: Actor) -> bool: return p.position.distance_to(b[1]) < NEAR): continue
		away.remove_at(i)
		var a := put_back(b)      # they looked after themselves meanwhile
		for k: String in ["food", "water", "rest"]: a.mind[k] = rng.randf_range(50.0, 90.0)
	_populate(700.0, 1000.0)
	for k: String in coming:
		var lacking: Array = people.filter(func(p: Actor) -> bool: return count(k, p.position) < (5 if k == "fernback" else 1))
		if not lacking.is_empty():
			coming[k] -= 3.0
			if coming[k] <= 0.0:
				coming[k] = 200.0 if k == "fernback" else 700.0
				herd(k, lacking.pick_random().position, 1400.0, 2300.0, 3 if k == "fernback" else 2, 1100.0)
		else: coming[k] = maxf(coming[k], 150.0 if k == "fernback" else 600.0)

# ------------------------------------------------------------ harm
func hurt(a: Actor, n: float, by: Actor) -> void:
	a.hp -= n
	main.tell_all("hurt", [a.id, a.position, roundi(n)])
	a.mind.sleep = false
	a.mind.panic = 7.0 if a.kind == "fernback" or a.hp < 18.0 else 0.0
	if a.kind == "duskrunner": a.mind.prey = by.id
	if a.hp <= 0.0: die(a, "killed by " + by.kind)

func die(a: Actor, why: String) -> void:
	a.hp = 0.0
	a.dead = true
	a.moving = false
	a.doing = 0
	a.back = 240.0
	count_deaths[a.kind + " " + why] = count_deaths.get(a.kind + " " + why, 0) + 1

# ------------------------------------------------------------ living
func step(dt: float) -> void:
	refill -= dt
	if refill <= 0.0:
		refill = 3.0
		_watch_borders()
	var people: Array = main.players()
	for a: Actor in main.actors.values():
		if a.kind == "player": continue
		if a.dead:
			a.back -= dt
			if a.back <= 0.0:      # what is left goes back into the soil
				main.nature.feed(a.position, 0.12 * a.meat)
				gone(a)
			continue
		# those nobody can see think less often
		a.mind.lag += dt
		if a.mind.lag < 0.2 and not people.any(func(p: Actor) -> bool: return p.position.distance_to(a.position) < 1100.0): continue
		var t: float = minf(a.mind.lag, 0.4)
		a.mind.lag = 0.0
		if not _needs(a, t): continue
		if a.kind == "fernback": _fernback(a, t)
		else: _duskrunner(a, t)

## Hunger, thirst, tiredness, age. Returns false when it died of it.
func _needs(a: Actor, dt: float) -> bool:
	var m: Dictionary = a.mind
	var use: Dictionary = USES[a.kind]
	var slow := 0.45 if m.sleep else 1.0
	var hard := 1.8 if a.speed.length() > Actor.RUNS[a.kind][0] else 1.0
	m.food = maxf(0.0, m.food - use.food * slow * hard * dt)
	m.water = maxf(0.0, m.water - use.water * slow * hard * dt)
	m.rest = minf(100.0, m.rest + 0.36 * dt) if m.sleep else maxf(0.0, m.rest - use.rest * dt)
	if hard > 1.0: m.wind = maxf(0.0, m.wind - use.run * dt)
	else: m.wind = minf(100.0, m.wind + (7.0 if a.speed.length() < 5.0 else 4.5) * dt)
	if m.wind <= 0.0: m.winded = true
	elif m.wind > 45.0: m.winded = false
	m.panic = maxf(0.0, m.panic - dt)
	m.quit = maxf(0.0, m.quit - dt)
	m.age += dt / DAY
	m.wait = maxf(0.0, m.wait - dt / DAY)
	_size(a)
	var full: float = Actor.FULL[a.kind] * a.size
	if m.food <= 0.0 or m.water <= 0.0: a.hp -= dt * 0.16
	elif m.food > 30.0 and m.water > 30.0: a.hp = minf(full, a.hp + dt * (0.25 if m.sleep else 0.10))
	if a.hp <= 0.0:
		die(a, "starved" if m.food <= 0.0 else "died of thirst")
		return false
	if m.age > m.span:
		die(a, "died of old age")
		return false
	if m.young > 0.0:      # expecting
		m.young -= dt / DAY
		if m.young <= 0.0: _birth(a)
	return true

func _birth(a: Actor) -> void:
	a.mind.wait = 1.3 if a.kind == "fernback" else 2.8
	for i in 1 + int(rng.randf() < (0.45 if a.kind == "fernback" else 0.25)):
		var c := born(a.kind, main.island.slide(a.position, Vector2(18 - 36 * i, 14)), 0.0)
		c.mind.care = a.id
		c.mind.food = 80.0
		c.mind.water = 80.0
		count_births += 1
	a.mind.food = maxf(5.0, a.mind.food - 18.0)

## A well-fed grown female with a male around will have young
func _mate(a: Actor) -> void:
	var m: Dictionary = a.mind
	if not m.female or m.young > 0.0 or m.wait > 0.0 or m.age < GROWN or m.food < 55.0 or m.water < 40.0 or m.age > m.span * 0.85: return
	if rng.randf() > 0.02: return
	if main.players().any(func(p: Actor) -> bool: return count(a.kind, p.position) >= MOST[a.kind]): return
	for b: Actor in main.actors.values():
		if b.kind == a.kind and not b.dead and not b.mind.female and b.mind.age >= GROWN and b.mind.food > 40.0 and b.position.distance_to(a.position) < 700.0:
			m.young = 0.5 if a.kind == "fernback" else 0.8
			return

func closest(a: Actor, kind: String, reach: float) -> Actor:
	var best: Actor = null
	for b: Actor in main.actors.values():
		if b.kind != kind or b.dead or b == a: continue
		var d := b.position.distance_to(a.position)
		if d < reach:
			reach = d
			best = b
	return best

func fire_near(p: Vector2, reach: float) -> Vector2:
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and f.position.distance_to(p) < reach: return f.position
	return Vector2.INF

func _run(a: Actor, way: Vector2, fast: float, dt: float) -> void:
	a.doing = 0
	a.mind.sleep = false
	_go(a, way, fast * (0.5 if a.mind.winded else 1.0) * lerpf(0.80, 1.0, a.size), dt)

func _fernback(a: Actor, dt: float) -> void:
	var m: Dictionary = a.mind
	var alert := 0.55 if m.sleep else 1.0
	var threat := closest(a, "duskrunner", 170.0 * alert)
	if threat and threat.mind.sleep: threat = null
	if threat == null: threat = closest(a, "player", 260.0 if m.panic > 0.0 else 62.0 * alert)
	if threat:
		_run(a, a.position - threat.position, 78.0, dt)
		return
	_mate(a)
	if _tired(a, main.dark() > 0.5): _sleep(a, dt)
	elif m.water < 35.0 or m.water < 85.0 and a.doing == 1 and main.island.can_drink(a.position): _drink(a, dt)
	elif m.food < 62.0 or m.food < 95.0 and a.doing == 1: _graze(a, dt)
	else: _wander(a, 17.0, dt)

func _duskrunner(a: Actor, dt: float) -> void:
	var m: Dictionary = a.mind
	m.bite -= dt
	var fire := fire_near(a.position, FIRE_FEAR)
	if fire != Vector2.INF:
		m.prey = 0
		_run(a, a.position - fire, 80.0, dt)
		return
	if m.panic > 0.0:
		var by := closest(a, "player", 500.0)
		if by:
			_run(a, a.position - by.position, 92.0, dt)
			return
	# they see best in the dark, and look harder when they are hungry
	var sight := lerpf(190.0, 380.0, main.dark()) * (1.0 if m.food < 70.0 else 0.4) * (0.35 if m.sleep else 1.0)
	var prey: Actor = main.actors.get(m.prey)
	if prey == null or prey.dead or prey.position.distance_to(a.position) > maxf(sight, 190.0) * 1.7: prey = closest(a, "player", sight)
	var left: Actor = _remains(a) if m.food < 70.0 or a.doing == 1 and m.food < 96.0 else null
	if prey == null and left == null and m.food < 42.0: prey = closest(a, "fernback", 900.0)
	if prey and fire_near(prey.position, FIRE_FEAR) != Vector2.INF: prey = null
	# out of breath: somebody who keeps going gets away
	if prey and m.winded and prey.position.distance_to(a.position) > 60.0: m.quit = 7.0
	if m.quit > 0.0 and prey and prey.position.distance_to(a.position) > 60.0: prey = null
	if prey:
		m.prey = prey.id
		_hunt(a, prey, dt)
		return
	m.prey = 0
	_mate(a)
	if left: _eat(a, left, dt)
	elif m.water < 35.0 or m.water < 85.0 and a.doing == 1 and main.island.can_drink(a.position): _drink(a, dt)
	elif _tired(a, main.dark() < 0.3): _sleep(a, dt)
	else: _wander(a, 27.0, dt)

func _hunt(a: Actor, prey: Actor, dt: float) -> void:
	a.doing = 0
	a.mind.sleep = false
	var d := prey.position - a.position
	a.face(d)
	if d.length() > 34.0:
		# it creeps closer to animals before it sprints
		if prey.kind == "fernback" and d.length() > 230.0: _go(a, d, 34.0, dt)
		else: _run(a, d, 88.0, dt)
		return
	_rest(a, dt)
	if a.mind.bite > 0.0: return
	a.mind.bite = 1.4
	main.tell_all("swing", a.id)
	if prey.kind == "player": main.harm(prey, 12.0 * a.size)
	else: hurt(prey, 15.0 * a.size, a)

func _remains(a: Actor) -> Actor:
	var best: Actor = null
	var reach := 600.0
	for b: Actor in main.actors.values():
		if b.kind == "player" or not b.dead or b.meat <= 0: continue
		var d := b.position.distance_to(a.position)
		if d < reach and fire_near(b.position, FIRE_FEAR) == Vector2.INF:
			reach = d
			best = b
	return best

func _eat(a: Actor, b: Actor, dt: float) -> void:
	a.mind.sleep = false
	if b.position.distance_to(a.position) > 34.0:
		a.doing = 0
		_go(a, b.position - a.position, 34.0, dt)
		return
	_rest(a, dt)
	a.face(b.position - a.position)
	a.doing = 1
	a.mind.look -= dt
	if a.mind.look > 0.0: return
	a.mind.look = 6.0
	a.mind.food = minf(100.0, a.mind.food + MEAT_FOOD)
	b.meat -= 1
	if b.meat <= 0: b.back = minf(b.back, 6.0)

func _tired(a: Actor, bedtime: bool) -> bool:
	if a.mind.water < 12.0 or a.mind.food < 12.0: return false
	if a.mind.sleep: return a.mind.rest < (99.0 if bedtime else 70.0)
	return a.mind.rest < (72.0 if bedtime else 16.0)

func _sleep(a: Actor, dt: float) -> void:
	_rest(a, dt)
	if a.speed.length() < 1.0:
		a.mind.sleep = true
		a.doing = 2

## Walks to the closest place to drink, and drinks
func _drink(a: Actor, dt: float) -> void:
	var m: Dictionary = a.mind
	m.sleep = false
	if main.island.can_drink(a.position):
		_rest(a, dt)
		a.doing = 1
		m.water = minf(100.0, m.water + 11.0 * dt)
		m.goal = Vector2.INF
		return
	a.doing = 0
	m.look -= dt
	if m.look <= 0.0 or m.goal == Vector2.INF or not main.island.can_drink(m.goal):
		m.look = 12.0
		m.goal = _water(a.position)
	if m.goal == Vector2.INF: _wander(a, 24.0, dt)
	else: _go(a, m.goal - a.position, 30.0 if a.kind == "fernback" else 36.0, dt, 9.0)

func _water(p: Vector2) -> Vector2:
	var turned := rng.randf() * TAU
	for r in range(1, 26):
		for k in 14:
			var q := p + Vector2.from_angle(turned + k * TAU / 14.0) * r * 90.0
			if main.island.can_drink(q) and main.island.walkable(q): return q
	return Vector2.INF

## Goes where the grass is good and eats it. Bushes will do as well.
func _graze(a: Actor, dt: float) -> void:
	var m: Dictionary = a.mind
	m.sleep = false
	m.look -= dt
	var here: float = main.nature.at(a.position)[2]
	if a.doing == 1 and here > 0.08 or here > 0.30:
		_rest(a, dt)
		a.doing = 1
		var got: float = main.nature.graze(a.position, 0.022 * dt * a.size)
		m.food = minf(100.0, m.food + got * GRASS_FOOD / a.size)
		if m.look <= 0.0:      # a step further now and then, and some of it comes back out
			m.look = rng.randf_range(5.0, 10.0)
			main.nature.feed(a.position, 0.008)
		return
	a.doing = 0
	if m.look <= 0.0 or m.goal == Vector2.INF or a.position.distance_to(m.goal) < 26.0:
		m.look = 14.0
		m.goal = Vector2.INF
		var best := 0.10
		for i in 26:
			var q := a.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 520.0 if i < 18 else 1100.0)
			if not main.island.walkable(q): continue
			var good: float = main.nature.at(q)[2] - a.position.distance_to(q) * 0.0005
			if good > best:
				best = good
				m.goal = q
	if m.goal == Vector2.INF: _wander(a, 22.0, dt)
	else: _go(a, m.goal - a.position, 20.0, dt)

func _wander(a: Actor, fast: float, dt: float) -> void:
	var m: Dictionary = a.mind
	a.doing = 0
	m.sleep = false
	m["for"] -= dt
	if m["for"] <= 0.0:
		m["for"] = rng.randf_range(3.0, 9.0)
		m.way = Vector2.ZERO if rng.randf() < 0.45 else (a.ahead() if m.way == Vector2.ZERO else m.way).rotated(rng.randf_range(-1.6, 1.6))
		# young ones stay with their mother, and herds stay together
		var with: Actor = main.actors.get(m.care) if m.age < GROWN else null
		if with == null or with.dead: with = closest(a, a.kind, 1300.0)
		var far := with.position.distance_to(a.position) if with else 0.0
		if far > (90.0 if m.age < GROWN else 230.0 if a.kind == "fernback" else 600.0): m.way = (with.position - a.position).normalized()
	if m.way == Vector2.ZERO: _rest(a, dt)
	elif not _go(a, m.way, fast, dt): m["for"] = 0.0

## Comes to a stop
func _rest(a: Actor, dt: float) -> void:
	a.moving = false
	if a.speed.length() < 0.5: return
	a.position = main.island.slide(a.position, a.push(Vector2.ZERO, GRIP[a.kind] * 1.3, dt) * dt, 12.0)
	a.goal = a.position

## Heads for `way`, turning aside at water, in curves instead of corners. Returns false when it is stuck.
func _go(a: Actor, way: Vector2, fast: float, dt: float, feel := 30.0) -> bool:
	way = way.normalized() if way.length() > 0.01 else Vector2.RIGHT
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var w := way.rotated(turn)
		if not main.island.walkable(a.position + w * feel): continue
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
