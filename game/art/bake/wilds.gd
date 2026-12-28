extends "res://art/bake/bake.gd"
## The plants, stones, landmarks and boats of the archipelago.  godot --path game res://art/bake/wilds.tscn -- wilds   (or: earth, trees, finds, marks, boats, sheet_all)

const Kinds := preload("res://scripts/world3kinds.gd")

func put(name: String, i: int, leaves: Array, per_m := 55.0) -> void:
	var s: Array = Kinds.SIZES[name]
	await plant(name + (str(i) if i >= 0 else ""), leaves, Vector2(s[0], s[1]), s[2], per_m)

## A round stem along points, thick at the start and thin at the end; rough gives it bark
func stem(list: Array, pts: Array, ra: float, rb: float, c: Color, rough := 0.35, strips := 11) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ta := lerpf(ra, rb, float(i) / (pts.size() - 1))
		var tb := lerpf(ra, rb, float(i + 1) / (pts.size() - 1))
		var side := (b - a).cross(Vector3(0.1, 0.2, 1)).normalized()
		var out := side.cross((b - a).normalized()).normalized()
		if flatv(out) < 0.0: out = -out
		var n_long := maxi(2, int((b - a).length() / 0.16))
		for k in strips:
			var t := (k - (strips - 1) * 0.5) / ((strips - 1) * 0.5)
			var n := (side * t + out * sqrt(maxf(0.0, 1.0 - t * t))).normalized()
			for s in n_long:
				var r := lerpf(ta, tb, float(s) / n_long)
				var p := a.lerp(b, float(s) / n_long)
				var q := a.lerp(b, (s + 1.15) / n_long)
				list.append(leaf(p + n * r, q + n * r, maxf(0.012, r * 2.6 / strips), n, c, rng.randf_range(1.0 - rough, 1.0 + rough * 0.4)))

func flatv(n: Vector3) -> float: return n.y * sin(ELEV) + n.z * cos(ELEV)      # how much it faces the camera

func curve(a: Vector3, b: Vector3, bow: Vector3, n := 6) -> Array:
	var out := []
	for i in n + 1: out.append(a.lerp(b, i / float(n)) + bow * sin(PI * i / n))
	return out

## A cloud of small leaves
func puff(list: Array, blobs: Array, many: int, dark: Color, light: Color, w: float, long: Vector2, flat_y := 0.78, hang := -0.4) -> void:
	for b: Array in blobs:
		for k in many:
			var n := around()
			if n.y < -0.45: continue
			var p: Vector3 = b[0] + n * b[1] * rng.randf_range(0.76, 1.05) * Vector3(1, flat_y, 1)
			var hid := 0.0
			for o: Array in blobs:
				if o != b: hid += clampf(1.0 - ((p - o[0]) / Vector3(1, flat_y, 1)).length() / o[1], 0.0, 0.5)
			if hid > 0.6: continue
			var d := (around() + Vector3(0, hang, 0)).normalized()
			list.append(leaf(p, p + d * rng.randf_range(long.x, long.y), w, n + around() * 0.3, dark.lerp(light, rng.randf() * clampf(n.y + 0.5, 0.0, 1.0)), clampf(0.50 + 0.45 * n.y - hid * 0.8, 0.16, 1.05) * rng.randf_range(0.72, 1.18)))

## A lump of stone, clay or anything else with a surface of many small strokes
func lump(list: Array, at: Vector3, r: Vector3, c: Color, many: int, seed_no: float, facets := 7, w := 0.05) -> void:
	var cuts := []
	for i in facets * 2: cuts.append([around(), rng.randf_range(0.72, 0.98)])
	for k in many:
		var n := around()
		if n.y < -0.25 or flatv(n) < -0.35: continue
		var far_out := 1.0
		var face := n
		for q: Array in cuts:
			var d: float = n.dot(q[0])
			if d > 0.05 and q[1] / d < far_out:
				far_out = q[1] / d
				face = q[0]
		var p := at + n * far_out * r
		if p.y < 0.0: continue
		var d := face.cross(around()).normalized()
		var l := 0.72 + 0.35 * clampf(p.y / maxf(0.1, r.y), 0.0, 1.0)
		list.append(leaf(p, p + d * r.length() * 0.10, w, face * 0.85 + n * 0.25, c, l * rng.randf_range(0.80, 1.12)))

# ------------------------------------------------------------ trees
func redwood(s: int, bare := false) -> Array:
	rng.seed = 2000 + s
	var list := []
	var tall := rng.randf_range(15.4, 16.4)
	var bark := Color(0.46, 0.26, 0.17)
	for k in 9:
		var a := k * TAU / 9.0 + s
		stem(list, curve(Vector3(cos(a) * 0.45, 1.5, sin(a) * 0.45), Vector3(cos(a) * 1.35, -0.05, sin(a) * 1.35), Vector3(-cos(a) * 0.15, -0.12, -sin(a) * 0.15), 5), 0.30, 0.10, bark.darkened(0.1), 0.5)
	stem(list, [Vector3(0, 0, 0), Vector3(0, 2, 0), Vector3(0.05, 5, 0), Vector3(0, 9, 0), Vector3(0, tall, 0)], 0.86, 0.10, bark, 0.5, 25)
	for k in 260:      # deep grooves
		var a := rng.randf() * PI
		var y := rng.randf() * tall * 0.75
		var r := lerpf(0.88, 0.2, y / tall)
		var p := Vector3(cos(a) * r, y, sin(a) * r)
		list.append(leaf(p, p + Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(0.3, 1.1), 0), 0.045, Vector3(cos(a), 0, sin(a)), bark.darkened(0.45), 0.7))
	var y := 5.6
	while y < tall - 0.2:
		var part := (y - 5.6) / (tall - 5.6)
		var reach := 2.9 * pow(1.0 - part, 0.6) * (0.55 + 0.45 * smoothstep(0.0, 0.18, part)) + 0.15
		for b in 6:
			if rng.randf() < 0.16 or bare and rng.randf() < 0.5: continue
			var ang := rng.randf() * TAU
			var way := Vector3(cos(ang), 0, sin(ang))
			var l := reach * rng.randf_range(0.6, 1.1)
			var root := Vector3(0, y + rng.randf_range(-0.15, 0.15), 0)
			var tip := root + way * l + Vector3(0, -0.30 * l, 0)
			stem(list, [root, tip], 0.07, 0.015, bark.darkened(0.25), 0.3, 5)
			if bare: continue
			var side := way.cross(Vector3.UP)
			for k in int(60 + 95 * l):
				var t := pow(rng.randf(), 0.55)
				var spread := (1.0 - absf(t - 0.6)) * 0.42 * l * 0.6 + 0.08
				var p := root.lerp(tip, t) + side * rng.randf_range(-spread, spread) + Vector3(0, rng.randf_range(-0.10, 0.14), 0)
				var n := Vector3(0, 0.9, 0) + way * 0.6 + around() * 0.4
				var c := Color(0.17, 0.31, 0.16).lerp(Color(0.34, 0.48, 0.23), rng.randf() * t)
				list.append(leaf(p, p + (way * 0.7 + side * rng.randf_range(-0.8, 0.8) + Vector3(0, -0.45, 0)).normalized() * rng.randf_range(0.12, 0.26), 0.05, n, c, (0.34 + 0.66 * t) * rng.randf_range(0.72, 1.15) * (0.78 + 0.28 * part)))
		y += 0.26
	return list

