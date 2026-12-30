class_name Cave extends RefCounted
## The land under the island. Three levels lie far east of it on the same plane, each a net of chambers and passages.
## Level 1 and 2 have the shape of the island, smaller: a walk below is a fifth of the walk above. Level 3 is the Deep.
## Everything follows from the seed, and every spot can be worked out by itself, also beside the game (island.gd's work()).

static var FROM := 200000.0
static var TO := 400000.0
const SCALE := 0.22            # one step below is this many steps above
const GRID := 1600.0           # one chamber in every square of this size
static var MID := [Vector2.ZERO, Vector2(240000, 0), Vector2(304000, 0), Vector2(352000, 0)]
static var HALF := [0, 18, 18, 5]   # squares from the middle to the rim
const FACE := 74.0             # how high rock walls stand
const STEP := 10.0             # facts for drawing are this far apart
const PAD := 12                # and reach this many steps past the chunk
const SIDE := 81 + PAD * 2

enum { STONE, CRYSTAL, FUNGUS, ICE, LAVA, BONES, LAKE, DEEP }
const TITLES := ["Stone passages", "Crystal halls", "Fungus forest", "Ice cave", "Lava tubes", "Bone pits", "Sunken lake", "The Deep"]
const COLD := [0.34, 0.36, 0.30, 0.68, -0.55, 0.34, 0.37, -0.06]      # climate, so 10 degrees in plain rock

var number := 0
var bend := FastNoiseLite.new()
var blobs := FastNoiseLite.new()
var sorts := FastNoiseLite.new()
var streams := FastNoiseLite.new()
var above: Callable            # height of the island at a spot
var damp: Callable             # its water
var cold: Callable             # its climate
var stands: Callable           # can one stand there
var start := Vector2.ZERO
var first := Vector2i.ZERO     # the square under the first beach, which always has a way in
var gates := []                # squares of level 2 with a shaft to the Deep
var ways := {}                 # what is known so far; only for the game itself, not for work()
var near_shapes := {}
var lock := Mutex.new()

## The caves of a boundless world reach as far as its land, and lie beyond its last sea
static func lay(boundless: bool) -> void:
	Island.wide = boundless
	Island.deep = 1015000.0 if boundless else 199000.0
	FROM = 1020000.0 if boundless else 200000.0
	TO = 1500000.0 if boundless else 400000.0
	MID = [Vector2.ZERO, Vector2(1260000, -290000), Vector2(1260000, 290000), Vector2(1260000, 0)] if boundless else [Vector2.ZERO, Vector2(240000, 0), Vector2(304000, 0), Vector2(352000, 0)]
	HALF = [0, 139, 139, 5] if boundless else [0, 18, 18, 5]

func _init(island: Island, world_seed: int) -> void:
	number = world_seed
	above = island.height
	damp = func(p: Vector2) -> float: return 0.0
	if island is World: damp = island.river
	cold = island.climate
	stands = island.walkable
	start = island.start
	var i := 40
	for n: Array in [[bend, 1.0 / 330.0, 3], [blobs, 1.0 / 210.0, 2], [sorts, 0.13, 1], [streams, 1.0 / 9000.0, 2]]:
		n[0].seed = world_seed + i
		n[0].frequency = n[1]
		n[0].fractal_octaves = n[2]
		i += 7
	first = Vector2i((start * SCALE / GRID).floor())
	first = first.clampi(-HALF[1] + 1, HALF[1] - 1)
	for k in 4:
		var a := (k + chance(1, Vector2i(k, 0), 90)) * TAU / 4.0
		gates.append(Vector2i((Vector2.from_angle(a) * (3.0 + 7.0 * chance(1, Vector2i(k, 1), 91))).round()))

# ------------------------------------------------------------ squares, chambers, passages
func zone(p: Vector2) -> bool: return p.x > FROM and p.x < TO
func level(p: Vector2) -> int:
	if not zone(p): return 0
	if Island.wide: return 1 if p.y < -30000.0 else 2 if p.y > 30000.0 else 3
	return 1 if p.x < 272000.0 else 2 if p.x < 340000.0 else 3
func square(p: Vector2) -> Vector2i: return Vector2i(((p - MID[level(p)]) / GRID).floor())
func inside(l: int, c: Vector2i) -> bool: return Vector2(c).length() <= HALF[l] + 0.5

