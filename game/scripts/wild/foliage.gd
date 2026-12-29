extends Node3D
## One 3D stand for every streamed Scenery chunk. Terrain owns the height data,
## Scenery owns the seed and distribution. No second placement pass or RNG.

const PLANTS := preload("res://art/wild_flora/plants.res")
const LEAVES := preload("res://scripts/wild/flora.gdshader")
const METRE := 26.0
const WALKERS := 6
const SHADE_SIZE := 96
const TEXELS := SHADE_SIZE / Island.CHUNK

class Stand:
	var source: Node2D
	var root: Node3D
	var corner: Vector2
	var canvas: CanvasTexture
	var history: Texture2D
	var shader: ShaderMaterial
	var crops := {}
	var stages := {}
	var bare := false
	var groups: Array
	var next_group := 0
	var next_point := 0
	var beds := {}
	var falling := {}
	var climate := 0.0
	var next_check := 0.0
	var underground := false
	var shade := PackedVector4Array()
	var cover: ImageTexture
	var soil: ShaderMaterial

var main: Node2D
var land: Node3D
var stands: Dictionary[Vector2i, Stand] = {}
var elapsed := 0.0
var walkers := PackedVector4Array()
var impact := Vector4(0.0, 0.0, -1.0, 0.0)
var repaint := {}
var footprint := {}
var indexed := -1001

func setup(game: Node2D, terrain: Node3D) -> void:
	main = game
	land = terrain
	walkers.resize(WALKERS)
	step(0.0)

func step(dt: float) -> void:
	if not main.island or not main.me: return
	elapsed += dt
	var shown: Dictionary = main.scenery.shown
	for c: Vector2i in stands.keys():
		if not is_instance_valid(stands[c].source) or shown.get(c) != stands[c].source or not land.tiles.has(c):
			stands[c].root.queue_free()
			stands.erase(c)
			_dirty(c)
	if shown.is_empty(): return
	_buildings()
	var eye := Vector3(0.0, 0.8, 0.6)
	var camera := get_viewport().get_camera_3d()
	if camera: eye = camera.global_basis.z
	var sky: Weather = main.mod.sky
	var weather := Vector4(Thing.chill, sky.rain, sky.fallen, sky.ash)
	var season := Vector2(sky._hill(0.13, 0.20), sky._hill(0.63, 0.19))
	var count := _walkers()
	var nearest: Stand
	var best := INF
	var here: Vector2 = main.me.position
	for c: Vector2i in shown:
		# CaveView may still be preparing the wall and floor samples.
		if not land.tiles.has(c): continue
		if not stands.has(c): stands[c] = _plant(c, shown[c])
		var stand := stands[c]
		if stand.soil != land.tiles[c].soil:
			stand.soil = land.tiles[c].soil
			repaint[c] = true
		var centre := stand.corner + Vector2.ONE * Island.CHUNK * 0.5
		var d := here.distance_squared_to(centre)
		if elapsed >= stand.next_check:
			_fetch(stand, c)
			stand.next_check = elapsed + (0.047 if d < 720.0 * 720.0 else 0.41)
		if stand.canvas and stand.history != stand.canvas.specular_texture:
			stand.history = stand.canvas.specular_texture
			stand.shader.set_shader_parameter("history", stand.history)
		var mat := stand.shader
		mat.set_shader_parameter("eye", eye)
		mat.set_shader_parameter("weather", Vector4.ZERO if stand.underground else weather)
		mat.set_shader_parameter("wind", Vector2.ZERO if stand.underground else sky.wind)
		mat.set_shader_parameter("elapsed", elapsed)
		mat.set_shader_parameter("season", Vector2.ZERO if stand.underground else season)
		mat.set_shader_parameter("parched", 0.0 if stand.underground else main.mod.sky.parched())
		mat.set_shader_parameter("count", count)
		mat.set_shader_parameter("walkers", walkers)
		mat.set_shader_parameter("impact", impact)
		if main.mod.has("contact"): main.mod.contact.bind(mat)
		if not stand.falling.is_empty(): _falls(stand)
		if stand.next_group >= stand.groups.size(): continue
		if dt == 0.0 and d < 1100.0 * 1100.0:
			while stand.next_group < stand.groups.size(): _undergrowth(stand)
		elif d < best:
			best = d
			nearest = stand
	# Warm up grass ahead of the camera. Only one block of height samples per
	# frame when streaming. Interactable resources are present immediately.
	if nearest: _undergrowth(nearest)
	for c: Vector2i in repaint:
		if stands.has(c): _shade(c, stands[c])
	repaint.clear()

