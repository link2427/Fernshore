class_name Plumage extends RefCounted
## Ground birds and their relatives. The longest forearm feathers grow from the ulna,
## the flight feathers of the hand from the wrist onward. Each vane has its own camber.

const DIVERS := ["Hesperornis", "Parahesperornis", "Baptornis", "Canadaga", "Fumicollis", "Brodavis", "Asiahesperornis", "Chupkaornis", "Judinornis", "Enaliornis", "Pasquiaornis", "Potamornis"]
const FLIGHTLESS := DIVERS + ["Patagopteryx", "Gargantuavis"]
const STREAMERS := ["Confuciusornis", "Changchengornis", "Eoconfuciusornis", "Protopteryx", "Dapingfangornis", "Yuanchuavis"]
const EARLY := ["Caudipteryx", "Similicaudipteryx", "Protarchaeopteryx", "Incisivosaurus"]
const CRESTS := {"Citipati": 0.14, "Corythoraptor": 0.22, "Oviraptor": 0.055, "Rinchenia": 0.19, "Anzu": 0.18,
	"Ganzhousaurus": 0.035, "Khaan": 0.025, "Banji": 0.10, "Tongtianlong": 0.055, "Nemegtomaia": 0.11}

static func build(m: DinoMesh) -> void:
	if m.clade == "bird":
		_bird(m)
		return
	var digger := m.clade == "alvarezsaur"
	var fan := m.clade == "oviraptorosaur"
	var sickles := m.clade == "therizinosaur"
	var giant := m.genus == "Deinocheirus"
	var gracile := m.genus in ["Falcarius", "Beipiaosaurus", "Jianchangosaurus"]
	var girth := 0.73 if digger else 1.51 if giant else 1.38 if sickles and not gracile else 1.00
	var length := 1.64 if digger else 0.79 if fan else 1.39 if sickles else 1.71 if giant else 2.0
	m.proportions = Vector3(0.89, 0.74, 1.0) if digger or fan else Vector3(0.86, 0.66, 1.0)
	if m.genus == "Corythoraptor": m.proportions.y = 0.84
	girth *= 0.96 + posmod(m.seed_value, 9) * 0.01
	length *= 0.96 + posmod(m.seed_value / 17, 9) * 0.01
	_trunk(m, girth, length, fan or giant)
	_face(m, digger, fan, sickles, giant)
	for i in 2:
		_leg(m, i, girth, sickles and not gracile)
		_arm(m, i, girth, digger, fan, sickles, giant)

static func _vane(m: DinoMesh, a: Vector3, b: Vector3, r: float, bone: Variant, mat: int, bank := 0.0, arch := 0.012) -> void:
	var rise := Vector3.UP * arch
	m.loft([
		[a, r * 0.18, r * 0.12, bone, bank],
		[a.lerp(b, 0.34) + rise, r * 0.86, r * 0.18, bone, bank],
		[a.lerp(b, 0.72) + rise * 0.82, r, r * 0.14, bone, bank],
		[a.lerp(b, 0.94) + rise * 0.21, r * 0.54, r * 0.08, bone, bank],
		[b, r * 0.04, r * 0.03, bone, bank]
	], mat, 6, 1)

