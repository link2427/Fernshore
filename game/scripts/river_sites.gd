extends Node3D
## Attach the surveyed structures to the same physical water surface as the
## boats. A turning wheel reads current from the simulation, even on a guest.

const Timber := preload("res://scripts/river_timber.gd")
const WORKS := ["dam", "sluice", "waterwheel", "weir"]
var main: Node2D
var flow: RiverFlow
var meshes := {}
var sites := {}
var ghost: Node3D
var good: StandardMaterial3D
var bad: StandardMaterial3D
var timer := 0.0

func _init(game: Node2D, chart: RiverFlow) -> void:
	main = game
	flow = chart
	good = _tint(Color("74e6b494"))
	bad = _tint(Color("f7754dba"))

func _tint(c: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func _mesh(kind: String, sideways: bool, count: int, material: Material = null) -> MeshInstance3D:
	var key := "%s_%d_%d" % [kind, int(sideways), count]
	if not meshes.has(key):
		var shop := Timber.new()
		meshes[key] = shop.generate(kind, Timber.CELL if sideways else 2.0, count)
	var model := MeshInstance3D.new()
	model.mesh = meshes[key]
	if material:
		model.material_override = material
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model

func _site(kind: String, sideways: bool, count: int, material: Material = null) -> Node3D:
	var root := Node3D.new()
	root.name = kind
	if sideways: root.rotation.y = -PI * 0.5
	root.add_child(_mesh(kind, sideways, count, material))
	if kind == "waterwheel":
		var blades := _mesh("runner", sideways, 0, material)
		blades.position.y = 0.69
		root.add_child(blades)
	if kind == "sluice": root.add_child(_mesh("leaf", sideways, 0, material))
	add_child(root)
	return root

func _align(c: Vector2i, kind: String) -> bool:
	# Gates align with adjacent dams, then across the channel. Use the bed
	# survey in a still reach to avoid rotating a stalled or frozen wheel.
	var wall := Vector2i.ZERO
	var water := Vector2i.ZERO
	for step: Vector2i in RiverFlow.DIR:
		var d: Dictionary = flow.cells.get(c + step, {})
		if d.is_empty(): continue
		if kind in ["dam", "sluice"] and d.kind in ["dam", "sluice"]: wall += step.abs()
		if d.natural or d.kind != "" or d.water > RiverFlow.WET: water += step.abs()
	if wall.x != wall.y: return wall.y > wall.x
	if water.x != water.y: return water.x > water.y
	var course: Vector2 = flow.cells.get(c, {}).get("course", Vector2.ZERO)
	return absf(course.x) > absf(course.y)

func _refresh() -> void:
	var old := sites.duplicate()
	for c: Vector2i in flow.works:
		var d: Dictionary = flow.cells.get(c, {})
		if d.get("kind", "") not in WORKS or d.p.distance_squared_to(main.me.position) > 1250.0 * 1250.0: continue
		var across := _align(c, d.kind)
		var catch_count := clampi(floori(d.fish), 0, 3) if d.kind == "weir" else 0
		old.erase(c)
		var tag := [d.kind, across, catch_count]
		var model: Node3D = sites.get(c)
		if model and model.get_meta("tag") != tag:
			model.queue_free()
			model = null
		if not model:
			model = _site(d.kind, across, catch_count)
			model.set_meta("tag", tag)
			model.set_meta("speed", 0.0)
			sites[c] = model
			if d.kind == "sluice" and d.open: model.get_child(1).position.y = 0.81
		model.position = main.wild.ground(d.p)
		if d.kind in ["dam", "sluice"]:
			# Only the leaf moves when the gate opens. Undo the surveyed
			# bank cut and let the terrain catch up for two refreshes.
			var cut: float = d.bed - d.base + d.silt
			var grade: float = main.wild.terrain.floor_at(d.p) - cut
			var previous: float = model.get_meta("candidate", INF)
			if absf(previous - grade) < 0.10: model.set_meta("bank", grade)
			model.set_meta("candidate", grade)
			model.position.y = model.get_meta("bank", model.position.y)
		if d.kind == "waterwheel":
			var rate: float = (d.flow.x if across else -d.flow.y)
			if is_zero_approx(rate): rate = d.flow.y if across else d.flow.x
			model.set_meta("speed", signf(rate) * flow.power(d.p) * 2.8)
	for c: Vector2i in old:
		old[c].queue_free()
		sites.erase(c)

func step(dt: float, mode: String, pointer: Vector2, valid: bool) -> void:
	timer -= dt
	if timer <= 0.0:
		_refresh()
		timer = 0.12
	for c: Vector2i in sites:
		var node: Node3D = sites[c]
		var d: Dictionary = flow.cells.get(c, {})
		if d.is_empty(): continue
		var kind: String = node.get_meta("tag")[0]
		if kind == "waterwheel": node.get_child(1).rotation.x += node.get_meta("speed") * dt
		if kind == "sluice":
			var leaf: Node3D = node.get_child(1)
			leaf.position.y = move_toward(leaf.position.y, 0.81 if d.open else 0.0, dt * 1.7)
	if mode == "" or not pointer.is_finite():
		if ghost: ghost.queue_free()
		ghost = null
		return
	var cell := RiverFlow.cell(pointer)
	var across := _align(cell, mode) if mode in WORKS else false
	var tag := [mode, across, valid]
	if ghost and ghost.get_meta("tag") != tag:
		ghost.queue_free()
		ghost = null
	if not ghost:
		ghost = _site(mode, across, 0, good if valid and mode != "remove" else bad)
		ghost.set_meta("tag", tag)
	ghost.position = main.wild.ground(RiverFlow.center(cell), 0.10)
