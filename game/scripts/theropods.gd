class_name Theropods extends RefCounted
## Rest poses in Gait.TWO. The maxilla stays on the head. Skin the dentary to the jaw
## in the open rest pose so closing it covers the teeth, including on a moving neck.

const MEGARAPTORS := ["Australovenator", "Megaraptor", "Maip", "Fukuiraptor", "Murusraptor", "Orkoraptor", "Aerosteon", "Tratayenia", "Joaquinraptor"]
const LONGIROSTRINE := ["Alioramus", "Qianzhousaurus", "Xiongguanlong", "Alectrosaurus"]
const DOWN := ["Yutyrannus", "Dilong", "Moros", "Eotyrannus"]
const FAN := ["Microraptor", "Changyuraptor", "Sinornithosaurus", "Zhenyuanlong", "Jianianhualong"]
const DEEP_JAW := ["Tyrannosaurus", "Tarbosaurus", "Zhuchengtyrannus", "Daspletosaurus", "Lythronax"]
const SLENDER := ["Berthasaura", "Masiakasaurus", "Noasaurus", "Vespersaurus", "Velocisaurus", "Kiyacursor", "Laevisuchus"]
const LOW_BACK := ["Halszkaraptor", "Natovenator"]

static func build(m: DinoMesh) -> void:
	var small := m.rig == "palecrest"
	var plumage := small or m.genus in DOWN
	var wing := m.clade in ["raptor", "troodontid"]
	var tyrant := m.genus == "Tyrannosaurus"
	var bulk := 1.0 + (posmod(m.seed_value, 11) - 5) * 0.008
	if small:
		bulk *= 1.10 if m.genus in ["Utahraptor", "Achillobator", "Dakotaraptor"] else 0.90 if m.clade == "troodontid" else 1.0
		m.proportions.y = 0.92 if m.clade == "troodontid" else 0.84
		if m.genus in LOW_BACK:
			m.j[1].z += 0.07
			m.j[2] += Vector3(0, 0.07, 0.165)
			m.proportions.y = 0.71
		_small_body(m, bulk, wing)
	else:
		bulk *= 1.10 if m.genus in DEEP_JAW else 0.78 if m.genus in SLENDER else 0.88 if m.genus in LONGIROSTRINE or m.genus in DOWN else 1.0
		if m.genus in SLENDER: m.proportions = Vector3(0.83, 1.06, 1.0)
		if tyrant: Tyrant.body(m)
		else: _large_body(m, bulk, plumage)
	var first := m.points.size()
	if tyrant: Tyrant.head(m)
	else: _head(m, small, plumage)
	var angle := 0.05 if small else 0.12
	var pitch := Basis(Vector3.RIGHT, angle)
	var hinge := m.start(4)
	for i in range(first, m.points.size()):
		m.points[i] = hinge + pitch * (m.points[i] - hinge)
		m.normals[i] = pitch * m.normals[i]
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		if tyrant:
			Tyrant.leg(m, i, side)
			_foot(m, i, side, small, wing, 0.125 * bulk)
		else: _leg(m, i, side, small, wing, bulk)
		_arm(m, side, small, wing, bulk)

