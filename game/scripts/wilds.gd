class_name Wilds extends RefCounted
## The animals nobody is near. Each stays an individual in Animals.stored and lives on in coarse steps:
## it eats, drinks, ages, breeds, hunts, moves on and dies. Land gets its first inhabitants once. After that
## nothing is ever added except by birth, and herds only arrive somewhere because they left somewhere else.

const FAR := 5600.0            # land is peopled this far out, long before anybody can see it
const WAKE := 2150.0           # closer than this they are out in the open
const SQUARES := 24.0          # squares in the circle that `around` in Species is meant for
const PROVINCE := 14400.0      # one species for each way of living in an area of this size
const STEP := 0.1              # longest step in days
const EVERY := 0.03            # days between looks at the same region

var animals: Animals
var main: Node2D
var rng: RandomNumberGenerator
var queue := []                # squares waiting for their first inhabitants
var turn := []                 # regions still to be looked at
var looked := {}
var wait := 0.0
var born := 0
var moved := 0
var lost := {}                 # "kind why" -> how many died out there

func _init(a: Animals) -> void:
	animals = a
	main = a.main
	rng = a.rng

func now() -> float: return main.days + main.clock

static func resident(world: int, slot: String, at: Vector2) -> String:
	var kinds := Species.pool(slot)
	return slot if kinds.size() <= 1 else kinds[posmod(hash([world, Vector2i((at / PROVINCE).floor()), slot]), kinds.size())]

# ------------------------------------------------------------ first inhabitants
## The closest land first, whoever it is close to
func look_ahead(at: Array) -> void:
	var far := {}
	var n := int(FAR / Animals.SQUARE) + 1
	for p: Vector2 in at:
		var c := Vector2i((p / Animals.SQUARE).floor())
		for x in range(-n, n + 1):
			for y in range(-n, n + 1):
				var q := c + Vector2i(x, y)
				if animals.visited.has(q): continue
				var d := middle(q).distance_to(p)
				if d < FAR: far[q] = minf(d, far.get(q, INF))
	queue = far.keys()
	queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] > far[b])

static func middle(q: Vector2i) -> Vector2: return (Vector2(q) + Vector2(0.5, 0.5)) * Animals.SQUARE

func people(q: Vector2i) -> void:
	if animals.visited.has(q): return
	animals.visited[q] = true
	var mid := middle(q)
	var cave := World3.in_cave(mid)
	var place := Species.biome(main.island, mid)
	var food: float = main.mod.nature.plenty(mid)
	for slot: String in Species.ORDER:
		var many: int = Species.ALL[slot].around
		if many == 0 or cave != (slot == "gloomfang"): continue
		var k := slot if cave else resident(main.world_seed, slot, mid)
		var s := Species.of(k)
		var fit := 1.0 if cave or s.temper == "ambush" else Species.likes(k, place)
		if s.has("hunts") or s.temper == "scavenge": fit *= lerpf(0.6, 1.0, minf(1.0, animals.danger()))
		if s.eats == "plants": fit *= lerpf(0.1, 1.0, food)
		var some: float = many * fit / SQUARES / ((s.group[0] + s.group[1]) * 0.5)
		while rng.randf() < some:
			some -= 1.0
			var p := animals.spot(k, mid, 1000.0, Animals.SQUARE, [q])
			if p != Vector2.INF: band(k, p, rng.randi_range(s.group[0], s.group[1]))

func band(kind: String, p: Vector2, n: int) -> void:
	var h := animals.next_herd
	animals.next_herd += 1
	var first := rng.randi() % 2
	for i in n:
		var q := p
		if i > 0:
			var o := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 60.0 + Species.of(kind).wide * 5.0)
			if fits(kind, o): q = o
		add(kind, q, rng.randf_range(2.2, 9.0) if i < 2 or rng.randf() < 0.7 else rng.randf_range(0.3, 1.8), (i + first) % 2 == 1, h, p)

