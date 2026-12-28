extends RefCounted
## All derived geometry comes from finished pieces. Never save these indexes:
## clients rebuild them from the same object records as the host.

const SPAN := 2
const STEPS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var walls := [{}, {}]         # side -> wall on that storey
var covers := [{}, {}]        # cell -> roof, or the deck above
var bearings := [{}, {}]      # cells next to a structural wall or post
var distances := [{}, {}]     # shortest lateral run through supported tiles
var surfaces := {}            # ground-level paths and foundations
var decks := {}               # usable upper cells, including stair landings
var shields := {}             # levees
var flues := [{}, {}]
var rugs := [{}, {}]

static func cell(kind: String, pos: Vector2) -> Vector2i:
	if Buildings.KINDS[kind].get("snap", "") == "roof": pos.y -= 4.0
	return Vector2i((pos / Buildings.CELL).floor())

static func footprint(kind: String, pos: Vector2, turn: int) -> Array:
	var q := cell(kind, pos)
	if Buildings.KINDS[kind].get("snap", "") == "edge":
		return [q, q + (Vector2i.UP if turn == 0 else Vector2i.LEFT)]
	return [q]

func clear() -> void:
	for storeys: Array in [walls, covers, bearings, distances, flues, rugs]:
		for storey: Dictionary in storeys: storey.clear()
	surfaces.clear()
	decks.clear()
	shields.clear()

func rebuild(objects: Array) -> void:
	clear()
	for o: Dictionary in objects:
		if not o.data.get("done", false) or not Buildings.KINDS.has(o.kind): continue
		var b: Dictionary = Buildings.KINDS[o.kind]
		var t: int = o.data.get("t", 0)
		var level: int = o.data.get("level", 0)
		var c := cell(o.kind, o.pos)
		if b.has("span"):
			for q: Vector2i in footprint(o.kind, o.pos, t): bearings[level][q] = true
		if o.kind == "levee": shields[c] = true
		if o.kind == "chimney": flues[level][c] = true
		if o.kind == "rug": rugs[level][c] = true
		match b.get("snap", ""):
			"edge":
				if b.has("block"): walls[level][Vector3i(c.x, c.y, t)] = o
			"cell":
				if b.get("slot", "") == "deck":
					decks[c] = o
					covers[0][c] = o
				elif not b.has("slot"): surfaces[c] = o
			"roof":
				covers[level][c] = o
				# Older saves allow standalone roof tiles.
				if o.kind == "awning" or not o.data.get("structural", false): bearings[level][c] = true
	for level in 2: _spread(level)

## Flood from actual bearings only. A ring of floating loft tiles cannot
## support itself. Each extension costs one tile, even through a corner.
func _spread(level: int) -> void:
	var dist: Dictionary = distances[level]
	var pending := []
	for q: Vector2i in bearings[level]:
		dist[q] = 0
		if covers[level].has(q): pending.append(q)
	var i := 0
	while i < pending.size():
		var here: Vector2i = pending[i]
		i += 1
		if dist[here] == SPAN: continue
		for step: Vector2i in STEPS:
			var q := here + step
			if dist.has(q) or not covers[level].has(q): continue
			# Roofing cannot hold a heavier walkable floor.
			if decks.has(q) and level == 0 and not decks.has(here): continue
			dist[q] = dist[here] + 1
			pending.append(q)

func bearing(kind: String, pos: Vector2, turn: int, level: int, needs_pier := false) -> String:
	var q := cell(kind, pos)
	if level == 1:
		if not footprint(kind, pos, turn).any(func(c: Vector2i) -> bool: return decks.has(c)):
			return "Build a loft underneath"
	elif needs_pier and not on_pier(kind, pos, turn): return "Build a dock underneath"
	if kind not in ["loft", "roof", "tile_roof"]: return ""
	if distances[level].has(q): return ""
	for step: Vector2i in STEPS:
		var near := q + step
		if kind == "loft" and not decks.has(near): continue
		if covers[level].has(near) and distances[level].get(near, SPAN) < SPAN: return ""
	return "Add a post, wall or beam"

func on_pier(kind: String, pos: Vector2, turn: int) -> bool:
	for c: Vector2i in footprint(kind, pos, turn):
		if surfaces.has(c) and Buildings.KINDS[surfaces[c].kind].has("over"): return true
	return false

func reinforced(o: Dictionary) -> bool:
	for c: Vector2i in footprint(o.kind, o.pos, o.data.get("t", 0)):
		if surfaces.get(c, {}).get("kind", "") == "foundation": return true
	return false

func protected_by_levee(q: Vector2i) -> bool:
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if shields.has(q + Vector2i(dx, dy)): return true
	return false