static func _large_body(m: DinoMesh, bulk: float, plumage: bool) -> void:
	var swimmer := m.genus == "Spinosaurus"
	var raised := m.genus in ["Acrocanthosaurus", "Concavenator", "Ichthyovenator", "Suchomimus"]
	if swimmer: m.proportions.y = 0.77
	var b: Vector3 = m.j[0]
	var n: Vector3 = m.j[1]
	var h: Vector3 = m.j[2]
	var mid: Vector3 = m.j[3]
	var tip: Vector3 = m.j[4] - Vector3(0, 0.08, 0.45 if swimmer else 0.05)
	var mat := 8 if plumage else 0
	var thick := 0.174 * bulk if m.clade == "tyrannosaur" else 0.142 * bulk
	var rib := 0.218 * bulk
	# One skin from tail to occiput, with a broad caudofemoralis and a hollow flank.
	m.loft([
		[tip, 0.004, 0.005, 6],
		[tip.lerp(mid, 0.14), 0.018, 0.086 if swimmer else 0.021, 6],
		[tip.lerp(mid, 0.46), 0.045, 0.163 if swimmer else 0.055, 6],
		[tip.lerp(mid, 0.80), 0.071, 0.205 if swimmer else 0.086, [5, 6, 0.88]],
		[mid, 0.096, 0.196 if swimmer else 0.11, [5, 6, 0.5]],
		[mid.lerp(b, 0.25), 0.131, 0.205 if swimmer else 0.144, 5],
		[b + Vector3(0, 0.036, -0.40), 0.18 * bulk, 0.195, [0, 5, 0.7]],
		[b + Vector3(0, 0.025, -0.19), 0.219 * bulk, 0.231, [0, 5, 0.1]],
		[b + Vector3(0, -0.005, 0.02), rib * 1.02, 0.257, 0],
		[b + Vector3(0, -0.039, 0.19), rib, 0.277, 0],
		[b + Vector3(0, -0.031, 0.33), rib * 0.94, 0.254, [0, 1, 0.16]],
		[b + Vector3(0, 0.015, 0.48), thick * 1.06, 0.192, [0, 1, 0.57]],
		[n - Vector3.UP * 0.011, thick * 0.89, 0.137, [1, 2, 0.42]],
		[n.lerp(h, 0.55), thick * 0.79, 0.126, [2, 3, 0.15]],
		[h + Vector3(0, 0.005, -0.008), thick * 0.62, 0.097, [2, 3, 0.74]],
		[h + Vector3(0, -0.01, 0.035), 0.01, 0.01, 3],
	], mat, 24)
	if raised or swimmer: _sail(m, b, swimmer)
	# Folds of skin between the lower jaw and the chest.
	m.loft([
		[b + Vector3(0, -0.15, 0.30), 0.04, 0.03, 0],
		[b + Vector3(0, -0.15, 0.42), 0.1, 0.067, [0, 1, 0.34]],
		[n + Vector3(0, -0.14, 0.014), 0.105, 0.052, [1, 2, 0.5]],
		[h + Vector3(0, -0.119, -0.104), 0.083, 0.039, [2, 3, 0.58]],
		[h + Vector3(0, -0.106, 0.052), 0.042, 0.023, [3, 4, 0.44]],
	], 0, 12, 2)
	for s: float in [-1.0, 1.0]:
		# The contour of the shoulder blade, and the raised tendon below the neck.
		m.loft([
			[b + Vector3(s * rib * 0.55, 0.14, 0.065), 0.022, 0.016, 0],
			[b + Vector3(s * rib * 0.82, 0.043, 0.21), 0.059, 0.122, 0],
			[b + Vector3(s * rib * 0.82, -0.084, 0.34), 0.059, 0.097, 0],
			[b + Vector3(s * rib * 0.55, -0.114, 0.457), 0.021, 0.034, 0],
		], mat, 12)
		for i in 3:
			var a := -0.015 + i * 0.036
			m.loft([
				[n + Vector3(s * thick * 0.44, 0.065 + a, -0.068 + a), 0.001, 0.001, [1, 2, 0.28]],
				[n + Vector3(s * thick * 0.88, -0.028 + a, -0.012 + a), 0.006, 0.009, [1, 2, 0.42]],
				[n + Vector3(s * thick * 0.67, -0.103 + a, 0.032 + a), 0.005, 0.008, [1, 2, 0.48]],
				[n + Vector3(s * thick * 0.34, -0.152 + a, 0.051 + a), 0.001, 0.001, [1, 2, 0.48]],
			], mat, 7, 2)
		if plumage: _ruff(m, n, s, thick * 0.84)
		if m.genus == "Carnotaurus":
			# The large scales were scattered among much smaller ones, not in rows.
			var rng := RandomNumberGenerator.new()
			rng.seed = m.seed_value + int(s)
			for i in 32:
				var z := rng.randf_range(-0.29, 0.30)
				var theta := rng.randf_range(-0.72, 0.87)
				var r := rng.randf_range(0.007, 0.011)
				m.egg(b + Vector3(s * rib * cos(theta) * 0.916, sin(theta) * 0.223, z), Vector3(r * 1.55, r, r), 0, 6, Vector3.ZERO, 6)

