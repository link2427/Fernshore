class_name Quadrupeds extends RefCounted
## Sculpture coordinates follow the moving joints in Gait. Index 0 is the rib cage.
## After the neck and skull come two tail segments and four sets of three leg bones.

const SIDES := [-1.0, 1.0]
const SHORT_FACE := ["Psittacosaurus", "Aquilops", "Liaoceratops", "Yamaceratops", "Mosaiceratops"]
const LONG_FRILL := ["Chasmosaurus", "Pentaceratops", "Torosaurus", "Utahceratops", "Titanoceratops", "Anchiceratops", "Agujaceratops", "Bravoceratops", "Spiclypeus"]
const NOSE_HORN := ["Centrosaurus", "Einiosaurus", "Styracosaurus", "Stellasaurus", "Coronosaurus", "Spinops", "Monoclonius", "Wendiceratops", "Sinoceratops", "Rubeosaurus", "Regaliceratops"]
const BOSS := ["Pachyrhinosaurus", "Achelousaurus"]
const SPINY := ["Sauropelta", "Borealopelta", "Edmontonia", "Gastonia", "Polacanthus", "Hylaeosaurus", "Hoplitosaurus", "Peloroplites", "Europelta"]
const DICRAEOSAURS := ["Amargasaurus", "Bajadasaurus", "Amargatitanis", "Pilmatueia"]
const LOW := ["Nigersaurus", "Rebbachisaurus", "Demandasaurus", "Limaysaurus", "Lavocatisaurus", "Sidersaura"]
const HIGH := ["Sauroposeidon", "Abydosaurus", "Cedarosaurus", "Venenosaurus", "Soriatitan", "Sonorasaurus"]
const TWO_FEET := ["Psittacosaurus", "Jakapil"]

## Vary neck carriage on the live skeleton. Keep the muzzle at ground level while grazing.
static func adjust(kind: String, p: Dictionary) -> void:
	var genus: String = Species.of(kind).genus
	var short := genus in DICRAEOSAURS
	var lift := -0.472 if short or genus in LOW else 0.16 if genus in HIGH else 0.0
	if lift == 0.0: return
	var reach := smoothstep(0.28, 1.45, p.j[1].y)
	p.j[1] += Vector3(0, lift * reach, -0.147 if short else 0.0)
	p.j[8] += Vector3(0, lift * 0.71 * reach, -0.065 if short else 0.0)

static func build(m: DinoMesh) -> void:
	match m.rig:
		"thornwall": _armoured(m)
		"mirehorn": _beaked(m)
		"longshade": _giant(m)

## Limb width falls away at the wrist. A broad sole spans the last joint and toes.
static func _legs(m: DinoMesh, first: int, fore: float, hind: float, bulk: float) -> void:
	var giant := first == 6
	var two := m.genus in TWO_FEET
	for i in 4:
		var front := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		if front and two:
			_arm(m, side)
			continue
		var upper := first + i * 3
		var lower := upper + 1
		var foot := upper + 2
		var hip := m.start(upper)
		var knee := m.end(upper)
		var heel := m.start(foot)
		var r := (fore if front else hind) * bulk
		if two:
			hip += Vector3(-side * 0.048, 0.041, 0.112)
			knee += Vector3(-side * 0.065, 0.068, 0.205)
			heel += Vector3(-side * 0.087, 0, 0.16)
		# Bring the broad wrist and sole into line before the last three rings.
		var ankle := heel + Vector3(0, 0.045, 0.006)
		var tendon := knee.lerp(ankle, 0.69) - Vector3(0, 0, 0.117 if two else 0.0)
		var shoulder := hip + Vector3(-side * r * 0.51, r * 2.08, -0.067 if front else -0.018)
		var join := [0, upper, 0.38]
		var pad := r * (0.87 if giant else 0.55 if two else 0.72)
		if not front: knee.z -= 0.027 if giant else 0.017
		m.loft([
			[shoulder, r * 0.12, r * 0.23, 0],
			[shoulder.lerp(hip, 0.42), r * 0.96, r * 1.39, join],
			[hip, r * 1.08, r * (1.38 if front else 1.51), [0, upper, 0.77]],
			[hip.lerp(knee, 0.52), r * 0.98, r * 1.24, upper],
			[knee, r * 0.73, r * 0.86, [upper, lower, 0.45]],
			[knee.lerp(tendon, 0.56), r * 0.735, r * 0.82, lower],
			[tendon, pad * 0.86, pad * 0.95, lower],
			[ankle, pad * 0.85, pad * 0.93, [lower, foot, 0.45]],
			[heel + Vector3(0, 0.016, 0.013), pad * 0.95, pad * 1.07, foot],
			[heel + Vector3(0, -0.009, 0.013), pad, pad * 1.12, foot],
			[heel + Vector3(0, -0.035, 0.013), pad * 1.02, pad * 1.17, foot],
			[heel + Vector3(0, -0.049, 0.013), pad * 0.86, pad, foot],
		], 0, 14, 3)
		if giant and front:
			if m.clade != "titanosaur":
				m.spike(heel + Vector3(-side * pad * 0.66, -0.01, pad * 0.61), heel + Vector3(-side * pad * 1.28, -0.024, pad), pad * 0.26, foot)
			continue
		var count := 4 if not front and m.clade in ["ceratopsid", "ceratopsian", "nodosaur"] else 3
		for t in count:
			var angle := (t - (count - 1) * 0.5) * 1.75 / (count - 1)
			var way := Vector3(sin(angle), 0, cos(angle))
			var toe := heel + way * pad * 0.99 + Vector3(0, -0.024, 0.018)
			if giant or two:
				m.spike(toe - way * 0.018, toe + way * (0.089 if two else 0.049) + Vector3(side * 0.016, -0.014, 0), 0.023, foot, 2, Vector3.UP * 0.009)
			else:
				m.egg(toe, Vector3(pad * 0.31, 0.025, pad * 0.52), foot, 2, Vector3(0.18, angle, 0), 8)