func palm(s: int, bare := false) -> Array:
	rng.seed = 2100 + s
	var list := []
	var lean := Vector3(rng.randf_range(0.7, 1.3) * (1 if s % 2 else -1), 0, rng.randf_range(-0.2, 0.3))
	var top := Vector3(0, 5.6, 0) + lean
	var pts := curve(Vector3.ZERO, top, Vector3(-lean.x * 0.45, 0.2, 0), 14)
	stem(list, pts, 0.19, 0.11, Color(0.47, 0.39, 0.29), 0.3)
	for p: Vector3 in pts: for k in 9: list.append(leaf(p + Vector3((k - 4) * 0.035, 0, 0.12), p + Vector3((k - 3) * 0.035, 0.015, 0.12), 0.03, Vector3(0, 0.3, 1), Color(0.30, 0.24, 0.18), 0.8))
	if bare: return list
	for f in 17:
		var a := f * 2.399 + s
		var up := 0.75 - (f % 4) * 0.42
		var way := Vector3(cos(a), 0, sin(a))
		var l := rng.randf_range(2.1, 2.7)
		var side := way.cross(Vector3.UP)
		var dead := f % 4 == 3 and rng.randf() < 0.5
		var last := top
		for t in 34:
			var q := (t + 1) / 34.0
			var p := top + way * l * q * (1.0 - 0.18 * q) + Vector3(0, up * l * q * 0.55 - 1.25 * q * q * l * 0.62, 0)
			list.append(leaf(last, p, 0.045 * (1.2 - q), Vector3(0, 1, 0.2), Color(0.45, 0.45, 0.22), 0.8))
			var w := 0.62 * sin(minf(1.0, q * 1.1 + 0.12) * PI * 0.93) + 0.04
			for sd: float in [-1.0, 1.0]:
				for z in 2:
					var c := Color(0.24, 0.39, 0.14).lerp(Color(0.47, 0.56, 0.23), rng.randf() * 0.8) if not dead else Color(0.52, 0.42, 0.24)
					var o := way * (z * 0.035)
					list.append(leaf(p + o, p + o + side * sd * w * 0.86 + way * w * 0.55 + Vector3(0, -w * 0.42, 0), 0.040, Vector3(0, 1, 0) + side * sd * 0.5 + way * 0.25, c, (0.55 + 0.5 * q) * rng.randf_range(0.78, 1.12)))
			last = p
	for k in 5: lump(list, top + Vector3(cos(k * 1.3) * 0.18, -0.18, sin(k * 1.3) * 0.18), Vector3.ONE * 0.13, Color(0.45, 0.34, 0.18), 90, k, 3, 0.03)
	return list

func mangrove(s: int) -> Array:
	rng.seed = 2200 + s
	var list := []
	var bark := Color(0.42, 0.34, 0.27)
	var knot := Vector3(0, 1.25, 0)
	for k in 15:      # roots like legs
		var a := k * TAU / 15.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(0.9, 1.75)
		stem(list, curve(knot + Vector3(0, rng.randf_range(-0.2, 0.5), 0), Vector3(cos(a) * r, -0.05, sin(a) * r), Vector3(cos(a) * 0.35, 0.30, sin(a) * 0.35), 7), 0.075, 0.045, bark.darkened(rng.randf() * 0.25), 0.4, 7)
	var blobs := []
	for k in 13:
		var a := k * 2.399 + s
		var r := sqrt((k + 0.5) / 13.0) * 1.9
		var c := Vector3(cos(a) * r, 3.25 - r * r * 0.17 + rng.randf_range(-0.2, 0.3), sin(a) * r)
		blobs.append([c, rng.randf_range(0.62, 0.86)])
		stem(list, curve(knot, c, Vector3(0, 0.2, 0), 4), 0.12, 0.03, bark, 0.4, 7)
	puff(list, blobs, 1200, Color(0.20, 0.33, 0.13), Color(0.42, 0.53, 0.20), 0.066, Vector2(0.07, 0.13), 0.68, -0.2)
	return list

func cypress(s: int) -> Array:
	rng.seed = 2300 + s
	var list := []
	var bark := Color(0.40, 0.35, 0.29)
	for k in 9:
		var a := k * TAU / 9.0 + s
		stem(list, curve(Vector3(cos(a) * 0.20, 1.7, sin(a) * 0.20), Vector3(cos(a) * 0.80, -0.05, sin(a) * 0.80), Vector3(-cos(a) * 0.12, -0.15, -sin(a) * 0.12), 5), 0.16, 0.08, bark, 0.4, 7)
	stem(list, [Vector3.ZERO, Vector3(0.1, 3, 0), Vector3(-0.1, 6, 0), Vector3(0, 8.6, 0)], 0.42, 0.06, bark, 0.4, 13)
	for k in 5: stem(list, [Vector3(cos(k * 1.7) * 1.3, 0, sin(k * 1.7) * 1.0), Vector3(cos(k * 1.7) * 1.3, rng.randf_range(0.25, 0.6), sin(k * 1.7) * 1.0)], 0.09, 0.04, bark, 0.3, 7)
	var blobs := []
	for k in 20:
		var y := lerpf(3.7, 8.4, k / 19.0)
		var a := k * 2.399 + s
		var r := (1.75 - (y - 3.7) * 0.26) * rng.randf_range(0.5, 1.05)
		var c := Vector3(cos(a) * r, y, sin(a) * r)
		blobs.append([c, rng.randf_range(0.42, 0.72)])
		stem(list, [Vector3(0, y - 0.1, 0), c], 0.06, 0.02, bark, 0.3, 5)
	puff(list, blobs, 520, Color(0.25, 0.34, 0.16), Color(0.44, 0.52, 0.25), 0.05, Vector2(0.07, 0.14), 0.5)
	for b: Array in blobs:      # beards of moss
		for k in 22:
			var p: Vector3 = b[0] + Vector3(rng.randf_range(-0.5, 0.5), -b[1] * 0.3, rng.randf_range(-0.4, 0.4))
			var l := rng.randf_range(0.3, 1.15)
			var q := p + Vector3(rng.randf_range(-0.07, 0.07), -l * 0.5, 0)
			for e: Array in [[p, q], [q, q + Vector3(rng.randf_range(-0.05, 0.05), -l * 0.5, 0)]]: list.append(leaf(e[0], e[1], 0.030, Vector3(0, 0.5, 0.8), Color(0.50, 0.54, 0.42), rng.randf_range(0.6, 1.05)))
	return list

