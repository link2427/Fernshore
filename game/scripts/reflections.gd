extends SubViewport
## A small mirror of the riverbank. Reuse the live figure textures, including the
## animated pose and equipment. The ground shader clips and ripples the result.

const SQUASH := 0.78
const RIM := 112.0
var main: Node2D
var bank := Node2D.new()
var moving := Node2D.new()
var bank_area := Rect2()
var window := Rect2()
var refresh := 0.0
var elapsed := 0.0
var wet := false

func _init(m: Node2D) -> void:
	main = m
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	size = Vector2i(640, 384)
	process_priority = 20       # after the figures have chosen their poses
	bank.draw.connect(_draw_bank)
	moving.draw.connect(_draw_moving)
	add_child(bank)
	add_child(moving)

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	main.scenery.fine.set_shader_parameter("water_mirror", get_texture())

func _has_water() -> bool:
	if main.island.flood > 0.0: return true
	var first: Vector2i = main.island.chunk_of(bank_area.position)
	var last: Vector2i = main.island.chunk_of(bank_area.end)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var chunk: Node2D = main.scenery.shown.get(Vector2i(x, y))
			if chunk == null or chunk.get_meta("shoreline", true): return true
	return false

func _process(dt: float) -> void:
	if not main.playing or not main.island is World3 or not main.view.plain():      # drawn upside down below the bank, which only fits a view from the south
		if window.has_area():
			window = Rect2()
			bank_area = Rect2()
			wet = false
			main.scenery.fine.set_shader_parameter("water_window", Vector4(0, 0, 1, 1))
			bank.queue_redraw()
			moving.queue_redraw()
		return
	elapsed += dt
	refresh -= dt
	if elapsed < 1.0 / 30.0 and window.has_point(main.camera.position): return
	elapsed = 0.0
	var extent: Vector2 = main.view.patch() + Vector2(40, 40)
	var units := extent / Vector2(size)
	# Keep the reflection anchored to texels while the player walks.
	window = Rect2((main.camera.position - extent * 0.5).snapped(units), extent)
	if refresh <= 0.0 or not bank_area.encloses(window):
		bank_area = window.grow(RIM)
		refresh = 0.35
		wet = _has_water()
		if not wet:
			main.scenery.fine.set_shader_parameter("water_window", Vector4(0, 0, 1, 1))
			return
		main.scenery.fine.set_shader_parameter("water_drift", main.island.current(main.camera.position) / Art.M)
		bank.queue_redraw()
	if not wet: return
	canvas_transform = Transform2D(0.0, Vector2.ONE / units, 0.0, -window.position / units)
	main.scenery.fine.set_shader_parameter("water_window", Vector4(window.position.x, window.position.y, extent.x, extent.y))
	moving.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw_bank() -> void:
	if not bank_area.has_area(): return
	# A reflected redwood can reach well into the picture from a chunk to the north.
	var bounds := bank_area.grow_individual(150, 340, 150, 90)
	var first: Vector2i = main.island.chunk_of(bounds.position)
	var last: Vector2i = main.island.chunk_of(bounds.end)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for id: int in main.island.in_chunk.get(Vector2i(x, y), []):
				var thing: Thing = main.spots.get(id)
				if thing and bounds.has_point(thing.position):
					_mirror(bank, thing.art, thing.position.y, bank_area)
	var objects: Objects = main.mod.objects
	for id: int in objects.nodes:
		var kind: String = objects.all[id].kind
		if not Buildings.KINDS.has(kind) or Buildings.KINDS[kind].get("flat", false): continue
		var house: Node2D = objects.nodes[id]
		var picture := house.get_node_or_null("Art") as Sprite2D
		if picture: _mirror(bank, picture, house.position.y, bank_area)

func _draw_moving() -> void:
	if not window.has_area(): return
	var objects: Objects = main.mod.objects
	var fires := PackedVector4Array()
	for f: Thing in main.fires.values():
		if f.fuel > 0.0: _fire(fires, f.fire, f.position.y)
	for id: int in objects.nodes:
		var item: Node2D = objects.nodes[id]
		var kind: String = objects.all[id].kind
		if Boats.KIND.has(kind):
			var boat: Sprite2D = item.get_node("Art")
			# Rafts and canoes lie almost flush with the water. A sail projects above the hull.
			var tilt := sin(boat.frame * PI * 0.5) * sin(Figure.ELEV)
			if kind == "sailboat": _mirror(moving, boat, item.position.y, window, tilt)
			else: _mirror(moving, boat, item.position.y, window, 0.0, true)
		elif Buildings.KINDS.get(kind, {}).has("flame"):
			var hearth := item.get_node_or_null("Fire") as BuiltFire
			if hearth: _fire(fires, hearth.flame, item.position.y)
	for a: Actor in main.actors.values():
		if not a.figure or not a.visible or a.traits.has("hid"): continue
		var line: Variant = a.look.get_shader_parameter("waterline")
		var depth: float = line.x if line is Vector3 else 0.0
		if line is Vector3 and line.z > 0.0: continue
		# The head and tail stand over different points on the water when turning.
		var tilt := 0.0 if a.person() else sin(a.view * 2.0) * 0.58
		_mirror(moving, a.art, a.position.y - depth, window, tilt)
		if a.flame: _fire(fires, a.flame, a.position.y)
	fires.resize(4)
	main.scenery.fine.set_shader_parameter("water_fire", fires)

func _fire(fires: PackedVector4Array, flame: Sprite2D, level: float) -> void:
	if fires.size() >= 4 or not flame.visible: return
	var p := flame.global_position
	if not window.grow(100.0).has_point(p): return
	var h := flame.scale.y * 256.0
	fires.append(Vector4(p.x, level + (level - p.y) * SQUASH, h * 0.45, h * 1.6))

func _mirror(layer: Node2D, s: Sprite2D, level: float, area: Rect2, slope := 0.0, flat := false) -> void:
	if not s.visible or not s.texture: return
	var flip := s.global_transform
	if flat:
		flip.origin.y += 6.0
	else:
		flip.x.y = flip.x.x * slope * (1.0 + SQUASH) - flip.x.y * SQUASH
		flip.y.y *= -SQUASH
		flip.origin.y = level - (flip.origin.y - level) * SQUASH
	var rect := s.get_rect()
	if not area.intersects(flip * rect): return
	var part := s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, s.texture.get_size())
	part.size /= Vector2(s.hframes, s.vframes)
	part.position += Vector2(s.frame_coords) * part.size
	layer.draw_set_transform_matrix(flip)
	layer.draw_texture_rect_region(s.texture, rect, part, s.modulate)
