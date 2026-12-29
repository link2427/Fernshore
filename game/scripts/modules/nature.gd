class_name Nature extends Module
## Soil, water and plants: rain and sun make leaves, leaves make fruit, and everything that eats hangs on them. The host works it out; a friend is sent the soil around them.
## The land is divided into cells of 128 units (5 m). Each has water, plant food and grass, all from 0 to 1.
## Animals eat the grass (animals.gd), rain and seasons come from sky.gd.

const REACH := 2100.0          # plants live this far around every player
const ROUND := 5.0             # seconds in which every cell gets its turn
const WET := 0.35              # with this much water a plant grows at full speed
const RICH := 0.30
const DRY := 0.10              # below this plants wither
const FIRST_SOWN := 1 << 40    # numbers of plants that were not there when the world was made
const MOST_SOWN := 4000
const SIDE := 16               # cells along each side of what a friend is sent
const PLANTS := ["tree", "bush", "tuft", "reed", "bamboo", "mushroom", "coconut"]
const NAMES := {"tree": "Tree", "bush": "Berry bush", "tuft": "Fibre plant", "reed": "Reed", "bamboo": "Bamboo", "mushroom": "Mushrooms", "coconut": "Coconuts"}
const GRASS := {"plains": 1.0, "alpine": 0.95, "forest": 0.55, "redwood": 0.45, "swamp": 0.75, "bamboo": 0.45, "mangrove": 0.35, "hot_springs": 0.7, "tar": 0.45, "badlands": 0.25, "snow": 0.35, "volcano": 0.30, "beach": 0.08, "coral": 0.05}      # the most that grows there
const DAMP := {"swamp": 0.75, "mangrove": 0.75, "bamboo": 0.42, "redwood": 0.38, "forest": 0.24, "alpine": 0.28, "hot_springs": 0.30, "badlands": 0.10, "salt": 0.04, "volcano": 0.14}

## What a plant asks for: light for full growth, water and plant food (1 = WET, RICH), the soils it does well in, and
## for how many days its roots carry it once the soil is dry. Tall ones stand in the sun themselves
const NEEDS := {
	"tree": {"sun": 0.70, "wet": 1.0, "food": 0.8, "likes": ["loam", "clay", "peat", "stony", "ash"], "roots": 2.0, "tall": true},
	"coconut": {"sun": 0.75, "wet": 0.7, "food": 0.4, "likes": ["sand"], "roots": 1.5, "tall": true},
	"bush": {"sun": 0.55, "wet": 1.0, "food": 1.1, "likes": ["loam", "clay", "peat"], "roots": 0.8},
	"tuft": {"sun": 0.60, "wet": 0.8, "food": 0.7, "likes": ["loam", "sand", "stony", "clay", "ash"], "roots": 0.7},
	"reed": {"sun": 0.60, "wet": 1.6, "food": 1.0, "likes": ["peat", "clay", "loam"], "roots": 0.4},
	"bamboo": {"sun": 0.50, "wet": 1.3, "food": 1.1, "likes": ["loam", "peat"], "roots": 0.7},
	"mushroom": {"sun": 0.0, "wet": 1.3, "food": 1.3, "likes": ["loam", "peat"], "roots": 0.35},
}
const HERB := {"sun": 0.50, "wet": 0.9, "food": 0.8, "likes": ["loam", "clay", "peat", "stony", "sand", "ash"], "roots": 0.6}
const EARTH := {"beach": "sand", "coral": "sand", "salt": "sand", "badlands": "clay", "hot_springs": "clay", "swamp": "peat", "mangrove": "peat", "tar": "peat", "alpine": "stony", "snow": "stony", "glacier": "stony", "volcano": "ash"}      # loam elsewhere
const LOSES := {"sand": 1.5, "stony": 1.25, "ash": 1.1, "loam": 1.0, "clay": 0.85, "peat": 0.6}      # how fast each dries out
const LEAFY := {"tree": 2.6, "bamboo": 1.0, "bush": 0.6, "reed": 0.5}      # what all its leaves are worth, in cells of grass