func fits(kind: String, p: Vector2) -> bool:
	var s := Species.of(kind)
	return animals._water(p) if animals._diver(s) or s.temper == "ambush" else main.island.walkable(p) and not animals._water(p)

func add(kind: String, p: Vector2, age: float, male: bool, herd: int, home: Vector2) -> Array:
	var more := {"age": age, "male": male, "herd": herd, "home": home, "bold": rng.randf_range(-0.2, 0.3), "wet": rng.randf_range(60.0, 95.0), "rest": rng.randf_range(50.0, 95.0)}
	var e := [now(), [kind, p, Species.of(kind).hp, false, 0, 0.0, rng.randf_range(40.0, 120.0), more]]
	animals.stored.get_or_add(animals.region(p), []).append(e)
	return e

# ------------------------------------------------------------ going on without anybody
func step(dt: float) -> void:
	wait -= dt
	if wait > 0.0: return
	wait = 0.1
	if not queue.is_empty():
		people(queue.pop_back())
		return
	if turn.is_empty(): turn = animals.stored.keys()
	while not turn.is_empty():
		var r: Vector2i = turn.pop_back()
		if animals.stored.has(r) and now() - looked.get(r, -1.0) >= EVERY:
			live(r)
			return

## Lets a region catch up with the present
func live(r: Vector2i) -> void:
	var gone: float = clampf(now() - looked.get(r, now()), 0.0, 40.0)
	looked[r] = now()
	var n := ceili(gone / STEP)
	for i in n:
		if animals.stored.get(r, []).is_empty(): return
		_day(r, gone / n)

func _dies(e: Array, why: String, list: Array) -> void:
	list.erase(e)
	var k: String = e[1][0] + " " + why
	lost[k] = lost.get(k, 0) + 1

static func chance(rate: float, d: float) -> float: return 1.0 - exp(-rate * d)