static func _sail(m: DinoMesh, b: Vector3, tall: bool) -> void:
	# Rows are the bases of the neural spines along the back, from tail to shoulders.
	var tops := [0.12, 0.16, 0.235, 0.29, 0.32, 0.35, 0.365, 0.355, 0.33, 0.31, 0.265, 0.15]
	if tall: tops = [0.18, 0.26, 0.38, 0.59, 0.704, 0.65, 0.61, 0.68, 0.705, 0.59, 0.38, 0.13]
	elif m.genus == "Concavenator": tops = [0.15, 0.18, 0.23, 0.28, 0.39, 0.45, 0.29, 0.23, 0.25, 0.26, 0.265, 0.28]
	elif m.genus == "Ichthyovenator": tops = [0.10, 0.19, 0.326, 0.405, 0.39, 0.322, 0.277, 0.42, 0.473, 0.428, 0.383, 0.302]
	var web := []
	var rim := []
	for i in tops.size():
		var z := -0.69 + i * 0.102
		var y: float = tops[i]
		var wt := smoothstep(0.21, 0.67, -z)
		var attach := [0, 5, wt]
		var radius := 0.02 if i in [0, tops.size() - 1] else 0.046 if tall else 0.076
		var depth := maxf(y - 0.093, 0.01) * 0.5
		web.append([b + Vector3(0, 0.093, z), radius, depth, attach])
		if tall:
			rim.append([b + Vector3(0, y - 0.047, z), 0.026, 0.044, attach])
			if i > 1 and i < 10:
				for s: float in [-1.0, 1.0]:
					m.loft([
						[b + Vector3(s * 0.034, 0.182, z), 0.002, 0.004, attach],
						[b + Vector3(s * 0.044, y * 0.57, z), 0.006, 0.009, attach],
						[b + Vector3(s * 0.029, y * 0.88, z), 0.006, 0.006, attach],
						[b + Vector3(s * 0.010, y - 0.021, z), 0.001, 0.002, attach],
					], 6, 6, 2)
	# Keep these sections upright even where the dorsal margin rises steeply.
	var first := m.points.size()
	m.fine = false      # the rows are counted below
	m.loft(web, 0, 16, 3)
	m.fine = true
	for row in (web.size() - 1) * 3 + 1:
		var offset := first + row * 16
		var depth := m.points[offset + 4].y - b.y - 0.093
		for i in range(offset, offset + 16): m.points[i].y += depth
	if tall: m.loft(rim, 4, 12, 3)

static func _small_body(m: DinoMesh, bulk: float, wing: bool) -> void:
	var b: Vector3 = m.j[0]
	var n: Vector3 = m.j[1]
	var h: Vector3 = m.j[2]
	var mid: Vector3 = m.j[3]
	var end: Vector3 = m.j[4] - Vector3(0, 0.045, 0.84 if m.genus == "Sinosauropteryx" else 0.56)
	var r := 0.182 * bulk
	var chest := 0.162 if m.genus in LOW_BACK else 0.223
	m.loft([
		[end, 0.005, 0.004, 6],
		[end.lerp(mid, 0.19), 0.019, 0.014, 6],
		[end.lerp(mid, 0.55), 0.038, 0.03, 6],
		[end.lerp(mid, 0.83), 0.054, 0.045, 6],
		[mid, 0.064, 0.057, [5, 6, 0.50]],
		[b + Vector3(0, 0.027, -0.46), 0.102, 0.093, 5],
		[b + Vector3(0, 0.015, -0.28), 0.143 * bulk, 0.144, [0, 5, 0.38]],
		[b + Vector3(0, 0.003, -0.09), r, 0.185, 0],
		[b + Vector3(0, 0.005, 0.10), r, chest, 0],
		[b + Vector3(0, 0.026, 0.24), r * 0.91, chest * 0.96, [0, 1, 0.15]],
		[b + Vector3(0, 0.105, 0.35), r * 0.73, 0.162, [0, 1, 0.48]],
		[n + Vector3(0, -0.06, -0.02), 0.093, 0.096, [1, 2, 0.32]],
		[n + Vector3(0, 0.06, -0.003), 0.085, 0.088, [1, 2, 0.72]],
		[h + Vector3(0, -0.024, -0.069), 0.09, 0.089, [2, 3, 0.56]],
		[h + Vector3(0, -0.014, 0.018), 0.03, 0.052, 3],
	], 8, 20)
	for s: float in [-1.0, 1.0]:
		_ruff(m, n, s, 0.083)
		if wing:
			var fan := m.genus in FAN
			for i in 11:
				var t := i / 10.0
				var a := end.lerp(mid, t * 0.56)
				var d := 0.17 if fan else 0.087
				var tip := a + Vector3(s * (0.025 + d * sin(2.4 * t + 0.2)), 0.01, -0.245 if fan else -0.155)
				_feather(m, a, tip, 0.045, 6, 5 if i % 3 == 0 else 8, 0.0)
	if m.genus == "Sinosauropteryx":
		for i in 9:
			var at := end.lerp(mid, (i + 0.5) / 11.0)
			var width := 0.011 + i * 0.0056
			m.loft([[at - Vector3.BACK * 0.033, width * 0.82, width * 0.72, 6], [at, width, width * 0.88, 6], [at + Vector3.BACK * 0.033, width * 0.95, width * 0.83, 6]], 10, 12, 2)

