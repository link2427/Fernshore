extends RefCounted
## Local Y follows the shaft, +Z is the cutting edge. The figure shader needs
## one rigid bone, with vertex colour, gloss, material id and occlusion.
const ASH := Color("98643c")
const OAK := Color("714326")
const GRIP := Color("462820")
const CORD := Color("cfa269")
const BONE := Color("e6cea4")
const ROCK := Color("757c7f")
const RIM := Color("a1b6b4")
const COPPER := Color("bd7548")
const TEAL := Color("306961")

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedFloat32Array()
var weights := PackedFloat32Array()

func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, outside: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1.0e-15: return
	n = n.normalized()
	if n.dot(outside) < 0.0:
		n = -n
		var was := b
		b = c
		c = was
	var metal := tint == RIM or tint == COPPER or tint == ROCK
	tint.a = 0.51 if metal else 0.05
	for v: Vector3 in [a, b, c]:
		vertices.append(v)
		normals.append(n)
		colors.append(tint)
		uv.append(Vector2(2.0 if metal and tint.r < 0.70 else 1.0, 0.86))
		indices.append_array([0.0, 0.0, 0.0, 0.0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])

func _tube(a: Vector3, b: Vector3, low: float, high: float, color: Color, sides := 8, cap := true) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var other := axis.cross(side)
	var left := side
	for i in sides:
		var t := TAU * (i + 1) / sides
		var right := side * cos(t) + other * sin(t)
		var p := a + left * low
		var q := a + right * low
		var r := b + right * high
		var s := b + left * high
		_tri(p, q, r, color, left)
		_tri(r, s, p, color, left)
		if cap:
			_tri(a, p, q, color.darkened(0.09), -axis)
			_tri(b, s, r, color, axis)
		left = right

func _stick(low: float, high: float, r: float, color: Color, top := -1.0, sides := 8, cap := true) -> void:
	_tube(Vector3(0, low, 0), Vector3(0, high, 0), r, top if top >= 0.0 else r, color, sides, cap)

func _bind(y: float, r: float, count: int, color := CORD) -> void:
	for i in count:
		_stick(y + 0.012 * i, y + 0.010 + i * 0.012, r, color if i % 2 == 0 else color.darkened(0.12))

func _ring(origin: Vector3, size: float, radius: float, color: Color, vertical := false, n := 16) -> void:
	var p := origin + Vector3.RIGHT * size
	for i in n:
		var t := TAU * (i + 1) / n
		var q := origin + Vector3(cos(t), sin(t) if vertical else 0.0, 0.0 if vertical else sin(t)) * size
		_tube(p, q, radius, radius, color, 5)
		p = q

func _gem(o: Vector3, size: Vector3, color: Color, n := 8) -> void:
	var up := size * Vector3.UP
	for i in n:
		var t := TAU * i / n
		var u := TAU * (i + 1) / n
		var p := Vector3(cos(t), 0, sin(t)) * size
		var q := Vector3(cos(u), 0, sin(u)) * size
		for sign_: float in [-1.0, 1.0]:
			var h := up * sign_
			var a := p * 0.74 + h * 0.68
			var b := q * 0.74 + h * 0.68
			_tri(o + p, o + q, o + a, color, p)
			_tri(o + a, o + b, o + q, color, p)
			_tri(o + a, o + b, o + h, color, h)

## A short forged or knapped edge. The central ridgeline stays proud of both bevels.
func _edge(points: Array, centre: Vector3, color := ROCK) -> void:
	for i in points.size():
		var p: Vector3 = points[i]
		var q: Vector3 = points[(i + 1) % points.size()]
		for s: float in [-1.0, 1.0]:
			_tri(p, q, Vector3(centre.x * s, centre.y, centre.z), RIM if i == 1 else color, Vector3.RIGHT * s)