func _day(r: Vector2i, d: float) -> void:
	var list: Array = animals.stored[r]
	var mid := (Vector2(r) + Vector2(0.5, 0.5)) * Animals.REGION
	var land := 0.0
	var corner := Vector2i((Vector2(r) * Animals.REGION / Animals.SQUARE).round())
	for x in 6: for y in 6: if animals.visited.has(corner + Vector2i(x, y)): land += 1.0 / SQUARES
	land = maxf(land, 0.25)
	var food: float = main.mod.nature.plenty(mid)
	var reserve: float = main.mod.sky.reserve
	var place := Species.biome(main.island, mid)
	var many := {}      # way of living -> how many, those in the open included
	for e: Array in list: many[Species.base(e[1][0])] = many.get(Species.base(e[1][0]), 0) + 1
	for a: Actor in main.actors.values():
		if a.kind != "player" and not a.dead and animals.region(a.position) == r: many[Species.base(a.kind)] = many.get(Species.base(a.kind), 0) + 1
	var mouths := 0.0
	var room := 0.0
	for k: String in Species.ORDER:
		if Species.ALL[k].eats != "plants" or Species.ALL[k].around == 0: continue
		mouths += float(many.get(k, 0)) / Species.ALL[k].around / land
		room += Species.likes(k, place)
	var plants := food * 2.0 * maxf(1.0, room) / maxf(0.1, mouths)      # below 1 there is not enough for all
	var herds := {}
	for e: Array in list.duplicate():
		var b: Array = e[1]
		var m: Dictionary = b[7]
		e[0] = now()
		var s := Species.of(b[0])
		var age: float = m.get("age", 5.0) + d
		m["age"] = age
		if not m.get("tame", {}).is_empty(): continue      # its people see to it
		if e not in list: continue      # eaten a moment ago
		if age > Species.OLD and rng.randf() < chance(1.8, d):
			_dies(e, "age", list)
			continue
		# food
		if s.has("hunts") and not s.hunts.is_empty() and s.eats == "meat": _hunt(e, list, many, land, d)
		elif s.eats == "plants": b[6] = minf(120.0, b[6] + 120.0 * d) if plants >= 1.0 else maxf(-125.0, b[6] - 220.0 * d * (1.0 - plants))
		else: b[6] = minf(100.0, b[6] + 90.0 * d) if food > 0.12 else b[6] - 90.0 * d      # carrion, insects and small things live off the rest
		m["wet"] = clampf(m.get("wet", 100.0) + (90.0 if reserve > 0.05 or s.temper == "ambush" else -45.0) * d, 0.0, 95.0)
		if b[6] <= -120.0 or m.wet <= 0.0:
			if rng.randf() < chance(3.0, d):
				_dies(e, "hunger" if b[6] <= -120.0 else "thirst", list)
				continue
		elif b[2] < s.hp: b[2] = minf(s.hp, b[2] + s.hp * 1.5 * d)
		# young
		m["mated"] = m.get("mated", 0.0) - d * main.DAY
		var base := Species.base(b[0])
		if not m.get("male", false) and age > Species.GROWN and b[6] > 40.0 and m.wet > 40.0 and m.mated <= 0.0 and s.has("young") and many.get(base, 0) < s.around * land * 1.5 + 2.0:
			var spring: bool = main.mod.sky.season == Weather.SPRING
			if rng.randf() < chance((4.0 if spring else 1.4) * minf(1.0, reserve * 3.0), d) and mate(b[0], b[1]):
				m["mated"] = main.DAY * (1.6 if s.eats == "plants" else 3.0)
				b[6] -= 40.0
				for i in rng.randi_range(1, s.young):
					add(b[0], b[1], 0.02, rng.randf() < 0.5, m.get("herd", 0), m.get("home", b[1]))
					many[base] = many.get(base, 0) + 1
					born += 1
		var h: Array = herds.get_or_add([b[0], m.get("herd", 0)], [])
		h.append(e)
	for h: Array in herds:
		var worst := 100.0
		for e: Array in herds[h]: if e in list: worst = minf(worst, minf(e[1][6], (e[1][7].wet - 45.0) * 2.0))
		var s := Species.of(h[0])
		var full: bool = many.get(Species.base(h[0]), 0) > s.around * land * 1.5
		if rng.randf() < chance(2.5 if worst < -10.0 else 0.8 if full else 0.06, d): _move(h[0], herds[h].filter(func(e: Array) -> bool: return e in list), worst < -10.0)

## A hunter finds prey more easily where there is more of it, and the pack shares the meal
func _hunt(e: Array, list: Array, many: Dictionary, land: float, d: float) -> void:
	var b: Array = e[1]
	var s := Species.of(b[0])
	b[6] = maxf(-125.0, b[6] - 60.0 * d)
	if s.get("diet", "") == "piscivore" or s.temper == "ambush":      # there are fish while there is water
		if main.mod.sky.reserve > 0.1: b[6] = minf(90.0, b[6] + 75.0 * d)
	if b[6] > 45.0: return
	var there := 0.0
	for k: String in s.hunts: there += many.get(k, 0)
	if rng.randf() > chance(3.2 * there / (there + 7.0 * land), d): return
	var prey := list.filter(func(o: Array) -> bool: return Species.base(o[1][0]) in s.hunts and o[1][7].get("tame", {}).is_empty() and Species.of(o[1][0]).mass < s.mass * 6.0)
	if prey.is_empty(): return
	var p: Array = prey[rng.randi() % prey.size()]
	for i in 2:      # the young, the old and the weak are caught first
		var o: Array = prey[rng.randi() % prey.size()]
		if absf(o[1][7].get("age", 5.0) - 6.0) > absf(p[1][7].get("age", 5.0) - 6.0): p = o
	var base := Species.base(p[1][0])
	many[base] = many.get(base, 1) - 1
	var meal: float = 170.0 * clampf(Species.of(p[1][0]).mass / s.mass, 0.25, 3.0) * lerpf(0.4, 1.0, clampf(p[1][7].get("age", 5.0) / Species.GROWN, 0.0, 1.0))
	_dies(p, "eaten", list)
	var pack := list.filter(func(o: Array) -> bool: return o[1][0] == b[0] and o[1][7].get("herd", 0) == b[7].get("herd", 0))
	for o: Array in pack: o[1][6] = minf(170.0, o[1][6] + meal / pack.size())

