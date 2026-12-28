extends "res://art/bake/bake.gd"
## The healing (and poisonous) plants.  godot --path game res://art/bake/herbs.tscn -- herbs   (or: herbs moss mint)

const SIZE := Vector2(1.3, 1.3)
const FOOT := 0.72

func bend(list: Array, root: Vector3, way: Vector3, tall: float, lean: float, w: float, c: Color) -> Vector3:      # a stem; gives its tip
	var was := root
	for t in range(1, 7):
		var f := t / 6.0
		var p := root + way * lean * f * f + Vector3(0, tall * f, 0)
		list.append(leaf(was, p, w * (1.25 - 0.6 * f), way * 0.3 + Vector3(0, 0.5, 0.8), c, 0.45 + 0.5 * f))
		was = p
	return was

func blade(list: Array, from: Vector3, way: Vector3, long: float, wide: float, up: float, c: Color, toothed := false) -> void:
	var side := way.cross(Vector3.UP).normalized()
	for t in 14:
		var f := t / 13.0
		var p := from + way * long * f + Vector3(0, up * sin(f * 2.4), 0)
		var w := wide * sin(PI * minf(1.0, f * 0.92 + 0.08)) * (0.72 if toothed and t % 2 == 0 else 1.0) + 0.006
		for sd: float in [-1.0, 1.0]:
			list.append(leaf(p, p + side * sd * w + way * w * 0.35 + Vector3(0, w * 0.12, 0), long / 11.0, Vector3(0, 1, 0) + side * sd * -0.5 + way * 0.25, c, (0.6 + 0.4 * f) * rng.randf_range(0.88, 1.1)))
		list.append(leaf(p, p + way * long / 13.0, 0.012, Vector3.UP, c.lightened(0.28), 1.0))

func ball(list: Array, p: Vector3, r: float, c: Color, l := 1.0) -> void: list.append(leaf(p, p, r * 2.0, Vector3(0, 0.8, 0.5) + around() * 0.3, c, l))

func turn(k: int, of: int, wob := 0.3) -> Vector3:
	var a := k * TAU / of + rng.randf_range(-wob, wob)
	return Vector3(cos(a), 0, sin(a))

func umbel(list: Array, spots: bool) -> void:      # yarrow and its deadly double
	var green := Color(0.34, 0.44, 0.24) if not spots else Color(0.28, 0.46, 0.18)
	for k in 9: blade(list, Vector3.ZERO, turn(k, 9), rng.randf_range(0.28, 0.40), 0.05 if not spots else 0.10, 0.12, green, true)
	for k in 6:
		var tip := bend(list, turn(k, 6) * 0.04, turn(k, 6), rng.randf_range(0.42, 0.62), 0.20, 0.022, green if not spots else Color(0.50, 0.24, 0.32))
		for m in 34:
			var a := m * 2.4
			var r := sqrt(m / 34.0) * 0.12
			ball(list, tip + Vector3(cos(a) * r, (0.02 if not spots else 0.05) * (1.0 - r * 7.0), sin(a) * r), 0.015, Color(0.90, 0.88, 0.80) if not spots else Color(0.93, 0.95, 0.90))

