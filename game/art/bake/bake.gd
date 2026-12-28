extends Node
## Makes the pictures in art/ from the sculptures.  godot --path game res://art/bake/bake.tscn -- all
## People and animals are 3D models instead: see model.gd

const CELL := 160
var view := SubViewport.new()
var rect := ColorRect.new()
var mat := ShaderMaterial.new()

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	mat.shader = load("res://art/bake/sculpt.gdshader")
	rect.material = mat
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(rect)
	add_child(view)
	var a := OS.get_cmdline_user_args()
	await call(a[0] if not a.is_empty() else "all")
	get_tree().quit()

func take(size: Vector2i, set_up: Dictionary) -> Image:
	view.size = size
	rect.size = size
	for k: String in set_up: mat.set_shader_parameter(k, set_up[k])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

func plain() -> Dictionary: return {"tool": 0, "only_tool": false, "fat": 0.0, "muscle": 0.0, "yaw": 0.0, "layer": 0, "lie": 0.0, "seed": 0.0}

func stones() -> void:
	for i in 4:
		for l in 3:
			var p := plain()
			p.merge({"kind": 3, "cell": 2.2 * (1.5 if l == 2 else 1.0), "foot": 0.66, "seed": i * 1.37 + 0.6, "layer": l}, true)
			var im := await take(Vector2i.ONE * (290 if l == 0 else 150), p)
			im.save_png("res://art/rock%d%s.png" % [i, ["", "_n", "_shadow"][l]])
	for l in 3:
		var p := plain()
		p.merge({"kind": 4, "cell": 1.6 * (1.3 if l == 2 else 1.0), "foot": 0.55, "layer": l}, true)
		var im := await take(Vector2i.ONE * (210 if l == 0 else 120), p)
		im.save_png("res://art/campfire%s.png" % ["", "_n", "_shadow"][l])
	print("stones")

func all() -> void:
	await soils()
	await plants()

# ------------------------------------------------------------ plants: thousands of small leaves, drawn from back to front
const ELEV := 0.87
const SUN := Vector3(-0.50, 0.98, 0.34)
var rng := RandomNumberGenerator.new()

class Strokes extends Node2D:
	var list: Array = []       # [from, to, width, colour] or [middle, 0, radius, colour]
	var scale_by := 1.0
	func _draw() -> void:
		for s: Array in list:
			if s[1] is Vector2: draw_line(s[0], s[1], s[3], s[2])
			else: draw_circle(s[0], s[2], s[3])

func flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z * sin(ELEV) - p.y * cos(ELEV))
func far(p: Vector3) -> float: return -p.y * sin(ELEV) - p.z * cos(ELEV)
func ground_of(p: Vector3) -> Vector2:
	var g := p - SUN * (p.y / SUN.y)
	return Vector2(g.x, g.z * sin(ELEV))

## leaves: {a, b (Vector3 ends), w (width), n (normal), c (colour), l (light 0..1)}; a and b equal means a ball
func plant(file: String, leaves: Array, size_m: Vector2, foot: float, per_m := 100.0) -> void:
	leaves.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return far(x.a) > far(y.a))
	var sun := SUN.normalized()
	for l in 3:
		var ss := 3.0 if l == 0 else 2.0 if l == 1 else 1.0
		var res := per_m * (1.0 if l == 0 else 0.5) * ss
		var size := Vector2i((size_m * (1.0 if l < 2 else 2.4) * res).ceil())
		var mid := Vector2(size.x * 0.5, size.y * foot)
		var art := Strokes.new()
		for f: Dictionary in leaves:
			var a: Vector2 = ground_of(f.a) if l == 2 else flat(f.a)
			var b: Vector2 = ground_of(f.b) if l == 2 else flat(f.b)
			var c := Color.BLACK
			if l == 0:
				var d: float = clampf(f.n.dot(sun) * 0.62 + 0.38, 0.0, 1.0)
				var k: float = f.l * (0.30 + 1.15 * d)
				c = Color(f.c.r * k * (0.92 + 0.12 * d), f.c.g * k, f.c.b * k * (1.12 - 0.22 * d))
			elif l == 1: c = Color(f.n.x * 0.5 + 0.5, (f.n.y * cos(ELEV) - f.n.z * sin(ELEV)) * 0.5 + 0.5, 0)
			var w: float = maxf(1.0, f.w * res)
			if f.a == f.b: art.list.append([mid + a * res, 0, w * 0.5, c])
			else: art.list.append([mid + a * res, mid + b * res, w, c])
		rect.hide()
		view.size = size
		view.add_child(art)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		art.queue_free()
		rect.show()
		shrink(im, int(ss) if l < 2 else 1, l == 2).save_png("res://art/" + file + ["", "_n", "_shadow"][l] + ".png")
	print(file, " ", leaves.size())