static func _trunk(m: DinoMesh, girth: float, length: float, fan: bool) -> void:
	var b := m.j[0]
	var n := m.j[1]
	var h := m.j[2]
	var mid := m.j[3]
	var tip := m.j[4]
	var heavy := girth > 1.25
	var gut := 0.061 if heavy else 0.0
	# Long tails continue past the last articulated vertebra, with decreasing lateral flex.
	var tuft := tip + Vector3(0, -0.095, -length - tip.z)
	var tail_bone := [6, 0, 0.55 if length > 1.5 else 0.18]
	var outline := []
	if not fan:
		outline.append([tuft, 0.004, 0.006, tail_bone])
		outline.append([tip.lerp(tuft, 0.62) + Vector3.UP * 0.02, girth * 0.025, girth * 0.041, tail_bone])
		outline.append([tip, girth * 0.056, girth * 0.069, [6, 0, 0.3]])
	else:
		outline.append([tuft if length > 1.0 else tip, 0.014, 0.014, tail_bone])
		if length > 1.0: outline.append([tip, 0.075, 0.095, [6, 0, 0.3]])
	outline.append_array([
		[mid, girth * 0.088, girth * 0.103, [6, 5, 0.54]],
		[b + Vector3(0, 0.037, -0.345), girth * 0.128, girth * 0.148, [5, 0, 0.58]],
		[b + Vector3(0, -gut * 0.73, -0.11), girth * 0.181, girth * 0.212, 0],
		[b + Vector3(0, -0.012 - gut, 0.067), girth * 0.183, girth * 0.219, 0],
		[b + Vector3(0, 0.016 - gut * 0.49, 0.239), girth * 0.151, girth * 0.175, [0, 1, 0.1]],
		[b + Vector3(0, 0.125, 0.359), girth * 0.103, girth * 0.114, [0, 1, 0.76]],
		[(b + Vector3(0, 0.125, 0.36)).lerp(n, 0.52) + Vector3.BACK * 0.024, girth * 0.075, girth * 0.09, 1],
		[n, girth * 0.064, girth * 0.074, [1, 2, 0.52]],
		[n.lerp(h, 0.67) + Vector3.FORWARD * 0.033, girth * 0.061, girth * 0.073, 2],
		[h + Vector3(0, -0.017, -0.014), girth * 0.052, girth * 0.053, [2, 3, 0.62]],
		[h + Vector3(0, 0.015, 0.017), 0.009, 0.009, 3]
	])
	m.loft(outline, 8, 22)
	# Primary feather tracts overlap the short coverts along the rump.
	for s: float in [-1.0, 1.0]:
		for i in 8:
			var t := i / 7.0
			var root := b + Vector3(girth * 0.070 * s, girth * (0.134 - 0.064 * t) - gut * (1.0 - t), 0.05 - t * 0.47)
			var end := root + Vector3(girth * (0.076 - 0.084 * t) * s, -0.049 + t * 0.089, -0.219)
			_vane(m, root, end, 0.051 * girth, [0, 5, t * 0.7], 5 if i == 6 else 8, s * 0.42, 0.041)
		# Layer a ruff along the back edge of the neck.
		for i in 9:
			var t := i / 8.0
			var root := n.lerp(b + Vector3(0, 0.16, 0.376), t) + Vector3(girth * s * 0.039, 0, -0.026)
			var end := root + Vector3(girth * s * 0.017, -0.096, -0.072 - 0.039 * t)
			_vane(m, root, end, girth * 0.026, 1, 8, s * 0.70)
	if m.genus == "Deinocheirus":
		# Tall neural spines above the hips. The covering and exact height are conjectural.
		m.loft([
			[mid, 0.09, 0.06, 5],
			[b + Vector3(0, 0.19, -0.37), 0.133, 0.165, [5, 0, 0.55]],
			[b + Vector3(0, 0.30, -0.11), 0.119, 0.242, 0],
			[b + Vector3(0, 0.26, 0.08), 0.113, 0.224, 0],
			[b + Vector3(0, 0.18, 0.29), 0.103, 0.132, 0],
			[b + Vector3(0, 0.19, 0.36), 0.071, 0.079, 1]
		], 8)
	if fan:
		var anchor := tuft if length > 1.0 else tip
		for i in 17:
			var spread := (i - 8) / 8.0
			var start := anchor + Vector3(spread * 0.032, -0.009, 0.108)
			var end := anchor + Vector3(spread * 0.218, 0.091 - 0.043 * spread * spread, -0.327 + spread * spread * 0.123)
			_vane(m, start, end, 0.034, tail_bone, 5 if i % 4 == 0 else 4 if absi(i - 8) < 2 else 8, 0.0, 0.018)
			_vane(m, start, start.lerp(end, 0.64) + Vector3.UP * 0.022, 0.024, tail_bone, 10 if i % 2 == 0 else 8)