func bamboo(s: int, tall := 7.4, stalks := 17, wide := 0.85) -> Array:
	rng.seed = 2400 + s
	var list := []
	for k in stalks:
		var a := k * 2.399 + s
		var r := sqrt((k + 0.5) / stalks) * wide
		var root := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := tall * rng.randf_range(0.72, 1.06)
		var tip := root * 1.7 + Vector3(rng.randf_range(-0.4, 0.4), h, rng.randf_range(-0.2, 0.3))
		var c := Color(0.42, 0.52, 0.20).lerp(Color(0.62, 0.62, 0.29), rng.randf())
		var pts := curve(root, tip, Vector3(-root.x * 0.4, 0, 0), int(h * 2.4))
		stem(list, pts, 0.062, 0.024, c, 0.16, 7)
		for i in range(1, pts.size()):
			list.append(leaf(pts[i] + Vector3(-0.055, 0, 0.05), pts[i] + Vector3(0.055, 0, 0.05), 0.024, Vector3(0, 0.6, 0.8), c.darkened(0.45), 0.9))
			if i < pts.size() * 0.38: continue
			for b in 3:
				var w := rng.randf() * TAU
				var way := Vector3(cos(w), 0.35, sin(w))
				var end: Vector3 = pts[i] + way * rng.randf_range(0.25, 0.6)
				list.append(leaf(pts[i], end, 0.014, Vector3(0, 1, 0), c, 0.7))
				for q in 8:
					var p: Vector3 = pts[i].lerp(end, rng.randf_range(0.35, 1.0))
					var d := (way + around() * 0.7 + Vector3(0, -0.65, 0)).normalized()
					list.append(leaf(p, p + d * rng.randf_range(0.15, 0.30), 0.036, Vector3(0, 0.9, 0.2) + around() * 0.4, Color(0.30, 0.45, 0.15).lerp(Color(0.54, 0.62, 0.25), rng.randf()), rng.randf_range(0.6, 1.1) * (0.7 + 0.35 * i / pts.size())))
	return list

func acacia(s: int) -> Array:
	rng.seed = 2500 + s
	var list := []
	var bark := Color(0.40, 0.31, 0.23)
	var fork := Vector3(0.15 * (1 if s % 2 else -1), 1.25, 0)
	stem(list, curve(Vector3.ZERO, fork, Vector3(0.1, 0, 0), 4), 0.23, 0.17, bark, 0.4)
	var blobs := []
	for k in 21:
		var a := k * 2.399 + s
		var r := sqrt((k + 0.5) / 21.0) * 2.75
		var c := Vector3(cos(a) * r, 3.55 - r * 0.07 + rng.randf_range(-0.14, 0.16), sin(a) * r * 0.95)
		blobs.append([c, rng.randf_range(0.60, 0.82)])
		if k % 2 == 0: stem(list, curve(fork, c - Vector3(0, 0.1, 0), Vector3(cos(a) * 0.25, -0.25, 0), 5), 0.10, 0.025, bark, 0.4, 7)
	puff(list, blobs, 850, Color(0.33, 0.38, 0.14), Color(0.56, 0.58, 0.25), 0.05, Vector2(0.05, 0.10), 0.34, -0.1)
	return list

func cactus(s: int) -> Array:
	rng.seed = 2600 + s
	var list := []
	var arms := [[Vector3.ZERO, Vector3(0, rng.randf_range(3.2, 4.0), 0), 0.26]]
	for k in 2 + s:
		var sd := 1.0 if k % 2 else -1.0
		var y := rng.randf_range(1.1, 1.9)
		arms.append([Vector3(sd * 0.72, y + 0.25, 0.05), Vector3(sd * 0.78, y + rng.randf_range(1.0, 1.7), 0.05), 0.17])
		stem(list, curve(Vector3(0, y, 0), Vector3(sd * 0.72, y + 0.28, 0.05), Vector3(0, -0.14, 0), 6), 0.16, 0.17, Color(0.36, 0.44, 0.24), 0.2, 9)
	for a: Array in arms:
		stem(list, curve(a[0], a[1], Vector3.ZERO, 6), a[2], a[2] * 0.86, Color(0.36, 0.45, 0.24), 0.16, 15)
		lump(list, a[1], Vector3(a[2] * 0.86, a[2] * 0.7, a[2] * 0.86), Color(0.40, 0.49, 0.27), 260, 1, 3, 0.03)
		for r in 9:      # ribs with thorns
			var t := r / 8.0 * PI
			var n := Vector3(cos(t), 0, sin(t))
			for q in 26:
				var p: Vector3 = a[0].lerp(a[1], q / 26.0) + n * a[2] * 1.02
				list.append(leaf(p, p + Vector3(0, 0.09, 0), 0.016, n, Color(0.22, 0.29, 0.15), 0.8))
				if q % 2 == 0: list.append(leaf(p, p + n * 0.05 + Vector3(0, 0.02, 0), 0.010, n + Vector3.UP * 0.5, Color(0.93, 0.88, 0.70), 1.0))
	return list

func deadtree(s: int) -> Array:
	rng.seed = 2700 + s
	var list := []
	var bark := Color(0.52, 0.46, 0.40)
	_branch(list, Vector3.ZERO, Vector3(rng.randf_range(-0.15, 0.15), 1, 0), rng.randf_range(2.0, 2.7), 0.24, 0, bark)
	for k in 5: stem(list, [Vector3(0, 0.22, 0), Vector3(cos(k * 1.26 + s) * 0.55, -0.02, sin(k * 1.26 + s) * 0.55)], 0.12, 0.02, bark, 0.4, 7)
	return list

func _branch(list: Array, from: Vector3, way: Vector3, l: float, r: float, deep: int, c: Color) -> void:
	var to := from + way.normalized() * l
	stem(list, curve(from, to, around() * l * 0.07, 4), r, r * 0.62, c, 0.42, 9 if deep < 2 else 5)
	if deep >= 4: return
	for k in 2 if deep > 0 else 3:
		var w := (way.normalized() + around() * 0.85 + Vector3(0, 0.22, 0)).normalized()
		_branch(list, from.lerp(to, rng.randf_range(0.65, 1.0)), w, l * rng.randf_range(0.5, 0.74), r * 0.58, deep + 1, c)

func trees() -> void:
	for s in 2:
		await put("redwood", s, redwood(s), 40.0)
		await put("palm", s, palm(s))
		await put("mangrove", s, mangrove(s))
		await put("cypress", s, cypress(s), 48.0)
		await put("acacia", s, acacia(s))
		await put("cactus", s, cactus(s))
		await put("bamboo_stalks", s, bamboo(10 + s, 2.5, 9, 0.5))
	await plant("redwood_bare", redwood(1, true), Vector2(8.0, 13.4), 0.92, 40.0)
	await plant("palm_bare", palm(1, true), Vector2(6.0, 6.4), 0.88)
	for s in 3:
		await put("bamboo_tall", s, bamboo(s), 48.0)
		await put("deadtree", s, deadtree(s))
	var cut := []
	rng.seed = 5
	for k in 17:
		var a := k * 2.399
		var p := Vector3(cos(a), 0, sin(a)) * sqrt((k + 0.5) / 17.0) * 0.75
		stem(cut, [p, p + Vector3(0, rng.randf_range(0.15, 0.45), 0)], 0.062, 0.058, Color(0.62, 0.62, 0.32), 0.2, 7)
	await put("bamboo_cut", -1, cut)