## Smaller, with clean edges; shadows are blurred as well
func shrink(im: Image, by: int, soft: bool) -> Image:
	if soft:
		var s := im.get_size()
		for y in s.y:
			for x in s.x: im.set_pixel(x, y, Color(0, 0, 0, im.get_pixel(x, y).a))
		im.resize(s.x / 3, s.y / 3, Image.INTERPOLATE_TRILINEAR)
		im.resize(s.x / 2, s.y / 2, Image.INTERPOLATE_CUBIC)
		return im
	var w := im.get_width() / by
	var h := im.get_height() / by
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := Vector3.ZERO
			var a := 0.0
			for v in by:
				for u in by:
					var p := im.get_pixel(x * by + u, y * by + v)
					if p.a > 0.5:
						c += Vector3(p.r, p.g, p.b)
						a += 1.0
			if a > 0.0: out.set_pixel(x, y, Color(c.x / a, c.y / a, c.z / a, a / (by * by)))
	return out

func leaf(a: Vector3, b: Vector3, w: float, n: Vector3, c: Color, l: float) -> Dictionary: return {"a": a, "b": b, "w": w, "n": n.normalized(), "c": c, "l": l}
func around() -> Vector3: return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()

func limb(list: Array, a: Vector3, b: Vector3, ra: float, rb: float, c: Color) -> void:
	var side := (b - a).cross(Vector3(0.1, 0.2, 1)).normalized()
	var out := side.cross((b - a).normalized()).normalized()
	if out.z < 0: out = -out
	for k in 11:      # strips across the visible half, each with its own light
		var t := (k - 5) / 5.0
		var n := (side * t + out * sqrt(maxf(0.0, 1.0 - t * t))).normalized()
		var dark := rng.randf_range(0.70, 1.10)
		for s in 24:
			dark = clampf(dark + rng.randf_range(-0.10, 0.10), 0.62, 1.12)
			var p := a.lerp(b, s / 24.0)
			var q := a.lerp(b, (s + 1.15) / 24.0)
			var r := lerpf(ra, rb, s / 24.0)
			list.append(leaf(p + n * r, q + n * r, maxf(0.02, r * 0.30), n, c, 0.95 * dark))

