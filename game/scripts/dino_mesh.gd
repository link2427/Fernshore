class_name DinoMesh extends RefCounted
## Cross sections in the local space of a gait. The same rig drives animal, armour, plumage and shadow.
## Each section is [centre, half width, half depth, bone or [bone, bone, blend], optional bank in radians].
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const CACHE_LIMIT := 32
static var cache := {}
static var circles := {}

var kind: String
var rig: String
var clade: String
var genus: String
var seed_value: int
var length_m: float
var j: PackedVector3Array
var bones: Array
var proportions := Vector3.ONE
var points := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()
var which := PackedFloat32Array()
var weights := PackedFloat32Array()
var shadow := PackedInt32Array()

func _init(k: String) -> void:
	var info := Species.of(k)
	kind = k
	rig = info.rig
	clade = info.clade
	genus = info.genus
	seed_value = absi(hash(info.name))
	length_m = info.length_m
	var rest := Pose.rest(rig)
	j = rest.j
	bones = Pose.bones(rig, rest)

func start(i: int) -> Vector3: return bones[i][0]
func end(i: int) -> Vector3: return bones[i][1]

static func _circle(n: int) -> PackedVector2Array:
	if not circles.has(n):
		var ring := PackedVector2Array()
		for i in n: ring.append(Vector2.from_angle(TAU * i / n))
		circles[n] = ring
	return circles[n]

## Blend only along the spine of the loft, so the whole circumference turns as one.
static func _blend(bone: Variant) -> Vector4:
	if bone is Array: return Vector4(bone[0], bone[1], 1.0 - bone[2], bone[2])
	return Vector4(bone, 0.0, 1.0, 0.0)

func _bind(sides: int, mat: int, a: Vector4, b: Vector4, t: float) -> void:
	var i := which.size()
	which.resize(i + sides * 4)
	weights.resize(i + sides * 4)
	var w := Vector4(a.z * (1.0 - t), a.w * (1.0 - t), b.z * t, b.w * t)
	for n in sides:
		which[i] = a.x
		which[i + 1] = a.y
		which[i + 2] = b.x
		which[i + 3] = b.y
		weights[i] = w.x
		weights[i + 1] = w.y
		weights[i + 2] = w.z
		weights[i + 3] = w.w
		uv.append(Vector2(mat, 1.0))
		i += 4

func _stitch(first: int, rings: int, sides: int, mat: int) -> void:
	var offset := indices.size()
	var last := first + (rings - 1) * sides
	for i in range(first, last, sides):
		for n in sides:
			var a := i + n
			var b := i + (n + 1) % sides
			indices.append(a)
			indices.append(a + sides)
			indices.append(b)
			indices.append(b)
			indices.append(a + sides)
			indices.append(b + sides)
	for n in range(1, sides - 1):
		indices.append(first)
		indices.append(first + n)
		indices.append(first + n + 1)
		indices.append(last)
		indices.append(last + n + 1)
		indices.append(last + n)
	# Small insets are inside the projected silhouette. Only every second meridian casts a shadow.
	if mat == 9 or mat > 10: return
	if sides < 10 or sides % 2 == 1:
		shadow.append_array(indices.slice(offset))
		return
	for i in range(first, last, sides):
		for n in range(0, sides, 2):
			var a := i + n
			var b := i + (n + 2) % sides
			shadow.append(a)
			shadow.append(a + sides)
			shadow.append(b)
			shadow.append(b)
			shadow.append(a + sides)
			shadow.append(b + sides)