func _shield() -> void:
	_tube(Vector3(0, 0, 0.055), Vector3(0, 0, 0.090), 0.353, 0.353, OAK, 24)
	for i in range(-5, 6):
		var x := i * 0.061
		var extent := sqrt(0.352 * 0.352 - x * x)
		var middle := Vector3(x, 0, 0.081)
		var grain := TEAL if absi(i) in [2, 3] else ASH if i % 2 == 0 else OAK.lightened(0.09)
		_tube(middle + Vector3.UP * extent, middle + Vector3.DOWN * extent, 0.031, 0.031, grain, 6)
	_ring(Vector3(0, 0, 0.091), 0.353, 0.025, GRIP, true, 24)
	_ring(Vector3(0, 0, 0.104), 0.335, 0.009, COPPER, true, 24)
	_ring(Vector3(0, 0, 0.112), 0.155, 0.009, CORD, true)
	for i in 12:
		var r := Vector2.from_angle(TAU * i / 12.0)
		var p := Vector3(r.x, r.y, 0)
		_gem(p * 0.31 + Vector3(0, 0, 0.117), Vector3.ONE * 0.015, COPPER, 5)
		if i % 3 == 0: _tube(p * 0.11 + Vector3(0, 0, 0.114), p * 0.28 + Vector3(0, 0, 0.114), 0.027, 0.002, BONE, 4)
	_gem(Vector3(0, 0, 0.112), Vector3(0.111, 0.111, 0.085), ROCK, 12)
	_ring(Vector3(0, 0, 0.116), 0.105, 0.016, COPPER, true)
	_tube(Vector3(-0.11, 0, 0), Vector3(0.11, 0, 0), 0.023, 0.023, GRIP)

func _basket() -> void:
	_stick(-0.40, -0.17, 0.13, OAK, 0.20, 16, false)
	_stick(-0.401, -0.397, 0.13, ASH)
	for i in 10:
		_ring(Vector3(0, -0.39 + 0.024 * i, 0), 0.133 + 0.0074 * i, 0.012, CORD if i % 3 != 1 else ASH)
	for i in 16:
		var way := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		_tube(way * 0.144 - Vector3.UP * 0.394, way * 0.211 - Vector3.UP * 0.166, 0.007, 0.007, ASH, 5)
	for s: float in [-1.0, 1.0]:
		_tube(Vector3(0.19 * s, -0.177, 0), Vector3(0.11 * s, 0, 0), 0.014, 0.014, OAK)
	_tube(Vector3(-0.115, 0, 0), Vector3(0.115, 0, 0), 0.018, 0.018, GRIP)

func _bow(long_: bool) -> void:
	var length := 0.91 if long_ else 0.67
	for s: float in [-1.0, 1.0]:
		var p := Vector3.ZERO
		for i in 12:
			var t := (i + 1) / 12.0
			var q := Vector3(0, length * s * t, -0.27 * t * t + 0.06 * smoothstep(0.77, 1.0, t))
			_tube(p, q, 0.026 - 0.014 * t, 0.025 - 0.014 * t, COPPER if i in [1, 10] else ASH)
			p = q
	_bind(-0.09, 0.029, 16, GRIP)

func _mark(kind: String) -> void:
	var part := kind.get_slice("_", 1)
	var radius: float = {"arm": 0.05, "leg": 0.076, "head": 0.122, "chest": 0.165, "belly": 0.158}.get(part, 0.07)
	if kind.begins_with("scar") or kind.begins_with("wound"):
		var fresh := kind.begins_with("wound")
		var flesh := Color("752b20") if fresh else Color("dc9f85")
		var p := Vector3(-0.027, -0.026, radius)
		var q := Vector3(0.009, 0.011, radius)
		_tube(p, q, 0.006, 0.012 if fresh else 0.006, flesh, 5)
		_tube(q, Vector3(0.020, 0.057, radius * 0.97), 0.011 if fresh else 0.006, 0.003, flesh, 5)
	else:
		_stick(-0.055, 0.052, radius + 0.007, BONE, radius + 0.011, 10)
		_stick(-0.025, -0.008, radius + 0.012, CORD)
		if kind.begins_with("splint"):
			for s: float in [-1.0, 1.0]:
				_tube(Vector3(radius * s, -0.125, 0), Vector3(radius * s, 0.125, 0), 0.015, 0.015, ASH)