static func _ruff(m: DinoMesh, n: Vector3, s: float, r: float) -> void:
	for i in 8:
		var t := i / 7.0
		var a := n + Vector3(s * r * (0.95 - t * t * 0.76), r * (t * 1.1 - 0.27), -r * 0.15)
		var b := a + Vector3(s * r * 0.34, -r * (0.93 - t), -r * (1.02 + 0.21 * sin(i * 2.1)))
		_feather(m, a, b, r * 0.32, [1, 2, 0.4], 8, 0.91 * s * (1.0 - t))

static func _feather(m: DinoMesh, a: Vector3, b: Vector3, width: float, bone: Variant, mat: int, bank: float) -> void:
	m.loft([
		[a, width * 0.33, 0.004, bone, bank],
		[a.lerp(b, 0.38) + Vector3.UP * 0.012, width, 0.01, bone, bank],
		[a.lerp(b, 0.82), width * 0.75, 0.006, bone, bank],
		[b, 0.001, 0.001, bone, bank],
	], mat, 7, 2)

static func _leg(m: DinoMesh, i: int, s: float, small: bool, wing: bool, bulk: float) -> void:
	var thigh := 7 + i * 4
	var shin := thigh + 1
	var heel := thigh + 2
	var a := m.start(thigh)
	var k := m.start(shin)
	var h := m.start(heel)
	var f := m.start(thigh + 3)
	var r := (0.089 if small else 0.125) * bulk
	var leg_mat := 8 if small or m.genus in DOWN else 0
	# Broad top of the femur narrows forward to the knee. The ankle is the rear bend.
	m.loft([
		[a + Vector3(-s * r * 0.62, r * 1.38, -r * 0.54), r * 0.31, r * 0.35, 0],
		[a + Vector3(-s * r * 0.11, r * 0.69, -r * 0.32), r * 0.88, r * 1.04, [0, thigh, 0.25]],
		[a.lerp(k, 0.20) + Vector3(s * 0.16, 0, -0.31) * r, r * 1.11, r * 1.44, [0, thigh, 0.71]],
		[a.lerp(k, 0.50) + Vector3(s * 0.14, 0, -0.14) * r, r * 1.05, r * 1.28, thigh],
		[a.lerp(k, 0.82), r * 0.72, r * 0.90, [thigh, shin, 0.10]],
		[k, r * 0.58, r * 0.57, [thigh, shin, 0.51]],
		[k.lerp(h, 0.23), r * 0.38, r * 0.49, shin],
	], leg_mat, 16)
	m.loft([
		[k.lerp(a, 0.18), r * 0.36, r * 0.52, [thigh, shin, 0.37]],
		[k, r * 0.56, r * 0.61, [thigh, shin, 0.58]],
		[k.lerp(h, 0.32) - Vector3.BACK * r * 0.14, r * 0.61, r * 0.84, shin],
		[k.lerp(h, 0.62), r * 0.46, r * 0.62, shin],
		[h, r * 0.29, r * 0.33, [shin, heel, 0.47]],
		[h.lerp(f, 0.16), r * 0.24, r * 0.27, heel],
	], leg_mat, 14)
	_foot(m, i, s, small, wing, r)

