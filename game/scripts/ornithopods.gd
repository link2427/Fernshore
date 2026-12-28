class_name Ornithopods extends RefCounted
## The two walking skeletons share a beak, but the big grazers carry weight on a column of fingers.
## See tools/cretaceous/ornithopods.md for the mounts and soft tissue reconstructions.

static func build(m: DinoMesh) -> void:
	if m.rig == "bellower":
		_grazer(m)
	else:
		_runner(m)

static func _grazer(m: DinoMesh) -> void:
	var iguanodont := m.clade == "iguanodont"
	var wide := m.genus in ["Iguanodon", "Lurdusaurus", "Shantungosaurus", "Magnapaulia"]
	var lean := m.genus in ["Mantellisaurus", "Ouranosaurus", "Tethyshadros", "Telmatosaurus"]
	var build := 1.13 if wide else 0.88 if lean else lerpf(0.91, 1.06, smoothstep(4, 12, m.length_m))
	var tail := 0.52 if m.genus == "Tenontosaurus" else 0.14
	var height := 0.86 if iguanodont else 0.91
	if m.genus == "Olorotitan": height = 0.99
	if m.genus == "Lurdusaurus": height = 0.76
	m.proportions = Vector3(build, height, 1.0)
	var h := m.j[1]
	var n := m.j[8]
	# A continuous surface from the tail tip across the hips to the base of the skull.
	m.loft([
		[m.j[2] + Vector3(0, -0.06, -tail), 0.004, 0.006, 5],
		[m.j[2] + Vector3(0, -0.009, -tail * 0.34), 0.022, 0.035, 5],
		[Vector3(0, 0.59, -1.36), 0.044, 0.080, 5],
		[m.j[7], 0.078, 0.126, [5, 4, 0.5]],
		[Vector3(0, 0.72, -0.70), 0.115, 0.177, 4],
		[Vector3(0, 0.74, -0.48), 0.175, 0.231, [4, 0, 0.74]],
		[Vector3(0, 0.729, -0.31), 0.227, 0.278, 0],
		[Vector3(0, 0.683, -0.09), 0.267, 0.312, 0],
		[Vector3(0, 0.664, 0.16), 0.247, 0.304, 0],
		[Vector3(0, 0.696, 0.345), 0.205, 0.248, 0],
		[Vector3(0, 0.765, 0.498), 0.156, 0.178, [0, 1, 0.29]],
		[Vector3(0, 0.855, 0.639), 0.115, 0.153, 1],
		[n, 0.094, 0.125, [1, 2, 0.48]],
		[h + Vector3(0, -0.03, -0.126), 0.084, 0.102, 2],
		[h + Vector3(0, -0.01, -0.063), 0.076, 0.085, [2, 3, 0.5]],
		[h, 0.014, 0.036, 3],
	], 0, 24, 4)
	# A loose, tapered throat fold follows the bend into the jaw.
	m.loft([
		[Vector3(0, 0.64, 0.39), 0.024, 0.042, 0],
		[Vector3(0, 0.708, 0.614), 0.047, 0.092, 1],
		[n + Vector3(0, -0.116, 0.036), 0.039, 0.082, [1, 2, 0.52]],
		[h + Vector3(0, -0.114, -0.045), 0.051, 0.053, 2],
		[h + Vector3(0, -0.079, 0.052), 0.025, 0.018, 3],
	], 1, 12)
	for side in 2:
		_grazer_leg(m, side, true)
		_grazer_leg(m, side, false)
	_bill(m, h, iguanodont)
	_crest(m, h)
	_ridge(m)

