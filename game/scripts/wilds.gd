class_name Wilds extends RefCounted
## The animals nobody is near. Each stays an individual in Animals.stored and lives on in coarse steps:
## it eats, drinks, ages, breeds, hunts, moves on and dies. Land gets its first inhabitants once. After that
## nothing is ever added except by birth, and herds only arrive somewhere because they left somewhere else.
## The land around people is filled first, then the rest of the world, a little in every frame, until every animal there is exists.
## A World4 is too large for that. There life spreads out as far as REACH from everybody, and whatever they leave far behind
## sleeps, animal by animal, until somebody comes back that way. Then it catches up with everything it missed.

const FAR := 5600.0            # land is peopled this far out, long before anybody can see it
const WAKE := 2150.0           # closer than this they are out in the open
const SQUARES := 24.0          # squares in the circle that `around` in Species is meant for
const PROVINCE := 17000.0      # one species for each way of living in an area of this size, larger for those that are rare
const STEP := 0.1              # longest step in days
const EVERY := 0.03            # days between looks at a region close to people
const SELDOM := 0.1            # and at one far from everybody
const EDGE := 215              # squares from the middle of the world to its edge
const BUDGET := 2500           # microseconds a frame for filling the world
const REACH := 240000.0        # how far around people a boundless world lives
const ASLEEP := 280000.0       # and where it falls asleep behind them
const FAR_STEP := 0.3          # days in one step further than BY from everybody
const BY := 60000.0
const SIDE := 6                # squares along a region

var animals: Animals
var main: Node2D
var rng: RandomNumberGenerator
var queue := []                # squares waiting for their first inhabitants
var turn := []                 # regions still to be looked at
var looked := {}
var wait := 0.0
var cursor := 0                # how far the whole world has been filled, in squares
var whole := false             # every animal in the world exists
var packed := {}               # region -> its animals as a save keeps them; those without have changed since
var places := {}               # region -> what lands it has
var close := {}                # regions near people
var next_uid := 1
var todo := []                 # boundless: regions waiting for life, the closest last
var filled := {}               # regions that have had it
var asleep := {}               # region -> [size, its animals, when it fell asleep]
var planned := []              # where people were when that was worked out
var born := 0
var moved := 0
var lost := {}                 # "kind why" -> how many died out there

func _init(a: Animals) -> void:
	animals = a
	main = a.main
	rng = a.rng

func now() -> float: return main.days + main.clock

static func province(slot: String) -> float: return PROVINCE * sqrt(14.0 / maxi(1, Species.ALL[slot].around))
static func resident(world: int, slot: String, at: Vector2) -> String:
	var kinds := Species.pool(slot)
	return slot if kinds.size() <= 1 else kinds[posmod(hash([world, Vector2i((at / province(slot)).floor()), slot]), kinds.size())]

# ------------------------------------------------------------ first inhabitants
## The closest land first, whoever it is close to
func look_ahead(at: Array) -> void:
	if Island.wide: plan(at)
	close.clear()
	for p: Vector2 in at:
		for x in range(-1, 2):
			for y in range(-1, 2): close[animals.region(p) + Vector2i(x, y)] = true
	var far := {}
	var n := int(FAR / Animals.SQUARE) + 1
	for p: Vector2 in at:
		var c := Vector2i((p / Animals.SQUARE).floor())
		for x in range(-n, n + 1):
			for y in range(-n, n + 1):
				var q := c + Vector2i(x, y)
				if known(q): continue
				var d := middle(q).distance_to(p)
				if d < FAR: far[q] = minf(d, far.get(q, INF))
	queue = far.keys()
	queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] > far[b])

static func middle(q: Vector2i) -> Vector2: return (Vector2(q) + Vector2(0.5, 0.5)) * Animals.SQUARE

func people(q: Vector2i) -> void:
	if known(q): return
	animals.visited[q] = true
	var mid := middle(q)
	var cave := World3.in_cave(mid)
	var place := Species.biome(main.island, mid)
	var food := food_at(mid)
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
	var more := {"age": age, "male": male, "herd": herd, "home": home, "bold": rng.randf_range(-0.2, 0.3), "wet": rng.randf_range(60.0, 95.0), "rest": rng.randf_range(50.0, 95.0), "uid": new_uid(), "mated": rng.randf_range(0.0, 2.5) * main.DAY}
	var e := [now(), [kind, p, Species.of(kind).hp, false, 0, 0.0, rng.randf_range(40.0, 120.0), more]]
	animals.stored.get_or_add(animals.region(p), []).append(e)
	packed.erase(animals.region(p))
	return e

