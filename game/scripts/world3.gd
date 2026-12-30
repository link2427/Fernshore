class_name World3 extends World
## The archipelago: a main island and seven smaller ones, with cliffs, waterfalls, landmarks and sixteen kinds of land.
## Like World, every piece is worked out by itself, in any order, on any thread, and always comes out the same.
## work() and things_of() never read tide, flood, chill or lava_rise: those change with the time, the land does not.
##
## CAVES (owner 5): set Island.cave to an object with
##   zone(p) -> bool, ground_height(p), wood(p), wet(p), climate(p) -> float, land(p) -> String, walkable(p) -> bool, things_of(chunk) -> Array
## Everything in the zone then comes from it, also on worker threads: only read things there that never change.
##   * land(p) picks the look: "cave_floor", "cave_wall", "cave_lava", "cave_crystal", "cave_moss", "cave_water" (see ground.gdshader).
##   * "cave_wall" is drawn as rock one level up. The southern FACE units of a wall show its lit face, the rest its dark top,
##     so walls need no extra thought: just make "cave_wall" not walkable.
##   * "cave_lava" and "cave_crystal" glow in the dark by themselves. Lava burns whoever stands on it.
##   * wet(p) above 0 is water: it is drawn like a pond, whatever the biome says.
##   * things_of(chunk) returns [[id, {"kind", "pos", "left", "climate"}], ...]. Make ids with World3.thing_id(chunk, n), n from 0 to 255.
##   * optional: ground(p) -> int, temperature(p) -> float, decor(chunk) -> Array (see decor_of)

const NAMES := ["beach", "plains", "forest", "redwood", "snow", "alpine", "glacier", "swamp", "mangrove", "badlands", "salt", "tar", "bamboo",
	"volcano", "hot_springs", "coral", "sea", "lava", "cave_floor", "cave_wall", "cave_lava", "cave_crystal", "cave_moss", "cave_water", "lake"]
enum { BEACH, PLAINS, WOODS, REDWOOD, SNOW, ALPINE, GLACIER, SWAMP, MANGROVE, BADLANDS, SALT, TAR, BAMBOO, VOLCANO, SPRINGS, CORAL, SEA, LAVA,
	CAVE_FLOOR, CAVE_WALL, CAVE_LAVA, CAVE_CRYSTAL, CAVE_MOSS, CAVE_WATER, LAKE }
const ALIAS := {"redwoods": "redwood", "meadow": "alpine", "alpine_meadow": "alpine", "mountain": "alpine", "mountains": "alpine", "salt_flats": "salt", "tar_pits": "tar",
	"hot_spring": "hot_springs", "springs": "hot_springs", "savanna": "plains", "grass": "plains", "grassland": "plains", "jungle": "bamboo", "coast": "beach", "marsh": "swamp",
	"tundra": "snow", "desert": "badlands", "coral_shallows": "coral", "reef": "coral", "lake": "river", "shore": "river", "bank": "river"}
## How often a tree, bush, tuft or rock stands in one of the 256 places of a chunk
const ODDS := {
	BEACH: [0.015, 0.0, 0.05, 0.08], PLAINS: [0.055, 0.06, 0.22, 0.05], WOODS: [0.60, 0.10, 0.15, 0.05], REDWOOD: [0.36, 0.10, 0.18, 0.04],
	SNOW: [0.34, 0.03, 0.06, 0.08], ALPINE: [0.035, 0.06, 0.26, 0.14], GLACIER: [0.0, 0.0, 0.0, 0.11], SWAMP: [0.26, 0.10, 0.24, 0.02],
	MANGROVE: [0.42, 0.04, 0.06, 0.02], BADLANDS: [0.05, 0.02, 0.09, 0.17], SALT: [0.004, 0.0, 0.012, 0.035], TAR: [0.05, 0.01, 0.10, 0.07],
	BAMBOO: [0.52, 0.08, 0.14, 0.04], VOLCANO: [0.045, 0.0, 0.02, 0.26], SPRINGS: [0.07, 0.06, 0.16, 0.10],
}
const MAIN := 98000.0         # from the middle of the main island to its coast, more or less
const DEPTH := 1.15           # metres in the middle of a pool, as in art/wild_land_height.gdshaderinc
const FACE := 84.0            # how much of the screen a cliff of one level takes
const WAY_UP := 0.075         # where the noise `paths` is this close to 0, a cliff is a slope one can walk
const FINE := 71              # relief, biomes and lava: samples along each side, RIM units past the chunk's edge
const RIM := 160.0
const HILL := 16.0
const ZONE := 8192.0
const NONE := []