static func _arm(m: DinoMesh, side: float) -> void:
	var tiny := m.genus == "Jakapil"
	var shoulder := Vector3(0.215 * side, 0.616, 0.423)
	var elbow := shoulder + Vector3(0.081 * side, -0.191, -0.075)
	var wrist := elbow + Vector3(-0.036 * side, -0.111, 0.138)
	if tiny:
		elbow = shoulder + Vector3(0.122 * side, -0.222, -0.041)
		wrist = elbow + Vector3(-0.008 * side, -0.03, 0.094)
	var palm := wrist + Vector3(-0.018 * side, -0.05, 0.037)
	m.loft([
		[shoulder, 0.063, 0.062, 0],
		[shoulder.lerp(elbow, 0.49), 0.063, 0.075, 0],
		[elbow, 0.051, 0.05, 0],
		[elbow.lerp(wrist, 0.48), 0.042, 0.053, 0],
		[wrist, 0.029, 0.036, 0],
		[palm, 0.018, 0.041, 0],
	], 0, 12, 3)
	for i in range(-1, 2):
		var p := palm + Vector3(0, i * 0.013, i * 0.017)
		m.spike(p, p + Vector3(-0.021 * side, -0.078, 0.014 + i * 0.014), 0.016, 0, 2, Vector3(0, 0, 0.013))

## Find the same hide surface the loft follows, so scutes follow changes in girth.
static func _section(rows: Array, z: float) -> Vector3:
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		if z > b[0].z: continue
		var f := inverse_lerp(a[0].z, b[0].z, z)
		return Vector3(a[0].y, a[1], a[2]).lerp(Vector3(b[0].y, b[1], b[2]), f)
	var last: Array = rows.back()
	return Vector3(last[0].y, last[1], last[2])

static func _back(ring: Vector3, z: float, angle: float) -> Vector3:
	return Vector3(sin(angle) * ring.y, ring.x + cos(angle) * ring.z, z)

static func _weight(z: float) -> Variant:
	if z < -1.16: return 4
	if z < -0.96: return [4, 3, inverse_lerp(-1.16, -0.96, z)]
	if z < -0.77: return 3
	if z < -0.51: return [3, 0, inverse_lerp(-0.77, -0.51, z)]
	if z < 0.49: return 0
	if z < 0.74: return [0, 1, inverse_lerp(0.49, 0.74, z)]
	return 1

