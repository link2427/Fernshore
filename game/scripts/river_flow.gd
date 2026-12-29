class_name RiverFlow extends RefCounted
## A shallow water grid on the building squares. Only survey reaches near earthworks.
## Depth, bed height and deposited silt are in metres. Flow is in metres per second.
## The host advances it. Other computers get the same small survey and a depth chart.

const WET := 0.10
const DEEP := 1.35
const REACH := 8              # consecutive river squares upstream and downstream of a project
const MAX_CELLS := 5200
const MAX_WORKS := 256
const DIR := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const CUT := {"channel": 1.02, "ditch": 1.32, "reservoir": 2.10, "sluice": 1.02, "weir": 0.91, "waterwheel": 0.95}
const STAGE := [0.86, 0.52, 0.77, 0.58]      # snowmelt, summer low, autumn rains, winter
const RUN := [0.32, 0.0, 0.19, 0.0]          # returning fish per unit discharge from the mouth
const RECORD := 16

var island: Island
var cells := {}               # square -> water, flow, silt, fish held, natural, kind, open ...
var works := {}               # square -> {kind, open}
var _links := []              # each face is visited once, using both depths before this step
var _ends := []               # cross-sections where a natural river leaves the local grid
var _changes := {}            # wetland influence, in patches ten squares across
var _targets := {}            # places for thirsty herds to turn to

static func cell(p: Vector2) -> Vector2i: return Vector2i((p / Buildings.CELL).floor())
static func center(c: Vector2i) -> Vector2: return (Vector2(c) + Vector2(0.5, 0.5)) * Buildings.CELL

func configure(world: Island) -> void:
	island = world
	works.clear()
	cells.clear()
	_links.clear()
	_ends.clear()
	_changes.clear()
	_targets.clear()

func can_add(c: Vector2i) -> bool:
	# A reach can add at most 1 + 2r(r+1) squares, including banks.
	return works.has(c) or (works.size() < MAX_WORKS and cells.size() + 1 + 2 * REACH * (REACH + 1) <= MAX_CELLS)

## Sample the unmodified river. In the two large worlds its centreline is a zero
## contour of the rivers field. Rotating the gradient gives a consistent current
## even around bends and where the coarse relief is flat.
func _survey(c: Vector2i) -> Dictionary:
	var p := center(c)
	var h := island.height(p)
	var g: int
	var course := Vector2.ZERO
	var marsh := false
	if island is World:
		var w := island as World
		# Tide, weather and ice must not change the surveyed bed on save/load.
		if h < 0.0: g = Island.POND if w.inland(p) > 9000.0 else Island.DEEP
		elif w.in_pond(p, 0.0): g = Island.POND
		elif w.river(p) > 0.0:
			g = Island.RIVER
			var dx := Vector2(18, 0)
			var dy := Vector2(0, 18)
			var r := w.rivers
			course = Vector2(r.get_noise_2dv(p + dy) - r.get_noise_2dv(p - dy), r.get_noise_2dv(p - dx) - r.get_noise_2dv(p + dx)).normalized()
		elif w is World3 and (w as World3).bog(p) > 0.0:
			g = Island.RIVER
			marsh = true
		else: g = Island.GRASS
	else:
		g = island.natural_ground(p)
		if g == Island.RIVER:
			course = Vector2.RIGHT if island.natural_ground(p + Vector2(Buildings.CELL.x, 0.0)) == Island.RIVER else Vector2.DOWN
	var natural := g == Island.RIVER or g == Island.POND
	var sea := g == Island.SHALLOW or g == Island.DEEP
	var depth := 1.65 if g == Island.POND else 0.34 if marsh else 0.74 if natural else 0.0
	var z := 3.8 * island.level(p) + 0.40 * h
	return {"p": p, "natural": natural, "sea": sea, "pool": g == Island.POND, "marsh": marsh,
		"base": z, "course": course, "water": depth, "silt": 0.0, "load": 0.0, "flow": course * 0.42,
		"fish": 0.0, "shoal": 0.0, "kind": "", "open": false, "wall": false, "ice": island.frozen(p)}

func _shape(d: Dictionary, work: Dictionary) -> void:
	var k: String = work.get("kind", "")
	if d.kind != k:
		d.fish = 0.0
		d.silt = 0.0
	d.kind = k
	d.open = work.get("open", false)
	d.wall = k == "dam" or (k == "sluice" and not d.open)
	var cut := 1.88 if d.pool else 0.52 if d.marsh else 0.93 if d.natural else 0.0
	if k != "": cut = maxf(cut, CUT.get(k, 0.0))
	d.bed = d.base + (0.58 if d.wall else -cut)
	if d.wall: d.flow = Vector2.ZERO