## A number from 0 to 1 that always belongs to this square
func chance(l: int, c: Vector2i, what: int) -> float:
	return float(hash([number, l, c.x, c.y, what]) & 0xfffff) / 1048575.0

func sort_of(l: int, c: Vector2i) -> int:
	if l == 3: return DEEP
	if chance(l, c, 1) < 0.09: return LAKE
	var n := sorts.get_noise_3d(c.x, c.y, l * 40.0)
	if l == 1:
		if c == first: return STONE
		if cold.call((Vector2(c) + Vector2(0.5, 0.5)) * GRID / SCALE) > 0.30 and n > -0.25: return ICE
		return FUNGUS if n > 0.22 else BONES if n < -0.30 else CRYSTAL if chance(l, c, 2) < 0.07 else STONE
	return CRYSTAL if n > 0.20 else LAVA if n < -0.20 else FUNGUS if chance(l, c, 2) < 0.14 else BONES if chance(l, c, 2) > 0.88 else STONE

func middle(l: int, c: Vector2i) -> Vector2:
	return MID[l] + (Vector2(c) + Vector2(0.32 + 0.36 * chance(l, c, 3), 0.32 + 0.36 * chance(l, c, 4))) * GRID

func radius(l: int, c: Vector2i, sort: int) -> float:
	var r := chance(l, c, 5)
	return 900.0 if sort == DEEP else 430.0 + 110.0 * r if sort in [LAKE, LAVA] else 250.0 + 230.0 * r * r

func low(l: int, c: Vector2i) -> float: return 1.0 if l == 3 or c == first else 0.12 + 0.95 * chance(l, c, 6)      # the lowest fill with water first

## Every chamber has one passage that leads towards the middle, so they all hang together
func inward(l: int, c: Vector2i) -> Vector2i:
	if c == Vector2i.ZERO: return c
	if c.x == 0: return c - Vector2i(0, signi(c.y))
	if c.y == 0: return c - Vector2i(signi(c.x), 0)
	return c - (Vector2i(signi(c.x), 0) if chance(l, c, 7) < 0.5 else Vector2i(0, signi(c.y)))

## 0 rock, 1 a passage that has to be there, 2 one that is there by chance. `b` is the square east or south of `a`
func passage(l: int, a: Vector2i, b: Vector2i) -> int:
	if not inside(l, a) or not inside(l, b): return 0
	if l == 3 or inward(l, a) == b or inward(l, b) == a: return 1
	return 2 if chance(l, a, 10 + b.x - a.x) < 0.22 else 0

func exits(l: int, c: Vector2i) -> int:
	var n := 0
	for w: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]: n += int(passage(l, c, c + w) > 0) + int(passage(l, c - w, c) > 0)
	return n

func has_ledge(l: int, a: Vector2i, b: Vector2i) -> bool: return b.y > a.y and passage(l, a, b) == 2 and chance(l, a, 14) < 0.7

func turn_of(l: int, a: Vector2i, b: Vector2i) -> Vector2:
	var p := middle(l, a)
	var q := middle(l, b)
	return (p + q) * 0.5 + (q - p).orthogonal().normalized() * (chance(l, a, 12 + b.x - a.x) - 0.5) * (120.0 if has_ledge(l, a, b) else 480.0)

func cracked(l: int, a: Vector2i, b: Vector2i) -> bool: return l < 3 and a != first and b != first and chance(l, a, 16 + b.x - a.x) < 0.20

## Bad air that never clears, in a few dead ends
func foul(l: int, c: Vector2i) -> bool: return l < 3 and c != first and exits(l, c) == 1 and chance(l, c, 18) < 0.4