var life := {}                 # plant -> [energy 0 to 1.5, leaves 0 to 1]
var dead := {}                 # plants that died where they stood: 1, or 2 once something young has come up for them
var leaves := {}               # a friend's: plant -> leaves and energy in two bytes
var rng := RandomNumberGenerator.new()
var time := 0.0
var soil := {}                 # cell -> [water, food, grass, when it was last worked out]
var fixed := {}                # cell -> what never changes there: [wetness, most grass, climate, soil]
var active := {}               # cells near a player
var skies := {}                # chunk -> [rain, warmth], for this round
var turn: Array = []
var turn_wait := 0.0
var due := 0.0
var pace := 0.0                # cells per second
var next_id := FIRST_SOWN
var parched := {}              # plants short of water, and for how long
var send_wait := 0.0
var ground_near := []          # a friend's piece of soil: [first cell, bytes]
var look_next := 0
var card: PanelContainer       # what the thing under the mouse needs
var bars := []
var title: Label
var state: Label
var animal_info: Label
var asked_at := 0.0
var seen := {}                 # what the host said about the animal under the mouse

func _init() -> void: rng.randomize()

func begin() -> void:
	if card == null: _make_card()

func clear() -> void:
	for d: Dictionary in [soil, fixed, active, skies, parched, seen, life, leaves, dead]: d.clear()
	turn.clear()
	ground_near = []
	time = 0.0
	turn_wait = 0.0
	next_id = FIRST_SOWN
	if card: card.hide()

static func light(dark: float, wet: float) -> float: return (1.0 - dark) * (1.0 - 0.45 * wet)
static func enough(have: float, need: float) -> float: return clampf(have / need, 0.0, 1.0)
static func is_plant(kind: String) -> bool: return kind in PLANTS or Medical.HERBS.has(kind)
## How well things grow at a temperature, 0 to 1
static func warmth(degrees: float) -> float: return clampf((degrees + 4.0) / 16.0, 0.06, 1.0) * clampf((46.0 - degrees) / 10.0, 0.25, 1.0)

## Trees take light from what grows under them
static func shade(island: Island, c: Vector2i) -> float:
	var n := 0
	for id: int in island.cells.get(c, []):
		if island.things[id].kind == "tree" and island.things[id].left > 0 and not island.things[id].get("dead", false): n += 1
	return minf(0.7, n * 0.22)

func middle(c: Vector2i) -> Vector2: return (Vector2(c) + Vector2(0.5, 0.5)) * Island.CELL

## What grows in dry land needs less water
func modest(c: Vector2i) -> float: return clampf(_facts(c)[0] / 0.22, 0.35, 1.0)

func _facts(c: Vector2i) -> Array:
	if not fixed.has(c):
		var i: Island = main.island
		var p := middle(c)
		var cold := i.climate(p)
		var what := i.biome(p)
		var near := i.wet(p, i.ponds_of(i.chunk_of(p)))      # damp beside rivers and ponds
		var damp := clampf(DAMP.get(what, 0.21) - 0.20 * maxf(0.0, -cold) + 0.55 * smoothstep(-1.0, 0.0, near), 0.03, 0.85)
		var most: float = GRASS.get(what, 0.0) if i.natural_ground(p) in [Island.GRASS, Island.FOREST, Island.SAND] else 0.0
		if what not in ["snow", "alpine"]: most *= 1.0 - smoothstep(0.30, 0.65, cold)
		fixed[c] = [damp, most, cold, EARTH.get(what, "loam")]
	return fixed[c]

## The state of a cell right now
func cell(c: Vector2i) -> Array:
	if not soil.has(c):
		var f := _facts(c)
		soil[c] = [clampf(f[0] + rng.randf_range(0.10, 0.35), 0.0, 1.0), rng.randf_range(0.55, 0.85), f[1] * rng.randf_range(0.6, 0.9), time]
	var s: Array = soil[c]
	if time - s[3] > ROUND * 0.6: _live(c, s, minf(time - s[3], 120.0))
	return s

func at(p: Vector2) -> Array: return cell(main.island.cell_of(p))

## Does this plant grow by the rules here? Others, far from everybody, just come back after a while
func tends(id: int) -> bool:
	if dead.has(id): return true      # nothing grows on it again
	var t: Dictionary = main.island.things.get(id, {})
	return not t.is_empty() and is_plant(t.kind) and active.has(main.island.cell_of(t.pos))

## Cleared stumps and exhausted deposits stay down as long as a building
## occupies that ground. Their existing growth clocks resume after removal.
func covered(t: Dictionary) -> bool:
	if t.is_empty() or t.left > 0: return false
	var build: Build = main.mod.build
	var cell := build.square(t.pos)
	if build.frame.surfaces.has(cell) or build.frame.covers[0].has(cell): return true
	if t.get("solid", Items.THINGS[t.kind].get("solid",0.0)) <= 0: return false
	for o: Dictionary in main.mod.objects.near(t.pos, 34):
		if o.data.get("level",0) == 0 and Buildings.KINDS.has(o.kind): return true
	return false