static func _face(m: DinoMesh, digger: bool, fan: bool, sickles: bool, giant: bool) -> void:
	var h := m.j[2]
	var early := m.genus in EARLY
	var w := 0.106 if fan and not early else 0.117 if giant else 0.074 if digger else 0.087
	var height := 0.128 if fan and not early else 0.097 if giant else 0.079
	var bill := 0.235 if fan else 0.35 if giant else 0.22 if sickles else 0.265
	var breadth := 0.073 if fan else 0.094 if giant else 0.024 if digger else 0.049
	var crest: float = CRESTS.get(m.genus, 0.0)
	m.egg(h, Vector3(w, height, w * 1.19), 3, 8, Vector3.ZERO, 18)
	_bill(m, h, bill, breadth, height * (0.94 if fan else 0.61), 0.045 if fan else 0.016 if sickles else 0.004, digger, giant)
	if crest > 0.0:
		var sweep := 0.01 if m.genus in ["Rinchenia", "Corythoraptor"] else 0.067
		m.loft([
			[h + Vector3(0, 0.043, 0.098), 0.06, 0.101, 3],
			[h + Vector3(0, 0.104, 0.089), 0.049, 0.095, 3],
			[h + Vector3(0, 0.116 + 0.57 * crest, sweep), 0.031, 0.078, 3],
			[h + Vector3(0, 0.115 + 0.89 * crest, sweep - 0.012), 0.019, 0.056, 3],
			[h + Vector3(0, 0.117 + crest, sweep - 0.033), 0.003, 0.008, 3]
		], 4, 12, 2)
	for s: float in [-1.0, 1.0]:
		var eye := h + Vector3(s * w * 0.97, 0.022, 0.033)
		var r := 0.033 if m.genus == "Shuvuuia" else 0.024 if fan else 0.022
		m.egg(eye - Vector3(s * r * 0.31, 0.002, 0.021), Vector3(0.012, r * 1.17, r * 2.41), 3, 5, Vector3(-0.16, 0, 0))
		m.eye(eye, r, 3, s)
		var brow := eye + Vector3(-s * 0.009, r, 0.002)
		_vane(m, brow, h + Vector3(w * s * 0.47, 0.036, -w * 1.15), 0.014, 3, 10, s * 0.68, 0.008)
		if fan or sickles:
			for i in 5:
				var a := h + Vector3(w * s * 0.55, height * (0.66 - i * 0.19), -w * 0.57)
				_vane(m, a, a + Vector3(s * 0.039, -0.047, -0.084 + i * 0.006), 0.021, 3, 8, s * 1.0)

static func _bill(m: DinoMesh, h: Vector3, length: float, width: float, depth: float, hook: float, teeth: bool, paddle: bool) -> void:
	var hinge := m.start(4)
	var base := h + Vector3.UP * (hinge.y - m.start(3).y)
	var gap := 0.004
	var turn: Basis = m.bones[4][3]
	var upper := []
	var lower := []
	for row: Array in [[0.05, 1.2, 0.89], [0.34, 1.12, 1.0], [0.59, 0.96, 0.78], [0.84, 1.11 if paddle else 0.67, 0.54], [0.965, 0.78 if paddle else 0.36, 0.33], [1.0, 0.045, 0.055]]:
		var f: float = row[0]
		var w: float = width * row[1]
		var d: float = depth * row[2]
		upper.append([base + Vector3(0, d * 0.5 - hook * pow(f, 8.0), f * length), w, d * 0.56, 3])
		var jaw := base + Vector3(0, -d * 0.25 - gap, f * (length - hook * 0.69))
		lower.append([hinge + turn * (jaw - hinge), w * 0.93, d * 0.255, 4])
	if teeth:
		m.loft(upper.slice(0, 4), 0, 14, 2)
		m.loft(upper.slice(3), 2, 14, 2)
	else: m.loft(upper, 2, 14, 2)
	m.loft(lower, 2 if not teeth else 1, 12, 2)
	for s: float in [-1.0, 1.0]:
		var nostril := base + Vector3(width * 0.92 * s, depth * 0.59, length * 0.58)
		m.egg(nostril, Vector3(0.005, depth * 0.074, length * 0.092), 3, 9, Vector3(0.11, -s * 0.24, 0), 8)
		if teeth:
			for i in 6:
				var f := 0.41 + i * 0.067
				var at := base + Vector3(width * (1.02 - f * 0.39) * s, depth * 0.12, length * f)
				m.spike(at, at + Vector3(0, -0.018, -0.004), 0.004, 3, 3)