## All chambers and passages that touch a part of the land. Each one: [from, to, how wide, chamber?, square, square, cracked]
func shapes_in(r: Rect2) -> Array:
	var l := level(r.get_center())
	if l == 0: return []
	var list := []
	var a := Vector2i(((r.position - MID[l]) / GRID).floor()) - Vector2i.ONE
	var b := Vector2i(((r.end - MID[l]) / GRID).floor()) + Vector2i.ONE
	var wide := r.grow(150.0)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var c := Vector2i(x, y)
			if not inside(l, c): continue
			var sort := sort_of(l, c)
			var m := middle(l, c)
			var size := radius(l, c, sort)
			if wide.grow(size).has_point(m): list.append([m, m, size, true, c, c, false])
			for w: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if passage(l, c, c + w) == 0: continue
				var t := turn_of(l, c, c + w)
				var n := middle(l, c + w)
				var thick := 46.0 + 44.0 * chance(l, c, 20 + w.x)
				var bad := cracked(l, c, c + w)
				for k: Array in [[m, t, c, c + w], [t, n, c, c + w]]:
					if wide.grow(thick).intersects(Rect2(k[0], Vector2.ZERO).expand(k[1]).grow(1.0)): list.append([k[0], k[1], thick, false, c, c + w, bad])
	return list

func warp(p: Vector2) -> Vector2: return p + Vector2(bend.get_noise_2d(p.x, p.y), bend.get_noise_2d(p.x + 5000.0, p.y)) * 95.0

## How much room there is (below 0 is rock), and which chamber or passage that belongs to
func open(p: Vector2, shapes: Array) -> Array:
	var q := warp(p)
	var room := -INF
	var hall := -INF
	var s: Array = []
	var h: Array = []
	for k: Array in shapes:
		var d: Vector2 = k[1] - k[0]
		var e: Vector2 = q - k[0]
		if k[3]:
			var n: float = k[2] - e.length()
			if n > hall:
				hall = n
				h = k
		else:
			var n: float = k[2] - (e - d * clampf(e.dot(d) / d.length_squared(), 0.0, 1.0)).length()
			if n > room:
				room = n
				s = k
	# pillars, but never near the walls, in the middle or in the way of a passage
	if hall > 100.0: hall = minf(hall, maxf((0.30 - blobs.get_noise_2dv(p)) * 420.0, maxf(200.0 - hall, 230.0 - (h[2] - hall))))
	return [hall, h] if hall >= room else [room, s]

## Lakes and rivers, or lava: below 0 is dry
func pools(p: Vector2, l: int, c: Vector2i) -> float:
	var best := -1.0
	var sort := sort_of(l, c)
	if sort == LAKE: best = 1.0 - warp(p).distance_to(middle(l, c)) / (radius(l, c, sort) * 0.52)
	elif sort == LAVA:
		var at := middle(l, c) + Vector2.from_angle(chance(l, c, 22) * TAU) * radius(l, c, sort) * 0.55
		best = 1.0 - warp(p).distance_to(at) / (60.0 + 50.0 * chance(l, c, 23))
	if l != 2 and sort != LAVA: best = maxf(best, stream(p))
	return clampf(best, -1.0, 1.0)

func stream(p: Vector2) -> float: return clampf(1.0 - absf(streams.get_noise_2dv(p)) / 0.011, -1.0, 0.30)

## Which way the river runs here
func flow(p: Vector2) -> Vector2:
	if stream(p) <= 0.0: return Vector2.ZERO
	var n := streams.get_noise_2dv(p)
	return Vector2(streams.get_noise_2d(p.x + 40.0, p.y) - n, streams.get_noise_2d(p.x, p.y + 40.0) - n).orthogonal().normalized()

# ------------------------------------------------------------ what the game asks
func shapes_at(p: Vector2) -> Array:
	var c := Vector2i((p / Island.CHUNK).floor())
	lock.lock()
	var known: Variant = near_shapes.get(c)
	lock.unlock()
	if known != null: return known
	var list := shapes_in(Rect2(Vector2(c) * Island.CHUNK, Vector2.ONE * Island.CHUNK))
	lock.lock()
	if near_shapes.size() > 160: near_shapes.clear()
	near_shapes[c] = list
	lock.unlock()
	return list

func room(p: Vector2) -> float: return open(p, shapes_at(p))[0]

func walkable(p: Vector2) -> bool:
	if room(p) < 12.0: return false
	var l := level(p)
	var c := square(p)
	return pools(p, l, c) < (0.0 if sort_of(l, c) == LAVA else 0.32)

func wet(p: Vector2) -> float:
	var c := square(p)
	return -1.0 if sort_of(level(p), c) == LAVA else pools(p, level(p), c)

func lava(p: Vector2) -> float:
	var c := square(p)
	return pools(p, level(p), c) if sort_of(level(p), c) == LAVA else -1.0

