class_name CaveView extends Node2D
## Draws the caves around the player, over the ground of scenery.gd. Works like Scenery: spare processor cores do the thinking.

const AHEAD := Vector2(420, 420)

var main: Node2D
var shown := {}
var busy := {}
var done := {}
var lock := Mutex.new()
var flood := 0.0
var shine: CanvasItemMaterial = CanvasItemMaterial.new()

func _init(m: Node2D) -> void:
	main = m
	shine.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	shine.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

func around(at: Vector2, more: Vector2) -> Rect2i:
	var half: Vector2 = main.get_viewport_rect().size / main.camera.zoom * 0.5 + more
	var a := Vector2i(((at - half) / Island.CHUNK).floor())
	return Rect2i(a, Vector2i(((at + half) / Island.CHUNK).floor()) - a + Vector2i.ONE)

func step(at: Vector2) -> void:
	if Island.cave == null or not Island.cave.zone(at):
		if not shown.is_empty() or not busy.is_empty(): clear()
		return
	var want := around(at, AHEAD)
	for x in range(want.position.x, want.end.x):
		for y in range(want.position.y, want.end.y):
			var c := Vector2i(x, y)
			if busy.size() < 5 and not shown.has(c) and not busy.has(c): _begin(c)
	for c: Vector2i in busy.keys():
		if WorkerThreadPool.is_task_completed(busy[c]):
			_finish(c)
			break
	var keep := around(at, AHEAD + Vector2(500, 500))
	for c: Vector2i in shown.keys():
		if not keep.has_point(c):
			shown[c].queue_free()
			shown.erase(c)

## Is everything on the screen there?
func ready_at(at: Vector2) -> bool:
	if Island.cave == null or not Island.cave.zone(at): return true
	var want := around(at, Vector2.ZERO)
	for x in range(want.position.x, want.end.x):
		for y in range(want.position.y, want.end.y):
			if not shown.has(Vector2i(x, y)): return false
	return true

func _begin(c: Vector2i) -> void:
	var cave: Cave = Island.cave
	busy[c] = WorkerThreadPool.add_task(func() -> void:
		var r := cave.picture_of(c)
		lock.lock()
		done[c] = r
		lock.unlock())

func _finish(c: Vector2i) -> void:
	WorkerThreadPool.wait_for_task_completion(busy[c])
	busy.erase(c)
	lock.lock()
	var r: Dictionary = done[c]
	done.erase(c)
	lock.unlock()
	var n := Node2D.new()
	n.position = Vector2(c) * Island.CHUNK
	add_child(n)
	shown[c] = n
	if r.is_empty():      # nothing but rock
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array([Vector2.ZERO, Vector2(801, 0), Vector2(801, 801), Vector2(0, 801)])
		p.color = Color.BLACK
		p.z_index = -9
		n.add_child(p)
		return
	n.set_meta("facts", r.facts)
	n.set_meta("kinds", r.kinds)
	var facts := ImageTexture.create_from_image(r.facts)
	var set_up := {"facts": facts, "kinds": ImageTexture.create_from_image(r.kinds), "glow": ImageTexture.create_from_image(r.glow), "deep": 1.0 if r.deep else 0.0, "flood": flood,
		"noise": load("res://art/noise.png")}
	var stone := {"strata": load("res://art/strata.png"), "strata_n": load("res://art/strata_n.png")}
	for k: String in ["sand", "grass", "litter"]: set_up[k] = load("res://art/ground_%s.webp" % k)
	for name: String in ["cave_floor", "cave_glow"]:
		var s := Sprite2D.new()
		s.name = name
		s.texture = facts
		s.centered = false
		s.region_enabled = false
		s.scale = Vector2.ONE * 800.5 / Cave.SIDE
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		s.z_index = -9 if name == "cave_floor" else -7
		var m := ShaderMaterial.new()
		m.shader = load("res://art/%s.gdshader" % name)
		for k: String in set_up: m.set_shader_parameter(k, set_up[k])
		if name == "cave_floor":
			for k: String in stone: m.set_shader_parameter(k, stone[k])
		s.material = m
		if name == "cave_glow": s.light_mask = 0
		n.add_child(s)
	for line: PackedVector2Array in r.walls:
		var o := LightOccluder2D.new()
		o.occluder = OccluderPolygon2D.new()
		o.occluder.closed = false
		o.occluder.polygon = line
		n.add_child(o)
	for e: Dictionary in Island.cave.ledges_near(n.position + Vector2(400, 400), 900.0):
		var mid := Vector2((e.left + e.right) * 0.5, e.y)
		if not Rect2(n.position, Vector2.ONE * Island.CHUNK).has_point(mid): continue
		var wall := Sprite2D.new()
		wall.texture = load("res://art/ground_sand.webp")      # any but the noise: one picture cannot repeat and not repeat at once
		var high: float = e.high * Climb.TALL
		# Leave room for the sunken foot and the worn rim outside the collision strip.
		wall.scale = Vector2(e.right - e.left + 36.0, high + 20.0) / wall.texture.get_size()
		wall.position = mid - n.position - Vector2(0, high * 0.5)
		wall.z_index = -8
		wall.material = ShaderMaterial.new()
		wall.material.shader = load("res://art/cave_ledge.gdshader")
		wall.material.set_shader_parameter("noise", load("res://art/noise.png"))
		wall.material.set_shader_parameter("drop", high)
		for k: String in stone: wall.material.set_shader_parameter(k, stone[k])
		n.add_child(wall)

func set_flood(n: float) -> void:
	if absf(n - flood) < 0.002: return
	flood = n
	for c: Vector2i in shown:
		for s in shown[c].get_children():
			if s is Sprite2D and s.name.begins_with("cave_"): s.material.set_shader_parameter("flood", n)

func clear() -> void:
	for c: Vector2i in busy: WorkerThreadPool.wait_for_task_completion(busy[c])
	busy.clear()
	done.clear()
	for c: Vector2i in shown: shown[c].queue_free()
	shown.clear()

func _exit_tree() -> void: clear()
