class_name Island extends RefCounted
## The land is worked out from one number (the seed), so every player's computer builds the same one.
## This is the small island of versions 0.1 to 0.3, kept so that saved ones still open. New games use World, which builds on it.
## Both are handed out in square pieces (chunks), and only the pieces near a player are worked out.

enum { DEEP, SHALLOW, SAND, GRASS, FOREST, POND, RIVER }
const RADIUS := 1900.0
const CHUNK := 800.0
const SAMPLES := 101          # ground facts along each side of a chunk
const CELL := 128.0

static var cave: Object           # answers for the cave zone, east of `deep`: see world3.gd. null while there is none
static var deep := 199000.0       # the surface ends here. What lies further east is under the ground
static var wide := false          # ids of things have room for far more chunks

var sort := 1                 # which kind of island: 1 small, 2 World, 3 World3. Saved, and told to friends
var land := FastNoiseLite.new()
var woods := FastNoiseLite.new()
var ponds: Array[Vector3] = []      # x, y, radius
var things := {}              # everything that can be gathered in the pieces known so far, by id
var cells := {}
var in_chunk := {}            # ids of the things in every known chunk
const FIRST_SOWN := 1 << 40    # numbers of plants that were not there when the world was made
var changed := {}             # id -> [left, seconds until it grows back, kind, optional felled flag]
var sown := {}                # plants that came up since the world was made: id -> [kind, place, climate, biome]
var edge := 2400.0            # nobody gets further from the middle than this
var start := Vector2.ZERO
var waterways: RiverFlow

func _init(world_seed: int) -> void:
	make(world_seed)

func make(world_seed: int) -> void:
	land.seed = world_seed
	land.frequency = 0.0011
	land.fractal_octaves = 4
	woods.seed = world_seed + 7
	woods.frequency = 0.0022
	woods.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	_place_ponds(rng)
	_place_start(rng)
	_place_things(rng)

## How wooded it is, and the climate: below 0 is warm and dry, above 0 is cold
func wood(p: Vector2) -> float: return woods.get_noise_2dv(p)
func climate(_p: Vector2) -> float: return 0.0

func height(p: Vector2) -> float:
	return 0.55 - pow(p.length() / RADIUS, 2.5) + land.get_noise_2dv(p) * 0.55

func ground(p: Vector2) -> int:
	if waterways and not waterways.cells.is_empty():
		var changed_ground := waterways.ground(p)
		if changed_ground >= 0: return changed_ground
	return natural_ground(p)

func natural_ground(p: Vector2) -> int:
	var h := height(p)
	if h < -0.1: return DEEP
	if h < 0.0: return SHALLOW
	if in_pond(p, 0.0): return POND
	if h < 0.09: return SAND
	return FOREST if woods.get_noise_2dv(p) > 0.08 else GRASS

## What kind of land: one of World3.NAMES
func biome(p: Vector2) -> String:
	match ground(p):
		DEEP, SHALLOW: return "sea"
		SAND: return "beach"
	return "snow" if climate(p) > 0.38 else "forest" if wood(p) > 0.08 else "plains"

func level(_p: Vector2) -> int: return 0      # how high up, in steps of a cliff
func cliff(_p: Vector2) -> int: return 0      # 0 no cliff, 1 a face, 2 another edge
func burns(_p: Vector2) -> bool: return false
func frozen(_p: Vector2) -> bool: return false

func in_pond(p: Vector2, margin: float, sunk := 0.0) -> bool:      # sunk: how much of its depth has dried up
	if sunk >= 1.0: return false
	for q in ponds:
		var d := p - Vector2(q.x, q.y)
		if d.length() < q.z * (1.0 + 0.14 * sin(d.angle() * 3.0 + q.x)) * (1.0 - sunk) + margin: return true
	return false

func walkable(p: Vector2) -> bool:
	if cave and cave.zone(p): return cave.walkable(p)
	var g := ground(p)
	return g != DEEP and g != POND

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())

func near(p: Vector2, reach: float) -> Array[int]:
	var found: Array[int] = []
	var a := cell_of(p - Vector2(reach, reach))
	var b := cell_of(p + Vector2(reach, reach))
	var from := chunk_of(p - Vector2(reach, reach))
	var to := chunk_of(p + Vector2(reach, reach))
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1): need(Vector2i(x, y))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for id: int in cells.get(Vector2i(x, y), []):
				if things[id].pos.distance_to(p) <= reach: found.append(id)
	return found

