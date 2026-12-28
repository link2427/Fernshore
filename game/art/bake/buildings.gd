extends RefCounted
## Everything that can be built, as sculptures. made.gd takes the photos. Metres; the ground is y = 0.

const K = preload("res://art/bake/sculpt_kit.gd")
const TALL := 1.9      # walls
const DARKNESS := Color(0.012, 0.010, 0.009)

func V(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)

func list() -> Array:
	var l := []
	for t in 2:
		for w: String in ["wall", "stone_wall", "window", "palisade", "spikes", "bridge", "bed", "leanto"]: l.append(["%s_%d" % [w, t], w, t])
		for w: String in ["door", "gate"]:
			l.append(["%s_%d" % [w, t], w, t, false])
			l.append(["%s_%d_open" % [w, t], w, t, true])
	for w: String in ["floor", "firepit", "hearth", "oven", "smokehouse", "chest", "table", "torch_stand", "well", "beehive", "sledge", "workbench", "knapping_stone", "loom", "kiln", "forge", "anvil", "herb_table", "shipyard", "watchtower", "fish_trap", "nest_box", "site", "pile", "cellar", "jars"]: l.append([w, w])
	for w: String in ["drying_rack", "tanning_rack"]:
		l.append([w, w, false])
		l.append([w + "_full", w, true])
	for w: String in ["snare", "pit_trap", "deadfall"]:
		l.append([w, w, false])
		l.append([w + "_sprung", w, true])
	for w: String in ["top", "mid", "low", "one"]: l.append(["roof_" + w, "roof", w])
	l.append(["plot", "plot", false])
	l.append(["plot_wet", "plot", true])
	for c: String in ["grain", "beans", "squash", "tuber", "flax", "herb"]:
		for n in range(1, 4): l.append(["crop_%s%d" % [c, n], "crop", c, n])
	return l

func way(s: K, turn: int) -> void: s.at = Transform3D(Basis(Vector3.UP, PI / 2 * turn), Vector3.ZERO)

# ---- walls: two metres long, along x
func logs(s: K, from: float, to: float, low: float, high: float) -> void:
	var y := low + 0.11
	while y < high - 0.05:
		s.tube(V(from, y, 0), V(to, y, 0), 0.115, 0.11, s.vary(K.BARKY.lightened(0.04), 0.22), K.BARK)
		y += 0.205
func posts(s: K) -> void:
	for x: float in [-1, 1]: s.tube(V(x, 0, 0), V(x, TALL + 0.05, 0), 0.13, 0.12, K.BARKY.darkened(0.15), K.BARK)
func wall(s: K, t: int) -> void:
	way(s, t)
	logs(s, -1, 1, 0, TALL)
	posts(s)
func stone_wall(s: K, t: int) -> void:
	way(s, t)
	s.box(V(0, TALL * 0.5, 0), V(1.0, TALL * 0.5, 0.13), K.STONE.darkened(0.55), K.ROCK)
	for y in 6:
		for x in 5:
			var p := V(-0.8 + x * 0.4 + (0.2 if y % 2 else 0.0), 0.16 + y * 0.31, 0)
			if p.x < 1.0: s.box(p + V(s.rnd() * 0.02, s.rnd() * 0.02, 0), V(0.185, 0.145, 0.19 + s.rnd() * 0.02), s.vary(K.STONE, 0.28), K.ROCK, s.rnd() * 0.08, 0, s.rnd() * 0.07, 0.07)
func window(s: K, t: int) -> void:
	way(s, t)
	logs(s, -1, 1, 0, 0.85)
	logs(s, -1, -0.42, 0.85, 1.5)
	logs(s, 0.42, 1, 0.85, 1.5)
	logs(s, -1, 1, 1.46, TALL)
	posts(s)
	for x: float in [-0.44, 0.44]: s.box(V(x, 1.18, 0), V(0.045, 0.34, 0.15), K.PALE)
	s.box(V(0, 0.86, 0.03), V(0.5, 0.04, 0.19), K.PALE)
	s.box(V(0, 1.18, 0), V(0.42, 0.32, 0.015), Color(0.05, 0.055, 0.06), K.PLAIN)
	s.box(V(0, 1.18, 0), V(0.02, 0.32, 0.03), K.PALE)
func door(s: K, t: int, open: bool) -> void:
	way(s, t)
	posts(s)
	for x: float in [-1, 1]: logs(s, minf(x, x * 0.52), maxf(x, x * 0.52), 0, TALL)
	logs(s, -1, 1, 1.66, TALL)
	for x: float in [-0.5, 0.5]: s.box(V(x, 0.85, 0), V(0.05, 0.85, 0.15), K.PALE)
	if open:
		s.box(V(0, 0.02, 0), V(0.46, 0.02, 0.2), K.DARK)
		for i in 5: s.box(V(-0.47, 0.82, 0.12 + i * 0.17), V(0.03, 0.78, 0.08), s.vary(K.PALE.darkened(0.2)), K.WOOD)
	else:
		for i in 5: s.box(V(-0.36 + i * 0.18, 0.82, 0.02), V(0.085, 0.80, 0.035), s.vary(K.PALE.darkened(0.2)), K.WOOD)
		for y: float in [0.4, 1.2]: s.box(V(0, y, 0.07), V(0.42, 0.06, 0.02), K.BARKY, K.WOOD)
		s.ring(V(0.3, 0.85, 0.09), V(0, 0, 1), 0.05, 0.016, K.CORD, K.ROPE)
func stakes(s: K, from: float, to: float, z := 0.0) -> void:
	var x := from
	while x <= to + 0.01:
		var h := 1.95 + s.rnd() * 0.12
		s.rod(V(x, 0, z), V(x + s.rnd() * 0.015, h, z), 0.11, 0.105, s.vary(K.BARKY.lightened(0.05), 0.25), K.BARK)
		s.rod(V(x, h, z), V(x, h + 0.28, z), 0.105, 0.012, K.PALE, K.WOOD)
		x += 0.2
func palisade(s: K, t: int) -> void:
	way(s, t)
	stakes(s, -1.0, 0.99)
	for y: float in [0.6, 1.45]: s.rod(V(-1, y, -0.11), V(1, y, -0.11), 0.05, 0.05, K.BARKY, K.BARK)
	for i in 6: s.ring(V(-0.9 + i * 0.36, 1.45, 0), V(0, 1, 0.2), 0.125, 0.018, K.CORD, K.ROPE)
func gate(s: K, t: int, open: bool) -> void:
	way(s, t)
	for x: float in [-0.95, 0.95]:
		s.tube(V(x, 0, 0), V(x, 2.5, 0), 0.16, 0.14, K.BARKY, K.BARK)
	s.rod(V(-1.1, 2.4, 0), V(1.1, 2.4, 0), 0.10, 0.10, K.BARKY, K.BARK)
	for x: float in [-1, 1]:
		s.at = Transform3D(Basis(Vector3.UP, PI / 2 * t), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, (1.35 if open else 0.0) * x), V(x * 0.8, 0, 0))
		for i in 4: s.box(V(-x * (0.1 + i * 0.19), 0.95, 0), V(0.085, 0.92, 0.04), s.vary(K.PALE.darkened(0.25)), K.WOOD)
		for y: float in [0.45, 1.45]: s.box(V(-x * 0.38, y, 0.06), V(0.38, 0.06, 0.025), K.BARKY, K.WOOD)