func _sky(p: Vector2) -> Array:
	var c: Vector2i = main.island.chunk_of(p)
	if not skies.has(c):
		var w: Dictionary = main.mod.sky.weather_at(p)
		skies[c] = [w.rain + 0.3 * w.snow, warmth(main.mod.sky.temperature(p))]
	return skies[c]

func host_step(dt: float) -> void:
	time += dt
	turn_wait -= dt
	if turn_wait <= 0.0: _round()
	due += pace * dt
	while due >= 1.0 and not turn.is_empty():
		due -= 1.0
		cell(turn.pop_back())
	send_wait -= dt
	if send_wait <= 0.0:
		send_wait = 2.0
		for a: Actor in main.players():
			if a != main.me: main.tell(a.id, "soil", around(a.position))

func _round() -> void:
	turn_wait = ROUND
	turn.clear()
	active.clear()
	skies.clear()
	due = 0.0
	var r := int(REACH / Island.CELL)
	for a: Actor in main.players():
		if World3.in_cave(a.position): continue
		var mid: Vector2i = main.island.cell_of(a.position)
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var c := mid + Vector2i(x, y)
				if x * x + y * y > r * r or active.has(c) or not main.island.is_known(main.island.chunk_of(middle(c))): continue
				active[c] = true
				turn.append(c)
	pace = turn.size() / ROUND * 1.3      # a little faster than needed, so nothing is left when the next round starts
	if soil.size() > 9000: _forget()

func _forget() -> void:
	var people: Array = main.players().map(func(a: Actor) -> Vector2i: return main.island.cell_of(a.position))
	for c: Vector2i in soil.keys():
		if not people.any(func(p: Vector2i) -> bool: return p.distance_to(c) < 40.0):
			soil.erase(c)
			fixed.erase(c)
	for id: int in life.keys(): if not main.island.things.has(id): life.erase(id)

## What `dt` seconds do to the soil, grass and plants of a cell
func _live(c: Vector2i, s: Array, dt: float) -> void:
	s[3] = time
	var f := _facts(c)
	var p := middle(c)
	var sky := _sky(p)
	var sun := light(main.dark(), sky[0])
	var seep: float = main.mod.rivers.flow.wetland(p)
	var earth: String = f[3] if f.size() > 3 else "loam"
	var damp: float = f[0] * (1.0 + minf(0.0, seep)) * smoothstep(-0.12, 0.62, main.mod.sky.reserve)      # the ground water sinks in a drought
	# rain fills the soil, sun and heat dry it, and near open water it stays damp
	s[0] += dt * (sky[0] * 0.0050 * (1.0 - s[0]) - s[0] * 0.0019 * LOSES[earth] * (0.30 + sun) * (1.0 + 1.4 * maxf(0.0, -f[2])) + maxf(0.0, damp - s[0]) * 0.0030)
	# A drained wetland loses its groundwater. New banks wick moisture back into the roots.
	if seep > 0.0: s[0] += maxf(0.0, 0.85 - s[0]) * (1.0 - exp(-0.009 * dt * seep))
	elif seep < 0.0: s[0] *= exp(0.007 * dt * seep)
	s[1] += dt * (1.0 - s[1]) * 0.00035
	var low := sun * (1.0 - shade(main.island, c))
	var faster: float = main.mod.rules.set_to.get("growth", 1.0)
	var hardy := modest(c)
	if seep > 0.0 and main.island.ground(p) in [Island.RIVER, Island.POND]:
		s[2] = maxf(0.0, s[2] - dt * 0.002)
	elif f[1] > 0.0:
		var grown: float = 0.0040 * low * sky[1] * enough(s[0], WET * hardy) * enough(s[1], RICH) * (s[2] + 0.02) * maxf(0.0, 1.0 - s[2] / f[1]) * dt * faster
		s[2] = clampf(s[2] + grown - 0.0006 * dt * (1.0 - enough(s[0], WET * hardy * 0.5)) * clampf(s[2] / 0.3, 0.15, 1.0), 0.0, 1.0)
		s[0] -= grown * 0.10
		s[1] -= grown * 0.12
	for id: int in main.island.cells.get(c, []).duplicate(): _plant(id, s, sun, low, sky[1] * faster, earth, dt, hardy)
	s[0] = clampf(s[0], 0.0, 1.0)
	s[1] = clampf(s[1], 0.0, 1.0)

