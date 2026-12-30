class_name Animals extends RefCounted
## How the animals live and think. Only the host runs this. What each kind is like stands in Species.
## Every animal thinks a few times a second, in turns, and decides what it is doing (mind.do); moving goes on in between.

const AROUND := 2200.0
const GONE := 2350.0          # further out the ground is not loaded: from there on they live in Wilds
const FIRE_FEAR := 140.0
const REGION := 4800.0         # populations are remembered for squares of this size
const SQUARE := 800.0
const EATS := {"plants": 0.25, "meat": 0.15}      # how much `full` goes down a second; it runs from -120, starving, to 180
const GRASS_FOOD := 126.0      # what a cell full of grass is worth to an animal of 2
const Anatomy := preload("res://scripts/anatomy.gd")
const Assault := preload("res://scripts/assault.gd")
const UNEASY := 0.4
const COVER := ["bush", "tuft", "reed", "bamboo", "tree"]
const THINKERS := 14           # how many may think in one frame
const MIND := {"do": "idle", "inside": {}, "wary": 0.0, "way": Vector2.ZERO, "to": Vector2.INF, "for": 0.0, "wait": 0.0, "acc": 0.0, "pace": 0.0, "panic": 0.0, "bite": 0.0, "prey": 0, "full": 90.0, "wet": 100.0, "sleepy": 0.0,
	"impulse": Vector2.ZERO, "morale": 1.0, "shafts": [], "embedded": {}, "wounds": {}, "fracture": 0.0, "split": {},
	"chase": 0.0, "tired": 0.0, "age": 5.0, "male": false, "herd": 0, "home": Vector2.INF, "dialect": -1, "near": 0.0, "mad": 0.0, "bluffed": false, "limp": 0.0, "eyes": 3, "blood": 0.0, "stuck": 0.0, "poison": 0.0,
	"strike": {}, "heard": Vector2.INF, "heard_for": 0.0, "slot": 0.0, "scars": 0, "name": "", "known": {}, "bold": 0.0, "tame": {}, "mother": 0, "loot": {}, "arrows": {}, "look": 0.0, "fled": 0.0, "by": "", "carry": "", "trust": {}, "rest": 80.0, "wind": 100.0, "winded": false, "mated": 0.0, "uid": 0, "mum": 0, "v": 0.0, "dir": 0.0, "went": false, "peak": 0.0}
const KEPT := ["inside", "wet", "rest", "wind", "age", "male", "herd", "home", "dialect", "limp", "eyes", "blood", "scars", "name", "known", "bold", "tame", "loot", "arrows", "shafts", "embedded", "wounds", "fracture", "split", "carry", "trust", "mated", "uid", "mum"]      # what a save remembers of a mind

var main: Node2D
var calls: AnimalCalls
var rng := RandomNumberGenerator.new()
var next_id := -1
var refill := 3.0
var grid := {}                 # who is where, in squares of 600
var grid_wait := 0.0
var traps := []
var trap_wait := 0.0
var population := {}           # region -> {kind: 1 unhunted to 0 hunted hard}. How wary they are, not how many: that is counted
var wilds: Wilds               # those nobody is near
var stored := {}               # region -> animals nobody is near: [day, pack]. They live on in Wilds
var next_herd := 1
var visited := {}              # squares that had their first animals; afterwards their numbers follow from births and deaths
var hungers := {}              # square -> [when it was counted, how short of prey it is]
var births := 0
var deaths := {}
var thinking := 0
var fires := []                # burning ones: [where, how far they are feared]

func _init(m: Node2D) -> void:
	main = m
	calls = AnimalCalls.new(m)
	rng.randomize()
	wilds = Wilds.new(self)

# ------------------------------------------------------------ who lives where
func region(p: Vector2) -> Vector2i: return Vector2i((p / REGION).floor())
func people_of(kind: String, p: Vector2) -> float: return population.get(region(p), {}).get(Species.base(kind), 1.0)
func fewer(kind: String, p: Vector2, by: float) -> void:
	var r: Dictionary = population.get_or_add(region(p), {})
	kind = Species.base(kind)
	r[kind] = clampf(r.get(kind, 1.0) - by, 0.0, 1.0)

## 0: plenty to eat for a hunter here, 1: nothing left to hunt
func hunger_of(p: Vector2) -> float:
	var q := Vector2i((p / 1200.0).floor())
	var old: Array = hungers.get(q, [])
	if not old.is_empty() and absf(calls.time - old[0]) < 1.0: return old[1]
	var n := 0
	for a: Actor in main.actors.values():
		if a.kind != "player" and not a.dead and Species.of(a.kind).eats == "plants" and a.position.distance_squared_to(p) < AROUND * AROUND: n += 1
	if hungers.size() > 400: hungers.clear()
	hungers[q] = [calls.time, clampf(1.0 - n / 8.0, 0.0, 1.0)]
	return hungers[q][1]

func danger() -> float: return 0.0 if main.mod.rules.mode == "peaceful" else main.mod.rules.set_to.get("danger", 1.0)

func fill() -> void:
	for who: Actor in main.players(): settle(who.position, true)

## The first inhabitants of a new island, or whoever lives near a place
func settle(at: Vector2, first := false) -> void:
	for r: Vector2i in stored.keys():
		if stored[r].is_empty(): stored.erase(r)
		elif ((Vector2(r) + Vector2(0.5, 0.5)) * REGION).distance_to(at) < REGION * 1.3: _wake(r, at)
	if not first: return
	var from := Vector2i(((at - Vector2(AROUND, AROUND)) / SQUARE).floor())
	var to := Vector2i(((at + Vector2(AROUND, AROUND)) / SQUARE).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			if Wilds.middle(Vector2i(x, y)).distance_to(at) <= AROUND: visited[Vector2i(x, y)] = true
	var places := {}
	for o: Vector2 in [Vector2.ZERO, Vector2(900, 0), Vector2(-900, 0), Vector2(0, 900), Vector2(0, -900)]:
		var b := Species.biome(main.island, at + o)
		places[b] = places.get(b, 0.0) + (0.4 if o == Vector2.ZERO else 0.15)
	for k: String in Species.ORDER: _settle(k, at, places)

func resident(slot: String, at: Vector2) -> String: return Wilds.resident(main.world_seed, slot, at)

func _settle(slot: String, at: Vector2, places: Dictionary) -> void:
	if slot == "old_king": return      # the roaming individual has its own territory
	var cave := World3.in_cave(at)
	if cave and slot != "gloomfang": return
	var k := slot if cave else resident(slot, at)
	var s: Dictionary = Species.ALL[k]
	var capacity: int = Species.ALL[slot].around
	if capacity == 0: return
	var fit := 0.0
	for b: String in places: fit += places[b] * Species.likes(k, b)
	if cave: fit = 1.0
	if slot == "fernback": fit = maxf(fit, 0.75)
	if s.temper == "ambush": fit = 1.0      # spot() still requires open water
	if s.has("hunts") or s.temper == "scavenge": fit *= lerpf(0.6, 1.0, minf(1.0, danger()))
	var gentle: bool = s.temper == "flee" or slot == "longshade"
	if not gentle and main.days <= 1 and at.distance_to(main.island.start) < 2600.0 and slot != "duskrunner": fit *= 0.4
	if fit <= 0.0: return
	var want := roundi(capacity * fit)
	var there := count(k, at)
	if slot == "fernback":
		var starter := at.distance_to(main.island.start) < 2600.0
		for attempt in 6:
			if there >= want: break
			# Keep the first two grazing groups in sight of the starting beach.
			var nearby := starter and there < 8
			if not herd(slot if nearby else k, at, 260.0, mini(want - there, Species.of(k).group[1]), [], nearby): break
			there = count(k, at)
		return
	var missing := want - there
	if missing <= 0 or (missing < s.group[0] and want > s.group[0] and missing * 2 < want): return
	herd(k, at, 750.0 if s.temper == "hunt" else 520.0, clampi(missing, 1, maxi(s.group[1], 1)))

func count(kind: String, at: Vector2) -> int:
	var slot := Species.base(kind)
	var n := 0
	for a: Actor in main.actors.values():
		if a.kind != "player" and Species.base(a.kind) == slot and not a.dead and a.mind.get("tame", {}).is_empty() and a.position.distance_to(at) < AROUND: n += 1
	return n

## A place where this kind could live, or INF
func spot(kind: String, at: Vector2, least: float, most: float, squares := []) -> Vector2:
	var s := Species.of(kind)
	var diver := _diver(s)
	for i in 60:
		var p := at + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(least * least / (most * most), 1.0)) * most
		if not squares.is_empty():
			p = (Vector2(squares[rng.randi() % squares.size()]) + Vector2(rng.randf(), rng.randf())) * SQUARE
			if p.distance_squared_to(at) > most * most: continue
		if main.players().any(func(a: Actor) -> bool: return a.position.distance_to(p) < least): continue
		var g: int = main.island.ground(p)
		if diver:
			if g in [Island.POND, Island.RIVER, Island.SHALLOW]: return p
			continue
		if s.temper == "ambush":
			if g in [Island.POND, Island.RIVER, Island.SHALLOW] and main.island.can_drink(p): return p
			continue
		if not main.island.walkable(p) or g in [Island.SHALLOW, Island.RIVER, Island.DEEP, Island.POND]: continue
		if i < 40 and Species.likes(kind, Species.biome(main.island, p)) < 0.3: continue
		return p
	return Vector2.INF

func herd(kind: String, at: Vector2, away: float, n: int, squares := [], nearby := false) -> bool:
	var p := spot(kind, at, away, 680.0) if nearby else Vector2.INF
	if p == Vector2.INF: p = spot(kind, at, away, AROUND * 0.95, squares)
	if p == Vector2.INF: return false
	var h := next_herd
	next_herd += 1
	var gap: float = Species.of(kind).wide * 2.0 + 6.0
	var placed: Array[Vector2] = []
	var parent := 0
	for i in n:
		var q := p
		if i > 0:
			for t in 12:
				var o := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(gap, 60.0 + gap * 2.5)
				if _diver(Species.of(kind)):
					if not _water(o): continue
				elif not main.island.walkable(o) or _water(o): continue
				if placed.any(func(other: Vector2) -> bool: return other.distance_squared_to(o) < gap * gap): continue
				q = o
				break
			if q == p: continue
		placed.append(q)
		var a := make(kind, q, rng.randf_range(2.2, 9.0) if i < 2 or rng.randf() < 0.7 else rng.randf_range(0.3, 1.8))
		a.mind.herd = h
		a.mind.home = p
		a.mind.dialect = AnimalCalls.dialect(p)
		if n > 1: a.mind.male = i % 2 == 1
		if i == 0: parent = a.id
		if a.mind.age < Species.GROWN: a.mind.mother = parent
		ready(a)
	return true

func spawn(kind: String, at: Vector2, away: float) -> void: herd(kind, at, away, 1)

func make(kind: String, p: Vector2, age := 5.0) -> Actor:
	var a: Actor = main.add_actor(next_id, kind, p)
	# The host simulates these positions. Only guests interpolate snapshots.
	a.local = true
	next_id -= 1
	a.mind = fresh_mind(rng.randf_range(30.0, 160.0))
	a.mind.age = age
	a.mind.male = rng.randf() < 0.5
	a.mind.home = p
	a.mind.wait = rng.randf() * 0.5
	a.mind.bold = rng.randf_range(-0.2, 0.3)
	ready(a)
	return a

func fresh_mind(full: float) -> Dictionary:
	var m := MIND.duplicate(true)
	m.full = full
	return m

## Size, colour and what can be taken from it
func ready(a: Actor) -> void:
	var m := a.mind
	if m.dialect < 0: m.dialect = AnimalCalls.dialect(m.home if m.home != Vector2.INF else a.position)
	if m.loot.is_empty() and not a.dead: m.loot = Species.of(a.kind).loot.duplicate()
	a.meat = 0
	for k: String in m.loot: a.meat += m.loot[k]
	show(a, "size", snappedf(size_of(a), 0.05), 1.0)
	if m.uid == 0: m.uid = wilds.new_uid()      # who it is, for good. Its actor number changes
	show(a, "tone", posmod(m.uid, 5), 0)
	show(a, "name", m.name, "")
	show(a, "scars", m.scars, 0)
	show(a, "tame", m.tame.get("owner", ""), "")
	show(a, "shafts", m.shafts, [])
	show(a, "wounds", m.wounds, {})
	show(a, "fracture", m.fracture > 0.0, false)
	show(a, "split", m.split, {})
	show(a, "limp", snappedf(m.limp, 0.1) if not a.dead else 0.0, 0.0)
	if a.dead:
		show(a, "bare", bare(a), false)
		show(a, "opened", opened(a), 0.0)

## How much of a carcass has been taken: 0 whole, 1 only bones
func opened(a: Actor) -> float:
	var whole := 0
	var full: Dictionary = Species.of(a.kind).loot
	for k: String in full: whole += full[k] if a.mind.age >= Species.GROWN else maxi(1, roundi(full[k] * lerpf(0.3, 1.0, a.mind.age / Species.GROWN)))
	return snappedf(clampf(1.0 - float(a.meat) / maxi(1, whole), 0.0, 1.0), 0.02)

func size_of(a: Actor) -> float:
	return lerpf(0.36, 1.0, clampf(a.mind.age / Species.GROWN, 0.0, 1.0))

func show(a: Actor, what: String, v: Variant, none: Variant) -> void:
	if typeof(v) == typeof(none) and v == none:
		if a.traits.has(what): a.traits.erase(what)
	elif not a.traits.has(what) or a.traits[what] != v: a.traits[what] = v