## x, y, size, then what is added to the climate (above 0 is colder), the damp and the oddness
const ISLES := [
	[-0.08, -1.0, 24000.0, 0.10, 0.0, 0.5, "The White Isle"], [0.66, -0.74, 20000.0, -0.52, 0.1, 0.6, "Giants' Isle"], [1.0, -0.02, 22000.0, -0.22, -0.2, 0.1, "Smoke Isle"],
	[0.74, 0.70, 15000.0, 0.10, 0.35, 0.0, "Pearl Isle"], [0.04, 1.0, 23000.0, 0.10, -0.6, -0.5, "The Pale Isle"], [-0.72, 0.68, 20000.0, 0.58, 0.7, 0.0, "Reed Isle"],
	[-1.0, 0.05, 21000.0, -0.42, 0.7, 0.4, "Jade Isle"],
]
const FAR := 148000.0         # from the middle of the main island to that of a small one

var mounts := FastNoiseLite.new()
var hills := FastNoiseLite.new()
var paths := FastNoiseLite.new()
var damps := FastNoiseLite.new()
var odds := FastNoiseLite.new()
var bogs := FastNoiseLite.new()
var isles := []               # [middle, size, climate, damp, odd, name]
var marks: Array[Dictionary] = []      # landmarks: {"name", "kind", "pos", "size", "turn"}
var raised: Array[Dictionary] = []     # those that change the shape of the land
var near_raised := {}         # the same by squares of ZONE, so that most places need not look at them all
var springs: Array[Dictionary] = []
var tars: Array[Dictionary] = []
var blocks: Array[Vector3] = []        # x, y, radius of what cannot be walked through
var extra := {}               # biome number -> [[kind, odds, least climate, most climate], ...]; "river" is the bank of any water

# set by the sky, the same everywhere. They move the water, the ice and the lava
var tide := 0.0
var flood := 0.0
var low := 0.0                 # metres that rivers, pools and bogs have sunk in a drought: see sky.gd
var chill := 0.0              # added to the climate by the season
var lava_rise := 0.0

static func thing_id(c: Vector2i, n: int) -> int:
	if Island.wide: return ((c.x + 2048) * 4096 + c.y + 2048) * 256 + n
	return ((c.x + OFFSET) * 1024 + c.y + OFFSET) * 256 + n

func make(world_seed: int) -> void:
	sort = 3
	Cave.lay(false)
	number = world_seed
	edge = 190000.0
	var i := 0
	for n: Array in [[land, 0.0011, 4], [woods, 0.0022, 2], [coast, 1.0 / 42000.0, 5], [lakes, 1.0 / 15000.0, 3], [rivers, 1.0 / 15000.0, 4], [regions, 1.0 / 12000.0, 2], [weather, 1.0 / 42000.0, 3],
			[mounts, 1.0 / 14000.0, 3], [hills, 1.0 / 2700.0, 2], [paths, 1.0 / 1500.0, 1], [damps, 1.0 / 21000.0, 3], [odds, 1.0 / 17000.0, 3], [bogs, 1.0 / 300.0, 2]]:
		n[0].seed = world_seed + i * 101
		n[0].frequency = n[1]
		n[0].fractal_octaves = n[2]
		i += 1
	for s: Array in ISLES: isles.append([Vector2(s[0], s[1]) * FAR, s[2], s[3], s[4], s[5], s[6]])
	_learn_kinds()
	_place_marks()
	_find_start()

func _learn_kinds() -> void:
	for kind: String in Items.THINGS:
		var where: Dictionary = Items.THINGS[kind].get("biomes", {})
		var likes: Array = Items.THINGS[kind].get("climate", [-9.0, 9.0])
		for b: String in where:
			var name: String = ALIAS.get(b, b)
			var n: Variant = "river" if name == "river" else NAMES.find(name)
			if n is int and n < 0: continue
			if not extra.has(n): extra[n] = []
			extra[n].append([kind, float(where[b]), float(likes[0]), float(likes[1])])

# ------------------------------------------------------------ the shape of the land
static func in_cave(p: Vector2) -> bool: return p.x > Island.deep and Island.cave != null and Island.cave.zone(p)

## Landmarks that shape the land at a spot, those that stand near it, and the volcanoes one could see smoking from there
func raised_at(p: Vector2) -> Array: return near_raised.get(Vector2i((p / ZONE).floor()), NONE)
func marks_by(_p: Vector2, _far := 0.0) -> Array: return marks
func blocks_at(_p: Vector2) -> Array[Vector3]: return blocks
func volcanoes(_p: Vector2) -> Array: return raised.filter(func(m: Dictionary) -> bool: return m.kind == "volcano")
## How steep the steps between levels are here: below WAY_UP one can walk
func way_up(p: Vector2) -> float: return absf(paths.get_noise_2dv(p))
func lapse() -> float: return 1.6      # degrees colder with every level
## The middle of the country behind the first beach
func heart() -> Vector2: return start * maxf(0.0, 1.0 - 17000.0 / maxf(1.0, start.length()))

