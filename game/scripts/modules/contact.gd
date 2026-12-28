extends Module
## A moving patch of detailed ground. The red channel bends leaves, green packs
## the soil, blue holds rain in impressions and alpha carries spreading waves.
## Long-lived paths and burns still come from the island's coarser Memory.

const SIZE := Vector2i(768, 512)
const LIMIT := 768
const OLD_TRACKS := 384
const AGE := 350.0
const WAVE_TIME := 1.30

var view: SubViewport
var ripples: Node2D
var prints: Node2D
var paths: Node2D
var grass: Node2D
var white: ImageTexture
var region := Rect2()
var styled := 0
var wait := 0.0
var print_wait := 0.0
var time := 0.0
var damp := 0.0
var marks := []                    # [centre, direction or runner segment, when, is runner, wetness]
var traces := []                   # [id, impression] from the previous session, purely visual
var walks := {}                    # player -> [last step, foot]
var hauls := {}                    # sledge -> last position
var passed := {}                   # actor -> [where sampled, when]
var bent := []                     # [centre, half width, when]
var waves := []                    # [centre, radius, strength, when]

func begin() -> void:
	if DisplayServer.get_name() == "headless" or not main.island is World3: return
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	white = ImageTexture.create_from_image(image)
	view = SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = true
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	ripples = _layer("wake", _draw_water)
	paths = _layer("contact", _draw_paths)
	paths.material.set_shader_parameter("path", true)
	prints = _layer("contact", _draw_marks)
	grass = _layer("contact", _draw_pressure)
	_position()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _layer(shader: String, paint: Callable) -> Node2D:
	var layer := Node2D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/" + shader + ".gdshader")
	layer.material = mat
	layer.draw.connect(paint)
	view.add_child(layer)
	return layer