static func _leg(m: DinoMesh, i: int, girth: float, four: bool) -> void:
	var upper := 7 + i * 4
	var shin := upper + 1
	var shank := upper + 2
	var toe := upper + 3
	var a := m.start(upper)
	var knee := m.end(upper)
	var ankle := m.end(shin)
	var foot := m.start(toe)
	var t := 0.87 if m.clade == "alvarezsaur" else girth
	m.loft([
		[a + Vector3.UP * 0.138, t * 0.031, t * 0.04, 0],
		[a + Vector3.UP * 0.06, t * 0.089, t * 0.123, [0, upper, 0.53]],
		[a.lerp(knee, 0.28), t * 0.104, t * 0.13, upper],
		[a.lerp(knee, 0.73), t * 0.078, t * 0.093, upper],
		[knee, t * 0.062, t * 0.073, [upper, shin, 0.51]],
		[knee.lerp(ankle, 0.28), t * 0.054, t * 0.07, shin],
		[knee.lerp(ankle, 0.71), t * 0.032, t * 0.036, shin],
		[ankle, t * 0.018, t * 0.021, [shin, shank, 0.51]]
	], 8, 14, 2)
	m.loft([
		[knee.lerp(ankle, 0.65), t * 0.028, t * 0.032, shin],
		[ankle, t * 0.031, t * 0.033, [shin, shank, 0.51]],
		[ankle.lerp(foot, 0.21), t * 0.023, t * 0.024, shank],
		[ankle.lerp(foot, 0.62), t * 0.021, t * 0.025, shank],
		[foot, t * 0.034, t * 0.025, [shank, toe, 0.58]],
		[foot + Vector3(0, -0.005, 0.028), t * 0.024, t * 0.015, toe]
	], 6, 12, 2)
	for k in 5:
		var pt := ankle.lerp(foot, 0.49 + k * 0.096)
		m.egg(pt + Vector3(0, 0.005, t * 0.019), Vector3(0.022, 0.011, 0.010) * t, shank, 6, Vector3(-0.31, 0, 0), 8)
	_toes(m, foot, toe, t, i, four, false)

static func _toes(m: DinoMesh, foot: Vector3, k: int, scale: float, i: int, four: bool, bird: bool) -> void:
	var side := -1.0 if i == 0 else 1.0
	for n in range(-1, 3 if four or bird else 2):
		var heel := n == 2
		var reach := 0.139 if n == 0 else -0.074 if heel and bird else 0.024 if heel else 0.095
		var v := Vector3(-side * 0.081 if heel else side * n * 0.056, 0, reach) * scale
		var a := foot + v * 0.081
		var b := foot + v * 0.72 + Vector3.DOWN * 0.017
		var tip := foot + v + Vector3.DOWN * 0.016
		var r := minf(scale, 1.23)
		m.loft([[a, r * 0.021, r * 0.019, k], [a.lerp(b, 0.43), r * 0.015, r * 0.018, k],
			[b, r * 0.014, r * 0.014, k], [tip, r * 0.011, r * 0.011, k]], 6, 8, 2)
		m.spike(tip, tip + v.normalized() * 0.039 * scale + Vector3.DOWN * 0.015, r * 0.012, k, 2, Vector3.UP * 0.006)