static func _armoured(m: DinoMesh) -> void:
	var plated := m.clade == "stegosaur"
	var nodosaur := m.clade == "nodosaur" or m.genus in SPINY
	var club := not nodosaur and not plated and m.genus not in ["Stegouros", "Antarctopelta", "Kunbarrasaurus", "Minmi", "Liaoningosaurus", "Jakapil", "Cedarpelta", "Gastonia", "Gobisaurus", "Shamosaurus"]
	var girth := 0.94 + posmod(m.seed_value, 11) * 0.011
	var w := girth * (0.85 if plated else 0.95 if nodosaur else 1.0)
	if m.genus == "Jakapil":
		w = 0.63
		m.proportions = Vector3(0.73, 1.32, 1.0)
	var h := 0.15 if plated else 0.0
	var rows := [
		[Vector3(0, 0.41, -1.97 if not club else -1.81), 0.004, 0.003, 4],
		[Vector3(0, 0.41, -1.66), 0.054 if club else 0.04, 0.045, 4],
		[Vector3(0, 0.43, -1.33), 0.066, 0.060, 4],
		[Vector3(0, 0.46 + h * 0.34, -1.10), 0.113, 0.097, [4, 3, 0.5]],
		[Vector3(0, 0.51 + h * 0.61, -0.86), 0.206 * w, 0.167, 3],
		[Vector3(0, 0.53 + h, -0.67), 0.387 * w, 0.239 + h * 0.26, [3, 0, 0.39]],
		[Vector3(0, 0.548 + h, -0.44), 0.529 * w, 0.297 + h * 0.63, 0],
		[Vector3(0, 0.534 + h * 0.88, -0.16), 0.604 * w, 0.339 + h * 0.75, 0],
		[Vector3(0, 0.525 + h * 0.58, 0.13), 0.603 * w, 0.339 + h * 0.55, 0],
		[Vector3(0, 0.505 + h * 0.20, 0.42), 0.505 * w, 0.307 + h * 0.22, 0],
		[Vector3(0, 0.485, 0.61), 0.414 * w, 0.263, [0, 1, 0.43]],
		[Vector3(0, 0.449, 0.78), (0.163 if plated else 0.302) * w, 0.148 if plated else 0.21, 1],
		[Vector3(0, 0.405, 0.94), 0.099 if plated else 0.195, 0.084 if plated else 0.145, [1, 2, 0.27]],
		[Vector3(0, 0.37, 1.09), 0.082 if plated else 0.159, 0.071 if plated else 0.121, 2],
		[Vector3(0, 0.36, 1.13), 0.025, 0.021, 2],
	]
	if m.genus == "Jakapil":
		# A long balancing tail and shallower chest, with the arms clear of the ground.
		for row: Array in rows:
			var centre: Vector3 = row[0]
			var shoulder := smoothstep(-0.62, 0.99, centre.z)
			centre.y += 0.185 * shoulder
			centre.z += minf(centre.z + 0.59, 0.0) * 0.41
			row[0] = centre
			row[2] *= 0.73
	m.loft(rows, 0, 26, 4)
	_legs(m, 5, 0.118, 0.154, w)
	if m.genus == "Jakapil":
		for i in 16:
			var z := -1.16 + 0.131 * i
			for side: float in SIDES:
				for n in 2:
					var point := _back(_section(rows, z), z, side * (0.22 + n * 0.76))
					m.egg(point, Vector3(0.058, 0.035, 0.089), _weight(z), 6, Vector3(0.29, 0, -side * 0.55), 8)
	elif plated: _plates(m, rows)
	else: _armour(m, rows, nodosaur, club)
	_shield_head(m, plated, nodosaur)

static func _shield_head(m: DinoMesh, plated: bool, nodosaur: bool) -> void:
	var h := m.j[1]
	if m.genus == "Jakapil": h.y += 0.185
	var w := 0.55 if plated or m.genus == "Jakapil" else 0.80 if nodosaur else 1.0
	var muzzle := 0.072 if plated or nodosaur or m.genus == "Jakapil" else 0.123
	m.loft([
		[h + Vector3(0, 0.026, -0.119), 0.056 * w, 0.062, 2],
		[h + Vector3(0, 0.029, -0.045), 0.198 * w, 0.121 * w, 2],
		[h + Vector3(0, 0.021, 0.061), 0.192 * w, 0.135 * w, 2],
		[h + Vector3(0, 0.011, 0.16), 0.143 * w, 0.109 * w, 2],
		[h + Vector3(0, -0.002, 0.248), muzzle, 0.081 * w, 2],
		[h + Vector3(0, -0.012, 0.291), muzzle * 0.78, 0.051 * w, 2],
		[h + Vector3(0, -0.022, 0.303), muzzle * 0.17, 0.034 * w, 2],
	], 0, 16, 3)
	m.egg(h + Vector3(0, -0.038, 0.281), Vector3(muzzle * 0.96, 0.044 * w, 0.053), 2, 2, Vector3(0.23, 0, 0))
	m.egg(h + Vector3(0, -0.062 * w, 0.208), Vector3(muzzle * 1.04, 0.009, 0.114), 2, 9)
	for side: float in SIDES:
		m.egg(h + Vector3(side * muzzle * 0.87, 0.02 * w, 0.261), Vector3(0.008, 0.015 * w, 0.021), 2, 9, Vector3(0, -side * 0.41, side * 0.43), 8)
		m.eye(h + Vector3(side * 0.17 * w, 0.044 * w, 0.099), 0.026 * sqrt(w), 2, side)
		m.egg(h + Vector3(side * 0.152 * w, 0.082 * w, 0.079), Vector3(0.052, 0.022 * w, 0.079), 2, 6, Vector3(0.13, -0.27 * side, -0.37 * side), 10)
		if plated or m.genus == "Jakapil": continue
		var cheek := h + Vector3(side * 0.15 * w, -0.023, 0.012)
		m.spike(cheek, cheek + Vector3(side * 0.093 * w, -0.079, -0.054), 0.05 * w, 2, 6)
		var brow := h + Vector3(side * 0.131 * w, 0.081, -0.012)
		m.spike(brow, brow + Vector3(side * (0.073 if nodosaur else 0.136), 0.056, -0.15), 0.08 * w, 2, 6)
		for k in 3:
			m.egg(h + Vector3(side * 0.061 * w, (0.143 - k * 0.018) * w, 0.005 + k * 0.079), Vector3(0.064 * w, 0.029, 0.056), 2, 6, Vector3(0.22, 0, -side * 0.27), 8)