func conifer(s: int, bare: bool, snow := false) -> Array:
	rng.seed = 100 + s
	var list := []
	var tall := rng.randf_range(6.0, 7.2)
	var bark := Color(0.40, 0.30, 0.22)
	limb(list, Vector3.ZERO, Vector3(0, tall * 0.5, 0), 0.17, 0.10, bark)
	limb(list, Vector3(0, tall * 0.5, 0), Vector3(0, tall, 0), 0.10, 0.015, bark)
	for k in 5: limb(list, Vector3(0, 0.13, 0), Vector3(cos(k * 1.26 + s) * 0.34, -0.02, sin(k * 1.26 + s) * 0.34), 0.08, 0.02, bark)
	var y := 1.0
	while y < tall:
		var part := (y - 1.0) / (tall - 1.0)
		var reach := (1.72 * pow(1.0 - part, 0.82) + 0.05) * rng.randf_range(0.85, 1.1)
		var turn := rng.randf() * TAU
		var many := 9 if part < 0.7 else 6
		for b in many:
			if bare and rng.randf() < 0.45: continue
			var ang := turn + b * TAU / many + rng.randf_range(-0.2, 0.2)
			var way := Vector3(cos(ang), 0, sin(ang))
			var l := reach * rng.randf_range(0.72, 1.05)
			var root := Vector3(0, y, 0)
			var tip := root + way * l + Vector3(0, -0.26 * l + part * 0.3, 0)
			if bare:
				limb(list, root, tip * Vector3(0.8, 1, 0.8), 0.03, 0.008, bark.darkened(0.1))
				continue
			var side := way.cross(Vector3.UP)
			for k in int(34 + 58 * l):
				var t := pow(rng.randf(), 0.6)
				var p := root.lerp(tip, t) + Vector3(0, 0.10 * sin(t * PI) * l, 0)
				var spread := (1.0 - t * 0.7) * 0.26 * l + 0.05
				p += side * rng.randf_range(-spread, spread) + Vector3(0, rng.randf_range(-0.05, 0.03), 0)
				var d := (way * rng.randf_range(0.5, 1.0) + side * rng.randf_range(-0.8, 0.8) + Vector3(0, -0.35, 0)).normalized()
				var n := way * 0.75 + Vector3(0, 0.75, 0) + around() * 0.35
				var c := Color(0.24, 0.36, 0.17).lerp(Color(0.38, 0.48, 0.22), rng.randf() * t)
				if rng.randf() < 0.03: c = Color(0.45, 0.36, 0.20)
				if snow and rng.randf() < clampf(n.normalized().y * 1.5 - 0.42, 0.0, 0.85) * (0.35 + 0.65 * t): c = Color(0.80, 0.85, 0.93)
				list.append(leaf(p, p + d * rng.randf_range(0.07, 0.17), 0.017, n, c, (0.30 + 0.70 * t * t) * rng.randf_range(0.75, 1.15) * (0.75 + 0.3 * part)))
		y += 0.21 if part < 0.75 else 0.15
	return list

func broadleaf(s: int, bare: bool) -> Array:
	rng.seed = 300 + s
	var list := []
	var bark := Color(0.38, 0.32, 0.26)
	var top := Vector3(rng.randf_range(-0.2, 0.2), 2.3, 0)
	limb(list, Vector3.ZERO, top, 0.24, 0.15, bark)
	for k in 5: limb(list, Vector3(0, 0.16, 0), Vector3(cos(k * 1.26 + s) * 0.46, -0.02, sin(k * 1.26 + s) * 0.46), 0.11, 0.02, bark)
	var blobs := []
	for k in 17:
		var a := k * 2.399 + s
		var r := sqrt((k + 0.5) / 17.0) * 1.55
		var c := Vector3(cos(a) * r, 3.75 - r * r * 0.36 + rng.randf_range(-0.3, 0.4), sin(a) * r)
		blobs.append([c, rng.randf_range(0.62, 0.92) * (1.1 if k < 5 else 0.9)])
		limb(list, top.lerp(Vector3(0, 1.8, 0), rng.randf() * 0.5), c, 0.075, 0.02, bark)
		if bare:
			for t in 5: limb(list, c, c + around() * Vector3(0.6, 0.4, 0.6), 0.018, 0.006, bark)
	if bare: return list
	for b: Array in blobs:
		for k in 3600:
			var n := around()
			if n.y < -0.35: continue
			var p: Vector3 = b[0] + n * b[1] * rng.randf_range(0.80, 1.04) * Vector3(1, 0.78, 1)
			var hid := 0.0
			for o: Array in blobs:
				if o != b: hid += clampf(1.0 - ((p - o[0]) / Vector3(1, 0.78, 1)).length() / o[1], 0.0, 0.5)
			if hid > 0.75: continue
			var d := (around() + Vector3(0, -0.4, 0)).normalized()
			var c := Color(0.28, 0.40, 0.14).lerp(Color(0.46, 0.53, 0.20), rng.randf() * clampf(n.y + 0.4, 0.0, 1.0))
			list.append(leaf(p, p + d * rng.randf_range(0.035, 0.075), 0.040, n * 0.8 + Vector3(p.x, p.y - 3.2, p.z).normalized() * 0.4 + around() * 0.25, c, clampf(0.52 + 0.42 * n.y - hid * 0.9 + (p.y - 3.2) * 0.12, 0.16, 1.05) * rng.randf_range(0.72, 1.18)))
	return list