func chunk_of(p: Vector2) -> Vector2i: return Vector2i((p / CHUNK).floor())

## Makes sure the things of a chunk are known. The small island knows all of them from the start.
func need(_c: Vector2i) -> void: pass

func remember(id: int, t: Dictionary) -> void:
	if changed.has(id):
		t.left = changed[id][0]
		changed[id][2] = t.kind
	things[id] = t
	for k: Array in [[cells, cell_of(t.pos)], [in_chunk, chunk_of(t.pos)]]:
		if not k[0].has(k[1]): k[0][k[1]] = []
		k[0][k[1]].append(id)

func felled(id: int) -> bool:
	return changed.has(id) and changed[id].size() > 3 and changed[id][3]

func set_left(id: int, n: int, wait := 0.0, cut := false) -> void:
	var e: Array = changed.get(id, [n, 0.0, ""])
	e[0] = n
	e[1] = wait
	if e.size() > 3: e.resize(3)
	if n <= 0 and cut: e.append(true)
	if things.has(id):
		things[id].left = n
		e[2] = things[id].kind
	changed[id] = e
	# While an island loads, `sown` is still empty: the number tells that this one grew from seed
	if e[2] != "" and n >= Items.THINGS[e[2]].left and not sown.has(id) and id < FIRST_SOWN: changed.erase(id)

func is_known(_c: Vector2i) -> bool: return true

## A new plant comes up. It starts small, with one of what it gives.
func sow(id: int, kind: String, at: Vector2, cold: float, land_kind := -1) -> void:
	sown[id] = [kind, at, cold, land_kind]
	if not changed.has(id): changed[id] = [1, Items.THINGS[kind].back / Items.THINGS[kind].left, kind]
	if not is_known(chunk_of(at)) or things.has(id): return
	var t := {"kind": kind, "pos": at, "left": Items.THINGS[kind].left, "climate": cold, "sown": true}
	if land_kind >= 0:
		t["biome"] = land_kind
		t["look"] = absi(hash(id)) % 1000000
		if kind == "tree" and land_kind == World3.REDWOOD and World3.tree_of(land_kind, t.look, cold) == "redwood": t["solid"] = 26.0
	remember(id, t)

func unsow(id: int) -> void:
	if things.has(id):
		cells[cell_of(things[id].pos)].erase(id)
		in_chunk[chunk_of(things[id].pos)].erase(id)
		things.erase(id)
	sown.erase(id)
	changed.erase(id)

## Forgets pieces that are far from everybody. What was gathered there stays in `changed`.
func forget(_people: Array) -> void: pass

## Moves from one spot to another, sliding along water, trunks and rocks.
func slide(from: Vector2, step: Vector2, radius := 9.0, may := Callable()) -> Vector2:
	if not may.is_valid(): may = walkable
	var to := from + step
	if not may.call(to):
		if may.call(from + Vector2(step.x, 0)): to = from + Vector2(step.x, 0)
		elif may.call(from + Vector2(0, step.y)): to = from + Vector2(0, step.y)
		else: return from
	for id in near(to, 40.0):
		var t: Dictionary = things[id]
		var solid: float = t.get("solid", Items.THINGS[t.kind].get("solid", 0.0))      # how wide it blocks the way
		if solid == 0.0: continue
		if t.kind == "tree" and felled(id): solid = 16.0 if solid > 20.0 else 7.5
		elif t.left <= 0: continue
		var away: Vector2 = to - t.pos
		var gap := solid + radius
		if away.length() < gap:
			var out: Vector2 = t.pos + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * gap
			if may.call(out): to = out
	return to

## Dry land between `least` and `most` away from a spot
func land_near(rng: RandomNumberGenerator, at: Vector2, least: float, most: float) -> Vector2:
	for i in 80:
		var p := at + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(least * least / (most * most), 1.0)) * most
		if height(p) > 0.05 and not in_pond(p, 30.0): return p
	return Vector2.INF

## The closest pond, as x, y and radius
func pond_near(p: Vector2) -> Vector3:
	var best := Vector3.INF
	for q in ponds:
		if best == Vector3.INF or p.distance_to(Vector2(q.x, q.y)) < p.distance_to(Vector2(best.x, best.y)): best = q
	return best

## What to say about drinking here
func can_drink(p: Vector2) -> bool:
	if waterways and not waterways.cells.is_empty():
		var fresh := waterways.drink(p)
		if fresh >= 0: return fresh == 1
	return natural_drink(p)