static func _foot(m: DinoMesh, i: int, s: float, small: bool, wing: bool, r: float) -> void:
	var shin := 8 + i * 4
	var heel := shin + 1
	var foot := shin + 2
	var k := m.start(shin)
	var h := m.start(heel)
	var f := m.start(foot)
	m.loft([
		[h.lerp(k, 0.10), r * 0.24, r * 0.23, [shin, heel, 0.30]],
		[h, r * 0.38, r * 0.36, [shin, heel, 0.56]],
		[h.lerp(f, 0.30), r * 0.30, r * 0.28, heel],
		[h.lerp(f, 0.78), r * 0.29, r * 0.26, heel],
		[f, r * 0.44, r * 0.30, [heel, foot, 0.7]],
		[f + Vector3(0, -0.009, 0.046), r * 0.43, 0.028, foot],
	], 6, 12, 2)
	# Thin overlapping tarsal scutes run down the front of the metatarsus.
	for j in 6:
		var t := 0.29 + j * 0.088
		m.egg(h.lerp(f, t) + Vector3(0, r * 0.099, r * 0.18), Vector3(r * 0.20, 0.009, r * 0.084), heel, 6, Vector3(0.42, 0, 0), 8)
	if m.genus in ["Microraptor", "Changyuraptor"]:
		for j in 10:
			var t := j / 10.0
			var p := h.lerp(f, t)
			_feather(m, p, p + Vector3(s * 0.059, 0.044, -0.37 + t * 0.15), 0.03, heel, 8, s * 1.24)
	for toe in range(-1, 2):
		var point := f + Vector3(s * toe, 0, 0) * (0.082 if small else 0.099)
		var base := f.lerp(point, 0.34) + Vector3(0, -0.009, 0.02)
		if wing and toe == -1:
			_sickle(m, base, point, foot)
			continue
		point += Vector3(0, -0.018, 0.185 if toe == 0 else 0.129)
		var w := 0.018 if small else 0.025
		m.loft([
			[base, w, 0.022, foot],
			[base.lerp(point, 0.32), w * 1.17, 0.021, foot],
			[base.lerp(point, 0.54), w * 0.88, 0.017, foot],
			[base.lerp(point, 0.79), w, 0.017, foot],
			[point, w * 0.64, 0.012, foot],
		], 6, 10, 2)
		m.spike(point - Vector3.BACK * 0.012, point + Vector3(toe * s * 0.012, -0.017, 0.048), w * 0.75, foot, 2, Vector3.UP * 0.008)
	var hallux := h.lerp(f, 0.85)
	m.spike(hallux, hallux + Vector3(-s * 0.034, -0.048, -0.056), r * 0.15, heel, 2, Vector3(0, 0.003, -0.012))

static func _sickle(m: DinoMesh, base: Vector3, point: Vector3, foot: int) -> void:
	var tip := point + Vector3(0, 0.099, 0.089)
	m.loft([
		[base, 0.022, 0.021, foot],
		[base.lerp(point, 0.4) + Vector3(0, 0.018, 0.031), 0.021, 0.021, foot],
		[tip - Vector3(0, 0.036, 0.007), 0.018, 0.021, foot],
		[tip, 0.021, 0.023, foot],
	], 6, 10, 2)
	var size := 0.63 if m.clade == "troodontid" else 1.0
	m.loft([
		[tip - Vector3.UP * 0.012, 0.015, 0.019, foot],
		[tip + Vector3(0, 0.032, 0.018) * size, 0.015, 0.021, foot],
		[tip + Vector3(0, 0.035, 0.064) * size, 0.009, 0.016, foot],
		[tip + Vector3(0, 0.006, 0.094) * size, 0.005, 0.011, foot],
		[tip + Vector3(0, -0.045, 0.097) * size, 0.001, 0.001, foot],
	], 2, 9, 2)