func loft(rows: Array, mat := 0, sides := 16, steps := 3) -> void:
	var first := points.size()
	var rings := (rows.size() - 1) * steps + 1
	var path := PackedVector3Array()
	var radii := PackedVector2Array()
	var bank := PackedFloat32Array()
	var circle := _circle(sides)
	for q in rings:
		var i := mini(q / steps, rows.size() - 2)
		var t := float(q - i * steps) / steps
		var a: Array = rows[maxi(0, i - 1)]
		var b: Array = rows[i]
		var c: Array = rows[i + 1]
		var d: Array = rows[mini(rows.size() - 1, i + 2)]
		path.append((b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], t))
		var r := Vector2(b[1], b[2]).cubic_interpolate(Vector2(c[1], c[2]), Vector2(a[1], a[2]), Vector2(d[1], d[2]), t)
		radii.append(r.max(Vector2(0.00005, 0.00005)))
		bank.append(lerpf(b[4] if b.size() > 4 else 0.0, c[4] if c.size() > 4 else 0.0, t))
		_bind(sides, mat, _blend(b[3]), _blend(c[3]), t)
	var x := Vector3.RIGHT
	for q in rings:
		var axis := (path[mini(q + 1, rings - 1)] - path[maxi(0, q - 1)]).normalized()
		if axis.is_zero_approx(): axis = Vector3.BACK
		var right := Vector3.RIGHT.slide(axis)
		if right.length_squared() < 0.005: right = x.slide(axis)
		if right.length_squared() < 0.005: right = Vector3.UP.slide(axis)
		right = right.normalized()
		x = -right if x.dot(right) < 0.0 else right
		var width := x.rotated(axis, bank[q])
		var depth := axis.cross(width)
		for p in circle:
			points.append(path[q] + width * (p.x * radii[q].x) + depth * (p.y * radii[q].y))
	for q in rings:
		var row := first + q * sides
		for n in sides:
			var side := points[row + (n + 1) % sides] - points[row + (n + sides - 1) % sides]
			var along := points[row + n + (sides if q < rings - 1 else 0)] - points[row + n - (sides if q > 0 else 0)]
			normals.append(side.cross(along).normalized())
	_stitch(first, rings, sides, mat)

## Raises or lowers the surface made since `first` along its normals, by height.call(point, normal).
func sculpt(first: int, height: Callable) -> void:
	for i in range(first, points.size()): points[i] += normals[i] * float(height.call(points[i], normals[i]))
	for i in range(first, points.size()): normals[i] = Vector3.ZERO
	var from := indices.size()
	while from > 0 and indices[from - 1] >= first: from -= 1
	for i in range(from, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var n := (points[c] - points[a]).cross(points[b] - points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in range(first, points.size()): normals[i] = normals[i].normalized()

func egg(center: Vector3, radii: Vector3, bone: Variant, mat := 0, rotation := Vector3.ZERO, sides := 12) -> void:
	var first := points.size()
	var rings := maxi(5, sides / 2 + 1)
	var basis := Basis.from_euler(rotation)
	var circle := _circle(sides)
	var b := _blend(bone)
	_bind(rings * sides, mat, b, b, 0.0)
	var inv := Vector3.ONE / radii.max(Vector3.ONE * 0.00001)
	for i in rings:
		var y := lerpf(-PI * 0.499, PI * 0.499, float(i) / (rings - 1))
		var c := cos(y)
		var s := sin(y)
		for p in circle:
			var dir := Vector3(p.x * c, s, -p.y * c)
			points.append(center + basis * (dir * radii))
			normals.append(basis * (dir * inv).normalized())
	_stitch(first, rings, sides, mat)

func spike(a: Vector3, b: Vector3, r: float, bone: Variant, mat := 2, bend := Vector3.ZERO) -> void:
	loft([[a, r, r, bone], [a.lerp(b, 0.5) + bend, r * 0.59, r * 0.59, bone], [b, r * 0.015, r * 0.015, bone]], mat, 8, 2 if not bend.is_zero_approx() else 1)

func eye(center: Vector3, r: float, bone: Variant, side: float) -> void:
	var out := Vector3.RIGHT * side * r
	egg(center - out * 0.16, Vector3(0.78, 1.24, 1.52) * r, bone, 5)
	egg(center, Vector3(0.85, 0.96, 1.12) * r, bone, 9)
	egg(center + out * 0.42, Vector3(0.52, 0.79, 0.79) * r, bone, 11)
	egg(center + out * 0.81, Vector3(0.20, 0.53, 0.49) * r, bone, 12)
	egg(center + out * 0.99 + Vector3(0, 0.29, 0.17) * r, Vector3.ONE * r * 0.115, bone, 13, Vector3.ZERO, 6)

func _pack() -> Dictionary:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = which
	arrays[Mesh.ARRAY_CUSTOM1] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var full := ArrayMesh.new()
	full.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
	var bounds := full.get_aabb()
	var simple := ArrayMesh.new()
	arrays[Mesh.ARRAY_INDEX] = shadow
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TEX_UV] = null
	simple.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, FORMAT)
	full.custom_aabb = bounds.grow(1.0)
	simple.custom_aabb = full.custom_aabb
	return {"shape": full, "shadow": simple, "bounds": bounds, "proportions": proportions}

