extends Node
## Makes the pictures in art/ from the sculptures.  godot --path game res://art/bake/bake.tscn -- try   (or: all)

const CELL := 160
const DIRS := 8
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
	await call(a[0] if not a.is_empty() else "try")
	get_tree().quit()

func take(size: Vector2i, set_up: Dictionary) -> Image:
	view.size = size
	rect.size = size
	for k: String in set_up: mat.set_shader_parameter(k, set_up[k])
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

func two(root: Vector3, end: Vector3, a: float, b: float, bend: Vector3) -> Vector3:      # knee or elbow between two points
	var d := end - root
	var l := clampf(d.length(), 0.01, a + b - 0.001)
	var x := (a * a - b * b + l * l) / (2.0 * l)
	var h := sqrt(maxf(0.0, a * a - x * x))
	var n := d.normalized()
	return root + n * x + (bend - n * bend.dot(n)).normalized() * h

## Frames: 0 standing, 1-8 walking, 9-11 hitting, 12 lying dead
func person(f: int) -> Dictionary:
	var w := (f - 1) / 8.0 * TAU if f >= 1 and f <= 8 else 0.0
	var go := 1.0 if f >= 1 and f <= 8 else 0.0
	var hit := f - 9 if f >= 9 and f <= 11 else -1
	var bob := absf(cos(w)) * 0.035 * go
	var pel := Vector3(0, 0.90 - bob * 0.6, 0)
	var ch := Vector3(0, 1.31 - bob * 0.6, 0.03 + 0.05 * go)
	if hit >= 0: ch += [Vector3(0, 0, -0.05), Vector3(0, -0.03, 0.10), Vector3(0, -0.05, 0.13)][hit]
	var hd := ch + Vector3(0, 0.27, 0.03)
	var feet := []
	for s: float in [0.0, PI]:
		var t := w + s
		feet.append(Vector3(-0.095 if s == 0.0 else 0.095, 0.07 + maxf(0.0, cos(t)) * 0.15 * go, sin(t) * 0.31 * go))
	if hit >= 0:
		feet[0].z = 0.2
		feet[1].z = -0.16
	var hl := Vector3(-0.29, 0.90 + 0.05 * go, 0.10 + sin(w + PI) * 0.22 * go)
	var hr := Vector3(0.28, 0.98, 0.20 + sin(w) * 0.09 * go)
	var td := Vector3(0.12, 0.75, 0.62)
	if hit == 0:
		hr = Vector3(0.30, 1.58, -0.02)
		td = Vector3(0.0, 0.85, -0.5)
	elif hit == 1:
		hr = Vector3(0.18, 1.36, 0.42)
		td = Vector3(-0.1, 0.25, 0.95)
	elif hit == 2:
		hr = Vector3(0.05, 1.00, 0.42)
		td = Vector3(-0.25, -0.42, 0.85)
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	j[0] = pel; j[1] = ch; j[2] = hd
	j[4] = hl; j[3] = two(ch + Vector3(-0.19, 0.05, 0), hl, 0.27, 0.25, Vector3(-0.5, -0.2, -1))
	j[6] = hr; j[5] = two(ch + Vector3(0.19, 0.05, 0), hr, 0.27, 0.25, Vector3(0.6, -0.4, -1))
	j[8] = feet[0]; j[7] = two(pel + Vector3(-0.09, -0.02, 0), feet[0], 0.42, 0.42, Vector3(0, 0, 1))
	j[10] = feet[1]; j[9] = two(pel + Vector3(0.09, -0.02, 0), feet[1], 0.42, 0.42, Vector3(0, 0, 1))
	j[11] = td.normalized()
	return {"kind": 0, "j": PackedVector3Array(j), "cell": 2.9, "foot": 0.76, "lie": 0.16 if f == 12 else 0.0}