func _each(kind: String) -> float: return Items.THINGS[kind].back / Items.THINGS[kind].left      # seconds for one more stick, berry or fibre in good conditions

## A plant lives on its energy, 0 to 1.5, and on nothing else. Leaves make it from light, water and plant food: whichever is
## shortest sets the pace, and the kind of soil and the warmth help or hinder. Staying alive costs some all the time, more in
## dry soil, less with few leaves. When the store runs low it drops leaves to save the rest. Empty, it loses its fruit and
## then dies. New leaves, fruit and seed are all paid for from the store, so it comes back as slowly as it can earn.
const UPKEEP := 0.35           # a day, for a plant with roots of 1 in full leaf
const LOW := 0.7               # below this it lets leaves go
const FLUSH := 0.45            # leaves it can grow in a day at most
func _plant(id: int, s: Array, sun: float, low: float, vigour: float, earth: String, dt: float, hardy := 1.0) -> void:
	var t: Dictionary = main.island.things[id]
	if not is_plant(t.kind) or covered(t): return
	if dead.has(id):
		t.dead = true
		_heirs(id, t, s, hardy, dt)
		return
	var o: Dictionary = NEEDS.get(t.kind, HERB)
	if not life.has(id): life[id] = [rng.randf_range(0.35, 0.8), 1.0]
	var b: Array = life[id]
	var most: int = Items.THINGS[t.kind].left
	var each := _each(t.kind)
	var k := 2.0 * dt / each
	var e: Array = main.island.changed.get(id, [])
	var deep: bool = o.get("tall", false) and main.mod.sky.reserve > 0.22      # tree roots reach the ground water, while there is any
	var made: float = makes(o, sun if o.get("tall", false) else low, [maxf(s[0], WET * hardy * 0.6), s[1]] if deep else s, hardy, earth) * vigour * (0.04 + 0.96 * b[1] * b[1])
	var dry := 0.0 if deep else 1.0 - enough(s[0], WET * hardy * minf(o.wet, 1.0) * 0.5)
	b[0] += made * k - UPKEEP / o.roots * (0.25 + 0.75 * b[1]) * (1.0 + 0.3 * dry) * dt / main.DAY
	if b[0] < LOW and made * main.DAY / each < UPKEEP / o.roots:      # it earns less than it needs
		var shed := minf(b[1], 0.8 * (1.0 - maxf(0.0, b[0]) / LOW) * dt / main.DAY)
		b[1] -= shed
		b[0] += shed * 0.06
	elif b[1] < 1.0 and b[0] > 0.1:
		var grown := minf(1.0 - b[1], minf(FLUSH * minf(1.0, b[0] / LOW) * dt / main.DAY, b[0]))
		b[1] += grown
		b[0] -= grown * 0.6
	if t.left < most and not e.is_empty():
		if b[1] > 0.5 and b[0] > 0.0:
			var spent := minf(b[0], k)
			b[0] -= spent
			e[1] -= spent * each
			if e[1] <= 0.0:
				_leave(id, t.left + 1)
				s[0] -= 0.012
				s[1] -= 0.015
	elif b[0] > 1.0 and rng.randf() < dt * made * 0.00030:
		b[0] -= 0.5
		_spread(t)
	b[0] = clampf(b[0], 0.0, 1.5)
	b[1] = clampf(b[1], 0.0, 1.0)
	if b[0] > 0.0:
		parched.erase(id)
		return
	parched[id] = parched.get(id, 0.0) + dt
	if parched[id] < 0.5 * o.roots * main.DAY: return
	parched[id] = 0.0
	b[1] = 0.0
	if t.kind != "tree" and t.left > 0: _leave(id, t.left - 1)
	else:
		s[1] += 0.03      # it feeds what comes after it
		die([id])

## The end of a plant. A tree stays standing as dead wood, small ones crumble. None of them grows again
func die(ids: Array) -> void:
	var gone := []
	for id: int in ids:
		var t: Dictionary = main.island.things.get(id, {})
		if t.is_empty() or dead.has(id): continue
		life.erase(id)
		parched.erase(id)
		if id >= FIRST_SOWN and (t.kind != "tree" or t.left < 2): main.tell_all("unsow", id)
		else: gone.append(id)
	if not gone.is_empty(): main.tell_all("dead", gone)

func _dies(id: int, how := 1) -> void:
	dead[id] = how
	if main.island.things.has(id): main.island.things[id].dead = true