func herb(name: String) -> Array:
	rng.seed = hash(name)
	var list := []
	match name:
		"yarrow": umbel(list, false)
		"hemlock": umbel(list, true)
		"plantain":
			for k in 10: blade(list, Vector3.ZERO, turn(k, 10), rng.randf_range(0.30, 0.42), 0.095, 0.12, Color(0.30, 0.48, 0.17))
			for k in 5:
				var tip := bend(list, Vector3.ZERO, turn(k, 5), rng.randf_range(0.36, 0.50), 0.10, 0.014, Color(0.42, 0.46, 0.24))
				for m in 8: ball(list, tip + Vector3(0, m * 0.014, 0), 0.018, Color(0.44, 0.34, 0.20))
		"marigold":
			for k in 11: blade(list, Vector3(0, 0.05, 0), turn(k, 11), rng.randf_range(0.20, 0.32), 0.05, 0.14, Color(0.36, 0.50, 0.20))
			for k in 7:
				var tip := bend(list, turn(k, 7) * 0.03, turn(k, 7), rng.randf_range(0.28, 0.44), 0.17, 0.016, Color(0.36, 0.48, 0.20))
				for m in 13: list.append(leaf(tip, tip + turn(m, 13) * 0.075 + Vector3(0, 0.012, 0), 0.026, Vector3(0, 1, 0.3), Color(0.98, 0.56, 0.10), rng.randf_range(0.85, 1.1)))
				ball(list, tip + Vector3(0, 0.014, 0.0), 0.024, Color(0.62, 0.30, 0.08))
		"sorrel":
			for k in 13:
				bend(list, Vector3.ZERO, turn(k, 13), 0.16, 0.12, 0.016, Color(0.62, 0.20, 0.16))
				blade(list, turn(k, 13) * 0.10 + Vector3(0, 0.12, 0), turn(k, 13), rng.randf_range(0.16, 0.26), 0.055, 0.10, Color(0.38, 0.54, 0.18))
			for k in 3:
				var tip := bend(list, Vector3.ZERO, turn(k, 3), 0.46, 0.08, 0.016, Color(0.60, 0.24, 0.18))
				for m in 16: ball(list, tip + Vector3(rng.randf_range(-0.03, 0.03), -m * 0.013, rng.randf_range(-0.03, 0.03)), 0.014, Color(0.68, 0.26, 0.20))
		"valerian":
			for k in 8: blade(list, Vector3(0, 0.03, 0), turn(k, 8), rng.randf_range(0.24, 0.34), 0.06, 0.12, Color(0.28, 0.44, 0.20), true)
			for k in 4:
				var tip := bend(list, turn(k, 4) * 0.03, turn(k, 4), rng.randf_range(0.46, 0.62), 0.12, 0.02, Color(0.36, 0.42, 0.24))
				for m in 38: ball(list, tip + around() * Vector3(0.085, 0.045, 0.085), 0.013, Color(0.90, 0.66, 0.76).lerp(Color(0.98, 0.88, 0.92), rng.randf()))
		"comfrey", "foxglove":
			var fox := name == "foxglove"
			for k in 11: blade(list, Vector3.ZERO, turn(k, 11), rng.randf_range(0.28, 0.40), 0.085, 0.16, Color(0.26, 0.42, 0.18) if not fox else Color(0.36, 0.48, 0.30))
			for k in 4:
				var way := turn(k, 4)
				var tip := bend(list, way * 0.03, way, rng.randf_range(0.50, 0.68) * (1.0 if fox else 0.78), 0.10 if fox else 0.20, 0.022, Color(0.34, 0.44, 0.22))
				for m in 9 if fox else 6:
					var p := tip + Vector3(0, -m * (0.036 if fox else 0.018), 0) + turn(m * 2, 5) * (0.02 + 0.004 * m)
					list.append(leaf(p, p + turn(m * 2, 5) * 0.035 + Vector3(0, -0.05, 0.015), 0.042, Vector3(0, 0.5, 0.8), Color(0.62, 0.26, 0.60) if fox else Color(0.46, 0.30, 0.64), rng.randf_range(0.85, 1.15)))
		"mint":
			for k in 9:
				var way := turn(k, 9)
				var tip := bend(list, way * 0.05, way, rng.randf_range(0.24, 0.40), 0.16, 0.018, Color(0.36, 0.34, 0.24))
				for m in 5:
					var p := (way * 0.05).lerp(tip, 0.25 + m * 0.18)
					for sd in 2: blade(list, p, turn(m + sd * 4, 8), 0.12 - m * 0.012, 0.036, 0.03, Color(0.26, 0.54, 0.30), true)
		"wormwood":
			for k in 12:
				var way := turn(k, 12)
				var tip := bend(list, way * 0.04, way, rng.randf_range(0.30, 0.52), 0.22, 0.016, Color(0.56, 0.60, 0.52))
				for m in 16:
					var p := (way * 0.04).lerp(tip, 0.2 + m * 0.05)
					list.append(leaf(p, p + (around() + Vector3(0, 0.6, 0)).normalized() * 0.085, 0.022, Vector3(0, 1, 0.3), Color(0.62, 0.68, 0.60), rng.randf_range(0.7, 1.1)))
		"lungwort":
			for k in 10: 
				var way := turn(k, 10)
				var long := rng.randf_range(0.26, 0.38)
				blade(list, Vector3.ZERO, way, long, 0.09, 0.13, Color(0.24, 0.42, 0.24))
				for m in 7: ball(list, way * long * rng.randf_range(0.25, 0.9) + Vector3(rng.randf_range(-0.04, 0.04), 0.14, rng.randf_range(-0.04, 0.04)), 0.014, Color(0.76, 0.84, 0.76))
			for k in 6: ball(list, turn(k, 6) * 0.07 + Vector3(0, 0.30, 0), 0.026, Color(0.36, 0.42, 0.82) if k % 2 else Color(0.84, 0.44, 0.60))
		"moss":
			for m in 2600:
				var n := around()
				if n.y < 0.0: continue
				var b := Vector3(cos(m % 7 * 0.9) * 0.24 * float(m % 7 > 0), 0, sin(m % 7 * 0.9) * 0.18 * float(m % 7 > 0))
				var p := b + n * Vector3(0.19, 0.13, 0.17)
				list.append(leaf(p, p + (n + around() * 0.7).normalized() * 0.045, 0.034, n, Color(0.60, 0.68, 0.36).lerp(Color(0.76, 0.76, 0.50), rng.randf()), (0.45 + 0.6 * n.y) * rng.randf_range(0.8, 1.15)))
		"willow":
			for k in 13:
				var way := turn(k, 13)
				var tip := bend(list, way * 0.05, way, rng.randf_range(0.46, 0.76), 0.26, 0.030, Color(0.52, 0.44, 0.30))
				for m in 12:
					var p := (way * 0.05).lerp(tip, 0.25 + m * 0.065)
					var out := (turn(m, 5) + Vector3(0, 0.5, 0)).normalized()
					list.append(leaf(p, p + out * 0.10, 0.020, Vector3(0, 1, 0.3), Color(0.44, 0.56, 0.30), rng.randf_range(0.7, 1.15)))
		"cut":
			for k in 9: bend(list, turn(k, 9) * 0.05, turn(k, 9), rng.randf_range(0.05, 0.12), 0.03, 0.022, Color(0.44, 0.48, 0.26))
	return list

func herbs() -> void:
	for n: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["yarrow", "hemlock", "plantain", "marigold", "sorrel", "valerian", "comfrey", "foxglove", "mint", "wormwood", "lungwort", "moss", "willow", "cut"]:
		await plant("herb_" + n, herb(n), SIZE, FOOT, 64.0)