## Alternating keeled osteoderms. The neck half rings carry enlarged lateral plates.
static func _armour(m: DinoMesh, rows: Array, nodosaur: bool, club: bool) -> void:
	var long_spurs := m.genus in SPINY
	for i in 12:
		var z := -0.772 + i * 0.15
		var ring := _section(rows, z)
		var bone: Variant = _weight(z)
		var count := clampi(roundi(ring.y * 7.5), 2, 4)
		for j in range(-count, count + 1):
			var a := 1.36 * j / count
			var normal := Vector3(sin(a), cos(a), 0)
			var p := _back(ring, z, a) - normal * 0.006
			var radius := minf(0.112, 0.855 * ring.y / count) * (1.0 - 0.31 * absf(sin(a)))
			var tall := (0.055 if nodosaur else 0.025) + 0.036 * absf(sin(a))
			if i >= 9: tall *= 1.44
			var rear := Vector3(0, 0, -0.065)
			m.loft([
				[p - normal * 0.035, radius * 0.84, 0.081, bone],
				[p + normal * 0.012, radius, 0.096, bone],
				[p + normal * tall * 0.72 + rear * 0.37, radius * 0.34, 0.079, bone],
				[p + normal * tall + rear, 0.005, 0.021, bone],
			], 6, 10, 2)
			if j < count and i < 11:
				var offset := a + 0.68 / count
				var point := _back(_section(rows, z + 0.075), z + 0.075, offset)
				m.egg(point, Vector3(radius * 0.57, 0.023, 0.046), bone, 6, Vector3(0.12, 0, -offset), 6)
		for side: float in SIDES:
			var p := _back(ring, z, side * 1.30)
			var span := (0.13 if nodosaur else 0.068) + (0.05 if m.genus == "Zuul" else 0.0)
			if i in [8, 9, 10] and long_spurs:
				span = [0.21, 0.38, 0.23][i - 8]
				if m.genus == "Borealopelta" and i != 9: span *= 0.46
			var tip := p + Vector3(side * span, span * (0.80 if m.genus == "Sauropelta" else 0.33), -span * 0.61)
			m.spike(p - Vector3(side * 0.045, 0, 0), tip, 0.044 + span * 0.15, bone, 3 if span > 0.20 else 6, Vector3.UP * span * 0.12)
	for i in 7:
		var z := -0.89 - i * 0.116
		var ring := _section(rows, z)
		var macuahuitl := m.genus == "Stegouros"
		for side: float in SIDES:
			var p := _back(ring, z, side * 1.15)
			if macuahuitl:
				m.egg(p, Vector3(0.135, 0.031, 0.093), _weight(z), 6, Vector3(0, side * 0.52, 0), 8)
			else:
				var taper := 1.0 - i * 0.087
				m.spike(p * Vector3(0.86, 1, 1), p + Vector3(side * 0.069, 0.037, -0.109) * taper, 0.05 * taper, _weight(z), 6)
	if club:
		var size := 1.24 if m.genus in ["Ankylosaurus", "Euoplocephalus", "Anodontosaurus"] else 0.86
		# ROM 75860 preserves a remarkably low, flat terminal knob.
		var depth := 0.302 if m.genus == "Zuul" else 0.89
		for side: float in SIDES:
			m.egg(Vector3(side * 0.073 * size, 0.411, -1.714), Vector3(0.098, 0.098 * depth, 0.169) * size, 4, 6, Vector3(0, 0.12 * side, 0), 14)
		m.egg(Vector3(0, 0.407, -1.81), Vector3(0.086, 0.081 * depth, 0.107) * size, 4, 6)