static func _grazer_leg(m: DinoMesh, side: int, front: bool) -> void:
	var s := -1.0 if side == 0 else 1.0
	var i := (6 if front else 12) + side * 3
	var hip := m.start(i)
	var knee := m.end(i)
	var foot := m.start(i + 2)
	if front:
		m.loft([
			[hip + Vector3(-0.064 * s, 0.227, -0.153), 0.016, 0.024, 0],
			[hip + Vector3(-0.017 * s, 0.131, -0.058), 0.073, 0.112, [0, i, 0.23]],
			[hip, 0.093, 0.134, [0, i, 0.67]],
			[hip.lerp(knee, 0.55), 0.069, 0.088, i],
			[knee, 0.064, 0.073, [i, i + 1, 0.48]],
			[knee.lerp(foot, 0.39), 0.056, 0.064, i + 1],
			[knee.lerp(foot, 0.73), 0.042, 0.048, i + 1],
			[foot, 0.047, 0.054, i + 2],
			[foot + Vector3(0, -0.032, 0.01), 0.043, 0.044, i + 2],
		])
		# Metacarpals II–IV form a narrow, weight-bearing bundle.
		for digit in range(-1, 2):
			var pad := foot + Vector3(0.013 * s * digit, -0.026, 0.033 * digit)
			m.egg(pad, Vector3(0.033, 0.024, 0.024), i + 2, 2, Vector3.ZERO, 8)
		if m.genus in ["Iguanodon", "Ouranosaurus", "Mantellisaurus", "Barilium", "Altirhinus", "Lurdusaurus", "Magnamanus"]:
			var thumb := foot + Vector3(-0.024 * s, 0.066, 0.036)
			var size := 0.117 if m.genus == "Iguanodon" else 0.075
			m.spike(thumb, thumb + Vector3(-s * 0.3, 0.57, 0.86) * size, size * 0.25, i + 1, 3)
			m.spike(foot + Vector3(0.025 * s, 0.063, -0.019), foot + Vector3(s * 0.044, 0.035, -0.092), 0.019, i + 1, 0)
		return
	var ankle := knee.lerp(foot, 0.61) + Vector3(0, 0.0, -0.09)
	m.loft([
		[hip + Vector3(-0.082 * s, 0.232, -0.02), 0.023, 0.028, 0],
		[hip + Vector3(-0.038 * s, 0.136, -0.034), 0.104, 0.170, [0, i, 0.2]],
		[hip + Vector3(-0.028 * s, -0.012, -0.023), 0.157, 0.201, [0, i, 0.6]],
		[hip.lerp(knee, 0.56), 0.138, 0.166, i],
		[knee, 0.103, 0.113, [i, i + 1, 0.42]],
		[knee.lerp(ankle, 0.53), 0.085, 0.126, i + 1],
		[ankle, 0.067, 0.077, i + 1],
		[ankle.lerp(foot, 0.62), 0.065, 0.059, i + 1],
		[foot, 0.087, 0.060, i + 2],
		[foot + Vector3(0, -0.019, 0.028), 0.063, 0.026, i + 2],
	], 0, 18)
	m.egg(foot + Vector3(0, -0.004, 0.022), Vector3(0.094, 0.046, 0.104), i + 2)
	for d in range(-1, 2):
		var toe := foot + Vector3(d * 0.062, -0.01, 0.094 - absi(d) * 0.023)
		var yaw := d * 0.37
		m.egg(toe, Vector3(0.042, 0.039, 0.076), i + 2, 0, Vector3(0, yaw, 0))
		m.egg(toe + Vector3(0.024 * d, -0.011, 0.052), Vector3(0.039, 0.029, 0.039), i + 2, 2, Vector3(0.13, yaw, 0))