func roof(s: K, w: String) -> void:      # hangs from the near edge of the cell, two metres back
	s.box(V(0, TALL + 0.10, -1.0), V(1.02, 0.09, 1.02), K.THATCH.darkened(0.35), K.PLAIN)
	for r in 6:
		var z := -1.86 + r * 0.34
		for i in 11:
			var x := -0.95 + i * 0.19
			s.rod(V(x + s.rnd() * 0.03, TALL + 0.25 - r * 0.004, z - 0.20), V(x + s.rnd() * 0.05, TALL + 0.17, z + 0.24), 0.10, 0.055, s.vary(K.THATCH, 0.24), K.STRAW)
	if w in ["top", "one"]:
		s.rod(V(-1.02, TALL + 0.30, -1.95), V(1.02, TALL + 0.30, -1.95), 0.17, 0.17, K.THATCH.darkened(0.2), K.STRAW)
		for i in 5: s.ring(V(-0.8 + i * 0.4, TALL + 0.30, -1.95), V(1, 0, 0), 0.18, 0.025, K.CORD, K.ROPE)
	if w in ["low", "one"]:
		for i in 17: s.rod(V(-0.98 + i * 0.122, TALL + 0.18, 0.02), V(-0.98 + i * 0.122 + s.rnd() * 0.03, TALL - 0.20 + s.rnd() * 0.06, 0.20), 0.08, 0.025, s.vary(K.THATCH, 0.24), K.STRAW)
func floor(s: K) -> void:
	for i in 8: s.box(V(0, 0.015, -0.88 + i * 0.252), V(1.0, 0.03, 0.118), s.vary(K.PALE.darkened(0.22), 0.16), K.WOOD, 0, 0, 0, 0.012)

# ---- homes and camp
func leanto(s: K, t: int) -> void:
	s.at = Transform3D(Basis(Vector3.UP, [0.0, PI * 0.5][t]), Vector3.ZERO)
	for x: float in [-1.15, 1.15]:
		s.rod(V(x, 0, 0.75), V(x, 1.55, 0.72), 0.065, 0.055, K.BARKY, K.BARK)
		s.rod(V(x, 1.5, 0.78), V(x, 0.05, -1.05), 0.055, 0.05, K.BARKY, K.BARK)
	s.rod(V(-1.35, 1.5, 0.75), V(1.35, 1.5, 0.75), 0.06, 0.055, K.BARKY, K.BARK)
	for r in 6:
		for i in 13:
			var k := r / 6.0
			var p := V(-1.2 + i * 0.2 + s.rnd() * 0.03, 0.14 + k * 1.38, -1.0 + k * 1.72)
			s.rod(p + V(0, 0.30, 0.34), p + V(s.rnd() * 0.05, 0.02, -0.06), 0.045, 0.115, s.vary(K.THATCH if (i + r) % 4 else Color(0.27, 0.26, 0.10), 0.25), K.STRAW)
	s.egg(V(0, 0.03, 0.15), V(0.95, 0.09, 0.55), Color(0.25, 0.22, 0.09), K.STRAW)
func stones(s: K, r: float, n: int, size: float) -> void:
	for i in n:
		var a := i * TAU / n
		s.egg(V(cos(a) * r, size * 0.6, sin(a) * r), V(size * 1.2, size, size) * (0.9 + s.rnd() * 0.15), s.vary(K.STONE, 0.25), K.ROCK, 0, -a + PI / 2)
func embers(s: K, r: float, y := 0.0) -> void:
	s.egg(V(0, y, 0), V(r, 0.07, r), Color(0.03, 0.027, 0.025), K.EARTH)
	for i in 5:
		var a := i * TAU / 5 + 0.3
		s.rod(V(cos(a) * r * 0.85, y + 0.06, sin(a) * r * 0.85), V(-cos(a) * r * 0.1, y + 0.26, -sin(a) * r * 0.1), 0.055, 0.045, Color(0.07, 0.045, 0.03), K.BARK)
func firepit(s: K) -> void:
	s.egg(V(0, 0, 0), V(0.72, 0.05, 0.72), K.SOIL, K.EARTH)
	stones(s, 0.62, 12, 0.15)
	embers(s, 0.44)
	for x: float in [-1, 1]:
		s.rod(V(x * 0.80, 0, 0), V(x * 0.76, 0.98, 0), 0.04, 0.035, K.BARKY, K.BARK)
		s.rod(V(x * 0.76, 0.96, 0), V(x * 0.84, 1.12, 0.05), 0.03, 0.02, K.BARKY, K.BARK)
	s.rod(V(-0.92, 1.0, 0), V(0.92, 1.0, 0), 0.03, 0.03, K.PALE)
func masonry(s: K, p: Vector3, half: Vector3, col: Color, n := 0.0) -> void:      # a block of stones laid in rows
	s.box(p, half * 0.96, col.darkened(0.55), K.ROCK)
	var rows := int(half.y / 0.13)
	for y in rows:
		var many := int(half.x / 0.17)
		for x in many:
			for z: float in ([half.z] if n == 0.0 else [half.z, -half.z]):
				s.box(p + V(-half.x + (x + 0.5 + 0.25 * (y % 2)) * half.x * 2.0 / (many + 0.25), -half.y + (y + 0.5) * half.y * 2.0 / rows, z * 0.9), V(half.x / many * 0.88, half.y / rows * 0.88, half.z * 0.16), s.vary(col, 0.28), K.ROCK, 0, 0, s.rnd() * 0.05, 0.05)
func hearth(s: K) -> void:
	masonry(s, V(0, 0.55, -0.05), V(0.75, 0.55, 0.42), K.STONE)
	masonry(s, V(0, 1.72, -0.2), V(0.38, 0.65, 0.27), K.STONE)
	s.box(V(0, 0.42, 0.3), V(0.42, 0.38, 0.45), DARKNESS, K.PLAIN).cut()
	s.box(V(0, 2.4, -0.2), V(0.22, 0.2, 0.15), DARKNESS, K.PLAIN).cut()
	s.box(V(0, 1.12, 0.05), V(0.85, 0.06, 0.52), K.STONE.lightened(0.05), K.ROCK, 0, 0, 0, 0.03)
	s.box(V(0, 0.03, 0.55), V(0.7, 0.05, 0.3), K.STONE.darkened(0.2), K.ROCK, 0, 0, 0, 0.03)
	s.at = Transform3D(Basis(), V(0, 0.05, 0.28))
	embers(s, 0.3)
func dome(s: K, r: float, h: float, col: Color, pat: int) -> void:
	s.egg(V(0, 0, 0), V(r, h, r), col, pat)
	s.box(V(0, -1, 0), V(3, 1, 3), col, K.PLAIN).cut()
