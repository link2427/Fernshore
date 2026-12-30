class_name World4 extends World3
## A whole world: continents, inland seas, chains of islands and, mostly, ocean. Nothing in it is laid out by hand.
## It has no edge. Its outermost ring is open ocean, and whoever sails over it comes up on the other side: see round_the_world().
## Positions are single floats, so it cannot simply go on for ever: beyond a million units steps would become visible.

const REAL := 1000000.0       # from the middle to where it closes on itself
const BELT := 666666.0        # from one warm belt to the next
const SPAN := 80000.0         # the land in every square of this size has landmarks of its own
const HOME := 100000.0        # how far the country in the middle, where people wash up, reaches at least
const PEAK := 13.5            # levels. More would leave the box each piece of ground is drawn in

## Landmarks are called one of the first words and one of the second
const WORDS := {
	"volcano": [["Old", "Red", "Black", "Grey", "Sleeping", "Angry", "Broken", "Low", "Burnt", "Far"], ["Smoker", "Chimney", "Mouth", "Furnace", "Cone", "Hearth", "Cinder", "Anvil", "Crown"]],
	"split": [["Split", "Cleft", "Torn", "Parted", "Twin", "Broken", "Halved"], ["Mountain", "Rock", "Wall", "Shoulder", "Ridge", "Back"]],
	"springs": [["Warm", "White", "Blue", "Steaming", "Loud", "Quiet", "Yellow", "Boiling"], ["Kettles", "Hollow", "Pans", "Basins", "Steps", "Wells", "Pots"]],
	"tar": [["Black", "Sticky", "Slow", "Dead", "Bubbling", "Deep"], ["Pits", "Fen", "Pools", "Seep", "Ground", "Trap"]],
	"giant": [["Fallen", "Sleeping", "Lost", "Last", "Old", "Lone"], ["Giant", "Walker", "Mother", "Bull", "Traveller"]],
	"bones": [["Long", "White", "Scattered", "Old", "Bare", "Sunken"], ["Bones", "Ribs", "Spine", "Staves", "Fence"]],
	"stones": [["Standing", "Silent", "Leaning", "Grey", "Cold", "Nine"], ["Circle", "Watchers", "Elders", "Stones", "Sentries"]],
	"arch": [["Great", "Wind", "Low", "Red", "Hollow", "Thin"], ["Gate", "Eye", "Arch", "Door", "Window", "Bridge"]],
}

var belts := FastNoiseLite.new()      # 0 along the ranges of mountains
var peaks := FastNoiseLite.new()
var arcs := FastNoiseLite.new()       # 0 along the chains of islands
var specks := FastNoiseLite.new()
var broad := FastNoiseLite.new()      # how much water the rivers carry
var land_side := Vector2.UP           # from the first beach into the country
var by_span := {}                     # square of SPAN -> its landmarks
var near_small := {}                  # square of ZONE -> those that only stand on the land
var near_blocks := {}
const NO_BLOCKS: Array[Vector3] = []

func make(world_seed: int) -> void:
	sort = 4
	Cave.lay(true)
	number = world_seed
	edge = REAL + 6000.0
	var i := 0
	for n: Array in [[land, 0.0011, 4], [woods, 0.0022, 2], [coast, 1.0 / 290000.0, 7], [lakes, 1.0 / 15000.0, 3], [rivers, 1.0 / 19000.0, 3], [regions, 1.0 / 19000.0, 2], [weather, 1.0 / 210000.0, 3],
			[mounts, 1.0 / 21000.0, 3], [hills, 1.0 / 3100.0, 3], [paths, 1.0 / 1500.0, 1], [damps, 1.0 / 42000.0, 3], [odds, 1.0 / 34000.0, 3], [bogs, 1.0 / 300.0, 2],
			[belts, 1.0 / 190000.0, 2], [peaks, 1.0 / 8200.0, 3], [arcs, 1.0 / 170000.0, 2], [specks, 1.0 / 26000.0, 5], [broad, 1.0 / 52000.0, 1]]:
		n[0].seed = world_seed + i * 101
		n[0].frequency = n[1]
		n[0].fractal_octaves = n[2]
		i += 1
	# coasts, ranges and rivers bend: straight noise looks like noise
	for n: Array in [[coast, 52000.0, 160000.0, 3], [belts, 30000.0, 90000.0, 2], [arcs, 26000.0, 80000.0, 2], [rivers, 1500.0, 5200.0, 2]]:
		n[0].domain_warp_enabled = true
		n[0].domain_warp_amplitude = n[1]
		n[0].domain_warp_frequency = 1.0 / n[2]
		n[0].domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_PROGRESSIVE
		n[0].domain_warp_fractal_octaves = n[3]
	peaks.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_learn_kinds()
	_place_marks()
	_find_start()