func fernback(f: int) -> Dictionary:
	var w := (f - 1) / 8.0 * TAU if f >= 1 and f <= 8 else 0.0
	var go := 1.0 if f >= 1 and f <= 8 else 0.0
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	j[0] = Vector3(sin(w) * 0.02, 0.60 + absf(sin(w)) * 0.02, 0)
	j[1] = Vector3(sin(w) * 0.03, 0.52 if go > 0.0 else 0.30, 1.0 if go > 0.0 else 0.95)
	j[7] = Vector3(-sin(w) * 0.08, 0.50, -1.02)
	j[2] = Vector3(sin(w + 0.8) * 0.18 + 0.06, 0.36, -1.52)
	var n := 3
	for q: Array in [[-0.27, 0.43, 0.0], [0.27, 0.43, PI], [-0.27, -0.44, PI * 1.1], [0.27, -0.44, PI * 0.1]]:
		var t: float = w + q[2]
		j[n] = Vector3(q[0], 0.05 + maxf(0.0, cos(t)) * 0.11 * go, q[1] + sin(t) * 0.17 * go)
		n += 1
	return {"kind": 1, "j": PackedVector3Array(j), "cell": 3.9, "foot": 0.62, "lie": 0.30 if f == 12 else 0.0}

func duskrunner(f: int) -> Dictionary:
	var w := (f - 1) / 8.0 * TAU if f >= 1 and f <= 8 else 0.0
	var go := 1.0 if f >= 1 and f <= 8 else 0.0
	var bite: float = [0.0, 1.0, 0.4][f - 9] if f >= 9 and f <= 11 else 0.0
	var j := []
	j.resize(14)
	j.fill(Vector3.ZERO)
	var b := Vector3(0, 0.84 - absf(cos(w)) * 0.04 * go, 0)
	j[0] = b
	j[1] = b + Vector3(sin(w) * 0.02, 0.27 - bite * 0.12, 0.52 + bite * 0.12 + go * 0.05)
	j[2] = b + Vector3(sin(w) * 0.03, 0.47 - bite * 0.30 - go * 0.08, 0.66 + bite * 0.22 + go * 0.08)
	j[3] = b + Vector3(-sin(w) * 0.06, 0.05, -0.82)
	j[4] = b + Vector3(-sin(w - 0.7) * 0.17, 0.10, -1.52)
	for s in 2:
		var t := w + s * PI
		var sx := -0.15 if s == 0 else 0.15
		var ft := Vector3(sx, 0.035 + maxf(0.0, cos(t)) * 0.20 * go, 0.04 + sin(t) * 0.36 * go + (0.12 if s == 0 and go == 0.0 else 0.0))
		var an := ft + Vector3(0, 0.23, -0.13 - maxf(0.0, cos(t)) * 0.08 * go)
		j[5 + s * 3] = two(b + Vector3(sx * 0.87, -0.02, -0.12), an, 0.36, 0.36, Vector3(0, 0, 1))
		j[6 + s * 3] = an
		j[7 + s * 3] = ft
	j[11] = Vector3([0.10, 0.62, 0.15][f - 9] if f >= 9 and f <= 11 else 0.06, 0, 0)
	return {"kind": 2, "j": PackedVector3Array(j), "cell": 3.7, "foot": 0.66, "lie": 0.26 if f == 12 else 0.0}

func plain() -> Dictionary: return {"tool": 0, "only_tool": false, "fat": 0.0, "muscle": 0.0, "yaw": 0.0, "layer": 0, "lie": 0.0, "seed": 0.0}

const FRAMES := 13
const BUILDS := {"lean": [0.0, -0.55], "fit": [0.0, 0.0], "strong": [0.1, 0.95], "heavy": [1.15, 0.15]}

## One sheet: a row for every direction (0 is right, then clockwise), a column for every frame
func sheet(file: String, pose: Callable, more: Dictionary, size: int, layer: int, wide := 1.0) -> void:
	var out := Image.create(size * FRAMES, size * DIRS, false, Image.FORMAT_RGBA8)
	for d in DIRS:
		for f in FRAMES:
			var p := plain()
			p.merge(pose.call(f), true)
			p.merge(more, true)
			p.yaw = d * PI / 4.0 - PI / 2.0
			p.layer = layer
			p.cell *= wide
			var im := await take(Vector2i(size, size), p)
			im.convert(Image.FORMAT_RGBA8)
			out.blit_rect(im, Rect2i(0, 0, size, size), Vector2i(f * size, d * size))
	out.save_png("res://art/" + file + ".png")
	print(file)