static func _plates(m: DinoMesh, rows: Array) -> void:
	for i in 17:
		var z := 0.88 - i * 0.14
		var ring := _section(rows, z)
		var side := 1.0 if i % 2 == 0 else -1.0
		var p := _back(ring, z, side * 0.21)
		var up := Vector3(side * 0.19, 1, -0.20)
		var scale := 0.35 + 0.65 * sin(PI * i / 16.0)
		var height := (0.33 if m.genus == "Wuerhosaurus" else 0.40) * scale
		var bone: Variant = _weight(z)
		m.loft([
			[p - up * 0.035, 0.032, 0.081 * scale, bone],
			[p + up * height * 0.24, 0.042 * scale, 0.128 * scale, bone],
			[p + up * height * 0.52, 0.032 * scale, 0.157 * scale, bone],
			[p + up * height * 0.84, 0.018 * scale, 0.081 * scale, bone],
			[p + up * height, 0.004, 0.008, bone],
		], 4, 12, 3)
	for side: float in SIDES:
		for i in 2:
			var p := Vector3(side * 0.032, 0.42, -1.56 - i * 0.182)
			m.spike(p, p + Vector3(0.30 * side, 0.17, -0.24), 0.051, 4, 3, Vector3.UP * 0.035)

static func _beaked(m: DinoMesh) -> void:
	var early := m.clade == "ceratopsian"
	var w := (0.78 if early else 0.99) + posmod(m.seed_value, 13) * 0.006
	if m.genus == "Psittacosaurus": m.proportions = Vector3(0.91, 1.12, 1.0)
	var rows := [
		[Vector3(0, 0.31, -1.94 if early else -1.53), 0.004, 0.005, 4],
		[Vector3(0, 0.347, -1.35), 0.046, 0.061, 4],
		[Vector3(0, 0.485, -1.02), 0.11, 0.134, [4, 3, 0.48]],
		[Vector3(0, 0.57, -0.79), 0.179 * w, 0.189, [3, 0, 0.12]],
		[Vector3(0, 0.642, -0.56), 0.299 * w, 0.299 * w, [3, 0, 0.82]],
		[Vector3(0, 0.666, -0.33), 0.372 * w, 0.376 * w, 0],
		[Vector3(0, 0.65, -0.06), 0.409 * w, 0.407 * w, 0],
		[Vector3(0, 0.643, 0.21), 0.402 * w, 0.389 * w, 0],
		[Vector3(0, 0.655, 0.421), 0.36 * w, 0.36 * w, 0],
		[Vector3(0, 0.671, 0.576), 0.298 * w, 0.307 * w, [0, 1, 0.22]],
		[Vector3(0, 0.688, 0.747), 0.234 * w, 0.24 * w, 1],
		[Vector3(0, 0.678, 0.895), 0.197 * w, 0.21 * w, [1, 2, 0.27]],
		[Vector3(0, 0.643, 1.056), 0.143 * w, 0.143 * w, 2],
		[Vector3(0, 0.641, 1.13), 0.038, 0.038, 2],
	]
	m.loft(rows, 0, 24, 4)
	_legs(m, 5, 0.129, 0.166, w)
	if m.genus == "Psittacosaurus":
		for i in 33:
			var z := -1.47 + 0.022 * i
			var root := _back(_section(rows, z), z, sin(i * 1.91) * 0.14)
			var top := root + Vector3(0.03 * sin(i), 0.04 + 0.17 * sin(PI * i / 33.0) + 0.027 * cos(i * 2.4), -0.157)
			m.spike(root - Vector3.UP * 0.039, top, 0.009, _weight(z), 5, Vector3.UP * 0.041)
	var h := m.j[1]
	var snout := 0.62 if m.genus in SHORT_FACE else 0.76 if early else 1.0
	var skull := 0.82 if early else 1.0
	m.loft([
		[h + Vector3(0, 0.06, -0.148), 0.124 * skull, 0.128, 2],
		[h + Vector3(0, 0.029, -0.048), 0.216 * skull, 0.21 * skull, 2],
		[h + Vector3(0, 0.017, 0.061), 0.217 * skull, 0.219 * skull, 2],
		[h + Vector3(0, 0.006, 0.16 * snout), 0.17 * skull, 0.191 * skull, 2],
		[h + Vector3(0, -0.033, 0.258 * snout), 0.137 * skull, 0.149 * skull, 2],
		[h + Vector3(0, -0.065, 0.363 * snout), 0.118 * skull, 0.121 * skull, 2],
		[h + Vector3(0, -0.095, 0.428 * snout), 0.093 * skull, 0.083 * skull, 2],
		[h + Vector3(0, -0.11, 0.449 * snout), 0.044, 0.042, 2],
	], 0, 18, 3)
	# Deep lower jaw and hooked rostral bone.
	var beak := h + Vector3(0, -0.083, 0.394 * snout)
	m.loft([
		[beak + Vector3(0, 0.046, -0.04), 0.084, 0.055, 2],
		[beak + Vector3(0, 0.018, 0.018), 0.099, 0.064, 2],
		[beak + Vector3(0, -0.032, 0.072), 0.077, 0.047, 2],
		[beak + Vector3(0, -0.101, 0.092), 0.034, 0.021, 2],
		[beak + Vector3(0, -0.128, 0.082), 0.004, 0.005, 2],
	], 2, 14, 3)
	m.egg(h + Vector3(0, -0.125, 0.197 * snout), Vector3(0.143 * skull, 0.079, 0.24 * snout), 2, 0, Vector3(0.16, 0, 0))
	m.egg(beak + Vector3(0, -0.055, -0.079), Vector3(0.126 * skull, 0.011, 0.145 * snout), 2, 9, Vector3(0.29, 0, 0))
	for side: float in SIDES:
		var cheek := h + Vector3(0.149 * side * skull, -0.057, 0.05)
		m.spike(cheek, cheek + Vector3(side * (0.136 if early else 0.104), -0.095, -0.047), 0.082 * skull, 2, 6)
		var eye := h + Vector3(0.187 * side * skull, 0.056 * skull, 0.112 * snout)
		m.eye(eye, 0.033 if early else 0.028, 2, side)
		m.egg(eye + Vector3(-side * 0.014, 0.041, -0.01), Vector3(0.051, 0.028, 0.079), 2, 6, Vector3(0.23, -side * 0.16, -side * 0.4), 10)
		m.egg(h + Vector3(side * 0.118 * skull, -0.009, 0.335 * snout), Vector3(0.014, 0.023, 0.044), 2, 9, Vector3(0.22, -side * 0.33, side * 0.41), 8)
	if m.genus not in SHORT_FACE: _frill(m, h, early)
	if not early or m.genus in ["Zuniceratops", "Turanoceratops"]: _horns(m, h)