# ------------------------------------------------------------ what one can gather
func finds() -> void:
	for s in 2:
		var l := []
		rng.seed = 3000 + s
		for k in 5: lump(l, Vector3(cos(k * 2.4 + s) * 0.45, 0.02, sin(k * 2.4 + s) * 0.35), Vector3(rng.randf_range(0.35, 0.55), rng.randf_range(0.14, 0.30), 0.38), Color(0.60, 0.40, 0.29).lerp(Color(0.52, 0.44, 0.38), rng.randf()), 620, k, 3, 0.07)
		await put("clay", s, l)
		l = []
		for k in 7: lump(l, Vector3(rng.randf_range(-0.45, 0.45), 0.05, rng.randf_range(-0.35, 0.35)), Vector3(rng.randf_range(0.10, 0.22), rng.randf_range(0.08, 0.17), rng.randf_range(0.09, 0.18)), Color(0.33, 0.34, 0.38) if k % 3 else Color(0.80, 0.77, 0.70), 330, k, 9, 0.035)
		await put("flint", s, l)
		l = []
		for k in 14: _crystal(l, Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.12, 0.42), rng.randf_range(0.06, 0.13), Color(0.95, 0.92, 0.90))
		await put("salt", s, l)
		l = []
		for k in 15: _crystal(l, Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.35, 0.35)), rng.randf_range(0.25, 0.95), rng.randf_range(0.10, 0.20), Color(0.13, 0.12, 0.16), 0.55)
		await put("obsidian", s, l)
		await put("reed", s, reeds(s, 60, 1.9, false))
		await put("cattail", s, reeds(s + 5, 16, 1.35, true))
		l = []
		for k in 7:
			var p := Vector3(rng.randf_range(-0.36, 0.36), 0, rng.randf_range(-0.28, 0.28))
			var h := rng.randf_range(0.14, 0.36)
			stem(l, [p, p + Vector3(0, h, 0)], 0.045, 0.035, Color(0.90, 0.84, 0.72), 0.1, 7)
			var r := h * 0.55
			for q in 420:
				var n := around()
				if n.y < 0.0: continue
				var at := p + Vector3(0, h, 0) + n * Vector3(r, r * 0.62, r)
				l.append(leaf(at, at + n.cross(Vector3.UP) * 0.03, 0.03, n, Color(0.60, 0.32, 0.17) if s == 0 else Color(0.80, 0.62, 0.36), rng.randf_range(0.8, 1.1)))
			for q in 9:
				var n := (around() + Vector3(0, 0.8, 0.4)).normalized()
				var at := p + Vector3(0, h, 0) + n * Vector3(r, r * 0.62, r) * 1.02
				l.append(leaf(at, at, 0.045, n, Color(0.95, 0.88, 0.76), 1.0))
		await put("mushroom", s, l, 80.0)
		l = []
		for k in 3:
			var a := rng.randf_range(-0.5, 0.5) + k * 0.35
			var way := Vector3(cos(a), 0, sin(a) * 0.8)
			var mid := Vector3(rng.randf_range(-0.2, 0.2), 0.10 + k * 0.05, (k - 1) * 0.32)
			stem(l, curve(mid - way * rng.randf_range(0.6, 1.05), mid + way * rng.randf_range(0.6, 1.0), Vector3(0, 0.08, 0.05), 6), 0.13 - k * 0.025, 0.05, Color(0.68, 0.62, 0.54), 0.3, 11)
			stem(l, [mid, mid + Vector3(0.25, 0.35, 0.1)], 0.05, 0.012, Color(0.68, 0.62, 0.54), 0.3, 7)
		await put("driftwood", s, l)
		l = []
		for k in 5: _shell(l, Vector3(rng.randf_range(-0.32, 0.32), 0.02, rng.randf_range(-0.2, 0.2)), rng.randf_range(0.10, 0.17), [Color(0.96, 0.82, 0.70), Color(0.94, 0.90, 0.84), Color(0.88, 0.62, 0.54)][rng.randi() % 3])
		await put("shell", s, l, 90.0)
	var l := []
	rng.seed = 3100
	stem(l, [Vector3.ZERO, Vector3(0, 1.1, 0)], 0.27, 0.23, Color(0.38, 0.28, 0.20), 0.45, 17)
	for k in 200:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 0.22 + Vector3(0, 1.1, 0)
		l.append(leaf(p, p + Vector3(0.03, 0, 0), 0.04, Vector3.UP, Color(0.72, 0.56, 0.36), rng.randf_range(0.8, 1.05)))
	for k in 16:
		var a := rng.randf_range(0.2, PI - 0.2)
		var p := Vector3(cos(a) * 0.26, rng.randf_range(0.35, 1.0), sin(a) * 0.26)
		l.append(leaf(p, p - Vector3(0, rng.randf_range(0.05, 0.28), 0), 0.055, Vector3(0, 0.3, 1), Color(0.93, 0.56, 0.12), 1.0))
		l.append(leaf(p, p, 0.075, Vector3(-0.3, 0.6, 0.6), Color(1.0, 0.74, 0.28), 1.05))
	await put("resin", 0, l)
	l = []
	for k in 4: lump(l, Vector3([-0.28, 0.12, 0.36, -0.02][k], 0.14, [0.05, 0.22, -0.06, -0.24][k]), Vector3(0.18, 0.16, 0.17), Color(0.45, 0.31, 0.17), 700, k, 2, 0.022)
	await put("coconut", 0, l, 75.0)
	l = []
	stem(l, [Vector3.ZERO, Vector3(0.02, 1.35, 0)], 0.24, 0.18, Color(0.45, 0.39, 0.33), 0.4, 15)
	for k in 9:      # a wild nest on a dead trunk
		var y := 0.55 + k * 0.075
		var r := 0.30 * sin((k + 1.2) / 10.5 * PI)
		for q in 60:
			var a := q * TAU / 60.0
			var p := Vector3(cos(a) * r + 0.10, y, sin(a) * r + 0.12)
			l.append(leaf(p, p + Vector3(0.035, 0, 0), 0.075, Vector3(cos(a), 0.2, sin(a)), Color(0.83, 0.62, 0.28), 0.95 if k % 2 else 0.72))
	for k in 26:
		var p := Vector3(rng.randf_range(-0.6, 0.8), rng.randf_range(0.4, 1.7), rng.randf_range(-0.1, 0.5))
		l.append(leaf(p, p + Vector3(0.03, 0.01, 0), 0.026, Vector3(0, 1, 0), Color(0.95, 0.75, 0.15) if k % 2 else Color(0.12, 0.10, 0.08), 1.0))
	await put("honey", 0, l)
	await small_things()

