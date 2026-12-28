class_name RiverView extends Node2D
## Water in front of the ground cover, below the bridges and footprints.
## Only the squares in the camera window are sampled. The shader joins their
## edges and carries ripples down the actual current between simulation ticks.

const STRUCTURES := ["dam", "sluice", "weir", "waterwheel"]
const MAPS := ["fs_grove", "fs_grove_rect", "fs_contact", "fs_region", "water_mirror", "water_window"]

var main: Node2D
var flow: RiverFlow
var sheet: Sprite2D
var paint: ShaderMaterial
var timber: ShaderMaterial
var banks: Image
var current: Image
var speeds: ImageTexture
var stands := {}      # visible square -> timberwork
var ghost: Works
var wait := 0.0
var left := 0.0

func _init(m: Node2D, water: RiverFlow) -> void:
	main = m
	flow = water

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	paint = ShaderMaterial.new()
	paint.shader = load("res://art/riverbed.gdshader")
	timber = ShaderMaterial.new()
	timber.shader = load("res://art/riverwood.gdshader")
	timber.set_shader_parameter("noise", main.scenery.fine.get_shader_parameter("noise"))
	for k: String in ["sand", "rock", "cells", "noise"]:
		paint.set_shader_parameter(k, main.scenery.fine.get_shader_parameter(k))
	sheet = Sprite2D.new()
	sheet.visible = false
	sheet.centered = false
	sheet.z_index = -6
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sheet.scale = Buildings.CELL
	sheet.material = paint
	# Origin is north of the visible area, so other flat objects sort on top.
	main.entities.add_child(sheet)
	ghost = Works.new()
	ghost.z_index = 20
	ghost.preview = true
	ghost.visible = false
	add_child(ghost)

func _exit_tree() -> void:
	if is_instance_valid(sheet): sheet.queue_free()
	for n: Works in stands.values():
		if is_instance_valid(n): n.queue_free()

func step(dt: float, mode: String, target: Vector2, valid: bool) -> void:
	if not sheet: return
	ghost.visible = mode != "" and target.is_finite()
	if ghost.visible:
		var q := RiverFlow.cell(target)
		ghost.position = RiverFlow.center(q)
		ghost.update_site(mode, _across(q, mode), false, 0, valid)
	if flow.cells.is_empty() and stands.is_empty() and not sheet.visible: return
	wait -= dt
	left += dt
	if wait <= 0.0:
		_refresh()
		wait = 0.13
	if left >= 1.0 / 30.0:
		for w: Works in stands.values():
			if w.spin != 0.0:
				w.angle = fposmod(w.angle + w.spin * left, TAU)
				w.queue_redraw()
		left = 0.0
	if sheet.visible or not stands.is_empty():
		for k: String in MAPS:
			var chart: Variant = main.scenery.fine.get_shader_parameter(k)
			paint.set_shader_parameter(k, chart)
			if k.begins_with("fs_grove"): timber.set_shader_parameter(k, chart)

func _refresh() -> void:
	var half: Vector2 = main.get_viewport_rect().size / main.camera.zoom * 0.5
	var origin := RiverFlow.cell(main.camera.position - half) - Vector2i(3, 3)
	var size := Vector2i((half * 2.0 / Buildings.CELL).ceil()) + Vector2i(7, 7)
	if banks == null or banks.get_size() != size:
		banks = Image.create(size.x, size.y, false, Image.FORMAT_RGBAH)
		current = Image.create(size.x, size.y, false, Image.FORMAT_RGBAH)
		speeds = ImageTexture.create_from_image(current)
		sheet.texture = ImageTexture.create_from_image(banks)
		paint.set_shader_parameter("motion", speeds)
	# Transparent white would interpolate full flow into the outer shore.
	banks.fill(Color(0, 0, 0, 0))
	current.fill(Color(0, 0, 0, 0))
	var old := stands.duplicate()
	var touched := false
	for y in size.y:
		for x in size.x:
			var c := origin + Vector2i(x, y)
			if not flow.cells.has(c): continue
			var d: Dictionary = flow.cells[c]
			if d.kind in STRUCTURES:
				old.erase(c)
				_structure(c, d)
			if _tile(x, y, d): touched = true
	for c: Vector2i in old:
		stands[c].queue_free()
		stands.erase(c)
	sheet.visible = touched
	if touched:
		sheet.position = Vector2(origin) * Buildings.CELL
		speeds.update(current)
		(sheet.texture as ImageTexture).update(banks)