## A parietal shield drawn along the rising midline of the frill.
static func _frill(m: DinoMesh, h: Vector3, early: bool) -> void:
	var long := m.genus in LONG_FRILL
	var w := (0.297 if early else 0.421) * (0.96 + posmod(m.seed_value, 8) * 0.014)
	var base := h + Vector3(0, 0.003, -0.018)
	var rise := Vector3(0, 0.78, -0.626)
	var normal := Vector3(0, -rise.z, rise.y)
	var span := 0.49 if m.genus in ["Protoceratops", "Udanoceratops"] else 0.346 if early else 0.837 if long else 0.628
	var shape := [[0.0, 0.39], [0.21, 0.72], [0.45, 0.91], [0.64, 1.0], [0.79, 0.956 if long else 0.90], [0.926, 0.77 if long else 0.61], [1.0, 0.26 if long else 0.10]]
	var rows := []
	for s: Array in shape:
		rows.append([base + rise * s[0] * span, w * s[1], 0.093 - 0.065 * s[0], 2])
	m.loft(rows, 0, 28, 4)
	for side: float in SIDES:
		# Radiating colour follows the changing convexity of the parietals.
		for i in 5:
			var bands := []
			for j in 6:
				var t := j / 5.0
				var high := lerpf(0.37, 0.935 - 0.18 * i / 4.0, t)
				var across := (0.16 + i * 0.167) * lerpf(0.51, 1.0, t)
				var depth := (0.093 - high * 0.065) * sqrt(1.0 - across * across)
				var centre := base + rise * high * span + normal * (depth - 0.003) + Vector3.RIGHT * side * w * across
				var width := 0.003 + w * (0.098 if i % 2 == 0 else 0.048) * sin(t * PI) * (0.75 + t * 0.52)
				bands.append([centre, width, 0.009, 2])
			m.loft(bands, 4 if i % 2 == 0 else 5, 8, 2)
		if early: continue
		for n in 9:
			var t := 0.28 + 0.714 * n / 8.0
			var breadth := 0.0
			for i in range(1, shape.size()):
				var a: Array = shape[i - 1]
				var b: Array = shape[i]
				if t > b[0]: continue
				breadth = lerpf(a[1], b[1], inverse_lerp(a[0], b[0], t))
				break
			var p := base + rise * t * span + Vector3.RIGHT * (side * w * breadth)
			var dir := (Vector3.RIGHT * side * breadth + rise * (t - 0.61) * 2.7).normalized()
			var length := 0.035
			if m.genus in ["Styracosaurus", "Rubeosaurus"] and n >= 6: length = (n - 4) * 0.089
			elif m.genus in ["Spinops", "Einiosaurus", "Pachyrhinosaurus", "Achelousaurus"] and n == 7: length = 0.247
			elif m.genus in ["Kosmoceratops", "Sinoceratops", "Vagaceratops"] and n >= 4:
				length = 0.129
				dir = (dir * 0.36 + normal).normalized()
			elif m.genus in ["Diabloceratops", "Machairoceratops", "Lokiceratops"] and n == 7: length = 0.34
			elif m.genus == "Pentaceratops" and n == 2: length = 0.106
			if length > 0.1:
				_horn(m, p - dir * 0.035, p + dir * length, 0.048, normal * length * 0.121)
			else:
				m.spike(p - dir * 0.045, p + dir * length, 0.034, 2, 6)

