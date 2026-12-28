extends RefCounted
## One chunk, on its scenery worker. Add small colonies around the plants and
## stones already found here. Only the pictures change, never the gatherable things.

const SAMPLE := Island.CHUNK / (Island.SAMPLES - 1)
const EDGE := Rect2(0.0, 0.0, Island.CHUNK, Island.CHUNK)
const WET_WOODS := [World3.WOODS, World3.REDWOOD, World3.SWAMP, World3.MANGROVE, World3.BAMBOO]
const OPEN := [World3.PLAINS, World3.ALPINE, World3.SPRINGS]
const DRY := [World3.BEACH, World3.BADLANDS, World3.TAR, World3.SALT]
const GRASS := ["blades0", "blades1", "blades2"]
const FERNS := ["fern0", "fern1", "fern2"]
const STONES := ["pebble0", "pebble1", "pebble2"]
const RUSHES := ["cattail0", "cattail1"]
const STRAW := ["dryblade0", "dryblade1"]
const PADS := ["lily0", "lily1"]

var rng := RandomNumberGenerator.new()
var soil: Image
var land: Image
var corner: Vector2
var beds := {}      # one MultiMesh buffer per picture, even when several habitats share it

func grow(c: Vector2i, r: Dictionary, island: World3) -> Array:
	rng.seed = hash(Vector3i(c.x, c.y, island.number ^ 7537))
	corner = Vector2(c) * Island.CHUNK
	soil = r.image
	land = r.more
	for d: Array in r.decor:
		var bed: PackedFloat32Array = beds.get_or_add(d[0], PackedFloat32Array())
		bed.append_array(d[1])
	for d: Array in r.decor:
		var pic: String = d[0]
		var clump := pic in GRASS
		var bloom := pic.begins_with("flower")
		if not clump and not bloom and pic not in FERNS: continue
		# A shared world-space noise field makes glades and thickets cross chunk borders.
		var points: PackedFloat32Array = d[1]
		var every := 7 if clump else 4
		for i in range((rng.randi() % every) * 12, points.size(), every * 12):
			var p := Vector2(points[i + 3], points[i + 7])
			var cover := island.woods.get_noise_2dv((p + corner) * 3.1)
			if rng.randf() > smoothstep(-0.22, 0.30, cover): continue
			var tint := Color(points[i + 8], points[i + 9], points[i + 10])
			if clump:
				_patch(p, GRASS, 10, 34.0, 1.04, tint)
			elif bloom:
				_patch(p, [pic], 4, 27.0, 0.80, tint)
			else:
				_patch(p, FERNS, 3, 35.0, 0.72, tint)
	for pair: Array in r.things: _shelter(pair[1])
	_banks()
	var out := []
	for name: String in beds: out.append([name, beds[name]])
	return out

func _shelter(t: Dictionary) -> void:
	var p: Vector2 = t.pos - corner
	var b: int = t.biome
	match t.kind:
		"rock", "driftwood":
			var tint: Color = Thing.STONE.get(b, Color.WHITE)
			_patch(p + Vector2(7, 10), STONES, 6, 32.0, 0.76, tint)
			if b in DRY:
				_patch(p + Vector2(-16, 2), STRAW, 5, 24.0, 0.80)
			elif b in WET_WOODS:
				_patch(p + Vector2(16, -6), FERNS, 3, 22.0, 0.62)
			elif b in OPEN:
				_patch(p + Vector2(15, 4), GRASS, 7, 27.0, 0.98)
		"tree", "resin", "mushroom":
			if b not in WET_WOODS or rng.randf() > 0.58: return
			var shade := p + Vector2.from_angle(rng.randf() * TAU) * 25.0
			_patch(shade, GRASS, 7, 29.0, 0.87, Color(0.83, 1.01, 0.94))
			_patch(shade, FERNS, 3, 27.0, 0.75, Color(0.88, 1.02, 0.97))
		"reed":
			_patch(p, RUSHES, 5, 33.0, 0.85)
		"tuft":
			if b in OPEN: _patch(p, GRASS, 6, 22.0, 1.12)

func _banks() -> void:
	# Sample the same water map as the terrain shader. Skip open sea, ice and lava.
	for y in 20:
		for x in 20:
			var p := (Vector2(x, y) + Vector2(rng.randf(), rng.randf())) * (Island.CHUNK / 20.0)
			var here := _soil(p)
			if here.r < 0.08 or here.b < -0.23 or here.b > 0.24: continue
			var b := roundi(_land(p).b)
			if b not in WET_WOODS and b not in OPEN: continue
			if here.b < 0.02:
				_patch(p, RUSHES, 6, 23.0, 0.78)
			elif b == World3.SWAMP:
				_patch(p, PADS, 5, 30.0, 0.86)

func _soil(p: Vector2) -> Color:
	return soil.get_pixel(roundi(p.x / SAMPLE), roundi(p.y / SAMPLE))

func _land(p: Vector2) -> Color:
	return land.get_pixel(roundi((p.x + World3.RIM) / World3.HILL), roundi((p.y + World3.RIM) / World3.HILL))

func _patch(center: Vector2, kinds: Array, count: int, radius: float, size: float, tint := Color.WHITE) -> void:
	# An irregular ellipse, with smaller plants at the edges.
	var long := Vector2.from_angle(rng.randf() * TAU) * radius
	var short := long.orthogonal() * rng.randf_range(0.36, 0.79)
	var tone := tint * Color(1.0, 1.0, rng.randf_range(0.88, 1.09))
	for i in count:
		var d := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf())
		var at := center + long * d.x + short * d.y
		if not EDGE.has_point(at): continue
		var ground := _soil(at)
		if ground.r < 0.018: continue
		if kinds == PADS:
			if ground.b < 0.08: continue
		elif kinds == RUSHES:
			if ground.b < -0.29 or ground.b > 0.15: continue
		elif ground.b > -0.06: continue
		var relief := _land(at)
		if relief.a > -0.08 or floorf(relief.r) > floorf(_land(at + Vector2(0, World3.FACE)).r): continue
		var scale := size * rng.randf_range(0.80, 1.18) * (1.16 - 0.38 * d.length_squared())
		var light := tone * rng.randf_range(0.88, 1.08)
		var pic: String = kinds[rng.randi() % kinds.size()]
		var bed: PackedFloat32Array = beds.get_or_add(pic, PackedFloat32Array())
		bed.append_array([scale, 0.0, 0.0, at.x, 0.0, scale, 0.0, at.y, light.r, light.g, light.b, 1.0])
