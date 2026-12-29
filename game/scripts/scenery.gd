class_name Scenery extends Node2D
## Draws the land around the player. Chunks are worked out on spare processor cores, then put on screen bit by bit.

const AHEAD := Vector2(520, 520)      # how far past the edge of the screen the land is made ready
const AT_ONCE := 4
const Undergrowth := preload("res://scripts/undergrowth.gd")

var main: Node2D
var look := ShaderMaterial.new()
var shown := {}                       # chunk -> node with its ground and grass
var busy := {}                        # chunk -> task
var done := {}
var lock := Mutex.new()
var waiting: Array[int] = []          # things that still need to be put on screen
var quads := {}
var stand := Understory.stand()
var tired: Array[int] = []            # things that have to change their looks, because the season did
var fine := ShaderMaterial.new()      # the ground of World3
var blank: ImageTexture

func _init(m: Node2D) -> void:
	main = m
	look.shader = load("res://art/ground.gdshader")
	fine.shader = load("res://art/ground3.gdshader")
	for m2: ShaderMaterial in [look, fine]:
		for k: String in ["grass", "litter", "sand", "rock"]: m2.set_shader_parameter(k, load("res://art/ground_%s.webp" % k))
		for k: String in ["strata", "strata_n"]: m2.set_shader_parameter(k, load("res://art/%s.png" % k))
		m2.set_shader_parameter("noise", load("res://art/noise.png"))
	fine.set_shader_parameter("cells", load("res://art/ground_cells.png"))
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	blank = ImageTexture.create_from_image(img)

var loading: Array[String] = []       # pictures are fetched beside the game, so that a new kind of land never makes it stop
var fetched := []
var pending: Array[String] = []

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	for f in ResourceLoader.list_directory("res://art"):
		if f.ends_with(".png") and Art.family(f) != "": pending.append("res://art/" + f)

func _process(_dt: float) -> void:
	for file in loading.duplicate():
		if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		fetched.append(ResourceLoader.load_threaded_get(file))
		loading.erase(file)
	while loading.size() < 4 and not pending.is_empty():
		var f: String = pending.pop_back()
		if not ResourceLoader.has_cached(f) and ResourceLoader.load_threaded_request(f) == OK: loading.append(f)

func quad(name: String) -> QuadMesh:
	var k := Art.family(name)
	if not quads.has(k):
		var s: Array = Art.SIZE[k]
		var q := QuadMesh.new()
		q.size = Vector2(s[0], -s[1]) * Art.M
		q.center_offset = Vector3(0, (0.5 - s[2]) * s[1] * Art.M, 0)
		quads[k] = q
	return quads[k]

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
	for i in mini(25, tired.size()):
		var id: int = tired.pop_back()
		if main.spots.has(id): main.spots[id].change(main.spots[id].left)
	var keep := around(at, AHEAD + Vector2(500, 500))
	var home := around(main.me.position, AHEAD) if main.me else keep      # looking far away does not take the land from under your feet
	for c: Vector2i in shown.keys():
		if not keep.has_point(c) and not home.has_point(c): _drop(c)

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
		if from is World3 and not r.decor.is_empty() and not World3.in_cave((Vector2(c) + Vector2.ONE * 0.5) * Island.CHUNK):
			r.decor = Undergrowth.new().grow(c, r, from)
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
	s.material = look
	if r.has("more"):      # three pictures at once: the facts, the relief, and what happened here
		n.set_meta("shoreline", r.get("shoreline", true))
		var t := CanvasTexture.new()
		t.diffuse_texture = s.texture
		t.normal_texture = ImageTexture.create_from_image(r.more)
		t.specular_texture = main.mod.sky.memory.picture(c, blank)
		s.texture = t
		s.material = fine
	s.name = "Ground"
	s.set_meta("fields", r.image)
	if r.has("more"): s.set_meta("heights", r.more)
	s.centered = false
	s.position = Vector2(-0.5, -0.5)
	s.scale = Vector2.ONE * (Island.CHUNK + 1.0) / Island.SAMPLES
	s.z_index = -10
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.add_child(s)
	var green: Array = r.get("decor", [])
	if r.has("green"):
		for k in 6: green.append([["blades%d", "fern%d"][k / 3] % (k % 3), r.green[k]])
	n.set_meta("decor", green)
	var ground_cover: CanvasTexture
	var cold: int = Thing.cover(main.island.climate(n.position + Vector2.ONE * Island.CHUNK * 0.5))
	for d: Array in green:
		if d[1].is_empty(): continue
		var plants: bool = d[0] == "understory"
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_2D
		many.use_colors = not plants
		many.use_custom_data = plants
		many.mesh = stand if plants else quad(d[0])
		many.instance_count = d[1].size() / Understory.STRIDE
		many.buffer = d[1]
		var g := MultiMeshInstance2D.new()
		g.multimesh = many
		if plants:
			if not ground_cover:
				ground_cover = CanvasTexture.new()
				ground_cover.diffuse_texture = load("res://art/understory.png")
				ground_cover.normal_texture = load("res://art/understory_n.png")
				ground_cover.specular_texture = s.texture.specular_texture if r.has("more") else blank
				s.set_meta("cover", ground_cover)
			g.texture = ground_cover
			g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			g.material = Understory.dressed(cold)
			g.set_meta("family", "understory")
		else:
			g.texture = Art.picture(d[0])
			g.material = Thing.dressed(Art.family(d[0]), cold)
			g.set_meta("family", Art.family(d[0]))
		g.z_index = -6
		n.add_child(g)
	for m: Dictionary in r.get("marks", []): _landmark(m)
	add_child(n)
	shown[c] = n
	waiting.append_array(main.island.in_chunk.get(c, []))

