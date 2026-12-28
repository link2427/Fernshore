extends "res://art/bake/made.gd"
## godot --path game res://art/bake/signals.tscn -- signals
## The warning rack and its pendants are lit separately so each string can swing.

const K = preload("res://art/bake/sculpt_kit.gd")
const RED := Color(0.46, 0.075, 0.026)
const BLUE := Color(0.042, 0.185, 0.21)
const DARK := Color(0.045, 0.025, 0.015)

func signals(_a: PackedStringArray) -> void:
	for item: String in ["bone_whistle", "reed_pipe", "hunting_horn", "bone_chime"]:
		var s := K.new()
		s.rng.seed = hash(item)
		call(item, s)
		s.set_on(mat)
		var r := s.bounds(0.62)
		var wide := maxf(r.size.x, r.size.y) * 1.11
		var mid := Vector2(0.5 - r.get_center().x / wide, 0.5 + r.get_center().y / wide)
		var im := await take(Vector2i(192, 192), {"layer": 0, "elev": 0.62, "cell": Vector2.ONE * wide, "mid": mid, "grain": wide / 2.4, "ground": false})
		edge(im, 3).save_png("res://art/icons/%s.png" % item)
		if item == "bone_chime":
			var sh := await take(Vector2i(168, 168), {"layer": 2, "elev": 0.87, "cell": Vector2(7, 7), "mid": Vector2(0.5, 0.5), "grain": 1.0, "ground": true})
			sh.save_png("res://art/chime_post_shadow.png")
	await _sprite("chime_post", frame, Vector2(2.0, 2.0), Vector2(0.5, 0.94))
	await _sprite("chime_bone", pendant, Vector2(0.4, 1.2), Vector2(0.5, 0.09))
	print("Baked instruments and chimes")

func _sprite(file: String, sculpt: Callable, size: Vector2, mid: Vector2) -> void:
	var s := K.new()
	s.rng.seed = hash(file)
	sculpt.call(s)
	s.set_on(mat)
	for layer in 2:
		var im := await take(Vector2i(size * PER_M), {"layer": layer, "elev": 0.87, "cell": size, "mid": mid, "grain": 1.0, "ground": false})
		if layer == 0: im.fix_alpha_edges()
		im.save_png("res://art/%s%s.png" % [file, "" if layer == 0 else "_n"])

func bone_whistle(s: K) -> void:
	var axis := Vector3(0.77, 0.55, -0.34).normalized()
	var front := Vector3(0, 0.35, 1).slide(axis).normalized()
	s.tube(-axis * 0.90, axis * 0.86, 0.12, 0.154, K.BONE, K.SOFT).gloss(0.39)
	s.tube(-axis * 1.04, -axis * 0.90, 0.071, 0.119, K.PALE, K.WOOD)
	s.rope_round(-axis * 0.81, axis, 0.12, 3, 0.022, RED)
	s.rope_round(axis * 0.68, axis, 0.15, 3, 0.026, K.LEATHER)
	s.ring(axis * 0.86, axis, 0.155, 0.028, K.BONE, K.PLAIN)
	for i in 4:
		var at := axis * (i * 0.26 - 0.32)
		s.tube(at, at + front * 0.23, 0.058, 0.061, DARK, K.PLAIN).cut()
	s.box(-axis * 0.59 + front * 0.12, Vector3(0.065, 0.061, 0.08), DARK, K.PLAIN, 0, 0, 0.67).cut()
	var tassel := axis * 0.68 + Vector3(0.22, -0.29, 0.14)
	s.rod(axis * 0.68, tassel, 0.024, 0.022, K.CORD, K.ROPE)
	s.ball(tassel, 0.061, RED)
	s.blade(tassel, tassel + Vector3(0.09, -0.50, 0.21), 0.094, 0.022, BLUE)

func reed_pipe(s: K) -> void:
	s.at = Transform3D(Basis(Vector3.BACK, -0.39), Vector3.ZERO)
	for i in 5:
		var along := Vector3(-0.54 + i * 0.27, 0.78, 0.0)
		var end := along + Vector3.DOWN * (1.82 - i * 0.24)
		var straw := s.vary(Color(0.52, 0.393, 0.087))
		s.tube(along, end, 0.129, 0.113, straw, K.STRAW)
		s.tube(along + Vector3.UP * 0.02, along + Vector3.DOWN * 0.18, 0.093, 0.082, DARK, K.PLAIN).cut()
		s.ring(end + Vector3.UP * 0.075, Vector3.UP, 0.112, 0.019, K.LEATHER)
	for y: float in [0.22, 0.51]:
		s.rod(Vector3(-0.69, y, 0.133), Vector3(0.69, y, 0.133), 0.042, 0.042, K.PALE)
		for x: float in [-0.41, -0.135, 0.135, 0.41]:
			s.rope_round(Vector3(x, y, 0.13), Vector3.RIGHT, 0.052, 2, 0.032, RED if y < 0.4 else K.DARK)