## Adding a gate or opening one preserves water already impounded. A closed
## gate displaces the water beneath it into adjacent squares.
func sync(projects: Dictionary) -> void:
	if projects == works: return
	works = projects.duplicate(true)
	var old := cells
	cells = {}
	_links.clear()
	_ends.clear()
	var layers: Array = works.keys()
	layers.sort()
	var seen := {}
	var close := []
	for distance in range(REACH + 1):
		var more := []
		for c: Vector2i in layers:
			if seen.has(c): continue
			seen[c] = true
			var d: Dictionary = old[c] if old.has(c) else _survey(c)
			var wall: bool = d.wall
			_shape(d, works.get(c, {}))
			cells[c] = d
			if d.wall and not wall and d.water > 0.0: close.append(c)
			if distance < 2 or (distance < REACH and d.natural):
				for offset: Vector2i in DIR: more.append(c + offset)
		layers = more
		if layers.is_empty(): break
	for c: Vector2i in close:
		var dest := []
		for offset: Vector2i in DIR:
			var here: Dictionary = cells[c + offset]
			if not here.wall and not here.sea and (here.natural or here.kind != ""): dest.append(here)
		var d: Dictionary = cells[c]
		if dest.is_empty(): continue
		for here: Dictionary in dest:
			here.water += d.water / dest.size()
			here.load += d.load / dest.size()
		d.water = 0.0
		d.load = 0.0
		d.shoal = 0.0
	for c: Vector2i in cells:
		var a: Dictionary = cells[c]
		for off: Vector2i in DIR:
			var v := Vector2(off)
			if cells.has(c + off):
				if off.x + off.y < 0: continue
				var b: Dictionary = cells[c + off]
				var drive := 0.0
				if a.natural and b.natural and not a.wall and not b.wall: drive = v.dot((a.course + b.course) * 0.5)
				_links.append([a, b, v, drive])
			elif a.course != Vector2.ZERO and _survey(c + off).natural:
				_ends.append([a, v, v.dot(a.course)])
	_index()

func step(dt: float, season: int, rain: float, flood := 0.0, weather_at := Callable()) -> void:
	if dt <= 0.0 or cells.is_empty(): return
	season = clampi(season, 0, 3)
	rain = clampf(rain, 0.0, 1.0)
	var stage: float = maxf(0.03, STAGE[season] + clampf(flood, -1.3, 1.0) * 0.62)      # below 0 in a drought
	var showers := {}
	for c: Vector2i in cells:
		var a: Dictionary = cells[c]
		a.ice = island.frozen(a.p)
		# Weather can be very different at two distant reservoirs. Sample
		# the local front once per 48 m square, even when nobody is nearby.
		if weather_at.is_valid():
			var area := Vector2i((Vector2(c) / 24.0).floor())
			if not showers.has(area):
				var sample: Dictionary = weather_at.call(center(area * 24 + Vector2i(12, 12)))
				showers[area] = clampf(sample.rain, 0.0, 1.0)
			a.rain = showers[area]
		else: a.rain = rain
		a.stage = stage + a.rain * 0.19
	# A bounded catch-up for long sleeps. No face can take more than a
	# quarter of its donor in one second, even over a waterfall.
	dt = minf(dt, 60.0)
	while dt > 0.0:
		var t := minf(dt, 1.0)
		_tick(t, RUN[season], season == 1)
		dt -= t
	_index()

## Flux from surface head difference plus the local stream gradient.
## Positive discharge always goes from A to B. Bed crests stop uphill
## leakage even when the current is strong.
func _flux(wa: float, wb: float, head: float, drive: float) -> float:
	var q := 0.24 * head + 0.205 * drive * (wa if drive > 0.0 else wb)
	if (q > 0.0 and head <= -wb) or (q < 0.0 and head >= wa): return 0.0
	return clampf(q, -0.24 * wb, 0.24 * wa)