func bind(material: ShaderMaterial) -> void:
	if not view: return
	material.set_shader_parameter("fs_region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	material.set_shader_parameter("fs_contact", view.get_texture())

func _position() -> void:
	var centre: Vector2 = main.camera.position
	var span: Vector2 = get_viewport().get_visible_rect().size / main.camera.zoom + Vector2(144, 144)
	# Snap to whole texels. Camera smoothing should never make tracks shimmer.
	var pixel := ceilf(maxf(1.0, maxf(span.x / SIZE.x, span.y / SIZE.y)) * 2.0) * 0.5
	var extent := Vector2(SIZE) * pixel
	var origin := (centre - extent * 0.5).snappedf(pixel * 16.0)
	if origin != region.position or extent != region.size:
		region = Rect2(origin, extent)
		view.canvas_transform = Transform2D(0.0, Vector2.ONE / pixel, 0.0, -origin / pixel)
		bind(main.scenery.fine)
		print_wait = 0.0
		styled = 0
	if styled != Thing.looks.size():
		for mat: ShaderMaterial in Thing.looks.values(): bind(mat)
		styled = Thing.looks.size()

func clear() -> void:
	if view:
		for mat: ShaderMaterial in [main.scenery.fine] + Thing.looks.values():
			mat.set_shader_parameter("fs_contact", null)
			mat.set_shader_parameter("fs_region", Vector4(0, 0, 1, 1))
		view.queue_free()
		view = null
	white = null
	region = Rect2()
	styled = 0
	wait = 0.0
	print_wait = 0.0
	time = 0.0
	damp = 0.0
	for list: Array in [marks, traces, bent, waves]: list.clear()
	for d: Dictionary in [walks, hauls, passed]: d.clear()

func step(dt: float) -> void:
	if not main.island is World3 or main.me == null: return
	time += dt
	wait -= dt
	if wait > 0.0: return
	var elapsed := 0.05 - wait
	wait = 0.05
	var now: float = main.mod.tracks.now()
	damp = maxf(main.mod.sky.rain, damp - elapsed * 0.017)
	_steps(now)
	while not marks.is_empty() and (marks.size() > LIMIT or now - marks[0][2] > AGE): marks.pop_front()
	while not traces.is_empty() and now - traces[0][1][3] > Tracks.LAST: traces.pop_front()
	if not view: return
	_position()
	_passage()
	print_wait -= elapsed
	if print_wait <= 0.0:
		print_wait = 0.28
		prints.queue_redraw()
		paths.queue_redraw()
	ripples.queue_redraw()
	grass.queue_redraw()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _steps(now: float) -> void:
	for a: Actor in main.players():
		if a.dead or a.traits.has("boat") or a.traits.has("ride") or a.traits.has("climb"):
			walks.erase(a.id)
			continue
		var last: Array = walks.get_or_add(a.id, [a.position, 1.0])
		var delta: Vector2 = a.position - last[0]
		if delta.length_squared() >= (490.0 if a.running else 169.0):
			if delta.length_squared() < 10000.0 and not main.mod.boats.water(a.position):
				var dir := delta.normalized()
				var p := a.position + dir.orthogonal() * float(last[1]) * 3.0
				marks.append([p, dir, now, false, damp])
				last[1] = -last[1]
				print_wait = 0.0
			last[0] = a.position
		var o: Dictionary = main.mod.build.sledge_of(a)
		if o.is_empty(): continue
		var prev: Vector2 = hauls.get_or_add(o.id, o.pos)
		var shift: Vector2 = o.pos - prev
		if shift.length_squared() < 16.0: continue
		hauls[o.id] = o.pos
		if shift.length_squared() < 6400.0:
			marks.append([prev + shift * 0.5, shift, now, true, damp])
			print_wait = 0.0
	for id: int in walks.keys():
		if not main.actors.has(id): walks.erase(id)
	for id: int in hauls.keys():
		if not main.mod.objects.all.has(id): hauls.erase(id)

func _passage() -> void:
	for id: int in passed.keys():
		if not main.actors.has(id): passed.erase(id)
	for a: Actor in main.actors.values():
		if a.dead or a.air > 0.1 or not region.has_point(a.position): continue
		var aboard := a.traits.has("boat")
		if aboard and a.traits.boat[1] != 0: continue
		var p := a.position
		if aboard: p = main.mod.boats.boat_of(a).get("pos", p)
		var size: float = 11.0 if a.kind == "player" else Species.of(a.kind).wide * a.traits.get("size", 1.0)
		var last: Array = passed.get(a.id, [])
		var dist := 0.0 if last.is_empty() else p.distance_to(last[0])
		if not last.is_empty() and dist < (10.0 if aboard else maxf(size * 0.4, 4.0)) and time - last[1] < 0.7: continue
		passed[a.id] = [p, time]
		if aboard or main.mod.boats.water(p):
			if dist > 1.0 and dist < 128.0:
				var strength := 0.83 if aboard else clampf(0.27 + size * 0.018, 0.32, 0.76)
				waves.append([p, 58.0 if aboard else clampf(size + 30.0, 37.0, 55.0), strength, time])
		else:
			bent.append([p, maxf(13.0, size * 1.40), time])
			if a.person() and dist > 2.0 and dist < 40.0:
				_brush(p, p - last[0], 23.0, lerpf(0.65, 1.2, a.run))
	while not bent.is_empty() and (bent.size() > 384 or time - bent[0][2] > 3.0): bent.pop_front()
	while not waves.is_empty() and (waves.size() > 96 or time - waves[0][3] > WAVE_TIME): waves.pop_front()

func scoop(point: Vector2) -> void:
	if view and region.has_point(point): waves.append([point, 27.0, 0.58, time])

func timber(at: Vector2, heft: float, water: bool) -> void:
	if not view or not region.has_point(at): return
	if water: waves.append([at, 100.0 * heft, 1.0, time])
	else:
		bent.append([at, 42.0 * heft, time])
		_brush(at, Vector2.ZERO, 56.0 * heft, 1.4)

## The pressure map deals with the low ground cover. Individual bushes
## and stalks also flex out to the side and release as the player passes.
func _brush(at: Vector2, travel: Vector2, reach: float, force: float) -> void:
	for id: int in main.island.near(at, reach):
		var t: Thing = main.spots.get(id)
		if not t: continue
		var away := t.position - at
		var push := (away.normalized() + travel.normalized() * 0.5).normalized()
		var strength := force * (1.0 - smoothstep(0.45, 1.0, away.length() / reach))
		if strength < 0.2 or not t.brush(push * strength): continue
		if strength > 0.84: main.mod.fx.burst("leaves", t.position + Vector2.UP * 9, push + Vector2.UP, 0.25)
		if not travel.is_zero_approx(): main.mod.sound.play("leaves", t.position, 1.15, 0.22 * strength)

func _draw_water() -> void:
	if not view: return
	ripples.draw_texture_rect(white, region, false, Color.BLACK)
	for w: Array in waves:
		var span := Vector2(1.0, 0.76) * float(w[1])
		ripples.draw_texture_rect(white, Rect2(w[0] - span, span * 2.0), false, Color(w[2], (time - w[3]) / WAVE_TIME, 0))

func _draw_paths() -> void:
	if not view: return
	# Walking and fire leave longer-lived compressed patches after prints fade.
	var memory: Memory = main.mod.sky.memory
	for c: Vector2i in memory.shown:
		var chunk := Rect2(Vector2(c) * Island.CHUNK, Vector2.ONE * Island.CHUNK)
		if region.intersects(chunk) and memory.pictures.has(c): paths.draw_texture_rect(memory.shown[c], chunk, false)

func _draw_pressure() -> void:
	if not view: return
	for b: Array in bent:
		var span := Vector2(1.0, 0.83) * float(b[1])
		var amount := 1.0 - smoothstep(0.12, 2.9, time - b[2])
		grass.draw_texture_rect(white, Rect2(b[0] - span, span * 2.0), false, Color(amount * 0.85, 0, 0))

func _stamp(p: Vector2, angle: float, half: Vector2, depth: float, wet: float) -> void:
	prints.draw_set_transform(p, angle)
	prints.draw_texture_rect(white, Rect2(-half, half * 2.0), false, Color(0, depth, wet * depth))

func _draw_marks() -> void:
	if not view: return
	var tracks: Tracks = main.mod.tracks
	var now := tracks.now()
	for mark: Array in marks:
		var p: Vector2 = mark[0]
		if not region.has_point(p): continue
		var direction: Vector2 = mark[1]
		var wet := maxf(damp, mark[4] * (1.0 - smoothstep(0.0, 90.0, now - mark[2])))
		var fade := 1.0 - smoothstep(0.0, AGE, now - mark[2])
		if mark[3]:
			var offset := direction.normalized().orthogonal() * 10.0
			var half := Vector2(direction.length() * 0.72 + 1.5, 2.6)
			for side in [-1, 1]: _stamp(p + offset * side, direction.angle(), half, fade * 0.88, wet)
		else:
			_stamp(p, direction.angle(), Vector2(4.6, 2.4), fade * 0.70, wet)
	# Press the same pads and claws into the soil that the hunter can actually read.
	for id: int in tracks.near(region.get_center(), minf(Tracks.SHOW, region.size.length() * 0.5)):
		_beast(id, tracks.all[id], now)
	for old: Array in traces: _beast(old[0], old[1], now)

func _beast(id: int, t: Array, now: float) -> void:
	if not region.has_point(t[1]): return
	var age := 1.0 - smoothstep(0.0, Tracks.LAST, now - t[3])
	if t[6] > 0:
		# A surplus of moisture beyond the hollow's capacity is a stain.
		# Keep it precisely under the droplets the hunter sees in tracks.gd.
		for i in t[6] * 2:
			var spot: Vector2 = t[1] + Vector2.from_angle(id * 1.7 + i * 2.3) * (3.0 + i * 2.6)
			var size: Vector2 = Vector2(1.0, 0.84) * (5.5 + (id + i) % 3 * 1.4)
			prints.draw_set_transform(spot)
			prints.draw_texture_rect(white, Rect2(-size, size * 2.0), false, Color(0, 0, 0.72 * age))
	if t[0] == "": return
	var species: Dictionary = Species.of(t[0])
	var pad: float = clampf(species.wide * 0.22, 1.8, 11.0) * t[7]
	var dir := Vector2.from_angle(t[2])
	var out: Vector2 = dir.orthogonal() * species.wide * 0.42 * t[7] * (1.0 if t[9] else -1.0)
	var p: Vector2 = t[1] + out
	var strength := clampf(0.48 + pad * 0.06, 0.48, 0.95) * age
	if species.print == "pad":
		_stamp(p, t[2], Vector2(1.35, 1.28) * pad, strength, damp)
		_stamp(t[1] - out - dir * species.wide * 0.9, t[2], Vector2.ONE * 1.18 * pad, strength, damp)
	else:
		var count := 4 if species.print == "hand" else 3
		for k in count:
			var angle: float = t[2] + (k - (count - 1) * 0.5) * 0.5
			_stamp(p + Vector2.from_angle(angle) * pad, angle, Vector2(1.55 * pad, 0.40 * pad + 0.8), strength * 0.73, damp)

func save_world() -> Variant:
	var recent := traces.duplicate()
	var live: Dictionary = main.mod.tracks.all
	for id: int in live.keys().slice(-OLD_TRACKS): recent.append([id, live[id]])
	return [marks.duplicate(), recent.slice(-OLD_TRACKS)]

func load_world(data: Variant) -> void:
	marks = data[0].duplicate()
	traces = data[1].duplicate()

# Tracks already sends active trails to visitors. Only pass along the older ones.
func world_for(_a: Actor) -> Variant: return [marks, traces]
func world_got(data: Variant) -> void: load_world(data)