func bush(s: int, berries: int) -> Array:
	rng.seed = 500 + s
	var list := []
	var blobs := []
	for k in 8: blobs.append([Vector3(cos(k * 2.4 + s) * 0.34, rng.randf_range(0.30, 0.48), sin(k * 2.4 + s) * 0.30), rng.randf_range(0.26, 0.36)])
	blobs.append([Vector3(0, 0.55, 0), 0.36])
	for b: Array in blobs:
		for k in 820:
			var n := around()
			if n.y < -0.5: continue
			var p: Vector3 = b[0] + n * b[1] * rng.randf_range(0.75, 1.08)
			var hid := 0.0
			for o: Array in blobs:
				if o != b: hid += clampf(1.0 - (p - o[0]).length() / o[1], 0.0, 0.5)
			if hid > 0.4 or p.y < 0.02: continue
			var c := Color(0.22, 0.36, 0.13).lerp(Color(0.40, 0.50, 0.20), rng.randf())
			list.append(leaf(p, p + (around() + n * 0.7).normalized() * rng.randf_range(0.035, 0.075), 0.024, n + around() * 0.4, c, clampf(0.45 + 0.5 * n.y - hid + p.y * 0.35, 0.16, 1.1) * rng.randf_range(0.7, 1.2)))
	rng.seed = 900 + s
	for k in berries * 13:
		var b: Array = blobs[rng.randi() % blobs.size()]
		var n := (around() + Vector3(0, 0.5, 0.75)).normalized()
		var p: Vector3 = b[0] + n * b[1] * 1.07
		list.append(leaf(p, p, 0.066, n, Color(0.60, 0.07, 0.10), 1.0))
		var q := p + Vector3(-0.012, 0.018, 0.02)
		list.append(leaf(q, q, 0.022, Vector3(-0.4, 1, 0.4), Color(1.0, 0.62, 0.58), 1.0))
	return list

func grass(s: int, cut: bool, green: bool) -> Array:
	rng.seed = 700 + s
	var list := []
	for k in 330 if not green else 100:
		var a := rng.randf() * TAU
		var way := Vector3(cos(a), 0, sin(a))
		var root := way * rng.randf() * 0.12
		var tall := rng.randf_range(0.45, 0.95) * (0.22 if cut else 0.42 if green else 1.0)
		var lean := rng.randf_range(0.1, 0.62) * tall
		var c := Color(0.62, 0.55, 0.28).lerp(Color(0.46, 0.50, 0.22), rng.randf()) if not green else Color(0.30, 0.42, 0.15).lerp(Color(0.46, 0.52, 0.22), rng.randf())
		var was := root
		for t in range(1, 6):
			var f := t / 5.0
			var p := root + way * lean * f * f + Vector3(0, tall * (f - 0.30 * f * f), 0)
			list.append(leaf(was, p, 0.016 * (1.12 - f), way * 0.4 + Vector3(0, 0.8, 0.3), c, 0.42 + 0.62 * f))
			was = p
	return list

func fern(s: int) -> Array:
	rng.seed = 800 + s
	var list := []
	for k in 9:
		var a := k * TAU / 9.0 + rng.randf_range(-0.25, 0.25)
		var way := Vector3(cos(a), 0, sin(a))
		var side := way.cross(Vector3.UP)
		var l := rng.randf_range(0.5, 0.78)
		var c := Color(0.24, 0.40, 0.13).lerp(Color(0.38, 0.50, 0.18), rng.randf())
		for t in 38:
			var f := t / 38.0
			var p := way * l * f + Vector3(0, 0.42 * sin(f * 2.3) * l, 0)
			var w := 0.17 * l * sin(minf(1.0, f * 1.25 + 0.16) * PI * 0.92) + 0.01
			for sd: float in [-1.0, 1.0]:
				list.append(leaf(p, p + side * sd * w + way * w * 0.45 + Vector3(0, -w * 0.25, 0), 0.018, Vector3(0, 1, 0) + way * 0.4 + side * sd * 0.35, c, (0.5 + 0.55 * f) * rng.randf_range(0.8, 1.12)))
	return list