## Seeds lie in the ground where a plant has died. Once it is moist enough, one of them comes up.
func _heirs(id: int, t: Dictionary, s: Array, hardy: float, dt: float) -> void:
	if dead[id] > 1 or s[0] < WET * hardy * 0.7 or s[1] < 0.3 or rng.randf() > dt * 0.0009: return
	if _spread(t, 40.0, 130.0): dead[id] = 2

## Fire goes over a place. Grass and small plants burn off and come up again from their roots, most trees die.
func burned(p: Vector2, far: float) -> Array:
	var bare := []
	var killed := []
	var i: Island = main.island
	for id: int in i.near(p, far):
		var t: Dictionary = i.things[id]
		if t.left <= 0 or t.kind == "rock" or not Items.THINGS[t.kind].get("burns", t.kind in ["tree", "bush", "tuft"] or t.kind.begins_with("herb")): continue
		if t.kind == "tree":
			if dead.has(id) and rng.randf() < 0.5: bare.append(id)      # dead wood burns to the ground
			elif rng.randf() < 0.6: killed.append(id)
			else: life[id] = [0.35, 0.0]
		elif id >= FIRST_SOWN: killed.append(id)
		else:
			bare.append(id)
			life[id] = [0.25, 0.0]
	var c := i.cell_of(p)
	for x in range(-1, 2):
		for y in range(-1, 2):
			var q := c + Vector2i(x, y)
			if not soil.has(q) or middle(q).distance_to(p) > far + 20.0: continue
			soil[q][0] *= 0.7
			soil[q][1] = minf(1.0, soil[q][1] + 0.12)      # ash
			soil[q][2] = minf(soil[q][2], 0.03)
	die(killed)
	return bare

## How much a plant can make here, 0 to 1
static func makes(o: Dictionary, shine: float, s: Array, hardy: float, earth: String) -> float:
	var light_in: float = enough(shine, o.sun) if o.sun > 0.0 else 1.0
	return minf(light_in, minf(enough(s[0], WET * hardy * o.wet), enough(s[1], RICH * o.food))) * (1.0 if earth in o.likes else 0.6)

## 0 bare to 1 in full leaf, on either computer
func leaf_of(id: int) -> float:
	if dead.has(id): return 0.0
	return life[id][1] if main.hosting and life.has(id) else (leaves.get(id, 0xFFFF) >> 8) / 255.0
func energy_of(id: int) -> float:
	if dead.has(id): return 0.0
	return life[id][0] / 1.5 if main.hosting and life.has(id) else (leaves.get(id, 0xFF80) & 0xFF) / 255.0

## An animal strips leaves; returns how much it got, in the measure of graze()
func browse(id: int, want: float) -> float:
	var t: Dictionary = main.island.things.get(id, {})
	if t.is_empty() or dead.has(id): return 0.0
	if not life.has(id): life[id] = [0.5, 1.0]
	var much: float = LEAFY.get(t.kind, 0.5)
	var got := minf(want, maxf(0.0, life[id][1] - 0.08) * much)
	life[id][1] -= got / much
	return got

## How much there is to eat around a place, 0 to 1 of what could grow there. Decides how many animals it can feed
func plenty(p: Vector2) -> float:
	var there := 0.0
	var could := 0.0
	var guess: float = lerpf(0.12, 0.8, smoothstep(0.05, 0.6, main.mod.sky.reserve))
	for i in 24:
		var c: Vector2i = main.island.cell_of(p + Vector2.from_angle(i * 2.4) * (150.0 + i * 70.0))
		var most: float = _facts(c)[1]
		could += most
		there += soil[c][2] if soil.has(c) else most * guess
	return clampf(there / maxf(0.01, could) * 1.3, 0.0, 1.0) if could > 0.3 else guess

func _leave(id: int, n: int) -> void:
	main.tell_all("left", [id, n])
	if main.island.changed.has(id): main.island.changed[id][1] = _each(main.island.things[id].kind)

func gathered(_a: Actor, t: Dictionary) -> void:      # what was picked takes its time to come back
	for id: int in main.island.near(t.pos, 1.0):
		if is_plant(t.kind) and main.island.changed.has(id): main.island.changed[id][1] = _each(t.kind)