func biome(p: Vector2) -> int: return sort_of(level(p), square(p))
## The same in the words of world3.gd. Walls, crystals and water are drawn by cave_view.gd
func land(p: Vector2) -> String: return "cave_lava" if lava(p) > 0.0 else "cave_moss" if biome(p) == FUNGUS else "cave_floor"
func climate(p: Vector2) -> float: return COLD[biome(p)] if level(p) == 3 else lerpf(COLD[biome(p)], 0.34, smoothstep(400.0, 760.0, p.distance_to(middle(level(p), square(p)))))

## Sand by the water, bare floor everywhere else: too low for grass and animals of the surface. In the Deep both live
func ground_height(p: Vector2) -> float: return 0.04 if level(p) < 3 or p.distance_to(MID[3]) > GRID * 7.0 else clampf(room(p) / 420.0, 0.03, 0.4)
func wood(p: Vector2) -> float: return blobs.get_noise_2dv(p * 0.4) if level(p) == 3 else -1.0

func lowness(p: Vector2) -> float:
	var k: Array = open(p, shapes_at(p))[1]
	return 1.0 if k.is_empty() else _low(p, k, level(p))
func _low(p: Vector2, k: Array, l: int) -> float:
	var a := low(l, k[4])
	if k[3]: return a
	var m := middle(l, k[4])
	var n := middle(l, k[5])
	return lerpf(a, low(l, k[5]), clampf(p.distance_to(m) / (p.distance_to(m) + p.distance_to(n)), 0.0, 1.0))

## 0 to 1: how likely the roof is to come down here
func crack(p: Vector2, shapes: Array = shapes_at(p)) -> float:
	var best := 0.0
	for k: Array in shapes:
		if k[6]: best = maxf(best, 1.0 - p.distance_to(turn_of(level(p), k[4], k[5])) / 190.0)
	return best

## Steps in the rock: {"id", "left", "right" (where it meets the walls), "y", "high" (metres)}. North of it is up
func ledges_near(p: Vector2, far: float) -> Array:
	var l := level(p)
	if l == 0 or l == 3: return []
	var list := []
	var c := square(p)
	for x in range(-1, 2):
		for y in range(-1, 2):
			var a := c + Vector2i(x, y)
			if not has_ledge(l, a, a + Vector2i(0, 1)): continue
			var e := _ledge(l, a)
			if not e.is_empty() and Vector2((e.left + e.right) * 0.5, e.y).distance_to(p) < far + (e.right - e.left) * 0.5: list.append(e)
	return list

func _ledge(l: int, a: Vector2i) -> Dictionary:
	var k := Vector3i(a.x, a.y, l)
	if ways.has(k): return ways[k]
	var m := turn_of(l, a, a + Vector2i(0, 1))
	m -= warp(m) - m
	for i in 12:
		if room(m) > 25.0: break
		m += Vector2(18.0 * (i + 1) * (1 if i % 2 else -1), 0)
	if room(m) <= 25.0:
		ways[k] = {}
		return {}
	var x := m.x
	var z := m.x
	while room(Vector2(x, m.y)) > 0.0 and x > m.x - 400.0: x -= 8.0
	while room(Vector2(z, m.y)) > 0.0 and z < m.x + 400.0: z += 8.0
	ways[k] = {"id": "%d:%d:%d" % [l, a.x, a.y], "left": x, "right": z, "y": m.y, "high": 3.0 + roundf(5.0 * chance(l, a, 24))}
	return ways[k]

# ------------------------------------------------------------ ways in, out, up and down
## Where somebody arrives in a chamber: beside the middle, or on the shore when that is water
func landing(l: int, c: Vector2i, side: float) -> Vector2:
	var sort := sort_of(l, c)
	var m := middle(l, c)
	var want := m + (Vector2(side * 0.5, 0.86) * radius(l, c, sort) * 0.72 if sort == LAKE else Vector2(side * 84.0, -30.0))
	for i in 90:
		var p := want + Vector2.from_angle(i * 2.4) * i * 5.0
		if room(p) > 30.0 and pools(p, l, c) < -0.05: return p
	return m

func has_link(c: Vector2i) -> bool: return inside(1, c) and chance(1, c, 30) < 0.13 and c != first