func new_uid() -> int:
	next_uid += 1
	return next_uid - 1

# ------------------------------------------------------------ going on without anybody
func step(dt: float) -> void:
	if not queue.is_empty():
		var t0 := Time.get_ticks_usec()
		while not queue.is_empty() and Time.get_ticks_usec() - t0 < BUDGET: people(queue.pop_back())
		return
	if Island.wide: spread(BUDGET)
	elif not whole:
		fill(BUDGET)
		return
	wait -= dt
	if wait > 0.0: return
	wait = 0.03
	if turn.is_empty(): turn = animals.stored.keys()
	while not turn.is_empty():
		var r: Vector2i = turn.pop_back()
		if animals.stored.has(r) and now() - looked.get(r, -1.0) >= (EVERY if close.has(r) else SELDOM if not Island.wide or away(r) < BY else FAR_STEP):
			live(r)
			return

## Goes on filling the world for so many microseconds. An island from before this gets the rest of its animals the same way
func fill(budget: int) -> void:
	var t0 := Time.get_ticks_usec()
	var side := EDGE * 2
	while cursor < side * side:
		var q := Vector2i(cursor % side - EDGE, cursor / side - EDGE)
		cursor += 1
		if not animals.visited.has(q) and main.island.height(middle(q)) > -0.1: people(q)
		if cursor % 8 == 0 and Time.get_ticks_usec() - t0 > budget: return
	whole = true
	for q: Vector2i in animals.visited.keys(): if absi(q.x) <= EDGE and absi(q.y) <= EDGE: animals.visited.erase(q)      # all of them were: no need to remember

# ------------------------------------------------------------ a world without an end
static func centre(r: Vector2i) -> Vector2: return (Vector2(r) + Vector2(0.5, 0.5)) * Animals.REGION
static func region_of(q: Vector2i) -> Vector2i: return Vector2i((Vector2(q) / SIDE).floor())

func away(r: Vector2i) -> float:
	var best := INF
	var p := centre(r)
	for a: Vector2 in planned: best = minf(best, p.distance_to(a))
	return best

## Works out what should come to life, wake up or fall asleep, whenever somebody has got a good way further
func plan(at: Array) -> void:
	for r: Vector2i in close: if asleep.has(r): rouse(r)
	var up := at.filter(func(p: Vector2) -> bool: return p.x < Island.deep)
	if up.is_empty() or up.all(func(p: Vector2) -> bool: return planned.any(func(o: Vector2) -> bool: return o.distance_to(p) < Animals.REGION * 3.0)): return
	planned = up
	var far := {}
	var n := int(REACH / Animals.REGION) + 1
	for p: Vector2 in up:
		var c := animals.region(p)
		for x in range(-n, n + 1):
			for y in range(-n, n + 1):
				if x * x + y * y > n * n: continue
				var r := c + Vector2i(x, y)
				if filled.has(r) and not asleep.has(r): continue
				far[r] = mini(x * x + y * y, far.get(r, 1 << 30))
	todo = far.keys()
	todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a] > far[b])
	for r: Vector2i in animals.stored.keys(): if centre(r).x < Island.deep and away(r) > ASLEEP: rest(r)

