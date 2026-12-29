class_name Tyrant extends RefCounted
## Tyrannosaurus after its skeleton: a barrel chest over a narrow waist, a short bull neck, thighs that
## run into the hips and tail, and a skull broad behind the eyes. Lofts give the masses; sculpt()
## raises the muscles, ribs and bosses on them. Rest pose: hips at (0, 0.79, 0), facing +z.

static func _at(p: Vector3, c: Vector3, r: Vector3) -> float: return exp(-((p - c) / r).length_squared())

static func _along(p: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var d := b - a
	var q := a + d * clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
	return exp(-p.distance_squared_to(q) / (r * r))

static func body(m: DinoMesh) -> void:
	var first := m.points.size()
	m.loft([
		[Vector3(0, 0.63, -1.70), 0.004, 0.005, 6],
		[Vector3(0, 0.655, -1.55), 0.017, 0.021, 6],
		[Vector3(0, 0.695, -1.30), 0.036, 0.046, 6],
		[Vector3(0, 0.735, -1.06), 0.055, 0.073, [5, 6, 0.88]],
		[Vector3(0, 0.768, -0.84), 0.077, 0.102, [5, 6, 0.5]],
		[Vector3(0, 0.788, -0.62), 0.104, 0.133, 5],
		[Vector3(0, 0.802, -0.42), 0.131, 0.165, [0, 5, 0.75]],
		[Vector3(0, 0.807, -0.23), 0.147, 0.192, [0, 5, 0.18]],
		[Vector3(0, 0.795, -0.05), 0.156, 0.208, 0],
		[Vector3(0, 0.774, 0.10), 0.176, 0.224, 0],
		[Vector3(0, 0.760, 0.23), 0.194, 0.240, 0],
		[Vector3(0, 0.768, 0.34), 0.187, 0.229, [0, 1, 0.16]],
		[Vector3(0, 0.806, 0.45), 0.160, 0.200, [0, 1, 0.52]],
		[Vector3(0, 0.853, 0.55), 0.134, 0.168, [1, 2, 0.30]],
		[Vector3(0, 0.888, 0.65), 0.120, 0.146, [1, 2, 0.78]],
		[Vector3(0, 0.902, 0.75), 0.117, 0.134, [2, 3, 0.35]],
		[Vector3(0, 0.900, 0.84), 0.106, 0.112, [2, 3, 0.85]],
		[Vector3(0, 0.888, 0.90), 0.02, 0.03, 3],
	], 0, 44, 6)
	m.sculpt(first, func(p: Vector3, n: Vector3) -> float:
		var x := absf(p.x)
		var q := Vector3(x, p.y, p.z)
		var top := smoothstep(0.35, 0.95, n.y)
		var side := 1.0 - absf(n.y)
		var trunk := smoothstep(-1.5, -0.8, p.z)
		var d := 0.0
		# Spines of the vertebrae between two long muscles of the back
		d += top * trunk * (0.013 * exp(-pow(x / 0.017, 2.0)) * (0.85 + 0.15 * sin(p.z * 95.0)) - 0.007 * exp(-pow((x - 0.040) / 0.017, 2.0)) + 0.009 * exp(-pow((x - 0.078) / 0.028, 2.0)))
		# The tail muscle that pulls the thigh, split from the one above it
		var line := 0.806 + minf(0.0, p.z + 0.4) * 0.085
		d -= 0.011 * exp(-pow((p.y - line) / 0.016, 2.0)) * side * smoothstep(-0.22, -0.38, p.z) * smoothstep(-1.45, -0.9, p.z)
		d += 0.010 * _along(q, Vector3(0.11, 0.735, -0.30), Vector3(0.05, 0.715, -0.95), 0.050)
		# Hip blade, waist, ribs and belly
		d += 0.017 * _along(q, Vector3(0.105, 0.945, -0.20), Vector3(0.115, 0.935, 0.09), 0.042)
		d -= 0.021 * _at(q, Vector3(0.18, 0.76, 0.145), Vector3(0.09, 0.105, 0.055))
		var ribs := smoothstep(0.10, 0.19, p.z) * smoothstep(0.42, 0.32, p.z) * smoothstep(0.57, 0.66, p.y) * smoothstep(0.93, 0.84, p.y)
		d += ribs * 0.0042 * sin((p.z + (p.y - 0.75) * 0.42) * 118.0)
		d += 0.012 * _along(q, Vector3(0.05, 0.545, 0.16), Vector3(0.05, 0.60, -0.10), 0.05)
		# Shoulder blade, the muscle over its joint, and the breast
		d += 0.017 * _along(q, Vector3(0.150, 0.880, 0.155), Vector3(0.175, 0.735, 0.345), 0.034)
		d -= 0.009 * _along(q, Vector3(0.165, 0.830, 0.120), Vector3(0.185, 0.690, 0.270), 0.026)
		d += 0.022 * _at(q, Vector3(0.165, 0.685, 0.365), Vector3(0.06, 0.062, 0.062))
		d += 0.017 * _at(q, Vector3(0.080, 0.590, 0.375), Vector3(0.07, 0.06, 0.09))
		# The neck lifts a head as heavy as a cow: cords from skull to shoulder, a soft throat below
		d += 0.017 * _along(q, Vector3(0.055, 0.995, 0.44), Vector3(0.075, 1.020, 0.80), 0.040)
		d -= 0.012 * _along(q, Vector3(0.130, 0.930, 0.47), Vector3(0.112, 0.955, 0.77), 0.020)
		d += 0.013 * _along(q, Vector3(0.150, 0.850, 0.46), Vector3(0.112, 0.895, 0.79), 0.030)
		d -= 0.010 * _along(q, Vector3(0.130, 0.775, 0.49), Vector3(0.095, 0.835, 0.79), 0.018)
		d += 0.012 * smoothstep(-0.5, -0.95, n.y) * smoothstep(0.46, 0.60, p.z)
		return d)
	# Loose skin from the jaw to the chest
	first = m.points.size()
	m.loft([
		[Vector3(0, 0.630, 0.36), 0.03, 0.02, [0, 1, 0.2]],
		[Vector3(0, 0.655, 0.47), 0.070, 0.050, [0, 1, 0.6]],
		[Vector3(0, 0.714, 0.58), 0.066, 0.046, [1, 2, 0.45]],
		[Vector3(0, 0.760, 0.70), 0.060, 0.038, [2, 3, 0.25]],
		[Vector3(0, 0.785, 0.84), 0.050, 0.026, [3, 4, 0.4]],
		[Vector3(0, 0.785, 0.93), 0.012, 0.010, [3, 4, 0.6]],
	], 0, 18, 5)
	m.sculpt(first, func(p: Vector3, _n: Vector3) -> float: return 0.0035 * sin(p.z * 130.0 - absf(p.x) * 60.0))

static func leg(m: DinoMesh, i: int, s: float) -> void:
	var thigh := 7 + i * 4
	var shin := thigh + 1
	var heel := thigh + 2
	var first := m.points.size()
	m.loft([
		[Vector3(s * 0.088, 0.930, -0.060), 0.020, 0.070, 0],
		[Vector3(s * 0.112, 0.880, -0.070), 0.060, 0.148, [0, thigh, 0.12]],
		[Vector3(s * 0.134, 0.810, -0.076), 0.083, 0.186, [0, thigh, 0.42]],
		[Vector3(s * 0.151, 0.730, -0.060), 0.091, 0.182, [0, thigh, 0.80]],
		[Vector3(s * 0.164, 0.650, -0.018), 0.084, 0.150, thigh],
		[Vector3(s * 0.173, 0.578, 0.036), 0.068, 0.110, thigh],
		[Vector3(s * 0.178, 0.522, 0.072), 0.054, 0.076, [thigh, shin, 0.34]],
		[Vector3(s * 0.180, 0.470, 0.062), 0.043, 0.058, [thigh, shin, 0.86]],
		[Vector3(s * 0.182, 0.420, 0.030), 0.020, 0.030, shin],
	], 0, 32, 5)
	m.sculpt(first, func(p: Vector3, n: Vector3) -> float:
		var q := Vector3(absf(p.x), p.y, p.z)
		var out := smoothstep(0.1, 0.8, n.x * s)
		var d := 0.0
		d += out * 0.013 * _along(q, Vector3(0.20, 0.86, 0.045), Vector3(0.235, 0.575, 0.085), 0.042)      # the front of the thigh
		d -= out * 0.012 * _along(q, Vector3(0.21, 0.86, -0.035), Vector3(0.245, 0.570, 0.035), 0.018)
		d += out * 0.012 * _along(q, Vector3(0.21, 0.82, -0.105), Vector3(0.235, 0.590, -0.010), 0.040)
		d -= out * 0.010 * _along(q, Vector3(0.20, 0.81, -0.185), Vector3(0.225, 0.610, -0.070), 0.018)
		d += 0.012 * _at(q, Vector3(0.190, 0.515, 0.130), Vector3(0.05, 0.035, 0.05))      # kneecap
		return d)
	first = m.points.size()
	m.loft([
		[Vector3(s * 0.178, 0.535, 0.060), 0.030, 0.045, [thigh, shin, 0.45]],
		[Vector3(s * 0.181, 0.492, 0.050), 0.050, 0.074, [thigh, shin, 0.72]],
		[Vector3(s * 0.185, 0.435, 0.012), 0.057, 0.086, shin],
		[Vector3(s * 0.189, 0.375, -0.026), 0.049, 0.070, shin],
		[Vector3(s * 0.193, 0.312, -0.060), 0.034, 0.046, shin],
		[Vector3(s * 0.197, 0.258, -0.085), 0.031, 0.040, [shin, heel, 0.45]],
		[Vector3(s * 0.198, 0.212, -0.070), 0.026, 0.030, heel],
	], 0, 24, 5)
	m.sculpt(first, func(p: Vector3, n: Vector3) -> float:
		var q := Vector3(absf(p.x), p.y, p.z)
		var out := smoothstep(0.0, 0.8, n.x * s)
		return out * (0.010 * _along(q, Vector3(0.232, 0.49, 0.0), Vector3(0.232, 0.36, -0.06), 0.030) - 0.008 * _along(q, Vector3(0.235, 0.50, 0.045), Vector3(0.225, 0.33, -0.03), 0.013)) + 0.005 * _along(q, Vector3(0.193, 0.35, -0.095), Vector3(0.198, 0.235, -0.125), 0.016))      # calf, shin bone and heel cord

## The same hinge and jaw rest angle as Theropods._head, which build() pitches afterwards.
static func head(m: DinoMesh) -> void:
	var root: Vector3 = m.j[2] - Vector3.UP * 0.052
	var hinge := m.start(4)
	var drop := Basis(Vector3.RIGHT, Gait.TWO[m.rig].jaw[1] * Gait.AJAR)
	var l := 0.40
	const BIG := 1.13
	var line := func(t: float) -> float: return 0.010 * sin(1.1 + t * 5.0) - 0.004 * t      # the lip curves down, then up to the tip
	# distance along the snout, half width, height above the lip
	var face := [[-0.27, 0.060, 0.100], [-0.17, 0.118, 0.170], [-0.05, 0.138, 0.196], [0.08, 0.134, 0.200], [0.20, 0.112, 0.188],
		[0.33, 0.089, 0.168], [0.50, 0.076, 0.154], [0.68, 0.070, 0.142], [0.84, 0.064, 0.122], [0.95, 0.050, 0.090], [1.0, 0.018, 0.040]]
	var top := []
	var jaw := []
	var roof := []
	var floor_ := []
	for f: Array in face:
		f = [f[0], f[1] * BIG, f[2] * BIG]
		var a := root + Vector3(0, line.call(f[0]), f[0] * l)
		top.append([a + Vector3.UP * (f[2] * 0.5 - 0.012), f[1], f[2] * 0.5 + 0.010, 3])
		if f[0] < -0.12: continue
		var lip := hinge + drop * (a - hinge)
		var lower: float = lerpf(0.088, 0.052, clampf(f[0] * 1.25, 0.0, 1.0)) * (0.45 if f[0] >= 1.0 else 1.0)
		roof.append([a + Vector3(0, -0.010, 0), f[1] * 0.70, 0.006, 3])
		jaw.append([lip + drop * Vector3(0, -lower * 0.52, -0.012), f[1] * 0.88, lower * 0.62, 4])
		floor_.append([lip + drop * Vector3(0, 0.004, -0.014), f[1] * 0.62, 0.006, 4])
	var first := m.points.size()
	m.loft(top, 0, 40, 6)
	m.sculpt(first, func(p: Vector3, n: Vector3) -> float:
		var q := Vector3(absf(p.x) / BIG, (p.y - root.y) / BIG, (p.z - root.z) / l)
		var up := smoothstep(0.2, 0.9, n.y)
		var d := 0.0
		d += 0.017 * _at(q, Vector3(0.080, 0.176, 0.255), Vector3(0.034, 0.024, 0.060))      # boss before the eye
		d += 0.019 * _at(q, Vector3(0.112, 0.168, 0.075), Vector3(0.036, 0.028, 0.065))      # and the larger one behind it
		d -= 0.017 * _at(q, Vector3(0.112, 0.128, 0.170), Vector3(0.045, 0.024, 0.050))      # the socket
		d -= 0.012 * _at(q, Vector3(0.080, 0.088, 0.480), Vector3(0.045, 0.036, 0.115))      # the hollow in the snout
		d += 0.007 * _along(q, Vector3(0.085, 0.040, 0.30), Vector3(0.066, 0.042, 0.85), 0.020)      # upper jaw bone over the teeth
		d += 0.014 * _at(q, Vector3(0.140, 0.040, 0.030), Vector3(0.05, 0.036, 0.11))      # cheekbone
		d += 0.013 * _at(q, Vector3(0.090, 0.185, -0.10), Vector3(0.045, 0.04, 0.09))      # jaw muscle through the skull roof
		d -= 0.010 * up * exp(-pow(q.x / 0.020, 2.0)) * smoothstep(0.02, -0.12, q.z)
		d += up * smoothstep(0.24, 0.36, q.z) * smoothstep(0.95, 0.80, q.z) * exp(-pow(q.x / 0.022, 2.0)) * (0.007 + 0.0035 * sin(q.z * 74.0) + 0.002 * sin(q.z * 131.0))      # rough ridge on the nose
		d -= 0.010 * _at(q, Vector3(0.046, 0.082, 0.905), Vector3(0.022, 0.015, 0.028))
		d += 0.004 * exp(-pow((q.y - 0.004) / 0.012, 2.0)) * (1.0 + 0.35 * sin(q.z * 82.0))      # lips
		return d)
	first = m.points.size()
	m.loft(jaw, 0, 28, 6)
	m.sculpt(first, func(p: Vector3, n: Vector3) -> float:
		var q := drop.inverse() * (p - hinge)
		var z := (q.z + hinge.z - root.z) / l
		return 0.011 * exp(-pow((z - 0.10) / 0.12, 2.0)) * (1.0 - absf(n.y)) + 0.003 * smoothstep(-0.3, -0.9, n.y) * sin(z * 48.0))
	m.loft(roof, 7, 12, 2)
	m.loft(floor_, 7, 12, 2)
	m.loft([[hinge + drop * Vector3(0, -0.006, 0.05), 0.030, 0.008, 4], [hinge + drop * Vector3(0, 0.006, 0.17), 0.034, 0.010, 4], [hinge + drop * Vector3(0, 0.004, 0.28), 0.018, 0.006, 4]], 7, 10, 3)      # tongue
	for s: float in [-1.0, 1.0]:
		var eye := root + Vector3(s * 0.112 * BIG, 0.133 * BIG, 0.170 * l)
		m.egg(eye - Vector3(s * 0.006, 0, 0), Vector3(0.012, 0.0165, 0.0195), 3, 5, Vector3.ZERO, 14)
		m.eye(eye, 0.0125, 3, s)
		m.loft([      # a heavy lid shades it
			[eye + Vector3(-s * 0.004, 0.006, -0.026), 0.003, 0.003, 3], [eye + Vector3(s * 0.005, 0.0125, -0.008), 0.0075, 0.0055, 3],
			[eye + Vector3(s * 0.003, 0.0125, 0.012), 0.0075, 0.0055, 3], [eye + Vector3(-s * 0.010, 0.004, 0.030), 0.003, 0.003, 3]], 0, 9, 3)
		m.egg(root + Vector3(s * 0.050 * BIG, 0.080 * BIG, 0.905 * l), Vector3(0.005, 0.0065, 0.011), 3, 9, Vector3(0.3, -0.4 * s, 0), 10)
		for i in 11:
			var t := 0.24 + i * 0.066
			var width: float = BIG * lerpf(0.082, 0.040, smoothstep(0.2, 1.0, t))
			var at := root + Vector3(s * width, line.call(t) - 0.004, l * t)
			var size := 0.031 * (1.0 + 0.30 * sin(i * 2.3)) * (0.75 if t > 0.82 else 1.0)
			m.spike(at, at - Vector3(0, size, size * 0.26), size * 0.24, 3, 3)
			var tooth := hinge + drop * (at - hinge - Vector3(s * 0.006, 0.002, 0.016))
			m.spike(tooth, tooth + drop * Vector3(0, size * 0.62, -0.004), size * 0.20, 4, 3)