static func _bill(m: DinoMesh, h: Vector3, narrow: bool) -> void:
	var spread := 0.71 if narrow else 1.18 if m.genus in ["Edmontosaurus", "Aquilarhinus", "Shantungosaurus"] else 1.0
	m.loft([
		[h + Vector3(0, 0.017, -0.13), 0.042, 0.047, 3],
		[h + Vector3(0, 0.0, -0.068), 0.095, 0.108, 3],
		[h, 0.118, 0.123, 3],
		[h + Vector3(0, -0.015, 0.076), 0.099, 0.113, 3],
		[h + Vector3(0, -0.038, 0.155), 0.071, 0.077, 3],
		[h + Vector3(0, -0.078, 0.224), 0.061, 0.055, 3],
		[h + Vector3(0, -0.095, 0.27), 0.05, 0.018, 3],
	], 0, 20, 4)
	m.loft([
		[h + Vector3(0, -0.076, 0.191), 0.044, 0.048, 3],
		[h + Vector3(0, -0.094, 0.248), 0.076 * spread, 0.047, 3],
		[h + Vector3(0, -0.11, 0.289), 0.091 * spread, 0.036, 3],
		[h + Vector3(0, -0.124, 0.324), 0.060 * spread, 0.025, 3],
		[h + Vector3(0, -0.128, 0.336), 0.017 * spread, 0.012, 3],
	], 2, 20)
	for s: float in [-1.0, 1.0]:
		var eye := h + Vector3(0.11 * s, 0.033, 0.023)
		m.egg(eye + Vector3(-s * 0.012, 0.0, -0.012), Vector3(0.019, 0.036, 0.073), 3, 5, Vector3(0.14, 0.0, 0.0))
		m.eye(eye, 0.019, 3, s)
		m.egg(eye + Vector3(-0.01 * s, 0.027, 0.0), Vector3(0.014, 0.011, 0.052), 3, 6, Vector3(0.15, 0.0, 0.0))
		m.egg(h + Vector3(s * 0.064, -0.026, 0.178), Vector3(0.01, 0.026, 0.049), 3, 5, Vector3(0.54, -s * 0.10, 0))
		m.egg(h + Vector3(s * 0.069, -0.041, 0.2), Vector3(0.007, 0.01, 0.018), 3, 9, Vector3(0.54, 0, 0))
		m.loft([
			[h + Vector3(s * 0.103, -0.074, 0.012), 0.002, 0.002, 3],
			[h + Vector3(s * 0.084, -0.085, 0.076), 0.005, 0.004, 3],
			[h + Vector3(s * 0.047, -0.096, 0.161), 0.005, 0.005, 3],
			[h + Vector3(s * 0.073 * spread, -0.107, 0.249), 0.005, 0.005, 3],
			[h + Vector3(s * 0.086 * spread, -0.121, 0.29), 0.005, 0.005, 3],
			[h + Vector3(s * 0.063 * spread, -0.13, 0.321), 0.003, 0.003, 3],
		], 9, 6, 2)