func people() -> void:
	# where the flame of a torch goes, for every direction and frame, in metres on the screen
	var tips := []
	for d in DIRS:
		var row := []
		for f in FRAMES:
			var j: PackedVector3Array = person(f).j
			var p := j[6] + j[11] * 0.42
			var a := d * PI / 4.0 - PI / 2.0
			var at := flat(Vector3(cos(a) * p.x - sin(a) * p.z, p.y, sin(a) * p.x + cos(a) * p.z))
			row.append([snappedf(at.x, 0.001), snappedf(at.y, 0.001)])
		tips.append(row)
	FileAccess.open("res://art/torch_tips.json", FileAccess.WRITE).store_string(JSON.stringify(tips))
	for b: String in BUILDS:
		var m := {"fat": BUILDS[b][0], "muscle": BUILDS[b][1]}
		await sheet("person_" + b, person, m, 160, 0)
		await sheet("person_" + b + "_n", person, m, 80, 1)
	await sheet("person_shadow", person, {}, 96, 2, 1.7)
	for t in 3:
		var m := {"tool": t + 1, "only_tool": true}
		await sheet("tool_" + ["axe", "spear", "torch"][t], person, m, 160, 0)
		await sheet("tool_" + ["axe", "spear", "torch"][t] + "_n", person, m, 80, 1)

func beasts() -> void:
	for k: Array in [["fernback", fernback], ["duskrunner", duskrunner]]:
		await sheet(k[0], k[1], {}, 208, 0)
		await sheet(k[0] + "_n", k[1], {}, 104, 1)
		await sheet(k[0] + "_shadow", k[1], {}, 96, 2, 1.6)

func stones() -> void:
	for i in 4:
		for l in 3:
			var p := plain()
			p.merge({"kind": 3, "cell": 2.2 * (1.5 if l == 2 else 1.0), "foot": 0.66, "seed": i * 1.37 + 0.6, "layer": l}, true)
			var im := await take(Vector2i.ONE * (150 if l == 0 else 110), p)
			im.save_png("res://art/rock%d%s.png" % [i, ["", "_n", "_shadow"][l]])
	for l in 3:
		var p := plain()
		p.merge({"kind": 4, "cell": 1.6 * (1.3 if l == 2 else 1.0), "foot": 0.55, "layer": l}, true)
		var im := await take(Vector2i.ONE * 120, p)
		im.save_png("res://art/campfire%s.png" % ["", "_n", "_shadow"][l])
	print("stones")

func all() -> void:
	await soils()
	await plants()
	await stones()
	await beasts()
	await people()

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
func plant(file: String, leaves: Array, size_m: Vector2, foot: float, per_m := 55.0) -> void:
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
		for s in 9:
			var p := a.lerp(b, s / 9.0)
			var q := a.lerp(b, (s + 1.08) / 9.0)
			var r := lerpf(ra, rb, s / 9.0)
			list.append(leaf(p + n * r, q + n * r, maxf(0.02, r * 0.30), n, c, 0.95 * rng.randf_range(0.62, 1.12)))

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
			for k in int(16 + 26 * l):
				var t := pow(rng.randf(), 0.6)
				var p := root.lerp(tip, t) + Vector3(0, 0.10 * sin(t * PI) * l, 0)
				var spread := (1.0 - t * 0.7) * 0.26 * l + 0.05
				p += side * rng.randf_range(-spread, spread) + Vector3(0, rng.randf_range(-0.05, 0.03), 0)
				var d := (way * rng.randf_range(0.5, 1.0) + side * rng.randf_range(-0.8, 0.8) + Vector3(0, -0.35, 0)).normalized()
				var n := way * 0.75 + Vector3(0, 0.75, 0) + around() * 0.35
				var c := Color(0.24, 0.36, 0.17).lerp(Color(0.38, 0.48, 0.22), rng.randf() * t)
				if rng.randf() < 0.03: c = Color(0.45, 0.36, 0.20)
				if snow and rng.randf() < clampf(n.normalized().y * 1.5 - 0.42, 0.0, 0.85) * (0.35 + 0.65 * t): c = Color(0.80, 0.85, 0.93)
				list.append(leaf(p, p + d * rng.randf_range(0.09, 0.19), 0.028, n, c, (0.30 + 0.70 * t * t) * rng.randf_range(0.75, 1.15) * (0.75 + 0.3 * part)))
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
		for k in 1500:
			var n := around()
			if n.y < -0.35: continue
			var p: Vector3 = b[0] + n * b[1] * rng.randf_range(0.80, 1.04) * Vector3(1, 0.78, 1)
			var hid := 0.0
			for o: Array in blobs:
				if o != b: hid += clampf(1.0 - ((p - o[0]) / Vector3(1, 0.78, 1)).length() / o[1], 0.0, 0.5)
			if hid > 0.75: continue
			var d := (around() + Vector3(0, -0.4, 0)).normalized()
			var c := Color(0.28, 0.40, 0.14).lerp(Color(0.46, 0.53, 0.20), rng.randf() * clampf(n.y + 0.4, 0.0, 1.0))
			list.append(leaf(p, p + d * rng.randf_range(0.05, 0.10), 0.062, n * 0.8 + Vector3(p.x, p.y - 3.2, p.z).normalized() * 0.4 + around() * 0.25, c, clampf(0.52 + 0.42 * n.y - hid * 0.9 + (p.y - 3.2) * 0.12, 0.16, 1.05) * rng.randf_range(0.72, 1.18)))
	return list