static func model(k: String) -> Dictionary:
	if not cache.has(k):
		var m := DinoMesh.new(k)
		match m.clade:
			"ceratopsid", "ceratopsian", "sauropod", "titanosaur", "ankylosaur", "nodosaur", "stegosaur": Quadrupeds.build(m)
			"ornithopod", "iguanodont", "pachycephalosaur", "hadrosaur", "lambeosaur", "other": Ornithopods.build(m)
			"bird", "alvarezsaur", "oviraptorosaur", "ornithomimosaur", "therizinosaur": Plumage.build(m)
			_: Theropods.build(m)
		if cache.size() >= CACHE_LIMIT: cache.erase(cache.keys()[0])
		cache[k] = m._pack()
	return cache[k]

# Back, flanks, belly and display colour. Fossil-based exceptions are documented in tools/cretaceous.
const COLOURS := [
	["34352c", "897953", "d6c69c", "b25a36"], ["282b2d", "706f64", "c9bd9f", "c76737"],
	["3b302a", "926349", "dbbe90", "d39742"], ["262d2c", "59716a", "c5bb97", "ad5033"],
	["392f28", "79654a", "d0ac7f", "99523a"], ["252828", "5f5a50", "c6bda5", "bf8c42"],
	["34332a", "717650", "c0b386", "a0462b"], ["302425", "814b38", "c99d6b", "d8873f"],
	["202730", "51616c", "bdc0b1", "b17539"], ["382b23", "ac7844", "e4ce9f", "80392a"],
]
const PIGMENT := {
	"Borealopelta": ["522b20", "9f5836", "d7b988", "b97743"],
	"Sinosauropteryx": ["6a331c", "b66633", "f2d9ae", "c28147"],
	"Microraptor": ["10131a", "232c38", "2c3543", "395472"],
	"Tyrannosaurus": ["40342a", "836b50", "b8a283", "7d4430"],
	"Psittacosaurus": ["473326", "85664d", "dbbe94", "ae7248"],
}

static func colour(paint: ShaderMaterial, kind_name: String) -> void:
	var info := Species.of(kind_name)
	var h := absi(hash(info.name))
	var palette: Array = PIGMENT.get(info.genus, COLOURS[h % COLOURS.size()])
	var keys := ["dorsal", "hide", "belly", "accent"]
	for i in 4:
		var c := Color.from_string(palette[i], Color.WHITE)
		paint.set_shader_parameter(keys[i], Vector3(c.r, c.g, c.b))
	paint.set_shader_parameter("pattern", h / 41 % 4)
	paint.set_shader_parameter("phase", float(h % 997) * 0.1)
	paint.set_shader_parameter("lifelike", info.genus == "Tyrannosaurus")
	paint.set_shader_parameter("sheen", info.genus == "Microraptor")
	var rest := Pose.rest(info.rig)
	paint.set_shader_parameter("hip", rest.j[0].y)
	# Approximate the shaded recesses between overlapping limbs and along the throat.
	var masses := PackedVector4Array()
	var skeleton := Pose.bones(info.rig, rest)
	for i in 12:
		var bone: Array = skeleton[i]
		var middle: Vector3 = bone[0].lerp(bone[1], 0.5)
		masses.append(Vector4(middle.x, middle.y, middle.z, bone[2] * (1.0 if i else 1.24)))
	paint.set_shader_parameter("masses", masses)
	paint.set_shader_parameter("plumes", info.clade in ["bird", "alvarezsaur", "raptor", "troodontid", "oviraptorosaur", "ornithomimosaur", "therizinosaur"] or info.genus in ["Sinosauropteryx", "Yutyrannus"])