func natural_drink(p: Vector2) -> bool: return in_pond(p, 26.0)

func _place_ponds(rng: RandomNumberGenerator) -> void:
	for i in 2000:
		if ponds.size() >= 5: break
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * RADIUS * 0.8
		if height(p) < 0.25: continue
		if ponds.any(func(q: Vector3) -> bool: return p.distance_to(Vector2(q.x, q.y)) < 600.0): continue
		ponds.append(Vector3(p.x, p.y, rng.randf_range(55.0, 95.0)))

func _place_start(rng: RandomNumberGenerator) -> void:
	# A beach not too far from a pond, so nobody starts out dying of thirst
	var best := INF
	for i in 1500:
		var p := Vector2.from_angle(rng.randf() * TAU) * RADIUS * rng.randf_range(0.4, 1.0)
		if ground(p) != SAND: continue
		for q in ponds:
			var d := p.distance_to(Vector2(q.x, q.y))
			if d < best:
				best = d
				start = p

func _place_things(rng: RandomNumberGenerator) -> void:
	for i in 9000:
		var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * RADIUS * 1.05
		var g := ground(p)
		var roll := rng.randf()
		var kind := ""
		match g:
			FOREST: kind = "tree" if roll < 0.62 else "bush" if roll < 0.74 else "tuft" if roll < 0.92 else "rock"
			GRASS: kind = "tree" if roll < 0.05 else "bush" if roll < 0.10 else "tuft" if roll < 0.24 else "rock" if roll < 0.29 else ""
			SAND: kind = "rock" if roll < 0.10 else "tuft" if roll < 0.14 else ""
		if kind == "" or p.distance_to(start) < 60.0 or in_pond(p, 26.0): continue
		if not near(p, 52.0).is_empty(): continue
		var id := things.size()
		remember(id, {"kind": kind, "pos": p, "left": Items.THINGS[kind].left, "climate": 0.0})

# ------------------------------------------------------------ what a chunk looks like (runs beside the game, so it only reads)
func ponds_of(_c: Vector2i) -> Array[Vector3]: return ponds
func things_of(_c: Vector2i) -> Array: return []

## How far into a pond or river: below 0 is outside, 1 is the middle
func wet(p: Vector2, near_ponds: Array[Vector3]) -> float:
	var best := -1.0
	for q in near_ponds:
		var d := p - Vector2(q.x, q.y)
		if absf(d.x) < 300.0 and absf(d.y) < 300.0: best = maxf(best, 1.0 - d.length() / (q.z * (1.0 + 0.14 * sin(d.angle() * 3.0 + q.x))))
	return best

func ground_height(p: Vector2) -> float: return minf(height(p), 0.60)      # the shader draws bare rock above this

func work(c: Vector2i) -> Dictionary:
	var corner := Vector2(c) * CHUNK
	var pools := ponds_of(c)
	var data := PackedFloat32Array()
	data.resize(SAMPLES * SAMPLES * 4)
	var i := 0
	for y in SAMPLES:
		for x in SAMPLES:
			var p := corner + Vector2(x, y) * (CHUNK / (SAMPLES - 1))
			data[i] = ground_height(p)
			data[i + 1] = wood(p)
			data[i + 2] = wet(p, pools)
			data[i + 3] = climate(p)
			i += 4
	var img := Image.create_from_data(SAMPLES, SAMPLES, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	# Older islands keep their original distribution of low plants and ferns.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 11))
	var decor := []
	for kind in 6:
		var spots: Array[Vector2] = []
		for k in 235 if kind < 3 else 42:
			var p := corner + Vector2(rng.randf(), rng.randf()) * CHUNK
			var dense := wood(p)
			if climate(p) > 0.33 or height(p) < 0.10 or wet(p, pools) > -0.15: continue
			if kind >= 3 and (dense < 0.10 or climate(p) < -0.25): continue
			if kind < 3 and dense > 0.12 and rng.randf() < 0.7: continue
			spots.append(p)
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
		var list := PackedFloat32Array()
		for p in spots:
			var size := rng.randf_range(0.65, 1.15)
			var light := 1.0 - rng.randf() * 0.22
			Understory.plant(list, p - corner, "blades" if kind < 3 else "fern", -1, climate(p), size, light, woods.get_noise_2dv(p * 4.8))
		if not list.is_empty(): decor.append(["understory", list])
	return {"image": img, "decor": decor, "things": things_of(c)}