## One long leaf of a tree fern, cycad or fern: leaflets on both sides of an arching stalk
func frond(list: Array, root: Vector3, way: Vector3, l: float, rise: float, droop: float, wide: float, many: int, fine: bool, c: Color) -> void:
	var side := way.cross(Vector3.UP).normalized()
	var was := root
	for t in range(1, many + 1):
		var f := t / float(many)
		var p := root + way * l * (f - 0.12 * f * f) + Vector3(0, rise * f - droop * f * f, 0)
		var on := (p - was).normalized()
		list.append(leaf(was, p, 0.020 * (1.15 - f), Vector3.UP + way * 0.2, Color(0.34, 0.34, 0.15), 0.65))
		var w := wide * sin(minf(1.0, f * 1.02 + 0.14) * PI * 0.90) + 0.015
		var n := on.cross(side) * (1.0 if on.cross(side).y > 0.0 else -1.0)
		for sd: float in [-1.0, 1.0]:
			var d := (side * sd + on * 0.42 + Vector3(0, -0.22, 0)).normalized()
			var light := (0.42 + 0.55 * f) * rng.randf_range(0.80, 1.14)
			if not fine: list.append(leaf(p, p + d * w, 0.017, n + side * sd * 0.35, c, light))
			else:
				list.append(leaf(p, p + d * w, 0.012, n + side * sd * 0.3, c.darkened(0.12), light))
				for k in 7:
					var u := (k + 0.6) / 7.0
					var o := p + d * w * u
					for s2: float in [-1.0, 1.0]: list.append(leaf(o, o + (on * s2 + d * 0.5).normalized() * 0.050 * (1.15 - u), 0.017, n + side * sd * 0.3 + around() * 0.2, c, light * rng.randf_range(0.85, 1.12)))
		was = p

func tree_fern(s: int, bare: bool) -> Array:
	rng.seed = 1100 + s
	var list := []
	var bark := Color(0.27, 0.20, 0.14)
	var top := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(2.5, 3.0), 0)
	limb(list, Vector3.ZERO, top, 0.19, 0.12, bark)
	for k in 520:      # shaggy with old leaf bases
		var f := rng.randf()
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a))
		var p := Vector3.ZERO.lerp(top, f) + o * lerpf(0.19, 0.12, f)
		list.append(leaf(p, p + o * 0.04 + Vector3(0, rng.randf_range(-0.13, 0.03), 0), 0.018, o + Vector3(0, 0.3, 0), bark.lightened(rng.randf() * 0.15), rng.randf_range(0.5, 1.1)))
	if bare: return list
	for ring in 3:
		var many: int = [9, 8, 5][ring]
		for k in many:
			var a := k * TAU / many + ring * 0.4 + rng.randf_range(-0.15, 0.15)
			var c := Color(0.21, 0.35, 0.12).lerp(Color(0.40, 0.50, 0.19), rng.randf() * 0.6 + ring * 0.2)
			if ring == 0 and k % 5 == s % 5: c = Color(0.42, 0.33, 0.17)      # an old brown one
			frond(list, top, Vector3(cos(a), 0, sin(a)), [2.0, 1.75, 1.0][ring] * rng.randf_range(0.9, 1.08), [0.55, 1.15, 1.1][ring], [1.25, 1.25, 0.6][ring], [0.36, 0.33, 0.18][ring], 34, true, c)
	return list

func cycad(s: int) -> Array:
	rng.seed = 1200 + s
	var list := []
	limb(list, Vector3.ZERO, Vector3(0, 0.22, 0), 0.12, 0.10, Color(0.30, 0.23, 0.16))
	for ring in 3:
		for k in 9 - ring * 2:
			var a: float = k * TAU / (9 - ring * 2) + ring * 0.35 + rng.randf_range(-0.12, 0.12)
			var c := Color(0.22, 0.37, 0.16).lerp(Color(0.38, 0.49, 0.21), rng.randf() * 0.6 + ring * 0.2)
			frond(list, Vector3(0, 0.22, 0), Vector3(cos(a), 0, sin(a)), [0.84, 0.70, 0.42][ring], [0.16, 0.44, 0.55][ring], [0.34, 0.42, 0.25][ring], 0.13, 30, false, c)
	list.append(leaf(Vector3(0, 0.32, 0.02), Vector3(0, 0.32, 0.02), 0.085, Vector3(0, 0.7, 0.7), Color(0.38, 0.30, 0.15), 0.75))      # its cone
	return list