func _tick(t: float, run: float, summer: bool) -> void:
	for c: Vector2i in cells:
		var d: Dictionary = cells[c]
		d.dw = 0.0
		d.ds = 0.0
		d.df = 0.0
		d.v = Vector2.ZERO
		d.head = d.bed + d.silt + d.water
		if d.sea: d.head = -1.7
	for pair: Array in _links:
		var a: Dictionary = pair[0]
		var b: Dictionary = pair[1]
		if a.ice or b.ice or (a.water <= 0.0 and b.water <= 0.0): continue
		var q := t * _flux(a.water, b.water, a.head - b.head, pair[3])
		if q == 0.0: continue
		if a.kind == "weir" or b.kind == "weir": q *= 0.82
		a.dw -= q
		b.dw += q
		var current: Vector2 = pair[2] * q
		a.v += current
		b.v += current
		# Silt is carried with the water, migrating fish swim the other way.
		var up := a if q > 0.0 else b
		var down := b if q > 0.0 else a
		var suspended: float = absf(q) * up.load / maxf(0.001, up.water)
		up.ds -= suspended
		down.ds += suspended
		if up.wall or down.wall or up.water < WET: continue
		if down.sea: up.df += run * absf(q)
		elif down.water >= WET:
			var migrating: float = minf(0.24 * t, absf(q) / down.water) * down.shoal
			up.df += migrating
			down.df -= migrating
	for end: Array in _ends:
		var a: Dictionary = end[0]
		if a.ice: continue
		var q := t * _flux(a.water, a.stage, a.head - (a.base - 0.93 + a.stage), end[2])
		a.dw -= q
		a.v += end[1] * q
		if q >= 0.0:
			a.ds -= q * a.load / maxf(0.001, a.water)
			a.df += run * q
		else: a.ds -= q * 0.0016
	for c: Vector2i in cells:
		var d: Dictionary = cells[c]
		if d.ice or d.sea:
			d.flow = Vector2.ZERO
			continue
		var wet: float = d.water + d.dw
		# Ponds have a spring, marsh pools have slow seepage. A ditch cuts
		# into the permeable subsoil and drains even between storms.
		if d.pool and not d.wall: wet += t * (1.65 - d.water) * 0.05
		if d.marsh and not d.wall: wet += t * (d.stage * 0.45 - d.water) * 0.006
		var loss := 0.0008 if summer else 0.00025
		if d.kind == "ditch": loss += 0.012
		elif not d.natural and d.kind == "": loss += 0.004
		wet += t * (d.rain * 0.0025 - loss)
		d.water = maxf(0.0, wet)
		d.flow = (d.v / (t * maxf(WET, wet))).limit_length(2.5) if wet >= WET else Vector2.ZERO
		# Fast flow scours the bed. Quiet reaches and reservoirs drop their
		# suspended load, raising the bed and eventually exposing sandbars.
		d.load = maxf(0.0, d.load + d.ds)
		if not d.wall:
			var capacity: float = d.water * d.flow.length_squared() * 0.012
			var settle := clampf((d.load - capacity) * 0.12 * t, maxf(-0.0018 * t, -0.35 - d.silt), 0.40 - d.silt)
			d.load -= settle
			d.silt += settle
		d.shoal = maxf(0.0, d.shoal + d.df) * (1.0 - (0.01 if run > 0.0 else 0.2) * t) if wet >= WET else 0.0
		if d.kind == "weir" and run > 0.0 and d.flow.length() > 0.025:
			var caught := minf(12.0 - d.fish, d.shoal * 0.58 * t)
			d.shoal -= caught
			d.fish += caught

func collect(p: Vector2) -> int:
	var d: Dictionary = cells.get(cell(p), {})
	if d.get("kind", "") != "weir": return 0
	var count := floori(d.fish)
	d.fish -= count
	return count

func power(p: Vector2) -> float:
	var d: Dictionary = cells.get(cell(p), {})
	if d.get("kind", "") != "waterwheel" or d.water < WET: return 0.0
	return clampf(d.flow.length() * minf(d.water, 1.0) * 3.0, 0.0, 1.0)

func ground(p: Vector2) -> int:
	if cells.is_empty(): return -1
	var d: Dictionary = cells.get(cell(p), {})
	if d.is_empty() or d.sea: return -1
	if d.water < WET:
		return Island.SAND if d.natural or d.kind != "" or d.silt > 0.04 else -1
	if d.ice: return Island.SAND
	if d.kind == "" and d.natural and d.water < DEEP and not d.pool: return -1
	return Island.POND if d.water >= DEEP else Island.RIVER

func drink(p: Vector2) -> int:
	if cells.is_empty(): return -1
	var c := cell(p)
	var d: Dictionary = cells.get(c, {})
	if d.is_empty() or d.sea: return -1
	if d.ice or (island is World3 and island.biome(p) == "tar"): return 0
	if d.water >= WET: return 1
	if d.kind != "" or d.natural: return 0
	# Let a survivor or a grazer stand on the dry bank of a deep reservoir.
	var receded := false
	for off: Vector2i in DIR:
		var edge: Dictionary = cells.get(c + off, {})
		if edge.is_empty() or edge.sea: continue
		var reach: Vector2 = (edge.p - p).abs() - Buildings.CELL * 0.5
		if maxf(reach.x, reach.y) > 24.0: continue
		if edge.water >= WET and not edge.ice: return 1
		if edge.natural: receded = true
	return 0 if receded else -1