func oven(s: K) -> void:
	stones(s, 0.72, 13, 0.14)
	dome(s, 0.74, 0.88, K.WETCLAY.lightened(0.10), K.SOFT)
	s.egg(V(0, 0.22, 0.75), V(0.27, 0.32, 0.45), DARKNESS, K.PLAIN).cut()
	s.ring(V(0, 0.2, 0.62), V(0, 0.35, 1), 0.31, 0.06, K.WETCLAY.lightened(0.03), K.SOFT)
	s.tube(V(0, 0.8, -0.1), V(0, 0.98, -0.1), 0.13, 0.11, K.WETCLAY, K.SOFT)
	s.tube(V(0, 0.85, -0.1), V(0, 1.2, -0.1), 0.07, 0.07, DARKNESS, K.PLAIN).cut()
	s.box(V(0.62, 0.35, 0.45), V(0.14, 0.02, 0.10), K.PALE, K.WOOD, 0.3)
	s.rod(V(0.95, 0.05, 0.75), V(0.62, 0.36, 0.45), 0.025, 0.025, K.PALE)
func kiln(s: K) -> void:
	stones(s, 0.62, 11, 0.13)
	s.tube(V(0, 0, 0), V(0, 1.45, 0), 0.66, 0.42, K.FIRED.darkened(0.15), K.EARTH)
	for y in 4: s.ring(V(0, 0.3 + y * 0.32, 0), V(0, 1, 0), 0.62 - y * 0.055, 0.045, K.FIRED.darkened(0.28), K.EARTH)
	s.ring(V(0, 1.45, 0), V(0, 1, 0), 0.40, 0.08, K.FIRED.darkened(0.45), K.EARTH)
	s.tube(V(0, 1.0, 0), V(0, 1.7, 0), 0.32, 0.32, DARKNESS, K.PLAIN).cut()
	s.egg(V(0, 0.2, 0.66), V(0.22, 0.28, 0.35), DARKNESS, K.PLAIN).cut()
	s.egg(V(0, 0.08, 0.60), V(0.2, 0.05, 0.12), Color(0.8, 0.15, 0.01), K.EARTH).glow(0.35)
	for i in 3: s.rod(V(0.68 + i * 0.05, 0.07 + (i % 2) * 0.12, 0.2), V(0.95 + i * 0.05, 0.07 + (i % 2) * 0.12, 0.75), 0.06, 0.055, K.BARKY, K.BARK)
func forge(s: K) -> void:
	masonry(s, V(0, 0.42, 0), V(0.85, 0.42, 0.55), K.STONE)
	s.box(V(0, 0.86, 0), V(0.90, 0.06, 0.60), K.STONE.lightened(0.03), K.ROCK, 0, 0, 0, 0.03)
	s.egg(V(0.12, 0.94, 0.05), V(0.45, 0.13, 0.36), DARKNESS, K.PLAIN).cut()
	for i in 16: s.egg(V(0.12 + cos(i * 2.4) * i * 0.022, 0.85, 0.05 + sin(i * 2.4) * i * 0.017), V(0.07, 0.055, 0.06), Color(0.85, 0.16, 0.01) if i % 3 else Color(0.03, 0.03, 0.03), K.ROCK, 0, i).glow(0.6 if i % 3 else 0.0)
	masonry(s, V(-0.1, 1.45, -0.45), V(0.5, 0.55, 0.16), K.STONE.darkened(0.15))
	s.at = Transform3D(Basis(Vector3.UP, 0.25), V(-1.12, 0.6, 0.12))      # bellows
	for y: float in [0.13, -0.13]: s.box(V(0, y, 0), V(0.30, 0.025, 0.22), K.PALE, K.WOOD, 0, 0, y * 0.9, 0.02)
	s.egg(V(-0.03, 0, 0), V(0.27, 0.14, 0.2), K.LEATHER, K.SOFT)
	s.rod(V(0.25, 0, 0), V(0.5, 0.12, 0), 0.05, 0.035, K.IRON, K.METAL)
	s.box(V(0, -0.38, 0), V(0.2, 0.24, 0.16), K.BARKY, K.WOOD)
func anvil(s: K) -> void:
	s.tube(V(0, 0, 0), V(0, 0.52, 0), 0.42, 0.38, K.BARKY, K.BARK)
	s.tube(V(0, 0.50, 0), V(0, 0.525, 0), 0.34, 0.34, K.PALE, K.WOOD)
	s.box(V(0, 0.60, 0), V(0.20, 0.08, 0.14), K.IRON, K.METAL)
	s.box(V(0, 0.78, 0), V(0.32, 0.10, 0.15), K.IRON, K.METAL, 0, 0, 0, 0.02, 0.04)
	s.rod(V(0.28, 0.80, 0), V(0.66, 0.84, 0), 0.10, 0.015, K.IRON, K.METAL, 0.05)
	s.rod(V(-0.5, 0.03, 0.42), V(-0.1, 0.06, 0.52), 0.03, 0.03, K.PALE)
	s.box(V(-0.06, 0.09, 0.53), V(0.09, 0.08, 0.16), K.IRON, K.METAL, -0.25)
func smokehouse(s: K) -> void:
	for z: float in [-0.55, 0.55]:
		for i in 7: s.box(V(-0.6 + i * 0.2, 0.75, z), V(0.095, 0.75, 0.035), s.vary(K.BARKY.lightened(0.04)), K.WOOD)
	for x: float in [-0.68, 0.68]:
		for i in 6: s.box(V(x, 0.75, -0.48 + i * 0.19), V(0.035, 0.75, 0.09), s.vary(K.BARKY.lightened(0.04)), K.WOOD)
	s.box(V(0.05, 0.68, 0.60), V(0.27, 0.6, 0.03), K.PALE.darkened(0.3), K.WOOD)
	for y: float in [0.35, 1.0]: s.box(V(0.05, y, 0.64), V(0.26, 0.045, 0.02), K.BARKY)
	for sd: float in [-1, 1]:
		for r in 4:
			for i in 5: s.rod(V(sd * r * 0.22, 1.95 - r * 0.16, -0.6 + i * 0.3), V(sd * (r * 0.22 + 0.30), 1.70 - r * 0.16, -0.6 + i * 0.3 + s.rnd() * 0.03), 0.10, 0.07, s.vary(K.THATCH.darkened(0.25)), K.STRAW)
	s.rod(V(0, 2.0, -0.72), V(0, 2.0, 0.75), 0.11, 0.11, K.THATCH.darkened(0.35), K.STRAW)
func chest(s: K) -> void:
	for i in 3: s.box(V(0, 0.12 + i * 0.19, 0), V(0.58, 0.09, 0.36), s.vary(K.PALE.darkened(0.25)), K.WOOD, 0, 0, 0, 0.02)
	s.tube(V(-0.6, 0.56, 0), V(0.6, 0.56, 0), 0.36, 0.36, K.PALE.darkened(0.32), K.WOOD)
	for x: float in [-0.42, 0.42]:
		s.box(V(x, 0.28, 0), V(0.05, 0.29, 0.38), K.DARK, K.SOFT)
		s.ring(V(x, 0.56, 0), V(1, 0, 0), 0.345, 0.035, K.DARK, K.SOFT)
	s.box(V(0, 0.55, 0.37), V(0.08, 0.10, 0.03), K.BONE, K.SOFT)