func inland(p: Vector2) -> float:
	var n := 0.80 + 0.36 * coast.get_noise_2dv(p)
	var best := MAIN * n - p.length()
	if best > 20000.0: return best
	if best > -14000.0: return best
	var m := 0.86 + 0.50 * coast.get_noise_2dv(p * 2.2)
	for s: Array in isles: best = maxf(best, s[1] * m - p.distance_to(s[0]))
	return best

## The small island one is on or near, or nothing
func isle(p: Vector2) -> Array:
	if p.length_squared() < 1.2e10: return []
	for s: Array in isles:
		if p.distance_squared_to(s[0]) < s[1] * s[1] * 2.2: return s
	return []

func height(p: Vector2) -> float:
	if p.x > Island.deep: return Island.cave.ground_height(p) if in_cave(p) else -1.0
	var inn := inland(p)
	var h := clampf(inn / 3500.0, -1.0, 1.0) * 0.45 + land.get_noise_2dv(p) * 0.55
	if inn > 0.0: h -= smoothstep(0.34, 0.50, lakes.get_noise_2dv(p)) * 0.95
	for m: Dictionary in raised_at(p):
		var d: float = p.distance_squared_to(m.pos) / (m.size * m.size)
		if d < 1.0: h = lerpf(h, maxf(h, 0.42), smoothstep(1.0, 0.75, d))
	if h < 0.0 and inn < 6000.0 and inn > -14000.0:      # warm seas are shallow for a long way
		h *= 1.0 - 0.80 * smoothstep(-0.02, -0.18, climate(p)) * smoothstep(-13000.0, -4000.0, inn)
	return h

func ground_height(p: Vector2) -> float: return height(p)

func climate(p: Vector2) -> float:
	if in_cave(p): return Island.cave.climate(p)
	var s := isle(p)
	return clampf(weather.get_noise_2dv(p) * 0.75 - p.y / MAIN * 0.62 + (s[2] if s else 0.0), -0.85, 0.80)

func wood(p: Vector2) -> float:
	if in_cave(p): return Island.cave.wood(p)
	return woods.get_noise_2dv(p) + regions.get_noise_2dv(p) * 0.75 + 0.02

func damp(p: Vector2) -> float:
	var s := isle(p)
	return damps.get_noise_2dv(p) + (s[3] if s else 0.0)

## How high the land lies, in levels of about four metres. Where it passes a whole number there is a cliff, or a slope where paths is near 0
func relief(p: Vector2, h: float) -> float:
	var k := smoothstep(0.03, 0.24, h)
	if k <= 0.0: return 0.5
	var t := 0.5 + k * (maxf(0.0, mounts.get_noise_2dv(p) * 8.5 - 0.7) + hills.get_noise_2dv(p) * 0.85)
	for m: Dictionary in raised_at(p): t = _raise(m, p, t)
	return t

func _raise(m: Dictionary, p: Vector2, t: float) -> float:
	var away: Vector2 = p - m.pos
	var d: float = away.length() / m.size
	if d > 1.0: return t
	if m.kind in ["springs", "tar"]: return lerpf(t, 0.5, smoothstep(1.0, 0.72, d))      # a hollow
	if m.kind == "volcano": return maxf(t, 0.5) + 6.5 * smoothstep(1.0, 0.13, d) - 2.4 * smoothstep(0.15, 0.09, d)
	away = away.rotated(-m.turn)      # two halves with a gap to walk through
	var gap := absf(away.x + 90.0 * sin(away.y * 0.0021)) - 130.0
	t += 6.0 * smoothstep(1.0, 0.25, d) * smoothstep(0.0, 620.0, gap)
	return minf(t, 0.5) if gap < 0.0 else t

func level(p: Vector2) -> int: return floori(relief(p, height(p)))

## Is there a cliff here? Climbers may ask how: 1 a face that rises to the north, 2 any other edge, 0 nothing
func cliff(p: Vector2) -> int:
	if p.x > Island.deep or way_up(p) < WAY_UP: return 0
	var t := relief(p, height(p))
	var l := floorf(t)
	var part := t - l
	var steep: bool = not raised_at(p).is_empty()      # elsewhere the land rises so slowly that most places need no closer look
	if part > 0.5 and part < 0.92 and not steep: return 0
	var down := p + Vector2(0, FACE)
	if (part < 0.5 or steep) and floorf(relief(down, height(down))) < l: return 1
	if part > 0.08 and part < 0.92 and not steep: return 0
	for o: Vector2 in [Vector2(-9, 0), Vector2(9, 0), Vector2(0, -9)]:
		if floorf(relief(p + o, height(p + o))) != l: return 2
	return 0