func _dirty(c: Vector2i) -> void:
	for z in range(-1, 2):
		for x in range(-1, 2):
			repaint[c + Vector2i(x, z)] = true

## Follow the construction index, including its demolition and repair updates.
## Finished decks, paths and floors clear the grass. In a shelter standing on
## dirt there should still be a little stubble along the threshold.
func _buildings() -> void:
	if not main.mod.has("build"): return
	var build: Build = main.mod.build
	if build.indexed == indexed: return
	indexed = build.indexed
	var cells := {}
	for cell: Vector2i in build.frame.covers[0]: cells[cell] = 0.77
	for cell: Vector2i in build.frame.rugs[0]: cells[cell] = 1.0
	for cell: Vector2i in build.frame.surfaces: cells[cell] = 1.0
	if cells == footprint: return
	for cell: Vector2i in footprint:
		if footprint[cell] != cells.get(cell): _dirty(main.island.chunk_of(Vector2(cell) * Buildings.CELL))
	for cell: Vector2i in cells:
		if footprint.get(cell) != cells[cell]: _dirty(main.island.chunk_of(Vector2(cell) * Buildings.CELL))
	footprint = cells

## A narrow shadow anchors each root to the exact terrain triangle. A broader
## penumbra covers the forest floor, even when the sun is behind a cloud.
## Read adjacent stands too so a trunk at a chunk edge shades both sides.
func _shade(c: Vector2i, s: Stand) -> void:
	var pixels := PackedByteArray()
	pixels.resize(SHADE_SIZE * SHADE_SIZE)
	pixels.fill(255)
	for z in range(-1, 2):
		for x in range(-1, 2):
			var other := stands.get(c + Vector2i(x, z)) as Stand
			if not other: continue
			for shade in other.shade:
				var p := (Vector2(shade.x, shade.y) - s.corner) * TEXELS - Vector2.ONE * 0.5
				var r := shade.z * METRE * TEXELS
				if p.x + r < 0 or p.y + r < 0 or p.x - r >= SHADE_SIZE or p.y - r >= SHADE_SIZE: continue
				var inv := 1.0 / (r * r)
				for j in range(maxi(0, ceili(p.y-r)), mini(SHADE_SIZE, floori(p.y+r)+1)):
					var row := (p.y-j) * (p.y-j)
					for i in range(maxi(0, ceili(p.x-r)), mini(SHADE_SIZE, floori(p.x+r)+1)):
						var d := maxf(0.0, 1.0 - ((p.x-i) * (p.x-i) + row) * inv)
						var index := j * SHADE_SIZE + i
						pixels[index] = maxi(76, roundi(pixels[index] * (1.0 - shade.w * d * d)))
	var image := Image.create_from_data(SHADE_SIZE, SHADE_SIZE, false, Image.FORMAT_R8, pixels)
	image.convert(Image.FORMAT_RG8)
	var area := Rect2(s.corner, Vector2.ONE * Island.CHUNK)
	for cell: Vector2i in footprint:
		var piece := Rect2(Vector2(cell) * Buildings.CELL, Buildings.CELL).grow(5.0)
		if area.intersects(piece):
			var low := ((piece.position - s.corner) * TEXELS).floor()
			var high := ((piece.end - s.corner) * TEXELS).ceil()
			image.fill_rect(Rect2i(low, high - low), Color(0.78, footprint[cell], 0.0))
	if s.cover:
		s.cover.update(image)
	else:
		s.cover = ImageTexture.create_from_image(image)
		s.shader.set_shader_parameter("cover", s.cover)
	s.soil.set_shader_parameter("cover", s.cover)

