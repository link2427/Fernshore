class_name Understory extends RefCounted
## One seed point grows a little stand. The GPU draws all twenty plants from
## a shared mesh, with only a single transform and four numbers per stand.

const COUNT := 20
const FORMS := 20
const STRIDE := 12
enum { CLUBMOSS, QUILLWORT, FORK, FERN, CYCAD, HORSETAIL, WATER_FERN, LILY,
	MOSS, BROADLEAF, BLOOM, ZAMIOID, BRACKEN, CONIFER, GINKGO, MAIDENHAIR }
const WIDTH := [0.65, 0.78, 1.05, 1.80, 2.10, 1.60, 0.78, 1.15, 0.65, 1.45, 0.95, 1.25, 0.85, 1.45, 1.45, 1.0]
const SHADE := [FERN, FERN, MAIDENHAIR, GINKGO, BROADLEAF, CONIFER, FORK]
const WARM := [FERN, CYCAD, CYCAD, MAIDENHAIR, BROADLEAF, FORK]
const WET := [QUILLWORT, HORSETAIL, FORK, MAIDENHAIR]
const OPEN := [CLUBMOSS, FORK, MOSS, CLUBMOSS, FORK, BRACKEN]
const COLD := [MOSS, CLUBMOSS, MOSS, CONIFER, FORK]

static func species(kind: String, b: int, cold: float, roll: int) -> int:
	match kind:
		"flower": return BLOOM
		"lily": return LILY if roll % 3 == 0 else WATER_FERN
		"cattail": return HORSETAIL
		"dryblade": return ZAMIOID if roll % 4 == 0 else BRACKEN
	if b in [World3.SNOW, World3.ALPINE]: return COLD[roll % COLD.size()]
	if b in [World3.SWAMP, World3.MANGROVE, World3.SPRINGS]: return WET[roll % WET.size()]
	if kind == "fern":
		var kinds := WARM if cold < -0.08 or b == World3.BAMBOO else SHADE
		return kinds[roll % kinds.size()]
	if cold < -0.24 and roll % 3 == 0: return BRACKEN
	return OPEN[roll % OPEN.size()]

static func plant(list: PackedFloat32Array, at: Vector2, kind: String, biome: int, cold: float, size: float, light: float, patch: float) -> void:
	var seed := absi(hash(at))
	var row := species(kind, biome, cold, seed)
	var small := CLUBMOSS if patch > 0.0 else MOSS
	if kind in ["lily", "cattail"]: small = WATER_FERN
	elif row in [HORSETAIL, QUILLWORT]: small = QUILLWORT
	elif row in [BRACKEN, ZAMIOID] or cold < -0.22: small = BRACKEN
	elif patch > 0.19: small = FORK
	var wide: float = WIDTH[row] * Art.M
	if kind == "blades":
		wide *= 0.55 + smoothstep(-0.16, 0.28, patch) * 0.75
		if row in [CONIFER, HORSETAIL]: wide *= 0.68
	if kind == "fern" and biome in [World3.WOODS, World3.BAMBOO, World3.REDWOOD]: wide *= 1.24
	light *= (0.78 if kind == "blades" else 0.98) + patch * 0.24
	# Custom data is row, companion row, crown width and exposure. The
	# fractional part of the row selects one of the twenty models.
	var form := row + (seed / 23 % FORMS + 0.5) / FORMS
	list.append_array([size, 0.0, 0.0, at.x, 0.0, size, 0.0, at.y, form, small, wide, light])

static func stand() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in COUNT:
		# Give culling a conservative bound. The vertex shader distributes the
		# small companions around the last, tallest plant of each stand.
		for q: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			vertices.append((q - Vector2(0.5, 0.65)) * 88.0)
			uv.append(q + Vector2(i * 2, 0))
		for j: int in [0, 1, 2, 2, 3, 0]: indices.append(i * 4 + j)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func dressed(snow: int) -> ShaderMaterial:
	var key := "understory%d" % snow
	if not Thing.looks.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/understory.gdshader")
		m.set_shader_parameter("snow", snow / 3.0)
		m.set_shader_parameter("noise", load("res://art/noise.png"))
		Thing.looks[key] = m
	return Thing.looks[key]
