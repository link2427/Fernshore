extends Node3D
## The same samples that drive the island map displace a pair of meshes per chunk.
## Keep the original half-float samples for feet and roots. No GPU readbacks or
## terrain regeneration on the main thread.

const LAND := preload("res://art/wild_land.gdshader")
const WATER := preload("res://art/wild_land_water.gdshader")
const CAVERN := preload("res://art/wild_land_cavern.gdshader")
const METRE := 26.0
const SIDE := Island.SAMPLES
const GRID := SIDE - 1
const STRIDE := Island.CHUNK / GRID
const WIDTH := Island.CHUNK / METRE
const WAVES := 8

class Tile:
	var source: Node2D
	var ground: MeshInstance3D
	var soil: ShaderMaterial
	var water: ShaderMaterial
	var canvas: CanvasTexture
	var history: Texture2D
	var fields: Image
	var heights: Image
	var below := false
	var ledges := PackedVector4Array()
	var samples := PackedVector3Array()
	var known := PackedByteArray()

	## Must match profile() in wild_land_height.gdshaderinc. Bed, stream, sea,
	## independent of time, so a tide never invalidates the cache.
	func vertex(x: int, z: int) -> Vector3:
		var i := z * SIDE + x
		if known[i]: return samples[i]
		known[i] = 1
		if below:
			samples[i] = _cavern(Vector2(x, z) * STRIDE)
			return samples[i]
		var field := fields.get_pixel(x, z)
		var y := field.r * 5.4
		if heights:
			var u := 10 + (x >> 1)
			var v := 10 + (z >> 1)
			var hill := heights.get_pixel(u, v)
			if x & 1: hill = hill.lerp(heights.get_pixel(u + 1, v), 0.5)
			if z & 1:
				var next := heights.get_pixel(u, v + 1)
				if x & 1: next = next.lerp(heights.get_pixel(u + 1, v + 1), 0.5)
				hill = hill.lerp(next, 0.5)
			var ledge := floorf(hill.r + 0.5)
			var cliff := ledge - 1.0 + smoothstep(-0.035, 0.035, hill.r - ledge)
			var rise := lerpf(hill.r - 0.5, cliff, 0.84 * smoothstep(0.052, 0.11, hill.g))
			y += maxf(rise * 1.85, rise * 0.54)
		var cut := field.b * 1.15
		samples[i] = Vector3(y - maxf(0.0, cut), y + minf(0.0, cut), 0.0)
		return samples[i]

	## Cave.picture_of has a ten-unit grid with an apron on all four sides.
	## Interpolate onto our eight-unit mesh, retaining the level of each hollow
	## so water rising after rain can be sampled without rebuilding it.
	func _cavern(at: Vector2) -> Vector3:
		if not fields: return Vector3(2.15, -1.0, -4.0)
		var uv := at / Cave.STEP + Vector2.ONE * Cave.PAD
		var f := _bilinear(fields, uv)
		var north := _bilinear(fields, uv - Vector2(0, 4)).r
		var front := smoothstep(0.0, 0.29, north - f.r)
		var wall := 1.0 - smoothstep(-0.32, 0.06, f.r)
		var y := (2.15 - front * 1.28) * wall
		for e: Vector4 in ledges:
			if e.w <= 0.0: break
			var across := smoothstep(-34.0, 0.0, minf(at.x - e.x, e.y - at.x))
			var along := smoothstep(-235.0, -39.0, at.y - e.z) * (1.0 - smoothstep(-14.0, 6.0, at.y - e.z))
			y += e.w * across * along
		var cut := f.b if _bilinear(heights, uv).a < 0.5 else -1.0
		return Vector3(y - maxf(0.0, cut), minf(0.0, cut), -f.g * 2.6)

	func _bilinear(img: Image, uv: Vector2) -> Color:
		var x := floori(uv.x)
		var z := floori(uv.y)
		var a := img.get_pixel(x, z).lerp(img.get_pixel(x + 1, z), uv.x - x)
		var b := img.get_pixel(x, z + 1).lerp(img.get_pixel(x + 1, z + 1), uv.x - x)
		return a.lerp(b, uv.y - z)

	## Follow the diagonal of the actual triangle, including on steep cliff faces.
	func sample(local: Vector2) -> Vector3:
		var x := mini(floori(local.x), GRID - 1)
		var z := mini(floori(local.y), GRID - 1)
		var u := local.x - x
		var v := local.y - z
		var b := vertex(x + 1, z)
		var c := vertex(x, z + 1)
		if u + v < 1.0:
			return vertex(x, z) * (1.0 - u - v) + b * u + c * v
		return vertex(x + 1, z + 1) * (u + v - 1.0) + b * (1.0 - v) + c * (1.0 - u)