func lava(p: Vector2) -> float:      # above 0 it burns
	var best := -1.0
	for m: Dictionary in raised_at(p):
		if m.kind != "volcano": continue
		var away: Vector2 = p - m.pos
		var d: float = away.length() / m.size
		if d > 1.0: continue
		best = maxf(best, (0.075 - d) * 14.0)
		if d > 0.12 and d < 0.80:
			var stream: float = absf(sin(away.angle() * 2.5 + m.turn + hills.get_noise_2dv(p) * 1.6 + d * 2.0)) * d * m.size / 2.5
			best = maxf(best, (1.0 - stream / (46.0 + 60.0 * (1.0 - d))) * 0.8 - smoothstep(0.35, 0.62, d) * 1.4)
	return best

## Where the sea carries you, in units a second
func current(p: Vector2) -> Vector2:
	if waterways and not waterways.cells.is_empty():
		var water: Dictionary = waterways.cells.get(RiverFlow.cell(p), {})
		if not water.is_empty(): return water.flow * Art.M
	if height(p) > -0.03 or in_cave(p): return Vector2.ZERO
	var e := 400.0      # along the lines of equal height of a slow noise: it goes round and never piles up
	var n := damps.get_noise_2dv(p * 1.7)
	return (Vector2(damps.get_noise_2dv((p + Vector2(0, e)) * 1.7) - n, n - damps.get_noise_2dv((p + Vector2(e, 0)) * 1.7)) * 1500.0).limit_length(26.0)

func river(p: Vector2) -> float:      # no water runs over a volcano
	for m: Dictionary in raised_at(p): if m.kind == "volcano" and p.distance_squared_to(m.pos) < m.size * m.size: return -1.0
	return super(p)

func boggy(p: Vector2) -> float:      # how much of the land here is pools
	for m: Dictionary in raised_at(p):
		if m.kind == "volcano" or m.kind == "split": continue
		var d: float = p.distance_to(m.pos) / m.size
		if d < 1.0: return smoothstep(1.0, 0.8, d) * 0.95
	return smoothstep(0.20, 0.34, damp(p)) * smoothstep(0.30, 0.18, absf(climate(p) + 0.04))

func bog(p: Vector2) -> float:
	var b := boggy(p)
	if b <= 0.0: return -1.0
	return clampf((bogs.get_noise_2dv(p) - lerpf(0.75, 0.12, b)) * 3.2, -1.0, 0.36)

func wet(p: Vector2, near_ponds: Array[Vector3]) -> float:
	if in_cave(p): return Island.cave.wet(p)
	return maxf(super(p, near_ponds), bog(p))

func biome_number(p: Vector2, h: float, t: float) -> int:
	if in_cave(p): return maxi(CAVE_FLOOR, NAMES.find(Island.cave.land(p)))
	var c := climate(p) + maxf(0.0, t - 2.8) * 0.10
	if h < 0.0 and not (h > -0.05 and c < 0.05 and damp(p) > 0.04 and inland(p) < 5000.0): return CORAL if c < -0.06 and h > -0.30 and inland(p) < 9000.0 and inland(p) > -9000.0 else SEA if inland(p) < 7000.0 else LAKE
	for m: Dictionary in raised_at(p):
		if m.kind == "volcano" and p.distance_to(m.pos) < m.size * (0.80 + land.get_noise_2dv(p) * 0.25): return LAVA if lava(p) > 0.0 else VOLCANO
	var w := damp(p)
	if h < 0.16 and c < 0.05 and w > 0.04 and inland(p) < 5000.0: return MANGROVE
	if h < 0.09: return BEACH
	for m: Dictionary in raised_at(p):
		if m.kind in ["springs", "tar"] and p.distance_to(m.pos) < m.size * (0.86 + land.get_noise_2dv(p) * 0.3): return SPRINGS if m.kind == "springs" else TAR
	var s := isle(p)
	var o: float = odds.get_noise_2dv(p) + (s[4] if s else 0.0)
	if c > 0.38: return GLACIER if o > 0.10 or t > 4.0 else SNOW
	if t >= 2.0 and c > -0.22: return ALPINE
	if w > 0.20 and absf(c + 0.04) < 0.22 and t < 2.0: return SWAMP
	if c < -0.16 and w > 0.10: return BAMBOO
	if c < -0.24:
		if o > 0.05: return BADLANDS
		if o < -0.15 and t < 1.0: return SALT
		return WOODS if wood(p) > 0.30 else PLAINS
	if wood(p) > 0.08: return REDWOOD if o > 0.10 else WOODS
	return PLAINS

func biome(p: Vector2) -> String:
	var h := height(p)
	return NAMES[biome_number(p, h, relief(p, h))]

func frozen(p: Vector2) -> bool: return climate(p) + chill > (0.40 if inland(p) > 7000.0 or height(p) > 0.0 else 1.0)