static func _arm(m: DinoMesh, s: float, small: bool, wing: bool, bulk: float) -> void:
	var arm := 15 if s < 0.0 else 16
	var hunter := m.clade == "spinosaur" or m.genus in MEGARAPTORS or m.genus == "Dryptosaurus"
	var short := m.clade == "abelisaur"
	var two := m.clade == "tyrannosaur" and m.genus not in DOWN and not hunter
	var size := 0.30 if short else 0.79 if two else 1.33 if hunter else 1.16 if wing else 1.0
	var r := 0.024 if short else 0.054 if hunter else 0.044 if small else 0.041
	var shoulder: Vector3 = m.j[0] + Vector3((0.142 if small else 0.169) * s * bulk, -0.022 if small else -0.127, 0.264 if small else 0.357)
	var elbow := shoulder + Vector3(s * 0.055, -0.155, -0.093) * size
	var wrist := elbow + Vector3(s * 0.028, -0.057, 0.165) * size
	var palm := wrist + Vector3(-s * 0.033, -0.079, -0.017 if wing else 0.038) * size
	if hunter:
		wrist += Vector3(0, 0.107, 0.017)
		palm += Vector3(0, 0.107, 0.017)
	if wing:
		elbow = shoulder + Vector3(s * 0.082, -0.11, -0.159)
		wrist = elbow + Vector3(s * 0.024, 0.082, 0.214)
		palm = wrist + Vector3(-s * 0.019, -0.114, -0.014)
	if short:
		elbow = shoulder + Vector3(s * 0.046, -0.048, -0.096)
		wrist = elbow + Vector3(s * 0.008, -0.031, 0.008)
		palm = wrist + Vector3(s * 0.006, -0.015, -0.021)
	m.loft([
		[shoulder + Vector3(-s * 0.02, 0.054, -0.017), r * 0.59, r * 0.73, 0],
		[shoulder, r * 1.18, r * 1.39, [0, arm, 0.36]],
		[shoulder.lerp(elbow, 0.53), r, r * 1.12, arm],
		[elbow, r * 0.76, r * 0.83, arm],
		[elbow.lerp(wrist, 0.4), r * 0.74, r * 0.83, arm],
		[wrist, r * 0.52, r * 0.58, arm],
		[palm, r * 0.41, r * 0.81, arm],
	], 8 if wing else 0, 12)
	if short:
		for i in 4:
			m.spike(palm + Vector3(0, 0, (i - 1.5) * 0.008), palm + Vector3(0, -0.015, (i - 1.5) * 0.014), 0.007, arm, 0)
		return
	if wing:
		# Primaries trail back from the hand. The shorter secondaries lie over them.
		for i in 14:
			var t := i / 13.0
			var root := elbow.lerp(wrist, t * 1.5) if t < 0.66 else wrist.lerp(palm, (t - 0.66) * 2.94)
			var length := 0.23 + t * 0.38 + (0.17 if m.genus == "Microraptor" else 0.0)
			var tip := root + Vector3(s * (0.094 - 0.049 * t), -t * 0.103 + 0.19, -length)
			_feather(m, root, tip, 0.043, arm, 5 if i > 10 else 8, s * 1.16)
			if i % 2 == 0:
				_feather(m, root + Vector3.RIGHT * s * 0.018, root.lerp(tip, 0.66) + Vector3.RIGHT * s * 0.026, 0.051, arm, 5 if i in [8, 10] else 8, s * 1.04)
	for i in (2 if two else 3):
		var finger := palm + Vector3(0, 0, (i - 1) * 0.019)
		var tip := finger + Vector3(-s * 0.019, -0.068, (i - 1) * 0.039) * size
		var long := 1.75 if hunter and i == 2 else 1.0
		m.loft([[finger, r * 0.29, r * 0.34, arm], [finger.lerp(tip, 0.58) + Vector3.RIGHT * s * 0.007, r * 0.26, r * 0.26, arm], [tip, r * 0.19, r * 0.19, arm]], 0, 8, 2)
		m.spike(tip, tip + Vector3(-s * 0.027, -0.045, -0.026) * size * long, r * 0.27 * long, arm, 2, Vector3(0, -0.007, 0.018 * long))