static func _horn(m: DinoMesh, root: Vector3, tip: Vector3, width: float, curve: Vector3) -> void:
	var rows := []
	for i in 7:
		var t := i / 6.0
		var p := root.lerp(tip, t) + curve * (4.0 * t * (1.0 - t))
		var r := width * pow(1.0 - t, 0.86) + 0.001
		rows.append([p, r * 0.88, r, 2])
	m.loft(rows, 3, 12, 2)

static func _horns(m: DinoMesh, h: Vector3) -> void:
	var nasal := m.genus in NOSE_HORN
	var boss := m.genus in BOSS
	var nose := h + Vector3(0, 0.051, 0.312)
	if boss:
		m.egg(nose + Vector3(0, 0.033, -0.01), Vector3(0.145, 0.084, 0.136), 2, 6, Vector3(0.26, 0, 0), 16)
	elif m.genus not in ["Albertaceratops", "Lokiceratops", "Medusaceratops", "Zuniceratops", "Turanoceratops"]:
		var size := 0.35 if nasal else 0.142
		var bent := m.genus == "Einiosaurus"
		var toward := 0.28 if bent else -0.082 if m.genus == "Centrosaurus" else 0.059
		_horn(m, nose, nose + Vector3(0, 0.14 if bent else size, toward), 0.089 if nasal else 0.071, Vector3(0, 0.138 if bent else 0.015, -0.026))
	for side: float in SIDES:
		var p := h + Vector3(0.131 * side, 0.148, 0.059)
		var stretch := 0.94 + posmod(m.seed_value, 9) * 0.015
		var v := Vector3(0.098 * side, 0.324, 0.354) * stretch
		if m.genus in ["Chasmosaurus", "Utahceratops", "Spiclypeus", "Zuniceratops", "Turanoceratops"]: v *= 0.55
		elif m.genus in ["Nasutoceratops", "Kosmoceratops", "Albertaceratops", "Lokiceratops"]: v = Vector3(0.292 * side, 0.187, 0.191)
		elif m.genus == "Diabloceratops": v = Vector3(0.124 * side, 0.194, 0.064)
		elif nasal: v = Vector3(side * 0.032, 0.11, 0.035)
		m.egg(p, Vector3(0.101, 0.065, 0.119), 2, 6, Vector3(0, 0, -side * 0.45))
		if not boss:
			var r := 0.052 if nasal else 0.086
			_horn(m, p, p + v, r, Vector3(side * v.x * v.x * 0.84, v.y * 0.16, -0.14 * v.z))