func _crystal(l: Array, at: Vector3, h: float, r: float, c: Color, lean := 0.35) -> void:
	var way := (Vector3(at.x * lean * 1.5 + rng.randf_range(-lean, lean), 1, at.z * lean)).normalized()
	var side := way.cross(Vector3(0, 0.3, 1)).normalized()
	var front := side.cross(way)
	for f in 6:
		var a := f * TAU / 6.0
		var n := side * cos(a) + front * sin(a)
		if flatv(n) < -0.4: continue
		var b := side * cos(a + TAU / 6.0) + front * sin(a + TAU / 6.0)
		var g := side * cos(a - TAU / 6.0) + front * sin(a - TAU / 6.0)
		var e := (n + b) * 0.5
		for k in 22:
			var t := k / 21.0
			var p := at + n.lerp(b, t) * r
			var tip := at + way * h
			var shoulder := p + way * h * 0.72
			l.append(leaf(p, shoulder, r * 0.075, e, c, 0.92 + 0.2 * sin(k * 1.3) * 0.3))
			l.append(leaf(shoulder, tip.lerp(shoulder, 0.02), r * 0.07, e + way * 0.8, c.lightened(0.10), 1.05))

func _shell(l: Array, at: Vector3, r: float, c: Color) -> void:
	var turn := rng.randf_range(-0.8, 0.8)
	for k in 27:
		var a := turn - 1.05 + k * 2.1 / 26.0
		var end := at + Vector3(sin(a) * r, 0.03 + 0.05 * cos(a - turn), cos(a) * r * 0.9)
		l.append(leaf(at + Vector3(0, 0.06, 0), end, 0.018, Vector3(sin(a) * 0.4, 1, 0.3), c if k % 3 else c.darkened(0.28), 1.0))

func reeds(s: int, many: int, tall: float, heads: bool) -> Array:
	rng.seed = 3200 + s
	var list := []
	for k in many:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a), 0, sin(a) * 0.7) * rng.randf() * 0.42
		var h := tall * rng.randf_range(0.65, 1.1)
		var tip := root + Vector3(rng.randf_range(-0.35, 0.35), h, rng.randf_range(-0.1, 0.25))
		var c := Color(0.42, 0.50, 0.21).lerp(Color(0.66, 0.60, 0.32), rng.randf())
		var pts := curve(root, tip, Vector3(-(tip.x - root.x) * 0.35, 0, 0), 6)
		for i in 6: list.append(leaf(pts[i], pts[i + 1], 0.034 * (1.1 - i / 7.0), Vector3(0, 0.6, 0.6) + around() * 0.3, c, 0.45 + 0.6 * i / 6.0))
		if heads and k % 3 == 0:
			stem(list, [tip - Vector3(0, 0.28, 0), tip], 0.045, 0.04, Color(0.36, 0.21, 0.12), 0.2, 7)
			list.append(leaf(tip, tip + Vector3(0, 0.12, 0), 0.015, Vector3.UP, c, 1.0))
		elif not heads and k % 4 == 0:
			for q in 16:      # a feather on top
				var p := tip - Vector3(0, rng.randf() * 0.35, 0)
				list.append(leaf(p, p + Vector3(rng.randf_range(-0.08, 0.10), 0.07, 0), 0.016, Vector3(0, 1, 0.3), Color(0.72, 0.60, 0.44), 1.0))
	return list

func small_things() -> void:
	for s in 3:
		rng.seed = 3300 + s
		var l := []
		var hue: Color = [Color(0.97, 0.93, 0.98), Color(0.98, 0.80, 0.25), Color(0.62, 0.42, 0.85)][s]
		for k in 30:
			var a := rng.randf() * TAU
			var root := Vector3(cos(a), 0, sin(a)) * rng.randf() * 0.32
			var tip := root + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.14, 0.42), rng.randf_range(-0.05, 0.1))
			l.append(leaf(root, tip, 0.016, Vector3(0, 0.8, 0.4), Color(0.32, 0.45, 0.17), 0.8))
			if k % 2: continue
			for q in 5: l.append(leaf(tip, tip + Vector3(cos(q * 1.257) * 0.042, 0.012, sin(q * 1.257) * 0.042), 0.036, Vector3(0, 1, 0.2), hue, 1.0))
			l.append(leaf(tip + Vector3(0, 0.02, 0.01), tip + Vector3(0, 0.02, 0.01), 0.028, Vector3.UP, Color(0.90, 0.66, 0.14) if s != 1 else Color(0.62, 0.38, 0.10), 1.0))
		await put("flower", s, l, 80.0)
		l = []
		for k in 5: lump(l, Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.2, 0.2)), Vector3.ONE * rng.randf_range(0.04, 0.12), Color(0.52, 0.49, 0.45), 90, k, 5, 0.022)
		await put("pebble", s, l)
	for s in 2:
		rng.seed = 3400 + s
		var l := []
		for k in 46:
			var a := rng.randf() * TAU
			var way := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(0.18, 0.5)
			var p := way * rng.randf() * 0.08
			var q := p + way * h * 0.35 + Vector3(0, h * 0.7, 0)
			for e: Array in [[p, q], [q, q + way * h * 0.35 + Vector3(0, h * 0.12, 0)]]: l.append(leaf(e[0], e[1], 0.018, Vector3(0, 0.8, 0.4), Color(0.70, 0.58, 0.36).lerp(Color(0.55, 0.47, 0.30), rng.randf()), rng.randf_range(0.7, 1.05)))
		await put("dryblade", s, l)
		l = []
		for k in 5:
			var mid := Vector3(rng.randf_range(-0.34, 0.34), 0.0, rng.randf_range(-0.22, 0.22))
			var r := rng.randf_range(0.10, 0.19)
			var open := rng.randf() * TAU
			for q in 60:
				var a := open + 0.3 + q * (TAU - 0.5) / 60.0
				l.append(leaf(mid, mid + Vector3(cos(a) * r, 0.01, sin(a) * r), 0.022, Vector3(cos(a) * 0.15, 1, 0), Color(0.24, 0.42, 0.17) if q % 7 else Color(0.38, 0.52, 0.24), 0.9))
			if k == s * 2:
				for q in 18:
					var a := q * 2.4
					l.append(leaf(mid + Vector3(0, 0.03, 0), mid + Vector3(cos(a) * 0.065, 0.05 + (q % 3) * 0.02, sin(a) * 0.065), 0.026, Vector3(cos(a) * 0.3, 1, 0.2), Color(0.97, 0.84, 0.90), 1.0))
		await put("lily", s, l, 80.0)
	for s in 4:      # corals
		rng.seed = 3500 + s
		var l := []
		var c: Color = [Color(0.86, 0.36, 0.30), Color(0.84, 0.66, 0.34), Color(0.62, 0.36, 0.62), Color(0.35, 0.60, 0.50)][s]
		if s % 2 == 0: for k in 5: _coral(l, Vector3(rng.randf_range(-0.12, 0.12), 0, 0), Vector3(rng.randf_range(-0.7, 0.7), 1, rng.randf_range(-0.3, 0.5)), 0.32, 0.055, 0, c)
		else:
			for k in 6: lump(l, Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.25, 0.25)), Vector3(0.24, rng.randf_range(0.12, 0.30), 0.22), c.lerp(Color(0.7, 0.5, 0.4), rng.randf() * 0.4), 420, k, 2, 0.045)
		await put("coral", s, l)

