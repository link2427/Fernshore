class_name Nature extends RefCounted
## Soil, rain and plants. Only the host runs this; a friend is sent the soil around them.
## The land is divided into cells of 128 units (5 m). Each has water, plant food and grass, all from 0 to 1.

const REACH := 2100.0          # plants live this far around every player
const ROUND := 5.0             # seconds in which every cell gets its turn
const WET := 0.35              # with this much water a plant grows at full speed
const RICH := 0.30
const DRY := 0.10              # below this plants wither
const FIRST_SOWN := 1 << 40    # numbers of plants that were not there when the world was made

var main: Node2D
var rng := RandomNumberGenerator.new()
var time := 0.0
var soil := {}                 # cell -> [water, food, grass, when it was last worked out]
var fixed := {}                # cell -> what never changes there: [wetness, most grass, climate]
var turn: Array = []
var turn_wait := 0.0
var due := 0.0
var rain := 0.0                # how hard it rains now, 0 to 1
var raining := false
var spell := 260.0             # seconds until the weather changes
var next_id := FIRST_SOWN
var parched := {}              # plants short of water, and for how long

func _init(m: Node2D) -> void:
	main = m
	rng.randomize()

static func light(dark: float, wet: float) -> float: return (1.0 - dark) * (1.0 - 0.45 * wet)
static func enough(have: float, need: float) -> float: return clampf(have / need, 0.0, 1.0)

## Trees take light from what grows under them
static func shade(island: Island, c: Vector2i) -> float:
	var n := 0
	for id: int in island.cells.get(c, []):
		if island.things[id].kind == "tree" and island.things[id].left > 0: n += 1
	return minf(0.7, n * 0.22)

func _facts(c: Vector2i) -> Array:
	if not fixed.has(c):
		var i: Island = main.island
		var p := (Vector2(c) + Vector2(0.5, 0.5)) * Island.CELL
		var cold := i.climate(p)
		var near := i.wet(p, i.ponds_of(i.chunk_of(p)))      # damp beside rivers and ponds
		var damp := clampf(0.17 - 0.30 * maxf(0.0, -cold) + 0.55 * smoothstep(-1.0, 0.0, near), 0.03, 0.85)
		var most: float = {Island.GRASS: 1.0, Island.FOREST: 0.55, Island.SAND: 0.06}.get(i.ground(p), 0.0)
		fixed[c] = [damp, most * (1.0 - smoothstep(0.25, 0.60, cold)), cold]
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

func step(dt: float) -> void:
	time += dt
	spell -= dt
	if spell <= 0.0:
		raining = not raining
		spell = rng.randf_range(70.0, 170.0) if raining else rng.randf_range(200.0, 800.0)
	rain = move_toward(rain, 1.0 if raining else 0.0, dt / 12.0)
	turn_wait -= dt
	if turn_wait <= 0.0:
		turn_wait = ROUND
		turn.clear()
		var seen := {}
		var r := int(REACH / Island.CELL)
		for a: Actor in main.players():
			var mid: Vector2i = main.island.cell_of(a.position)
			for x in range(-r, r + 1):
				for y in range(-r, r + 1):
					var c := mid + Vector2i(x, y)
					if x * x + y * y > r * r or seen.has(c): continue
					seen[c] = true
					if main.island is World and not main.island.known.has(main.island.chunk_of((Vector2(c) + Vector2(0.5, 0.5)) * Island.CELL)): continue
					turn.append(c)
		due = 0.0
		if soil.size() > 9000: _forget()
	due += turn.size() * dt / ROUND * 1.3
	while due >= 1.0 and not turn.is_empty():
		due -= 1.0
		cell(turn.pop_back())

func _forget() -> void:
	var people: Array = main.players().map(func(a: Actor) -> Vector2i: return main.island.cell_of(a.position))
	for c: Vector2i in soil.keys():
		if not people.any(func(p: Vector2i) -> bool: return p.distance_to(c) < 40.0):
			soil.erase(c)
			fixed.erase(c)

## What `dt` seconds do to the soil, grass and plants of a cell
func _live(c: Vector2i, s: Array, dt: float) -> void:
	s[3] = time
	var f := _facts(c)
	var sun := light(main.dark(), rain)
	# rain fills the soil, sun and heat dry it, and near open water it stays damp
	s[0] += dt * (rain * 0.0050 * (1.0 - s[0]) - s[0] * 0.0019 * (0.30 + sun) * (1.0 + 2.2 * maxf(0.0, -f[2])) + maxf(0.0, f[0] - s[0]) * 0.0030)
	s[1] += dt * (1.0 - s[1]) * 0.00035
	var low := sun * (1.0 - shade(main.island, c))
	if f[1] > 0.0:
		var grown: float = 0.0062 * low * enough(s[0], WET) * enough(s[1], RICH) * (s[2] + 0.02) * maxf(0.0, 1.0 - s[2] / f[1]) * dt
		s[2] = clampf(s[2] + grown - (0.0007 * dt if s[0] < DRY else 0.0), 0.0, 1.0)
		s[0] -= grown * 0.10
		s[1] -= grown * 0.12
	for id: int in main.island.cells.get(c, []).duplicate(): _plant(id, s, sun, low, dt)
	s[0] = clampf(s[0], 0.0, 1.0)
	s[1] = clampf(s[1], 0.0, 1.0)