## Is there a grown male of its kind within reach? Loners go a long way to find one another
func mate(kind: String, at: Vector2) -> bool:
	for a: Actor in main.actors.values():
		if a.kind == kind and not a.dead and a.mind.get("male", false) and a.mind.age > Species.GROWN and a.mind.tame.is_empty() and a.position.distance_to(at) < Animals.REGION: return true
	var r := animals.region(at)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for e: Array in animals.stored.get(r + Vector2i(x, y), []):
				if e[1][0] == kind and e[1][7].get("male", false) and e[1][7].get("age", 5.0) > Species.GROWN and e[1][7].get("tame", {}).is_empty(): return true
	return false

## A herd walks to other land. It never steps out of thin air: near people it comes in from beyond their sight
func _move(kind: String, herd: Array, driven: bool) -> void:
	if herd.is_empty(): return
	var s := Species.of(kind)
	var from: Vector2 = herd[0][1][1]
	if World3.in_cave(from): return
	var south: float = {Weather.AUTUMN: 1.0, Weather.WINTER: 0.4, Weather.SPRING: -1.0}.get(main.mod.sky.season, 0.0) if s.get("roams", false) else 0.0
	var best := Vector2.INF
	var value := 0.3 if not driven else 0.1
	var hunts: bool = s.has("hunts") and not s.hunts.is_empty()
	var turned := rng.randf() * TAU
	for i in 6:
		var way := Vector2.from_angle(turned + i * TAU / 6.0)
		var p := animals.spot(kind, from + way * rng.randf_range(2600.0, 5200.0), 0.0, 600.0)
		if p == Vector2.INF or not animals.visited.has(Vector2i((p / Animals.SQUARE).floor())): continue      # beyond, others live already
		var v: float = (1.0 if s.temper == "ambush" else Species.likes(kind, Species.biome(main.island, p))) * (1.0 if not driven else _prey(s, p) if hunts else main.mod.nature.plenty(p)) + south * way.y * 0.3 + rng.randf() * 0.2
		if v > value:
			value = v
			best = p
	if best == Vector2.INF: return
	var to := best
	for who: Actor in main.players():
		if to.distance_to(who.position) < WAKE:
			var side := (from - who.position).normalized()
			for i in 8:
				to = who.position + side.rotated((i / 2 + 1) * (0.3 if i % 2 else -0.3) if i > 0 else 0.0) * (WAKE - 60.0)
				if fits(kind, to): break
			if not fits(kind, to): return
			break
	for e: Array in herd:
		var o: Vector2 = to + (e[1][1] - from).limit_length(260.0)
		animals.stored[animals.region(e[1][1])].erase(e)
		e[1][1] = o if fits(kind, o) else to
		e[1][7]["home"] = best
		if driven: e[1][7]["wet"] = maxf(e[1][7].get("wet", 90.0), 40.0)      # they passed some last water on the way
		animals.stored.get_or_add(animals.region(e[1][1]), []).append(e)
	moved += 1

## How much there is to hunt around a place, 0 to 1
func _prey(s: Dictionary, p: Vector2) -> float:
	var n := 0
	for e: Array in animals.stored.get(animals.region(p), []): if Species.base(e[1][0]) in s.hunts: n += 1
	return n / (n + 8.0)

## Everything alive out there, as kind -> how many
func census() -> Dictionary:
	var n := {}
	for l: Array in animals.stored.values():
		for e: Array in l: n[Species.base(e[1][0])] = n.get(Species.base(e[1][0]), 0) + 1
	return n