func spread(budget: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not todo.is_empty() and Time.get_ticks_usec() - t0 < budget:
		var r: Vector2i = todo.back()
		if asleep.has(r): rouse(r)
		if filled.has(r) or begin(r, t0 + budget): todo.pop_back()
	whole = todo.is_empty()

## Peoples a region. False if it ran out of time: the squares that are done are remembered
func begin(r: Vector2i, until := 1 << 60) -> bool:
	for x in SIDE:
		for y in SIDE:
			var q := r * SIDE + Vector2i(x, y)
			if animals.visited.has(q): continue
			if main.island.height(middle(q)) > -0.1: people(q)
			else: animals.visited[q] = true
			if Time.get_ticks_usec() > until: return false
	for x in SIDE: for y in SIDE: animals.visited.erase(r * SIDE + Vector2i(x, y))
	filled[r] = true
	return true

func rest(r: Vector2i) -> void:
	if animals.stored[r].is_empty():
		animals.stored.erase(r)
		return
	if not packed.has(r): pack(r)
	asleep[r] = [packed[r][0], packed[r][1], looked.get(r, now())]
	for d: Dictionary in [animals.stored, packed, looked, places]: d.erase(r)

func rouse(r: Vector2i) -> void:
	var a: Array = asleep[r]
	asleep.erase(r)
	var list: Array = bytes_to_var(a[1].decompress(a[0], FileAccess.COMPRESSION_ZSTD))
	list.append_array(animals.stored.get(r, []))      # some may have walked in meanwhile
	animals.stored[r] = list
	packed.erase(r)
	looked[r] = a[2]
	while close.has(r) and now() - looked[r] > EVERY: live(r)

func known(q: Vector2i) -> bool:
	if Island.wide: return animals.visited.has(q) or filled.has(region_of(q))
	return animals.visited.has(q) or whole and q.x >= -EDGE and q.y >= -EDGE and q.x < EDGE and q.y < EDGE

## What there is to eat. Far from everybody nothing is known about single plants, only how wet the land is
func food_at(p: Vector2) -> float:
	if close.has(animals.region(p)): return main.mod.nature.plenty(p)
	return clampf(lerpf(0.12, 0.8, smoothstep(0.05, 0.6, main.mod.sky.reserve)) * 1.3, 0.0, 1.0)

func save() -> Dictionary:
	var all := {}
	for r: Vector2i in animals.stored:
		if animals.stored[r].is_empty(): continue
		if not packed.has(r): pack(r)
		all[r] = packed[r]
	var d := {"packed": all, "looked": looked, "cursor": cursor, "whole": whole, "uid": next_uid}
	if Island.wide: d.merge({"filled": filled.keys(), "asleep": asleep})
	return d

func pack(r: Vector2i) -> void:
	var b := var_to_bytes(animals.stored[r])
	packed[r] = [b.size(), b.compress(FileAccess.COMPRESSION_ZSTD)]

func load_from(d: Dictionary) -> void:
	looked = d.get("looked", {})
	cursor = d.get("cursor", 0)
	whole = d.get("whole", false)
	next_uid = d.get("uid", 1)
	packed = d.get("packed", {})
	asleep = d.get("asleep", {})
	# Up to 0.9 a region looked at twice in a row lost its clock and stood still. Those go on from now.
	for r: Vector2i in looked: if not is_finite(looked[r]): looked[r] = now()
	for r: Vector2i in asleep: if not is_finite(asleep[r][2]): asleep[r][2] = now()
	for r: Vector2i in d.get("filled", []): filled[r] = true
	for r: Vector2i in packed: animals.stored[r] = bytes_to_var(packed[r][1].decompress(packed[r][0], FileAccess.COMPRESSION_ZSTD))

## Lets a region catch up with the present
func live(r: Vector2i) -> void:
	var gone: float = clampf(now() - looked.get(r, now()), 0.0, 40.0)
	looked[r] = now()
	if gone <= 0.0: return
	var n := maxi(1, ceili(gone / (STEP if not Island.wide or away(r) < BY else FAR_STEP) - 0.01))
	var now_ := mini(n, 6) if Island.wide else n      # whoever slept for long catches up bit by bit
	looked[r] -= gone * (n - now_) / n
	for i in now_:
		if animals.stored.get(r, []).is_empty(): break
		_day(r, gone / n)
	pack(r)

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
	for x in 6: for y in 6: if known(corner + Vector2i(x, y)): land += 1.0 / SQUARES
	land = maxf(land, 0.25)
	var food := food_at(mid)
	var reserve: float = main.mod.sky.reserve
	var many := {}      # way of living -> how many, those in the open included
	for e: Array in list: if not e[1][3]: many[Species.base(e[1][0])] = many.get(Species.base(e[1][0]), 0) + 1
	for a: Actor in main.actors.values():
		if a.kind != "player" and not a.dead and animals.region(a.position) == r: many[Species.base(a.kind)] = many.get(Species.base(a.kind), 0) + 1
	var mouths := 0.0
	var room := 0.0
	for k: String in Species.ORDER:
		if Species.ALL[k].eats != "plants" or Species.ALL[k].around == 0: continue
		mouths += float(many.get(k, 0)) / Species.ALL[k].around / land
		room += suits(k, r)
	var crowd := mouths / maxf(1.0, room)
	var herds := {}
	var alone := {}      # herds that found no mate: they go looking where their own kind lives
	for e: Array in list.duplicate():
		var b: Array = e[1]
		var m: Dictionary = b[7]
		e[0] = now()
		if b[3]:      # a carcass lies where it fell until it has rotted. Weapons stuck in it are left behind
			b[5] -= d * main.DAY
			if b[5] <= 0.0 and m.get("embedded", {}).is_empty() and m.get("shafts", []).is_empty(): list.erase(e)
			else: b[5] = maxf(1.0, b[5])
			continue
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
		elif s.eats == "plants":      # each kind has plants of its own and shares the rest. Below 1 there is not enough for all of them
			var own: float = many.get(Species.base(b[0]), 1) / room_for(b[0], r, land)
			var plants := food * 1.6 / maxf(0.1, 0.8 * own + 0.12 * crowd)
			b[6] = minf(120.0, b[6] + 120.0 * d) if plants >= 1.0 else maxf(-125.0, b[6] - 220.0 * d * (1.0 - plants))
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
		if not m.get("male", false) and age > Species.GROWN and b[6] > 40.0 and m.wet > 40.0 and m.mated <= 0.0 and s.has("young") and many.get(base, 0) < room_for(b[0], r, land):
			var spring: bool = main.mod.sky.season == Weather.SPRING
			if rng.randf() < chance((5.0 if spring else 2.4) * minf(1.0, reserve * 3.0), d):
				if not mate(b[0], b[1]):
					alone[[b[0], m.get("herd", 0)]] = true
					herds.get_or_add([b[0], m.get("herd", 0)], []).append(e)
					continue
				m["mated"] = main.DAY * (1.0 if s.eats == "plants" else 2.4)
				b[6] -= 40.0
				for i in rng.randi_range(1, s.young):
					var child := add(b[0], b[1], 0.02, rng.randf() < 0.5, m.get("herd", 0), m.get("home", b[1]))
					child[1][7]["mum"] = m.get("uid", 0)
					many[base] = many.get(base, 0) + 1
					born += 1
		var h: Array = herds.get_or_add([b[0], m.get("herd", 0)], [])
		h.append(e)
	for h: Array in herds:
		var worst := 100.0
		for e: Array in herds[h]: if e in list: worst = minf(worst, minf(e[1][6], (e[1][7].wet - 45.0) * 2.0))
		var s := Species.of(h[0])
		var full: bool = many.get(Species.base(h[0]), 0) > room_for(h[0], r, land)
		if rng.randf() < chance(2.5 if worst < -10.0 or alone.has(h) else 0.8 if full else 0.06, d): _move(h[0], herds[h].filter(func(e: Array) -> bool: return e in list), worst < -10.0, alone.has(h))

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
	if rng.randf() > chance(3.2 * there * there / (there * there + 100.0 * land * land), d): return
	var prey := list.filter(func(o: Array) -> bool: return not o[1][3] and Species.base(o[1][0]) in s.hunts and o[1][7].get("tame", {}).is_empty() and Species.of(o[1][0]).mass < s.mass * 6.0)
	if prey.is_empty(): return
	var p: Array = prey[rng.randi() % prey.size()]
	var q: Array = prey[rng.randi() % prey.size()]      # they learn to hunt what is common and pass over what is rare
	if many.get(Species.base(q[1][0]), 0) > many.get(Species.base(p[1][0]), 0): p = q
	for i in 2:      # the young, the old and the weak are caught first
		var o: Array = prey[rng.randi() % prey.size()]
		if many.get(Species.base(o[1][0]), 0) < many.get(Species.base(p[1][0]), 0): continue
		if absf(o[1][7].get("age", 5.0) - 6.0) > absf(p[1][7].get("age", 5.0) - 6.0): p = o
	var base := Species.base(p[1][0])
	many[base] = many.get(base, 1) - 1
	var meal: float = 170.0 * clampf(Species.of(p[1][0]).mass / s.mass, 0.25, 3.0) * lerpf(0.4, 1.0, clampf(p[1][7].get("age", 5.0) / Species.GROWN, 0.0, 1.0))
	_dies(p, "eaten", list)
	var pack := list.filter(func(o: Array) -> bool: return not o[1][3] and o[1][0] == b[0] and o[1][7].get("herd", 0) == b[7].get("herd", 0))
	for o: Array in pack: o[1][6] = minf(170.0, o[1][6] + meal / pack.size())

## Is there a grown male of its kind within reach? Loners go a long way to find one another
func mate(kind: String, at: Vector2) -> bool:
	for a: Actor in main.actors.values():
		if a.kind == kind and not a.dead and a.mind.get("male", false) and a.mind.age > Species.GROWN and a.mind.tame.is_empty() and a.position.distance_to(at) < Animals.REGION: return true
	var r := animals.region(at)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for e: Array in animals.stored.get(r + Vector2i(x, y), []):
				if e[1][0] == kind and not e[1][3] and e[1][7].get("male", false) and e[1][7].get("age", 5.0) > Species.GROWN and e[1][7].get("tame", {}).is_empty(): return true
	return false

## A herd walks to other land. It never steps out of thin air: near people it comes in from beyond their sight
func _move(kind: String, herd: Array, driven: bool, lonely := false) -> void:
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
		var there := from + way * rng.randf_range(2600.0, 5200.0)
		if s.temper != "ambush" and main.island.height(there) < 0.05: continue      # the sea
		var p := animals.spot(kind, there, 0.0, 600.0)
		if p == Vector2.INF or not known(Vector2i((p / Animals.SQUARE).floor())): continue      # beyond, others live already
		var v: float = (1.0 if s.temper == "ambush" else Species.likes(kind, Species.biome(main.island, p))) * (1.0 if not driven else _prey(s, p) if hunts else food_at(p)) + (2.0 if lonely and mate(kind, p) else 0.0) + south * way.y * 0.3 + rng.randf() * 0.2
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
		packed.erase(animals.region(e[1][1]))
		animals.stored[animals.region(e[1][1])].erase(e)
		e[1][1] = o if fits(kind, o) else to
		e[1][7]["home"] = best
		if driven: e[1][7]["wet"] = maxf(e[1][7].get("wet", 90.0), 40.0)      # they passed some last water on the way
		packed.erase(animals.region(e[1][1]))
		animals.stored.get_or_add(animals.region(e[1][1]), []).append(e)
	moved += 1

## The lands of a region, seen at sixteen places
func lands(r: Vector2i) -> Array:
	if not places.has(r):
		var l := []
		for x in 4:
			for y in 4: l.append(Species.biome(main.island, (Vector2(r) + Vector2(x + 0.5, y + 0.5) / 4.0) * Animals.REGION))
		places[r] = l
	return places[r]

## How well a kind likes a region, 0 to 1
func suits(kind: String, r: Vector2i) -> float:
	if Species.of(kind).temper == "ambush": return 1.0
	var n := 0.0
	for b: String in lands(r): if b != "sea": n += Species.likes(kind, b)
	return n / 16.0

## How many of a kind fit there: many where it likes the land, a single herd where it does not
func room_for(kind: String, r: Vector2i, land: float) -> float:
	var s := Species.of(kind)
	return s.around * land * 1.5 * suits(kind, r) + s.group[1]

## How much there is to hunt around a place, 0 to 1
func _prey(s: Dictionary, p: Vector2) -> float:
	var n := 0
	for e: Array in animals.stored.get(animals.region(p), []): if Species.base(e[1][0]) in s.hunts: n += 1
	return n / (n + 8.0)

## Everything alive out there, as kind -> how many
func census() -> Dictionary:
	var n := {}
	for l: Array in animals.stored.values():
		for e: Array in l: if not e[1][3]: n[Species.base(e[1][0])] = n.get(Species.base(e[1][0]), 0) + 1
	return n
