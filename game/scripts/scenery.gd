class_name Scenery extends Node2D
## Draws the land around the player. Chunks are worked out on spare processor cores, then put on screen bit by bit.

const AHEAD := Vector2(520, 520)      # how far past the edge of the screen the land is made ready
const AT_ONCE := 4

var main: Node2D
var look := ShaderMaterial.new()
var shown := {}                       # chunk -> node with its ground and grass
var busy := {}                        # chunk -> task
var done := {}
var lock := Mutex.new()
var waiting: Array[int] = []          # things that still need to be put on screen
var quads: Array[QuadMesh] = []

func _init(m: Node2D) -> void:
	main = m
	look.shader = load("res://art/ground.gdshader")
	for k: String in ["grass", "litter", "sand", "rock"]: look.set_shader_parameter(k, load("res://art/ground_%s.webp" % k))
	look.set_shader_parameter("noise", load("res://art/noise.png"))
	for k: String in ["blades", "fern"]:
		var s: Array = Art.SIZE[k]
		var q := QuadMesh.new()
		q.size = Vector2(s[0], -s[1]) * Art.M
		q.center_offset = Vector3(0, (0.5 - s[2]) * s[1] * Art.M, 0)
		quads.append(q)

func around(at: Vector2, more: Vector2) -> Rect2i:
	var half: Vector2 = main.get_viewport_rect().size / main.camera.zoom * 0.5 + more
	var a: Vector2i = main.island.chunk_of(at - half)
	return Rect2i(a, main.island.chunk_of(at + half) - a + Vector2i.ONE)

func step(at: Vector2) -> void:
	var want := around(at, AHEAD)
	var missing: Array[Vector2i] = []
	for x in range(want.position.x, want.end.x):
		for y in range(want.position.y, want.end.y):
			var c := Vector2i(x, y)
			if not shown.has(c) and not busy.has(c): missing.append(c)
	if not missing.is_empty() and busy.size() < AT_ONCE:
		var here := at / Island.CHUNK - Vector2(0.5, 0.5)
		missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return here.distance_squared_to(a) < here.distance_squared_to(b))
		for c in missing.slice(0, AT_ONCE - busy.size()): _begin(c)
	for c: Vector2i in busy.keys():
		if WorkerThreadPool.is_task_completed(busy[c]):
			_finish(c)
			break                      # one in a frame is plenty
	for i in mini(10, waiting.size()): _place(waiting.pop_back())
	var keep := around(at, AHEAD + Vector2(500, 500))
	for c: Vector2i in shown.keys():
		if not keep.has_point(c): _drop(c)

## Everything around a spot at once, for the start of a game
func fill(at: Vector2) -> void:
	var want := around(at, AHEAD)
	for x in range(want.position.x, want.end.x):
		for y in range(want.position.y, want.end.y):
			var c := Vector2i(x, y)
			if not shown.has(c) and not busy.has(c): _begin(c)
	for c: Vector2i in busy.keys(): _finish(c)
	while not waiting.is_empty(): _place(waiting.pop_back())

func _begin(c: Vector2i) -> void:
	var from: Island = main.island
	busy[c] = WorkerThreadPool.add_task(func() -> void:
		var r := from.work(c)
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
	if main.island is World: main.island.learn(c, r.things)
	var n := Node2D.new()
	n.position = Vector2(c) * Island.CHUNK
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(r.image)
	s.centered = false
	s.position = Vector2(-0.5, -0.5)
	s.scale = Vector2.ONE * (Island.CHUNK + 1.0) / Island.SAMPLES
	s.material = look
	s.z_index = -10
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.add_child(s)
	for k in 6:
		if r.green[k].is_empty(): continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_2D
		many.use_colors = true
		many.mesh = quads[k / 3]
		many.instance_count = r.green[k].size() / 12
		many.buffer = r.green[k]
		var g := MultiMeshInstance2D.new()
		g.multimesh = many
		g.texture = Art.picture(["blades%d", "fern%d"][k / 3] % (k % 3))
		g.z_index = -6
		g.material = Art.wind(["blades", "fern"][k / 3])
		n.add_child(g)
	add_child(n)
	shown[c] = n
	waiting.append_array(main.island.in_chunk.get(c, []))

func _place(id: int) -> void:
	var t: Dictionary = main.island.things.get(id, {})
	if t.is_empty() or main.spots.has(id): return
	var n := Thing.new()
	n.sown = t.has("sown")
	n.setup(t.kind, t.pos, t.left, id, t.climate)
	main.entities.add_child(n)
	main.spots[id] = n

func _drop(c: Vector2i) -> void:
	shown[c].queue_free()
	shown.erase(c)
	for id: int in main.island.in_chunk.get(c, []):
		waiting.erase(id)
		main.faded.erase(id)
		if main.spots.has(id):
			main.spots[id].queue_free()
			main.spots.erase(id)

func clear() -> void:
	for c: Vector2i in busy: WorkerThreadPool.wait_for_task_completion(busy[c])
	busy.clear()
	done.clear()
	waiting.clear()
	for c: Vector2i in shown: shown[c].queue_free()
	shown.clear()

func _exit_tree() -> void: clear()