func bed(s: K, t: int) -> void:
	way(s, t)
	for x: float in [-0.95, 0.95]:
		for z: float in [-0.42, 0.42]: s.tube(V(x, 0, z), V(x, 0.5 if x > 0 else 0.62, z), 0.055, 0.05, K.BARKY, K.BARK)
	for z: float in [-0.42, 0.42]: s.rod(V(-0.95, 0.28, z), V(0.95, 0.28, z), 0.05, 0.05, K.BARKY, K.BARK)
	s.box(V(0, 0.34, 0), V(0.92, 0.09, 0.40), K.THATCH, K.STRAW, 0, 0, 0, 0.08)
	s.box(V(0.2, 0.42, 0), V(0.70, 0.07, 0.45), Color(0.24, 0.155, 0.09), K.FUR, 0, 0, 0, 0.06)
	s.egg(V(-0.68, 0.46, 0), V(0.18, 0.10, 0.31), Color(0.50, 0.43, 0.29), K.CLOTH)
func table(s: K) -> void:
	for x: float in [-0.72, 0.72]:
		for z: float in [-0.32, 0.32]: s.rod(V(x, 0, z), V(x * 0.95, 0.72, z), 0.055, 0.05, K.BARKY, K.BARK)
	for i in 4: s.box(V(0, 0.76, -0.33 + i * 0.22), V(0.88, 0.035, 0.105), s.vary(K.PALE), K.WOOD, 0, 0, 0, 0.012)
	s.tube(V(0.35, 0.8, -0.1), V(0.35, 0.90, -0.1), 0.10, 0.14, K.FIRED, K.SOFT)
	s.egg(V(-0.3, 0.82, 0.05), V(0.17, 0.04, 0.14), K.PALE.darkened(0.3), K.WOOD)
	s.box(V(0, 0.26, 0.85), V(0.7, 0.03, 0.14), K.PALE)
	for x: float in [-0.5, 0.5]: s.rod(V(x, 0, 0.85), V(x, 0.25, 0.85), 0.06, 0.055, K.BARKY, K.BARK)
func torch_stand(s: K) -> void:
	for i in 3: s.rod(V(cos(i * TAU / 3 + 0.5) * 0.3, 0, sin(i * TAU / 3 + 0.5) * 0.26), V(0, 0.75, 0), 0.04, 0.035, K.BARKY, K.BARK)
	s.rod(V(0, 0.5, 0), V(0, 1.45, 0), 0.05, 0.05, K.BARKY, K.BARK)
	s.tube(V(0, 1.38, 0), V(0, 1.62, 0), 0.08, 0.16, K.FIRED.darkened(0.3), K.SOFT)
	s.egg(V(0, 1.64, 0), V(0.13, 0.06, 0.13), Color(0.04, 0.03, 0.02), K.EARTH)
	s.rope_round(V(0, 0.76, 0), V(0, 1, 0), 0.065, 4, 0.02)
func well(s: K) -> void:
	for y in 3:
		for i in 11:
			var a := (i + 0.5 * (y % 2)) * TAU / 11
			s.box(V(cos(a) * 0.66, 0.12 + y * 0.22, sin(a) * 0.66), V(0.17, 0.10, 0.12), s.vary(K.STONE, 0.25), K.ROCK, -a + PI / 2, 0, 0, 0.05)
	s.egg(V(0, 0.42, 0), V(0.54, 0.03, 0.54), Color(0.02, 0.055, 0.075), K.GLASS)
	for x: float in [-0.78, 0.78]: s.rod(V(x, 0, 0), V(x, 1.75, 0), 0.065, 0.055, K.BARKY, K.BARK)
	s.rod(V(-0.95, 1.55, 0), V(0.95, 1.55, 0), 0.07, 0.07, K.PALE)
	s.rope_round(V(0, 1.55, 0), V(1, 0, 0), 0.085, 7, 0.025)
	s.rod(V(0, 1.5, 0.07), V(0, 0.98, 0.05), 0.018, 0.018, K.CORD, K.ROPE)
	s.tube(V(0, 0.66, 0.05), V(0, 0.92, 0.05), 0.12, 0.15, K.PALE)
	s.rod(V(0.95, 1.55, 0), V(1.0, 1.25, 0.12), 0.03, 0.03, K.BARKY)
func cellar(s: K) -> void:
	s.egg(V(0, 0, -0.15), V(1.25, 0.85, 1.05), Color(0.14, 0.17, 0.06), K.EARTH)
	s.box(V(0, -1, 0), V(3, 1, 3), K.SOIL, K.PLAIN).cut()
	s.box(V(0, 0.38, 0.85), V(0.36, 0.42, 0.5), DARKNESS, K.PLAIN).cut()
	for x: float in [-0.42, 0.42]: s.rod(V(x, 0, 0.72), V(x, 0.85, 0.55), 0.08, 0.075, K.BARKY, K.BARK)
	s.rod(V(-0.58, 0.88, 0.58), V(0.58, 0.88, 0.58), 0.09, 0.09, K.BARKY, K.BARK)
	for i in 4: s.box(V(-0.27 + i * 0.18, 0.38, 0.62), V(0.085, 0.4, 0.03), s.vary(K.PALE.darkened(0.3)), K.WOOD, 0, -0.2)
	for i in 8: s.egg(V(-0.9 + i * 0.26, 0.06, 0.85 + 0.06 * (i % 2)) + V(0.25 if i > 3 else -0.1, 0, 0), V(0.12, 0.09, 0.10), s.vary(K.STONE), K.ROCK)
	for i in 14: s.blade(V(s.rnd() * 0.9, 0.62 + s.rnd() * 0.05, -0.2 + s.rnd() * 0.5), V(s.rnd() * 0.9, 0.95, s.rnd() * 0.5), 0.04, 0.01, Color(0.22, 0.27, 0.08))
func beehive(s: K) -> void:
	s.box(V(0, 0.42, 0), V(0.42, 0.035, 0.34), K.PALE)
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.24, 0.24]: s.rod(V(x, 0, z), V(x, 0.42, z), 0.04, 0.035, K.BARKY, K.BARK)
	for i in 8: s.ring(V(0, 0.51 + i * 0.095, 0), V(0, 1, 0), 0.31 * sqrt(maxf(0.02, 1.0 - pow(i / 7.6, 2.4))), 0.062, s.vary(K.THATCH, 0.12), K.ROPE)
	s.egg(V(0, 0.52, 0), V(0.31, 0.72, 0.31), K.THATCH.darkened(0.3), K.STRAW)
	s.egg(V(0, 0.56, 0.36), V(0.075, 0.055, 0.12), DARKNESS, K.PLAIN).cut()
	for i in 6: s.egg(V(s.rnd() * 0.35, 0.5 + s.rnd(0, 0.4), 0.42 + s.rnd() * 0.05), V(0.022, 0.016, 0.016), Color(0.55, 0.32, 0.02), K.PLAIN)