func irrigated(p: Vector2) -> bool:
	if cells.is_empty(): return false
	var c := cell(p)
	for x in range(-2, 3):
		for y in range(-2, 3):
			var d: Dictionary = cells.get(c + Vector2i(x, y), {})
			if d.is_empty() or d.water < WET or d.ice or d.sea or d.wall or d.kind == "ditch": continue
			if p.distance_squared_to(d.p) <= 110.0 * 110.0: return true
	return false

static func _patch(p: Vector2) -> Vector2i: return Vector2i((p / 450.0).floor())

func _index() -> void:
	_changes.clear()
	_targets.clear()
	for c: Vector2i in cells:
		var d: Dictionary = cells[c]
		if d.sea or d.ice: continue
		var effect := 0.0
		if d.natural:
			effect = -1.0 + smoothstep(WET, 0.30 if d.marsh else 0.52, d.water)
			if not d.pool and not d.wall: effect += smoothstep(0.96, 1.45, d.water)
		elif d.kind == "ditch": effect = -0.68
		elif d.water >= WET: effect = smoothstep(0.04, 0.36, d.water)
		if absf(effect) < 0.01: continue
		var zone := _patch(d.p)
		_changes.get_or_add(zone, []).append([d.p, effect])
		if effect > 0.0: _targets.get_or_add(zone, []).append(d.p)

func wetland(p: Vector2) -> float:
	if _changes.is_empty(): return 0.0
	var patch := _patch(p)
	var result := 0.0
	for x in range(-1, 2):
		for y in range(-1, 2):
			var z := patch + Vector2i(x, y)
			if not _changes.has(z): continue
			for m: Array in _changes[z]:
				var score: float = m[1] * (1.0 - smoothstep(20.0, 320.0, p.distance_to(m[0])))
				if absf(score) > absf(result): result = score
	return result

func water_target(p: Vector2) -> Vector2:
	if _targets.is_empty(): return Vector2.INF
	var target := Vector2.INF
	var best := 1350.0 * 1350.0
	var patch := _patch(p)
	for x in range(-3, 4):
		for y in range(-3, 4):
			var z := patch + Vector2i(x, y)
			if not _targets.has(z): continue
			for q: Vector2 in _targets[z]:
				var dist := p.distance_squared_to(q)
				if dist < best:
					best = dist
					target = q
	return target

## Both disk saves and late joins include the projects, suspended load and
## migrating fish. Each square occupies sixteen bytes before compression.
func pack() -> Dictionary:
	var list := []
	for c: Vector2i in works: list.append([c.x, c.y, works[c].kind, works[c].get("open", false)])
	var bytes := PackedByteArray()
	bytes.resize(cells.size() * RECORD)
	var i := 0
	for c: Vector2i in cells:
		var d: Dictionary = cells[c]
		bytes.encode_s16(i, c.x)
		bytes.encode_s16(i + 2, c.y)
		# Rounding up could make a dry cell navigable or promise an extra fish.
		bytes.encode_u16(i + 4, clampi(floori(d.water * 1000.0 + 0.000001), 0, 65535))
		bytes.encode_s16(i + 6, roundi(d.silt * 10000.0))
		bytes.encode_u16(i + 8, clampi(roundi(d.load * 1000000.0), 0, 65535))
		bytes.encode_u16(i + 10, clampi(roundi(d.shoal * 1000.0), 0, 65535))
		bytes.encode_u16(i + 12, floori(d.fish * 1000.0 + 0.000001))
		bytes.encode_s8(i + 14, roundi(d.flow.x * 48.0))
		bytes.encode_s8(i + 15, roundi(d.flow.y * 48.0))
		i += RECORD
	return {"works": list, "n": i, "chart": Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_ZSTD)) if i > 0 else ""}

func unpack(data: Dictionary) -> void:
	var projects := {}
	for row: Array in data.get("works", []):
		projects[Vector2i(int(row[0]), int(row[1]))] = {"kind": row[2], "open": row[3]}
	sync(projects)
	var n := int(data.get("n", 0))
	if n <= 0 or n > MAX_CELLS * RECORD or n % RECORD != 0: return
	var bytes := Marshalls.base64_to_raw(data.chart).decompress(n, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != n: return
	for i in range(0, n, RECORD):
		var c := Vector2i(bytes.decode_s16(i), bytes.decode_s16(i + 2))
		if not cells.has(c): continue
		var d: Dictionary = cells[c]
		d.water = bytes.decode_u16(i + 4) / 1000.0
		d.silt = bytes.decode_s16(i + 6) / 10000.0
		d.load = bytes.decode_u16(i + 8) / 1000000.0
		d.shoal = bytes.decode_u16(i + 10) / 1000.0
		d.fish = bytes.decode_u16(i + 12) / 1000.0
		d.flow = Vector2(bytes.decode_s8(i + 14), bytes.decode_s8(i + 15)) / 48.0
		d.ice = island.frozen(d.p)
	_index()