func _tile(x: int, y: int, d: Dictionary) -> bool:
	if d.sea: return false
	var depth: float = d.water
	var soil: float = d.silt
	var width := 1.0
	var cover := 1.0
	if d.kind == "":
		if d.natural:
			# Keep the natural shore right up to the inlet unless it has
			# receded, burst its banks or carried appreciable sediment.
			var normal := 1.65 if d.pool else 0.34 if d.marsh else 0.74
			cover = maxf(1.0 - smoothstep(0.08, normal * 0.62, depth), smoothstep(normal + 0.27, normal + 0.62, depth))
			cover = maxf(cover, smoothstep(0.04, 0.27, absf(soil)))
		elif depth < RiverFlow.WET and absf(soil) < 0.03: return false
		else: width = 0.73 + 0.27 * smoothstep(0.1, 0.6, depth)
	elif d.kind == "channel": width = 0.84
	elif d.kind == "ditch": width = 0.58
	width = clampf(width - soil * 0.40, 0.47, 1.0)
	var level := 0.0
	if depth >= RiverFlow.WET:
		level = minf(1.0, width + 0.04) * (0.85 + 0.15 * smoothstep(0.1, 0.75, depth))
	var speed: Vector2 = d.flow
	var fish := smoothstep(0.002, 0.15, d.shoal) if depth >= RiverFlow.WET else 0.0
	banks.set_pixel(x, y, Color(width, level, soil, cover))
	current.set_pixel(x, y, Color(speed.x, speed.y, depth, -1.0 if d.ice else fish))
	return cover > 0.0 or fish > 0.0

func _across(c: Vector2i, kind: String) -> bool:
	# The barrier spans the two banks even when a gate closes and flow stops.
	var along := Vector2.ZERO
	var wall := Vector2.ZERO
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var d: Dictionary = flow.cells.get(c + dir, {})
		if d.is_empty(): continue
		if kind in ["dam", "sluice"] and d.kind in ["dam", "sluice"]:
			wall += Vector2(dir.abs())
		if d.natural or d.kind != "" or d.water >= RiverFlow.WET:
			along += Vector2(dir.abs())
	if wall.x != wall.y: return wall.y > wall.x
	if along.x != along.y: return along.x > along.y
	var site: Dictionary = flow.cells.get(c, {})
	var velocity: Vector2 = site.get("course", Vector2.ZERO)
	if velocity.is_zero_approx(): velocity = site.get("flow", Vector2.ZERO)
	return absf(velocity.x) > absf(velocity.y)

func _structure(c: Vector2i, d: Dictionary) -> void:
	var n: Works = stands.get(c)
	if not n:
		n = Works.new()
		n.material = timber
		n.position = RiverFlow.center(c)
		main.entities.add_child(n)
		stands[c] = n
	n.update_site(d.kind, _across(c, d.kind), d.open, mini(3, floori(d.fish)), true)
	if d.kind == "waterwheel":
		var v: Vector2 = d.flow
		n.spin = flow.power(n.position) * (2.8 if v.x < 0 else -2.8)
	else: n.spin = 0.0