func sledge(s: K) -> void:
	for z: float in [-0.36, 0.36]:
		s.rod(V(-0.95, 0.06, z), V(0.75, 0.06, z), 0.05, 0.05, K.BARKY, K.BARK)
		s.rod(V(0.75, 0.06, z), V(1.1, 0.38, z), 0.05, 0.035, K.BARKY, K.BARK, 0.03)
		for x: float in [-0.7, 0.0, 0.6]: s.rod(V(x, 0.06, z), V(x, 0.22, z), 0.035, 0.035, K.BARKY)
	for i in 7: s.box(V(-0.8 + i * 0.25, 0.25, 0), V(0.10, 0.025, 0.46), s.vary(K.PALE), K.WOOD, 0, 0, 0, 0.012)
	s.tube(V(-0.45, 0.28, 0), V(-0.45, 0.62, 0), 0.22, 0.29, Color(0.42, 0.30, 0.13), K.WEAVE)
	s.box(V(0.15, 0.40, 0), V(0.25, 0.14, 0.30), K.LEATHER, K.SOFT, 0.15, 0, 0, 0.10)
	for x: float in [0.05, 0.28]: s.ring(V(x, 0.37, 0), V(1, 0, 0), 0.31, 0.018, K.CORD, K.ROPE)
	s.rod(V(1.08, 0.36, -0.36), V(1.5, 0.05, 0), 0.02, 0.02, K.CORD, K.ROPE)
	s.rod(V(1.08, 0.36, 0.36), V(1.5, 0.05, 0), 0.02, 0.02, K.CORD, K.ROPE)
func watchtower(s: K) -> void:
	for x: float in [-1, 1]:
		for z: float in [-1, 1]: s.rod(V(x * 1.0, 0, z * 0.9), V(x * 0.78, 4.2, z * 0.7), 0.10, 0.08, K.BARKY, K.BARK)
		s.rod(V(x * 0.98, 0.3, 0.9), V(x * 0.86, 2.6, -0.76), 0.05, 0.05, K.BARKY, K.BARK)
	s.rod(V(-0.98, 0.3, 0.9), V(0.86, 2.6, 0.78), 0.05, 0.05, K.BARKY, K.BARK)
	for i in 9: s.box(V(0, 2.8, -0.88 + i * 0.22), V(1.02, 0.035, 0.105), s.vary(K.PALE.darkened(0.2)), K.WOOD, 0, 0, 0, 0.012)
	for y: float in [3.15, 3.5]:
		for z: float in [-0.85, 0.85]: s.rod(V(-0.95, y, z), V(0.95, y, z), 0.04, 0.04, K.BARKY, K.BARK)
		for x: float in [-0.95, 0.95]: s.rod(V(x, y, -0.85), V(x, y, 0.85), 0.04, 0.04, K.BARKY, K.BARK)
	for sd: float in [-1, 1]:
		for r in 4:
			for i in 7: s.rod(V(-1.05 + i * 0.35, 4.75 - r * 0.17, sd * r * 0.27), V(-1.05 + i * 0.35 + s.rnd() * 0.04, 4.50 - r * 0.17, sd * (r * 0.27 + 0.36)), 0.15, 0.10, s.vary(K.THATCH, 0.22), K.STRAW)
	for x: float in [-0.22, 0.22]: s.rod(V(x, 0, 1.45), V(x, 2.95, 0.98), 0.045, 0.04, K.PALE)
	for i in 8: s.rod(V(-0.24, 0.3 + i * 0.34, 1.40 - i * 0.054), V(0.24, 0.3 + i * 0.34, 1.40 - i * 0.054), 0.03, 0.03, K.PALE)
func bridge(s: K, t: int) -> void:
	way(s, t)
	for z: float in [-0.62, 0.62]: s.rod(V(-1.25, 0.05, z), V(1.25, 0.05, z), 0.10, 0.10, K.BARKY, K.BARK)
	for i in 11: s.box(V(-1.15 + i * 0.23, 0.16, 0), V(0.105, 0.035, 0.80), s.vary(K.PALE.darkened(0.15), 0.2), K.WOOD, s.rnd() * 0.03, 0, 0, 0.012)
	for z: float in [-0.78, 0.78]:
		for x: float in [-1.1, 0.0, 1.1]: s.rod(V(x, 0, z), V(x, 0.72, z), 0.045, 0.04, K.BARKY, K.BARK)
		s.rod(V(-1.2, 0.62, z), V(1.2, 0.62, z), 0.028, 0.028, K.CORD, K.ROPE)

# ---- workplaces
func workbench(s: K) -> void:
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.3, 0.3]: s.rod(V(x * 1.05, 0, z * 1.2), V(x * 0.9, 0.72, z), 0.07, 0.06, K.BARKY, K.BARK)
	s.box(V(0, 0.78, 0), V(1.0, 0.07, 0.40), K.PALE, K.WOOD, 0, 0, 0, 0.03)
	s.rod(V(-0.75, 0.90, 0.1), V(-0.25, 0.90, 0.22), 0.03, 0.03, K.BARKY)
	s.box(V(-0.78, 0.92, 0.1), V(0.07, 0.07, 0.14), K.STONE, K.ROCK, 0.2, 0, 0, 0.03)
	s.box(V(0.35, 0.88, -0.08), V(0.45, 0.035, 0.10), K.PALE.lightened(0.1), K.WOOD, 0.15)
	s.blade(V(0.2, 0.87, 0.24), V(0.62, 0.87, 0.18), 0.09, 0.02, Color(0.12, 0.12, 0.14), K.GLASS, Vector3.UP)
	for i in 12: s.egg(V(s.rnd() * 0.8, 0.02, 0.45 + s.rnd() * 0.12), V(0.05, 0.015, 0.025), K.PALE.lightened(0.15), K.PLAIN, 0, i)
func knapping_stone(s: K) -> void:
	s.egg(V(0, 0.18, 0), V(0.42, 0.26, 0.34), K.STONE, K.ROCK)
	s.box(V(0, 0.55, 0), V(0.5, 0.18, 0.5), K.STONE.lightened(0.08), K.ROCK).cut()
	s.egg(V(0.05, 0.42, 0.0), V(0.16, 0.08, 0.11), Color(0.085, 0.09, 0.105), K.GLASS)
	s.egg(V(-0.55, 0.08, 0.25), V(0.12, 0.09, 0.10), K.STONE.lightened(0.05), K.ROCK)
	s.tube(V(0.72, 0, -0.1), V(0.72, 0.32, -0.1), 0.19, 0.19, K.BARKY, K.BARK)
	s.tube(V(0.72, 0.31, -0.1), V(0.72, 0.335, -0.1), 0.16, 0.16, K.PALE)
	for i in 18: s.blade(V(cos(i * 2.4) * (0.4 + i * 0.012), 0.015, 0.15 + sin(i * 2.4) * (0.3 + i * 0.012)), V(cos(i * 2.4) * (0.5 + i * 0.012), 0.02, 0.18 + sin(i * 2.4) * (0.35 + i * 0.012)), 0.05, 0.012, Color(0.11, 0.115, 0.13), K.GLASS, Vector3.UP)
func rack_frame(s: K) -> void:
	for x: float in [-0.95, 0.95]:
		s.rod(V(x, 0, 0.32), V(x, 1.5, -0.03), 0.05, 0.04, K.BARKY, K.BARK)
		s.rod(V(x, 0, -0.32), V(x, 1.5, 0.03), 0.05, 0.04, K.BARKY, K.BARK)
		s.rope_round(V(x, 1.36, 0), V(0, 1, 0), 0.07, 3, 0.018)
