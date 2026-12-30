class_name World extends Island
## A land about ten kilometres across: snow in the north, dry plains in the south, forests, lakes and rivers.
## Every piece can be worked out by itself, in any order, and always comes out the same.

const REACH := 130000.0       # from the middle to roughly the coast
const POOL := 1600.0          # at most one pond in every square of this size, never across its edge
const GRID := 16              # places for a thing along each side of a chunk
const OFFSET := 512

var coast := FastNoiseLite.new()
var lakes := FastNoiseLite.new()
var rivers := FastNoiseLite.new()
var regions := FastNoiseLite.new()
var weather := FastNoiseLite.new()
var number := 0
var pools := {}               # ponds looked up so far, by several threads: only with pools_lock
var pools_lock := Mutex.new()
var known := {}

func make(world_seed: int) -> void:
	sort = 2
	Cave.lay(false)
	number = world_seed
	edge = REACH * 1.2
	var i := 0
	for n: Array in [[land, 0.0011, 4], [woods, 0.0022, 2], [coast, 1.0 / 60000.0, 4], [lakes, 1.0 / 15000.0, 3], [rivers, 1.0 / 17000.0, 4], [regions, 1.0 / 13000.0, 2], [weather, 1.0 / 45000.0, 3]]:
		n[0].seed = world_seed + i * 101
		n[0].frequency = n[1]
		n[0].fractal_octaves = n[2]
		i += 1
	_find_start()

## How far inside the coast, more or less
func inland(p: Vector2) -> float: return REACH * (0.80 + 0.32 * coast.get_noise_2dv(p)) - p.length()

func height(p: Vector2) -> float:
	if cave and cave.zone(p): return cave.ground_height(p)
	return clampf(inland(p) / 3500.0, -1.0, 1.0) * 0.45 - smoothstep(0.34, 0.50, lakes.get_noise_2dv(p)) * 0.95 + land.get_noise_2dv(p) * 0.55

func ground_height(p: Vector2) -> float: return height(p)
func wood(p: Vector2) -> float: return cave.wood(p) if cave and cave.zone(p) else woods.get_noise_2dv(p) + regions.get_noise_2dv(p) * 0.75 - 0.04
func climate(p: Vector2) -> float: return cave.climate(p) if cave and cave.zone(p) else weather.get_noise_2dv(p) * 0.8 - p.y / REACH * 0.75

func river(p: Vector2) -> float: return clampf(1.0 - absf(rivers.get_noise_2dv(p)) / 0.010, -1.0, 0.35)

func wet(p: Vector2, near_ponds: Array[Vector3]) -> float: return cave.wet(p) if cave and cave.zone(p) else maxf(river(p), super(p, near_ponds))

func natural_ground(p: Vector2) -> int:
	if cave and cave.zone(p): return RIVER if cave.wet(p) > 0.0 else GRASS if cave.ground_height(p) > 0.09 else SAND
	var h := height(p)
	if h < -0.1: return DEEP
	if h < 0.0: return SHALLOW
	if in_pond(p, 0.0): return POND
	if river(p) > 0.0: return RIVER
	if h < 0.09: return SAND
	return FOREST if wood(p) > 0.08 else GRASS

func _pool(c: Vector2i) -> Array[Vector3]:
	if cave and cave.zone((Vector2(c) + Vector2(0.5, 0.5)) * POOL): return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, number + 3))
	var size := rng.randf_range(55.0, 130.0)
	var p := (Vector2(c) + Vector2(rng.randf_range(0.13, 0.87), rng.randf_range(0.13, 0.87))) * POOL
	if rng.randf() > (0.35 if climate(p) < -0.25 else 0.75) or height(p) < 0.22 or river(p) > -0.9: return []
	return [Vector3(p.x, p.y, size)]

func ponds_of(c: Vector2i) -> Array[Vector3]: return _pool(Vector2i((Vector2(c) * CHUNK / POOL).floor()))

func in_pond(p: Vector2, margin: float, sunk := 0.0) -> bool:
	if sunk >= 1.0: return false
	var c := Vector2i((p / POOL).floor())
	pools_lock.lock()
	var here: Variant = pools.get(c)
	pools_lock.unlock()
	if here == null:
		here = _pool(c)
		pools_lock.lock()
		pools[c] = here
		pools_lock.unlock()
	for q: Vector3 in here:
		var d := p - Vector2(q.x, q.y)
		if d.length() < q.z * (1.0 + 0.14 * sin(d.angle() * 3.0 + q.x)) * (1.0 - sunk) + margin: return true
	return false

func natural_drink(p: Vector2) -> bool:
	if cave and cave.zone(p): return cave.wet(p) > -0.35
	if in_pond(p, 26.0) or river(p) > -0.3: return true
	return inland(p) > 9000.0 and height(p) < 0.02      # lakes are fresh, the sea is not

func pond_near(p: Vector2) -> Vector3:
	var best := Vector3.INF
	var c := Vector2i((p / POOL).floor())
	for x in range(-3, 4):
		for y in range(-3, 4):
			for q in _pool(c + Vector2i(x, y)):
				if best == Vector3.INF or p.distance_to(Vector2(q.x, q.y)) < p.distance_to(Vector2(best.x, best.y)): best = q
	return best