static func _arm(m: DinoMesh, i: int, t: float, digger: bool, fan: bool, sickles: bool, giant: bool) -> void:
	var s := -1.0 if i == 0 else 1.0
	var bone := 15 + i
	var b := m.j[0]
	var a := b + Vector3(s * t * 0.128, 0.077, 0.256)
	var big := sickles or giant
	var elbow := a + Vector3(0.093 * s, -0.26 if big else -0.146, -0.085 if not digger else -0.026)
	var wrist := elbow + Vector3(s * 0.038, -0.061, 0.313 if big else 0.19 if not digger else 0.084)
	var palm := wrist + Vector3(0.012 * s, -0.071, 0.125 if big else 0.068)
	if digger:
		elbow = a + Vector3(0.059 * s, -0.089, -0.034)
		wrist = elbow + Vector3(0.009 * s, -0.037, 0.076)
		palm = wrist + Vector3(0, -0.027, 0.041)
	m.loft([
		[a + Vector3(-s * 0.05, 0.03, 0), 0.042 * t, 0.057 * t, 0],
		[a, 0.063 * t, 0.081 * t, [0, bone, 0.51]],
		[a.lerp(elbow, 0.53), 0.054 * t, 0.063 * t, bone],
		[elbow, 0.044 * t, 0.053 * t, bone],
		[elbow.lerp(wrist, 0.51), 0.04 * t, 0.047 * t, bone],
		[wrist, 0.026 * t, 0.034 * t, bone],
		[palm, 0.023 * t, 0.044 * t, bone]
	], 8, 12, 2)
	if digger:
		m.spike(palm, palm + Vector3(-s * 0.024, -0.073, 0.063), 0.027, bone, 3, Vector3(0, 0.009, 0.011))
		return
	for finger in range(-1, 2):
		var root := palm + Vector3(0, finger * t * 0.027, 0)
		var digit := root + Vector3(-s * 0.013, -0.058 + finger * 0.015, (0.113 if big else 0.059) - absf(finger) * 0.012)
		var blade := (0.306 if m.genus == "Therizinosaurus" else 0.20 if sickles else 0.092 if giant else 0.049) * (1.0 - absf(finger) * 0.16)
		var tip := digit + Vector3(-s * 0.079, -0.88 + finger * 0.10, 0.44 + finger * 0.16) * blade
		m.loft([[root, t * 0.014, t * 0.016, bone], [root.lerp(digit, 0.44) + Vector3.BACK * 0.012, t * 0.012, t * 0.013, bone],
			[digit, t * 0.011, t * 0.014, bone]], 6, 8, 2)
		m.spike(digit, tip, (0.018 if big else 0.012) * t, bone, 3 if big else 2, Vector3(0, blade * 0.025, blade * 0.126))
	if big:
		for k in 7:
			var a1 := a.lerp(elbow, k * 0.13) + Vector3(s * t * 0.037, 0, 0)
			_vane(m, a1, a1 + Vector3(s * 0.047, -0.119, -0.067), 0.033, bone, 8, s * 1.12)
		return
	for k in 14:
		var f := k / 13.0
		var shaft := elbow.lerp(palm, f) + Vector3(s * 0.019, 0, 0)
		var quill := shaft + Vector3(s * (0.043 + 0.064 * f), -0.082 - f * 0.138, -0.19 - 0.082 * sin(f * PI))
		if fan: quill += Vector3(s * 0.025, -0.035, -0.062)
		_vane(m, shaft, quill, 0.032, bone, 5 if k < 2 or k >= 11 else 8, s * 1.42)
		_vane(m, shaft + Vector3(s * 0.018, 0, 0), shaft.lerp(quill, 0.54) + Vector3(s * 0.027, 0, 0), 0.024, bone, 4 if k >= 9 else 10, s * 1.42)