func _make(kind: String) -> void:
	match kind:
		"shield": _shield()
		"basket": _basket()
		"bow", "longbow": _bow(kind == "longbow")
		"bowline": _stick(0.0, 1.0, 0.0035, CORD, 0.0035, 5)
		"arrow":
			_stick(-0.05, 0.74, 0.007, ASH)
			_stick(0.73, 0.82, 0.023, ROCK, 0.001, 4)
			for i in 3:
				var vane := Vector3(cos(TAU * i / 3.0), 0.0, sin(TAU * i / 3.0))
				_tri(Vector3.ZERO, Vector3.UP * 0.13, vane * 0.031, TEAL if i > 0 else BONE, Vector3.UP.cross(vane))
		"torch":
			_stick(-0.21, 0.40, 0.023, ASH, 0.033)
			_bind(-0.09, 0.027, 12, GRIP)
			_stick(0.29, 0.43, 0.049, GRIP, 0.072)
			_bind(0.29, 0.056, 4)
			_bind(0.39, 0.071, 3, COPPER)
			for i in 5:
				var v := Vector3(0.047 * cos(i * TAU / 5.0), 0.424, 0.047 * sin(i * TAU / 5.0))
				_gem(v, Vector3(0.03, 0.041, 0.026), Color("de6227"))
		"stone": _gem(Vector3(0, 0.05, 0), Vector3(0.24, 0.14, 0.17), ROCK, 7)
		"wood":
			for i in 3:
				var o := Vector3(0, 0.13 if i == 2 else 0.023, (i - 0.5) * 0.13 if i != 2 else 0.0)
				_tube(o - Vector3.RIGHT * 0.42, o + Vector3.RIGHT * 0.42, 0.069, 0.061, OAK if i % 2 == 0 else ASH)
				_tube(o + Vector3.RIGHT * 0.42, o + Vector3.RIGHT * 0.424, 0.059, 0.059, CORD)
		"bundle":
			_gem(Vector3(0, 0.055, 0), Vector3(0.24, 0.16, 0.17), CORD, 10)
			_stick(0.17, 0.27, 0.048, ASH, 0.083)
			_bind(0.185, 0.062, 3, GRIP)
		"pot":
			_stick(-0.18, -0.03, 0.093, COPPER, 0.16, 14)
			_stick(-0.03, 0.05, 0.16, COPPER, 0.13, 14, false)
			_ring(Vector3(0, 0.05, 0), 0.13, 0.014, OAK)
		"bola", "sling":
			for i in (3 if kind == "bola" else 2):
				var point := Vector3((i - 0.75) * 0.105, -0.35 - i * 0.04, sin(i * 1.7) * 0.14)
				_tube(Vector3.ZERO, point, 0.009, 0.009, CORD, 5)
				_gem(point, Vector3(0.046, 0.07, 0.046), ROCK if kind == "bola" else GRIP)
		_:
			if kind.get_slice("_", 0) in ["bandage", "splint", "scar", "wound"]: _mark(kind)
			else: _tool(kind)