## Whoever leaves on one side comes in on the other
static func round_the_world(p: Vector2) -> Vector2:
	if p.x > Island.deep: return p
	return Vector2(wrapf(p.x, -REAL, REAL), wrapf(p.y, -REAL, REAL))

# ------------------------------------------------------------ the shape of the land
func isle(_p: Vector2) -> Array: return []
func heart() -> Vector2: return start + land_side * 17000.0
func lapse() -> float: return 0.75

func raised_at(p: Vector2) -> Array: return near_raised.get(Vector2i((p / ZONE).floor()), NONE)
func blocks_at(p: Vector2) -> Array[Vector3]: return near_blocks.get(Vector2i((p / ZONE).floor()), NO_BLOCKS)

func marks_by(p: Vector2, far := 0.0) -> Array:
	if far <= 0.0: return near_small.get(Vector2i((p / ZONE).floor()), NONE)
	var list := []
	var a := Vector2i(((p - Vector2(far, far)) / SPAN).floor())
	var b := Vector2i(((p + Vector2(far, far)) / SPAN).floor())
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): list.append_array(by_span.get(Vector2i(x, y), NONE))
	return list

func volcanoes(p: Vector2) -> Array: return marks_by(p, 160000.0).filter(func(m: Dictionary) -> bool: return m.kind == "volcano")

## More or less how far it is to the sea, below 0 how far it is to land
func inland(p: Vector2) -> float:
	var rim := smoothstep(0.74 * REAL, 0.985 * REAL, maxf(absf(p.x), absf(p.y)))
	var home := exp(-p.length_squared() / (HOME * HOME))
	var inn := (coast.get_noise_2dv(p) + 0.42 * home - 0.075 - rim * 1.1) * 150000.0
	if inn > -2000.0 or rim > 0.5: return inn
	var chain := 1.0 - absf(arcs.get_noise_2dv(p)) * 13.0      # old volcanoes that just reach the surface
	if chain <= 0.0: return inn
	return maxf(inn, (specks.get_noise_2dv(p) + chain * 0.34 - 0.46 - rim) * 42000.0)

func height(p: Vector2) -> float:
	if p.x > Island.deep: return Island.cave.ground_height(p) if in_cave(p) else -1.0
	var inn := inland(p)
	var h := clampf(inn / 3500.0, -1.0, 1.0) * 0.45 + land.get_noise_2dv(p) * 0.55
	if inn > 0.0: h -= smoothstep(0.36, 0.52, lakes.get_noise_2dv(p)) * 0.95
	for m: Dictionary in raised_at(p):
		var d: float = p.distance_squared_to(m.pos) / (m.size * m.size)
		if d < 1.0: h = lerpf(h, maxf(h, 0.42), smoothstep(1.0, 0.75, d))
	if h < 0.0 and inn < 6000.0:
		if inn > -14000.0: h *= 1.0 - 0.80 * smoothstep(-0.02, -0.18, climate(p)) * smoothstep(-13000.0, -4000.0, inn)
		h -= smoothstep(-9000.0, -42000.0, inn) * 0.5      # the shelf ends and the ocean begins
	return h