static func _bird(m: DinoMesh) -> void:
	var b := m.j[0]
	var n := m.j[8]
	var h := m.j[1]
	var tail := m.j[2]
	var diver := m.genus in DIVERS
	var narrow := m.genus in ["Ichthyornis", "Yanornis", "Longipteryx", "Longirostravis", "Janavis", "Rapaxavis", "Shanweiniao"] or diver
	var broad := m.genus in ["Vegavis", "Presbyornis", "Teviornis"]
	var long_tail := m.genus in ["Jeholornis", "Jixiangornis", "Shenzhouraptor"]
	var bulk := 1.13 if diver else 1.08 if broad else 0.95 + posmod(m.seed_value, 10) * 0.01
	var span := 0.94 + posmod(m.seed_value / 97, 15) * 0.01
	m.proportions.x = 1.06 if m.genus == "Ichthyornis" else span
	if diver:
		h += Vector3(0, 0.086, 0.184)
		m.proportions.y = 0.79
	elif m.genus in FLIGHTLESS:
		h += Vector3(0, 0.125, -0.099)
		m.proportions.y = 1.29
	m.loft([
		[tail, 0.038, 0.023, 5],
		[b + Vector3(0, 0.024, -0.291), 0.095, 0.079, [5, 0, 0.26]],
		[b + Vector3(0, 0, -0.134), 0.152 * bulk, 0.141 * bulk, 0],
		[b + Vector3(0, -0.012, 0.049), 0.177 * bulk, 0.19 * bulk, 0],
		[b + Vector3(0, 0.003, 0.21), 0.143 * bulk, 0.15 * bulk, [0, 1, 0.26]],
		[b + Vector3(0, 0.059, 0.286), 0.109, 0.118, 1],
		[n, 0.072, 0.086, [1, 2, 0.49]],
		[n.lerp(h, 0.57), 0.069, 0.074, 2],
		[h, 0.081, 0.084, [2, 3, 0.67]],
		[h + Vector3.BACK * 0.06, 0.022, 0.023, 3]
	], 8, 20)
	m.egg(h, Vector3(0.091, 0.104, 0.121), 3, 8, Vector3.ZERO, 18)
	if m.genus == "Falcatakely":
		_bill(m, h, 0.301, 0.063, 0.138, 0.042, false, false)
		var tooth := h + Vector3(0, -0.026, 0.279)
		m.spike(tooth, tooth + Vector3(0, -0.033, -0.004), 0.008, 3, 3)
	else:
		var bill := 0.336 if narrow else 0.245 if broad else 0.159 + posmod(m.seed_value / 71, 44) * 0.001
		_bill(m, h, bill, 0.064 if broad else 0.035 if narrow else 0.044, 0.067, 0.008, narrow, broad)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var eye := h + Vector3(s * 0.084, 0.024, 0.045)
		m.egg(eye + Vector3(0, -0.002, -0.047), Vector3(0.014, 0.039, 0.088), 3, 5, Vector3(-0.11, 0, 0))
		m.eye(eye, 0.024, 3, s)
		_vane(m, eye + Vector3(-0.009 * s, 0.024, 0.012), h + Vector3(s * 0.047, 0.044, -0.091), 0.014, 3, 10, 0.93 * s)
		var hip := 8 + i * 4
		var knee := m.end(hip)
		var foot := m.start(14 + i)
		m.loft([
			[m.start(hip), 0.054, 0.066, hip],
			[knee, 0.041, 0.047, [hip, hip + 1, 0.48]],
			[knee.lerp(foot, 0.28), 0.021, 0.025, hip + 1],
			[foot, 0.015, 0.018, hip + 1]
		], 6, 10, 2)
		# The feet point back in the extended rest pose. Lay out each toe in the same space.
		var first := m.points.size()
		_toes(m, foot, 14 + i, 1.02 if diver else 0.73, i, false, true)
		var turn: Basis = m.bones[14 + i][3]
		for k in range(first, m.points.size()):
			m.points[k] = foot + turn * (m.points[k] - foot)
			m.normals[k] = turn * m.normals[k]
		if m.genus in FLIGHTLESS:
			m.egg(b + Vector3(s * 0.17, 0.038, -0.017), Vector3(0.052, 0.089, 0.195), 0, 8, Vector3(-0.14, 0, 0))
		else: _wing(m, i, s, narrow)
		if m.genus in STREAMERS:
			var ribbon := tail + Vector3(0.056 * s, -0.054, -1.20 if m.genus == "Yuanchuavis" else -0.74)
			m.loft([[tail + Vector3(s * 0.023, 0, 0.027), 0.013, 0.006, 5],
				[tail.lerp(ribbon, 0.52) + Vector3.UP * 0.018, 0.014, 0.005, 5],
				[tail.lerp(ribbon, 0.81), 0.036, 0.006, 5], [ribbon, 0.005, 0.002, 5]], 5, 8, 2)
	if long_tail:
		var end := tail + Vector3(0, -0.021, -0.68)
		m.loft([[tail + Vector3.BACK * 0.085, 0.046, 0.049, 5], [tail.lerp(end, 0.48), 0.029, 0.031, 5], [end, 0.016, 0.014, 5]], 8, 12)
		tail = end
	for i in 11:
		var spread := (i - 5) / 5.0
		var end := tail + Vector3(spread * 0.151, -0.032 * spread * spread, -0.117 if diver else -0.257 + 0.065 * spread * spread)
		_vane(m, tail + Vector3(spread * 0.038, 0.028, 0.106), end, 0.035, 5, 5 if i == 0 or i == 10 else 8)