## A full-grown plant drops a seed. It only comes up where there is room, water and food.
func _spread(t: Dictionary, least := 45.0, most := 380.0) -> bool:
	var p: Vector2 = t.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(least, most)
	var i: Island = main.island
	if t.kind == "coconut" or i.sown.size() >= MOST_SOWN or i.ground(p) not in [Island.GRASS, Island.FOREST] or i.biome(p) != i.biome(t.pos) or i.cliff(p) != 0 or p.distance_to(i.start) < 60.0: return false
	if i.wet(p, i.ponds_of(i.chunk_of(p))) > (-0.45 if t.kind != "reed" else -0.05) or not i.near(p, 38.0).filter(_stands).is_empty() or i.near(p, 130.0).filter(_stands).size() > 9: return false
	var c := i.cell_of(p)
	if not soil.has(c) or soil[c][0] < 0.2 * modest(c) or soil[c][1] < 0.3: return false
	if t.kind != "tree" and shade(i, c) > 0.4: return false
	for f: Thing in main.fires.values():
		if f.position.distance_to(p) < 80.0: return false
	if not main.mod.objects.near(p, 110.0).is_empty(): return false      # not in somebody's house
	main.tell_all("sow", [next_id, t.kind, p.round(), t.climate, t.get("biome", -1)])
	next_id += 1
	return true

func _stands(id: int) -> bool: return main.island.things[id].kind == "tree" or not dead.has(id)

## An animal bites grass here; returns how much it got
func graze(p: Vector2, want: float) -> float:
	var s := at(p)
	var got := minf(want, maxf(0.0, s[2] - 0.04))
	s[2] -= got
	return got

func feed(p: Vector2, n: float) -> void:      # droppings and remains
	if World3.in_cave(p): return
	var s := at(p)
	s[1] = minf(1.0, s[1] + n)

# ------------------------------------------------------------ friends and saving
func around(p: Vector2) -> Array:
	var from: Vector2i = main.island.cell_of(p) - Vector2i(SIDE, SIDE) / 2
	var out := PackedByteArray()
	for y in SIDE:
		for x in SIDE:
			var s: Array = soil.get(from + Vector2i(x, y), [0.5, 0.5, 0.5, 0.0])
			for k in 3: out.append(int(s[k] * 255.0))
	var green := {}
	for y in SIDE:
		for x in SIDE:
			for id: int in main.island.cells.get(from + Vector2i(x, y), []):
				if life.has(id) and (life[id][1] < 0.95 or main.island.things[id].pos.distance_squared_to(p) < 202500.0): green[id] = int(life[id][1] * 255.0) << 8 | int(life[id][0] / 1.5 * 255.0)
	return [from, out, green]

## Water, food and grass of the soil at a spot, on either computer
func soil_at(p: Vector2) -> Array:
	var c: Vector2i = main.island.cell_of(p)
	if main.hosting: return soil.get(c, [0.5, 0.5, 0.5])
	if ground_near.is_empty(): return [0.5, 0.5, 0.5]
	var o: Vector2i = c - ground_near[0]
	if o.x < 0 or o.y < 0 or o.x >= SIDE or o.y >= SIDE: return [0.5, 0.5, 0.5]
	var i := (o.y * SIDE + o.x) * 3
	return [ground_near[1][i] / 255.0, ground_near[1][i + 1] / 255.0, ground_near[1][i + 2] / 255.0]

func told(what: String, d: Variant) -> bool:
	match what:
		"soil":
			ground_near = d
			leaves = d[2]
		"sow":
			main.island.sow(d[0], d[1], d[2], d[3], d[4])
			if main.scenery.shown.has(main.island.chunk_of(d[2])): main.scenery.waiting.append(d[0])
		"unsow":
			main.island.unsow(d)
			dead.erase(d)
			if main.spots.has(d):
				main.spots[d].queue_free()
				main.spots.erase(d)
				main.faded.erase(d)
		"dead": for id: int in d: _dies(id)
		"needs": seen = d
		_: return false
	return true

func asked(a: Actor, what: String, d: Variant) -> bool:
	if what != "needs": return false
	var b: Actor = main.actors.get(d) if d is int else null
	if b and b.kind != "player" and not b.dead and b.position.distance_to(a.position) < 1500.0: main.tell(a.id, "needs", needs_of(b))
	return true

func needs_of(b: Actor) -> Dictionary:
	var m := b.mind
	if m.is_empty(): return {}
	return {"id": b.id, "food": clampf((m.full + 120.0) / 3.0, 0.0, 100.0), "water": clampf(m.wet, 0.0, 100.0), "rest": m.rest, "wind": m.wind, "do": m.do, "young": m.age < Species.GROWN}

func world_for(_a: Actor) -> Variant: return {"sown": main.island.sown, "dead": dead}
func world_got(all: Variant) -> void:
	for id: int in all.get("dead", {}): _dies(id, all.dead[id])
	var d: Dictionary = all.sown
	for id: int in d: main.island.sow(id, d[id][0], d[id][1], d[id][2], d[id][3])

