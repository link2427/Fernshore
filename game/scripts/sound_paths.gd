class_name SoundPaths extends RefCounted
## Geometry shared by the direct sound and the reflections around the listener.
## Work only with the island's populated cells. Island.near() would generate new chunks.

const HORIZON := 520.0
const RAYS := 12
const EMPTY := []
const PANELS := {"stone_wall": 0.69, "window": 0.23, "door": 0.46, "gate": 0.39, "palisade": 0.43}

class Ray:
	var first := HORIZON
	var reflection := 0.0
	var loss := 0.0

	func hit(distance: float, absorb: float, reflect: float) -> void:
		loss += (1.0 - loss) * absorb
		if distance < first:
			first = distance
			reflection = reflect

func obstruction(main: Node2D, ear: Vector2, source: Vector2) -> float:
	if not source.is_finite() or not ear.is_finite(): return 1.0
	var delta := source - ear
	var length := delta.length()
	if length < 4.0: return 0.0
	if World3.in_cave(ear) != World3.in_cave(source): return 1.0
	return _trace(main, ear, delta / length, minf(length, 3600.0), false).loss

func enclosure(main: Node2D, ear: Vector2) -> Dictionary:
	var span := 0.0
	var power := 0.0
	var side := 0.0
	for i in RAYS:
		var direction := Vector2.from_angle(i * TAU / RAYS)
		var ray := _trace(main, ear, direction, HORIZON, true)
		var energy := ray.reflection * (1.0 - 0.62 * ray.first / HORIZON)
		span += ray.first
		power += energy
		side += energy * (main.view.to_screen(direction) if main.get("view") else direction).x
	return {"span": span / RAYS, "scatter": power / RAYS, "balance": side / maxf(1.0, power)}

func _trace(main: Node2D, ear: Vector2, direction: Vector2, length: float, probe: bool) -> Ray:
	var ray := Ray.new()
	var tip := ear + direction * length
	var build: Build = main.mod.build
	build._index()
	if not build.edges.is_empty(): _walls(ray, build.edges, ear, tip, length)
	if ray.loss < 0.9: _terrain(ray, main.island, ear, direction, length, probe)
	if ray.loss < 0.9: _things(ray, main.island, ear, direction, minf(length, 900.0))
	return ray

## Cross each grid line exactly once. Keep the same aperture as Build._wall_at,
## and leave the endpoints clear so a door won't muffle its own latch.
func _walls(ray: Ray, edges: Dictionary, ear: Vector2, tip: Vector2, length: float) -> void:
	var a := ear / Buildings.CELL
	var b := tip / Buildings.CELL
	for axis in 2:
		var normal := 1 - axis
		var travel := b[normal] - a[normal]
		if absf(travel) < 0.00001: continue
		for line in range(floori(minf(a[normal], b[normal])) + 1, ceili(maxf(a[normal], b[normal]))):
			var t := (line - a[normal]) / travel
			if minf(t, 1.0 - t) * length < 1.0: continue
			var pos := lerpf(a[axis], b[axis], t)
			var cell := floori(pos)
			var edge := Vector3i(cell, line, 0) if axis == 0 else Vector3i(line, cell, 1)
			if not edges.has(edge): continue
			var wall: Dictionary = edges[edge]
			if wall.data.get("open", false) and absf(pos - cell - 0.5) * Buildings.CELL[axis] < 17.0: continue
			var loss: float = PANELS.get(wall.kind, 0.53)
			ray.hit(t * length, loss, minf(1.0, loss * 1.55))

## A cave lake is acoustically open. Test solid rock rather than walkability.
## On the surface, a ridge must rise above the line joining both endpoints.
func _terrain(ray: Ray, island: Island, ear: Vector2, direction: Vector2, length: float, probe: bool) -> void:
	var below := World3.in_cave(ear)
	if not below and not island is World3: return
	var base := 0 if below else island.level(ear)
	var end := base if below or probe else island.level(ear + direction * length)
	var count := clampi(ceili(length / (24.0 if below else 56.0)), 1, 28)
	for i in count:
		var t := (i + 0.5) / count
		var distance := length * t
		if probe and distance >= ray.first: return
		var at := ear + direction * distance
		if below:
			if Island.cave.room(at) >= 0.0: continue
			ray.hit(distance, 0.8, 0.98)
			if probe or ray.loss > 0.9: return
		elif island.level(at) > lerpf(base, end, t) + 0.55:
			ray.hit(distance, 0.49, 0.86)
			return

## A narrow trunk scatters much less sound than a wall. Only the near stretch
## matters for small obstacles, even for a distant thunderclap.
func _things(ray: Ray, island: Island, ear: Vector2, direction: Vector2, length: float) -> void:
	var tip := ear + direction * length
	var lo := island.cell_of(ear.min(tip) - Vector2(26, 26))
	var hi := island.cell_of(ear.max(tip) + Vector2(26, 26))
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var cell := Vector2i(x, y)
			var center := (Vector2(cell) + Vector2(0.5, 0.5)) * Island.CELL
			if absf((center - ear).cross(direction)) > 0.71 * Island.CELL + 26.0: continue
			for id: int in island.cells.get(cell, EMPTY):
				var thing: Dictionary = island.things[id]
				if thing.left <= 0: continue
				var radius: float = thing.get("solid", Items.THINGS[thing.kind].get("solid", 0.0))
				if radius < 9.0: continue
				var offset: Vector2 = thing.pos - ear
				var along := offset.dot(direction)
				if along <= radius or along >= length - radius: continue
				var across := absf(offset.cross(direction)) / radius
				if across >= 1.0: continue
				var tree: bool = thing.kind in ["tree", "resin", "honey"]
				var chord := sqrt(1.0 - across * across)
				ray.hit(along - radius * chord, chord * (0.10 if tree else 0.24), 0.19 if tree else 0.40)