func horsetail(s: int) -> Array:
	rng.seed = 1300 + s
	var list := []
	for k in 13:
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 0.34
		var tall := rng.randf_range(0.55, 1.05)
		var lean := o * 0.25
		var c := Color(0.33, 0.47, 0.20).lerp(Color(0.50, 0.57, 0.26), rng.randf())
		var rings := int(tall / 0.055)
		for t in rings:
			var f := t / float(rings)
			var p := o + lean * f + Vector3(0, tall * f, 0)
			list.append(leaf(p, p + Vector3(0, 0.058, 0), 0.020 * (1.1 - 0.6 * f), Vector3(0, 0.3, 1), c.darkened(0.1 if t % 2 == 0 else 0.35), 0.55 + 0.45 * f))
			if f < 0.12: continue
			for b in 11:
				var g := b * TAU / 11.0 + t
				var w := Vector3(cos(g), 0.75, sin(g)).normalized()
				list.append(leaf(p, p + w * 0.17 * (1.05 - f), 0.009, Vector3(cos(g), 0.8, sin(g)), c, (0.45 + 0.5 * f) * rng.randf_range(0.8, 1.15)))
	return list

## A monkey puzzle: a tall bare trunk under a wide crown of scaly ropes
func araucaria(s: int) -> Array:
	rng.seed = 1400 + s
	var list := []
	var tall := 6.6
	var bark := Color(0.36, 0.29, 0.23)
	limb(list, Vector3.ZERO, Vector3(0, tall * 0.55, 0), 0.21, 0.14, bark)
	limb(list, Vector3(0, tall * 0.55, 0), Vector3(0, tall, 0), 0.14, 0.03, bark)
	for k in 5: limb(list, Vector3(0, 0.15, 0), Vector3(cos(k * 1.26 + s) * 0.40, -0.02, sin(k * 1.26 + s) * 0.40), 0.10, 0.02, bark)
	for k in 420:      # the top of the trunk is covered as well
		var p := Vector3(0, rng.randf_range(4.6, tall + 0.12), 0) + around() * Vector3(0.13, 0.05, 0.13)
		var n := (around() + Vector3(0, 0.6, 0.3)).normalized()
		list.append(leaf(p, p + n * 0.09, 0.024, n, Color(0.26, 0.38, 0.18).lerp(Color(0.46, 0.54, 0.26), rng.randf()), clampf(0.6 + 0.4 * n.y, 0.2, 1.0) * rng.randf_range(0.8, 1.15)))
	for ring in 9:
		var f := ring / 8.0
		var y := lerpf(3.1, tall, f)
		var reach := lerpf(1.85, 0.55, pow(f, 1.6)) * rng.randf_range(0.9, 1.05)
		var many := 8 if ring < 7 else 6
		for b in many:
			var a := b * TAU / many + ring * 0.7 + rng.randf_range(-0.2, 0.2)
			var way := Vector3(cos(a), 0, sin(a))
			var l := reach * rng.randf_range(0.82, 1.08)
			var root := Vector3(0, y, 0)
			limb(list, root, root + way * l * 0.5 + Vector3(0, -0.10 * l, 0), 0.030, 0.018, bark.darkened(0.2))
			var twigs := [[way, 0.12, 1.0]]
			for t in 6: twigs.append([(way + way.cross(Vector3.UP) * (0.75 if t % 2 == 0 else -0.75)).normalized(), 0.35 + t * 0.09, 0.42 * (1.1 - t * 0.09)])
			for w: Array in twigs:
				var from: Vector3 = root + way * l * w[1] + Vector3(0, -0.20 * l * w[1], 0)
				var len: float = l * ((1.0 - w[1]) if w[2] == 1.0 else w[2])
				for k in int(150 * len):
					var t := rng.randf()
					var p: Vector3 = from + w[0] * len * t + Vector3(0, 0.30 * len * t * t, 0)
					var n := (around() + Vector3(0, 0.35, 0)).normalized()
					p += n * 0.075 * (1.05 - t * 0.4)
					var c := Color(0.23, 0.36, 0.17).lerp(Color(0.44, 0.52, 0.25), rng.randf() * (0.4 + 0.6 * t))
					list.append(leaf(p, p + (w[0] * 0.9 + n * 0.8).normalized() * 0.072, 0.024, n, c, clampf(0.50 + 0.45 * n.y, 0.15, 1.0) * rng.randf_range(0.75, 1.15) * (0.70 + 0.35 * f)))
	return list