func save_world() -> Variant:
	var cells := []
	var n := PackedFloat32Array()
	for c: Vector2i in soil:
		cells.append(c)
		n.append_array([soil[c][0], soil[c][1], soil[c][2]])
	return {"cells": cells, "soil": n, "plants": PackedInt64Array(life.keys()), "life": _lives(), "next": next_id, "dead": dead.duplicate(), "sown": main.island.sown.duplicate(true)}

func _lives() -> PackedFloat32Array:
	var n := PackedFloat32Array()
	for b: Array in life.values(): n.append_array(b)
	return n

func load_world(d: Variant) -> void:
	var plants: PackedInt64Array = d.get("plants", PackedInt64Array())
	for i in plants.size(): life[plants[i]] = [d.life[i * 2], d.life[i * 2 + 1]]
	for i in d.cells.size(): soil[d.cells[i]] = [d.soil[i * 3], d.soil[i * 3 + 1], d.soil[i * 3 + 2], time]
	next_id = d.next
	world_got(d)

# ------------------------------------------------------------ on screen
func step(dt: float) -> void:
	var ids: Array = main.spots.keys()
	for i in mini(6, ids.size()):      # plants short of water turn brown
		look_next = (look_next + 1) % ids.size()
		var t: Thing = main.spots[ids[look_next]]
		if not is_plant(t.kind): continue
		var hardy := modest(main.island.cell_of(t.position))
		var d := snappedf(1.0 - leaf_of(ids[look_next]) * (0.65 + 0.35 * smoothstep(0.04 * hardy, 0.17 * hardy, soil_at(t.position)[0])), 0.0625)
		if d != t.dry:
			t.dry = d
			t.tint()
	if card: _show_card(dt)

func _make_card() -> void:
	title = UI.text("", "heading")
	state = UI.text("", "small", UI.QUIET)
	animal_info = UI.text("", "small", UI.QUIET)
	var kids := [title, state, animal_info]
	for i in 4:
		var l := UI.text("", "small")
		l.custom_minimum_size.x = 58.0
		var b := UI.bar(0.0, 100.0)
		b.custom_minimum_size = Vector2(96, 8)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bars.append([UI.row([l, b]), l, b])
		kids.append(bars[i][0])
	card = UI.card(UI.column(kids, 3))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.game.add_child(card)
	card.hide()

const TONES := {"Food": Color(0.85, 0.62, 0.27), "Water": Color(0.32, 0.60, 0.80), "Rest": Color(0.62, 0.55, 0.80), "Breath": Color(0.55, 0.72, 0.36), "Sun": Color(0.95, 0.82, 0.36), "Soil": Color(0.62, 0.45, 0.30), "Energy": Color(0.55, 0.72, 0.36)}
func fill_card(name_of: String, about: String, values: Array, info := "") -> void:
	title.text = name_of
	state.text = about
	animal_info.visible = info != ""
	animal_info.text = info
	for i in 4:
		bars[i][0].visible = i < values.size()
		if i >= values.size(): continue
		bars[i][1].text = values[i][0]
		bars[i][2].add_theme_stylebox_override("fill", UI.fill(TONES[values[i][0]]))
		bars[i][2].value = values[i][1]
	card.reset_size()
	card.show()

## The living animal under the mouse
func creature(p: Vector2) -> Actor:
	var best: Actor = null
	var near := INF
	for a: Actor in main.actors.values():
		if a.kind == "player" or a.dead: continue
		var width: float = Species.of(a.kind).wide * a.traits.get("size", 1.0)
		var d := a.animal_distance(p)
		if d < near and d < 26.0 + width:
			near = d
			best = a
	return best

const ACTIVITY := {
	"sleep": "Asleep", "eat": "Eating", "graze": "Grazing", "browse": "Browsing", "drink": "Drinking", "fish": "Fishing", "forage": "Foraging",
	"brood": "Brooding", "shelter": "Seeking cover", "watch": "Watching", "lurk": "Waiting", "charge": "Charging", "threat": "Warning", "fight": "Sparring",
	"flee": "Fleeing", "chase": "Chasing", "stalk": "Stalking", "flank": "Flanking", "strike": "Striking", "circle": "Circling"
}