func natural_ground(p: Vector2) -> int:
	if in_cave(p):
		if Island.cave.has_method("ground"): return Island.cave.ground(p)
		return GRASS if Island.cave.wet(p) <= 0.0 else RIVER if Island.cave.walkable(p) else POND
	var h := height(p) - tide - flood * 0.05
	var g := SAND if h < 0.09 else GRASS
	if h < -0.1: g = DEEP
	elif h < 0.0: g = SHALLOW
	elif in_pond(p, 0.0, low / DEPTH): g = POND
	elif river(p) + flood * 0.6 - low / DEPTH > 0.0 or bog(p) + flood * 0.3 - low / DEPTH > 0.0: g = RIVER
	elif low > 0.0 and (river(p) > 0.0 or bog(p) > 0.0 or in_pond(p, 0.0)): g = SAND      # the bed lies dry
	elif g == GRASS and wood(p) > 0.08: g = FOREST
	return SAND if g in [DEEP, SHALLOW, POND, RIVER] and frozen(p) else g

func walkable(p: Vector2) -> bool:
	if in_cave(p): return Island.cave.walkable(p)
	var g := ground(p)
	return g != DEEP and g != POND and not blocked(p) and cliff(p) == 0

func blocked(p: Vector2) -> bool:
	for b in blocks_at(p):
		if absf(p.x - b.x) < b.z and absf(p.y - b.y) < b.z and p.distance_squared_to(Vector2(b.x, b.y)) < b.z * b.z: return true
	return false

func natural_drink(p: Vector2) -> bool:
	if in_cave(p): return Island.cave.wet(p) > -0.2
	if biome(p) == "tar": return false
	if low <= 0.0: return super(p) or bog(p) > -0.1
	var sunk := low / DEPTH
	if in_pond(p, 26.0, sunk) or river(p) > sunk - 0.3 * maxf(0.0, 1.0 - sunk) or bog(p) > sunk - 0.1 * maxf(0.0, 1.0 - sunk): return true
	return inland(p) > 9000.0 and height(p) < 0.02      # the great lakes last

func burns(p: Vector2) -> bool:
	return Island.cave.land(p) == "cave_lava" if in_cave(p) else lava(p) + lava_rise > 0.0

func _pool(c: Vector2i) -> Array[Vector3]:
	var q := super(c)
	if q.is_empty(): return q
	var p := Vector2(q[0].x, q[0].y)      # no pond may lie on the edge of a cliff
	if river(p + Vector2(1, 1)) <= -1.0 and raised_at(p).any(func(m: Dictionary) -> bool: return m.kind != "split" and p.distance_to(m.pos) < m.size): return []
	for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2.ZERO]:
		var at: Vector2 = p + o * q[0].z * 1.3
		if level(at) != level(p) or lava(at) > -0.5: return []
	return q

# ------------------------------------------------------------ landmarks
func _place_marks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number + 77
	var smoke: Vector2 = isles[2][0]
	_mark("The Forge", "volcano", 7600.0, smoke, rng)
	for m: Array in _famous():
		for i in 900:
			var p := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * MAIN
			if not _fits(m, p, marks): continue
			_mark(m[0], m[1], m[2], p, rng)
			break
	for s: Array in isles: marks.append({"name": s[5], "kind": "isle", "pos": s[0], "size": s[1] * 0.8, "turn": 0.0})

func _famous() -> Array:
	return [
		["Old Smoker", "volcano", 9500.0, 13000.0, func(p: Vector2) -> bool: return p.x > 0.0 and absf(climate(p)) < 0.4],
		["Split Mountain", "split", 6000.0, 9000.0, func(p: Vector2) -> bool: return absf(climate(p)) < 0.35],
		["The Kettles", "springs", 4000.0, 6000.0, func(p: Vector2) -> bool: return height(p) > 0.25 and climate(p) > -0.1 and climate(p) < 0.5],
		["Warm Hollow", "springs", 3000.0, 5000.0, func(p: Vector2) -> bool: return height(p) > 0.25 and climate(p) > 0.3],
		["Black Pits", "tar", 4200.0, 6000.0, func(p: Vector2) -> bool: return height(p) > 0.25 and climate(p) < -0.05 and climate(p) > -0.5],
		["Sticky Fen", "tar", 3000.0, 6000.0, func(p: Vector2) -> bool: return height(p) > 0.25 and climate(p) < 0.1],
		["The Dead Giant", "giant", 260.0, 5000.0, func(p: Vector2) -> bool: return height(p) > 0.2 and absf(climate(p)) < 0.25],
		["The Long Bones", "bones", 420.0, 4000.0, func(p: Vector2) -> bool: return height(p) > 0.2 and climate(p) < -0.1],
		["The Ribs", "bones", 420.0, 4000.0, func(p: Vector2) -> bool: return height(p) > 0.15 and climate(p) > 0.25],
		["The Circle", "stones", 260.0, 4000.0, func(p: Vector2) -> bool: return height(p) > 0.2 and wood(p) < 0.0],
		["The Watchers", "stones", 260.0, 4000.0, func(p: Vector2) -> bool: return height(p) > 0.2 and climate(p) > 0.1 and wood(p) < 0.1],
		["The Gate", "arch", 260.0, 2500.0, func(p: Vector2) -> bool: return height(p) > 0.1 and climate(p) < 0.1],
		["The Eye", "arch", 260.0, 2500.0, func(p: Vector2) -> bool: return height(p) > 0.1 and climate(p) > 0.0]]