func drying_rack(s: K, full: bool) -> void:
	rack_frame(s)
	for i: Array in [[1.38, 0.0], [0.95, 0.12], [0.95, -0.12]]: s.rod(V(-1.1, i[0], i[1]), V(1.1, i[0], i[1]), 0.03, 0.03, K.PALE)
	if full:
		for i in 8:
			for k: Array in [[1.36, 0.0], [0.93, 0.13]]: s.box(V(-0.8 + i * 0.23, k[0] - 0.17, k[1]), V(0.07, 0.17, 0.025), s.vary(Color(0.27, 0.06, 0.035), 0.3), K.SOFT, s.rnd() * 0.3, 0, s.rnd() * 0.08, 0.025)
func tanning_rack(s: K, full: bool) -> void:
	for x: float in [-0.8, 0.8]: s.rod(V(x, 0, 0.15), V(x, 1.7, -0.25), 0.055, 0.05, K.BARKY, K.BARK)
	for y: float in [0.25, 1.55]: s.rod(V(-0.95, y, 0.15 - y * 0.23), V(0.95, y, 0.15 - y * 0.23), 0.05, 0.05, K.BARKY, K.BARK)
	for x: float in [-0.6, 0.6]: s.rod(V(x, 0, -0.75), V(x, 1.35, -0.2), 0.04, 0.035, K.BARKY, K.BARK)
	if full: s.box(V(0, 0.9, -0.05), V(0.55, 0.48, 0.022), K.HIDE, K.SOFT, 0, 0.23, 0, 0.02)
	for i in 7:
		for sd: float in [-1, 1]:
			s.rod(V(sd * 0.55, 0.45 + i * 0.15, 0.06 - i * 0.034), V(sd * 0.78, 0.42 + i * 0.16, 0.06 - i * 0.034), 0.012, 0.012, K.CORD, K.PLAIN)
			s.rod(V(-0.5 + i * 0.165, 0.9 + sd * 0.48, -0.05 - sd * 0.11), V(-0.52 + i * 0.17, 0.9 + sd * 0.63, -0.05 - sd * 0.15), 0.012, 0.012, K.CORD, K.PLAIN)
	s.tube(V(1.1, 0, 0.3), V(1.1, 0.35, 0.3), 0.24, 0.26, K.PALE.darkened(0.3), K.WOOD)
	s.egg(V(1.1, 0.35, 0.3), V(0.2, 0.02, 0.2), Color(0.09, 0.04, 0.015), K.GLASS)
func loom(s: K) -> void:
	for x: float in [-0.75, 0.75]:
		s.rod(V(x, 0, 0), V(x, 1.75, -0.05), 0.06, 0.05, K.BARKY, K.BARK)
		s.rod(V(x, 0, -0.55), V(x, 1.1, -0.05), 0.045, 0.04, K.BARKY, K.BARK)
	s.rod(V(-0.95, 1.62, 0), V(0.95, 1.62, 0), 0.06, 0.06, K.PALE)
	s.rod(V(-0.9, 0.85, 0.12), V(0.9, 0.85, 0.12), 0.03, 0.03, K.PALE)
	s.box(V(0, 1.32, 0.05), V(0.56, 0.26, 0.018), Color(0.50, 0.43, 0.29), K.CLOTH)
	for i in 3: s.box(V(0, 1.18 + i * 0.13, 0.065), V(0.56, 0.018, 0.012), Color(0.36, 0.11, 0.05), K.CLOTH)
	for i in 15: s.rod(V(-0.54 + i * 0.077, 1.1, 0.05), V(-0.54 + i * 0.077, 0.32, 0.05), 0.010, 0.010, Color(0.62, 0.55, 0.40), K.PLAIN)
	for i in 8: s.egg(V(-0.5 + i * 0.143, 0.24, 0.05), V(0.05, 0.075, 0.045), K.FIRED, K.SOFT)
func herb_table(s: K) -> void:
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.26, 0.26]: s.rod(V(x, 0, z), V(x, 0.72, z), 0.05, 0.045, K.BARKY, K.BARK)
		s.rod(V(x, 0.72, -0.28), V(x, 1.55, -0.28), 0.04, 0.035, K.BARKY, K.BARK)
	s.box(V(0, 0.76, 0), V(0.82, 0.04, 0.36), K.PALE, K.WOOD, 0, 0, 0, 0.015)
	s.rod(V(-0.8, 1.5, -0.28), V(0.8, 1.5, -0.28), 0.035, 0.035, K.PALE)
	for i in 6:
		for k in 4: s.blade(V(-0.6 + i * 0.24, 1.47, -0.26), V(-0.6 + i * 0.24 + (k - 1.5) * 0.06, 1.12, -0.22), 0.05, 0.02, s.vary([K.LEAF, Color(0.35, 0.30, 0.10), Color(0.30, 0.14, 0.28)][i % 3]))
	s.egg(V(-0.3, 0.86, 0.05), V(0.18, 0.10, 0.18), K.STONE, K.ROCK)
	s.egg(V(-0.3, 0.95, 0.05), V(0.13, 0.08, 0.13), Color(0.12, 0.18, 0.05), K.EARTH).cut()
	s.rod(V(-0.3, 0.88, 0.05), V(-0.12, 1.08, 0.05), 0.045, 0.03, K.STONE.lightened(0.1), K.ROCK)
	for i in 3:
		s.egg(V(0.15 + i * 0.2, 0.88, 0.05 - 0.05 * (i % 2)), V(0.08, 0.09, 0.08), K.FIRED, K.SOFT)
		s.tube(V(0.15 + i * 0.2, 0.95, 0.05 - 0.05 * (i % 2)), V(0.15 + i * 0.2, 1.02, 0.05 - 0.05 * (i % 2)), 0.05, 0.055, K.PALE)
func shipyard(s: K) -> void:
	for x: float in [-1.2, -0.4, 0.4, 1.2]:
		s.rod(V(x, 0.12, -0.65), V(x, 0.12, 0.65), 0.10, 0.10, K.BARKY, K.BARK)
		for z: float in [-0.6, 0.6]: s.rod(V(x, 0, z * 1.1), V(x, 0.62, z), 0.045, 0.04, K.BARKY, K.BARK)
	s.rod(V(-1.45, 0.42, 0), V(1.45, 0.42, 0), 0.085, 0.085, K.PALE, K.WOOD)
	s.rod(V(1.45, 0.42, 0), V(1.8, 0.95, 0), 0.08, 0.05, K.PALE, K.WOOD, 0.05)
	for i in 6:
		var x := -1.2 + i * 0.48
		for sd: float in [-1, 1]:
			s.rod(V(x, 0.44, 0), V(x, 0.55, sd * 0.38), 0.035, 0.035, K.PALE, K.WOOD)
			s.rod(V(x, 0.55, sd * 0.38), V(x, 0.95, sd * 0.50), 0.035, 0.03, K.PALE, K.WOOD)
	for sd: float in [-1, 1]:
		for y in 2: s.plank(V(-1.4, 0.55 + y * 0.18, sd * (0.42 + y * 0.05)), V(1.4, 0.55 + y * 0.18, sd * (0.42 + y * 0.05)), 0.085, 0.02, s.vary(K.PALE.darkened(0.2)), K.WOOD, V(0, 0.2, sd))
	for i in 3: s.box(V(-1.0 + i * 0.1, 0.05 + i * 0.05, 1.0), V(0.75, 0.025, 0.11), s.vary(K.PALE), K.WOOD, 0.05 * i)