func _tool(kind: String) -> void:
	# The cutting faces must follow the contact points solved in HandPose.
	var h: float = {"axe": 0.36, "hammer": 0.36, "pick": 0.45, "spear": 0.84, "rod": 1.4, "knife": 0.10, "spade": 0.75, "sickle": 0.20, "saw": 0.10, "blowgun": 0.98, "shovel": 0.55, "hoe": 0.54}.get(kind, 0.53)
	var low := -0.69 if kind == "spear" else -0.33 if kind in ["shovel", "hoe"] else -0.12
	_stick(low, h, 0.026, ASH, 0.018)
	_bind(-0.078, 0.029, 13, GRIP)
	_bind(h - 0.05, 0.026, 4)
	match kind:
		"spear", "knife":
			var tip := h + (0.26 if kind == "spear" else 0.22)
			_stick(h - 0.007, h + 0.037, 0.032, COPPER)
			_edge([Vector3(0, h, -0.02), Vector3(0, h + 0.07, -0.048), Vector3(0, tip, 0), Vector3(0, h + 0.07, 0.042), Vector3(0, h, 0.017)], Vector3(0.027, h + 0.095, 0))
			if kind == "knife": _tube(Vector3(0, h, -0.09), Vector3(0, h, 0.082), 0.016, 0.016, COPPER)
			else: _bind(low, 0.03, 3, COPPER)
		"axe", "hoe":
			_edge([Vector3(0, h - 0.091, -0.08), Vector3(0, h + 0.05, -0.075), Vector3(0, h + 0.10, 0.158), Vector3(0, h, 0.165), Vector3(0, h - 0.132, 0.146), Vector3(0, h - 0.083, 0.054)], Vector3(0.06, h - 0.024, 0.02))
			_bind(h - 0.071, 0.05, 7, CORD)
		"saw":
			_edge([Vector3(0, h, -0.06), Vector3(0, h + 0.51, -0.05), Vector3(0, h + 0.51, 0.035), Vector3(0, h, 0.07)], Vector3(0.009, h + 0.24, 0.0))
			for i in 14:
				var p := Vector3(0, h + i * 0.035, 0.067 - i * 0.0024)
				_tri(p, p + Vector3(0, 0.036, -0.004), p + Vector3(0, 0.03, 0.025), RIM, Vector3.RIGHT)
		"sickle":
			var start := Vector3(0, h, 0)
			for i in 12:
				var t := float(i + 1) / 12.0
				var end := Vector3(0, h + sin(PI * t) * 0.23, 0.15 - 0.15 * cos(PI * t))
				_tube(start, end, 0.03 - 0.024 * t, 0.028 - 0.025 * t, RIM, 5)
				start = end
		"pick":
			for s: float in [-1.0, 1.0]:
				_tube(Vector3(0, h, 0), Vector3(0, h - 0.018, s * 0.15), 0.049, 0.026, ROCK, 6)
				_tube(Vector3(0, h - 0.018, s * 0.15), Vector3(0, h - 0.08, s * 0.29), 0.027, 0.003, RIM, 6)
		"hammer":
			_tube(Vector3(0, h, -0.13), Vector3(0, h, 0.09), 0.092, 0.092, ROCK, 4)
			_tube(Vector3(0, h, 0.07), Vector3(0, h, 0.10), 0.096, 0.096, RIM, 4)
		"club":
			_stick(0.19, h, 0.03, OAK, 0.081)
			_gem(Vector3(0, h, 0), Vector3(0.089, 0.13, 0.088), OAK)
			_bind(h - 0.09, 0.076, 4, COPPER)
		"shovel":
			for side: float in [-1.0, 1.0]:
				_tri(Vector3(side * 0.13, h, 0), Vector3(0, h, -0.035), Vector3(0, h + 0.28, 0.02), ROCK, Vector3.BACK)
				_tri(Vector3(side * 0.13, h, 0), Vector3(side * 0.11, h + 0.22, 0), Vector3(0, h + 0.28, 0.02), RIM, Vector3.BACK)
		"rod": _tube(Vector3(0, h, 0), Vector3(0.04, 0.14, 0.4), 0.003, 0.003, BONE, 4)
		"atlatl": _tube(Vector3(0, h - 0.02, 0), Vector3(0, h + 0.08, 0.1), 0.026, 0.016, ASH)
		"blowgun":
			for i in 6: _bind(0.17 + 0.13 * i, 0.023, 3, TEAL)

func make(kind: String) -> ArrayMesh:
	_make(kind)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_CUSTOM0] = indices
	data[Mesh.ARRAY_CUSTOM1] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	return mesh
