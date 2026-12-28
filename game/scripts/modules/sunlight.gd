extends Module
## The sky, figures and scenery share a sun. A small orthographic canopy map
## lets a passing dinosaur, the ferns and the river all cross the same shade.

const SIZE := Vector2i(320, 208)
var sun := Vector3(-0.44, 0.30, 0.85)
var gold := Vector3(0.0, 1.0, 0.0)
var grove: SubViewport
var brush: GradientTexture2D
var crowns: Node2D
var area := Rect2()
var wait := 0.0
var styles := 0
var fire_wait := 0.0
var lit := {}

func begin() -> void:
	if DisplayServer.get_name() == "headless": return
	grove = SubViewport.new()
	grove.disable_3d = true
	grove.transparent_bg = true
	grove.render_target_update_mode = SubViewport.UPDATE_DISABLED
	grove.size = SIZE
	add_child(grove)
	brush = GradientTexture2D.new()
	brush.width = 64
	brush.height = 64
	brush.fill = GradientTexture2D.FILL_RADIAL
	brush.fill_from = Vector2(0.5, 0.5)
	brush.fill_to = Vector2(1.0, 0.5)
	brush.gradient = Gradient.new()
	brush.gradient.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	brush.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.86), Color(1, 1, 1, 0)])
	crowns = Node2D.new()
	var ink := CanvasItemMaterial.new()
	ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	crowns.material = ink
	crowns.draw.connect(_paint)
	grove.add_child(crowns)
	step(0.0)

func _splat(p: Vector2, size: Vector2, colour: Color) -> void:
	crowns.draw_texture_rect(brush, Rect2(p - size, size * 2.0), false, colour)

func _paint() -> void:
	if grove == null or main.me == null or World3.in_cave(main.me.position): return
	var reach := area.grow(260.0)
	var cast := -Vector2(sun.x, sun.y * 0.765) / maxf(sun.z, 0.74)
	for tree: Thing in main.spots.values():
		if tree.left <= 0 or not reach.has_point(tree.position): continue
		if tree.kind != "tree" and tree.kind != "rock": continue
		var span := tree.art.texture.get_size() * tree.art.scale
		var size := Vector2(span.x, span.x * 0.76)
		# Blue is contact occlusion only. Tree cover is green, projected shade red.
		_splat(tree.position, size * (0.47 if tree.kind == "rock" else 0.23), Color.BLUE)
		if tree.kind == "rock": continue
		var leaf := 0.32 if tree.art.material == Thing.looks.get("still%d" % Thing.cover(tree.climate)) else 1.0
		_splat(tree.position, size * 0.67, Color(0.0, leaf, 0.0))
		_splat(tree.position + cast * span.y * 0.44, size * 0.59, Color(leaf, 0.0, 0.0))

func _bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("fs_grove", grove.get_texture() if grove else null)
	mat.set_shader_parameter("fs_grove_rect", Vector4(area.position.x, area.position.y, area.size.x, area.size.y) if grove else Vector4(0, 0, 1, 1))

func _share() -> void:
	for mat: ShaderMaterial in [main.scenery.fine, main.scenery.look, main.mod.sky.air.material] + Thing.looks.values(): _bind(mat)
	for a: Actor in main.actors.values(): _bind(a.look)
	styles = Thing.looks.size()

func _firelight() -> void:
	var fires: Array[PointLight2D] = []
	for l: PointLight2D in get_tree().get_nodes_in_group("hearth_lights"):
		if l.enabled and l.energy > 0.15 and l.is_visible_in_tree() and area.has_point(l.global_position):
			fires.append(l)
	if fires.is_empty() and lit.is_empty(): return
	var bright := {}
	for a: Actor in main.actors.values():
		if not a.figure or (not area.has_point(a.position) and not lit.has(a.id)): continue
		var ray := Vector4.ZERO
		for l in fires:
			var d := l.global_position - a.position
			var power := clampf(l.energy * (1.0 - smoothstep(12.0, l.texture_scale * 93.0, d.length())), 0.0, 1.0)
			if power <= ray.w: continue
			var to := Vector3(d.x, 13.0, d.y / 0.765).normalized()
			ray = Vector4(to.x, to.y, to.z, power)
		if ray.w > 0.0: bright[a.id] = true
		elif not lit.has(a.id): continue
		a.figure.paint.set_shader_parameter("hearth", ray)
		for part: Array in a.figure.on.values(): part[2].set_shader_parameter("hearth", ray)
		# The body and its shadow occupy different halves of a single texture.
		# Give both the model and its projected sprite the same offset.
		var cast := Vector3(ray.x * 0.72, ray.z * 0.54, smoothstep(0.03, 0.67, ray.w) * (1.0 - gold.y))
		a.figure.dark.set_shader_parameter("fire_cast", cast)
		a.figure.soft.set_shader_parameter("fire_cast", cast)
		if a.figure.on.has("held"): a.figure.on.held[1].material_override.set_shader_parameter("fire_cast", cast)
	lit = bright

func step(dt: float) -> void:
	if grove == null or main.me == null: return
	var sky: Weather = main.mod.sky
	var phase: float = (main.clock - 0.5) * TAU
	var high := cos(phase)
	var cloud := clampf(maxf(maxf(sky.rain, sky.snow), maxf(sky.storm, sky.ash)) + sky.fog * 0.65 + sky.here.get("cloud", 0.0) * 0.28, 0.0, 1.0)
	var day := 1.0 - float(main.dark())
	if sky.event == "eclipse": day *= 1.0 - sky._power("eclipse")
	if World3.in_cave(main.me.position): day = 0.0
	sun = Vector3(sin(phase) * 0.86, 0.37, maxf(0.36, high)).normalized()
	gold = Vector3((1.0 - smoothstep(0.06, 0.69, high)) * day * (1.0 - cloud), day, cloud)
	RenderingServer.global_shader_parameter_set("fs_sun", sun)
	RenderingServer.global_shader_parameter_set("fs_gold", gold)
	# Snap the atlas to whole texels so that a walking camera does not drag shadows.
	var span: Vector2 = get_viewport().get_visible_rect().size / main.camera.zoom + Vector2(320, 320)
	var pixel := ceilf(maxf(span.x / SIZE.x, span.y / SIZE.y))
	var size := Vector2(SIZE) * pixel
	var origin: Vector2 = (main.camera.position - size * 0.5).snappedf(pixel * 24.0)
	wait -= dt
	fire_wait -= dt
	if area != Rect2(origin, size):
		area = Rect2(origin, size)
		grove.canvas_transform = Transform2D(0.0, Vector2.ONE / pixel, 0.0, -origin / pixel)
		_share()
		wait = 0.0
	elif styles != Thing.looks.size():
		for mat: ShaderMaterial in Thing.looks.values(): _bind(mat)
		styles = Thing.looks.size()
	if fire_wait <= 0.0:
		fire_wait = 0.08
		_firelight()
	if wait > 0.0: return
	wait = 0.35
	crowns.queue_redraw()
	grove.render_target_update_mode = SubViewport.UPDATE_ONCE
	for a: Actor in main.actors.values():
		if a.look.get_shader_parameter("fs_grove") == null: _bind(a.look)

func clear() -> void:
	if grove == null: return
	grove.queue_free()
	grove = null
	_share()
	area = Rect2()
	lit.clear()
	fire_wait = 0.0
	crowns = null
	brush = null