func plants() -> void:
	await conifers()
	await leafies()
	await small()

func conifers() -> void:
	await plant("conifer2", araucaria(2), Vector2(4.4, 6.6), 0.86)
	for s in 3:
		if s < 2: await plant("conifer%d" % s, conifer(s, false), Vector2(4.4, 6.6), 0.86)
		await plant("conifer_snow%d" % s, conifer(s, false, true), Vector2(4.4, 6.6), 0.86)
	await plant("conifer_bare", conifer(1, true), Vector2(4.4, 6.6), 0.86)

func leafies() -> void:
	await plant("leafy0", tree_fern(0, false), Vector2(5.2, 5.2), 0.78)
	await plant("leafy1", broadleaf(1, false), Vector2(5.2, 5.2), 0.78)
	await plant("leafy2", tree_fern(2, false), Vector2(5.2, 5.2), 0.78)
	await plant("leafy_stem", tree_fern(0, true), Vector2(5.2, 5.2), 0.78)
	await plant("leafy_bare", broadleaf(1, true), Vector2(5.2, 5.2), 0.78)

func small() -> void:
	for s in 2:
		for b in 4: await plant("bush%d_%d" % [s, b], bush(s, b), Vector2(1.9, 1.7), 0.72)
	for s in 3:
		await plant("tuft%d" % s, grass(s, false, false), Vector2(1.7, 1.6), 0.70)
		await plant("fern%d" % s, [fern(0), cycad(1), horsetail(2)][s], Vector2(1.9, 1.7), 0.60)
		await plant("blades%d" % s, grass(s + 10, false, true), Vector2(1.0, 0.9), 0.66)
	await plant("tuft_cut", grass(1, true, false), Vector2(1.7, 1.6), 0.70)
	await stones()

## Ground seen from above, made so that the edges meet
func soils() -> void:
	const S := 2048
	for kind: String in ["grass", "litter", "sand"]:
		rng.seed = 40 + kind.length()
		var art := Strokes.new()
		var spots: Array[Vector3] = []
		for k in 60: spots.append(Vector3(rng.randf() * S, rng.randf() * S, rng.randf_range(-1, 1)))
		var many: int = {"grass": 260000, "litter": 120000, "sand": 230000}[kind]
		for k in many:
			var p := Vector2(rng.randf(), rng.randf()) * S
			var v := 0.0                      # lighter and darker patches
			for q in spots:
				var d := Vector2(absf(p.x - q.x), absf(p.y - q.y))
				d = Vector2(minf(d.x, S - d.x), minf(d.y, S - d.y))
				if d.length() < 300.0: v += q.z * (1.0 - d.length() / 300.0)
			v = clampf(v, -1.0, 1.0)
			var up := float(k) / many             # later strokes lie on top and catch more light
			var to := Vector2.ZERO
			var w := 1.5
			var c: Color
			if kind == "grass":
				to = Vector2(rng.randf_range(-16, 16), -rng.randf_range(8, 30))
				c = Color(0.235, 0.29, 0.125).lerp(Color(0.45, 0.48, 0.21), up * rng.randf_range(0.35, 1.0) + v * 0.13)
				if rng.randf() < 0.07: c = Color(0.52, 0.47, 0.27).lerp(c, 0.4)
				w = rng.randf_range(1.6, 3.4)
			elif kind == "litter":
				var a := rng.randf() * TAU
				to = Vector2(cos(a), sin(a) * 0.76) * rng.randf_range(6, 25)
				c = [Color(0.25, 0.19, 0.12), Color(0.33, 0.25, 0.15), Color(0.21, 0.23, 0.11), Color(0.29, 0.31, 0.15), Color(0.40, 0.29, 0.16)][rng.randi() % 5]
				c = c.darkened(0.55 * (1.0 - up)).lightened(maxf(0.0, v) * 0.06)
				w = rng.randf_range(1.6, 7.5)
			else:
				c = Color(0.71, 0.61, 0.44).lerp(Color(0.80, 0.71, 0.54), rng.randf() + v * 0.3)
				if rng.randf() < 0.10: c = Color(0.52, 0.44, 0.33)
				if rng.randf() < 0.012: c = Color(0.88, 0.85, 0.78)
				to = Vector2(rng.randf_range(-2, 2), rng.randf_range(-1, 1))
				w = rng.randf_range(1.5, 4.5)
			for ox: float in [-S, 0, S]:
				for oy: float in [-S, 0, S]:
					var o := p + Vector2(ox, oy)
					if o.x > -34 and o.x < S + 34 and o.y > -34 and o.y < S + 34: art.list.append([o, o + to, w, c])
		rect.hide()
		view.size = Vector2i(S, S)
		var back := ColorRect.new()
		back.size = Vector2(S, S)
		back.color = {"grass": Color(0.20, 0.23, 0.11), "litter": Color(0.16, 0.12, 0.075), "sand": Color(0.75, 0.66, 0.49)}[kind]
		view.add_child(back)
		view.add_child(art)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
		im.save_png("res://art/ground_%s.png" % kind)
		back.queue_free()
		art.queue_free()
		rect.show()
	rock()