## The mouth of a cave on the surface in this square, or INF
func mouth(c: Vector2i) -> Vector2:
	if not inside(1, c) or (c != first and chance(1, c, 31) > 0.6): return Vector2.INF
	var best := Vector2.INF
	var top := 0.13
	for i in 26:
		var p := (Vector2(c) + Vector2(0.1 + 0.8 * chance(1, c, 40 + i), 0.1 + 0.8 * chance(1, c, 70 + i))) * GRID / SCALE
		if c == first: p = start + Vector2.from_angle(chance(1, c, 40 + i) * TAU) * (800.0 + 70.0 * i)
		var h: float = above.call(p)
		if c == first and h > 0.15 and best != Vector2.INF: break      # the first one is simply the closest
		if h <= top or damp.call(p) > -0.6 or not stands.call(p) or not stands.call(p + Vector2(0, 45)): continue
		if [Vector2(90, 0), Vector2(-90, 0), Vector2(0, 90), Vector2(0, -90)].any(func(o: Vector2) -> bool: return above.call(p + o) < 0.1): continue
		top = h
		best = p
	return best

## Every way that starts or ends in a square of level 1: {"id", "sort", "a", "b"}; a is the upper end. Sorts: mouth, slope, shaft, gate
func ways_of(c: Vector2i) -> Array:
	if ways.has(c): return ways[c]
	var list := []
	var m := mouth(c)
	if m != Vector2.INF: list.append({"id": "m%d:%d" % [c.x, c.y], "sort": "mouth", "a": m, "b": landing(1, c, -1.0)})
	if has_link(c): list.append({"id": "s%d:%d" % [c.x, c.y], "sort": "slope" if chance(1, c, 32) < 0.55 else "shaft", "a": landing(1, c, 1.0), "b": landing(2, c, -1.0)})
	var g := gates.find(c)
	if g >= 0: list.append({"id": "g%d" % g, "sort": "gate", "a": landing(2, c, 1.0), "b": landing(3, Vector2i((Vector2.from_angle(g * TAU / 4.0 + 0.6) * 2.6).round()), 1.0)})
	ways[c] = list
	return list

## The ends of ways close to a spot, nearest first: {"way", "down", "at", "to"}
func ends_near(p: Vector2, far: float) -> Array:
	var l := level(p)
	var c := Vector2i((p * SCALE / GRID).floor()) if l == 0 else square(p)
	var some := []
	for x in range(-1, 2):
		for y in range(-1, 2): some.append(c + Vector2i(x, y))
	if l == 0 and not some.has(first): some.append(first)
	if l == 3: some = gates
	var list := []
	for s: Vector2i in some:
		for w: Dictionary in ways_of(s):
			for down: bool in [true, false]:
				var at: Vector2 = w.a if down else w.b
				if at.distance_to(p) <= far: list.append({"way": w, "down": down, "at": at, "to": w.b if down else w.a})
	list.sort_custom(func(m: Dictionary, n: Dictionary) -> bool: return m.at.distance_squared_to(p) < n.at.distance_squared_to(p))
	return list