func _walkers() -> int:
	_walker(main.me, 0)
	var count := 1
	# Prioritise companions, then animals in close combat. Far-off wildlife
	# shouldn't perforate a forest on the other side of the view.
	for players: bool in [true, false]:
		for a: Actor in main.actors.values():
			if a == main.me or a.dead or (a.kind == "player") != players: continue
			if a.altitude() > 0.0: continue
			var r := 540.0 if players else 138.0
			if a.position.distance_squared_to(main.me.position) > r * r: continue
			_walker(a, count)
			count += 1
			if count == WALKERS: return count
	return count

func _walker(a: Actor, i: int) -> void:
	var p := a.position
	var h := 0.46 if a.dead or a.traits.get("crawl", false) or a.traits.get("down", false) else 0.9
	if a.person() and main.mod.has("build"): h += main.mod.build.feet(a)
	walkers[i] = Vector4(p.x / METRE, land.y_at(p) + h, p.y / METRE, 1.26 if i == 0 else 0.91)

func _plant(c: Vector2i, source: Node2D) -> Stand:
	var s := Stand.new()
	s.source = source
	s.corner = Vector2(c) * Island.CHUNK
	s.root = Node3D.new()
	add_child(s.root)
	s.groups = source.get_meta("decor", [])
	s.underground = Island.cave != null and Island.cave.zone(s.corner + Vector2.ONE)
	s.climate = main.island.climate(s.corner + Vector2.ONE * Island.CHUNK * 0.5)
	s.canvas = (source.get_node("Ground") as Sprite2D).texture as CanvasTexture
	s.history = s.canvas.specular_texture if s.canvas else main.scenery.blank
	s.shader = ShaderMaterial.new()
	s.shader.shader = LEAVES
	s.shader.set_shader_parameter("history", s.history)
	s.shader.set_shader_parameter("corner", s.corner / METRE)
	s.shader.set_shader_parameter("noise_tex", main.scenery.fine.get_shader_parameter("noise"))
	if main.island is World3:
		for mark: Dictionary in main.island.marks_in(c):
			var stones: bool = mark.kind == "stones"
			var name_key: String = "mark_stone" if stones else "mark_" + mark.kind
			var group := PackedFloat32Array()
			for k in (9 if stones else 1):
				var p: Vector2 = mark.pos
				if stones: p += Vector2.from_angle(k * TAU / 9.0) * Vector2(170.0, 128.0)
				_append(group, p, land.floor_at(p), 1.0, k * 1.25, Color.WHITE, s.climate)
			_batch(s, name_key, group)
	return s

func _undergrowth(s: Stand) -> void:
	var group: Array = s.groups[s.next_group]
	var key: String = group[0]
	if key == "understory":
		_colonies(s, group[1])
		return
	s.next_group += 1
	if not PLANTS.has_meta(key): return
	var source: PackedFloat32Array = group[1]
	if source.is_empty(): return
	var rows := PackedFloat32Array()
	var floating := key.begins_with("lily")
	for i in range(0, source.size(), 12):
		var p := s.corner + Vector2(source[i + 3], source[i + 7])
		var height: float = land.y_at(p) if floating else land.floor_at(p)
		var tint := Color(source[i + 8], source[i + 9], source[i + 10])
		var facing := fposmod(p.x * 0.131 + p.y * 0.78, TAU)
		_append(rows, p, height, source[i], facing, tint, s.climate, true)
	_batch(s, key, rows, false)