func climate(p: Vector2) -> float:
	if in_cave(p): return Island.cave.climate(p)
	return clampf(weather.get_noise_2dv(p) * 0.80 - 0.46 * sin(p.y * TAU / BELT) - 0.12, -0.85, 0.80)

func damp(p: Vector2) -> float: return damps.get_noise_2dv(p)

## 0 in open country, 1 in the middle of a range of mountains
func belt(p: Vector2) -> float: return smoothstep(0.095, 0.015, absf(belts.get_noise_2dv(p)))

func relief(p: Vector2, h: float) -> float:
	var k := smoothstep(0.03, 0.24, h)
	if k <= 0.0: return 0.5
	var b := belt(p)
	var t := 0.5 + k * (maxf(0.0, mounts.get_noise_2dv(p) * 6.0 - 0.9) + hills.get_noise_2dv(p) * (0.75 + b))
	if b > 0.0: t += k * b * (2.6 + 7.5 * smoothstep(-0.55, 0.75, peaks.get_noise_2dv(p)))
	t += k * land.get_noise_2dv(p * 3.1) * (0.10 + 0.22 * b)      # ledges are ragged
	for m: Dictionary in raised_at(p): t = _raise(m, p, t)
	return minf(t, PEAK)

## Rock breaks into cliffs where it is steep. Everywhere else the ground is worn smooth
func way_up(p: Vector2) -> float:
	var n := absf(paths.get_noise_2dv(p))
	if n < 0.052 or not raised_at(p).is_empty(): return n
	return n * clampf(0.10 + belt(p) * 1.3 + smoothstep(0.10, 0.34, mounts.get_noise_2dv(p)) * 0.9, 0.0, 1.0)

## Rivers begin at the foot of the mountains. Some are brooks, some are a stone's throw across
func river(p: Vector2) -> float:
	var n := absf(rivers.get_noise_2dv(p))
	if n > 0.045: return -1.0
	for m: Dictionary in raised_at(p): if m.kind == "volcano" and p.distance_squared_to(m.pos) < m.size * m.size: return -1.0
	var wide := 0.0085 + 0.0105 * broad.get_noise_2dv(p)
	return clampf(1.0 - n / maxf(0.0022, wide) - belt(p) * 2.5, -1.0, 0.35)

func biome_number(p: Vector2, h: float, t: float) -> int:
	if in_cave(p): return maxi(CAVE_FLOOR, NAMES.find(Island.cave.land(p)))
	var ragged := land.get_noise_2dv(p * 1.9)      # no kind of land ends in a line
	var c := climate(p) + maxf(0.0, t - 4.5) * 0.045 + ragged * 0.035
	var w := damp(p) + ragged * 0.05
	var inn := inland(p)
	if h < 0.0 and not (h > -0.05 and c < 0.05 and w > 0.04 and inn < 5000.0): return CORAL if c < -0.06 and h > -0.30 and absf(inn) < 9000.0 else SEA if inn < 7000.0 else LAKE
	var near := raised_at(p)
	for m: Dictionary in near:
		if m.kind == "volcano" and p.distance_to(m.pos) < m.size * (0.80 + ragged * 0.25): return LAVA if lava(p) > 0.0 else VOLCANO
	if h < 0.16 and c < 0.05 and w > 0.04 and inn < 5000.0: return MANGROVE
	if h < 0.09: return BEACH
	for m: Dictionary in near:
		if m.kind in ["springs", "tar"] and p.distance_to(m.pos) < m.size * (0.86 + ragged * 0.3): return SPRINGS if m.kind == "springs" else TAR
	var o := odds.get_noise_2dv(p) + ragged * 0.07
	if c > 0.42: return GLACIER if t > 8.5 or c > 0.70 else SNOW      # a warm age: hardly any ice, even at the poles
	if t >= 5.5 and c > -0.30: return ALPINE
	if w > 0.20 and absf(c + 0.04) < 0.24 and t < 2.5: return SWAMP
	if c < -0.16 and w > 0.06: return BAMBOO
	if c < -0.24 and w < -0.02:
		if o > 0.10: return BADLANDS
		if o < -0.20 and w < -0.10 and t < 1.2: return SALT
	if c < -0.24: return WOODS if wood(p) > 0.22 else PLAINS
	if wood(p) > 0.02: return REDWOOD if o > 0.10 else WOODS
	return PLAINS