var main: Node2D
var tiles: Dictionary[Vector2i, Tile] = {}
var grid: ArrayMesh
var plain: ImageTexture
var solid: ImageTexture
var empty: ImageTexture
var waterline := Vector2.ZERO
var rings := PackedVector4Array()
var last_steps := {}
var next_ring := 0
var foot_timer := 0.0
var elapsed := 0.0
var climate := Vector4.ZERO
var seasons := Vector4.ZERO
var breeze := Vector2.ZERO
var diver := Vector3.ZERO

func setup(game: Node2D) -> void:
	main = game
	grid = _grid()
	var flat := Image.create(1, 1, false, Image.FORMAT_RGBAH)
	flat.fill(Color(0.5, 0.0, 1.0, -1.0))
	plain = ImageTexture.create_from_image(flat)
	flat.fill(Color(-2.0, 1.0, -1.0, 0.0))
	solid = ImageTexture.create_from_image(flat)
	flat.fill(Color.TRANSPARENT)
	empty = ImageTexture.create_from_image(flat)
	rings.resize(WAVES)
	step(0.0)

func step(dt: float) -> void:
	if not main.island: return
	var shown: Dictionary = main.scenery.shown
	var below: bool = main.me != null and main.me.position.x > Cave.FROM and Island.cave != null
	if below: shown = main.mod.caves.view.shown
	for c: Vector2i in tiles.keys():
		if not is_instance_valid(tiles[c].source) or shown.get(c) != tiles[c].source:
			tiles[c].ground.queue_free()
			tiles.erase(c)
	if shown.is_empty(): return
	if below:
		waterline = Vector2(main.mod.caves.view.flood * 2.86, 0.0)
		climate = Vector4.ZERO
		breeze = Vector2.ZERO
	else:
		_read_sky()
	for c: Vector2i in shown:
		if tiles.has(c) or (not below and c.x * Island.CHUNK > 199000.0): continue
		tiles[c] = _build(c, shown[c], below)
	elapsed += dt
	if main.me:
		var here: Vector2 = main.me.position / METRE
		var dive: float = main.me.traits.get("dive", 0.0)
		diver = Vector3(here.x, here.y, move_toward(diver.z, minf(1.0, dive * 2.5), dt * 3.2))
	foot_timer -= dt
	if foot_timer <= 0.0 and main.me:
		foot_timer = 0.11
		_wakes()
	for tile: Tile in tiles.values():
		if tile.canvas and tile.history != tile.canvas.specular_texture:
			tile.history = tile.canvas.specular_texture
			tile.soil.set_shader_parameter("history", tile.history)
		for mat: ShaderMaterial in [tile.soil, tile.water]:
			mat.set_shader_parameter("waterline", waterline)
			mat.set_shader_parameter("climate", climate)
			mat.set_shader_parameter("elapsed", elapsed)
		if not below: tile.soil.set_shader_parameter("seasons", seasons)
		tile.water.set_shader_parameter("wind", breeze)
		tile.water.set_shader_parameter("diver", diver)

func _read_sky() -> void:
	var world := main.island as World3
	waterline = Vector2((world.tide + world.flood * 0.05) * 5.4, world.flood * 0.52) if world else Vector2.ZERO
	var sky: Weather = main.mod.sky
	climate = Vector4(Thing.chill, sky.rain, sky.fallen, sky.ash)
	breeze = sky.wind
	seasons = Vector4(sky._hill(0.13, 0.20), sky._hill(0.375, 0.20), sky._hill(0.63, 0.19),
			world.lava_rise if world else 0.0)

## A wake stays where the step landed, even after the animal has moved on.
func _wakes() -> void:
	var next := {}
	for id: int in main.actors:
		var actor: Actor = main.actors[id]
		var p := actor.position
		if p.distance_squared_to(main.me.position) > 640.0 * 640.0 or actor.traits.get("fly", 0.0) > 0.0: continue
		var prev: Vector2 = last_steps.get(id, p)
		if prev.distance_squared_to(p) < 9.0 * 9.0:
			next[id] = prev
			continue
		next[id] = p
		if depth_at(p) < 0.012: continue
		rings[next_ring] = Vector4(p.x / METRE, p.y / METRE, elapsed, clampf(prev.distance_to(p) / 14.0, 0.5, 1.4))
		next_ring = (next_ring + 1) % WAVES
	last_steps = next
	for tile: Tile in tiles.values():
		tile.water.set_shader_parameter("rings", rings)

func _sample(p: Vector2) -> Vector3:
	var c := Vector2i((p / Island.CHUNK).floor())
	var tile := tiles.get(c) as Tile
	if tile:
		return tile.sample((p - Vector2(c) * Island.CHUNK) / STRIDE)
	# Actors can arrive in an outer chunk before the scenery worker finishes it.
	if not main.island or p.x > 199000.0: return Vector3(0.0, -1.0, -4.0)
	var y: float = main.island.ground_height(p) * 5.4
	var cut: float = main.island.wet(p, main.island.ponds_of(c)) * 1.15
	return Vector3(y - maxf(0.0, cut), y + minf(0.0, cut), 0.0)