func _field(p: Vector2) -> bool:
	if p.distance_squared_to(main.me.position) > 420.0 * 420.0: return false
	for o: Dictionary in main.mod.objects.near(p, 34.0, "plot"):
		if not main.mod.build.built(o) or main.mod.build.square(p) != main.mod.build.square(o.pos): continue
		var d: Dictionary = o.data
		var title_of := "Field"
		if d.has("crop"): title_of = "%s · %d%%" % [Items.NAMES[d.crop], floori(d.grow * 100.0)]
		var about := "Moist" if d.get("wet", false) else "Dry"
		if main.mod.rivers.flow.irrigated(o.pos): about = "Irrigated"
		elif main.mod.rivers.flow.wetland(o.pos) < -0.1: about = "Draining"
		fill_card(title_of, about, [["Water", d.get("water", 0.0) * 100.0], ["Soil", d.get("soil", 0.7) * 100.0]])
		return true
	return false

func _show_card(dt: float) -> void:
	card.hide()
	if main.me == null or main.me.dead or main.hud.typing() or not main.hud.game.visible or Prefs.get_it("immersive"): return
	if main.mod.rivers.survey and main.mod.rivers.survey.visible: return
	var p: Vector2 = main.pointer()
	var a := creature(p)
	if a:
		asked_at -= dt
		if main.hosting: seen = needs_of(a)
		elif asked_at <= 0.0:
			asked_at = 0.5
			main.ask("needs", a.id)
		if seen.get("id", 0) != a.id: return
		var n := seen
		var about := "Out of breath" if n.wind < 15.0 else "Starving" if n.food < 4.0 else "Thirsty" if n.water < 30.0 else "Hungry" if n.food < 40.0 else "Tired" if n.rest < 20.0 else "Content"
		about = ACTIVITY.get(n.do, about)
		var called: String = a.traits.get("name", "")
		var s := Species.of(a.kind)
		var length_m: float = s.get("length_m", 0.0) * a.traits.get("size", 1.0)
		if n.young: about = "Young · " + about
		if length_m > 0.0: about += " · ~%.1f m" % length_m
		if called != "": about = called + " · " + about
		fill_card(s.name, about, [["Food", n.food], ["Water", n.water], ["Rest", n.rest], ["Breath", n.wind]], main.bindings.label(KEY_K) + " · Field guide")
	elif not _field(p):
		if not main.me.hand_action.is_empty() or main.hud.target.get("pointed", false): return
		var best := {}
		var its := 0
		var near := 34.0
		for id: int in main.island.near(p, 60.0):
			var t: Dictionary = main.island.things[id]
			var d := p.distance_to(t.pos + Vector2(0, -12))
			if is_plant(t.kind) and d < near and t.pos.distance_to(main.me.position) < 420.0:
				near = d
				best = t
				its = id
		if best.is_empty(): return
		var s := soil_at(best.pos)
		var hardy := modest(main.island.cell_of(best.pos))
		var sun := light(main.dark(), main.mod.sky.rain) * (1.0 if best.kind == "tree" else 1.0 - shade(main.island, main.island.cell_of(best.pos)))
		var warm := warmth(main.mod.sky.temperature(best.pos))
		var o: Dictionary = NEEDS.get(best.kind, HERB)
		var leaf := leaf_of(its)
		var earth: String = EARTH.get(main.island.biome(best.pos), "loam")
		var about := "Dead" if dead.has(its) else "Bare" if leaf < 0.1 else "Withering" if leaf < 0.6 and s[0] < DRY * hardy * 1.5 else "Too cold" if warm < 0.4 else "Too dry" if s[0] < WET * hardy * o.wet * 0.6 else "Poor soil" if s[1] < RICH * o.food * 0.6 else "Resting" if sun < 0.1 and o.sun > 0.0 else "Too shady" if o.sun > 0.0 and sun < o.sun * 0.5 and main.dark() < 0.1 else "Growing leaves" if leaf < 0.95 else "Full-grown" if best.left >= Items.THINGS[best.kind].left else "Growing"
		fill_card(NAMES.get(best.kind, Items.NAMES.get(best.kind, "Plant")), about + " · " + earth.capitalize(), [["Sun", 100.0 * (enough(sun, o.sun) if o.sun > 0.0 else 1.0)], ["Water", 100.0 * enough(s[0], WET * hardy * o.wet)], ["Soil", 100.0 * enough(s[1], RICH * o.food)], ["Energy", energy_of(its) * 100.0]])
	var m: Vector2 = main.hud.game.get_local_mouse_position() + Vector2(22, 18)
	if m.x + card.size.x > main.hud.game.size.x - 8.0: m.x -= card.size.x + 44.0
	card.position = Vector2(m.x, minf(m.y, main.hud.game.size.y - card.size.y - 8.0))