## Skull dimensions are maxima above the lip. Altirostral abelisaurids have a short
## deep face, spinosaurids a terminal rosette, and the smaller paravians larger orbits.
static func _head(m: DinoMesh, small: bool, plumage: bool) -> void:
	var fish := m.clade == "spinosaur"
	var blunt := m.clade == "abelisaur"
	var deep := m.genus in DEEP_JAW
	var narrow := m.genus in LONGIROSTRINE or m.genus in SLENDER
	var l := 0.32
	var w := 0.10
	var d := 0.172
	if fish:
		l = 0.403
		d = 0.146
		w = 0.077
	elif small:
		l = 0.226 if m.genus in ["Microraptor", "Sinosauropteryx"] else 0.301 if m.genus in ["Velociraptor", "Buitreraptor"] else 0.26
		w = 0.082
		d = 0.122
		if m.genus in ["Dromaeosaurus", "Utahraptor", "Achillobator", "Atrociraptor"]:
			w = 0.096
			d = 0.15
		elif m.genus in LOW_BACK:
			l = 0.258
			w = 0.067
			d = 0.102
	elif blunt:
		l = 0.216 if m.genus == "Carnotaurus" else 0.245
		w = 0.118
		d = 0.187
	elif deep:
		l = 0.36
		w = 0.137
		d = 0.216
	elif m.genus in SLENDER:
		l = 0.262
		w = 0.081
		d = 0.134
	elif m.clade == "carnosaur" or narrow:
		l = 0.356
		d = 0.134 if narrow else 0.167
		w = 0.084 if narrow else 0.097
	var root: Vector3 = m.j[2] - Vector3.UP * (0.037 if small else 0.056)
	var scale := Vector3(w, d, l)
	# Each section gives distance along the snout, half-width and dorsal height.
	var face := [[-0.26, 0.25, 0.50], [-0.14, 0.89, 0.87], [0.012, 1.0, 1.0], [0.22, 0.88, 0.95],
		[0.42, 0.69, 0.82], [0.69, 0.61, 0.71], [0.89, 0.54, 0.59], [0.97, 0.37, 0.45], [1.0, 0.08, 0.16]]
	if fish:
		face = [[-0.19, 0.24, 0.47], [-0.11, 0.84, 0.93], [0.01, 1.0, 1.0], [0.18, 0.82, 0.82],
			[0.37, 0.47, 0.52], [0.55, 0.38, 0.36], [0.73, 0.32, 0.32], [0.88, 0.51, 0.37], [0.96, 0.42, 0.29], [1.0, 0.05, 0.12]]
	elif small or narrow:
		face = [[-0.31, 0.23, 0.55], [-0.18, 0.85, 0.9], [0.02, 1.0, 1.0], [0.19, 0.89, 0.91],
			[0.38, 0.65, 0.70], [0.65, 0.43, 0.48], [0.86, 0.38, 0.41], [0.98, 0.23, 0.35], [1.0, 0.035, 0.18]]
	elif blunt:
		face = [[-0.36, 0.15, 0.53], [-0.23, 0.84, 0.87], [0.00, 1.0, 0.96], [0.26, 0.90, 1.0],
			[0.56, 0.69, 0.81], [0.77, 0.62, 0.72], [0.93, 0.55, 0.58], [1.0, 0.25, 0.35]]
	var top := []
	var lips := []
	var jaw := []
	var jaw_lip := []
	var mouth := []
	var hinge := m.start(4)
	var drop := Basis(Vector3.RIGHT, Gait.TWO[m.rig].jaw[1] * Gait.AJAR)
	for row: Array in face:
		var z: float = row[0]
		var width: float = row[1] * w
		var depth: float = row[2] * d * 0.5
		var line := d * (-0.061 * sin(z * PI * 1.52) + 0.048 * sin(z * PI * 2.8) if fish else 0.036 * sin(1.2 + z * 5.6))
		var anchor := root + Vector3(0, line, z * l)
		top.append([anchor + Vector3.UP * depth * 0.95, width, depth, 3])
		if z < -0.13: continue
		var lower := (0.19 if fish else 0.26 if small else 0.43 if deep else 0.38) * d * (1.0 - z * 0.39) * (0.24 if z >= 1.0 else 1.0)
		var lip := hinge + drop * (anchor - hinge)
		lips.append([anchor + Vector3.UP * 0.009, width * 0.90, d * 0.115, 3])
		mouth.append([anchor, width * 0.77, 0.006, 3])
		jaw.append([lip + drop * Vector3(0, -lower * 0.60, -0.008), width * 0.87, lower * 0.86, 4])
		jaw_lip.append([lip + drop * Vector3(0, 0, -0.01), width * 0.72, 0.007, 4])
	m.loft(top, 0, 20)
	m.loft(lips, 2 if m.genus == "Berthasaura" else 0, 16)
	m.loft(mouth, 7, 12, 2)
	m.loft(jaw, 2 if m.genus == "Berthasaura" else 0, 16)
	m.loft(jaw_lip, 7, 12, 2)
	for s: float in [-1.0, 1.0]:
		var eye := root + Vector3(0.9 * s, 0.65, 0.14 if not fish else 0.098) * scale
		var r := 0.024 if m.clade == "troodontid" else 0.020 if small else 0.017
		var brow := eye + Vector3(-0.01 * s, r * 1.23, 0.004)
		var cheek := Vector3(s * w * 0.84, 0, 0)
		m.egg(root + cheek + Vector3(0, 0.02, 0), Vector3(w * 0.26, d * 0.46, l * 0.23), 3, 8 if plumage else 0, Vector3(0.13, 0, 0))
		m.loft([
			[root + cheek + Vector3(0, d * 0.58, -l * 0.165), 0.003, 0.008, 3],
			[eye - Vector3(s * 0.008, 0.006, l * 0.13), r * 0.72, r * 1.48, 3],
			[eye, r * 0.54, r * 1.42, 3],
			[root + Vector3(s * 0.61, 0.44, 0.42) * scale, 0.004, 0.006, 3],
		], 5, 9, 2)
		m.eye(eye, r, 3, s)
		m.egg(brow, Vector3(0.017, 0.013, 0.045 if not small else 0.033), 3, 8 if plumage else 6, Vector3(0.22, -0.18 * s, 0))
		var nostril := Vector3(s * 0.39, 0.395, 0.41) if fish else Vector3(s * 0.355, 0.284, 0.83) if small or narrow else Vector3(s * 0.53, 0.388, 0.856)
		m.egg(root + nostril * scale, Vector3(0.008, 0.009, 0.017) * (0.69 if small else 1.0), 3, 9, Vector3(0.22, -0.32 * s, 0), 9)
		if m.genus == "Carnotaurus":
			m.spike(brow + Vector3(-s * 0.03, 0.006, 0.012), brow + Vector3(s * 0.115, 0.083, -0.012), 0.056, 3, 2, Vector3(0, 0.018, 0.008))
		elif m.clade == "carnosaur" or deep:
			m.loft([
				[brow + Vector3(0, -0.009, -0.042), 0.006, 0.006, 3],
				[brow + Vector3(-s * 0.01, 0.026, 0.013), 0.029, 0.030, 3],
				[brow + Vector3(-s * 0.022, 0.014, 0.052), 0.029, 0.03, 3],
				[brow + Vector3(-s * 0.044, -0.027, 0.107), 0.007, 0.011, 3],
			], 6, 10)
		var count := 0 if m.genus == "Berthasaura" else 13 if fish else 9 if not small else 6
		for i in count:
			var t := 0.18 + (i + 0.34) / count * 0.78
			var width := w * lerpf(0.53, 0.33, t)
			if fish or small or narrow: width *= 0.56
			var at := root + Vector3(s * width, 0.003, l * t)
			var size := (0.018 if small else 0.046 if deep else 0.035) * (1.0 + 0.18 * sin(i * 4.5))
			m.spike(at, at - Vector3(0, size, size * (0.06 if fish else 0.30)), size * 0.26, 3, 3)
			var tooth := hinge + drop * (at - hinge - Vector3(s * 0.005, 0.005, 0.013))
			var point := Vector3(0, size * 0.63, -0.004)
			if m.genus == "Masiakasaurus" and t >= 0.7: point = Vector3(0, 0.013, 0.06)
			m.spike(tooth, tooth + drop * point, size * 0.18, 4, 3)
	if m.genus in ["Majungasaurus", "Rajasaurus"]:
		m.egg(root + Vector3(0, d * 0.93, l * 0.19), Vector3(0.044, 0.052, 0.051), 3, 6)
	elif fish:
		var high: bool = "mirabilis" in Species.of(m.kind).name
		m.loft([
			[root + Vector3(0, d * 0.59, l * 0.36), 0.02, 0.05, 3],
			[root + Vector3(0, d * 0.88, l * 0.24), 0.024, 0.053, 3],
			[root + Vector3(0, d * (1.44 if high else 1.12), l * 0.12), 0.013, 0.03, 3],
			[root + Vector3(0, d * (1.98 if high else 1.02), l * (-0.35 if high else 0.01)), 0.002, 0.002, 3],
		], 4, 12)
	elif m.genus in ["Alioramus", "Qianzhousaurus", "Yutyrannus"]:
		for i in 6:
			var t := i / 5.0
			m.egg(root + Vector3(0, d * (0.91 - t * 0.44), (0.19 + t * 0.49) * l), Vector3(0.013, 0.022, 0.018), 3, 6, Vector3.ZERO, 8)