## Metres above sea level at rest. Water has a few centimetres of cosmetic swell.
func y_at(p: Vector2) -> float:
	var s := _sample(p)
	return maxf(s.x, maxf(s.z + waterline.x, s.y + waterline.y))

func floor_at(p: Vector2) -> float:
	return _sample(p).x

func depth_at(p: Vector2) -> float:
	var s := _sample(p)
	return maxf(0.0, maxf(s.z + waterline.x, s.y + waterline.y) - s.x)

func _build(c: Vector2i, source: Node2D, below: bool) -> Tile:
	var t := Tile.new()
	t.source = source
	t.below = below
	t.samples.resize(SIDE * SIDE)
	t.known.resize(SIDE * SIDE)
	t.soil = ShaderMaterial.new()
	t.soil.shader = CAVERN if below else LAND
	t.water = ShaderMaterial.new()
	t.water.shader = WATER
	if below:
		_subterranean(t, c)
	else:
		var s: Sprite2D = source.get_node("Ground")
		t.canvas = s.texture as CanvasTexture
		t.fields = s.get_meta("fields")
		if s.has_meta("heights"): t.heights = s.get_meta("heights")
		t.history = t.canvas.specular_texture if t.canvas else main.scenery.blank
		t.soil.set_shader_parameter("history", t.history)
		for mat: ShaderMaterial in [t.soil, t.water]:
			mat.set_shader_parameter("fields", t.canvas.diffuse_texture if t.canvas else s.texture)
			mat.set_shader_parameter("heights", t.canvas.normal_texture if t.canvas else plain)
	for mat: ShaderMaterial in [t.soil, t.water]:
		mat.set_shader_parameter("noise_tex", main.scenery.fine.get_shader_parameter("noise"))
		mat.set_shader_parameter("cells", main.scenery.fine.get_shader_parameter("cells"))
	for k: String in ["grass", "litter", "sand", "rock"]:
		t.soil.set_shader_parameter(k, main.scenery.fine.get_shader_parameter(k))
	t.water.set_shader_parameter("rings", rings)
	t.ground = MeshInstance3D.new()
	t.ground.mesh = grid
	t.ground.material_override = t.soil
	t.ground.position = Vector3(c.x * Island.CHUNK / METRE, 0.0, c.y * Island.CHUNK / METRE)
	add_child(t.ground)
	var surface := MeshInstance3D.new()
	surface.mesh = grid
	surface.material_override = t.water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.ground.add_child(surface)
	return t

func _subterranean(t: Tile, c: Vector2i) -> void:
	# CaveView streams the wall distances, crystal beds and light fields. A chunk
	# of solid rock has no floor sprite and needs only constant texture samples.
	var sprite := t.source.get_node_or_null("cave_floor") as Sprite2D
	var maps := sprite.material as ShaderMaterial if sprite else null
	if sprite:
		t.fields = t.source.get_meta("facts")
		t.heights = t.source.get_meta("kinds")
	var origin := Vector2(c) * Island.CHUNK
	for e: Dictionary in Island.cave.ledges_near(origin + Vector2(400, 400), 900.0):
		t.ledges.append(Vector4(e.left - origin.x, e.right - origin.x, e.y - origin.y, e.high * 0.39))
	t.ledges.resize(4)
	for mat: ShaderMaterial in [t.soil, t.water]:
		mat.set_shader_parameter("underground", true)
		mat.set_shader_parameter("ledges", t.ledges)
		mat.set_shader_parameter("fields", sprite.texture if sprite else solid)
		mat.set_shader_parameter("heights", maps.get_shader_parameter("kinds") if maps else empty)
		mat.set_shader_parameter("glow", maps.get_shader_parameter("glow") if maps else empty)
	t.soil.set_shader_parameter("deep", maps.get_shader_parameter("deep") if maps else 0.0)

## All chunks share the same vertex buffer. UVs hit the centres of the samples
## on both edges, including when a chunk lies west or north of the origin.
func _grid() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for z in SIDE:
		for x in SIDE:
			verts.append(Vector3(x * STRIDE / METRE, 0.0, z * STRIDE / METRE))
			norms.append(Vector3.UP)
			uvs.append(Vector2(x, z) / GRID)
			if x == GRID or z == GRID: continue
			var a := x + SIDE * z
			indices.append_array(PackedInt32Array([a, a + 1, a + SIDE, a + SIDE, a + 1, a + SIDE + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(0, -9, 0), Vector3(WIDTH, 42, WIDTH))
	return mesh