static func _giant(m: DinoMesh) -> void:
	var spined := m.genus in DICRAEOSAURS
	var high := m.genus in HIGH
	var thick := m.clade == "titanosaur"
	var w := (1.04 if thick else 0.94) + posmod(m.seed_value, 9) * 0.009
	var rise := 0.096 if high else 0.0
	var h := m.j[1]
	var rows := [
		[Vector3(0, 0.349, -2.33 if thick else -2.53), 0.003, 0.004, 5],
		[Vector3(0, 0.41, -2.05), 0.012, 0.018, 5],
		[Vector3(0, 0.567, -1.664), 0.024, 0.036, 5],
		[Vector3(0, 0.71, -1.265), 0.041, 0.059, [5, 4, 0.19]],
		[Vector3(0, 0.76, -1.05), 0.067, 0.089, [5, 4, 0.53]],
		[Vector3(0, 0.811, -0.767), 0.108, 0.127, 4],
		[Vector3(0, 0.85, -0.577), 0.161, 0.181, 4],
		[Vector3(0, 0.867, -0.41), 0.219 * w, 0.228, [4, 0, 0.55]],
		[Vector3(0, 0.817, -0.219), 0.264 * w, 0.333, 0],
		[Vector3(0, 0.793, -0.038), 0.29 * w, 0.368, 0],
		[Vector3(0, 0.813 + rise * 0.5, 0.17), 0.27 * w, 0.354, 0],
		[Vector3(0, 0.857 + rise, 0.31), 0.225 * w, 0.277, 0],
		[Vector3(0, 0.942 + rise, 0.459), 0.165 * w, 0.198, [0, 1, 0.51]],
		[Vector3(0, 1.063 + rise, 0.653), 0.119 * w, 0.153, 1],
		[Vector3(0, 1.242, 0.90), 0.095 * w, 0.119, 1],
		[Vector3(0, 1.461, 1.15), 0.076 * w, 0.095, [1, 2, 0.35]],
		[Vector3(0, 1.615, 1.36), 0.057 * w, 0.074, 2],
		[h + Vector3(0, -0.014, -0.115), 0.048, 0.061, [2, 3, 0.25]],
		[h, 0.047, 0.049, 3],
		[h + Vector3(0, 0, 0.042), 0.012, 0.019, 3],
	]
	m.loft(rows, 0, 26, 4)
	_legs(m, 6, 0.093, 0.122, w)
	if spined: _spines(m, rows)
	if m.genus in ["Saltasaurus", "Ampelosaurus", "Rapetosaurus", "Magyarosaurus", "Lirainosaurus", "Neuquensaurus"]:
		for n in 11:
			var z := -0.48 + n * 0.082
			var ring := _section(rows, z)
			for j in range(-3, 4):
				var p := _back(ring, z, j * 0.34)
				m.egg(p, Vector3(0.038, 0.026, 0.046), 0, 6, Vector3(0, 0, -j * 0.34), 8)
	var broad := m.genus == "Nigersaurus"
	var muzzle := 0.126 if broad else 0.053
	var crest := 0.031 if high else 0.0
	m.loft([
		[h + Vector3(0, 0.001, -0.066), 0.024, 0.022, 3],
		[h + Vector3(0, 0.017, -0.013), 0.067, 0.074 + crest, 3],
		[h + Vector3(0, 0.006, 0.038), 0.073, 0.079 + crest, 3],
		[h + Vector3(0, -0.009, 0.083), 0.052, 0.059, 3],
		[h + Vector3(0, -0.031, 0.134), muzzle * 0.86, 0.049, 3],
		[h + Vector3(0, -0.04, 0.169), muzzle, 0.047, 3],
		[h + Vector3(0, -0.044, 0.193), muzzle * 0.74, 0.032, 3],
		[h + Vector3(0, -0.045, 0.197), muzzle * 0.37, 0.018, 3],
	], 0, 18, 3)
	m.egg(h + Vector3(0, -0.059, 0.15), Vector3(muzzle * 1.02, 0.006, 0.059), 3, 9, Vector3(0.21, 0, 0))
	for side: float in SIDES:
		m.eye(h + Vector3(side * 0.068, 0.026, 0.03), 0.014, 3, side)
		m.egg(h + Vector3(side * muzzle * 0.83, -0.009, 0.151), Vector3(0.006, 0.008, 0.014), 3, 9, Vector3(0.12, -side * 0.33, side * 0.68), 8)

static func _spines(m: DinoMesh, rows: Array) -> void:
	var forward := m.genus == "Bajadasaurus"
	for n in 17:
		var z := -0.178 + n * 0.09
		var ring := _section(rows, z)
		var bone: Variant = [0, 1, smoothstep(0.31, 0.65, z)] if z < 0.90 else [1, 2, smoothstep(0.96, 1.38, z)]
		var height := 0.115 + 0.269 * smoothstep(0.29, 0.88, z)
		if m.genus not in ["Amargasaurus", "Bajadasaurus"]: height *= 0.5
		for side: float in SIDES:
			var p := _back(ring, z, side * 0.29) - Vector3.UP * 0.043
			var end := p + Vector3(side * 0.165, 1.0, 0.56 if forward else -0.43) * height
			m.loft([
				[p, 0.024, 0.075, bone],
				[p.lerp(end, 0.52), 0.017, 0.05, bone],
				[p.lerp(end, 0.92), 0.011, 0.026, bone],
				[end, 0.006, 0.013, bone],
			], 6, 8, 2)