## Is there room for a landmark [name, kind, size, how far from the sea, rule], away from the others?
func _fits(m: Array, p: Vector2, others: Array) -> bool:
	if inland(p) < m[3] or not m[4].call(p): return false
	if others.any(func(o: Dictionary) -> bool: return o.pos.distance_to(p) < o.size + m[2] + 5000.0): return false
	if m[2] >= 1000.0: return true
	return not range(12).any(func(k: int) -> bool:      # what stands on the ground needs level, dry ground
		var q: Vector2 = p + Vector2.from_angle(k * TAU / 12.0) * (m[2] if k % 2 else m[2] * 0.5)
		return level(q) != level(p) or river(q) > -0.9 or bog(q) > -0.2 or height(q) < 0.05)

func _mark(name: String, kind: String, size: float, p: Vector2, rng: RandomNumberGenerator) -> void:
	var m := {"name": name, "kind": kind, "pos": p, "size": size, "turn": rng.randf_range(-0.6, 0.6)}
	marks.append(m)
	if kind in ["volcano", "split", "springs", "tar"]:
		var a := Vector2i(((p - Vector2(size, size)) / ZONE).floor())
		var b := Vector2i(((p + Vector2(size, size)) / ZONE).floor())
		for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): near_raised.get_or_add(Vector2i(x, y), []).append(m)
	match kind:
		"volcano", "split": raised.append(m)
		"springs":
			springs.append(m)
			raised.append(m)
		"tar":
			tars.append(m)
			raised.append(m)
		"giant": blocks.append(Vector3(p.x, p.y - 8, 52.0))
		"bones": for x in range(-6, 7): blocks.append(Vector3(p.x + x * 38.0, p.y - 26.0 - 10.0 * cos(x * 0.25), 24.0))
		"stones": for k in 9: blocks.append(Vector3(p.x + cos(k * TAU / 9.0) * 170.0, p.y + sin(k * TAU / 9.0) * 128.0, 20.0))
		"arch": for x: float in [-92.0, 92.0]: blocks.append(Vector3(p.x + x, p.y - 6, 36.0))

func marks_in(c: Vector2i) -> Array: return marks.filter(func(m: Dictionary) -> bool: return m.kind in ["giant", "bones", "stones", "arch"] and chunk_of(m.pos) == c)

## A beach in mild weather on the main island, with forest behind it and a pond not far away
func _find_start() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var best := INF
	for i in 500:
		var way := Vector2.from_angle(rng.randf() * TAU)
		var far := MAIN * 1.2
		while far > 0.0 and MAIN * (0.80 + 0.36 * coast.get_noise_2dv(way * far)) - far < -500.0: far -= 400.0
		while far > 0.0 and height(way * far) < 0.045: far -= 25.0
		var p := way * far
		if absf(climate(p)) > 0.16 or ground(p) != SAND or biome(p) != "beach": continue
		if range(1, 30).any(func(k: int) -> bool: return height(p - way * k * 150.0) < -0.02): continue
		var in_there := biome(p - way * 900.0)
		if in_there not in ["forest", "plains", "redwood"]: continue
		var q := pond_near(p)
		if q == Vector3.INF: continue
		var d := p.distance_to(Vector2(q.x, q.y))
		if d < best:
			best = d
			start = p
		if best < 1100.0: return

# ------------------------------------------------------------ things to gather
## The picture for a tree. Big ones block the way further
static func tree_of(b: int, look: int, c: float) -> String:
	var n := look % 100
	match b:
		BEACH, CORAL: return "palm" if c < 0.12 else "conifer"
		REDWOOD: return "redwood" if n < 58 else "conifer"
		SWAMP: return "cypress"
		MANGROVE: return "mangrove"
		BAMBOO: return "bamboo_tall" if n < 86 else "palm"
		BADLANDS: return "cactus" if n < 70 else "deadtree"
		TAR, SALT, VOLCANO: return "deadtree"
		ALPINE: return "conifer"
		SNOW, GLACIER: return "conifer_snow"
		PLAINS: if c < -0.14: return "acacia"
	if c > 0.36: return "conifer_snow"
	return "leafy" if n < clampf(38.0 - c * 230.0, 0.0, 92.0) else "conifer"