## The atlas and the 3D beds share a world seed. Decode the canopy species,
## companion, crown width and exposure from each Understory.plant record.
## Build only part of a large bed per frame when approaching a new region.
func _colonies(s: Stand, points: PackedFloat32Array) -> void:
	var limit := mini(points.size(), s.next_point + Understory.STRIDE * 440)
	for i in range(s.next_point, limit, Understory.STRIDE):
		var p := s.corner + Vector2(points[i + 3], points[i + 7])
		var species := floori(points[i + 8])
		var form := floori((points[i + 8] - species) * Understory.FORMS)
		var neighbour := int(points[i + 9])
		var pair := species * 16 + neighbour
		var bed: PackedFloat32Array = s.beds.get_or_add(pair, PackedFloat32Array())
		var floating := species in [Understory.LILY, Understory.WATER_FERN]
		var y: float = land.y_at(p) if floating else land.floor_at(p)
		var size := points[i] * points[i + 10] / METRE
		var phase := float(form) / Understory.FORMS
		var tint := Color(0.95 + phase * .13, 1.0, 1.08 - phase * .16) * points[i + 11]
		_append(bed, p, y, size, phase * TAU, tint, s.climate, true, 0.89 + phase * 0.22)
	s.next_point = limit
	if limit < points.size(): return
	for pair: int in s.beds:
		_batch(s, "stand%d_%d" % [pair / 16, pair % 16], s.beds[pair], false)
	s.beds.clear()
	s.next_point = 0
	s.next_group += 1

func _stage(id: int, t: Dictionary, spot: Thing) -> int:
	# Scenery adds Thing nodes in batches. Acquire the final biome tint
	# when its node arrives even if the amount of growth stayed the same.
	var flags := roundi(spot.dry * 16.0) if spot else 50
	if t.kind == "tree" and main.island.felled(id): flags += 20
	if main.mod.nature.dead.has(id): flags += 60
	return t.left * 100 + flags

## Track growth, harvest, drought, new seedlings and winter dormancy. Only the
## interactive batches in an affected chunk change. Ground cover is immutable.
func _fetch(s: Stand, c: Vector2i) -> void:
	var ids: Array = main.island.in_chunk.get(c, [])
	var changed := ids.size() != s.stages.size() or s.bare != Thing.bare
	for id: int in ids:
		var t: Dictionary = main.island.things[id]
		var spot := main.spots.get(id) as Thing
		var stage := _stage(id, t, spot)
		if s.stages.get(id) == stage: continue
		if s.stages.has(id) and s.stages[id] / 100 > t.left:
			impact = Vector4(t.pos.x / METRE, t.pos.y / METRE, elapsed, 0.32 if t.kind == "tree" else 0.12)
			if t.kind == "tree" and t.left <= 0 and spot and spot.motion and spot.motion.crown:
				_fell(s, id, t, spot)
		changed = true
	if not changed: return
	s.stages.clear()
	s.bare = Thing.bare
	var groups := {}
	var shade := PackedVector4Array()
	for id: int in ids:
		var t: Dictionary = main.island.things[id]
		var spot := main.spots.get(id) as Thing
		s.stages[id] = _stage(id, t, spot)
		var look: int = t.get("look", absi(id * 7919 + id / 7))
		var dead: bool = main.mod.nature.dead.has(id)
		# The most it has ever had is its size. What has been picked since then is missing, not smaller
		var most: int = maxi(t.get("grown", 0 if t.has("sown") else int(Items.THINGS[t.kind].left)), maxi(1, t.left))
		t.grown = most
		var taken := 0 if t.kind == "tree" else clampi(ceili(7.0 * (1.0 - float(t.left) / most)), 0, 7)
		var key := _key(t, look, main.island.felled(id), dead)
		if key.is_empty() or not PLANTS.has_meta(key): continue
		if not groups.has(key): groups[key] = PackedFloat32Array()
		var tint := spot.own_colour if spot else Color.WHITE
		var b: int = t.get("biome", -1)
		var size := 0.9 + (look % 29) / 100.0
		var spread := 1.0
		match t.kind:
			"tree":
				size = (0.80 + (look % 41) / 100.0) * (0.62 if b == World3.ALPINE else 1.0)
				spread = 0.87 + (look / 41 % 27) / 100.0
				if t.left == 0 and b == World3.REDWOOD and t.has("solid"): size *= 1.77 if main.island.felled(id) else 1.4
			"rock":
				size = (0.62 + 0.095 * most) * (0.9 + (look % 23) / 100.0)
				if b in [World3.BADLANDS, World3.VOLCANO, World3.GLACIER] and look % 5 == 0: size *= 1.35
			"bush": pass
			_: if t.left == 0 and s.underground: size *= 0.88
		if t.has("sown"): size *= 0.42 + 0.58 * most / Items.THINGS[t.kind].left
		var angle := TAU * (look % 991) / 991.0
		var y: float = land.y_at(t.pos) - 0.031 if t.kind == "cave_fish" else land.floor_at(t.pos)
		var flattens: bool = t.left <= 0 or t.kind in ["tuft", "bush", "reed", "bamboo", "mushroom"] or t.kind.begins_with("herb_")
		_append(groups[key], t.pos, y, size, angle, tint, 0.0 if s.underground else t.climate, flattens, spread, 1 + roundi(16.0 * spot.dry) if spot and Nature.is_plant(t.kind) else 0, taken)
		var r := 0.59
		if t.kind == "tree":
			if t.left > 0 and not dead: shade.append(Vector4(t.pos.x, t.pos.y, 2.13 * size, 0.29))
			r = 0.92
		elif t.kind in ["rock", "bush", "giantcap"]: r = 1.08
		if t.kind != "cave_fish": shade.append(Vector4(t.pos.x, t.pos.y, r * size, 0.55))
	if s.shade != shade:
		s.shade = shade
		_dirty(c)
	for key: String in s.crops.keys():
		if not groups.has(key):
			s.crops[key].queue_free()
			s.crops.erase(key)
	for key: String in groups:
		s.crops[key] = _batch(s, key, groups[key], true, s.crops.get(key))