class Works extends Node2D:
	## A pitched log face, rope-bound gate, woven fish fence or undershot wheel.
	## Use the same silhouettes for the preview and the finished structure.
	const BARK := Color("402c22")
	const HEART := Color("93603c")
	const CUT := Color("dfa96c")
	const TWINE := Color("ddbf86")
	const SHADE := Color(0.05, 0.07, 0.09, 0.36)
	var kind := ""
	var across := false
	var lifted := false
	var catch_count := 0
	var preview := false
	var valid := false
	var angle := 0.0
	var spin := 0.0

	func update_site(tool: String, side: bool, opened: bool, fish: int, can_place: bool) -> void:
		if tool == kind and side == across and opened == lifted and fish == catch_count and valid == can_place: return
		kind = tool
		across = side
		lifted = opened
		catch_count = fish
		valid = can_place
		queue_redraw()

	func _draw() -> void:
		if preview:
			modulate = Color(0.86, 1.15, 0.92, 0.8) if valid else Color(1.4, 0.54, 0.44, 0.72)
			var rect := Rect2(-Buildings.CELL * 0.5, Buildings.CELL)
			draw_rect(rect, Color(0.91, 0.94, 0.76, 0.25))
			draw_rect(rect, TWINE, false, 1.2, true)
			if kind == "remove" or not valid:
				for s: int in [-1, 1]: draw_line(Vector2(-8, -8 * s), Vector2(8, 8 * s), TWINE, 2.0, true)
				return
			if kind in ["reservoir", "channel", "ditch"]:
				var width := 6.0 if kind == "ditch" else 13.0 if kind == "channel" else 19.0
				var r := Rect2(-width, -16, width * 2, 32)
				draw_rect(r, Color("577060"))
				draw_rect(r.grow(-2.5), Color("78cfd8"))
				return
		var side := Vector2(8, 20) if across else Vector2(26, 0)
		if kind != "waterwheel":
			draw_line(-side + Vector2(2, 2), side + Vector2(3, 3), SHADE, 11, true)
		match kind:
			"dam": _dam(side)
			"sluice": _gate(side)
			"weir": _weir(side)
			"waterwheel": _wheel()

	func _log(a: Vector2, b: Vector2, wide: float, tone := HEART) -> void:
		var n := (a - b).orthogonal().normalized()
		if n.y > 0.0 or (n.y == 0.0 and n.x > 0.0): n = -n
		draw_line(a, b, BARK, wide, true)
		draw_line(a, b, tone, wide * 0.69, true)
		var rim := n * wide * 0.23
		draw_line(a + rim, b + rim, CUT, wide * 0.16, true)

	func _post(foot: Vector2, high: float) -> void:
		var top := foot + Vector2.UP * high
		_log(foot, top, 4.5)
		draw_circle(top, 2.2, BARK)
		draw_circle(top, 1.55, CUT)
		for h: int in [3, 4, 7]:
			draw_line(top + Vector2(-2.4, h), top + Vector2(2.4, h + 0.52), TWINE, 0.69, true)

	func _dam(side: Vector2) -> void:
		for row in 4:
			var lift := Vector2.UP * (2.0 + row * 4.2)
			_log(lift - side, lift + side, 5.4, HEART.darkened(0.28 - row * 0.085))
		for i: int in [-1, 0, 1]: _post(side * (i * 0.84) + Vector2.DOWN, 20.0)
		# River stones pin the bottom log in place.
		for i in 9:
			var at := side * (i / 4.0 - 1.0) + Vector2(0, 2.0 + sin(i * 7.0))
			var s := 2.1 + 1.7 * absf(cos(i * 3.7))
			draw_circle(at, s, Color("50443a"))
			draw_circle(at + Vector2(-0.4, -1.0), s * 0.84, Color("908472"))
			draw_line(at + Vector2(-s * 0.51, -s * 0.68), at + Vector2(0, -s * 0.82), TWINE, 0.85)

	func _gate(side: Vector2) -> void:
		for s: int in [-1, 1]:
			for i in 3:
				var lift := Vector2.UP * (2 + i * 4)
				_log(lift + side * (s * 0.49), lift + side * s, 5.0)
		var lift := Vector2.UP * (12.0 if lifted else 0.0)
		for row in 4:
			var h := lift + Vector2.UP * (1.5 + row * 3.4)
			_log(h - side * 0.53, h + side * 0.53, 4.2, HEART.lightened(0.09))
		for s: int in [-1, 1]: _post(side * (s * 0.56), 30)
		var y := Vector2.UP * 26.0
		_log(y - side * 0.71, y + side * 0.71, 4)
		draw_line(y, lift + Vector2.UP * 9, TWINE, 1.2, true)
		draw_circle(y, 3.6, BARK)
		draw_circle(y, 2.3, CUT)
		_log(y, y + Vector2(4, -5), 1.5)

	func _weir(side: Vector2) -> void:
		var throat := Vector2(-12, 0) if across else Vector2(0, 9)
		for s: int in [-1, 1]:
			var begin := side * s
			for i in 10:
				var at := begin.lerp(throat, i * 0.10)
				_log(at, at + Vector2.UP * (7.5 + cos(i * 4.0)), 1.9)
			for i: int in [2, 4, 6]:
				draw_line(begin + Vector2.UP * i, throat + Vector2.UP * i, TWINE if i == 6 else HEART, 1.0, true)
			_post(begin, 12)
		_post(throat, 10)
		draw_circle(throat, 6, BARK)
		draw_arc(throat, 5.0, 0, TAU, 16, CUT, 1.4, true)
		for i in catch_count:
			var fish := throat + Vector2(-3, 1 + 2 * i)
			draw_line(fish, fish + Vector2(6, -3), Color("c8e4d8"), 1.6, true)

	func _wheel() -> void:
		var hub := Vector2(0, -15)
		var axle := Vector2(4, 3)
		draw_set_transform(Vector2(1, 1), 0.0, Vector2(1.0, 0.46))
		draw_circle(Vector2.ZERO, 21, Color(SHADE, 0.19))
		draw_circle(Vector2.ZERO, 17, Color(SHADE, 0.28))
		draw_set_transform(Vector2.ZERO)
		_log(Vector2(-19, -2), Vector2(15, -2), 4.8)
		_post(Vector2(-18, -2), 22)
		_log(Vector2(-18, -17), hub - axle, 4)
		for face: int in [-1, 1]:
			var centre := hub + axle * face
			for i in 12:
				var spoke := Vector2.from_angle(angle + TAU * i / 12.0) * Vector2(15.5, 15)
				var end := centre + spoke
				if face == -1:
					_log(end, end + axle * 2.0, 4.1, HEART.darkened(0.22))
				if i % 2 == 0: _log(centre, end, 2.8)
			draw_arc(centre, 14.5, 0, TAU, 28, BARK, 4.2, true)
			draw_arc(centre, 14.7, 0, TAU, 28, HEART, 2.6, true)
			draw_arc(centre, 15.6, 0, TAU, 28, CUT, 0.85, true)
		_log(Vector2(-11, 5), Vector2(19, 5), 4.3)
		for s: int in [-1, 1]:
			var foot := Vector2(4 + 12 * s, 5)
			_log(foot, hub + axle, 3)
			_post(foot, 5.0)
			if spin != 0.0:
				draw_arc(foot, 4.6, 0.36, 2.81, 10, Color(0.77, 0.95, 0.89, 0.48), 0.7, true)
		draw_circle(hub + axle, 3.8, BARK)
		draw_circle(hub + axle, 2.4, CUT)
		draw_circle(hub + axle, 1.2, HEART)
		if spin != 0.0:
			for i in 4:
				var age := fposmod(angle * signf(spin) + 0.23 * i, 1.0)
				var p := Vector2(-signf(spin) * (3 + age * 10.0), 3.0 - sin(PI * age) * (3 + i))
				draw_circle(p, 1.1 - age * 0.7, Color(0.9, 1.0, 0.97, 1.0 - age))
