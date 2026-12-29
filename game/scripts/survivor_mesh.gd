class_name SurvivorMesh extends RefCounted
## Parametric meshes for the 13-bone Pose.person rig. Measurements here are in mm in its bind pose.
## Each ring blends at most two bones. Colours and skin details can change without remeshing.

enum { SKIN, FACE, LIP, HAIR, EYE, DARK, SHIRT, PANTS, HIDE, TRIM, GOLD, IVORY, GLASS, LASH }
const HEAD := Vector3(0, 1580, 50)
const LIMIT := 16
static var cache := {}

var points := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var which := PackedFloat32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()
var bone := 0
var second := 0
var mix_in := 0.0
var offset := Vector3.ZERO
var look: Dictionary
var jaw: float
var cheeks: float
var chin: float

static func fit(f: Figure, l: Dictionary, build: String, hat: String, grown: int, covered: bool) -> void:
	var hair: int = l.hair if hat in ["", "hat_band"] else 7 if hat == "hat_straw" and l.hair != 6 else 6
	var beard: int = l.whiskers if grown > 1 else 0
	if beard == 1: beard = 5 if grown > 3 else 4
	var jewel: int = l.pendant if not covered else 0
	var key := [build, l.frame, l.face, l.brow, l.nose, l.lips, hair, beard, l.outfit, jewel, l.earrings]
	if f.body.mesh != null and f.body.mesh.get_meta("shape", []) == key: return
	if not cache.has(key):
		var sculpt := SurvivorMesh.new()
		sculpt.look = l
		sculpt._body(build, jewel)
		sculpt._face(beard)
		sculpt._hair(hair)
		var mesh := sculpt._finish()
		mesh.set_meta("shape", key)
		if cache.size() >= LIMIT: cache.erase(cache.keys().front())
		cache[key] = mesh
	f.body.mesh = cache[key]
	f.body_shadow.mesh = f.body.mesh