## Follow the same timed fall as the hit sound, landing event and log. Loaded
## saves have no live motion so a stump never replays the felling animation.
func _fell(s: Stand, id: int, t: Dictionary, spot: Thing) -> void:
	if s.falling.has(id): return
	var rows := PackedFloat32Array()
	var size := spot._tree_scale() * (0.565 if spot.sown else 1.0)
	_append(rows, Vector2.ZERO, 0.0, size, TAU * (spot.look % 991) / 991.0, spot.art.modulate, t.climate,
			false, 0.87 + (spot.look / 41 % 27) / 100.0)
	var key := _tree(t, spot.look)
	var tree := _batch(s, key, rows)
	tree.material_override = s.shader.duplicate()
	s.falling[id] = tree

func _falls(s: Stand) -> void:
	for id: int in s.falling.keys():
		var tree := s.falling[id] as MultiMeshInstance3D
		var spot := main.spots.get(id) as Thing
		if not spot or not spot.motion or not spot.motion.crown or spot.left > 0:
			tree.queue_free()
			s.falling.erase(id)
			continue
		var motion := spot.motion
		var age := motion.age - motion.duration
		var dir := motion.away
		var angle := 0.5 * sinh(asinh(PI) * minf(1.0, motion.age / motion.duration))
		if age >= 0.0: angle = PI * 0.5 - 0.11 * exp(-8.0 * age) * absf(sin(16.0 * age))
		var p := spot.position
		var ground: float = land.floor_at(p)
		var rise: float = land.floor_at(p + dir * 66.0) - ground
		angle -= clampf(atan2(rise, 66.0 / METRE), -0.45, 0.45) * sin(angle)
		tree.position = Vector3(p.x / METRE, ground + 0.23 * sin(angle), p.y / METRE)
		tree.basis = Basis(Vector3(dir.y, 0.0, -dir.x), angle)
		var mat := tree.material_override as ShaderMaterial
		mat.set_shader_parameter("elapsed", elapsed)
		mat.set_shader_parameter("walkers", walkers)
		mat.set_shader_parameter("dissolve", smoothstep(0.03, 0.66, age))