func bush(s: int, berries: int) -> Array:
	rng.seed = 500 + s
	var list := []
	var blobs := []
	for k in 8: blobs.append([Vector3(cos(k * 2.4 + s) * 0.34, rng.randf_range(0.30, 0.48), sin(k * 2.4 + s) * 0.30), rng.randf_range(0.26, 0.36)])
	blobs.append([Vector3(0, 0.55, 0), 0.36])
	for b: Array in blobs:
		for k in 330:
			var n := around()
			if n.y < -0.5: continue
			var p: Vector3 = b[0] + n * b[1] * rng.randf_range(0.75, 1.08)
			var hid := 0.0
			for o: Array in blobs:
				if o != b: hid += clampf(1.0 - (p - o[0]).length() / o[1], 0.0, 0.5)
			if hid > 0.4 or p.y < 0.02: continue
			var c := Color(0.22, 0.36, 0.13).lerp(Color(0.40, 0.50, 0.20), rng.randf())
			list.append(leaf(p, p + (around() + n * 0.7).normalized() * rng.randf_range(0.05, 0.10), 0.036, n + around() * 0.4, c, clampf(0.45 + 0.5 * n.y - hid + p.y * 0.35, 0.16, 1.1) * rng.randf_range(0.7, 1.2)))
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
	for k in 190 if not green else 60:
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
			list.append(leaf(was, p, 0.026 * (1.12 - f), way * 0.4 + Vector3(0, 0.8, 0.3), c, 0.42 + 0.62 * f))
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
		for t in 24:
			var f := t / 24.0
			var p := way * l * f + Vector3(0, 0.42 * sin(f * 2.3) * l, 0)
			var w := 0.17 * l * sin(minf(1.0, f * 1.25 + 0.16) * PI * 0.92) + 0.01
			for sd: float in [-1.0, 1.0]:
				list.append(leaf(p, p + side * sd * w + way * w * 0.45 + Vector3(0, -w * 0.25, 0), 0.026, Vector3(0, 1, 0) + way * 0.4 + side * sd * 0.35, c, (0.5 + 0.55 * f) * rng.randf_range(0.8, 1.12)))
	return list

func plants() -> void:
	for s in 3:
		await plant("conifer%d" % s, conifer(s, false), Vector2(4.4, 6.6), 0.86)
		await plant("conifer_snow%d" % s, conifer(s, false, true), Vector2(4.4, 6.6), 0.86)
		await plant("leafy%d" % s, broadleaf(s, false), Vector2(5.2, 5.2), 0.78)
	await plant("conifer_bare", conifer(1, true), Vector2(4.4, 6.6), 0.86)
	await plant("leafy_bare", broadleaf(1, true), Vector2(5.2, 5.2), 0.78)
	for s in 2:
		for b in 4: await plant("bush%d_%d" % [s, b], bush(s, b), Vector2(1.9, 1.7), 0.72)
	for s in 3:
		await plant("tuft%d" % s, grass(s, false, false), Vector2(1.7, 1.6), 0.70)
		await plant("fern%d" % s, fern(s), Vector2(1.9, 1.7), 0.60)
		await plant("blades%d" % s, grass(s + 10, false, true), Vector2(1.0, 0.9), 0.66)
	await plant("tuft_cut", grass(1, true, false), Vector2(1.7, 1.6), 0.70)