static func _crest(m: DinoMesh, h: Vector3) -> void:
	var species: String = Species.of(m.kind).name
	match m.genus:
		"Parasaurolophus":
			var short := species.ends_with("cyrtocristatus")
			var tip := Vector3(0, 0.115, -0.302) if short else Vector3(0, 0.267, -0.515)
			if species.ends_with("tubicen"): tip += Vector3(0, 0.018, -0.044)
			var arch := Vector3(0, 0.209, -0.202) if short else Vector3(0, 0.266, -0.337)
			m.loft([
				[h + Vector3(0, 0.015, 0.151), 0.026, 0.014, 3],
				[h + Vector3(0, 0.088, 0.061), 0.063, 0.052, 3],
				[h + Vector3(0, 0.161, -0.041), 0.057, 0.065, 3],
				[h + Vector3(0, 0.2, -0.133), 0.045, 0.053, 3],
				[h + arch, 0.038, 0.041, 3],
				[h + tip.lerp(arch, 0.14), 0.032, 0.038, 3],
				[h + tip, 0.009, 0.011, 3],
			], 4, 18, 5)
			for s: float in [-1.0, 1.0]:
				m.loft([
					[h + Vector3(s * 0.047, 0.106, 0.018), 0.006, 0.009, 3],
					[h + Vector3(s * 0.052, 0.161, -0.038), 0.009, 0.011, 3],
					[h + Vector3(s * 0.043, 0.198, -0.133), 0.008, 0.009, 3],
					[h + arch + Vector3(s * 0.037, 0, 0), 0.005, 0.007, 3],
					[h + tip.lerp(arch, 0.13) + Vector3(s * 0.03, 0, 0), 0.002, 0.003, 3],
				], 10, 8)
		"Lambeosaurus", "Tsintaosaurus", "Magnapaulia", "Velafrons":
			var tall := species.ends_with("magnicristatus") or m.genus == "Tsintaosaurus"
			var z := -0.062 if tall else 0.028
			m.loft([
				[h + Vector3(0, 0.045, 0.034), 0.068, 0.092, 3],
				[h + Vector3(0, 0.125, 0.012), 0.061, 0.09, 3],
				[h + Vector3(0, 0.214, z), 0.047, 0.131 if tall else 0.102, 3],
				[h + Vector3(0, 0.305 if tall else 0.26, z), 0.024, 0.076, 3],
				[h + Vector3(0, 0.317 if tall else 0.273, z), 0.006, 0.014, 3],
			], 4)
			if m.genus == "Lambeosaurus":
				m.spike(h + Vector3(0, 0.122, -0.018), h + Vector3(0, 0.095, -0.213), 0.037, 3, 4, Vector3(0, 0.018, 0))
		"Saurolophus", "Augustynolophus":
			m.spike(h + Vector3(0, 0.078, 0.034), h + Vector3(0, 0.239, -0.215), 0.067, 3, 4)
		"Olorotitan", "Tlatolophus":
			var broad := m.genus == "Olorotitan"
			m.loft([
				[h + Vector3(0, 0.041, 0.123), 0.029, 0.018, 3],
				[h + Vector3(0, 0.105, 0.047), 0.055, 0.049, 3],
				[h + Vector3(0, 0.148, -0.052), 0.057, 0.081, 3],
				[h + Vector3(0, 0.174, -0.142), 0.044, 0.109 if broad else 0.069, 3],
				[h + Vector3(0, 0.176, -0.219), 0.026, 0.098 if broad else 0.072, 3],
				[h + Vector3(0, 0.166, -0.266), 0.008, 0.026, 3],
			], 4, 16, 4)
		"Prosaurolophus", "Brachylophosaurus", "Maiasaura", "Probrachylophosaurus":
			var blade := m.genus in ["Brachylophosaurus", "Probrachylophosaurus"]
			m.egg(h + Vector3(0, 0.109, -0.076 if blade else -0.012), Vector3(0.061, 0.033, 0.13 if blade else 0.076), 3, 4, Vector3(0.29, 0, 0), 16)
		"Altirhinus", "Muttaburrasaurus", "Gryposaurus", "Kritosaurus", "Rhinorex", "Aquilarhinus":
			m.egg(h + Vector3(0, 0.045, 0.156), Vector3(0.054, 0.063, 0.093), 3, 0, Vector3(0.34, 0, 0), 16)
		"Edmontosaurus":
			if species.ends_with("regalis"):
				m.egg(h + Vector3(0, 0.119, -0.028), Vector3(0.041, 0.063, 0.087), 3, 4, Vector3(-0.16, 0, 0), 18)
		_:
			if m.clade != "lambeosaur": return
			var height := 0.151 if m.genus in ["Corythosaurus", "Hypacrosaurus"] else 0.103
			m.egg(h + Vector3(0, 0.116, -0.013), Vector3(0.058, height, 0.136), 3, 4, Vector3(0.35, 0, 0), 24)
			for s: float in [-1.0, 1.0]:
				m.egg(h + Vector3(s * 0.054, 0.145, -0.017), Vector3(0.008, height * 0.39, 0.039), 3, 10, Vector3(0.36, 0, 0))