static func _wing(m: DinoMesh, i: int, s: float, pointed: bool) -> void:
	var arm := 6 + i * 4
	var hand := arm + 1
	var shoulder := m.start(arm)
	var wrist := m.end(arm)
	var tip := m.end(hand)
	var inner: Basis = m.bones[arm][3]
	var outer: Basis = m.bones[hand][3]
	# Broad leading edge, staggered secondaries and a slightly swept hand.
	m.loft([
		[shoulder, 0.071, 0.063, [0, arm, 0.56]],
		[shoulder.lerp(wrist, 0.48) + Vector3.FORWARD * 0.041, 0.10, 0.059, arm],
		[wrist + Vector3.FORWARD * 0.04, 0.089, 0.046, [arm, hand, 0.48]],
		[wrist.lerp(tip, 0.25) + Vector3.FORWARD * 0.036, 0.085, 0.034, hand],
		[wrist.lerp(tip, 0.52), 0.038, 0.018, hand],
		[wrist.lerp(tip, 0.59), 0.006, 0.006, hand]
	], 8, 12, 2)
	for row in 2:
		var n := 12 if row == 0 else 11
		var bone := arm if row == 0 else hand
		var frame := inner if row == 0 else outer
		for k in n:
			var f := k / float(n - 1)
			var base := shoulder.lerp(wrist, f) if row == 0 else wrist.lerp(tip, f * 0.46)
			var end: Vector3
			if row == 0:
				end = base + frame * Vector3(s * (0.015 + 0.121 * f), -0.043, -0.32 - sin(f * PI) * 0.071 - f * 0.04)
			else:
				end = base + frame * Vector3(s * (0.24 + 0.34 * f), -0.043 + 0.022 * f, -0.34 + pow(f, 1.82 if pointed else 3.1) * 0.321)
			var width := 0.061 if row == 0 else 0.079
			var bank := _bank(base, end, frame.y)
			var mat := 5 if row > 0 and k > 5 else 8
			_vane(m, base, end, width, bone, mat, bank)
			var cover := base + frame.y * 0.039
			var edge := base.lerp(end, 0.65) + frame.y * 0.023
			_vane(m, cover, edge, width * 0.85, bone, 10 if row > 0 and k < 5 else 8, bank)
			_vane(m, cover + frame.y * 0.006, cover.lerp(edge, 0.60) + frame.y * 0.012, width * 0.72, bone, 8, bank)

static func _bank(a: Vector3, b: Vector3, up: Vector3) -> float:
	var axis := (b - a).normalized()
	return Vector3.RIGHT.slide(axis).signed_angle_to(up.cross(axis), axis)