func _coral(l: Array, from: Vector3, way: Vector3, len: float, r: float, deep: int, c: Color) -> void:
	var to := from + way.normalized() * len
	stem(l, [from, to], r, r * 0.8, c.lightened(deep * 0.08), 0.25, 7)
	if deep >= 3: return
	for k in 2: _coral(l, to, way.normalized() + around() * 0.7 + Vector3(0, 0.3, 0), len * 0.72, r * 0.75, deep + 1, c)

# ------------------------------------------------------------ landmarks
func marks() -> void:
	rng.seed = 4000
	var l := []      # a tree that was old when the first people came
	var bark := Color(0.50, 0.44, 0.38)
	for k in 13:
		var a := k * TAU / 13.0
		stem(l, curve(Vector3(cos(a) * 1.0, 3.6, sin(a) * 1.0), Vector3(cos(a) * rng.randf_range(3.2, 5.2), -0.1, sin(a) * rng.randf_range(2.6, 4.2)), Vector3(-cos(a) * 0.6, -0.8, -sin(a) * 0.6), 9), 0.62, 0.12, bark.darkened(0.1), 0.5, 13)
	stem(l, [Vector3.ZERO, Vector3(0.2, 6, 0), Vector3(-0.2, 12, 0), Vector3(0.3, 16, 0)], 1.75, 1.05, bark, 0.5, 41)
	for k in 900:
		var a := rng.randf() * PI
		var y := rng.randf() * 15.0
		var r := lerpf(1.78, 1.1, y / 16.0)
		var p := Vector3(cos(a) * r, y, sin(a) * r)
		l.append(leaf(p, p + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.5, 2.0), 0), 0.06, Vector3(cos(a), 0, sin(a)), bark.darkened(rng.randf_range(0.2, 0.6)), 0.75))
	for k in 9: _limb3(l, Vector3(0.2, 9.5 + k * 0.8, 0), Vector3(cos(k * 2.4 + 0.4), rng.randf_range(0.35, 0.9), sin(k * 2.4) * 0.8), rng.randf_range(3.6, 5.2), 0.62, 0, bark)
	_limb3(l, Vector3(0.3, 15.6, 0), Vector3(0.1, 1, 0), 4.6, 1.0, 0, bark)
	for k in 260:      # a hollow at the foot
		var p := Vector3(rng.randf_range(-0.55, 0.55), 0, 1.78)
		p.y = rng.randf() * 2.3 * (1.0 - absf(p.x) * 1.4)
		l.append(leaf(p, p + Vector3(0, 0.25, 0), 0.13, Vector3(0, 0.1, 1), Color(0.06, 0.05, 0.045), 1.0))
	await put("mark_giant", -1, l, 32.0)
	l = []      # the bones of something that no longer exists
	rng.seed = 4001
	var bone := Color(0.80, 0.75, 0.65)
	var spine := []
	for i in 25:
		var x := -8.6 + i * 0.66
		var y := 1.3 + 1.5 * exp(-pow((x + 0.6) / 4.2, 2.0))
		spine.append(Vector3(x, y if x < 6.0 else y - (x - 6.0) * 0.35, -0.3 + 0.35 * sin(x * 0.4)))
	stem(l, spine, 0.17, 0.26, bone, 0.3, 11)
	for i in spine.size():
		lump(l, spine[i], Vector3(0.27, 0.27, 0.27) * (0.7 + 0.5 * exp(-pow((spine[i].x) / 5.0, 2.0))), bone, 190, i, 5, 0.07)
		stem(l, [spine[i], spine[i] + Vector3(-0.12, 0.62 * exp(-pow(spine[i].x / 5.5, 2.0)) + 0.12, 0)], 0.09, 0.035, bone, 0.2, 7)
	for i in range(6, 19):
		var p: Vector3 = spine[i]
		var big := 1.0 - absf(i - 12) * 0.085
		for sd: float in [-1.0, 1.0]:
			if sd > 0.0 and i in [9, 15]: continue      # some have fallen
			var end := Vector3(p.x + 0.35, 0.05 if i % 3 else 0.7, p.z + sd * 1.55 * big)
			stem(l, curve(p, end, Vector3(0.1, 0.55 * big, sd * 1.25 * big), 10), 0.13, 0.05, bone.darkened(0.12 if sd < 0.0 else 0.0), 0.25, 9)
	for k in 3: stem(l, [Vector3(-2.0 + k * 2.6, 0.08, 2.2 + 0.3 * k), Vector3(-0.6 + k * 2.6, 0.08, 2.5 - 0.4 * k)], 0.10, 0.05, bone.darkened(0.1), 0.3, 9)
	var skull := Vector3(8.5, 0.75, 0.15)
	lump(l, skull, Vector3(1.15, 0.85, 0.75), bone, 2600, 1, 6, 0.09)
	lump(l, skull + Vector3(1.35, -0.25, 0.1), Vector3(1.0, 0.42, 0.45), bone, 1500, 2, 5, 0.08)
	for k in 110:
		var q := around() * Vector3(0.26, 0.22, 0.05)
		for at: Vector3 in [skull + Vector3(0.25, 0.22, 0.76), skull + Vector3(1.75, 0.0, 0.52)]: l.append(leaf(at + q * (1.0 if at.x < 9.5 else 0.5), at + q * 0.7, 0.09, Vector3(0, 0.2, 1), Color(0.07, 0.06, 0.05), 1.0))
	for k in 13: stem(l, [skull + Vector3(0.75 + k * 0.125, -0.48, 0.48), skull + Vector3(0.77 + k * 0.125, -0.74, 0.52)], 0.05, 0.012, Color(0.93, 0.90, 0.82), 0.1, 5)
	for sd: float in [-1.0, 1.0]: stem(l, curve(skull + Vector3(-0.2, 0.7, sd * 0.45), skull + Vector3(-1.0, 1.9, sd * 0.9), Vector3(0.35, 0.2, 0), 7), 0.20, 0.03, bone.darkened(0.08), 0.25, 9)
	await put("mark_bones", -1, l, 40.0)
	l = []      # a bridge of stone
	rng.seed = 4002
	var stone := Color(0.55, 0.51, 0.45)
	var bow := []
	for i in 23:
		var a := PI * i / 22.0
		bow.append(Vector3(cos(a) * 3.6, sin(a) * 6.2, 0))
	for i in bow.size():
		var fat := 1.35 - 0.45 * sin(PI * i / 22.0)
		for k in 2: lump(l, bow[i] + around() * 0.22, Vector3(fat, fat * 0.82, fat * 0.9), stone.darkened(rng.randf() * 0.12), 1500, i, 8, 0.10)
	for k in 9: lump(l, Vector3(rng.randf_range(-5.4, 5.4), 0.1, rng.randf_range(0.4, 1.7)), Vector3.ONE * rng.randf_range(0.25, 0.6), stone, 500, k, 8, 0.07)
	for k in 1600:      # moss on top
		var p: Vector3 = bow[rng.randi_range(5, 17)] + around() * Vector3(1.0, 0.0, 0.7)
		p.y += rng.randf_range(0.66, 0.86)
		l.append(leaf(p, p + around() * 0.13, 0.07, Vector3(0, 1, 0.2), Color(0.36, 0.44, 0.20).lerp(Color(0.24, 0.33, 0.15), rng.randf()), rng.randf_range(0.7, 1.05)))
	await put("mark_arch", -1, l, 40.0)
	for s in 3:
		l = []
		rng.seed = 4010 + s
		for y: float in [0.15, 1.3, 2.3]: lump(l, Vector3(rng.randf_range(-0.05, 0.05), y, 0), Vector3(0.66 - y * 0.05, 1.35, 0.46), Color(0.50, 0.49, 0.46), 3600, s, 6, 0.085)
		for k in 260:
			var p := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 1.1), rng.randf_range(0.40, 0.46))
			l.append(leaf(p, p + around() * 0.08, 0.05, Vector3(0, 0.5, 0.8), Color(0.38, 0.45, 0.22), 0.8))
		for k in 5: stem(l, curve(Vector3(-0.25, 1.3 + k * 0.34, 0.44), Vector3(0.25, 1.4 + k * 0.34, 0.44), Vector3(0, 0.12, 0), 5), 0.022, 0.022, Color(0.22, 0.21, 0.20), 0.1, 3)
		await put("mark_stone", s, l)