static func _ridge(m: DinoMesh) -> void:
	var sail := m.genus == "Ouranosaurus"
	var spiny: bool = Species.of(m.kind).name == "Edmontosaurus annectens"
	if not sail and not spiny and m.genus not in ["Hypacrosaurus", "Barsboldia", "Morelladon"]: return
	var high := 0.34 if sail else 0.135 if spiny else 0.175
	m.loft([
		[Vector3(0, 0.692, -1.16), 0.009, 0.016, 5],
		[Vector3(0, 0.788, -0.922), 0.028, high * 0.43, 4],
		[Vector3(0, 0.911, -0.565), 0.05, high * 0.74, [4, 0, 0.36]],
		[Vector3(0, 1.003, -0.276), 0.064, high * 0.73, 0],
		[Vector3(0, 1.014, 0.013), 0.047, high, 0],
		[Vector3(0, 0.958, 0.305), 0.035, high * 0.82, 0],
		[Vector3(0, 0.939, 0.525), 0.026, high * 0.41, [0, 1, 0.41]],
		[Vector3(0, 1.019, 0.665), 0.016, 0.068 if spiny else 0.016, 1],
	], 4 if sail else 0)
	if not spiny: return
	for i in 24:
		var t := i / 23.0
		var p := Vector3(0, 1.057 - t * (0.274 + t * 0.201), -0.288 - 1.165 * t)
		var bone: Variant = 0 if i < 3 else 4 if i < 15 else 5
		m.spike(p, p + Vector3(0, 0.084, -0.07) * (1.0 - t * 0.56), 0.024 * (1.0 - t * 0.39), bone, 6)

static func _runner(m: DinoMesh) -> void:
	var dome := m.clade == "pachycephalosaur"
	var heavy := dome or m.genus in ["Thescelosaurus", "Oryctodromeus", "Fona", "Parksosaurus"]
	var burden := 1.09 if heavy else 0.91
	var n := m.j[1]
	var h := m.j[2]
	m.proportions = Vector3(1.0 if heavy else lerpf(0.81, 0.97, smoothstep(1.0, 4.0, m.length_m)), 0.74 if heavy else 0.81, 1.0)
	var tail := 0.42 if dome else 0.56
	m.loft([
		[m.j[4] + Vector3(0, -0.099, -tail), 0.003, 0.005, 6],
		[m.j[4] + Vector3(0, -0.055, -tail * 0.48), 0.022, 0.035, 6],
		[m.j[4], 0.04, 0.062, 6],
		[m.j[3], 0.075, 0.104, [6, 5, 0.49]],
		[Vector3(0, 0.831, -0.396), 0.112, 0.151, 5],
		[Vector3(0, 0.803, -0.227), 0.152, 0.201, [5, 0, 0.82]],
		[Vector3(0, 0.761, -0.062), 0.187, 0.254 * burden, 0],
		[Vector3(0, 0.761, 0.105), 0.196, 0.243 * burden, 0],
		[Vector3(0, 0.801, 0.24), 0.164, 0.206, 0],
		[m.start(1), 0.125, 0.146, [0, 1, 0.24]],
		[m.start(1).lerp(n, 0.53), 0.094, 0.114, 1],
		[n, 0.079, 0.094, [1, 2, 0.42]],
		[n.lerp(m.end(2), 0.47), 0.073, 0.084, 2],
		[m.end(2), 0.069, 0.065, [2, 3, 0.55]],
		[h, 0.021, 0.03, 3],
	], 0, 22, 4)
	for side in 2:
		_hind_leg(m, side, burden)
		_arm(m, -1.0 if side == 0 else 1.0, heavy)
	_runner_head(m, h, dome)