# ------------------------------------------------------------ what lies around. Everything below also runs beside the game
const ODDS := {      # by the walls, then out on the floor
	STONE: [{"stalagmite": 0.20, "coal": 0.05, "flint": 0.05, "copper_ore": 0.045, "salt": 0.02, "glowcap": 0.012}, {"stalagmite": 0.035, "flint": 0.012, "bones": 0.004}],
	CRYSTAL: [{"crystal": 0.26, "salt": 0.08, "iron_ore": 0.05, "stalagmite": 0.06}, {"crystal": 0.07, "stalagmite": 0.03}],
	FUNGUS: [{"glowcap": 0.22, "clay": 0.06, "stalagmite": 0.05}, {"giantcap": 0.14, "glowcap": 0.10}],
	ICE: [{"icespike": 0.28, "copper_ore": 0.03, "flint": 0.03}, {"icespike": 0.07}],
	LAVA: [{"iron_ore": 0.12, "coal": 0.06, "flint": 0.06, "stalagmite": 0.05}, {"iron_ore": 0.02, "stalagmite": 0.02}],
	BONES: [{"bones": 0.15, "stalagmite": 0.10, "flint": 0.05}, {"bones": 0.12, "stalagmite": 0.02}],
	LAKE: [{"clay": 0.12, "stalagmite": 0.12, "glowcap": 0.06, "salt": 0.03}, {"clay": 0.05, "glowcap": 0.03}],
	DEEP: [{"glowcap": 0.14, "crystal": 0.10, "clay": 0.04, "bush": 0.08}, {"tree": 0.10, "giantcap": 0.09, "bush": 0.06, "tuft": 0.10, "glowcap": 0.04, "bones": 0.006}],
}
func things_of(c: Vector2i) -> Array:
	var l := level((Vector2(c) + Vector2(0.5, 0.5)) * Island.CHUNK)
	var shapes := shapes_in(Rect2(Vector2(c) * Island.CHUNK, Vector2.ONE * Island.CHUNK))
	var list := []
	if shapes.is_empty(): return list
	var taken := []
	for y in 8:
		for x in 8:
			var here := Vector2i(c.x * 8 + x, c.y * 8 + y)
			var p := (Vector2(here) + Vector2(0.15 + 0.7 * chance(l, here, 50), 0.15 + 0.7 * chance(l, here, 51))) * 100.0
			var o: Array = open(p, shapes)
			if o[0] < 14.0: continue
			var s := Vector2i(((p - MID[l]) / GRID).floor())
			var sort := sort_of(l, s)
			var w := pools(p, l, s)
			var roll := chance(l, here, 52)
			var kind := ""
			if w > 0.02:
				if w > 0.05 and w < 0.32 and sort != LAVA and roll < 0.22: kind = "cave_fish"
			elif w < -0.12:
				if p.distance_to(middle(l, s)) < 130.0 and l < 3: continue      # room for ladders and people
				var odds: Dictionary = ODDS[sort][0 if o[0] < 62.0 else 1]
				for k: String in odds:
					roll -= odds[k]
					if roll < 0.0:
						kind = k
						break
			if kind == "" or (not o[1][3] and o[0] > 26.0 and Items.THINGS[kind].has("solid")): continue      # keep passages free
			if taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < 52.0): continue
			taken.append(p)
			list.append([((c.x + 512) * 1024 + c.y + 512) * 256 + y * 16 + x, {"kind": kind, "pos": p, "left": Items.THINGS[kind].left, "climate": COLD[sort]}])
	return list

const GLOWS := {"glowcap": [Color(0.20, 0.85, 0.75), 95.0, 0.75], "giantcap": [Color(0.30, 0.65, 0.95), 190.0, 0.8], "crystal": [Color(0.55, 0.45, 1.0), 120.0, 0.55], "icespike": [Color(0.45, 0.70, 0.90), 110.0, 0.16]}