# ---- traps and animals
func snare(s: K, sprung: bool) -> void:
	s.rod(V(-0.35, 0, 0), V(-0.35, 0.5, 0), 0.03, 0.025, K.BARKY, K.BARK)
	var bent := [V(0.55, 0, -0.1), V(0.52, 0.55, -0.1), V(0.3, 0.85, -0.05), V(0.0, 0.78, 0)] if not sprung else [V(0.55, 0, -0.1), V(0.53, 0.5, -0.1), V(0.47, 0.95, -0.1), V(0.36, 1.4, -0.08)]
	for i in 3: s.rod(bent[i], bent[i + 1], 0.034 - i * 0.007, 0.028 - i * 0.007, Color(0.24, 0.21, 0.08), K.BARK, 0.01)
	if sprung: s.rod(bent[3], bent[3] + V(-0.03, -0.75, 0.05), 0.012, 0.012, K.CORD, K.ROPE)
	else:
		s.rod(bent[3], V(-0.05, 0.32, 0.05), 0.012, 0.012, K.CORD, K.ROPE)
		s.ring(V(-0.05, 0.16, 0.08), V(0.3, 0.1, 1), 0.16, 0.013, K.CORD, K.ROPE)
	for i in 8: s.blade(V(s.rnd() * 0.5, 0, s.rnd() * 0.22), V(s.rnd() * 0.5, 0.24, s.rnd() * 0.25), 0.03, 0.008, Color(0.24, 0.28, 0.08))
func pit_trap(s: K, sprung: bool) -> void:
	s.egg(V(0, 0, 0), V(0.98, 0.07, 0.88), K.SOIL, K.EARTH)
	if sprung:
		s.tube(V(0, -1.2, 0), V(0, 0.3, 0), 0.74, 0.74, K.SOIL.darkened(0.6), K.EARTH).cut()
		s.egg(V(0, 0.0, 0), V(0.72, 0.02, 0.66), DARKNESS, K.PLAIN)
		for i in 9: s.rod(V(cos(i * 2.4) * (0.1 + i * 0.05), 0.0, sin(i * 2.4) * (0.1 + i * 0.045)), V(cos(i * 2.4) * (0.1 + i * 0.05), 0.26, sin(i * 2.4) * (0.1 + i * 0.045)), 0.045, 0.006, K.PALE)
		for i in 5: s.rod(V(-0.8 + i * 0.1, 0.06, 0.5 - i * 0.2), V(-0.3 + i * 0.12, 0.02, 0.4 - i * 0.18), 0.022, 0.016, K.BARKY, K.BARK)
	else:
		for i in 9: s.rod(V(-0.85, 0.06, -0.6 + i * 0.15), V(0.85, 0.06, -0.6 + i * 0.15 + s.rnd() * 0.06), 0.02, 0.016, K.BARKY, K.BARK)
		for i in 60: s.blade(V(s.rnd() * 0.75, 0.08, s.rnd() * 0.62), V(s.rnd() * 0.8, 0.10 + s.rnd(0, 0.05), s.rnd() * 0.68), 0.09, 0.012, s.vary([K.LEAF, Color(0.30, 0.20, 0.08), Color(0.24, 0.26, 0.08)][i % 3]), K.PLAIN, Vector3.UP)
func deadfall(s: K, sprung: bool) -> void:
	var tilt := 0.0 if sprung else 0.52
	s.box(V(0, 0.14 + tilt * 0.62, -0.05), V(0.62, 0.13, 0.5), K.STONE, K.ROCK, 0.1, tilt, 0, 0.06)
	if not sprung:
		s.rod(V(0.05, 0, 0.42), V(0.05, 0.55, 0.32), 0.03, 0.028, K.PALE)
		s.rod(V(0.05, 0.28, 0.36), V(0.05, 0.10, -0.1), 0.02, 0.02, K.PALE)
		s.egg(V(0.05, 0.09, -0.02), V(0.07, 0.05, 0.07), Color(0.42, 0.05, 0.04), K.SOFT)
	for i in 5: s.egg(V(-0.7 + i * 0.35, 0.04, 0.5 + 0.1 * (i % 2)), V(0.08, 0.05, 0.07), K.STONE, K.ROCK)
func spikes(s: K, t: int) -> void:
	way(s, t)
	s.rod(V(-0.98, 0.14, 0), V(0.98, 0.14, 0), 0.09, 0.085, K.BARKY, K.BARK)
	for i in 9:
		var x := -0.88 + i * 0.22
		s.rod(V(x, 0, -0.32), V(x + 0.03, 0.42, 0.18), 0.05, 0.045, K.BARKY.lightened(0.04), K.BARK)
		s.rod(V(x + 0.03, 0.42, 0.18), V(x + 0.05, 0.72, 0.54), 0.045, 0.006, K.PALE)
		if i % 2: s.rod(V(x + 0.1, 0, 0.3), V(x + 0.1, 0.62, -0.40), 0.045, 0.008, K.PALE.darkened(0.15))
func fish_trap(s: K) -> void:
	for i in 14:
		var a := i * TAU / 14
		s.rod(V(-0.75, 0.28 + sin(a) * 0.10, cos(a) * 0.10), V(0.6, 0.30 + sin(a) * 0.30, cos(a) * 0.32), 0.016, 0.018, s.vary(Color(0.40, 0.31, 0.14)), K.WOOD)
	for i in 6: s.ring(V(-0.6 + i * 0.24, 0.29, 0), V(1, 0, 0), 0.13 + i * 0.038, 0.02, Color(0.36, 0.27, 0.12), K.ROPE)
	s.tube(V(0.2, 0.3, 0), V(0.62, 0.3, 0), 0.08, 0.26, DARKNESS, K.PLAIN)
	s.rod(V(0.75, 0, -0.42), V(0.75, 0.95, -0.42), 0.035, 0.03, K.BARKY, K.BARK)
	s.rod(V(0.75, 0.8, -0.42), V(0.55, 0.55, -0.1), 0.014, 0.014, K.CORD, K.ROPE)
func nest_box(s: K) -> void:
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.35, 0.35]: s.rod(V(x, 0, z), V(x, 0.72, z), 0.05, 0.045, K.BARKY, K.BARK)
	s.box(V(0, 0.22, 0), V(0.55, 0.12, 0.40), K.PALE.darkened(0.2), K.WOOD)
	s.egg(V(0, 0.36, 0.05), V(0.46, 0.12, 0.34), K.THATCH, K.STRAW)
	s.egg(V(0, 0.46, 0.06), V(0.27, 0.10, 0.20), K.THATCH.darkened(0.5), K.STRAW).cut()
	s.box(V(0, 0.55, -0.36), V(0.52, 0.32, 0.03), K.PALE.darkened(0.25), K.WOOD)
	for i in 8: s.rod(V(-0.6 + i * 0.17, 0.98, -0.45), V(-0.6 + i * 0.17, 0.80, 0.02), 0.09, 0.05, s.vary(K.THATCH), K.STRAW)