func _finish() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = which
	a[Mesh.ARRAY_CUSTOM1] = weights
	a[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	mesh.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	return mesh

func _joint(a: int, b := 0, weight := 0.0) -> void:
	bone = a
	second = b
	mix_in = weight

func _point(p: Vector3, mat: int, light := 1.0) -> void:
	points.append((p + offset) * 0.001)
	uv.append(Vector2(mat, light))
	which.append_array([bone, second, 0, 0])
	weights.append_array([1.0 - mix_in, mix_in, 0.0, 0.0])

## Closed rings, in order around the body. Central differences keep a smooth surface across the seam.
func _join(start: int, count: int) -> void:
	var stop := points.size()
	for i in range(start, stop):
		var a := i + 1 if (i - start + 1) % count != 0 else i + 1 - count
		var b := i - 1 if (i - start) % count != 0 else i - 1 + count
		var cross := points[a] - points[b]
		var up := points[i + count if i + count < stop else i] - points[i - count if i - count >= start else i]
		normals.append(cross.cross(up).normalized())
		if i + count < stop: indices.append_array([i, i + count, a, a, i + count, a + count])

func _oval(c: Vector3, r: Vector3, mat: int, light := 1.0, count := 12, rows := 8) -> void:
	var start := points.size()
	for j in rows + 1:
		var h := (float(j) / rows - 0.5) * 3.13
		for i in count:
			var t := TAU * i / count
			_point(c + r * Vector3(sin(t) * cos(h), sin(h), cos(t) * cos(h)), mat, light)
	_join(start, count)

## A swept tube with a rotating local frame. Radii are given at each station.
func _cord(path: Array, radii: Array, mat: int, light := 1.0, count := 8) -> void:
	var start := points.size()
	var x := Vector3.RIGHT
	for j in path.size():
		var axis: Vector3 = (path[mini(path.size() - 1, j + 1)] - path[maxi(j - 1, 0)]).normalized()
		if absf(x.dot(axis)) > 0.99: x = Vector3.UP if absf(axis.y) < 0.9 else Vector3.BACK
		x = (x - axis * x.dot(axis)).normalized()
		var z := x.cross(axis)
		for i in count:
			var t := TAU * i / count
			_point(path[j] + (x * sin(t) + z * cos(t)) * radii[j], mat, light)
	_join(start, count)

## Rows give height, width and depth radii, forward offset, and optionally shade and chest weight.
func _loft(rows: Array, mat: int, count := 32, folds := 0.0) -> void:
	var start := points.size()
	for r: Array in rows:
		if r.size() > 5: mix_in = r[5]
		for i in count:
			var t := TAU * i / count
			var f := folds * (0.8 * cos(t * 9.0 + r[0] * 0.004) + 0.35 * sin(t * 5.0 - r[0] * 0.011))
			if bone == 0 and r[0] <= 855:
				# Take the tails of the tunic along with the thighs as they swing.
				second = 7 if sin(t) < 0.0 else 10
				mix_in = clampf((925.0 - r[0]) / 315.0, 0.0, 0.86) * smoothstep(0.0, 0.44, absf(sin(t)))
			elif bone == 0 and r.size() > 5: second = 1
			_point(Vector3((r[1] + f) * sin(t), r[0] + f * 0.6, r[3] + (r[2] + f) * cos(t)), mat, r[4] if r.size() > 4 else 1.0)
	_join(start, count)

func _body(build: String, jewel: int) -> void:
	var physique: Vector3 = [Vector3.ONE, Vector3(0.89, 0.80, 0.92), Vector3(1.18, 1.08, 1.0),
		Vector3(0.94, 0.84, 1.13), Vector3(1.1, 1.22, 1.1)][look.frame]
	# Widths respond to nutrition and training separately from the player's choice of frame.
	physique *= {"person_fit": Vector3.ONE, "person_lean": Vector3(0.91, 0.92, 0.92),
		"person_heavy": Vector3(1.12, 1.36, 1.18), "person_strong": Vector3(1.15, 1.06, 1.06)}[build]
	var chest := 190.0 * physique.x
	var waist := 154.0 * physique.y
	var hip := 207.0 * physique.z
	var deep := 123.0 * (0.40 + 0.60 * physique.x) + (19.0 if look.frame == 3 else 0.0)
	var belly := 111.0 * physique.y
	var hem: float = [700, 758, 810, 581][look.outfit]
	var width := hip + (868.0 - hem) * 0.18
	_joint(0, 1)
	_loft([[hem, width, width * 0.79, 16, 0.72, 0], [hem + 28, width - 4, width * 0.78, 15, 1, 0],
		[855, hip, 151 * physique.z, 7, 1, 0], [914, hip * 0.97, 141 * physique.z, 0, 0.91, 0],
		[950, waist, belly, 5, 0.72, 0.12], [1015, waist + 6, belly + 4, 8, 0.95, 0.37],
		[1053, waist, belly, 9, 0.87, 0.48], [1104, lerpf(waist, chest, 0.26), lerpf(belly, deep, 0.40), 15, 1, 0.69],
		[1185, lerpf(waist, chest, 0.65), deep, 22, 0.85, 0.9], [1260, chest, deep + 10, 24, 1, 1],
		[1320, chest + 5, deep, 22], [1376, minf(205, chest + 8), deep * 0.82, 18], [1408, minf(168, chest * 0.88), 83, 16],
		[1425, 84, 70, 15, 0.77], [1426, 20, 17, 20, 0.58]], SHIRT, 48, 3.6)
	_joint(0)
	_loft([[hem - 40, width + 5, width * 0.79 + 5, 16], [hem - 2, width + 5, width * 0.79 + 5, 16], [hem + 8, width + 2, width * 0.79 + 1, 16],
		[hem + 22, width + 1, width * 0.79, 16]], TRIM, 48, 3.6)
	_joint(0, 1, 0.10)
	_loft([[945, waist + 14, belly + 12, 5, 0.70], [949, waist + 17, belly + 15, 5], [993, waist + 16, belly + 14, 5], [996, waist + 13, belly + 11, 5]], HIDE)
	# A knotted thong and a bone toggle
	_oval(Vector3(0, 971, belly + 20), Vector3(19, 17, 11), HIDE, 1.2)
	_cord([Vector3(-26, 978, belly + 25), Vector3(0, 971, belly + 32), Vector3(26, 964, belly + 25)], [3, 7, 3], IVORY)
	for s: float in [-1.0, 1.0]: _cord([Vector3(4 * s, 962, belly + 22), Vector3(13 * s, 900, belly + 36), Vector3(17 * s, 838, belly + 48)], [5, 4, 3], HIDE)
	_oval(Vector3(-waist - 10, 917, 62), Vector3(48, 67, 63), HIDE)
	_oval(Vector3(-waist - 12, 948, 70), Vector3(49, 36, 61), HIDE, 1.17)
	_oval(Vector3(-waist - 10, 929, 129), Vector3(9, 9, 5), IVORY)
	_joint(1, 2)
	_loft([[1350, 79, 64, 23, 0.68, 0], [1420, 57, 55, 26, 0.77, 0.28], [1465, 50, 51, 33, 0.84, 0.67],
		[1512, 54, 58, 42, 0.57, 0.93], [1555, 54, 52, 43, 0.52, 1]], SKIN, 20)
	_joint(1)
	_loft([[1403, 135, 90, 19, 0.75], [1422, 103, 76, 22], [1440, 86, 67, 25], [1437, 58, 54, 25, 0.67]], TRIM, 36, 3.0)
	if look.outfit == 1:
		_loft([[1330, chest * 0.96, deep + 4, 21, 0.86], [1374, chest + 19, deep, 19], [1407, chest, 100, 22],
			[1426, 122, 87, 24], [1456, 92, 74, 27, 0.95], [1446, 57, 52, 29, 0.73]], TRIM, 48, 6.0)
	if jewel > 0: _necklace(jewel, deep)
	var bones := Figure.rest("player")
	for s in 2:
		var side := -1.0 if s == 0 else 1.0
		_arm(bones, 3 + 2 * s, side, 0.45 + 0.55 * physique.x)
		_leg(bones, 7 + 3 * s, 0.30 + 0.70 * physique.z)

func _necklace(jewel: int, deep: float) -> void:
	var front := deep + 43.0
	for side in [-1.0, 1.0]:
		var path := [Vector3(62 * side, 1410, -28), Vector3(75 * side, 1434, 65), Vector3(72 * side, 1410, 114),
			Vector3(52 * side, 1352, front - 12), Vector3(30 * side, 1310, front), Vector3(0, 1290, front)]
		_cord(path, [3, 3, 3, 3, 3, 3], HIDE)
		for i in 7:
			var t := 3.0 + float(i) / 3.6
			var p: Vector3 = path[int(t)].lerp(path[int(t) + 1], fmod(t, 1.0))
			if i % 3 == 0 or jewel == 4: _oval(p, Vector3.ONE * (8 if jewel == 4 else 6), GLASS if i % 2 else GOLD, 1.0, 8, 5)
	if jewel == 1:
		_cord([Vector3(0, 1293, front), Vector3(0, 1280, front), Vector3(5, 1253, front), Vector3(24, 1230, front)], [6, 14, 10, 1], IVORY)
	elif jewel in [2, 3]:
		_oval(Vector3(0, 1268, front), Vector3(25, 29, 8), GOLD)
		_oval(Vector3(0, 1268, front + 5), Vector3(19, 21, 9), GLASS if jewel == 2 else GOLD)

## Stations run from the proximal joint (0) to the distal joint (1), with a small overlap at each bend.
func _limb(bones: Array, k: int, thick: float, stations: Array, mat: int) -> void:
	var a: Vector3 = bones[k][0] * 1000.0
	var b: Vector3 = bones[k][1] * 1000.0
	var axis := (b - a).normalized()
	var x := axis.cross(Vector3.BACK).normalized()
	var z := x.cross(axis)
	var start := points.size()
	for r: Array in stations:
		_joint(k, r[2] if r.size() > 2 else 0, r[3] if r.size() > 2 else 0)
		for i in 16:
			var t := TAU * i / 16
			_point(a.lerp(b, r[0]) + (x * sin(t) + z * cos(t)) * thick * r[1], mat)
	_join(start, 16)

func _arm(bones: Array, k: int, side: float, thick: float) -> void:
	_limb(bones, k, thick, [[-0.16, 8, 1, 0.55], [-0.13, 35, 1, 0.48], [-0.07, 50, 1, 0.44], [0.06, 60, 1, 0.39], [0.27, 54], [0.44, 53], [0.74, 43], [0.88, 38], [1, 40, k + 1, 0.5], [1.08, 29, k + 1, 0.6], [1.15, 2, k + 1, 0.75]], SKIN)
	_limb(bones, k + 1, thick, [[-0.10, 8, k, 0.7], [-0.04, 34, k, 0.6], [0, 40, k, 0.5], [0.15, 44], [0.33, 40], [0.61, 30], [0.77, 27], [0.88, 29], [1, 20]], SKIN)
	if look.outfit != 2:
		var end := 0.92 if look.outfit == 3 else 0.53
		_limb(bones, k, thick, [[-0.21, 10, 1, 0.75], [-0.18, 40, 1, 0.6], [-0.11, 54, 1, 0.54], [-0.04, 62, 1, 0.5], [0.10, 67, 1, 0.32], [end - 0.17, 66], [end - 0.10, 69], [end, 64], [end, 43]], SHIRT)
		_limb(bones, k, thick, [[end - 0.11, 69], [end - 0.09, 71], [end, 68], [end + 0.01, 62]], TRIM)
	_limb(bones, k + 1, thick, [[0.54, 31], [0.55, 36], [0.75, 33], [0.78, 30]], HIDE)
	_limb(bones, k + 1, thick, [[0.62, 36], [0.64, 38], [0.66, 36]], IVORY)
	_joint(k + 1)
	var palm: Vector3 = bones[k + 1][1] * 1000.0
	var d: Vector3 = (bones[k + 1][1] - bones[k + 1][0]).normalized()
	_oval(palm, Vector3(28, 43, 39), SKIN)
	for finger in 4:
		var knuckle := palm + d * 17 + Vector3(0, 0, (finger - 1.5) * 16)
		var middle := knuckle + d * (34 - 5 * absi(finger - 1))
		var tip := middle + d * 14 + Vector3(-side * 26, 0, 0)
		_cord([knuckle, middle, tip, tip + Vector3(-side * 6, 2, 0)], [10, 9, 7, 1], SKIN)
	_cord([palm - d * 18, palm + Vector3(-side * 17, 0, 32), palm + Vector3(-side * 35, -17, 37)], [16, 14, 6], SKIN)

func _leg(bones: Array, k: int, thick: float) -> void:
	_limb(bones, k, thick, [[-0.1, 60, 0, 0.8], [0.06, 82, 0, 0.43], [0.25, 84], [0.50, 78], [0.75, 69], [0.90, 60], [1, 60, k + 1, 0.5], [1.1, 41, k + 1, 0.8]], PANTS)
	_limb(bones, k + 1, thick, [[-0.1, 48, k, 0.75], [0, 60, k, 0.5], [0.07, 56], [0.14, 62], [0.26, 65], [0.38, 59], [0.60, 52], [0.85, 40]], PANTS)
	_limb(bones, k + 1, thick, [[0.45, 61], [0.51, 63], [0.56, 57], [0.65, 52], [0.81, 47], [0.89, 51], [1, 51, k + 2, 0.5], [1.04, 49, k + 2, 0.7]], HIDE)
	_limb(bones, k + 1, thick, [[0.40, 66], [0.43, 74], [0.53, 73], [0.58, 64]], TRIM)
	_joint(k + 2)
	offset = bones[k + 2][0] * 1000.0
	_loft([[-66, 52, 117, 48], [-54, 54, 122, 48], [-27, 54, 120, 48], [-10, 51, 112, 43], [0, 49, 80, 22], [28, 46, 48, -6], [51, 38, 40, -5]], HIDE, 18)
	_loft([[-70, 50, 116, 50], [-68, 54, 122, 50], [-62, 54, 122, 50]], DARK, 18)
	offset = Vector3.ZERO

## Skull sections from chin to crown, with independent changes to jaw, cheekbones and chin.
func _face(beard: int) -> void:
	offset = HEAD
	_joint(2)
	jaw = [1.0, 1.08, 1.02, 0.85, 1.17, 0.99][look.face]
	cheeks = [1.0, 1.0, 1.07, 1.03, 1.05, 0.94][look.face]
	chin = [1.0, 1.05, 0.91, 0.95, 1.02, 1.10][look.face]
	var rows := [[-109, 2, 5, 67], [-105, 20, 22, 60], [-96, 31, 40, 49], [-82, 45, 52, 38],
		[-65, 58, 65, 28], [-47, 65, 76, 19], [-26, 71, 91, 6], [-10, 76, 98, 0], [8, 76, 100, -3],
		[27, 77, 102, -4], [50, 79, 100, -7], [82, 76, 91, -8], [110, 62, 70, -12], [128, 37, 40, -16], [134, 1, 1, -16]]
	var start := points.size()
	for row in rows.size() - 1:
		var a := _section(rows[row])
		var b := _section(rows[row + 1])
		var left := _section(rows[maxi(0, row - 1)])
		var right := _section(rows[mini(row + 2, rows.size() - 1)])
		for j in 5:
			var p := a.cubic_interpolate(b, left, right, j * 0.2)
			var center := lerpf(rows[row][3], rows[row + 1][3], j * 0.2)
			for i in 80:
				# Closer stations around the mouth and nose.
				var arc := (i / 80.0 - 0.5) * 2.0
				var t := PI * arc * (0.55 + arc * arc * 0.45)
				var x := p.y * sin(t)
				var z := center + p.z * cos(t)
				var shade := 1.0
				if cos(t) > 0.0:
					var ax := absf(x)
					var y := p.x
					z += _bump(ax - 36, y + 12, 29, 25) * 9.0     # cheekbone
					var socket := _bump(ax - 32, y - 7, 19, 10)
					z -= 6 * socket
					shade -= 0.23 * socket
					shade -= 0.09 * _bump(ax - 33, y - 18, 19, 4)
					z += 5 * _bump(ax - 32, y - 23, 24, 9)
					var width: float = [10, 8, 14, 10, 11][look.nose]
					var tip: float = [-22, -22, -23, -28, -17][look.nose]
					z += (19.0 if look.nose == 3 else 11.0) * _bump(x, y, width, 23)
					z += 21.0 * _bump(x, y - tip, width, 11)
					z += 8.0 * _bump(ax - width, y + 25, 6, 7)
					shade -= 0.42 * _bump(ax - width * 0.85, y + 29, 4, 2.7)
					shade -= 0.12 * _bump(ax - width * 1.75, y + 20, 3, 9)
					z += 4.0 * _bump(x, y + 54, 27, 14) + 4.0 * _bump(x, y + 86, 28, 10)
					shade -= 0.14 * _bump(x, y + 69, 22, 6)
				_point(Vector3(x, p.x, z), FACE, shade)
	_join(start, 80)
	for side: float in [-1.0, 1.0]:
		_eye(side)
		_ear(side)
	_mouth()
	if beard > 0: _beard(beard)
	offset = Vector3.ZERO

func _section(r: Array) -> Vector3:
	var y: float = r[0]
	var w := lerpf(jaw, cheeks, smoothstep(-85, -22, y))
	return Vector3(y * lerpf(chin, 1.0, smoothstep(-98, -66, y)), r[1] * lerpf(w, 1.0, smoothstep(-15, 44, y)), r[2])

func _bump(x: float, y: float, w: float, h: float) -> float:
	return exp(-x * x / (w * w) - y * y / (h * h))

func _eye(side: float) -> void:
	var line := []
	var lower := []
	var arch := []
	for i in 11:
		var u := i * 0.1
		var t := u * 2.0 - 1.0
		var x := 32 + 17 * t
		var y := 7 + 1.3 * t
		var z := -3.0 + 100.0 * sqrt(1.0 - pow(x / (76 * cheeks), 2.0)) - 1.5
		var shape := sin(u * PI)
		var high: float = [0, -1.0, 2.0, 4.0, 0.0][look.brow]
		var bend: float = [5, 1, 6, 9, 4][look.brow]
		line.append(Vector3(side * x, y + 7.1 * shape, z + 5 * shape))
		lower.append(Vector3(side * x, y - 5.0 * shape, z + 3.5 * shape))
		var bx := 32 + 23 * t
		arch.append(Vector3(side * bx, 25 + high + t * 0.2 + bend * sin(u * 3.0), -2.0 + 103 * sqrt(1.0 - pow(bx / (77 * cheeks), 2.0)) + 5 * shape))
	# Almond-shaped cornea and lids. The iris takes colour in survivor.gdshader.
	var start := points.size()
	for i in 11:
		var a: Vector3 = line[i]
		var b: Vector3 = lower[i]
		for j in 16:
			var t := TAU * j / 16
			var p := a.lerp(b, 0.5 + 0.5 * sin(t) * side)
			p.z += (6.0 * cos(t) - 1.0) * sin(PI * i / 10)
			_point(p, EYE)
	_join(start, 16)
	_cord(line, [0.5, 1, 1.2, 1.3, 1.3, 1.4, 1.4, 1.5, 1.6, 1.4, 0.5], LASH)
	_cord(lower, [0.1, 0.8, 1.2, 1.4, 1.5, 1.6, 1.6, 1.6, 1.4, 1.1, 0.4], SKIN, 0.8)
	var thick: float = [3.8, 4, 2.4, 3.0, 5.4][look.brow]
	_cord(arch, [1, thick * 0.83, thick, thick, thick, thick, thick, thick * 0.92, thick * 0.68, thick * 0.42, 0.25], HAIR, 0.65)

func _ear(s: float) -> void:
	var p := Vector3(77 * s, -5, -5)
	_oval(p, Vector3(14, 31, 18), SKIN, 0.9)
	_oval(p + Vector3(10 * s, 3, 4), Vector3(5, 19, 11), SKIN, 0.63)
	_cord([p + Vector3(11 * s, 13, 11), p + Vector3(13 * s, 22, 5), p + Vector3(13 * s, 16, -9),
		p + Vector3(12 * s, -4, -13), p + Vector3(10 * s, -20, -5)], [2, 4, 4, 3, 1], SKIN)
	var ring := p + Vector3(7 * s, -23, 11)
	if look.earrings > 0: _oval(ring, Vector3.ONE * 6, GOLD)
	if look.earrings == 2:
		var path := []
		var radii := []
		for i in 17:
			var a := TAU * i / 16
			path.append(ring + Vector3(sin(a) * 5 * s, 14 * (cos(a) - 1), 12 * sin(a)))
			radii.append(2.1)
		_cord(path, radii, GOLD)
	elif look.earrings == 3:
		_cord([ring, ring + Vector3(0, -17, 0)], [2, 2], GOLD)
		_oval(ring + Vector3(0, -25, 0), Vector3(7, 12, 7), GLASS)

func _mouth() -> void:
	var w: float = [26, 24, 28, 32][look.lips]
	var h: float = [4.5, 2.8, 6.0, 4.3][look.lips]
	var top := []
	var bottom := []
	var gap := []
	for i in 11:
		var u := i * 0.2 - 1.0
		var x := w * u
		var y := -54.0 + u * u * 3.0
		var z := 98.0 - 8.0 * u * u
		top.append(Vector3(x, y + h * (0.14 if i == 5 else 0.53), z))
		bottom.append(Vector3(x, y - h * 0.63, z))
		gap.append(Vector3(x, y, z + h * (1.05 - absf(u * u))))
	_cord(top, [0.2, 1.5, h * 0.66, h * 0.86, h, h * 0.75, h, h * 0.86, h * 0.66, 1.5, 0.2], LIP, 0.80)
	_cord(bottom, [0.2, 1.3, h * 0.55, h * 0.88, h, h, h, h * 0.88, h * 0.55, 1.3, 0.2], LIP)
	_cord(gap, [0.15, 0.55, 0.75, 0.9, 1.0, 1.1, 1.0, 0.9, 0.75, 0.55, 0.15], DARK)

func _beard(style: int) -> void:
	for side: float in [-1.0, 1.0]:
		_cord([Vector3(2 * side, -39, 98), Vector3(12 * side, -41, 98), Vector3(24 * side, -45, 94), Vector3(34 * side, -54, 85)], [3, 7, 6, 3], HAIR)
		if style >= 4:
			_cord([Vector3(73 * side, 6, 17), Vector3(72 * side, -29, 26), Vector3(61 * side, -60, 42),
				Vector3(41 * side, -81, 63), Vector3(0, -99, 76)], [7, 11, 16, 18, 16], HAIR)
	if style == 2: return
	var full := style == 5
	for i in 13:
		var t := i / 6.0 - 1.0
		var x := t * (51.0 if full else 23.0 if style == 3 else 37.0)
		var z := 88.0 - 0.012 * x * x
		var h := (172 if full else 129 if style == 3 else 114) - 23.0 * absf(t) + 5.0 * sin(i * 47.0)
		_cord([Vector3(x, -66, z - 4), Vector3(x, -84, z), Vector3(x * 0.83, -h + 8, z - 6), Vector3(x * 0.74, -h, z - 15)], [5, 14, 10, 1], HAIR, 0.9 + 0.13 * cos(47.0 * i))

## The cap follows an irregular hairline. Locks taper away from it in the bind pose.
func _hair(style: int) -> void:
	if style == 6: return
	_joint(2)
	offset = HEAD
	var start := points.size()
	var cropped := style == 7
	var volume := 3.0 if cropped else 13.0 if style in [4, 10] else 7.0
	for j in 15:
		var v := j / 14.0
		for i in 60:
			var a := TAU * i / 60
			var w := volume + (0.65 if cropped else 1.4) * sin(13 * a + 4 * v)
			var h := lerpf(-0.68, 0.48, smoothstep(-0.79, 0.81, cos(a)))
			h -= 0.15 * exp(-pow((absf(sin(a)) - 0.86) * 12, 2)) + 0.03 * sin(a * 6.0)
			var t := lerpf(h, PI * 0.498, v)
			var radius := (86.0 + w) * cos(t)
			_point(Vector3(radius * sin(a), (123 + w) * sin(t) + 21, (110 + w) * cos(t) * cos(a) - 7), HAIR, 0.92 + 0.07 * sin(13 * a + 4 * v))
	_join(start, 60)
	if cropped: return
	if style == 4 or style == 10:
		for i in 76:
			var h := i / 76.0
			var a := 2.4 * i
			var t := lerpf(0.2 + cos(a) * 0.32, PI * 0.5, h)
			var pos := Vector3(96 * cos(t) * sin(a), 14 + 133 * sin(t), 118 * cos(t) * cos(a) - 9)
			_oval(pos, Vector3.ONE * (20.0 + 10.0 * sin(i * 7.0)), HAIR, 1 + 0.15 * sin(i * 47), 8, 6)
		if style == 10:
			for i in 24:
				var t := i * 2.4
				_oval(Vector3(64 * sin(t), 151 + 30 * cos(i * 7), -44 + 64 * cos(t)), Vector3.ONE * 40.0, HAIR, 0.98 + 0.15 * cos(i * 13), 9, 6)
		return
	if style in [2, 9, 11]:
		for i in 29:
			var t := 1.05 + 4.18 * i / 28.0
			var end := (-104 if style == 11 else -246) + 24.0 * sin(i * 9.0)
			var p := Vector3(98 * sin(t), 0, 121 * cos(t) - 10)
			var wave := sin(i * 17.0) * 10
			_cord([p * 0.52 + Vector3(0, 105, 0), p * 0.93 + Vector3(0, 62, 0), p,
				p + Vector3(wave, end * 0.45, 8), p + Vector3(wave * 1.1, end * 0.76, 6),
				p + Vector3(0, end, -4)], [12, 16, 16, 16, 15, 10 if style == 9 else 2], HAIR, 1.0 + 0.12 * cos(i * 7))
			if style == 9 and i % 5 == 0:
				_cord([p + Vector3(wave, end * 0.55, 7), p + Vector3(wave, end * 0.55 - 13, 7)], [17, 17], GOLD)
	if style in [0, 8, 11]:
		for i in 11:
			var u := float(i) / 10.0
			var fall := 37 if style == 8 else 16 if style == 11 else 0
			_cord([Vector3(-57, 74, 46 - 76 * u), Vector3(-44, 90 + 29 * u, 73 - 85 * u),
				Vector3(-22, 101 + 36 * u, 86 - 97 * u), Vector3(3, 103 + 40 * u, 87 - 102 * u),
				Vector3(29, 97 + 38 * u, 84 - 94 * u), Vector3(53, 83 + 26 * u, 68 - 81 * u),
				Vector3(68, 66 - fall * 0.45 + 19 * u, 56 - 71 * u),
				Vector3(80, 44 - fall + 18 * u, 36 - 52 * u)], [8, 14, 16, 16, 16, 12, 8, 1], HAIR, 1.0 + 0.11 * cos(6 * i))
	if style == 1:
		_oval(Vector3(0, 36, -132), Vector3(38, 37, 32), TRIM)
		for i in 11:
			var p := Vector3(20 * sin(i * 2.4), 0, 17 * cos(i * 2.4))
			_cord([Vector3(0, 42, -136), p + Vector3(0, 19, -170), p + Vector3(8, -80, -178),
				p + Vector3(21, -188 + p.x, -155)], [16, 21, 16, 1], HAIR, 1 + 0.14 * cos(i * 17))
	if style == 3:
		_oval(Vector3(0, 136, -59), Vector3(46, 17, 47), TRIM)
		for i in 9:
			var a := TAU * i / 9
			_cord([Vector3(0, 131, -59), Vector3(sin(a) * 39, 156, cos(a) * 40 - 55), Vector3(sin(a + 0.8) * 32, 189, cos(a + 0.8) * 33 - 50),
				Vector3(0, 180, -54)], [12, 25, 24, 17], HAIR, 1.0 + 0.14 * sin(i * 4.7))
	if style == 5:
		for side: float in [-1.0, 1.0]:
			for i in 3:
				var path := []
				var radii := []
				for j in 33:
					var a := TAU * i / 3 + j * 1.1
					path.append(Vector3(side * (80 + minf(42, j * 5) + 15 * sin(a)), 58 - 9 * j, -33 + 12 * sin(a * 2) + j * 3.85))
					radii.append(13 - j * 0.12)
				_cord(path, radii, HAIR, 0.9 + i * 0.10)
			_cord([Vector3(122 * side, -217, 84), Vector3(122 * side, -229, 88)], [24, 23], GOLD)
			_cord([Vector3(122 * side, -222, 88), Vector3(122 * side, -247, 90), Vector3(113 * side, -279, 93)], [12, 17, 2], HAIR)