## A beach in mild weather, with land behind it and a pond not far away
func _find_start() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var best := INF
	for i in 400:
		var way := Vector2.from_angle(rng.randf() * TAU)
		var far := edge
		while far > 0.0 and inland(way * far) < -500.0: far -= 400.0
		while far > 0.0 and height(way * far) < 0.045: far -= 25.0
		var p := way * far
		if absf(climate(p)) > 0.22 or ground(p) != SAND: continue
		if range(1, 40).any(func(k: int) -> bool: return height(p - way * k * 150.0) < -0.02): continue
		var q := pond_near(p)
		if q == Vector3.INF: continue
		var d := p.distance_to(Vector2(q.x, q.y))
		if d < best:
			best = d
			start = p
		if best < 900.0: return

# ------------------------------------------------------------ things to gather
## What could stand in one place of the grid: [kind, where, how strongly it holds its spot, climate]
func _could(x: int, y: int, near_ponds: Array[Vector3], rng: RandomNumberGenerator) -> Array:
	rng.seed = hash(Vector3i(x, y, number + 5))
	var p := (Vector2(x, y) + Vector2(rng.randf(), rng.randf())) * (CHUNK / GRID)
	var roll := rng.randf()
	var h := height(p)
	if h < 0.02 or wet(p, near_ponds) > -0.45 or p.distance_to(start) < 60.0: return []
	for q in near_ponds:      # room to stand and drink
		if p.distance_to(Vector2(q.x, q.y)) < q.z * 1.14 + 60.0: return []
	var c := climate(p)
	var odds: Array      # tree, bush, tuft, rock
	if h < 0.09: odds = [0.0, 0.0, 0.05, 0.12]
	elif h > 0.64: odds = [0.10, 0.03, 0.05, 0.40]
	elif wood(p) > (0.24 if c < -0.25 else 0.08): odds = [0.64, 0.10, 0.15, 0.06]
	elif c < -0.25: odds = [0.025, 0.04, 0.30, 0.08]
	else: odds = [0.07, 0.07, 0.18, 0.07]
	if c > 0.35: odds = [odds[0], odds[1] * 0.3, odds[2] * 0.4, odds[3]]
	for i in 4:
		if roll < odds[i]: return [["tree", "bush", "tuft", "rock"][i], p, rng.randf(), c]
		roll -= odds[i]
	return []

## Of two that stand too close, the one with the stronger hold stays. That needs no order, so chunks fit together.
func things_of(c: Vector2i) -> Array:
	if cave and cave.zone((Vector2(c) + Vector2(0.5, 0.5)) * CHUNK): return cave.things_of(c)
	var near_ponds := ponds_of(c)
	var rng := RandomNumberGenerator.new()
	var could := {}
	for y in range(-1, GRID + 1):
		for x in range(-1, GRID + 1):
			var k := _could(c.x * GRID + x, c.y * GRID + y, near_ponds, rng)
			if not k.is_empty(): could[Vector2i(x, y)] = k
	var list := []
	for at: Vector2i in could:
		if at.x < 0 or at.y < 0 or at.x >= GRID or at.y >= GRID: continue
		var k: Array = could[at]
		var stays := true
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var o: Array = could.get(at + Vector2i(dx, dy), [])
				if (dx != 0 or dy != 0) and not o.is_empty() and o[2] > k[2] and o[1].distance_to(k[1]) < 46.0: stays = false
		if not stays: continue
		var id := ((c.x + OFFSET) * 1024 + c.y + OFFSET) * 256 + at.y * GRID + at.x
		list.append([id, {"kind": k[0], "pos": k[1], "left": Items.THINGS[k[0]].left, "climate": k[3]}])
	return list

func need(c: Vector2i) -> void:
	if not known.has(c): learn(c, things_of(c))

func learn(c: Vector2i, list: Array) -> void:
	if known.has(c): return
	known[c] = true
	var mouths := _mouths_by((Vector2(c) + Vector2(0.5, 0.5)) * CHUNK)
	for t: Array in list:
		if mouths.any(func(m: Vector2) -> bool: return m.distance_to(t[1].pos) < 105.0): continue
		remember(t[0], t[1])
	for id: int in sown:
		if chunk_of(sown[id][1]) == c: sow(id, sown[id][0], sown[id][1], sown[id][2], sown[id][3])

## Nothing grows in the way of a cave, on any computer, whoever comes there first
func _mouths_by(p: Vector2) -> Array:
	if cave == null or cave.zone(p): return []
	return cave.ends_near(p, 700.0).filter(func(e: Dictionary) -> bool: return e.way.sort == "mouth").map(func(e: Dictionary) -> Vector2: return e.at + Vector2(0, -20))

func is_known(c: Vector2i) -> bool: return known.has(c)

func forget(people: Array) -> void:
	for c: Vector2i in known.keys():
		var mid := (Vector2(c) + Vector2(0.5, 0.5)) * CHUNK
		if people.any(func(p: Vector2) -> bool: return p.distance_to(mid) < 5000.0): continue
		for id: int in in_chunk.get(c, []):
			cells[cell_of(things[id].pos)].erase(id)
			things.erase(id)
		in_chunk.erase(c)
		known.erase(c)