static func _hind_leg(m: DinoMesh, side: int, build: float) -> void:
	var i := 7 + side * 4
	var hip := m.start(i)
	var knee := m.end(i) - Vector3(0, 0.025, 0.062)
	var ankle := m.end(i + 1)
	var foot := m.start(i + 3)
	var s := -1.0 if side == 0 else 1.0
	m.loft([
		[hip + Vector3(-s * 0.045, 0.191, -0.028), 0.018, 0.025, 0],
		[hip + Vector3(-s * 0.015, 0.105, -0.033), 0.101, 0.13, [0, i, 0.26]],
		[hip + Vector3(s * 0.027, 0, -0.015), 0.117 * build, 0.163, [0, i, 0.66]],
		[hip.lerp(knee, 0.55) + Vector3(s * 0.037, 0, -0.014), 0.103 * build, 0.14, i],
		[knee + Vector3(s * 0.032, 0, 0), 0.069, 0.085, [i, i + 1, 0.46]],
		[knee.lerp(ankle, 0.35) + Vector3(s * 0.022, 0, 0), 0.073 * build, 0.097, i + 1],
		[knee.lerp(ankle, 0.78), 0.043, 0.06, i + 1],
		[ankle, 0.04, 0.045, [i + 1, i + 2, 0.5]],
		[ankle.lerp(foot, 0.56), 0.031, 0.038, i + 2],
		[foot, 0.052, 0.035, [i + 2, i + 3, 0.78]],
		[foot + Vector3(0, -0.008, 0.04), 0.047, 0.025, i + 3],
	], 0, 16, 4)
	m.egg(foot + Vector3(0, 0.0, 0.027), Vector3(0.062, 0.035, 0.066), i + 3)
	for d in range(-1, 2):
		var toe := foot + Vector3(d * 0.068, -0.015, 0.16 - 0.042 * absi(d))
		m.loft([
			[foot + Vector3(d * 0.022, 0, 0.013), 0.024, 0.031, i + 3],
			[foot.lerp(toe, 0.56), 0.023, 0.026, i + 3],
			[foot.lerp(toe, 0.78), 0.018, 0.021, i + 3],
			[toe, 0.019, 0.018, i + 3],
		], 0, 10, 2)
		m.spike(toe, toe + Vector3(0.014 * d, -0.017, 0.038), 0.018, i + 3, 2, Vector3(0.0, 0.005, 0.0))

static func _arm(m: DinoMesh, s: float, heavy: bool) -> void:
	var elbow := Vector3(0.177 * s, 0.584, 0.271)
	var hand := Vector3(0.143 * s, 0.488, 0.431)
	var size := 1.14 if heavy else 0.88
	m.loft([
		[Vector3(0.086 * s, 0.968, 0.156), 0.018, 0.032, 0],
		[Vector3(0.122 * s, 0.841, 0.289), 0.061, 0.093, 0],
		[Vector3(0.157 * s, 0.744, 0.315), 0.058 * size, 0.075, 0],
		[elbow, 0.04 * size, 0.043, 0],
		[elbow.lerp(hand, 0.38), 0.035 * size, 0.044, 0],
		[hand, 0.024 * size, 0.031, 0],
		[hand + Vector3(-s * 0.012, -0.037, 0.051), 0.021, 0.034, 0],
	], 0, 14)
	for d in range(-2, 3):
		var a := hand + Vector3(-s * 0.012, -0.034 + d * 0.01, 0.047 + d * 0.011)
		var b := a + Vector3(-s * 0.02, -0.068 + absi(d) * 0.015, 0.022 + d * 0.006)
		m.loft([[a, 0.014, 0.013, 0], [a.lerp(b, 0.52) + Vector3(0, 0, 0.006), 0.012, 0.011, 0], [b, 0.009, 0.009, 0]], 0, 8, 2)
		m.spike(b, b + Vector3(-s * 0.014, -0.017, -0.003), 0.01, 0, 2)