func _tree(t: Dictionary, look: int) -> String:
	var biome: int = t.get("biome", -1)
	var sort := "conifer"
	if biome >= 0: sort = World3.tree_of(biome, look, t.climate)
	elif t.climate > 0.36: sort = "conifer_snow"
	elif look % 100 < clampf(34.0 - t.climate * 260.0, 0.0, 92.0): sort = "leafy"
	var options: Array = Thing.CANOPY[sort]
	var crown: String = options[look / 100 % options.size()]
	if crown.begins_with("conifer_snow"): return "conifer" + crown.right(1)
	if crown.begins_with("leafy"): return "treefern" + crown.right(1)
	if Thing.bare and Art.family(crown) in ["ginkgo", "archaeanthus"]: return "bare" + crown.right(1)
	return crown

func _key(t: Dictionary, look: int, felled := false, dead := false) -> String:
	if Island.cave and Island.cave.zone(t.pos):
		if Caves.ORES.has(t.kind):
			return "cave_%s%d" % [Caves.ORES[t.kind], look % 2] if t.left > 0 else "cave_spent"
		if t.kind in ["stalagmite", "giantcap", "glowcap", "bones", "crystal", "icespike"]:
			if t.left <= 0: return "cave_stub" if t.kind in ["giantcap", "glowcap", "icespike"] else "cave_spent"
			return "cave_%s%d" % [t.kind, look % (2 if t.kind == "icespike" else 3)]
		if t.kind == "cave_fish": return "cave_fish%d" % (look % 2) if t.left > 0 else ""
	if dead and t.kind != "tree": return ""
	match t.kind:
		"tree":
			if t.left <= 0 or dead: return ("stump" if felled else "bare") + str(look % 3)
			return _tree(t, look)
		"bush": return "bush%d_%d" % [look % 3, clampi(t.left, 0, 3)]
		"rock": return "rock%d" % (look % 4)
		"tuft": return "tuft%d" % (look % 3)
		"resin", "honey": return t.kind if t.left > 0 else "stump0"
		_:
			if t.kind.begins_with("herb_"): return t.kind if t.left > 0 else "blades0"
			if t.left > 0 and World3Kinds.LOOKS.has(t.kind): return t.kind + str(look % 2)
	return ""

## GL needs an explicit instance colour when using custom data. Keep white
## between the three transform rows and the four custom floats.
## The half-scale colour leaves room for warm, over-white biome tints.
## Red and green also carry how far this plant has withered, 1 fresh to 17 dead, above the colour.
## Green also holds how much has been picked or broken off, in sevenths.
## 0 is ground cover, which follows the drought of the land.
func _append(rows: PackedFloat32Array, p: Vector2, height: float, size: float, angle: float, tint: Color, climate: float, flattens := false, spread := 1.0, wither := 0, taken := 0) -> void:
	var x := cos(angle) * size * spread
	var z := sin(angle) * size * spread
	rows.append_array([x, 0.0, z, p.x / METRE, 0.0, size, 0.0, height, -z, 0.0, x, p.y / METRE,
		1.0, 1.0, 1.0, 1.0, minf(tint.r * 0.5, 0.95) + (wither >> 1), minf(tint.g * 0.5, 0.95) + (wither & 1) + taken * 2, tint.b * 0.5, clampf(climate, -0.99, 0.99) * 0.25 + (0.75 if flattens else 0.25)])

func _batch(s: Stand, key: String, rows: PackedFloat32Array, shadow := true, current: MultiMeshInstance3D = null) -> MultiMeshInstance3D:
	if not current:
		current = MultiMeshInstance3D.new()
		current.name = key
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.use_colors = true
		mesh.mesh = PLANTS.get_meta(key)
		current.multimesh = mesh
		current.material_override = s.shader
		current.extra_cull_margin = 0.52
		if not shadow: current.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.root.add_child(current)
	var batch := current.multimesh
	if batch.instance_count != rows.size() / 20: batch.instance_count = rows.size() / 20
	batch.buffer = rows
	return current