## For saves: [kind, place, health, dead, meat, time left as a body, fed for, the rest of its mind]
func pack(a: Actor) -> Array:
	var more := {}
	for k: String in KEPT:
		var v: Variant = a.mind.get(k, MIND[k])
		if v != MIND[k]: more[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return [a.kind, a.position, a.hp, a.dead, a.meat, a.back, a.mind.get("full", 60.0), more]

func put_back(b: Array) -> void:
	if not Species.ALL.has(b[0]): return
	var a: Actor = main.add_actor(next_id, b[0], b[1])
	a.local = true
	next_id -= 1
	a.hp = b[2]
	a.dead = b[3]
	a.back = b[5]
	a.mind = fresh_mind(b[6])
	if b.size() > 7:
		a.mind.merge(b[7].duplicate(true), true)
		a.mind.tame.erase("rider")
	else: a.mind.loot = {"raw_meat": b[4]} if a.dead else {}      # saved before 0.5
	next_herd = maxi(next_herd, a.mind.herd + 1)
	if a.mind.home == Vector2.INF: a.mind.home = b[1]
	ready(a)

func gone(a: Actor) -> void:
	if a.dead: main.mod.hunt.recover_weapons(a)
	main.drop_actor(a.id)

## Nobody is near any more: it lives on out of sight
func _put_away(a: Actor) -> void:
	if a.kind == "old_king":
		main.mod.hunt.king_away(a)
		return
	stored.get_or_add(region(a.position), []).append([main.days + main.clock, pack(a)])
	wilds.packed.erase(region(a.position))
	main.drop_actor(a.id)

func _wake(r: Vector2i, at: Vector2) -> void:
	if not stored[r].any(func(e: Array) -> bool: return e[1][1].distance_to(at) < Wilds.WAKE): return
	wilds.live(r)
	for e: Array in stored.get(r, []).duplicate():
		if e[1][1].distance_to(at) >= Wilds.WAKE: continue
		var more: Dictionary = e[1][7]
		more["age"] = more.get("age", 5.0) + main.days + main.clock - e[0]
		stored[r].erase(e)
		wilds.packed.erase(r)
		put_back(e[1])

# ------------------------------------------------------------ being hurt
## Which part a blow lands on. at: where it came down, seen from the middle of the animal
func part_at(a: Actor, at: Vector2) -> String:
	var wide: float = Species.of(a.kind).pic[0] * Art.M * a.traits.get("size", 1.0) * 0.36
	var l := at.rotated(-a.ahead().angle()) / wide
	if l.x > 0.86: return "eye" if rng.randf() < 0.45 else "head"
	if l.x > 0.52: return "head"
	if l.x < -0.75: return "tail"
	if absf(l.x) > 0.12 and at.y > wide * 0.10: return "leg"
	return "body"

func wide(a: Actor) -> float: return Species.of(a.kind).wide * a.traits.get("size", 1.0) if a.kind != "player" else 9.0

## how: {"aim": where it lands from the middle, "part", "kind": "blade"|"arrow"|"stone"|"bola"|"poison"|"bite"|"trap"|"brace", "item"}
func hurt(a: Actor, n: float, by: Actor, how := {}) -> void:
	if a.dead: return
	if a.mind.is_empty(): a.mind = fresh_mind(60.0)
	var m := a.mind
	var s := Species.of(a.kind)
	var part: String = how.get("part", part_at(a, how.aim) if how.has("aim") else "body")
	var kind: String = how.get("kind", "blade")
	var zone := "head" if part == "eye" else part
	var base: float = s.get("armour", {}).get(zone, 1.0)
	var split: float = m.split.get(zone, 0.0)
	var chop: bool = how.get("weapon") == "axe" and base < 1.0 and split < 1.0
	if chop: split = minf(1.0, split + (0.55 if how.heavy else 0.19))
	var plating := lerpf(base, 1.0, split)
	if kind != "poison": n *= lerpf(plating, 1.0, 0.38 if kind == "blunt" else 0.0)
	n *= {"head": 1.5, "eye": 1.9, "leg": 0.8, "tail": 0.6, "body": 1.0}.get(part, 1.0)
	if by and by.kind == "player":
		if m.do in ["sleep", "graze", "idle", "drink", "walk"] and m.panic <= 0.0 and by.traits.get("crouch", false): n *= 2.0      # it never saw you
		n *= Anatomy.tender(a) * opening(a, by) * (1.0 + 0.25 * main.mod.craft.skill(by, "hunting"))
		main.mod.craft.learn(by, "hunting", n / 25.0)
		m.by = by.character_id
		m.known[by.character_id] = clampf(m.known.get(by.character_id, 0.0) + n / s.hp, 0.0, 3.0)
	n /= lerpf(0.45, 1.0, clampf(m.age / Species.GROWN, 0.0, 1.0))
	for k: Module in main.mod.values(): n = k.hurt_animal(a, n, by, how)
	if n <= 0.0: return
	if chop:
		m.split[zone] = split
		show(a, "split", m.split, {})
		main.mod.fx.everywhere("burst", "stones", a.position, how.way, 0.8)
		main.mod.sound.everywhere("stone_hit", a.position, 0.81, 0.65)
	var broken: bool = how.get("weapon") == "club" and part == "leg" and (how.heavy or m.limp > 0.2) and n >= minf(24.0, s.hp * 0.07)
	if broken:
		m.fracture = 65.0
		m.limp = 0.85
		m.stuck = maxf(m.stuck, 1.4)
		show(a, "fracture", true, false)
		main.mod.sound.everywhere("wood_hit", a.position, 1.29, 0.64)
	var inside := _pierced(a, part, plating, by, how)
	if inside.what == "brain": n += s.hp * inside.bad * 1.1
	a.hp -= n
	var way: Vector2 = how.get("way", (a.position - by.position).normalized() if by else Vector2.UP)
	var sound: String = how.get("sound", "")
	if plating <= 0.4 and not chop and not sound.is_empty(): sound = "stone_hit"
	var blunt := kind in ["stone", "blunt", "bola"]
	if kind != "poison": m.blood = minf(1.0, m.blood + n / s.hp * (0.21 if blunt else 1.1 * inside.bleed))
	m.wounds[part] = snappedf(minf(1.0, m.wounds.get(part, 0.0) + n / s.hp), 0.01)
	show(a, "wounds", m.wounds, {})
	var stun: float = how.get("stun", 0.0)
	if how.has("force"): repel(a, way, how.force, stun)
	var label := ""
	if by and by.kind == "player":
		var power := clampf(n / 50.0 + how.get("force", 0.0) / 170.0, 0.22, 1.0)
		label = "Armour" if plating < 0.5 else "Stagger" if stun > 0.4 and m.stuck > 0.0 and a.hp > 0.0 else part.capitalize() if part != "body" else ""
		if Anatomy.SAYS.has(inside.what): label = Anatomy.SAYS[inside.what]
		if broken: label = "Fracture"
		elif chop: label = "Armour broken" if split >= 1.0 else "Armour split"
		elif how.get("finish", false): label = "Finisher"
		main.tell_all("hunt_contact", [by.id, a.id, a.position, power, ""])
	main.tell_all("hurt", [a.id, a.position, roundi(n), sound, way, a.hp <= 0.0, label])
	if n > s.hp * 0.08:
		if part == "leg": m.limp = clampf(m.limp + n / s.hp * 1.8, 0.0, 0.85)
		elif part == "eye" and m.eyes > 0:
			var left: bool = rng.randf() < 0.5
			m.eyes &= 2 if left and m.eyes != 1 else 1 if m.eyes != 2 else 0
			show(a, "eyes", m.eyes, 3)
	show(a, "limp", snappedf(m.limp, 0.1), 0.0)
	wake(a)
	if n > s.hp * 0.12 and s.mass < 9.0: m.stuck = maxf(m.stuck, 0.35)
	if a.hp <= 0.0 or m.stuck > 0.0: _interrupt(a)
	if m.carry != "" and by: drop(a)
	if by: _answer(a, by, n)
	if a.hp > 0.0:
		if by and (m.panic > 0.0 or m.age < Species.GROWN): calls.say(a, "alarm", by.kind)
		return
	_die(a, by)

## It cannot guard itself against one behind it while it minds another, nor while it is caught or down
func opening(a: Actor, by: Actor) -> float:
	if by.kind != "player": return 1.0
	if main.mod.build.held.has(a.id) or a.mind.stuck > 0.8: return 1.7
	var other: Actor = main.actors.get(a.mind.prey)
	if a.mind.prey == by.id or other == null and a.mind.prey <= 0: return 1.0
	return 1.6 if absf(a.ahead().angle_to(by.position - a.position)) > 1.2 else 1.0

## What the point or the edge found inside. It goes on working after the blow: see _inside
func _pierced(a: Actor, part: String, plating: float, by: Actor, how: Dictionary) -> Dictionary:
	var deep := Anatomy.depth(how, by) * plating * rng.randf_range(0.85, 1.15) * (opening(a, by) if by else 1.0)
	if deep <= 0.0: return {"what": "", "bad": 0.0, "bleed": 1.0}
	var long: float = Species.of(a.kind).pic[0] * Art.M * a.traits.get("size", 1.0) * 0.36
	var spot: Vector2 = how.aim.rotated(-a.ahead().angle()) / long if how.has("aim") else Vector2({"head": 0.62, "tail": -0.8}.get(part, rng.randf_range(-0.45, 0.5)), 0)
	var got := Anatomy.reach(a, part, spot.x, deep, rng)
	how["inside"] = got.what
	if got.what in ["heart", "lung", "vessel", "gut"]:
		var m := a.mind
		m.inside[got.what] = minf(1.0, Vector2(m.inside.get(got.what, 0.0), got.bad).length())      # many small holes are not one big one
		m.inside["at"] = (spot * long).limit_length(long)
		if got.what in ["heart", "vessel"]: m.blood = maxf(m.blood, got.bad)
	return got

## A cut artery pumps until it closes, a pierced lung leaves no breath for running, a torn gut kills slowly
func _inside(a: Actor, t: float) -> void:
	var m := a.mind
	var full: float = Species.of(a.kind).hp
	var i: Dictionary = m.inside
	var calm := 1.0 if a.moving else 2.2
	a.hp -= full * t * (i.get("heart", 0.0) * 0.11 + i.get("vessel", 0.0) * 0.036 + i.get("lung", 0.0) * 0.006 + i.get("gut", 0.0) * 0.0012)
	m.blood = maxf(m.blood, maxf(i.get("vessel", 0.0), i.get("heart", 0.0)))
	m.wind = minf(m.wind, 100.0 - 80.0 * maxf(i.get("lung", 0.0), i.get("heart", 0.0)))
	for k: String in ["heart", "vessel", "lung", "gut"]:
		if not i.has(k): continue
		i[k] -= t * {"heart": 0.004, "vessel": 0.004 * calm, "lung": 0.0016, "gut": 0.0006}[k]
		if i[k] <= 0.02: i.erase(k)
	if i.size() == 1: i.clear()      # only the place is left
	show(a, "spurt", snappedf(maxf(i.get("vessel", 0.0), i.get("heart", 0.0)), 0.25), 0.0)
	show(a, "froth", i.get("lung", 0.0) > 0.15, false)
	show(a, "hole", (i.get("at", Vector2.ZERO) as Vector2).round(), Vector2.ZERO)

func _interrupt(a: Actor) -> void:
	var m := a.mind
	if not m.strike.is_empty() or m.do == "charge":
		main.tell_all("swing", [a.id, "", 0.0, 1.0])
	m.strike = {}
	if m.do in ["charge", "strike"]:
		m.do = "idle"
		m.tired = maxf(0.9, m.tired)
		a.swing = 0.0
		pose(a, 0)

## A club or parry can break the attack before it lands. Heavy beasts
## absorb more force, and a light jab will not cancel a charge.
func repel(a: Actor, way: Vector2, force: float, stun: float) -> void:
	var m := a.mind
	var resist := minf(1.3, sqrt(2.6 / maxf(0.5, Species.of(a.kind).mass)))
	m.impulse = (m.impulse + way.normalized() * force * resist).limit_length(84.0)
	if stun * resist < 0.21: return
	m.stuck = maxf(m.stuck, stun * resist)
	m.morale = maxf(0.0, m.morale - stun * 0.19)
	_interrupt(a)

func _die(a: Actor, by: Actor) -> void:
	a.hp = 0.0
	a.dead = true
	a.moving = false
	a.back = 300.0
	main.mod.sound.everywhere("die_" + a.kind, a.position, 1.0, 1.0, a.id)
	var m := a.mind
	if m.loot.is_empty() and not m.has("stripped"): m.loot = Species.of(a.kind).loot.duplicate()
	if m.age < Species.GROWN:
		for k: String in m.loot: m.loot[k] = maxi(1, roundi(m.loot[k] * lerpf(0.3, 1.0, m.age / Species.GROWN)))
	for k: String in ["pose", "alt", "hid", "limp", "pursuit"]: a.traits.erase(k)
	ready(a)
	if by and by.kind == "player" and m.tame.is_empty(): fewer(a.kind, a.position, 0.10 if Species.of(a.kind).around > 3 else 0.2)
	if by and by.kind == "player" and m.herd != 0:
		for b: Actor in near(a.position, 430.0):
			if b.dead or b.kind != a.kind or b.mind.get("herd", 0) != m.herd or not b.mind.tame.is_empty(): continue
			b.mind.morale = maxf(0.0, b.mind.morale - 0.40)
			if b.mind.morale < 0.33: _flee(b, by.position, 7.0)
	main.mod.tracks.bleed(a.position, 1.0)
	for k: Module in main.mod.values(): k.died(a)

## What it does about whoever hurt it
func _answer(a: Actor, by: Actor, n: float) -> void:
	var s := Species.of(a.kind)
	var m := a.mind
	m.morale = maxf(0.0, m.morale - n / s.hp * (0.65 if a.kind == "old_king" else 1.15))
	if not m.tame.is_empty() and by.kind == "player":
		m.tame.trust = m.tame.trust - n / s.hp
		if m.tame.trust <= 0.2: main.mod.taming.lose(a)
	for b in near(a.position, 420.0):      # the rest of the herd or pack
		if b != a and b.kind == a.kind and b.mind.get("herd", 0) == m.herd and m.herd != 0 and not b.dead:
			if s.temper == "flee": _flee(b, by.position, 6.0)
			elif s.has("pack") and b.mind.prey == 0 and by.kind == "player": b.mind.prey = by.id
	match s.temper:
		"flee", "thief": _flee(a, by.position, 7.0)
		"stand":
			if m.morale <= 0.13 and a.hp > 0.0: _flee(a, by.position, 6.0)
			else: m.mad = 9.0
		"scavenge":
			if a.hp < s.hp * 0.5 or s.has("flies") or s.length_m < 1.8: _flee(a, by.position, 7.0)
			else: m.prey = by.id
		"hunt", "ambush":
			var brave: float = 0.26 - m.bold * 0.15 - (0.1 if a.kind == "old_king" else 0.0)
			if a.hp < s.hp * brave or m.morale < maxf(0.05, brave):
				_flee(a, by.position, 9.0)
				m.fled = 14.0
			else:
				m.prey = by.id
				m.panic = 0.0

func _flee(a: Actor, from: Vector2, long: float) -> void:
	_interrupt(a)
	wake(a)
	a.mind.do = "flee"
	a.mind.panic = maxf(a.mind.panic, long)
	a.mind.prey = 0
	var way := a.position - from
	a.mind.way = way.normalized() if way.length() > 1.0 else Vector2.from_angle(rng.randf() * TAU)
	a.mind.pace = Species.of(a.kind).run

func wake(a: Actor) -> void:
	if a.mind.do == "sleep": a.mind.do = "idle"
	pose(a, 0)

## 0 standing and walking, 1 resting, 2 threatening, 3 head down
func pose(a: Actor, n: int) -> void: show(a, "pose", n, 0)

## A trap went off under it. Called by step() for objects of the kinds below, and by whoever builds traps
const TRAPS := {"snare": [0.0, 45.0, 3.0], "pit": [18.0, 90.0, 9.0], "deadfall": [70.0, 6.0, 9.0], "spikes": [28.0, 1.5, 50.0]}      # damage, how long it holds, heaviest it holds
func trapped(a: Actor, o: Dictionary) -> void:
	if a.dead or not TRAPS.has(o.kind) or Species.of(a.kind).has("flies"): return
	var t: Array = TRAPS[o.kind]
	var s := Species.of(a.kind)
	if a.mind.is_empty(): a.mind = fresh_mind(60.0)
	a.mind.stuck = maxf(a.mind.stuck, t[1] if s.mass <= t[2] else 0.8)
	main.mod.sound.everywhere("door" if o.kind == "snare" else "hit", o.pos, 0.8, 1.0)
	if t[0] > 0.0: hurt(a, t[0], null, {"part": "leg" if o.kind != "deadfall" else "body", "kind": "trap"})
	a.mind.known["traps"] = minf(1.0, a.mind.known.get("traps", 0.0) + 0.5)
	if s.mass > t[2] and o.kind == "snare": return
	var k: Dictionary = Objects.KINDS.get(o.kind, {})
	if k.has("sprung"): k.sprung.call(o, a)
	elif o.kind != "spikes":
		o.data["sprung"] = true
		main.mod.objects.changed(o.id)

func _traps() -> void:
	traps = main.mod.objects.all.values().filter(func(o: Dictionary) -> bool: return TRAPS.has(o.kind) and not o.data.has("done"))      # those that players build go off in build.gd
	for o: Dictionary in traps:
		if o.data.get("sprung", false): continue
		for a in near(o.pos, 60.0):
			if a.dead or a.kind == "player" or not a.mind.get("tame", {}).is_empty() or a.mind.stuck > 0.0: continue
			if a.position.distance_to(o.pos) > 20.0 + wide(a) * 0.4: continue
			if rng.randf() < a.mind.known.get("traps", 0.0) * 0.8 + (0.4 if a.mind.name != "" else 0.0): continue      # it has learned
			trapped(a, o)
			break

# ------------------------------------------------------------ senses
func near(p: Vector2, far: float) -> Array:
	var found := []
	var from := Vector2i(((p - Vector2(far, far)) / 600.0).floor())
	var to := Vector2i(((p + Vector2(far, far)) / 600.0).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for id: int in grid.get(Vector2i(x, y), []):
				var a: Actor = main.actors.get(id)
				if a and a.position.distance_squared_to(p) <= far * far: found.append(a)
	return found

func _count_all() -> void:
	grid.clear()
	for a: Actor in main.actors.values(): grid.get_or_add(Vector2i((a.position / 600.0).floor()), []).append(a.id)
	fires.clear()
	for f: Thing in main.fires.values():
		if f.fuel > 0.0: fires.append([f.position, clampf(f.fuel / 60.0, 0.35, 1.0)])
	for o: Dictionary in main.mod.objects.all.values():      # torch stands, ovens and all else that burns
		if main.mod.build.kind_of(o).has("flame") and main.mod.build.burning(o): fires.append([o.pos, 1.0])

## How sure a is of b, from 0 (not at all) to 1. Three senses, each on its own; the strongest counts
func notices(a: Actor, b: Actor) -> float:
	var s := Species.of(a.kind)
	var d := b.position - a.position
	var far := d.length()
	if far > 1500.0: return 0.0
	var m := a.mind
	var player := b.kind == "player"
	var crouch: bool = player and b.traits.get("crouch", false)
	var best := 0.3 if m.mad > 3.0 and far < 520.0 else 0.0      # angry: it does not lose sight of anybody
	var asleep: bool = m.do == "sleep"
	# sight
	if s.sees > 0.0 and not asleep:
		var r := lerpf(s.sees, s.get("sees_dark", s.sees * 0.45), main.dark())
		if player and b.hold == "torch": r = maxf(r, s.sees * 1.3)
		if crouch:
			r *= 0.42 if b.moving else 0.27
			if covered(b): r *= 0.5
			if m.do in ["graze", "eat", "drink"]: r *= 0.7      # its head is down
		elif not b.moving: r *= 0.75
		r *= 1.0 - 0.5 * main.mod.sky.fog
		var side := a.ahead().angle_to(d)
		if absf(side) > (2.5 if s.temper in ["flee", "stand"] else 2.1): r *= 0.15
		if m.eyes != 3 and (m.eyes == 0 or (m.eyes == 1 and side > 0.2) or (m.eyes == 2 and side < -0.2)): r *= 0.1
		if m.do == "watch": r *= 1.6
		if not player: r = maxf(r, s.sees * 0.6)
		best = maxf(best, 1.0 - far / maxf(1.0, r))
	# hearing
	var loud := (1.35 if b.running else 0.62 if b.moving else 0.1) * (0.3 if crouch else 1.0) if player else 0.55 if b.moving else 0.15
	if b.traits.get("ride", 0) != 0: loud = 1.1
	loud *= 1.0 - 0.45 * maxf(main.mod.sky.rain, main.mod.sky.storm)
	best = maxf(best, 1.0 - far / maxf(1.0, s.hears * loud * (0.6 if asleep else 1.0)))
	# smell comes with the wind
	var wind: Vector2 = main.mod.sky.wind
	var carried := 0.35 + 1.1 * maxf(0.0, wind.dot((a.position - b.position).normalized())) - 0.25 * maxf(0.0, -wind.dot((a.position - b.position).normalized()))
	var smell: float = s.smells * maxf(0.1, carried)
	if player:
		if b.traits.get("mud", false): smell *= 0.12
		if b.traits.get("bleeding", 0.0) > 0.0 or b.hp < 45.0: smell *= 1.8
		if b.bag.get("raw_meat", 0) > 0 and s.eats != "plants": smell *= 1.4
	elif b.mind.get("blood", 0.0) > 0.1: smell *= 1.8
	return maxf(0.0, maxf(best, 1.0 - far / maxf(1.0, smell)))

## Low down among bushes, reeds or trunks there is little to see
func covered(p: Actor) -> bool:
	for id: int in main.island.near(p.position, 34.0):
		var t: Dictionary = main.island.things[id]
		if t.left > 0 and t.kind in COVER: return true
	return false

## Somebody creeping up is not known at once: it grows sure of them, sooner the more it senses.
## Up to UNEASY it carries on, up to 1 it looks up and listens, and then it knows.
func _suspect(a: Actor, t: float) -> void:
	var m := a.mind
	var most := 0.0
	var seen := false
	var creeping := false
	var s := Species.of(a.kind)
	var far: float = minf(900.0, maxf(s.sees * 1.7, maxf(s.hears * 1.4, s.smells * 1.5)))
	for p: Actor in main.players():
		var d := p.position.distance_to(a.position)
		if p.dead or d > 900.0: continue
		var low: bool = p.traits.get("crouch", false)
		if low and d < 700.0: creeping = true
		if d > far: continue
		if not low and m.wary >= 1.0:      # it knows already
			seen = true
			continue
		var n := notices(a, p)
		if n <= 0.0: continue
		if low: most = maxf(most, n)
		else: seen = true
	if seen: m.wary = 1.0
	elif most > 0.0: m.wary = minf(1.0, m.wary + t * (0.08 + most * 1.8))
	else: m.wary = maxf(0.0, m.wary - t * 0.12)
	show(a, "wary", snappedf(m.wary, 0.1) if creeping and m.tame.is_empty() and m.do != "sleep" else 0.0, 0.0)

## Creeping, and it is not yet this sure of them
func fooled(a: Actor, p: Actor, sure := 1.0) -> bool:
	return p.kind == "player" and p.traits.get("crouch", false) and a.mind.wary < sure and a.mind.mad < 3.0

## Something loud: everybody who hears it wakes, listens or runs
func noise(at: Vector2, far: float, by: Actor = null) -> void:
	for a in near(at, far * 1.6):
		if a.kind == "player" or a.dead or a == by or a.mind.is_empty(): continue
		var s := Species.of(a.kind)
		var d: float = a.position.distance_to(at)
		if d > far * s.hears / 260.0: continue
		if a.mind.do == "sleep": wake(a)
		a.mind.heard = at
		a.mind.heard_for = 8.0
		if by and by.kind != "player" and Species.hunter(by.kind) and s.temper in ["flee", "thief"] and d < 700.0: _flee(a, at, 4.0)

func calm_player(p: Actor) -> bool: return p.dead or danger() <= 0.0

## How far fires keep it away here: [where, distance] or []
## Flames close by hurt it, and it runs
func singe(a: Actor) -> void:
	hurt(a, Species.of(a.kind).hp * 0.035 + 2.0, null, {"kind": "burn"})

func fire_near(a: Actor, p: Vector2, more := 0.0) -> Array:
	var wild: Weather = main.mod.sky
	if not wild.burning.is_empty() and wild.near_fire(p, 260.0):      # nothing alive stands still before a wildfire
		var best := Vector2.INF
		for c: Vector2i in wild.burning:
			var q := wild.middle(c)
			if q.distance_squared_to(p) < best.distance_squared_to(p): best = q
		return [best, 300.0, true]
	var fear: float = Species.of(a.kind).get("fire", 0.0)
	if fear <= 0.0: return []
	fear *= clampf(1.0 - a.mind.get("bold", 0.0) * 0.5, 0.45, 1.5)
	for f: Array in fires:
		if f[0].distance_to(p) < fear * f[1] + more: return [f[0], fear * f[1]]
	return []

# ------------------------------------------------------------ every frame
func step(dt: float) -> void:
	calls.step(dt)
	refill -= dt
	grid_wait -= dt
	trap_wait -= dt
	if grid_wait <= 0.0:
		grid_wait = 0.25
		_count_all()
	if trap_wait <= 0.0:
		trap_wait = 0.35
		_traps()
	if refill < 100.0: wilds.step(dt)
	if refill <= 0.0:      # animals stay behind as you travel, and others live further on
		refill = 3.0
		var people: Array = main.players()
		for a: Actor in main.actors.values():
			if a.kind != "player" and not people.any(func(p: Actor) -> bool: return p.position.distance_to(a.position) < GONE): _put_away(a)
		for who: Actor in people: settle(who.position)
		wilds.look_ahead(people.map(func(p: Actor) -> Vector2: return p.position))
	thinking = 0
	for a: Actor in main.actors.values():
		if a.kind == "player": continue
		if a.mind.is_empty(): a.mind = fresh_mind(60.0)
		if a.mind.loot.is_empty() and not a.dead: ready(a)
		if a.dead:
			a.back -= dt
			if a.back <= 0.0:      # what is left goes back into the soil
				main.mod.nature.feed(a.position, 0.05 * a.meat)
				gone(a)
			continue
		var m := a.mind
		m.acc += dt
		if m.acc < (0.0 if m.near < 900.0 else 0.10 if m.near < 1700.0 else 0.25): continue      # far ones move in bigger steps
		var t: float = m.acc
		m.acc = 0.0
		m.wait -= t
		if m.wait <= 0.0 and thinking < maxi(THINKERS, int(dt * 600.0)):
			thinking += 1
			var since: float = t + m.get("since", 0.0)
			m["since"] = 0.0
			m.wait = rng.randf_range(0.28, 0.42) * (1.0 if m.near < 1200.0 else 3.0)
			_live(a, since)
			if a.dead: continue
			if m.stuck <= 0.0:
				_suspect(a, since)
				_think(a, since)
				calls.social(a)
		else: m["since"] = m.get("since", 0.0) + t
		m.went = false
		_act(a, t)
		if not m.went: _coast(a, t)
		_apart(a, t)
		# The local UI can warn a pursued player without exposing the host's
		# whole animal mind to other peers. Animal IDs are negative.
		var chasing: bool = m.prey > 0 and m.stuck <= 0.0 and m.tame.is_empty() and m.do in ["threat", "chase", "charge", "circle", "flank", "stalk", "strike"]
		show(a, "pursuit", m.prey if chasing else 0, 0)

## Hunger, thirst, wounds, growing up
func _live(a: Actor, t: float) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	m.near = INF
	for p: Actor in main.players(): m.near = minf(m.near, p.position.distance_to(a.position))
	var hard := (0.45 if m.do == "sleep" else 1.8 if a.running and a.moving else 1.0) * t
	m.full = maxf(-125.0, m.full - hard * EATS.get(s.eats, 0.15) * (1.0 + (hunger_of(a.position) if s.has("hunts") else 0.0)))
	m.wet = maxf(0.0, m.wet - hard * 0.11) if s.temper != "ambush" else 100.0
	if _diver(s) and _water(a.position): m.wet = 100.0
	if not m.tame.is_empty(): m.wet = 100.0 if main.island.can_drink(a.position) else maxf(m.wet, 25.0)      # its people see to it
	elif main.mod.has("rivers") and not main.mod.rivers.flow.cells.is_empty() and m.get("survey_at", 0.0) <= calls.time:
		m["survey_at"] = calls.time + 4.0 + posmod(a.id, 5)
		_new_banks(a)
	m.rest = minf(100.0, m.rest + 0.36 * t) if m.do in ["sleep", "brood"] else maxf(0.0, m.rest - 0.13 * t)
	if a.running and a.moving: m.wind = maxf(0.0, m.wind - t * 6.5)
	else: m.wind = minf(100.0, m.wind + t * (4.5 if a.moving else 7.0))
	if m.wind <= 0.0: m.winded = true
	elif m.wind > 45.0: m.winded = false
	if m.tame.is_empty() and (m.full <= -120.0 or m.wet <= 0.0):      # starving, or dying of thirst
		a.hp -= t * 0.0036 * s.hp
		m["why"] = "hunger" if m.full <= -120.0 else "thirst"
	m.panic = maxf(0.0, m.panic - t)
	if m.prey == 0 and m.panic <= 0.0: m.morale = minf(1.0, m.morale + t * 0.028)
	if a.hp >= s.hp and not m.wounds.is_empty():
		m.wounds.clear()
		a.traits.erase("wounds")
	m.mad = maxf(0.0, m.mad - t * 0.8)
	m.heard_for -= t
	m.mated -= t
	var was: float = m.age
	m.age += t / main.DAY
	if was < Species.GROWN: show(a, "size", snappedf(size_of(a), 0.05), 1.0)
	if m.fracture > 0.0:
		m.fracture = maxf(0.0, m.fracture - t * (1.5 if not a.moving else 1.0))
		show(a, "fracture", m.fracture > 0.0, false)
	elif m.limp > 0.0:
		m.limp = maxf(0.0, m.limp - t * 0.0022)
		show(a, "limp", snappedf(m.limp, 0.1), 0.0)
	if m.poison > 0.0:
		m.poison -= t
		a.hp -= t * 2.4
	if not m.inside.is_empty(): _inside(a, t)
	if m.blood > 0.02:
		a.hp -= m.blood * s.hp * 0.007 * t
		m.blood = maxf(0.0, m.blood - t * 0.006 * (1.0 if a.moving else 2.2))
	elif a.hp < s.hp and m.full > -60.0 and m.wet > 20.0: a.hp = minf(s.hp, a.hp + t * s.hp * 0.0022)
	show(a, "blood", snappedf(m.blood, 0.2), 0.0)
	if a.hp <= 0.0:
		deaths[a.kind + " " + m.get("why", "wounds")] = deaths.get(a.kind + " " + m.get("why", "wounds"), 0) + 1
		_die(a, players_named(m.by))
		return
	if m.age > Species.OLD and m.tame.is_empty() and rng.randf() < t * 0.002:
		deaths[a.kind + " age"] = deaths.get(a.kind + " age", 0) + 1
		_die(a, null)
		return
	if m.fled > 0.0:      # it got away from somebody: it will be remembered
		m.fled -= t
		var by := players_named(m.by)
		if m.fled <= 0.0 and s.get("names", false) and (by == null or by.position.distance_to(a.position) > 350.0): name_it(a)
		elif m.fled <= 0.0: m.fled = 4.0

func players_named(who: String) -> Actor:
	if who.is_empty(): return null
	for p: Actor in main.players():
		if p.character_id == who: return p
	# Some legacy callers still pass a display name. Never guess between
	# two people with the same name.
	var unique: Actor
	for p: Actor in main.players():
		if p.title != who: continue
		if unique: return null
		unique = p
	return unique

const FIRST := ["Ash", "Grim", "Hollow", "Split", "Old", "Red", "Pale", "Long", "Night", "Bone", "Rust", "Storm", "Salt", "Black", "Thorn", "Cold"]
const LAST := ["jaw", "eye", "claw", "tail", "maw", "hide", "tooth", "back", "stalker", "scar", "shade", "foot"]
func name_it(a: Actor) -> void:
	var m := a.mind
	m.scars += 1
	m.bold = clampf(m.bold + (0.25 if a.hp > Species.of(a.kind).hp * 0.15 else -0.15), -0.8, 0.9)
	if not fire_near(a, a.position, 300.0).is_empty() or m.known.has("fire"): m.bold = maxf(-0.8, m.bold - 0.3)
	if m.name == "":
		m.name = FIRST[rng.randi() % FIRST.size()] + LAST[rng.randi() % LAST.size()]
		var by := players_named(m.by)
		if by: main.tell(by.id, "note", "%s got away." % m.name)
	ready(a)

# ------------------------------------------------------------ what to do now
func _think(a: Actor, t: float) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	m.tired -= t
	if m.do in ["charge", "fight"]: return      # _act ends these
	m["for"] -= t
	if not m.tame.is_empty():
		if main.mod.taming.think(a, t): return
	var burn := fire_near(a, a.position)      # out of a fire's circle first
	if burn.size() > 2 or not burn.is_empty() and s.temper != "stand":
		if m.do in ["sleep", "brood"]: wake(a)
		m.prey = 0
		m.do = "leave"
		m.way = (a.position - burn[0]).normalized()
		m.pace = s.run
		if s.has("hunts"): m.known["fire"] = 1.0
		return
	if m.panic > 0.0:
		m.do = "flee"
		return
	if m.age < Species.GROWN and m.herd != 0 and _shelter(a): return
	if s.temper in ["hunt", "scavenge"]:
		for rival: Actor in near(a.position, 280.0):
			if rival.dead or rival.kind == "player" or rival.mind.get("prey", 0) != a.id: continue
			if Species.of(rival.kind).mass > s.mass * 1.5 and notices(a, rival) > 0.0:
				calls.say(a, "alarm", rival.kind)
				_flee(a, rival.position, 4.0)
				return
	if m.wet < 22.0 and s.temper in ["hunt", "scavenge", "thief"] and m.prey == 0:
		if m.do == "drink" and m["for"] > 0.0 or _drink(a): return
	if s.get("diet", "") == "insectivore":
		if not _wary(a, t): _needs(a, t)
		return
	match s.temper:
		"hunt": if _hunt(a, t): return
		"ambush":
			if m.has("crossing") and m.prey == 0 and _cross(a): return
			_ambush(a, t)
			return
		"stand": if _stand(a, t): return
		"flee": if _wary(a, t): return
		"thief": if _thief(a, t): return
		"scavenge": if _scavenge(a, t): return
	_needs(a, t)

## A parent's actor number can change when a herd wakes from a save.
func _parent(a: Actor) -> Actor:
	var m := a.mind
	if m.age >= Species.GROWN or m.herd == 0: return null
	var adult: Actor = main.actors.get(m.mother)
	if adult and not adult.dead and adult.kind == a.kind and adult.mind.get("herd", 0) == m.herd and adult.mind.age >= Species.GROWN: return adult
	if m.mum != 0:
		for b: Actor in main.actors.values():
			if b.kind == a.kind and not b.dead and b.mind.get("uid", 0) == m.mum:
				m.mother = b.id
				return b
		m.mum = 0
	adult = _leader(a)
	if adult == null or adult.mind.age < Species.GROWN: return null
	m.mother = adult.id
	m.mum = adult.mind.uid
	return adult

## Youngsters retreat behind an adult instead of charging an approaching predator.
func _shelter(a: Actor) -> bool:
	var adult := _parent(a)
	if adult == null: return false
	var b: Actor = _threat(a)[0]
	if b == null or a.position.distance_to(b.position) > 240.0 or fooled(a, b): return false
	calls.say(a, "alarm", b.kind)
	var away := (adult.position - b.position).normalized()
	var cover := adult.position + away * (wide(adult) + wide(a) + 16.0)
	if a.position.distance_to(cover) > 14.0 and main.island.walkable(cover):
		wake(a)
		a.mind.do = "shelter"
		a.mind.to = cover
		a.mind.pace = Species.of(a.kind).run
	else:
		a.mind.do = "watch"
		a.face(b.position - a.position)
		pose(a, 0)
	return true

## Relative prey value. Growth changes the size of prey a hunter can handle.
## The mass values are gameplay weights. The cube of relative length accounts for growth.
func _prey_value(a: Actor, b: Actor) -> float:
	if a.kind == b.kind or b.traits.get("alt", 0) > 0 or not Species.hunter(a.kind): return 0.0
	var s := Species.of(a.kind)
	if s.get("diet", "") in ["insectivore", "herbivore"]: return 0.0
	var other := Species.of(b.kind)
	var ratio: float = other.mass / s.mass * pow(b.traits.get("size", 1.0) / a.traits.get("size", 1.0), 3.0)
	var defending: bool = other.temper == "stand" or Species.hunter(b.kind)
	var limit := 0.65 if defending else 1.6
	if s.has("pack") and a.mind.get("herd", 0) != 0: limit *= 1.4
	if a.mind.get("age", Species.GROWN) < Species.GROWN: limit *= 0.45
	if s.get("diet", "") == "piscivore": limit *= 0.45
	if ratio > limit: return 0.0
	var weight := clampf(ratio * 8.0, 0.12, 1.0) * (1.0 - 0.35 * ratio / limit)
	if defending: weight *= 0.55
	if other.has("armour"): weight *= other.armour.get("body", 1.0)
	if b.hp < other.hp * 0.5 or b.mind.get("limp", 0.0) > 0.25: weight *= 1.6
	return weight

## The closest one that hunts this kind, or a player, as far as it can tell: [who, how sure]
func _threat(a: Actor) -> Array:
	var s := Species.of(a.kind)
	var best: Actor = null
	var sure := 0.0
	for b in near(a.position, minf(900.0, maxf(s.sees, maxf(s.hears * 1.4, s.smells * 1.5)))):
		if b == a or b.dead: continue
		if b.kind == "player":
			if a.mind.trust.get(b.character_id, 0.0) > 0.35 or fooled(a, b, UNEASY): continue
		elif not b.mind.get("tame", {}).is_empty(): continue
		elif _prey_value(b, a) <= 0.0 and not _after_young(b, a): continue
		elif b.mind.get("do", "") in ["sleep", "eat"] and b.position.distance_to(a.position) > 220.0: continue
		var n := notices(a, b)
		if n > sure:
			sure = n
			best = b
	return [best, sure]

func _after_young(hunter: Actor, adult: Actor) -> bool:
	if adult.mind.herd == 0: return false
	var b: Actor = main.actors.get(hunter.mind.get("prey", 0))
	return b and b.kind == adult.kind and b.mind.get("herd", 0) == adult.mind.herd and b.mind.age < Species.GROWN

func _wary(a: Actor, _t: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	var who := _threat(a)
	var b: Actor = who[0]
	if b == null: return false
	var d := a.position.distance_to(b.position)
	var shy: float = s.get("shy", 130.0) * (1.0 + m.known.get(b.character_id, 0.0)) * (1.5 if b.kind != "player" else 1.0) * (1.25 if people_of(a.kind, a.position) < 0.6 else 1.0)
	if not fooled(a, b) and (d < shy or (b.running and d < shy * 1.5)):
		_alarm(a, b)
		return true
	m.do = "watch"      # head up, looking at it
	m["for"] = 1.0
	a.face(b.position - a.position)
	pose(a, 0)
	return true

## Runs, and so does everybody who sees or hears it
func _alarm(a: Actor, b: Actor) -> void:
	calls.say(a, "alarm", b.kind)
	var way := (a.position - b.position).normalized()
	for c in near(a.position, 480.0):
		if c.dead or c.kind != a.kind or c.mind.get("herd", 0) != a.mind.herd or c.mind.panic > 0.0: continue
		_flee(c, b.position, rng.randf_range(4.0, 6.5))
		c.mind.way = (c.mind.way + way * 1.5).normalized()      # they all run the same way
	if a.mind.panic <= 0.0: _flee(a, b.position, 5.0)

## Big plant eaters: warn, then pretend, then mean it
func _stand(a: Actor, t: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	var who := _threat(a)
	var b: Actor = who[0]
	if b == null or fooled(a, b): return false
	var d := a.position.distance_to(b.position) - wide(a)
	var young: bool = near(a.position, 260.0).any(func(c: Actor) -> bool: return c.kind == a.kind and not c.dead and c.mind.get("age", 5.0) < 1.0) or main.mod.objects.near(a.position, 220.0, "nest").any(func(o: Dictionary) -> bool: return o.data.kind == a.kind)
	var shy: float = s.shy * (1.6 if young and not s.get("calm", false) else 1.0)
	if b.kind == "player" and calm_player(b) and m.mad < 3.0: return false
	if d > shy * 1.7 and m.mad < 4.0: return false
	if s.get("calm", false) and m.mad < 4.0:      # the giants only mind being touched
		if d < shy: m.mad += t * 0.5
		return false
	_face_weapon(a, b)
	m.prey = b.id
	if d < shy: m.mad += t * (3.0 if b.moving else 1.5)
	if m.mad < 4.0:
		if m.do != "threat":
			if young: calls.say(a, "alarm", b.kind)
			else: calls.say(a, "territory")
		m.do = "threat"
		pose(a, 2)
		return true
	pose(a, 0)
	if s.get("charges", false):
		if m.tired > 0.0: return true
		if d < 420.0: _charge(a, b, not m.bluffed and m.mad < 8.0 and rng.randf() < 0.6)
		else: m.mad = 0.0
	elif d < s.reach - 6.0: _strike(a, b)
	elif d < shy * 2.2:
		m.do = "go"
		m.to = b.position
		m.pace = s.run
	else: m.mad = 0.0
	return true

func _charge(a: Actor, b: Actor, bluff: bool) -> void:
	var m := a.mind
	if m.fracture > 0.0:
		_flee(a, b.position, 6.0)
		return
	var s := Species.of(a.kind)
	var d := b.position - a.position
	m.do = "charge"
	m.prey = b.id
	m.bluffed = bluff
	m["bluff"] = bluff
	m.way = d.normalized()
	m["for"] = (d.length() * (0.55 if bluff else 1.25) + (0.0 if bluff else 60.0)) / s.run
	m["for"] += s.run / push_of(s) * 0.4      # to get up to speed
	m["lead"] = 0.45      # it lowers its head first
	m["hit"] = {}
	pose(a, 2)
	if b.kind == "player":
		main.mod.sound.everywhere("charge_" + a.kind, a.position, 1.0, 1.0, a.id)
	else: calls.say(a, "territory")

## Finds prey, gets close, surrounds it, and lets go when the price is too high
func _hunt(a: Actor, t: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	var prey: Actor = main.actors.get(m.prey)
	if prey and (prey.dead or prey == a or prey.traits.get("alt", 0) > 0 or prey.position.distance_to(a.position) > 900.0 or (prey.kind == "player" and (calm_player(prey) or m.trust.get(prey.character_id, 0.0) > 0.5))): prey = null
	if prey and notices(a, prey) <= 0.0:
		m.peak += t      # lost it
		if m.peak > 4.0: prey = null
	else: m.peak = 0.0
	if prey == null:
		m.prey = 0
		var hungry: bool = m.full <= 40.0
		if hungry and _food(a): return true
		var best := 0.0
		for b in near(a.position, 950.0):
			if b == a or b.dead: continue
			var want := 0.0
			if b.kind == "player":
				if calm_player(b) or m.trust.get(b.character_id, 0.0) >= 0.3 or fooled(a, b): continue
				if s.get("length_m", 3.0) * a.traits.get("size", 1.0) < 1.8: continue
				if not hungry and a.kind != "old_king" and b.position.distance_to(a.position) > 280.0: continue
				want = (0.65 if hungry else 1.0) + m.known.get(b.character_id, 0.0) * m.bold
				if b.hp < 45.0: want *= 1.6
			elif hungry:
				want = _prey_value(a, b)
				if want > 0.0 and _parent(b): want *= 0.65
				if m.limp > 0.4: want *= 0.45
			if want <= 0.0: continue
			var n := notices(a, b) * want
			if n > best:
				best = n
				prey = b
		if prey: _call_pack(a, prey)
	m.chase = m.chase + t if prey and m.do in ["chase", "flank"] else maxf(0.0, m.chase - t * 0.5)
	if m.chase > s.breath:      # it can only sprint for so long, so somebody who keeps going gets away
		m.chase = 0.0
		m.tired = 6.0
	if m.tired > 0.0 and prey and prey.position.distance_to(a.position) > 60.0: prey = null
	if prey == null:
		m.prey = 0
		if m.heard_for > 0.0 and (m.full < 60.0 or Species.base(a.kind) == "gloomfang"):
			m.do = "go"
			m.to = m.heard
			m.pace = s.walk * 1.8
			if a.position.distance_to(m.heard) < 50.0: m.heard_for = 0.0
			return true
		if m.full < -20.0 and hunger_of(a.position) > 0.3 and danger() > 0.0: return _raid(a)
		return false
	wake(a)
	m.prey = prey.id
	var d := prey.position - a.position
	var gap := d.length() - wide(a) - wide(prey)
	var burn := fire_near(a, prey.position)
	if not burn.is_empty():      # along the edge of the light, for as long as the fire holds
		m.do = "circle"
		m.to = burn[0]
		m.slot = burn[1] + 26.0
		m.pace = s.walk * 1.3
		if rng.randf() < t * 0.25: main.mod.sound.everywhere("growl_" + a.kind, a.position, 1.0, 1.0, a.id)
		m.chase = 0.0
		return true
	if m.bite > 0.0 and gap < 70.0 and s.mass < 9.0:      # in and out
		m.do = "back"
		m.way = -d.normalized().rotated(0.9 if a.id % 2 == 0 else -0.9)
		m.pace = s.walk
		return true
	if s.base in Assault.LEAPS and m.bite <= 0.0 and gap > s.reach and gap < 125.0 and absf(a.ahead().angle_to(d)) < 0.35 and rng.randf() < t * 1.6:
		_strike(a, prey, "pounce")
		return true
	if gap < maxf(6.0, s.reach - 14.0):
		m.chase = 0.0
		_strike(a, prey)
		return true
	var mates := _pack(a, prey)
	var torch: bool = prey.kind == "player" and prey.hold == "torch" and s.has("fire") and m.bold < 0.4
	if (mates.size() > 1 or torch) and gap < 330.0 and prey.kind == "player" or mates.size() > 2 and gap < 330.0:
		var i := mates.find(a)
		var ready_n := 0
		for b: Actor in mates:
			if b.mind.get("placed", false): ready_n += 1
		m["round"] = m.get("round", 0.0) + t
		if m.round < (7.0 if torch else 4.5) and ready_n < mates.size():      # surround it first
			var side: float = (prey.position - mates[0].position).angle() + PI + TAU * i / mates.size()
			m.to = prey.position + Vector2.from_angle(side) * 125.0
			m.do = "flank"
			m.pace = s.run * 0.9
			m["placed"] = a.position.distance_to(m.to) < 45.0
			if m.placed:
				a.face(d)
				pose(a, 2)
			return true
	else:
		m["round"] = 0.0
		m["placed"] = false
	pose(a, 0)
	# unseen, it creeps; seen, or close enough, it runs
	var seen: bool = prey.kind == "player" and absf(prey.ahead().angle_to(-d)) < 1.2
	if gap > 190.0 and not seen and m.chase <= 0.0 and a.kind != "old_king":
		m.do = "stalk"
		m.pace = s.walk * 1.5
	else:
		if m.do != "chase" and a.kind == "old_king":
			calls.say(a, "territory")
			noise(a.position, 1500.0, a)
		m.do = "chase"
		m.pace = s.run
	m.to = prey.position
	return true

func _pack(a: Actor, prey: Actor) -> Array:
	if not Species.of(a.kind).has("pack"): return [a]
	var l := near(prey.position, 520.0).filter(func(b: Actor) -> bool: return b.kind == a.kind and not b.dead and b.mind.get("prey", 0) == prey.id and b.mind.get("panic", 0.0) <= 0.0)
	l.sort_custom(func(b: Actor, c: Actor) -> bool: return b.id > c.id)
	return l if a in l else [a]

func _call_pack(a: Actor, prey: Actor) -> void:
	var s := Species.of(a.kind)
	if not s.has("pack"): return
	var n := 0
	for b in near(a.position, 900.0):
		if b != a and b.kind == a.kind and b.mind.get("herd", 0) == a.mind.herd and a.mind.herd != 0 and not b.dead and b.mind.panic <= 0.0 and b.mind.age >= Species.GROWN and b.mind.tame.is_empty():
			wake(b)
			b.mind.prey = prey.id
			b.mind.peak = -4.0
			n += 1
	if n > 0: calls.say(a, "feeding")

## Wades in fresh water, taking fish and opportunistically striking near the bank.
func _ambush(a: Actor, t: float) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.home == Vector2.INF: m.home = a.position
	var wet := _water(a.position)
	show(a, "hid", wet and m.do in ["lurk", "fish", "idle"], false)
	if m.do == "go" and wet and m.prey == 0: m.do = "lurk"
	if m.tired > 0.0 or (not wet and m.chase > 3.0):
		m.prey = 0
		m.chase = 0.0
		m.do = "go"
		m.to = m.home
		m.pace = s.run * 0.5
		if wet and a.position.distance_to(m.home) < 60.0: m.do = "lurk"
		return
	var prey: Actor = main.actors.get(m.prey)
	if prey and (prey.dead or prey.traits.get("alt", 0) > 0 or prey.position.distance_to(m.home) > 330.0 or (prey.kind == "player" and calm_player(prey))): prey = null
	if prey == null and (m.full < 90.0 or m.mad > 0.0):
		var best := 0.0
		for b in near(a.position, 240.0):
			if b == a or b.dead or b.traits.get("alt", 0) > 0: continue
			if b.kind == "player" and calm_player(b) or b.kind != "player" and _prey_value(a, b) <= 0.0: continue
			var n := notices(a, b)
			if b.position.distance_to(a.position) < (70.0 if b.traits.get("crouch", false) else 160.0): n = maxf(n, 0.3)      # the water tells it
			if n > best and b.position.distance_to(m.home) < 260.0:
				best = n
				prey = b
	m.chase = m.chase + t if prey else 0.0
	if prey == null:
		m.prey = 0
		if wet and m.full < 70.0 and _fish(a): return
		if m.do != "lurk" or rng.randf() < t * 0.05:      # another place in the same water
			var p: Vector2 = m.home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, 120.0)
			m.do = "lurk"
			if _water(p) and main.island.can_drink(p):
				m.do = "go"
				m.to = p
				m.pace = s.walk
		if wet and rng.randf() < t * 0.12: main.mod.fx.everywhere("burst", "bubble", a.position, Vector2.UP, 0.6)
		return
	if m.prey != prey.id:
		main.mod.sound.everywhere("splash", a.position, s.voice, 1.6)
		main.mod.fx.everywhere("burst", "splash", a.position, (prey.position - a.position).normalized(), 1.4)
	m.prey = prey.id
	pose(a, 0)
	show(a, "hid", false, false)
	if a.position.distance_to(prey.position) - wide(a) - wide(prey) < maxf(6.0, s.reach - 14.0): _strike(a, prey)
	else:
		m.do = "chase"
		m.to = prey.position
		m.pace = s.run
	if m.chase > s.breath: m.tired = 5.0

func _water(p: Vector2) -> bool: return main.island.ground(p) in [Island.POND, Island.RIVER, Island.SHALLOW, Island.DEEP]

func _diver(s: Dictionary) -> bool:
	return s.clade == "bird" and s.diet == "piscivore" and not s.has("flies")

func _fish(a: Actor) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	if not _water(a.position):
		if _diver(s) and _water(m.home):
			m.do = "go"
			m.to = m.home
			m.pace = s.walk
			return true
		if not s.has("flies"): return false
		if m.do == "go" and m["for"] > 0.0: return true
		var near_water := Vector2.INF
		for i in 8:
			var p := a.position + Vector2.from_angle(i * TAU / 8.0) * 180.0
			if _water(p):
				near_water = p
				break
		if near_water == Vector2.INF:
			var q: Vector3 = main.island.pond_near(a.position)
			if q == Vector3.INF: return false
			near_water = Vector2(q.x, q.y)
			if near_water.distance_to(a.position) > 1400.0 or not _water(near_water): return false
		m.do = "go"
		m.to = near_water
		m.pace = s.run * 0.85
		m["for"] = 4.0
		show(a, "alt", 1, 0)
		return true
	show(a, "alt", 0, 0)
	if m.do != "fish":
		m.do = "fish"
		m["for"] = rng.randf_range(4.0, 9.0)
		pose(a, 3)
	elif m["for"] <= 0.0:
		main.tell_all("swing", a.id)
		main.mod.fx.everywhere("burst", "splash", a.position, a.ahead(), 0.7)
		m.full = minf(160.0, m.full + 70.0)
		calls.say(a, "feeding")
		m.do = "lurk" if s.temper == "ambush" else "idle"
		m["for"] = 1.0
		pose(a, 0)
	return true

## Takes something and runs
func _thief(a: Actor, t: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.carry != "":
		m.do = "flee"
		if m.near > 700.0:
			m.carry = ""
			m.full = 200.0
			show(a, "carry", "", "")
		return m.carry != ""
	if m.full < 40.0 and danger() > 0.0:
		var goal := _prize(a)
		if not goal.is_empty():
			m.do = "go"
			m.to = goal.at
			m.pace = s.run * 0.75
			var watched: bool = main.players().any(func(p: Actor) -> bool: return not p.dead and p.position.distance_to(a.position) < 85.0 and absf(p.ahead().angle_to(a.position - p.position)) < 0.8 and p.moving)
			if watched:
				_flee(a, goal.at, 3.0)
				return true
			if a.position.distance_to(goal.at) < 30.0: steal(a, goal)
			return true
	return _wary(a, t)

## Opportunists take loose food and provisions, leaving other nests alone.
func _prize(a: Actor) -> Dictionary:
	var s := Species.of(a.kind)
	for o: Dictionary in main.mod.objects.near(a.position, 700.0):
		if Objects.KINDS.get(o.kind, {}).has("steal") and s.temper == "thief": return {"at": o.pos, "store": o}
	if s.temper == "thief" and main.dark() < 0.15 and m_hungry(a) < 0.5: return {}
	for p: Actor in main.players():
		if p.dead or p.position.distance_to(a.position) > s.smells * (0.4 if p.traits.get("mud", false) else 1.2): continue
		for item: String in s.get("steals", []):
			if p.bag.get(item, 0) > 0: return {"at": p.position, "from": p, "item": item}
	return {}

func m_hungry(a: Actor) -> float: return clampf(-a.mind.full / 60.0, 0.0, 1.0)

func steal(a: Actor, goal: Dictionary) -> void:
	var got := ""
	if goal.has("store"): got = Objects.KINDS[goal.store.kind].steal.call(goal.store)      # gives the name of what it took, or ""
	elif goal.from.bag.get(goal.item, 0) > 0:
		got = goal.item
		main.give(goal.from, got, -1)
		main.tell_stats(goal.from)
		main.tell(goal.from.id, "note", "-1 %s" % Items.NAMES[got])
	if got == "": return
	a.mind.carry = got
	show(a, "carry", got, "")
	calls.say(a, "feeding")
	_flee(a, goal.at, 6.0)

func drop(a: Actor) -> void:
	main.mod.hunt.lay(a.mind.carry, a.position)
	a.mind.carry = ""
	show(a, "carry", "", "")

func _scavenge(a: Actor, t: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.carry != "": return _thief(a, t)
	var flies: bool = s.has("flies")
	if m.prey != 0 and not flies:      # it was attacked, or found somebody weak
		var b: Actor = main.actors.get(m.prey)
		if b == null or b.dead or b.position.distance_to(a.position) > 420.0 or (b.kind == "player" and calm_player(b)): m.prey = 0
		else:
			if b.position.distance_to(a.position) - wide(a) - wide(b) < maxf(6.0, s.reach - 14.0): _strike(a, b)
			else:
				m.do = "chase"
				m.to = b.position
				m.pace = s.run
			return true
	var body := _body(a, 1400.0 if flies else s.smells)
	var who := _threat(a)
	if body:
		var d := body.position.distance_to(a.position)
		var guard := near(body.position, 150.0).filter(func(b: Actor) -> bool: return b != a and not b.dead and (b.kind == "player" or Species.hunter(b.kind)))
		if flies and (not guard.is_empty() or m.full > 60.0):      # round and round above it
			show(a, "alt", 1, 0)
			m.do = "circle"
			m.to = body.position
			m.slot = 150.0 + absi(a.id) % 5 * 22.0
			m.pace = s.walk * 1.5
			if m.full < 0.0 and rng.randf() < t * 0.12:
				m.do = "go"      # it risks it
				m["for"] = 2.5
			return true
		if m.full < 60.0:
			if not guard.is_empty() and d < 230.0 and s.length_m < 1.8:
				_flee(a, guard[0].position, 4.0)
				return true
			if not guard.is_empty() and d < 230.0 and guard[0].kind == "player" and not flies:      # this one is mine
				m.do = "threat"
				a.face(guard[0].position - a.position)
				pose(a, 2)
				m.mad += t * 1.4
				if m.mad > 5.0 and guard[0].position.distance_to(a.position) < 190.0 and not calm_player(guard[0]): m.prey = guard[0].id
				return true
			_eat_at(a, body)
			return true
	if flies and m.full < 0.0 and danger() > 0.0:
		var goal := _prize(a)
		if not goal.is_empty():
			m.do = "go"
			m.to = goal.at
			m.pace = s.run
			show(a, "alt", 1 if a.position.distance_to(goal.at) > 130.0 else 0, 0)
			if a.position.distance_to(goal.at) < 26.0: steal(a, goal)
			return true
	if not flies and s.length_m >= 1.8 and danger() > 0.0 and who[0] and who[0].kind == "player" and who[0].hp < 50.0 and who[1] > 0.1:      # it follows the weak
		m.prey = who[0].id
		return true
	if who[0] and a.position.distance_to(who[0].position) < s.shy and m.full > -20.0:
		_flee(a, who[0].position, 3.0)
		return true
	return false

## The closest body with something left on it that it can smell or see
func _body(a: Actor, far: float) -> Actor:
	var best: Actor = null
	for b in near(a.position, far):
		if b.kind != "player" and b.dead and b.mind.loot.get("raw_meat", 0) + b.mind.loot.get("organs", 0) > 0:
			var d := a.position.distance_to(b.position)
			if d < far and fire_near(a, b.position).is_empty():
				far = d
				best = b
	return best

func _food(a: Actor) -> bool:
	var b := _body(a, Species.of(a.kind).smells)
	if b == null: return false
	_eat_at(a, b)
	return true

func _eat_at(a: Actor, b: Actor) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	if a.position.distance_to(b.position) > wide(a) + wide(b) + 14.0:
		m.do = "go"
		m.to = b.position
		m.pace = s.walk * 1.7
		if s.has("flies"): show(a, "alt", 1 if a.position.distance_to(b.position) > 160.0 else 0, 0)
		return
	show(a, "alt", 0, 0)
	m.do = "eat"
	a.face(b.position - a.position)
	pose(a, 3)
	m["chew"] = m.get("chew", 0.0) + 0.35
	if m.chew < 9.0: return
	m.chew = 0.0
	m.full = minf(260.0, maxf(m.full, 0.0) + 130.0)
	calls.say(a, "feeding")
	for k: String in ["organs", "raw_meat"]:
		if b.mind.loot.get(k, 0) > 0:
			b.mind.loot[k] -= 1
			if b.mind.loot[k] <= 0: b.mind.loot.erase(k)
			break
	ready(b)

## Nothing left to hunt: it goes where people keep a fire
func _raid(a: Actor) -> bool:
	var best := Vector2.INF
	for p: Actor in main.players():
		var c: Vector2 = p.camp if p.camp != Vector2.INF else p.position
		if best == Vector2.INF or c.distance_to(a.position) < best.distance_to(a.position): best = c
	if best == Vector2.INF or best.distance_to(a.position) > 3000.0 or best.distance_to(a.position) < 180.0: return false
	a.mind.do = "go"
	a.mind.to = best
	a.mind.pace = Species.of(a.kind).walk * 1.4
	return true

# ------------------------------------------------------------ peaceful life
func _needs(a: Actor, t: float) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.has("crossing") and _cross(a): return
	if s.has("flies"): show(a, "alt", 0 if m.do in ["sleep", "brood", "drink", "fish", "forage", "graze", "browse"] else 1, 0)
	if m.do in ["watch", "threat", "chase", "flank", "stalk", "flee", "leave", "back", "shelter"]:
		m.do = "idle"
		m["for"] = 0.5
		pose(a, 0)
	var night: float = main.dark()
	var up: bool = s.awake == "any" or (s.awake == "day" and night < 0.5) or (s.awake == "night" and night > 0.2) or (s.awake == "dusk" and night > 0.05 and night < 0.85)
	if m.do == "sleep":
		m.sleepy -= t
		if (up and m.sleepy <= 0.0 and m.rest > 60.0) or m.wet < 18.0 or m.full < -50.0: wake(a)
		return
	if m["for"] > 0.0: return
	if m.do == "forage":
		var soil: Array = main.mod.nature.at(a.position)
		m.full = minf(140.0, m.full + 7.0 + 18.0 * soil[0] + 10.0 * soil[2])
		calls.say(a, "feeding")
		m.do = "idle"
		pose(a, 0)
	if m.full > 20.0 and m.wet > 22.0 and _brood(a): return
	if m.do == "brood": wake(a)
	var watch: bool = s.temper == "flee" and m.herd != 0 and _sentry(a)
	if (not up and not watch and m.full > -60.0 and rng.randf() < 0.5 or m.rest < 12.0) and m.wet > 12.0:
		m.do = "sleep"
		m.sleepy = rng.randf_range(20.0, 60.0)
		pose(a, 1)
		return
	if m.wet < 30.0:
		var w := _drink(a)
		if w: return
	if s.get("fights", false) and m.male and m.age > Species.GROWN and main.mod.sky.season == Weather.SPRING and m.mated <= 0.0 and rng.randf() < 0.25:
		for b in near(a.position, 260.0):
			if b != a and b.kind == a.kind and not b.dead and b.mind.male and b.mind.age > Species.GROWN and b.mind.panic <= 0.0 and b.mind.mated <= 0.0:
				_duel(a, b)
				return
	pose(a, 0)
	var lead := _leader(a)
	var from: Vector2 = lead.position if lead and lead != a else m.home if m.home != Vector2.INF else a.position
	var loose: float = (90.0 + s.wide * 5.0) if lead and lead != a else 420.0
	var adult := _parent(a)
	if adult:
		from = adult.position
		loose = 60.0 + wide(adult) + wide(a)
	elif m.age >= Species.GROWN: m.mother = 0
	if s.get("roams", false) and lead == a and m.home != Vector2.INF:      # spring brings the herds north, autumn sends them south
		var way := {Weather.AUTUMN: 1.0, Weather.WINTER: 0.4, Weather.SPRING: -1.0}.get(main.mod.sky.season, 0.0) as float
		var next: Vector2 = m.home + Vector2(rng.randf_range(-60.0, 60.0), way * 110.0)
		if main.island.walkable(next) and absf(main.island.climate(next)) < 0.6: m.home = next
	if m.full < -40.0 and s.eats == "plants" and not adult and _graze(a, a.position, loose): return      # hunger comes before company
	if a.position.distance_to(from) > loose:
		if adult or (lead and lead != a) or m.herd != 0 and m.home == from: calls.say(a, "separation")
		m.do = "go"
		m.to = from + Vector2.from_angle(rng.randf() * TAU) * loose * 0.5
		m.pace = s.walk * (1.6 if a.position.distance_to(from) > loose * 2.0 else 1.0)
		m["for"] = rng.randf_range(1.5, 4.0)
		return
	if watch:
		m.do = "watch"
		m["for"] = rng.randf_range(3.0, 6.0)
		a.face(Vector2.from_angle(rng.randf() * TAU))
		return
	var roll := rng.randf()
	var diet: String = s.get("diet", "herbivore" if s.eats == "plants" else "carnivore")
	if m.full < 85.0 and diet == "piscivore" and _fish(a): return
	var small_prey: bool = diet == "carnivore" and s.length_m < 1.5 and m.full < 30.0
	if m.full < 100.0 and (small_prey or diet == "insectivore" or (diet == "omnivore" and roll < 0.45)) and not _water(a.position):
		m.do = "forage"
		m["for"] = rng.randf_range(2.0, 5.0)
		pose(a, 3)
		show(a, "alt", 0, 0)
		return
	if diet in ["herbivore", "omnivore"] and (m.full < 60.0 or m.full < 165.0 and roll < 0.6) and _graze(a, from, loose): return
	if roll < 0.65 and not s.has("flies"):
		m.do = "idle"
		m["for"] = rng.randf_range(1.5, 4.0)
		return
	m.do = "walk"
	m["for"] = rng.randf_range(1.5, 5.0)
	m.way = Vector2.from_angle(rng.randf() * TAU)
	m.pace = s.walk

## An attending adult returns to its own clutch between meals and disturbances.
func _brood(a: Actor) -> bool:
	var s := Species.of(a.kind)
	var m := a.mind
	if m.age < Species.GROWN or m.mated <= 0.0 or s.get("clade", "") not in ["oviraptorosaur", "troodontid", "bird"]: return false
	for o: Dictionary in main.mod.objects.near(a.position, 600.0, "nest"):
		if o.data.kind != a.kind or o.data.eggs <= 0 or o.data.get("owner", "") != "": continue
		if o.data.get("herd", 0) != m.herd or o.pos.distance_to(m.home) > 20.0: continue
		if a.position.distance_to(o.pos) > wide(a) + 10.0:
			m.do = "go"
			m.to = o.pos
			m.pace = s.walk
			m["for"] = 1.0
			pose(a, 0)
		else:
			m.do = "brood"
			m["for"] = 3.0
			show(a, "alt", 0, 0)
			pose(a, 1)
		return true
	return false

## Eats the grass where it stands, or walks to where there is more. Big ones and leaf eaters also take leaves from trees
func _graze(a: Actor, from: Vector2, loose: float) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	var here: float = main.mod.nature.at(a.position)[2]
	var high: bool = s.get("clade", "") in ["sauropod", "titanosaur", "therizinosaur"]
	var leaves := _leaves(a) if high or here <= 0.3 else 0
	if leaves != 0:
		a.face(main.island.things[leaves].pos - a.position)
		m.do = "browse"
		m["for"] = rng.randf_range(4.0, 8.0)
		var size := sqrt(s.mass / 2.0) * float(a.traits.get("size", 1.0))
		m.full = minf(180.0, m.full + main.mod.nature.browse(leaves, 0.016 * m["for"] * size) * GRASS_FOOD / size)
		m.wet = minf(100.0, m.wet + 0.4 * m["for"])      # there is water in green leaves
		calls.say(a, "feeding")
		pose(a, 0 if high else 3)
		return true
	if here > 0.30 or here > 0.10 and m.do == "graze":
		m.do = "graze"
		m["for"] = rng.randf_range(4.0, 8.0)
		bite(a, m["for"])
		if here > 0.5: calls.say(a, "feeding")
		pose(a, 3)
		return true
	var best := maxf(0.10, here - 0.05)
	var to := Vector2.INF
	var far := loose if m.full > -30.0 else 1100.0      # a hungry one leaves its herd for it
	for i in 14:
		var q := (from if m.full > -30.0 else a.position) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * far
		if not main.island.walkable(q): continue
		var good: float = main.mod.nature.at(q)[2] - a.position.distance_to(q) * 0.0004
		if good > best:
			best = good
			to = q
	if to == Vector2.INF: return false
	m.do = "go"
	m.to = to
	m.pace = s.walk
	m["for"] = clampf(a.position.distance_to(to) / s.walk, 1.5, 9.0)
	if m.full <= -30.0: m.home = to
	return true

func _leaves(a: Actor) -> int:      # a tree or bush it can reach, 0 for none
	var s := Species.of(a.kind)
	var high: bool = s.get("clade", "") in ["sauropod", "titanosaur", "therizinosaur"]
	if not high and not s.get("leaves", false) and s.mass < 5.0: return 0
	var reach: float = 28.0 + wide(a) * (2.3 if high else 1.0)
	for id: int in main.island.near(a.position, reach):
		var th: Dictionary = main.island.things[id]
		if th.left <= 0 or main.mod.nature.leaf_of(id) < 0.2: continue
		if high and th.kind in ["tree", "bamboo"]: return id
		if not high and th.kind in ["bush", "reed", "bamboo"]: return id
	return 0

## So many seconds of eating plants. `full` goes up by what it got
func bite(a: Actor, secs: float) -> void:
	var m := a.mind
	var big: float = sqrt(Species.of(a.kind).mass / 2.0) * a.traits.get("size", 1.0)
	var got: float = main.mod.nature.graze(a.position, 0.024 * secs * big)
	if got < 0.012 * secs * big:
		var leaves := _leaves(a)
		if leaves != 0: got += main.mod.nature.browse(leaves, 0.016 * secs * big - got)
	m.full = minf(180.0, m.full + got * GRASS_FOOD / big)
	if rng.randf() < 0.4: main.mod.nature.feed(a.position, 0.010 * big)

func _leader(a: Actor) -> Actor:
	if a.mind.herd == 0: return null
	var best: Actor = null
	for b in near(a.position, 900.0):
		if b.kind == a.kind and not b.dead and b.mind.get("herd", 0) == a.mind.herd and (best == null or b.mind.age > best.mind.age): best = b
	return best

## One of the herd keeps its head up while the others feed; they take turns
func _sentry(a: Actor) -> bool:
	var all := near(a.position, 420.0).filter(func(b: Actor) -> bool: return b.kind == a.kind and not b.dead and b.mind.get("herd", 0) == a.mind.herd and b.mind.age > 1.0)
	if all.size() < 2: return false
	all.sort_custom(func(b: Actor, c: Actor) -> bool: return b.id > c.id)
	return all[int(Time.get_ticks_msec() / 14000) % all.size()] == a

## Look for a reachable bank, even if the nearest new water is the middle
## of a reservoir. An animal cannot walk over a deep pool to reach its goal.
func _river_bank(a: Actor) -> Vector2:
	if not main.mod.has("rivers"): return Vector2.INF
	var target: Vector2 = main.mod.rivers.flow.water_target(a.position)
	if target == Vector2.INF: return target
	var s := Species.of(a.kind)
	if _diver(s) or s.temper == "ambush": return target if _water(target) else Vector2.INF
	if main.island.walkable(target) and main.island.can_drink(target): return target
	var toward := target.direction_to(a.position)
	for span: float in [28.0, 44.0, 64.0, 84.0]:
		for angle: float in [0.0, 0.75, -0.75, 1.5, -1.5, PI]:
			var bank := target + toward.rotated(angle) * span
			if main.island.walkable(bank) and main.island.can_drink(bank): return bank
	return Vector2.INF

## Grazers leave a drying marsh for newly watered land. A nesting adult
## stays with its clutch. Youngsters can follow the adults there.
func _new_banks(a: Actor) -> void:
	var m := a.mind
	if m.has("crossing") or m.do == "brood" or (m.age < Species.GROWN and _parent(a)): return
	if main.mod.rivers.flow.wetland(a.position) > -0.25: return
	var bank := _river_bank(a)
	if bank == Vector2.INF or a.position.distance_to(bank) < wide(a) + 18.0: return
	m.home = bank
	m["crossing"] = calls.time + clampf(a.position.distance_to(bank) / Species.of(a.kind).walk, 6.0, 125.0)
	m.erase("well")

## A crossing is an ordinary need. Fire, hunting, shelter and danger still win.
func _cross(a: Actor) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	var arrived := a.position.distance_to(m.home) < wide(a) + 18.0
	if _diver(s) or s.temper == "ambush": arrived = arrived and _water(a.position)
	if m.crossing < calls.time or arrived or main.mod.rivers.flow.drink(m.home) == 0:
		m.erase("crossing")
		return false
	wake(a)
	m.do = "go"
	m.to = m.home
	m.pace = s.walk * 1.35
	m["for"] = 0.0
	return true

func _drink(a: Actor) -> bool:
	var m := a.mind
	if main.island.can_drink(a.position):
		m.wet = 100.0
		m.erase("well")
		m.erase("well_far")
		m.do = "drink"
		m["for"] = 5.0
		pose(a, 3)
		return true
	if not m.has("well") or m.get("well_for", 0.0) <= 0.0:
		var best := _river_bank(a)
		var q: Vector3 = main.island.pond_near(a.position)
		if q != Vector3.INF and main.island.can_drink(Vector2(q.x, q.y)) and a.position.distance_to(Vector2(q.x, q.y)) < minf(a.position.distance_to(best), 2600.0): best = Vector2(q.x, q.y)
		for i in 16:
			var p := a.position + Vector2.from_angle(TAU * i / 16.0) * 650.0
			if main.island.can_drink(p) and (best == Vector2.INF or a.position.distance_to(best) > 650.0): best = p
		var was: Vector2 = m.get("well", Vector2.INF)
		if was != Vector2.INF and a.position.distance_to(was) > m.get("well_far", INF) - 60.0:      # it did not come closer, something is in the way: another one
			best = Vector2.INF
			for i in 40:
				var p := a.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(100.0, 1500.0)
				if main.island.can_drink(p) and main.island.walkable(p) and (best == Vector2.INF or a.position.distance_to(p) < a.position.distance_to(best) or rng.randf() < 0.3): best = p
		m["well_far"] = a.position.distance_to(best) if best != Vector2.INF else INF
		m["well"] = best
		m["well_for"] = 30.0
		if best == Vector2.INF:
			if main.mod.sky.reserve > 0.6: m.wet = 60.0      # dew and puddles will do while the land is wet
			else: best = _trek(a)
	m.well_for -= 0.4
	if m.well == Vector2.INF: return false
	m.do = "go"
	m.to = m.well
	m.pace = Species.of(a.kind).walk * 1.3
	return true

## No water in sight: it leaves the place it lived in and keeps to one direction until it finds some
func _trek(a: Actor) -> Vector2:
	var m := a.mind
	for i in 48:
		var p := a.position + Vector2.from_angle(i * 2.4) * (1500.0 + i * 70.0)
		if main.island.can_drink(p) and main.island.walkable(p):
			m.home = p
			return p
	var way := float(hash(m.herd if m.herd != 0 else a.id) % 628) / 100.0
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var p := a.position + Vector2.from_angle(way + turn) * 900.0
		if main.island.walkable(p):
			m.home = p
			return p
	return Vector2.INF

func _duel(a: Actor, b: Actor) -> void:
	for k: Array in [[a, b], [b, a]]:
		var m: Dictionary = k[0].mind
		wake(k[0])
		m.do = "fight"
		m["for"] = 9.0
		m.prey = k[1].id
		m.mated = 300.0
	calls.say(a, "territory")

# ------------------------------------------------------------ doing it
func _act(a: Actor, t: float) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.impulse.length_squared() > 0.25:
		var step: Vector2 = m.impulse * (1.0 - exp(-t * 13.0))
		m.impulse -= step
		var from := a.position
		a.position = main.island.slide(from, step.limit_length(21.0), minf(12.0, s.wide), func(p: Vector2) -> bool: return _may(a, p))
		_walls(a, from)
		a.goal = a.position
	m.bite -= t
	if m.stuck > 0.0:
		if not m.strike.is_empty(): _interrupt(a)
		m.stuck -= t
		a.moving = false
		return
	if not m.strike.is_empty():
		_assault(a, t)
		return
	if m.tame.has("rider"):
		main.mod.taming.carried(a)
		return
	match m.do:
		"flee":
			if not go(a, m.way, s.run, t): m.way = m.way.rotated(rng.randf_range(1.0, 2.2))
			if s.has("flies"): show(a, "alt", 1, 0)
			_run_over(a)
			if m.panic <= 0.0 and m.carry == "": m.do = "idle"
		"leave", "walk", "back":
			if m.do == "back":
				var b: Actor = main.actors.get(m.prey)
				go(a, m.way, m.pace, t)
				if b: a.face(b.position - a.position)
			elif not go(a, m.way, m.pace, t): m["for"] = 0.0
		"go", "chase", "stalk", "flank", "shelter":
			if m.do == "chase" and m.prey != 0 and main.actors.has(m.prey):
				var prey: Actor = main.actors[m.prey]
				m.to = prey.position
				if prey.kind != "player": m.to += Vector2.from_angle(prey.mind.dir) * prey.mind.v * clampf(a.position.distance_to(m.to) / 260.0, 0.0, 0.8)      # it cuts the corner
			var d: Vector2 = m.to - a.position
			var near_by: float = 8.0 if m.do in ["go", "shelter"] else 14.0 if m.do == "flank" else s.reach * 0.4 + wide(a)
			if m.to == Vector2.INF or d.length() < near_by: a.moving = false
			else: go(a, d, m.pace, t)
			if m.do == "flank" and not a.moving and main.actors.has(m.prey): a.face(main.actors[m.prey].position - a.position)
		"circle":
			var out: Vector2 = a.position - m.to
			var side := 1.0 if a.id % 2 == 0 else -1.0
			var way := out.normalized().rotated(side * PI / 2.0) + out.normalized() * clampf((m.slot - out.length()) / 40.0, -1.0, 1.0)
			go(a, way, m.pace, t)
		"charge": _run_at(a, t)
		"fight":
			var b: Actor = main.actors.get(m.prey)
			m["for"] -= t
			if b == null or b.dead or b.mind.do != "fight": m.do = "idle"
			else:
				var d := b.position - a.position
				if d.length() > wide(a) + wide(b) + 26.0: go(a, d, s.walk * 1.6, t)
				else:
					a.moving = false
					_face_weapon(a, b)
					if m.bite <= 0.0:
						m.bite = rng.randf_range(1.3, 2.1)
						_show_move(a, Assault.choose(a, d, rng))
						main.mod.sound.everywhere("hit", a.position, clampf(s.voice, 0.75, 1.25), 0.8)
				if m["for"] <= 0.0:
					m.do = "idle"
					var loser := a if rng.randf() < 0.5 else b
					var winner := b if loser == a else a
					winner.mind.do = "idle"
					loser.hp = maxf(5.0, loser.hp - s.hp * 0.12)
					_flee(loser, winner.position, 5.0)
		_: a.moving = false

## Head down and straight on. Whoever stands in the way is thrown aside, unless a braced spear stops it
func _run_at(a: Actor, t: float) -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.lead > 0.0:
		m.lead -= t
		a.moving = false
		a.face(m.way)
		if m.lead <= 0.0: pose(a, 0)
		return
	m["for"] -= t
	if not go(a, m.way, s.run, t, true) or m["for"] <= 0.0:
		m["for"] = 0.0
		m.do = "idle"
		m.tired = 1.6 if not m.bluff else 1.0
		if m.bluff: m.mad = 3.0
		return
	if m.bluff: return
	for b in near(a.position + a.ahead() * wide(a), wide(a) + 26.0):
		if b == a or b.dead or m.hit.has(b.id) or (b.kind == a.kind): continue
		if b.kind == "player" and calm_player(b): continue
		m.hit[b.id] = true
		if main.mod.hunt.braced(b, a):
			m.do = "idle"
			m.tired = 3.0
			m.stuck = 1.4
			return
		_land(a, b, true)

## Something heavy that runs in fear does not look where it goes
func _run_over(a: Actor) -> void:
	var s := Species.of(a.kind)
	if s.mass < 2.0 or a.mind.bite > 0.0 or a.mind.age < 1.0 or a.mind.near > 60.0: return
	for p: Actor in main.players():
		if p.dead or calm_player(p) or p.position.distance_to(a.position) > wide(a) + 10.0 or main.mod.hunt.dodging(p): continue
		if a.mind.way.dot(p.position - a.position) <= 0.0: continue
		a.mind.bite = 2.0
		if main.mod.hunt.block(p, a, true): return
		main.harm(p, s.mass * 1.6, true, {"by": a, "kind": "charge", "part": "chest", "wound": "bruise"})
		main.mod.hunt.push(p, a.mind.way, 50.0)

func _face_weapon(a: Actor, prey: Actor) -> void:
	var d := prey.position - a.position
	a.face(-d if Species.of(a.kind).blow == "tail" else d)

## Starts a move. It goes on in _assault, whatever it thinks meanwhile
func _strike(a: Actor, prey: Actor, move := "") -> void:
	var m := a.mind
	var s := Species.of(a.kind)
	if not m.strike.is_empty(): return
	a.moving = false
	m.do = "strike"
	m["for"] = 0.0
	if m.bite > 0.0:
		_face_weapon(a, prey)
		return
	var d := prey.position - a.position
	if move == "": move = Assault.choose(a, d, rng)
	if move != "sweep" or s.blow == "tail": _face_weapon(a, prey)
	pose(a, 0)
	m.chase = 0.0
	_begin(a, prey, move, 0)
	m.bite = maxf(s.every, m.strike.long + 0.3)
	main.mod.sound.everywhere("charge_" + a.kind, a.position, 1.0, 1.0, a.id)

func _begin(a: Actor, prey: Actor, move: String, count: int) -> void:
	var gap := a.position.distance_to(prey.position) - wide(a) - wide(prey)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	if move == "sweep": side = 1.0 if (-a.ahead()).angle_to(prey.position - a.position) > 0.0 else -1.0
	var far: float = Species.of(a.kind).reach * Assault.MOVES[move].lunge
	a.mind.strike = {"move": move, "t": 0.0, "long": Assault.long(move, a), "id": prey.id, "side": side, "hit": {}, "count": count,
		"lunge": minf(gap + 4.0, 140.0) if move == "pounce" else minf(far, maxf(0.0, gap) + 12.0)}
	_show_move(a, move)

func _show_move(a: Actor, move: String) -> void:
	main.tell_all("swing", [a.id, move, Assault.long(move, a), a.mind.strike.get("side", 1.0)])

## The body goes with the blow, and it lands on whoever is really there
func _assault(a: Actor, t: float) -> void:
	var m := a.mind
	var st: Dictionary = m.strike
	var move: Dictionary = Assault.MOVES[st.move]
	var b: Actor = main.actors.get(st.id)
	var was: float = st.t / st.long
	st.t += t
	var u: float = st.t / st.long
	a.moving = false
	if st.move == "grip":
		_worry(a, b, was, u, t)
		return
	if b and u < move.from and st.move != "sweep":      # it follows the other one only as fast as it can turn
		var turn := 2.6 / pow(Species.of(a.kind).mass, 0.2) * t
		var off := a.ahead().angle_to(b.position - a.position)
		a.face(a.ahead().rotated(clampf(off, -turn, turn)))
	var begin: float = move.from - 0.12
	if st.lunge > 0.0 and u > begin and was < move.to:
		var step: Vector2 = a.ahead() * st.lunge * (minf(u, move.to) - maxf(was, begin)) / (move.to - begin)
		if b == null or a.position.distance_to(b.position) - wide(a) - wide(b) > 1.0 or a.ahead().dot(b.position - a.position) < 0.0:
			var from := a.position
			a.position = main.island.slide(from, step, minf(12.0, wide(a)), func(p: Vector2) -> bool: return _may(a, p))
			_walls(a, from)
			a.goal = a.position
	if st.move == "stomp" and was < move.from and u >= move.from:
		main.mod.fx.everywhere("burst", "dust", a.position + a.ahead() * wide(a), Vector2.UP, 1.6)
		main.mod.fx.everywhere("shake", "", a.position, Vector2.ZERO, minf(0.7, Species.of(a.kind).mass / 40.0))
		main.mod.sound.everywhere("thump", a.position, 0.7, 1.0)
	if u >= move.from and was <= move.to:
		for c: Actor in near(a.position, Species.of(a.kind).reach + wide(a) + 70.0):
			if c == a or c.dead or st.hit.has(c.id) or not (c.id == st.id or c.kind == "player" and m.tame.is_empty()): continue
			var d := c.position - a.position
			if not Assault.touches(a, st.move, clampf(u, move.from, move.to), st.side, d, d.length() - wide(a) - wide(c)): continue
			st.hit[c.id] = true
			var hurts := _land(a, c, false, move.harm)
			if m.strike != st: return      # stopped by a shield
			var s := Species.of(a.kind)
			if hurts and st.move == "snap" and c.id == st.id and not c.dead and s.base in Assault.GRIPS and s.mass >= 4.0 and _mass(c) < s.mass * 0.5 and rng.randf() < 0.45:
				_begin(a, c, "grip", 9)
				return
	if u < 1.0: return
	m.strike = {}
	m.do = "idle"
	# Another one straight after it, if the other is still within reach
	if b and not b.dead and st.count < 2 and st.move in ["snap", "rake", "hook"] and m.stuck <= 0.0 and not (b.kind == "player" and calm_player(b)):
		var gap := a.position.distance_to(b.position) - wide(a) - wide(b)
		if gap < Species.of(a.kind).reach * 0.9 and absf(a.ahead().angle_to(b.position - a.position)) < 1.2 and rng.randf() < 0.5:
			m.do = "strike"
			_begin(a, b, "snap" if st.move == "rake" and Species.of(a.kind).blow == "bite" else st.move, st.count + 1)
			m.bite = maxf(m.bite, m.strike.long + 0.5)

func _mass(c: Actor) -> float: return 1.6 if c.kind == "player" else Anatomy.heft(c)

## It has hold of it, shakes it and throws it aside. A dodge tears loose
func _worry(a: Actor, b: Actor, was: float, u: float, t: float) -> void:
	var st: Dictionary = a.mind.strike
	if b == null or b.dead or main.mod.hunt.dodging(b) or a.position.distance_to(b.position) > wide(a) + wide(b) + Species.of(a.kind).reach + 20.0 or u >= 1.0:
		if b and not b.dead and u >= 1.0:
			var away: Vector2 = a.ahead().rotated(st.side * 0.9)
			if b.kind == "player": main.mod.hunt.push(b, away, 62.0)
			else: b.mind.impulse += away * 40.0 / maxf(1.0, _mass(b))
		a.mind.strike = {}
		a.mind.do = "idle"
		return
	var mouth := a.position + a.ahead() * (wide(a) + wide(b) + 6.0) + a.ahead().orthogonal() * sin(st.t * 17.0) * 7.0
	if b.kind != "player":
		b.position = b.position.lerp(mouth, minf(1.0, t * 9.0)) if _may(b, mouth) else b.position
		b.goal = b.position
		b.mind.stuck = maxf(b.mind.stuck, 0.25)
	elif floori(was * 8.0) < floori(u * 8.0): main.mod.hunt.push(b, (mouth - b.position).normalized(), minf(16.0, mouth.distance_to(b.position)))
	for at: float in [0.35, 0.7]:
		if was < at and u >= at: _land(a, b, false, Assault.MOVES.grip.harm)

func _land(a: Actor, prey: Actor, charge := false, harm := 1.0) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	if prey.dead or (prey.kind == "player" and calm_player(prey)) or prey.traits.get("alt", 0) > 0: return false
	var d := prey.position - a.position
	if d.length() - wide(a) - wide(prey) > s.reach + 10.0: return false
	if s.blow == "tail" and a.ahead().dot(d) > 0.0: return false
	if main.mod.hunt.dodging(prey): return false
	var side := a.ahead().angle_to(d)
	if m.eyes != 3 and rng.randf() < 0.65 and (m.eyes == 0 or (m.eyes == 1 and side > 0.0) or (m.eyes == 2 and side < 0.0)): return false      # it does not see that side
	var n: float = s.damage * lerpf(0.4, 1.0, clampf(m.age / Species.GROWN, 0.0, 1.0)) * (1.0 + 0.06 * m.scars) * rng.randf_range(0.9, 1.1) * harm
	var blow: String = s.blow
	if m.strike.get("move", "") == "sweep": blow = "tail"      # teeth do not come into it
	if prey.kind != "player":
		hurt(prey, n * (1.3 if charge else 1.1), a, {"kind": blow, "sound": "bite" if blow == "bite" else "cut" if blow == "claw" else "club_hit", "part": "leg" if rng.randf() < 0.25 else "body"})
		if prey.dead and s.has("hunts"):
			m.prey = 0
			fewer(prey.kind, prey.position, 0.02)
		return true
	if main.mod.hunt.block(prey, a, charge): return false
	var parts: Array = s.get("parts", ["left_arm", "right_arm", "left_leg", "right_leg", "chest", "belly"])
	var part: String = parts[rng.randi() % parts.size()]
	main.mod.hunt.push(prey, d.normalized() if not charge else m.way, s.get("push", 14.0))
	main.harm(prey, n, true, {"by": a, "kind": blow, "part": part, "wound": s.wound if blow == s.blow else "bruise", "dirt": s.get("dirt", 0.2)})
	if s.mass > 5.0: main.mod.fx.everywhere("shake", "", prey.position, Vector2.ZERO, minf(1.0, s.mass / 12.0))
	if prey.dead:
		m.prey = 0
		m.full = 150.0
		m.bold = minf(0.9, m.bold + 0.15)
	return true

## Walks or flies towards `way`, turning aside at water, walls and trunks. Returns false when it is stuck.
func go(a: Actor, way: Vector2, speed: float, t: float, straight := false) -> bool:
	var m := a.mind
	var s := Species.of(a.kind)
	way = way.normalized() if way.length() > 0.01 else Vector2.RIGHT
	speed *= (1.0 - 0.6 * m.limp) * (0.5 if m.poison > 0.0 else 1.0) * lerpf(0.75, 1.0, clampf(m.age / Species.GROWN, 0.0, 1.0))
	a.running = speed > s.walk * 2.0
	if a.running and m.winded: speed = maxf(s.walk * 1.6, speed * 0.62)      # out of breath
	var tick := minf(t, 0.05 if m.near < 900.0 else 0.26)
	m.went = true
	if s.has("flies") and a.traits.get("alt", 0) > 0:
		_steer(a, way, speed, tick)
		a.position += Vector2.from_angle(m.dir) * m.v * tick
		_moved(a, Vector2.from_angle(m.dir))
		return true
	for turn: float in ([0.0] if straight else [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]):
		var w := way.rotated(turn)
		if not _may(a, a.position + w * (26.0 + s.wide * 0.4)): continue
		var from := a.position
		var off := 0.0
		if m.do == "back": m.v = move_toward(m.v, speed, push_of(s) * tick)      # steps away, eyes on the other
		else:
			off = _steer(a, w, speed * (1.0 if not straight else 1.0 + minf(0.15, 0.02 * s.mass)), tick)
			w = Vector2.from_angle(m.dir)
			if not _may(a, a.position + w * (14.0 + s.wide * 0.4)): m.v = minf(m.v, s.walk * 0.5)      # it is still facing the water or the wall
		var far: float = m.v * tick
		if s.get("tramples", false) and _may(a, a.position + w * far):
			a.position += w * far
			_trample(a)
		else: a.position = main.island.slide(a.position, w * far, minf(12.0, s.wide), func(p: Vector2) -> bool: return _may(a, p))
		if m.near < 900.0: _walls(a, from)
		_moved(a, w)
		if a.position.distance_to(from) > far * 0.15: return true
		m.v *= 0.5
		return off > 0.5
	a.moving = false
	m.v = 0.0
	return false

## Bodies are solid. They are as long as the trunk, so a giant is not a circle. Each gives way by how much lighter it is.
func _apart(a: Actor, t: float) -> void:
	var m := a.mind
	if m.near > 1200.0 or a.dead or a.traits.get("alt", 0) > 0 or a.traits.has("carried") or m.tame.has("rider"): return
	# Who is in the way is looked up a few times a second, the push itself is spread over every frame
	m["look"] = m.get("look", rng.randf() * 0.12) - t
	if m.look <= 0.0:
		m.look = 0.12
		m["give"] = _crowded(a)
	var give: Vector2 = m.get("give", Vector2.ZERO)
	if give == Vector2.ZERO: return
	var step := give.limit_length((70.0 + m.v * 1.3) * t)      # shoved aside, never thrown
	m.give = give - step
	if not _may(a, a.position + step): return
	a.position += step
	a.goal = a.position

## How far it has to move to be clear of the others
func _crowded(a: Actor) -> Vector2:
	var m := a.mind
	var mine := trunk(a)
	var mass: float = Species.of(a.kind).mass * pow(a.traits.get("size", 1.0), 3.0)
	var give := Vector2.ZERO
	for b: Actor in near(a.position, mine[2] + mine[3] + 210.0):
		if b == a or b.kind == "player" or b.dead: continue
		var reach_: float = mine[2] + mine[3] + Species.of(b.kind).wide * 1.5 + Species.of(b.kind).pic[0] * Art.M * 0.2
		if a.position.distance_squared_to(b.position) > reach_ * reach_: continue
		if b.traits.get("alt", 0) > 0 or b.traits.has("carried") or b.mind.is_empty(): continue
		var theirs := trunk(b)
		var room: float = mine[3] + theirs[3]
		if m.prey == b.id or b.mind.prey == a.id: room *= 0.7      # they are at each other
		if m.mother == b.id or b.mind.mother == a.id: room *= 0.6
		var far: float = mine[2] + theirs[2] + room
		if a.position.distance_squared_to(b.position) > far * far: continue
		var two := Geometry2D.get_closest_points_between_segments(mine[0], mine[1], theirs[0], theirs[1])
		var gap: Vector2 = two[0] - two[1]
		if gap.length() >= room: continue
		var way := gap.normalized() if gap.length() > 0.5 else (a.position - b.position).normalized() if a.position != b.position else Vector2.from_angle(a.id * 2.4)
		var weight: float = Species.of(b.kind).mass * pow(b.traits.get("size", 1.0), 3.0)
		give += way * (room - gap.length()) * clampf(weight / (mass + weight), 0.06, 0.94)
	return give

## The two ends of its trunk, half its length and its radius
func trunk(a: Actor) -> Array:
	var s := Species.of(a.kind)
	var size: float = a.traits.get("size", 1.0)
	var half: float = maxf(0.0, s.pic[0] * Art.M * size * 0.15 - s.wide * size * 0.4)
	var along := Vector2.from_angle(a.mind.get("dir", a.aim) if a.mind.get("v", 0.0) > 3.0 else a.aim) * half
	return [a.position - along, a.position + along, half, s.wide * size * 0.8]

## Units a second gained each second. Weight takes longer to get going, and longer to stop
static func push_of(s: Dictionary) -> float: return 165.0 / pow(s.mass, 0.25)

## An animal goes where its body points. The faster and heavier it is, the wider it has to turn,
## and it slows down for a sharp one. Returns how far it still has to turn.
func _steer(a: Actor, way: Vector2, speed: float, t: float) -> float:
	var m := a.mind
	var s := Species.of(a.kind)
	if m.v < 3.0: m.dir = a.view if a.is_processing() else a.aim
	var foot := (250.0 if m.do != "charge" else 150.0) / pow(s.mass, 0.22)
	var quick := minf(clampf(7.0 / sqrt(s.mass * 0.5), 1.3, 6.0), foot / maxf(1.0, m.v))
	var off := angle_difference(m.dir, way.angle())
	m.dir = wrapf(m.dir + clampf(off, -quick * t, quick * t), -PI, PI)
	off = absf(angle_difference(m.dir, way.angle()))
	var want := speed * lerpf(0.22, 1.0, smoothstep(1.7, 0.35, off))
	var push := push_of(s) * (1.5 if m.panic > 0.0 or m.do in ["chase", "charge", "flee"] else 1.0)
	m.v = move_toward(m.v, want, (push if want > m.v else push * 1.5) * t)
	return off

## Nothing this heavy stops at once: a few more steps, shorter and shorter
func _coast(a: Actor, t: float) -> void:
	var m := a.mind
	if m.v <= 0.0 or a.dead: return
	var s := Species.of(a.kind)
	t = minf(t, 0.05 if m.near < 900.0 else 0.26)
	m.v = maxf(0.0, m.v - push_of(s) * (1.7 if m.do != "strike" else 0.9) * t)
	if m.v < s.walk * 0.3 or m.stuck > 0.0 or m.tame.has("rider") or a.traits.has("carried"):
		m.v = 0.0
		return
	var from := a.position
	a.position = main.island.slide(from, Vector2.from_angle(m.dir) * m.v * t, minf(12.0, s.wide), func(p: Vector2) -> bool: return _may(a, p))
	_walls(a, from)
	a.goal = a.position
	a.moving = true
	a.running = m.v > s.walk * 2.0

func _moved(a: Actor, way: Vector2) -> void:
	a.goal = a.position
	a.moving = true
	a.face(way)

func _may(a: Actor, p: Vector2) -> bool:
	var s := Species.of(a.kind)
	if a.mind.has("crossing") and (_diver(s) or s.temper == "ambush"): return _water(p) or main.island.walkable(p)
	if _diver(s): return _water(p)
	if s.temper == "ambush":
		return _water(p) or (p.distance_to(a.mind.home) < 260.0 and main.island.walkable(p))
	return main.island.walkable(p)

func _walls(a: Actor, from: Vector2) -> void:
	for o: Dictionary in main.mod.objects.near(a.position, 90.0):
		var gap: float = main.mod.objects.solid(o)
		if gap <= 0.0: continue
		var away: Vector2 = a.position - o.pos
		if away.length() >= gap + minf(12.0, wide(a)): continue
		var s := Species.of(a.kind)
		if (s.get("smashes", false) or a.mind.do in ["chase", "charge"]) and a.mind.bite <= 0.0 and Objects.KINDS[o.kind].has("hurt"):
			a.mind.bite = s.every
			main.tell_all("swing", a.id)
			Objects.KINDS[o.kind].hurt.call(o, s.damage * 0.8, a)
		var out: Vector2 = o.pos + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * (gap + minf(12.0, wide(a)))
		a.position = out if _may(a, out) else from

## The giants walk through trees
func _trample(a: Actor) -> void:
	if a.mind.age < 1.0 or a.mind.near > 1700.0: return
	for id: int in main.island.near(a.position + a.ahead() * wide(a) * 0.6, wide(a) * 0.8):
		var th: Dictionary = main.island.things[id]
		if th.kind != "tree" or th.left <= 0: continue
		main.tell_all("left", [id, 0, a.position, "trample"])
		if main.island.changed.has(id): main.island.changed[id][1] = Items.THINGS[th.kind].back
		main.mod.sound.everywhere("chop", th.pos, 0.5, 1.6)
		main.mod.fx.everywhere("burst", "leaves", th.pos, Vector2.UP, 1.5)
		noise(th.pos, 500.0, a)
		return

# ------------------------------------------------------------ for others
func closest(a: Actor, kind: String, reach: float) -> Actor:
	var best: Actor = null
	for b in near(a.position, reach):
		if b.kind == kind and not b.dead and b.position.distance_to(a.position) < reach:
			reach = b.position.distance_to(a.position)
			best = b
	return best

func danger_near(p: Vector2) -> float: return main.mod.hunt.danger_near(p)

## Only things left that need a blade
func bare(a: Actor) -> bool:
	return not a.mind.loot.keys().any(func(k: String) -> bool: return k in Hunt.BY_HAND)

func save() -> Dictionary: return {"population": population, "wilds": wilds.save(), "herd": next_herd, "visited": visited.keys()}

## Runs once for title-keyed worlds, including animals sleeping outside
## the active region. 'fire' and 'traps' are learned dangers, not people.
func migrate_memory(m: Dictionary, dormant := true) -> void:
	if dormant and not m.get("tame", {}).get("owner", "").is_empty():
		m.tame.owner = main.characters.owner_id(m.tame.owner)
	for field: String in ["known", "trust"]:
		if not m.has(field) or field == "trust" and not dormant: continue
		var updated := {}
		for who: String in m[field]:
			var key: String = who if field == "known" and who in ["fire", "traps"] else main.characters.owner_id(who)
			if key != "": updated[key] = m[field][who]
		m[field] = updated

func load_from(d: Dictionary) -> void:
	population = d.get("population", {})
	stored = d.get("stored", {})      # as islands kept them before 0.8
	wilds.load_from(d.get("wilds", {}))
	if main.characters.migrating:
		for records: Array in stored.values():
			for record: Array in records:
				if record[1].size() > 7: migrate_memory(record[1][7])
		for a: Actor in main.actors.values():
			if not a.person(): migrate_memory(a.mind, false)
	if d.has("looked"): wilds.looked = d.looked
	for q: Vector2i in d.get("visited", []): visited[q] = true
	next_herd = maxi(next_herd, d.get("herd", 1))

## They slowly forget that they were hunted
func recover(t: float) -> void:
	for r: Vector2i in population.keys():
		for k: String in population[r].keys():
			population[r][k] = minf(1.0, population[r][k] + t / main.DAY * 0.09)
			if population[r][k] >= 1.0: population[r].erase(k)
		if population[r].is_empty(): population.erase(r)
