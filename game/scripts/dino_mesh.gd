class_name DinoMesh extends RefCounted
## Cross sections in the local space of a gait. The same rig drives animal, armour, plumage and shadow.
## Each section is [centre, half width, half depth, bone or [bone, bone, blend], optional bank in radians].
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const CACHE_LIMIT := 32
const FEATHERED := ["bird", "alvarezsaur", "raptor", "troodontid", "oviraptorosaur", "ornithomimosaur", "therizinosaur"]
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
var fine := true               # more sections, so that muscles have room to show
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
	if fine and mat == 0 and sides >= 14 and sides < 30:
		sides = sides * 3 / 4 * 2
		steps += 2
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

## Muscle and bone under the hide of every kind, from its own skeleton: long bellies that swell below the upper joint
## and thin out into tendons, grooves between them, a spine between the muscles of the back, ribs, and hollows
## before the thigh. Vertices follow the bone that moves them most, so this costs little.
func flesh() -> void:
	var trunk: Array = bones[0]
	var rib: float = trunk[2]
	var middle: Vector3 = (trunk[0] as Vector3).lerp(trunk[1], 0.5)
	var plump := clade in ["sauropod", "titanosaur", "ankylosaur", "nodosaur", "stegosaur"]
	var much := 0.85 if plump else 1.4
	var moved := PackedByteArray()
	moved.resize(points.size())
	for i in points.size():
		if uv[i].x > 0.5: continue
		var w := i * 4
		var top := 0
		for k in range(1, 4): if weights[w + k] > weights[w + top]: top = k
		var id := int(which[w + top])
		if id >= bones.size(): continue
		var b: Array = bones[id]
		var a: Vector3 = b[0]
		var along: Vector3 = b[1] - a
		var long := along.length()
		var p := points[i]
		var n := normals[i]
		var d := 0.0
		if long > 0.05 and absf(along.y) > long * 0.5:      # a limb
			var way := along / long
			var t := (p - a).dot(way) / long
			var off := p - a - way * (t * long)
			var r := off.length()
			var angle := atan2(off.x * signf(a.x), off.z)
			var belly := exp(-pow((t - 0.28) / 0.30, 2.0))
			var tendon := smoothstep(0.55, 0.85, t) * smoothstep(1.15, 0.95, t)
			d = r * much * (belly * (0.085 * cos(angle * 3.0 + 0.5) - 0.05 * pow(maxf(0.0, cos(angle * 2.0 - 1.1)), 6.0)) + tendon * 0.07 * (pow(maxf(0.0, cos(angle * 2.0)), 3.0) - 0.4))
		elif absf(along.z) > long * 0.5 or id == 0:      # trunk, neck and tail
			var r := maxf(0.02, absf(p.x) if absf(n.x) > 0.7 else rib * 0.5)
			var up := smoothstep(0.35, 0.95, n.y)
			var x := absf(p.x) / rib
			d = rib * much * up * (0.036 * exp(-pow(x / 0.075, 2.0)) - 0.020 * exp(-pow((x - 0.19) / 0.08, 2.0)) + 0.024 * exp(-pow((x - 0.40) / 0.15, 2.0)))
			var side := smoothstep(0.35, 0.9, absf(n.x))
			if id == 0:
				var z := (p.z - middle.z) / rib
				var y := (p.y - middle.y) / rib
				var chest := smoothstep(0.0, 0.35, z) * smoothstep(1.35, 0.95, z)
				d += rib * much * side * chest * smoothstep(0.75, 0.35, absf(y)) * 0.014 * sin((z + y * 0.35) * 26.0)
				d -= rib * much * side * 0.055 * exp(-pow((z + 0.25) / 0.24, 2.0) - pow((y + 0.12) / 0.45, 2.0))
			else:
				d += minf(r, rib) * much * side * (0.045 * cos((p.y - a.y - along.y * clampf((p.z - a.z) / along.z, 0.0, 1.0)) / maxf(0.02, b[2]) * 4.2))
		if d == 0.0: continue
		points[i] = p + n * clampf(d, -rib * 0.11, rib * 0.11)
		moved[i] = 1
	for i in points.size(): if moved[i]: normals[i] = Vector3.ZERO
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		if not moved[a] and not moved[b] and not moved[c]: continue
		var n := (points[c] - points[a]).cross(points[b] - points[a])
		if moved[a]: normals[a] += n
		if moved[b]: normals[b] += n
		if moved[c]: normals[c] += n
	for i in points.size(): if moved[i]: normals[i] = normals[i].normalized()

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
		if m.genus != "Tyrannosaurus" and m.clade not in FEATHERED: m.flesh()
		if cache.size() >= CACHE_LIMIT: cache.erase(cache.keys()[0])
		cache[k] = m._pack()
	return cache[k]

# Earth colours only: the light of the scene turns a cool grey into blue.
# Back, flanks, belly and display colour. Fossil-based exceptions are documented in tools/cretaceous.
const COLOURS := [
	["3f3528", "84704f", "b9a684", "8a4a2c"], ["38322b", "746452", "b09d80", "885233"],
	["45342a", "8a6349", "bd9f7c", "9c6a34"], ["3a352b", "706550", "ab9d7d", "7c4a33"],
	["4a3a2b", "7d6850", "b79c78", "7f4d33"], ["382d23", "6b5640", "ac9572", "85603a"],
	["3d3726", "75694a", "ad9d76", "7c4630"], ["3f2d28", "7a5140", "b48d69", "a0622f"],
	["3a3027", "705c48", "ac9778", "7f583b"], ["4b392a", "937049", "c6af86", "713a2b"],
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
	paint.set_shader_parameter("lifelike", true)
	paint.set_shader_parameter("leather", preload("res://art/hide.png"))
	# Hide folds where this skeleton bends: [joint, reach], and the way the bone runs there
	var places := PackedVector4Array()
	var ways := PackedVector4Array()
	var bends := Pose.bones(info.rig, Pose.rest(info.rig))
	for i in range(1, mini(bends.size(), 17)):
		var bone: Array = bends[i]
		var at: Vector3 = bone[0]
		var way: Vector3 = bone[1] - at
		if way.length() < 0.04 or at.x < -0.01 or places.size() >= 8: continue
		places.append(Vector4(at.x, at.y, at.z, clampf(bone[2] * 1.7, 0.05, 0.20)))
		way = way.normalized()
		ways.append(Vector4(way.x, way.y, way.z, clampf(9.0 / maxf(0.05, bone[2]), 48.0, 130.0)))
	paint.set_shader_parameter("bend_count", places.size())
	while places.size() < 8:
		places.append(Vector4.ZERO)
		ways.append(Vector4.ZERO)
	paint.set_shader_parameter("bends", places)
	paint.set_shader_parameter("bend_ways", ways)
	var brow: Vector3 = Pose.rest(info.rig).j[1 if info.rig in ["thornwall", "longshade", "mirehorn", "bellower"] else 2]
	paint.set_shader_parameter("face", Vector4(brow.x, brow.y, brow.z, bends[0][2]))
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
	paint.set_shader_parameter("plumes", info.clade in FEATHERED or info.genus in ["Sinosauropteryx", "Yutyrannus"])