## Weathered rock, lit from the upper left like everything else, and the noise the shaders use
func rock() -> void:
	const S := 1024
	var layers := []
	for k: Array in [[0.004, 5, FastNoiseLite.FRACTAL_RIDGED, FastNoiseLite.TYPE_SIMPLEX_SMOOTH], [0.011, 6, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.TYPE_SIMPLEX_SMOOTH], [0.007, 2, FastNoiseLite.FRACTAL_NONE, FastNoiseLite.TYPE_CELLULAR]]:
		var n := FastNoiseLite.new()
		n.seed = 11
		n.noise_type = k[3]
		n.frequency = k[0]
		n.fractal_octaves = k[1]
		n.fractal_type = k[2]
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = 40.0
		n.domain_warp_frequency = 0.008
		if k[3] == FastNoiseLite.TYPE_CELLULAR: n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		var im := n.get_seamless_image(S, S)
		im.convert(Image.FORMAT_L8)
		layers.append(im.get_data())
	var h := PackedFloat32Array()
	h.resize(S * S)
	for i in S * S: h[i] = layers[0][i] / 255.0 * 0.45 + layers[1][i] / 255.0 * 0.75 + smoothstep(0.0, 0.10, layers[2][i] / 255.0) * 0.16
	var out := PackedByteArray()
	out.resize(S * S * 3)
	for y in S:
		for x in S:
			var i := y * S + x
			var dx := h[y * S + (x + 1) % S] - h[y * S + (x + S - 1) % S]
			var dy := h[((y + 1) % S) * S + x] - h[((y + S - 1) % S) * S + x]
			var lit := clampf(0.80 - (dx * -0.55 + dy * -0.50) * -9.0, 0.25, 1.45)
			var c := Color(0.37, 0.355, 0.33).lerp(Color(0.52, 0.50, 0.465), clampf(h[i] * 1.4 - 0.45, 0.0, 1.0)) * lit
			out[i * 3] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			out[i * 3 + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			out[i * 3 + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
	Image.create_from_data(S, S, false, Image.FORMAT_RGB8, out).save_png("res://art/ground_rock.png")
	var n := FastNoiseLite.new()
	n.frequency = 0.01
	n.fractal_octaves = 7
	n.get_seamless_image(512, 512).save_png("res://art/noise.png")

## Everything made so far, side by side
func show_all() -> void:
	var out := Image.create(1500, 1000, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.30, 0.35, 0.18))
	var x := 0
	var y := 0
	var tall := 0
	for n: String in ["conifer0", "conifer1", "leafy0", "leafy2", "conifer_bare", "leafy_bare", "bush0_3", "bush1_1", "bush0_0", "tuft0", "tuft_cut", "fern0", "fern1", "blades0", "rock0", "rock1", "rock2", "rock3", "campfire"]:
		var im := Image.load_from_file("res://art/%s.png" % n)
		var sh := Image.load_from_file("res://art/%s_shadow.png" % n)
		if x + im.get_width() > 1500:
			x = 0
			y += tall
			tall = 0
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
		x += im.get_width()
		tall = maxi(tall, im.get_height())
	out.save_png("user://plants.png")
