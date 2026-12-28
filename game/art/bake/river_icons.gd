extends "res://art/bake/made.gd"
## godot --path game res://art/bake/river_icons.tscn -- river_icons

const K = preload("res://art/bake/sculpt_kit.gd")
const WATER := Color(0.045, 0.28, 0.36)
const FOAM := Color(0.41, 0.66, 0.63)
const GRASS := Color(0.25, 0.34, 0.065)

func river_icons(_a: PackedStringArray) -> void:
	for job: String in ["channel", "ditch", "reservoir", "dam", "sluice", "weir", "waterwheel"]:
		var s := K.new()
		s.rng.seed = hash(job)
		s.at = Transform3D(Basis(Vector3.UP, -0.55), Vector3.ZERO)
		match job:
			"channel", "ditch": _banks(s, job == "channel")
			"reservoir": _pool(s)
			"dam", "sluice": _gate(s, job == "sluice")
			"weir": _weir(s)
			"waterwheel": _wheel(s)
		s.set_on(mat)
		var r := s.bounds(0.57)
		var wide := maxf(r.size.x, r.size.y) * 1.09
		var mid := Vector2(0.5 - r.get_center().x / wide, 0.5 + r.get_center().y / wide)
		var im := await take(Vector2i(192, 192), {"layer": 0, "elev": 0.57, "cell": Vector2.ONE * wide, "mid": mid, "grain": wide / 2.4, "ground": false})
		edge(im, 3).save_png("res://art/icons/river_%s.png" % job)

func _water(s: K, width: float, length: float) -> void:
	s.box(Vector3(0, -0.06, 0), Vector3(width, 0.09, length), WATER, K.PLAIN, 0, 0, 0, 0.06).gloss(0.5)
	for i in 8:
		s.egg(Vector3(s.rnd() * width * 0.8, 0.03, s.rnd() * length * 0.73), Vector3(0.021, 0.009, 0.12), FOAM)

func _banks(s: K, wet: bool) -> void:
	if wet: _water(s, 0.40, 1.05)
	else: s.box(Vector3(0, -0.14, 0), Vector3(0.38, 0.07, 1.05), K.SOIL, K.EARTH)
	for side: int in [-1, 1]:
		var p := Vector3(0.57 * side, 0, 0)
		s.box(p, Vector3(0.27, 0.25, 1.04), K.WETCLAY, K.EARTH, 0, 0, side * 0.27, 0.08)
		s.box(p + Vector3(0, 0.24, 0), Vector3(0.22, 0.042, 1.01), GRASS, K.FUR, 0, 0, side * 0.27)
		for i in 7:
			var reed := p + Vector3(s.rnd() * 0.15, 0.24, s.rnd() * 0.92)
			s.blade(reed, reed + Vector3(s.rnd() * 0.18, s.rnd(0.1, 0.34), 0.08), 0.074, 0.02, s.vary(GRASS), K.FUR)

func _pool(s: K) -> void:
	s.egg(Vector3.ZERO, Vector3(1.14, 0.28, 1.03), K.WETCLAY, K.EARTH)
	s.egg(Vector3(0, 0.24, 0), Vector3(0.93, 0.054, 0.85), WATER).gloss(0.4)
	for i in 16:
		var angle := TAU * i / 16.0
		var bank := Vector3(cos(angle), 0.24, 0.9 * sin(angle))
		s.egg(bank, Vector3(0.19, s.rnd(0.11, 0.24), 0.24), s.vary(K.STONE), K.ROCK, 0, -angle)
		if i % 4 == 0: s.egg(bank * 0.51 + Vector3.UP * 0.17, Vector3(0.12, 0.015, 0.025), FOAM)

func _gate(s: K, sluice: bool) -> void:
	_water(s, 0.82, 0.70)
	for side: int in [-1, 1]:
		var base := Vector3(side * 0.72, -0.14, 0.12)
		var top := base + Vector3.UP * (1.72 if sluice else 1.0)
		s.tube(base, top, 0.105, 0.09, K.BARKY, K.BARK)
		s.rope_round(top - Vector3.UP * 0.16, Vector3.UP, 0.10, 3, 0.027)
	for i in 4:
		var y := i * 0.18 + (0.59 if sluice else 0.1)
		s.box(Vector3(0, y, -0.04), Vector3(0.85, 0.085, 0.095), s.vary(K.PALE))
	if sluice:
		s.box(Vector3(0, 1.48, 0), Vector3(0.90, 0.07, 0.09), K.PALE)
		s.rod(Vector3(0, 1.08, 0), Vector3(0, 1.57, 0), 0.046, 0.046, K.CORD, K.ROPE)
		s.rope_round(Vector3(0, 1.48, 0), Vector3.RIGHT, 0.12, 4, 0.034)
	else:
		for i in 7: s.egg(Vector3(i * 0.26 - 0.8, 0.095, 0.29), Vector3(0.17, 0.16, 0.16), s.vary(K.STONE), K.ROCK)

func _weir(s: K) -> void:
	_water(s, 0.96, 0.88)
	for side: int in [-1, 1]:
		var first := Vector3(side * 0.89, 0, -0.63)
		var last := Vector3(side * 0.14, 0, 0.61)
		for i in 9:
			var p := first.lerp(last, i / 8.0)
			s.tube(p, p + Vector3.UP * s.rnd(0.53, 0.73), 0.084, 0.044, s.vary(K.PALE))
		for y: float in [0.17, 0.43]:
			s.rod(first + Vector3.UP * y, last + Vector3.UP * y, 0.061, 0.061, K.BARKY)

func _wheel(s: K) -> void:
	var hub := Vector3.UP * 0.93
	for z: float in [-0.22, 0.22]:
		s.ring(hub + Vector3.BACK * z, Vector3.BACK, 0.81, 0.071, K.PALE, K.WOOD)
		for i in 8:
			var angle := i * TAU / 8.0
			var axis := Vector3(cos(angle), sin(angle), 0)
			s.rod(hub + Vector3.BACK * z, hub + Vector3.BACK * z + axis * 0.79, 0.07, 0.044, K.BARKY)
			if z > 0: s.box(hub + axis * 0.88, Vector3(0.15, 0.049, 0.31), s.vary(K.PALE), K.WOOD, 0, 0, angle)
	s.tube(hub - Vector3.BACK * 0.49, hub + Vector3.BACK * 0.49, 0.15, 0.14, K.PALE)
	s.rope_round(hub + Vector3.BACK * 0.34, Vector3.BACK, 0.15, 3, 0.026, K.LEATHER)