# ---- fields
func plot(s: K, wet: bool) -> void:
	var col := K.SOIL.darkened(0.42) if wet else Color(0.15, 0.095, 0.05)
	s.box(V(0, -0.02, 0), V(0.99, 0.05, 0.98), col, K.EARTH, 0, 0, 0, 0.03)
	for i in 5: s.rod(V(-0.92, 0.02, -0.78 + i * 0.39), V(0.92, 0.02, -0.78 + i * 0.39), 0.115, 0.115, s.vary(col, 0.1), K.EARTH, 0.06)
	for i in 12: s.egg(V(s.rnd() * 0.9, 0.11, s.rnd() * 0.85), V(0.04, 0.025, 0.03), s.vary(col, 0.4), K.ROCK)
func crop(s: K, what: String, n: int) -> void:
	for iz in 4:
		for ix in 4:
			if n == 3 and what in ["squash"] and (ix + iz) % 2: continue
			var p := V(-0.72 + ix * 0.48 + s.rnd() * 0.05, 0.05, -0.62 + iz * 0.40)
			var h := [0.0, 0.14, 0.38, 0.72][n] as float
			match what:
				"grain":
					for k in 3 if n > 1 else 2:
						var tip := p + V((k - 1) * 0.10, h * 1.15, s.rnd() * 0.06)
						s.rod(p, tip, 0.014, 0.010, Color(0.26, 0.33, 0.09) if n < 3 else Color(0.52, 0.38, 0.13), K.PLAIN)
						if n == 3: s.rod(tip, tip + V((k - 1) * 0.05 + 0.02, 0.16, 0.02), 0.032, 0.018, Color(0.60, 0.40, 0.11), K.STRAW)
				"flax":
					for k in 3: s.rod(p, p + V((k - 1) * 0.08, h, 0), 0.012, 0.008, Color(0.22, 0.32, 0.10), K.PLAIN)
					if n == 3:
						for k in 3: s.egg(p + V((k - 1) * 0.085, h, 0.01), V(0.045, 0.03, 0.045), Color(0.17, 0.24, 0.60), K.PLAIN)
				"beans":
					if n > 1: s.rod(p, p + V(0, h * 1.25, 0), 0.016, 0.012, K.PALE)
					for k in n + 1: s.blade(p + V(0, h * k * 0.36, 0), p + V(cos(k * 2.4 + ix) * 0.18, h * k * 0.36 + 0.07, sin(k * 2.4 + ix) * 0.16), 0.13, 0.015, s.vary(Color(0.15, 0.27, 0.06)), K.PLAIN, Vector3.UP)
					if n == 3: s.rod(p + V(0.05, h * 0.75, 0.05), p + V(0.07, h * 0.45, 0.07), 0.022, 0.018, Color(0.36, 0.10, 0.05), K.PLAIN)
				"squash":
					for k in 2 + n: s.egg(p + V(cos(k * 1.9 + ix) * 0.12 * n, 0.06 + 0.04 * n, sin(k * 1.9 + ix) * 0.10 * n), V(0.05, 0.02, 0.045) * (1.0 + n * 0.7), s.vary(Color(0.14, 0.26, 0.05)), K.PLAIN, 0, k, 0.2)
					if n == 3: s.egg(p + V(0.05, 0.14, 0.12), V(0.17, 0.13, 0.16), Color(0.62, 0.26, 0.03), K.PLAIN).gloss(0.3)
				"tuber":
					for k in 2 + n: s.blade(p, p + V(cos(k * 1.7 + iz) * 0.07 * n, 0.10 * n, sin(k * 1.7 + iz) * 0.06 * n), 0.055 * n, 0.015, s.vary(Color(0.13, 0.25, 0.06)), K.PLAIN, Vector3.UP)
					if n == 3: s.egg(p + V(0.0, 0.36, 0), V(0.05, 0.03, 0.05), Color(0.60, 0.55, 0.62), K.PLAIN)
				"herb":
					for k in 2 + n: s.blade(p, p + V(cos(k * 1.5) * 0.06 * n, 0.09 * n, sin(k * 1.5) * 0.05 * n), 0.04 * n, 0.012, s.vary(Color(0.20, 0.32, 0.12)))
					if n == 3: s.ball(p + V(0.02, 0.38, 0.02), 0.06, Color(0.70, 0.66, 0.56), K.FUR)

# ---- the rest
func site(s: K) -> void:
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.7, 0.7]: s.rod(V(x, 0, z), V(x, 0.42, z), 0.035, 0.028, K.PALE)
	for x: float in [-0.8, 0.8]: s.rod(V(x, 0.34, -0.7), V(x, 0.34, 0.7), 0.012, 0.012, K.CORD, K.ROPE)
	for z: float in [-0.7, 0.7]: s.rod(V(-0.8, 0.34, z), V(0.8, 0.34, z), 0.012, 0.012, K.CORD, K.ROPE)
	for i in 4: s.rod(V(-0.55, 0.08 + (i / 3) * 0.13, -0.25 + (i % 3) * 0.17), V(0.35, 0.08 + (i / 3) * 0.13, -0.15 + (i % 3) * 0.17), 0.075, 0.07, s.vary(K.BARKY), K.BARK)
	for i in 3: s.egg(V(0.45 + (i % 2) * 0.12, 0.09, 0.1 + i * 0.16), V(0.14, 0.10, 0.12), s.vary(K.STONE), K.ROCK)
func pile(s: K) -> void:
	s.box(V(0, 0.2, 0), V(0.32, 0.2, 0.24), K.LEATHER, K.SOFT, 0.2, 0, 0, 0.16)
	s.tube(V(0, 0.36, 0), V(0.02, 0.50, 0), 0.10, 0.17, K.LEATHER, K.SOFT, 0.06)
	s.rope_round(V(0.01, 0.40, 0), V(0, 1, 0), 0.115, 2, 0.02)
	s.rod(V(0.25, 0.05, 0.25), V(0.55, 0.06, 0.05), 0.04, 0.035, K.BARKY, K.BARK)
	s.egg(V(-0.36, 0.08, 0.18), V(0.12, 0.09, 0.10), K.STONE, K.ROCK)
func jars(s: K) -> void:
	s.box(V(0, 0.05, 0), V(0.72, 0.05, 0.36), K.PALE, K.WOOD, 0, 0, 0, 0.02)
	for i in 3:
		var o := V(-0.46 + i * 0.46, 0.08, 0.04 * (i % 2))
		s.egg(o + V(0, 0.30, 0), V(0.21, 0.30, 0.21), s.vary(K.FIRED), K.SOFT)
		s.tube(o + V(0, 0.52, 0), o + V(0, 0.64, 0), 0.12, 0.13, K.FIRED, K.SOFT, 0.05)
		s.egg(o + V(0, 0.65, 0), V(0.16, 0.06, 0.16), Color(0.50, 0.43, 0.29), K.CLOTH)
		s.rope_round(o + V(0, 0.60, 0), V(0, 1, 0), 0.14, 2, 0.014)
		s.ring(o + V(0, 0.32, 0), V(0, 1, 0), 0.20, 0.022, [Color(0.30, 0.34, 0.08), Color(0.42, 0.03, 0.05), Color(0.60, 0.33, 0.05)][i], K.PLAIN)