func _limb3(l: Array, from: Vector3, way: Vector3, len: float, r: float, deep: int, c: Color) -> void:
	var to := from + way.normalized() * len
	stem(l, curve(from, to, around() * len * 0.1 + Vector3(0, -0.15 * len, 0), 6), r, r * 0.5, c, 0.5, 13 if deep < 2 else 7)
	if deep >= 3: return
	for k in 3 if deep < 2 else 2:
		_limb3(l, from.lerp(to, rng.randf_range(0.5, 1.0)), way.normalized() + around() * 0.8 + Vector3(0, 0.15, 0), len * rng.randf_range(0.45, 0.68), r * 0.48, deep + 1, c)

# ------------------------------------------------------------ boats: eight directions side by side, 0 is right, then clockwise
func boats() -> void:
	for name: String in ["raft", "canoe", "sailboat"]:
		var strips := []
		for d in 8:
			rng.seed = 5000
			var l: Array = call(name)
			var a := d * PI / 4.0      # the bow points along +x before turning
			for f: Dictionary in l:
				for k: String in ["a", "b", "n"]:
					var p: Vector3 = f[k]
					f[k] = Vector3(cos(a) * p.x - sin(a) * p.z, p.y, sin(a) * p.x + cos(a) * p.z)
				if f.has("two") and flatv(f.n) < 0.0: f.n = -f.n
			await put(name, d, l, 46.0)
		for end: String in ["", "_n", "_shadow"]:
			var out: Image
			for d in 8:
				var im := Image.load_from_file("res://art/%s%d%s.png" % [name, d, end])
				if d == 0: out = Image.create(im.get_width() * 8, im.get_height(), false, Image.FORMAT_RGBA8)
				im.convert(Image.FORMAT_RGBA8)
				out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(d * im.get_width(), 0))
				DirAccess.remove_absolute("res://art/%s%d%s.png" % [name, d, end])
			out.save_png("res://art/%s%s.png" % [name, end])

func raft() -> Array:
	var l := []
	for k in 9:
		var z := (k - 4) * 0.235
		var e := rng.randf_range(-0.12, 0.12)
		stem(l, [Vector3(-1.55 + e, 0.12, z), Vector3(1.55 + e, 0.12, z)], 0.125, 0.115, Color(0.50, 0.38, 0.25).lerp(Color(0.60, 0.50, 0.36), rng.randf()), 0.3, 11)
		for q in 40:
			var p := Vector3(1.55 + e, 0.12, z) + Vector3(0.01, rng.randf_range(-0.09, 0.09), rng.randf_range(-0.09, 0.09))
			l.append(leaf(p, p, 0.05, Vector3(1, 0.2, 0), Color(0.78, 0.63, 0.42), 1.0))
	for x: float in [-1.05, 0.0, 1.05]:
		stem(l, [Vector3(x, 0.27, -1.12), Vector3(x, 0.27, 1.12)], 0.06, 0.06, Color(0.42, 0.31, 0.21), 0.3, 9)
		for k in 9: for q in 5: l.append(leaf(Vector3(x - 0.08 + q * 0.035, 0.31, (k - 4) * 0.235 - 0.05), Vector3(x - 0.08 + q * 0.035, 0.31, (k - 4) * 0.235 + 0.05), 0.022, Vector3.UP, Color(0.72, 0.62, 0.40), 1.0))
	return l

func _hull(l: Array, long: float, wide: float, high: float, c: Color, inside: Color) -> void:
	for i in 72:
		var x0 := -long + i * long / 36.0
		var x1 := x0 + long / 36.0 * 1.2
		for k in 13:      # planks from the keel to the rim, on both sides
			var v := k / 12.0
			for sd: float in [-1.0, 1.0]:
				var f := func(x: float) -> Vector3:
					var u := clampf(absf(x / long), 0.0, 1.0)
					var w := wide * sqrt(maxf(0.0, 1.0 - pow(u, 2.6))) * pow(v, 0.55)
					return Vector3(x, high * v + 0.30 * high * pow(u, 3.0) * 1.6, sd * w)
				var a: Vector3 = f.call(x0)
				var b: Vector3 = f.call(minf(x1, long))
				var n := Vector3(signf(x0) * pow(absf(x0 / long), 4.0), -0.25 + 0.5 * (1.0 - v), sd).normalized()
				var line := 0.80 if k % 4 == 0 else 1.0
				l.append(leaf(a, b, high * 0.13 + 0.02, n, c.darkened(rng.randf() * 0.12), line * rng.randf_range(0.86, 1.05)))
				var inn := Vector3(1, 1, 0.90)
				l.append(leaf(a * inn + Vector3(0, 0.03, 0), b * inn + Vector3(0, 0.03, 0), high * 0.13 + 0.03, Vector3(-n.x, 0.8, -sd * 0.6), inside, (0.45 + 0.55 * v) * rng.randf_range(0.85, 1.05)))
				if k == 12: for q in 2: l.append(leaf(a + Vector3(0, 0.03 + q * 0.02, 0), b + Vector3(0, 0.03 + q * 0.02, 0), 0.055, Vector3(0, 1, 0), c.lightened(0.18), 1.0))

func canoe() -> Array:
	var l := []
	_hull(l, 2.35, 0.48, 0.42, Color(0.47, 0.31, 0.19), Color(0.62, 0.46, 0.30))
	for x: float in [-1.1, 0.3]: for k in 6: l.append(leaf(Vector3(x + k * 0.045, 0.34, -0.40), Vector3(x + k * 0.045, 0.34, 0.40), 0.05, Vector3.UP, Color(0.66, 0.52, 0.34), 0.95))
	return l