static func _runner_head(m: DinoMesh, h: Vector3, dome: bool) -> void:
	var snout := 0.255 if m.genus == "Thescelosaurus" else 0.193 if dome else 0.215
	m.loft([
		[h + Vector3(0, 0.0, -0.124), 0.036, 0.044, 3],
		[h + Vector3(0, 0.002, -0.058), 0.087, 0.105, 3],
		[h + Vector3(0, 0.014, 0.012), 0.103, 0.106, 3],
		[h + Vector3(0, 0.025, 0.073), 0.089, 0.073, 3],
		[h + Vector3(0, 0.011, snout * 0.67), 0.058, 0.054, 3],
		[h + Vector3(0, -0.012, snout * 0.95), 0.041, 0.032, 3],
		[h + Vector3(0, -0.026, snout), 0.024, 0.015, 3],
	], 0, 20, 4)
	m.loft([
		[h + Vector3(0, -0.012, snout - 0.043), 0.037, 0.027, 3],
		[h + Vector3(0, -0.018, snout - 0.009), 0.049, 0.034, 3],
		[h + Vector3(0, -0.036, snout + 0.022), 0.037, 0.021, 3],
		[h + Vector3(0, -0.061, snout + 0.031), 0.009, 0.005, 3],
	], 2, 14)
	# Model the jaw closed, then rotate it to the skeleton's open bind pose.
	var hinge := m.start(4)
	var rotation: Basis = m.bones[4][3]
	var lower := [
		[h + Vector3(0, -0.049, -0.049), 0.049, 0.038, 4],
		[h + Vector3(0, -0.061, 0.036), 0.082, 0.049, 4],
		[h + Vector3(0, -0.067, snout * 0.61), 0.055, 0.029, 4],
		[h + Vector3(0, -0.067, snout * 0.9), 0.041, 0.025, 4],
		[h + Vector3(0, -0.057, snout + 0.013), 0.019, 0.014, 4],
	]
	for row: Array in lower: row[0] = hinge + rotation * (row[0] - hinge)
	m.loft(lower, 1, 16)
	for s: float in [-1.0, 1.0]:
		var eye := h + Vector3(s * 0.096, 0.034, 0.033)
		m.egg(eye + Vector3(-s * 0.01, 0, -0.022), Vector3(0.019, 0.027, 0.068), 3, 5, Vector3(0.16, 0.0, 0.0))
		m.eye(eye, 0.026 if m.genus in ["Leaellynasaura", "Qantassaurus"] else 0.022, 3, s)
		m.egg(eye + Vector3(-s * 0.013, 0.03, 0), Vector3(0.02, 0.012, 0.047), 3, 6, Vector3(0.14, -s * 0.09, 0))
		m.egg(h + Vector3(s * 0.051, 0.008, snout * 0.73), Vector3(0.007, 0.009, 0.015), 3, 9, Vector3(0.31, -s * 0.17, 0))
	if not dome: return
	var flat := m.genus in ["Homalocephale", "Goyocephale", "Wannanosaurus"]
	var high := 0.045 if flat else 0.137 if m.genus in ["Tylocephale", "Acrotholus", "Pachycephalosaurus"] else 0.104
	m.egg(h + Vector3(0, 0.089, -0.009), Vector3(0.108, high, 0.142), 3, 6, Vector3(0.098, 0, 0), 24)
	for i in range(-5, 6):
		var out := Vector3(sin(i * 0.25), 0.0, -cos(i * 0.25))
		var root := h + Vector3(0, 0.084, -0.027) + out * 0.101
		var length := 0.046 if absi(i) < 4 else 0.023
		m.egg(root, Vector3(0.023, 0.021, 0.023), 3, 6, Vector3.ZERO, 8)
		m.spike(root, root + (out + Vector3.UP * 0.45) * length, 0.018, 3, 3)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var p := h + Vector3(s * 0.047, 0.068 - i * 0.012, 0.11 + 0.022 * i)
			m.spike(p, p + Vector3(s * 0.012, 0.028, 0.004), 0.013, 3, 6)