func _could(x: int, y: int, near_ponds: Array[Vector3], rng: RandomNumberGenerator) -> Array:
	rng.seed = hash(Vector3i(x, y, number + 5))
	var p := (Vector2(x, y) + Vector2(rng.randf(), rng.randf())) * (CHUNK / GRID)
	var roll := rng.randf()
	var hold := rng.randf()
	var h := height(p)
	if h < -0.045 or p.distance_to(start) < 60.0: return []
	var t := relief(p, h)
	var b := biome_number(p, h, t)
	if h < 0.0 and b != MANGROVE: return []
	var c := climate(p)
	var w := wet(p, near_ponds)
	var list: Array = extra.get(b, [])
	if w > -0.45:
		if w > -0.10 or not extra.has("river") or b in [VOLCANO, LAVA, TAR, SPRINGS, GLACIER]: return []
		list = extra["river"]
	else:
		for q in near_ponds:      # room to stand and drink
			if p.distance_to(Vector2(q.x, q.y)) < q.z * 1.14 + 60.0: return []
		var o: Array = ODDS.get(b, [])
		if o.is_empty(): return []
		if b == SNOW and wood(p) < 0.06: o = [0.05, 0.02, 0.10, 0.09]
		for i in 4:
			if roll < o[i]: return _here(["tree", "bush", "tuft", "rock"][i], p, hold, c, b, t)
			roll -= o[i]
	for e: Array in list:
		if c < e[2] or c > e[3]: continue
		if roll < e[1]: return _here(e[0], p, hold, c, b, t)
		roll -= e[1]
	return []

func _here(kind: String, p: Vector2, hold: float, c: float, b: int, t: float) -> Array:
	if cliff(p) != 0 or lava(p) > -0.35 or blocked(p): return []
	for m: Dictionary in marks_by(p):
		if m.size < 1000.0 and p.distance_to(m.pos) < m.size * 0.9: return []
	return [kind, p, hold, c, b]

func things_of(c: Vector2i) -> Array:
	var corner := Vector2(c) * CHUNK
	if in_cave(corner + Vector2(CHUNK, CHUNK) * 0.5): return Island.cave.things_of(c)
	if inland(corner + Vector2(CHUNK, CHUNK) * 0.5) < -6000.0: return []
	var near_ponds := ponds_of(c)
	var rng := RandomNumberGenerator.new()
	var could := {}
	for y in range(-1, GRID + 1):
		for x in range(-1, GRID + 1):
			var k := _could(c.x * GRID + x, c.y * GRID + y, near_ponds, rng)
			if k.is_empty(): continue
			k.append(k[0] == "tree" and k[4] == REDWOOD and tree_of(REDWOOD, _look(c.x * GRID + x, c.y * GRID + y), k[3]) == "redwood")
			could[Vector2i(x, y)] = k
	var list := []
	for at: Vector2i in could:
		if at.x < 0 or at.y < 0 or at.x >= GRID or at.y >= GRID: continue
		var k: Array = could[at]
		var stays := true
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var o: Array = could.get(at + Vector2i(dx, dy), [])
				if (dx != 0 or dy != 0) and not o.is_empty() and o[2] > k[2] and o[1].distance_to(k[1]) < (74.0 if o[5] or k[5] else 46.0): stays = false
		if not stays: continue
		var t := {"kind": k[0], "pos": k[1], "left": Items.THINGS[k[0]].left, "climate": k[3], "biome": k[4], "look": _look(c.x * GRID + at.x, c.y * GRID + at.y)}
		if k[5]: t["solid"] = 26.0
		list.append([thing_id(c, at.y * GRID + at.x), t])
	return list

static func _look(x: int, y: int) -> int: return absi(hash(Vector2i(x, y))) % 1000000

# ------------------------------------------------------------ what a chunk looks like (on another thread)
## Small things that are only there to look at: [picture, how many, biomes, rule]. Rule: 1 dry land, 2 in shallow water, 3 on pools, 4 only in the open
const DECOR := [
	["blades", 1500, [PLAINS, WOODS, REDWOOD, ALPINE, SWAMP, BAMBOO, SPRINGS, MANGROVE], 1, 3], ["blades", 1500, [PLAINS, ALPINE, SWAMP], 1, 3], ["fern", 150, [WOODS, REDWOOD, BAMBOO, SWAMP], 1, 3], ["fern", 90, [REDWOOD, BAMBOO], 1, 3],
	["flower", 90, [ALPINE, PLAINS, WOODS], 4, 3], ["flower", 260, [ALPINE], 4, 3], ["dryblade", 110, [BADLANDS, TAR, SALT, BEACH], 1, 2], ["pebble", 70, [BEACH, BADLANDS, ALPINE, VOLCANO, GLACIER, SNOW, SPRINGS, CORAL], 1, 3],
	["lily", 120, [SWAMP], 3, 2], ["coral", 260, [CORAL], 2, 4], ["cattail", 60, [SWAMP], 3, 2],
]