var stood := {}      # landmarks on screen, by place

func _landmark(m: Dictionary) -> void:
	var many := []      # [picture, where from its middle]
	match m.kind:
		"giant": many = [["mark_giant", Vector2.ZERO]]
		"bones": many = [["mark_bones", Vector2.ZERO]]
		"arch": many = [["mark_arch", Vector2.ZERO]]
		"stones": for k in 9: many.append(["mark_stone%d" % (k % 3), Vector2(cos(k * TAU / 9.0) * 170.0, sin(k * TAU / 9.0) * 128.0)])
	var made := []
	for k: Array in many:
		var n := Node2D.new()
		n.position = m.pos + k[1]
		for dark: bool in [true, false]:
			var s := Sprite2D.new()
			n.add_child(s)
			Art.dress(s, k[0], dark)
			if not dark: s.material = Thing.dressed("still", Thing.cover(main.island.climate(m.pos)))
		main.entities.add_child(n)
		made.append(n)
	stood[main.island.chunk_of(m.pos)] = made

## The season changed: everything on screen gets its new looks, a few in every frame
func restyle() -> void:
	tired.assign(main.spots.keys())
	for c: Vector2i in shown:
		var cold: int = Thing.cover(main.island.climate((Vector2(c) + Vector2(0.5, 0.5)) * Island.CHUNK))
		for g in shown[c].get_children():
			if g is MultiMeshInstance2D:
				var family: String = g.get_meta("family")
				g.material = Understory.dressed(cold) if family == "understory" else Thing.dressed(family, cold)

func _place(id: int) -> void:
	var t: Dictionary = main.island.things.get(id, {})
	if t.is_empty() or main.spots.has(id): return
	var n := Thing.new()
	n.sown = t.has("sown")
	n.felled = main.island.felled(id)
	n.setup(t.kind, t.pos, t.left, id, t.climate, t.get("biome", -1), t.get("look", -1))
	main.entities.add_child(n)
	main.spots[id] = n

func _drop(c: Vector2i) -> void:
	if not waiting.is_empty(): waiting = waiting.filter(func(id: int) -> bool: return main.island.things.has(id) and main.island.chunk_of(main.island.things[id].pos) != c)
	shown[c].queue_free()
	shown.erase(c)
	for n: Node2D in stood.get(c, []): n.queue_free()
	stood.erase(c)
	for id: int in main.island.in_chunk.get(c, []):
		main.faded.erase(id)
		if main.spots.has(id):
			main.spots[id].queue_free()
			main.spots.erase(id)

func clear() -> void:
	for c: Vector2i in busy: WorkerThreadPool.wait_for_task_completion(busy[c])
	busy.clear()
	done.clear()
	waiting.clear()
	tired.clear()
	stood.clear()
	for c: Vector2i in shown: shown[c].queue_free()
	shown.clear()

func _exit_tree() -> void:
	clear()
	for file in loading: ResourceLoader.load_threaded_get(file)
	loading.clear()