## Ground seen from above, made so that the edges meet
func soils() -> void:
	const S := 1024
	for kind: String in ["grass", "litter", "sand"]:
		rng.seed = 40 + kind.length()
		var art := Strokes.new()
		var spots: Array[Vector3] = []
		for k in 60: spots.append(Vector3(rng.randf() * S, rng.randf() * S, rng.randf_range(-1, 1)))
		var many: int = {"grass": 62000, "litter": 26000, "sand": 42000}[kind]
		for k in many:
			var p := Vector2(rng.randf(), rng.randf()) * S
			var v := 0.0                      # lighter and darker patches
			for q in spots:
				var d := Vector2(absf(p.x - q.x), absf(p.y - q.y))
				d = Vector2(minf(d.x, S - d.x), minf(d.y, S - d.y))
				if d.length() < 150.0: v += q.z * (1.0 - d.length() / 150.0)
			v = clampf(v, -1.0, 1.0)
			var up := float(k) / many             # later strokes lie on top and catch more light
			var to := Vector2.ZERO
			var w := 1.5
			var c: Color
			if kind == "grass":
				to = Vector2(rng.randf_range(-9, 9), -rng.randf_range(5, 17))
				c = Color(0.235, 0.29, 0.125).lerp(Color(0.45, 0.48, 0.21), up * rng.randf_range(0.35, 1.0) + v * 0.13)
				if rng.randf() < 0.07: c = Color(0.52, 0.47, 0.27).lerp(c, 0.4)
				w = rng.randf_range(1.2, 2.4)
			elif kind == "litter":
				var a := rng.randf() * TAU
				to = Vector2(cos(a), sin(a) * 0.76) * rng.randf_range(4, 15)
				c = [Color(0.25, 0.19, 0.12), Color(0.33, 0.25, 0.15), Color(0.21, 0.23, 0.11), Color(0.29, 0.31, 0.15), Color(0.40, 0.29, 0.16)][rng.randi() % 5]
				c = c.darkened(0.55 * (1.0 - up)).lightened(maxf(0.0, v) * 0.06)
				w = rng.randf_range(1.2, 5.0)
			else:
				c = Color(0.71, 0.61, 0.44).lerp(Color(0.80, 0.71, 0.54), rng.randf() + v * 0.3)
				if rng.randf() < 0.10: c = Color(0.52, 0.44, 0.33)
				if rng.randf() < 0.012: c = Color(0.88, 0.85, 0.78)
				to = Vector2(rng.randf_range(-2, 2), rng.randf_range(-1, 1))
				w = rng.randf_range(1.5, 4.0)
			for ox: float in [-S, 0, S]:
				for oy: float in [-S, 0, S]:
					var o := p + Vector2(ox, oy)
					if o.x > -20 and o.x < S + 20 and o.y > -20 and o.y < S + 20: art.list.append([o, o + to, w, c])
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
		im.resize(512, 512, Image.INTERPOLATE_BILINEAR)
		im.save_png("res://art/ground_%s.png" % kind)
		back.queue_free()
		art.queue_free()
		rect.show()
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.fractal_octaves = 5
	n.get_seamless_image(256, 256).save_png("res://art/noise.png")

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
## A quick look at a few of everything
func try() -> void:
	var s := 300
	var out := Image.create(s * 5, s * 3, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.32, 0.38, 0.22))
	var list := [
		[person(0), {"yaw": 0.4}], [person(3), {"yaw": PI / 2, "tool": 2}], [person(10), {"yaw": 0.8, "tool": 1}], [person(0), {"yaw": 0.0, "fat": 1.15, "tool": 3}], [person(6), {"yaw": 0.2, "muscle": 0.95}],
		[fernback(0), {"yaw": PI / 2}], [fernback(3), {"yaw": 0.6}], [duskrunner(2), {"yaw": PI / 2}], [duskrunner(10), {"yaw": 0.6}], [duskrunner(0), {"yaw": 2.6}],
		[{"kind": 3, "cell": 2.0, "foot": 0.7}, {"seed": 1.0}], [{"kind": 3, "cell": 2.0, "foot": 0.7}, {"seed": 2.0}], [{"kind": 4, "cell": 1.7, "foot": 0.6}, {}], [person(12), {"yaw": 0.6}], [duskrunner(12), {"yaw": 1.2}]]
	for i in list.size():
		var p := plain()
		p.merge(list[i][0], true)
		p.merge(list[i][1], true)
		for l: int in [2, 0]:
			p.layer = l
			var im := await take(Vector2i(s, s), p)
			im.convert(Image.FORMAT_RGBA8)
			if l == 2:
				for y in s:
					for x in s: im.set_pixel(x, y, Color(0, 0, 0, im.get_pixel(x, y).a * 0.5))
			out.blend_rect(im, Rect2i(0, 0, s, s), Vector2i(i % 5 * s, i / 5 * s))
	out.save_png("user://try.png")
	print("done")