func sailboat() -> Array:
	var l := []
	_hull(l, 3.1, 0.95, 0.62, Color(0.45, 0.30, 0.20), Color(0.60, 0.46, 0.31))
	for k in 34: l.append(leaf(Vector3(-2.3 + k * 0.135, 0.33, -0.72), Vector3(-2.3 + k * 0.135, 0.33, 0.72), 0.13, Vector3.UP, Color(0.62, 0.48, 0.32).darkened(rng.randf() * 0.15), 0.85))
	for k in 6: l.append(leaf(Vector3(-1.9 + k * 0.05, 0.55, -0.80), Vector3(-1.9 + k * 0.05, 0.55, 0.80), 0.06, Vector3.UP, Color(0.68, 0.53, 0.35), 1.0))
	stem(l, [Vector3(0.55, 0.3, 0), Vector3(0.55, 5.9, 0)], 0.085, 0.05, Color(0.50, 0.38, 0.26), 0.2, 9)
	stem(l, [Vector3(0.55, 1.05, 0), Vector3(-2.35, 1.15, 0.55)], 0.05, 0.04, Color(0.50, 0.38, 0.26), 0.2, 7)
	for i in 64:      # the sail: bellied out, sewn from strips of hide
		var v := i / 63.0
		var y := lerpf(1.12, 5.7, v)
		var long := 2.75 * (1.0 - v) + 0.05
		var was := Vector3(0.50, y, 0)
		for k in 14:
			var u := (k + 1) / 14.0
			var p := Vector3(0.50 - long * u, y + 0.10 * u, 0.55 * u * (1.0 - v) + 0.55 * sin(u * PI) * (1.0 - v * 0.7))
			var f := leaf(was, p, 0.105, Vector3(-0.25 + 0.6 * (u - 0.5), 0.25, 1.0), Color(0.84, 0.77, 0.62).darkened(0.16 if i % 9 == 0 else rng.randf() * 0.05), 0.98)
			f["two"] = true
			l.append(f)
			was = p
	for e: Array in [[Vector3(0.55, 5.8, 0), Vector3(3.0, 0.85, 0)], [Vector3(0.55, 5.8, 0), Vector3(-3.0, 0.85, 0)]]: l.append(leaf(e[0], e[1], 0.022, Vector3(0, 0.5, 0.6), Color(0.66, 0.58, 0.42), 0.9))
	return l

# ------------------------------------------------------------ ground
func earth() -> void:
	const S := 512
	# cells: distance to the nearest edge between them (red), the cell's own number (green), and the edges of smaller cells (blue)
	var out := Image.create(S, S, false, Image.FORMAT_RGB8)
	var sets := []
	for many: int in [7, 13]:
		rng.seed = 60 + many
		var pts := {}
		for y in many: for x in many: pts[Vector2i(x, y)] = [Vector2(x + rng.randf_range(0.12, 0.88), y + rng.randf_range(0.12, 0.88)) / many, rng.randf()]
		sets.append([many, pts])
	for y in S:
		for x in S:
			var res := []
			for s: Array in sets:
				var many: int = s[0]
				var p := Vector2(x + 0.5, y + 0.5) / S
				var c := Vector2i((p * many).floor())
				var d1 := 9.0
				var a := Vector2.ZERO
				var own := 0.0
				var near := []
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var k := c + Vector2i(dx, dy)
						var w := Vector2i(posmod(k.x, many), posmod(k.y, many))
						var q: Vector2 = s[1][w][0] + Vector2(k - w) / many
						near.append(q)
						if q.distance_squared_to(p) < d1:
							d1 = q.distance_squared_to(p)
							a = q
							own = s[1][w][1]
				var e := 9.0
				for q: Vector2 in near: if q != a: e = minf(e, ((a + q) * 0.5 - p).dot((q - a).normalized()))
				res.append([e * many, own])
			out.set_pixel(x, y, Color(res[0][0], res[0][1], res[1][0]))
	out.save_png("res://art/ground_cells.png")
	print("cells")
	# rock: worn slabs, lit from the south-west
	var hs := []
	var ns := []
	for i in 3:
		var n := FastNoiseLite.new()
		n.seed = 90 + i
		n.frequency = [0.006, 0.02, 0.07][i]
		n.fractal_octaves = 4
		if i == 1: n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		ns.append(n.get_seamless_image(S, S))
	for y in S:
		for x in S:
			var e: Color = out.get_pixel((x + int(ns[2].get_pixel(x, y).r * 26.0)) % S, (y + int(ns[1].get_pixel(x, y).r * 26.0)) % S)
			hs.append(ns[0].get_pixel(x, y).r * 1.5 + (1.0 - ns[1].get_pixel(x, y).r) * 0.5 + ns[2].get_pixel(x, y).r * 0.22 + smoothstep(0.0, 0.09, e.r) * 0.10 + e.g * 0.35 * smoothstep(0.0, 0.05, e.r))
	var im := Image.create(S, S, false, Image.FORMAT_RGB8)
	for y in S:
		for x in S:
			var h: float = hs[y * S + x]
			var dx: float = hs[y * S + (x + 1) % S] - hs[y * S + posmod(x - 1, S)]
			var dy: float = hs[posmod(y + 1, S) * S + x] - hs[posmod(y - 1, S) * S + x]
			var l := clampf(0.74 + dx * 4.2 - dy * 3.4, 0.30, 1.30) * lerpf(0.86, 1.10, clampf(h - 0.7, 0.0, 1.0))
			var c := Color(0.50, 0.475, 0.44).lerp(Color(0.44, 0.45, 0.46), ns[0].get_pixel(y, x).r)
			im.set_pixel(x, y, Color(c.r * l, c.g * l, c.b * l))
	im.save_png("res://art/ground_rock.png")
	print("rock")

func wilds() -> void:
	await earth()
	await trees()
	await finds()
	await marks()
	await boats()

## Everything of this file side by side, to look at
func sheet_all() -> void:
	var out := Image.create(2000, 1500, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.34, 0.38, 0.22))
	var x := 0
	var y := 0
	var tall := 0
	for f in DirAccess.get_files_at("res://art"):
		var n := f.get_basename()
		if not f.ends_with(".png") or n.ends_with("_n") or n.ends_with("_shadow"): continue
		if not Kinds.SIZES.keys().any(func(k: String) -> bool: return n.begins_with(k)): continue
		var im := Image.load_from_file("res://art/" + f)
		im.convert(Image.FORMAT_RGBA8)
		if im.get_height() > 420: im.resize(im.get_width() * 420 / im.get_height(), 420)
		if im.get_width() > 1900: im.resize(1900, im.get_height() * 1900 / im.get_width())
		if x + im.get_width() > 2000:
			x = 0
			y += tall
			tall = 0
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, y))
		x += im.get_width()
		tall = maxi(tall, im.get_height())
	out.save_png("user://wilds.png")