func work(c: Vector2i) -> Dictionary:
	var corner := Vector2(c) * CHUNK
	var pools := ponds_of(c)
	var cave := in_cave(corner + Vector2(CHUNK, CHUNK) * 0.5)
	# height, wood, water and climate
	var shoreline := false
	var data := PackedFloat32Array()
	data.resize(SAMPLES * SAMPLES * 4)
	var i := 0
	for y in SAMPLES:
		for x in SAMPLES:
			var p := corner + Vector2(x, y) * (CHUNK / (SAMPLES - 1))
			data[i] = height(p)
			data[i + 1] = wood(p)
			data[i + 2] = wet(p, pools)
			# Conservative high tide and river margins, including the shader's edge noise.
			if not shoreline and (data[i] < 0.055 or data[i + 2] > -0.24): shoreline = true
			data[i + 3] = climate(p)
			i += 4
	var img := Image.create_from_data(SAMPLES, SAMPLES, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	# relief, how near a way up is, the biome's number, lava. Wider than the chunk: cliffs are seen from a little way off
	var more := PackedFloat32Array()
	more.resize(FINE * FINE * 4)
	var kinds := PackedByteArray()
	kinds.resize(FINE * FINE)
	i = 0
	for y in FINE:
		for x in FINE:
			var p := corner + Vector2(x, y) * HILL - Vector2(RIM, RIM)
			var h := height(p)
			var t := relief(p, h) if not cave else 0.5
			var b := biome_number(p, h, t) if x % 2 == 0 and y % 2 == 0 or cave else int(kinds[(y - y % 2) * FINE + x - x % 2])
			if b == CAVE_WALL: t = 1.6
			kinds[i / 4] = b
			more[i] = t
			more[i + 1] = way_up(p) if not cave else 1.0
			more[i + 2] = b
			more[i + 3] = lava(p) if not cave else 0.8 if b == CAVE_LAVA else -0.6
			i += 4
	var img2 := Image.create_from_data(FINE, FINE, false, Image.FORMAT_RGBAF, more.to_byte_array())
	img2.convert(Image.FORMAT_RGBAH)
	var green := decor_of(c, kinds, pools)
	if cave and Island.cave.has_method("decor"): green.append_array(Island.cave.decor(c))
	return {"image": img, "more": img2, "decor": green, "things": things_of(c), "marks": marks_in(c), "shoreline": shoreline}

## [[picture, twelve numbers for each: where, how big, how light], ...]
func decor_of(c: Vector2i, kinds: PackedByteArray, pools: Array[Vector3]) -> Array:
	var corner := Vector2(c) * CHUNK
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 11))
	var present := {}
	for k in range(0, kinds.size(), 7): present[kinds[k]] = true
	var out := []
	for d: Array in DECOR:
		if not d[2].any(func(b: int) -> bool: return present.has(b)): continue
		var spots: Array = []
		for v in d[4]: spots.append([])
		for k in d[1]:
			var at := Vector2(rng.randf(), rng.randf()) * CHUNK
			var v := rng.randi() % int(d[4])
			var g := Vector2i(((at + Vector2(RIM, RIM)) / HILL).round())
			var b: int = kinds[g.y * FINE + g.x]
			if b not in d[2]: continue
			var p := corner + at
			var h := height(p)
			var w := wet(p, pools)
			match int(d[3]):
				1: if h < 0.07 and b != CORAL and b != BEACH or h < 0.02 or w > -0.15 or cliff(p) != 0: continue
				2: if h > -0.012 or h < -0.13: continue
				3: if h < 0.02 or w < 0.05 or w > 0.5 and d[0] == "cattail": continue
				4:
					if h < 0.10 or w > -0.3 or wood(p) > 0.12 or woods.get_noise_2dv(p * 9.0) < (0.05 if b != ALPINE else -0.15) or cliff(p) != 0: continue
			if d[0] == "blades" and b == WOODS and rng.randf() < 0.6: continue
			spots[v].append([p, climate(p), b])
		for v in d[4]:
			if spots[v].is_empty(): continue
			spots[v].sort_custom(func(m: Array, n: Array) -> bool: return m[0].y < n[0].y)
			var list := PackedFloat32Array()
			for s: Array in spots[v]:
				var size := rng.randf_range(0.55, 1.15) * (1.25 if s[2] == SWAMP else 1.0) * (0.80 if d[0] == "blades" else 1.0)
				var light := (1.22 if d[0] == "blades" else 1.0) - rng.randf() * 0.26
				var dry := smoothstep(-0.12, -0.40, s[1]) if d[0] in ["blades", "fern"] else 0.0
				var tint := Color(light * (1.0 + 0.5 * dry), light, light * (1.0 - 0.3 * dry), 1.0)
				if d[0] == "pebble": tint = Thing.STONE.get(s[2], Color.WHITE)
				list.append_array([size, 0.0, 0.0, s[0].x - corner.x, 0.0, size, 0.0, s[0].y - corner.y, tint.r, tint.g, tint.b, 1.0])
			out.append([d[0] + str(v), list])
	return out