# ------------------------------------------------------------ landmarks
func _place_marks() -> void:
	var famous := _famous()
	var rng := RandomNumberGenerator.new()
	rng.seed = number + 77
	for m: Array in famous:      # everybody's first country has one of each
		for i in 600:
			var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * HOME * 1.25
			if not _fits(m, p, marks): continue
			_mark(m[0], m[1], m[2], p, rng)
			break
	var reach := ceili(REAL / SPAN)
	for x in range(-reach, reach):
		for y in range(-reach, reach):
			var s := Vector2i(x, y)
			var middle := (Vector2(s) + Vector2(0.5, 0.5)) * SPAN
			if middle.length() < HOME * 1.25 or inland(middle) < -50000.0: continue
			rng.seed = hash(Vector3i(x, y, number + 77))
			var here := []
			for n in rng.randi_range(2, 5):
				var m: Array = famous[rng.randi() % famous.size()]
				var words: Array = WORDS[m[1]]
				var name := "%s %s" % [words[0][rng.randi() % words[0].size()], words[1][rng.randi() % words[1].size()]]
				var size: float = m[2] * (rng.randf_range(0.7, 1.05) if m[2] > 1000.0 else 1.0)
				var want := [name, m[1], size, m[3], m[4]]
				for i in 24:
					var p := middle + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * (SPAN - 2.0 * size - 200.0)
					if not _fits(want, p, here): continue
					_mark(name, m[1], size, p, rng)
					here.append(marks.back())
					break

func _mark(name: String, kind: String, size: float, p: Vector2, rng: RandomNumberGenerator) -> void:
	var before := blocks.size()
	super(name, kind, size, p, rng)
	var m: Dictionary = marks.back()
	by_span.get_or_add(Vector2i((p / SPAN).floor()), []).append(m)
	if size >= 1000.0: return
	var a := Vector2i(((p - Vector2(size, size)) / ZONE).floor())
	var b := Vector2i(((p + Vector2(size, size)) / ZONE).floor())
	var solid: Array[Vector3] = blocks.slice(before)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			near_small.get_or_add(Vector2i(x, y), []).append(m)
			var had: Array[Vector3] = near_blocks.get(Vector2i(x, y), NO_BLOCKS)
			near_blocks[Vector2i(x, y)] = had + solid

func marks_in(c: Vector2i) -> Array:
	return marks_by((Vector2(c) + Vector2(0.5, 0.5)) * CHUNK).filter(func(m: Dictionary) -> bool: return chunk_of(m.pos) == c)

## A beach in mild weather on the first continent, with forest behind it and a pond not far away
func _find_start() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var best := INF
	for i in 900:
		var way := Vector2.from_angle(rng.randf() * TAU)
		var from := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * HOME * 0.5
		var far := 0.0
		while far < HOME * 3.0 and inland(from + way * far) > -500.0: far += 700.0
		while far > 0.0 and height(from + way * far) < 0.045: far -= 25.0
		var p := from + way * far
		if far <= 0.0 or absf(climate(p)) > 0.17 or biome(p) != "beach" or ground(p) != SAND: continue
		if range(1, 30).any(func(k: int) -> bool: return height(p - way * k * 150.0) < -0.02): continue
		if biome(p - way * 900.0) not in ["forest", "plains", "redwood"]: continue
		var q := pond_near(p)
		if q == Vector3.INF: continue
		var d := p.distance_to(Vector2(q.x, q.y))
		if d < best:
			best = d
			start = p
			land_side = -way
		if best < 1100.0: return