func _plant(id: int, s: Array, sun: float, low: float, dt: float) -> void:
	var t: Dictionary = main.island.things[id]
	var most: int = Items.THINGS[t.kind].left
	var each: float = Items.THINGS[t.kind].back / most      # seconds for one more stick, berry or fibre in good conditions
	var e: Array = main.island.changed.get(id, [])
	if t.kind == "rock":      # not alive: loose stones just turn up again
		if e.is_empty(): return
		e[1] -= dt
		if e[1] <= 0.0: _leave(id, t.left + 1, each)
		return
	var well: float = (sun if t.kind == "tree" else low) * enough(s[0], WET) * enough(s[1], RICH)
	if s[0] < DRY and t.kind != "tree":      # the roots of trees reach deeper water
		parched[id] = parched.get(id, 0.0) + dt
		if parched[id] > 260.0:
			parched[id] = 0.0
			if t.left > 0: _leave(id, t.left - 1, each)
			elif id >= FIRST_SOWN:
				main.tell_all("unsow", id)
				return
	elif parched.has(id): parched.erase(id)
	if t.left < most and not e.is_empty():
		e[1] -= dt * well * 2.0
		if e[1] <= 0.0:
			_leave(id, t.left + 1, each)
			s[0] -= 0.012
			s[1] -= 0.015
	elif rng.randf() < dt * well * 0.00011: _spread(t)

func _leave(id: int, n: int, wait: float) -> void:
	main.tell_all("left", [id, n])
	if main.island.changed.has(id): main.island.changed[id][1] = wait

## A full-grown plant drops a seed. It only comes up where there is room, water and food.
func _spread(t: Dictionary) -> void:
	var p: Vector2 = t.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(55.0, 210.0)
	var i: Island = main.island
	if i.ground(p) not in [Island.GRASS, Island.FOREST] or i.in_pond(p, 60.0) or p.distance_to(i.start) < 60.0: return
	if i.wet(p, i.ponds_of(i.chunk_of(p))) > -0.45 or i.near(p, 46.0).size() > 0 or i.near(p, 130.0).size() > 4: return
	var c := i.cell_of(p)
	if not soil.has(c) or soil[c][0] < 0.2 or soil[c][1] < 0.3: return
	if t.kind != "tree" and shade(i, c) > 0.4: return
	for f: Thing in main.fires.values():
		if f.position.distance_to(p) < 80.0: return
	main.tell_all("sow", [next_id, t.kind, p.round(), t.climate, Items.THINGS[t.kind].back / Items.THINGS[t.kind].left])
	next_id += 1

## An animal bites grass here; returns how much it got
func graze(p: Vector2, want: float) -> float:
	var s := at(p)
	var got := minf(want, maxf(0.0, s[2] - 0.04))
	s[2] -= got
	return got

func feed(p: Vector2, n: float) -> void:      # droppings and remains
	var s := at(p)
	s[1] = minf(1.0, s[1] + n)

# ------------------------------------------------------------ for a friend's screen, and saving
const SIDE := 16
func around(p: Vector2) -> Array:
	var from: Vector2i = main.island.cell_of(p) - Vector2i(SIDE, SIDE) / 2
	var out := PackedByteArray()
	for y in SIDE:
		for x in SIDE:
			var s: Array = soil.get(from + Vector2i(x, y), [0.5, 0.5, 0.5, 0.0])
			for k in 3: out.append(int(s[k] * 255.0))
	return [from, out]

func pack() -> Dictionary:
	var cells := []
	var n := PackedFloat32Array()
	for c: Vector2i in soil:
		cells.append(c)
		n.append_array([soil[c][0], soil[c][1], soil[c][2]])
	return {"cells": cells, "soil": n, "rain": rain, "raining": raining, "spell": spell, "next": next_id, "sown": main.island.sown.duplicate(true)}

func unpack(d: Dictionary) -> void:
	for i in d.cells.size(): soil[d.cells[i]] = [d.soil[i * 3], d.soil[i * 3 + 1], d.soil[i * 3 + 2], time]
	rain = d.rain
	raining = d.raining
	spell = d.spell
	next_id = d.next
	for id: int in d.sown: main.island.sow(id, d.sown[id][0], d.sown[id][1], d.sown[id][2])