## All a chunk needs to be drawn
func picture_of(c: Vector2i) -> Dictionary:
	var corner := Vector2(c) * Island.CHUNK
	var l := level(corner + Vector2.ONE)
	var shapes := shapes_in(Rect2(corner, Vector2.ONE * Island.CHUNK).grow(PAD * STEP))
	if shapes.is_empty(): return {}
	var facts := PackedFloat32Array()      # room, how low, water, cracks
	facts.resize(SIDE * SIDE * 4)
	var kinds := PackedByteArray()         # crystal, fungus, ice, lava
	kinds.resize(SIDE * SIDE * 4)
	var i := 0
	var sorts_of := {}
	for y in SIDE:
		for x in SIDE:
			var p := corner + Vector2(x - PAD, y - PAD) * STEP
			var o := open(p, shapes)
			var s := Vector2i(((p - MID[l]) / GRID).floor())
			facts[i] = clampf(o[0] / 100.0, -2.0, 4.0)
			facts[i + 1] = 1.0 if o[1].is_empty() else _low(p, o[1], l)
			facts[i + 2] = pools(p, l, s) if o[0] > -60.0 else -1.0
			facts[i + 3] = crack(p, shapes) if o[0] > -60.0 else 0.0
			if not sorts_of.has(s): sorts_of[s] = [sort_of(l, s), middle(l, s)]
			var sort: int = sorts_of[s][0]
			if sort in [CRYSTAL, FUNGUS, ICE, LAVA]: kinds[i + sort - 1] = int(255.0 * smoothstep(800.0, 480.0, p.distance_to(sorts_of[s][1])))
			i += 4
	# light that is always there: fungus, crystals, lava. Coarse, it is soft anyway
	var lamps := []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for t: Array in things_of(c + Vector2i(x, y)):
				if GLOWS.has(t[1].kind): lamps.append([t[1].pos] + GLOWS[t[1].kind])
	for s: Vector2i in sorts_of:
		if sorts_of[s][0] == LAVA:
			var at: Vector2 = sorts_of[s][1] + Vector2.from_angle(chance(l, s, 22) * TAU) * radius(l, s, LAVA) * 0.55
			lamps.append([at, Color(1.0, 0.36, 0.08), 300.0, 1.5])
	var small := 21
	var glow := PackedFloat32Array()
	glow.resize(small * small * 4)
	i = 0
	for y in small:
		for x in small:
			var p := corner + Vector2(x, y) * 40.0
			var sum := Color(0, 0, 0, 0)
			for k: Array in lamps:
				var d: float = p.distance_squared_to(k[0]) / (k[2] * k[2])
				if d < 6.0: sum += k[1] * (k[3] * pow(1.0 - d / 6.0, 2.0) / (1.0 + d * 2.2))
			var s := Vector2i(((p - MID[l]) / GRID).floor())
			glow[i] = sum.r
			glow[i + 1] = sum.g
			glow[i + 2] = sum.b
			glow[i + 3] = smoothstep(620.0, 250.0, p.distance_to(middle(l, s))) if foul(l, s) else 0.0
			i += 4
	return {"facts": _image(facts, SIDE), "kinds": Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, kinds), "glow": _image(glow, small), "deep": l == 3, "walls": _walls(facts)}

static func _image(d: PackedFloat32Array, side: int) -> Image:
	var img := Image.create_from_data(side, side, false, Image.FORMAT_RGBAF, d.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	return img

## Lines that stop light: the edges of solid rock, set back so that the faces of walls are still lit
func _walls(facts: PackedFloat32Array) -> Array:
	var side := 41      # every second fact, so 20 units apart
	var v := PackedFloat32Array()
	v.resize(side * side)
	for y in side:
		for x in side:
			var at := (y * 2 + PAD) * SIDE + x * 2 + PAD
			v[y * side + x] = maxf(facts[at * 4], maxf(facts[(at + SIDE * 4) * 4], facts[(at + SIDE * 8) * 4])) + 0.24
	var joins := {}      # half-way point -> the points it is tied to
	for y in side - 1:
		for x in side - 1:
			var a := v[y * side + x]
			var b := v[y * side + x + 1]
			var d := v[(y + 1) * side + x]
			var e := v[(y + 1) * side + x + 1]
			var cut := []
			if (a > 0.0) != (b > 0.0): cut.append(Vector2i(x * 2 + 1, y * 2))
			if (b > 0.0) != (e > 0.0): cut.append(Vector2i(x * 2 + 2, y * 2 + 1))
			if (d > 0.0) != (e > 0.0): cut.append(Vector2i(x * 2 + 1, y * 2 + 2))
			if (a > 0.0) != (d > 0.0): cut.append(Vector2i(x * 2, y * 2 + 1))
			for k in range(0, cut.size() - 1, 2):
				joins.get_or_add(cut[k], []).append(cut[k + 1])
				joins.get_or_add(cut[k + 1], []).append(cut[k])
	var lines := []
	while not joins.is_empty():
		var from: Vector2i = joins.keys()[0]
		for k: Vector2i in joins:
			if joins[k].size() == 1:
				from = k
				break
		var line := PackedVector2Array()
		var n := 0
		while true:
			var next: Array = joins.get(from, [])
			if n % 3 == 0 or next.is_empty(): line.append(Vector2(from) * 10.0)
			n += 1
			if next.is_empty():
				joins.erase(from)
				break
			var to: Vector2i = next.pop_back()
			if next.is_empty(): joins.erase(from)
			joins[to].erase(from)
			if joins[to].is_empty():
				line.append(Vector2(to) * 10.0)
				joins.erase(to)
				break
			from = to
		if line.size() > 1: lines.append(line)
	return lines

## The spot on the island above, for maps and weather
func surface(p: Vector2) -> Vector2: return p if not zone(p) else (p - MID[level(p)]) / SCALE