func hunting_horn(s: K) -> void:
	var axis := Vector3(0.42, 0.72, 0.55).normalized()
	var end := Vector3(0.76, 0.49, 0.22)
	var neck := end - axis * 0.65
	var start := Vector3(-0.93, 0.53, -0.07)
	var last := start
	var radius := 0.075
	for i in range(1, 12):
		var f := float(i) / 11.0
		var at := start.bezier_interpolate(Vector3(-0.75, -0.92, 0.15), Vector3(0.20, -0.55, -0.22), neck, f)
		var r := 0.075 + 0.165 * f * f
		var c := K.BONE.lerp(K.BARKY, 0.88 * (1.0 - f))
		s.rod(last, at, radius, r, c, K.PLAIN, 0.02).gloss(0.38)
		if i in [2, 3, 7, 8]:
			s.rope_round(at, at - last, r, 2, 0.024, RED if i in [3, 8] else K.DARK)
		last = at
		radius = r
	s.tube(neck, end, radius, 0.42, K.BONE, K.SOFT, 0.02)
	s.tube(neck, end + axis * 0.055, 0.13, 0.394, DARK, K.PLAIN).cut()
	s.ring(end, axis, 0.403, 0.041, K.PALE, K.PLAIN)
	s.ring(start, Vector3.UP, 0.081, 0.027, K.BONE, K.PLAIN)
	s.rod(Vector3(-0.84, 0.04, 0.0), Vector3(-0.29, 0.35, -0.04), 0.031, 0.032, K.LEATHER, K.ROPE)
	s.rod(Vector3(-0.29, 0.35, -0.04), neck, 0.032, 0.031, K.LEATHER, K.ROPE)

func frame(s: K) -> void:
	for side: float in [-1, 1]:
		var peg := Vector3(0.68 * side, 2.13, -0.11)
		s.tube(Vector3(0.79 * side, 0.03, -0.05), peg + Vector3(0, 0.24, 0.0), 0.081, 0.062, K.BARKY, K.BARK)
		s.rod(peg - Vector3(0, 0.16, 0), peg + Vector3(0.13 * side, 0.17, 0.14), 0.045, 0.02, K.PALE)
		s.rope_round(peg + Vector3(0, 0, 0.055), Vector3.UP, 0.113, 4, 0.029)
		s.rope_round(peg - Vector3(0, 0.28, 0), Vector3.UP, 0.072, 3, 0.023, RED)
		for i in 2:
			var tip := peg + Vector3(side * (0.22 - 0.14 * i), 0.47 + 0.08 * i, 0.013)
			s.blade(peg, tip, 0.089, 0.017, BLUE if i == 0 else RED)
			s.rod(peg, tip, 0.015, 0.004, K.CORD)
	s.rod(Vector3(-0.88, 2.13, 0), Vector3(0.88, 2.13, 0), 0.067, 0.061, K.PALE)
	for i in 5:
		s.ring(Vector3((i - 2) * 0.23, 2.13, 0.0), Vector3.RIGHT, 0.065, 0.026, K.DARK)

func pendant(s: K) -> void:
	s.rod(Vector3.ZERO, Vector3(0, -0.44, 0), 0.022, 0.018, K.CORD, K.ROPE)
	s.ball(Vector3(0, -0.22, 0), 0.056, RED)
	s.rod(Vector3(0, -0.39, 0), Vector3(0, -1.16, 0.0), 0.048, 0.06, K.BONE, K.SOFT)
	for side: float in [-1, 1]:
		for h: float in [-0.39, -1.16]:
			s.ball(Vector3(side * 0.045, h, 0), 0.064, K.BONE, K.SOFT, 0.042)
	s.rope_round(Vector3(0, -0.52, 0), Vector3.UP, 0.052, 2, 0.02, K.LEATHER)
	s.blade(Vector3(0, -1.16, 0), Vector3(0.084, -1.54, 0), 0.074, 0.014, BLUE)

func bone_chime(s: K) -> void:
	frame(s)
	for i in 5:
		s.at = Transform3D(Basis.IDENTITY, Vector3((i - 2) * 0.23, 2.13, 0.0))
		pendant(s)
