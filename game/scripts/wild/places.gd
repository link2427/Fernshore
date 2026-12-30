extends Node3D
## Reconcile scene instances with the same object records that determine reach and collision.
const Architecture := preload("res://scripts/wild/architecture.gd")
const Frame := preload("res://scripts/making/settle_frame.gd")
const Props := preload("res://scripts/wild/props.gd")
const STOREY := 2.35
var scene: Node3D
var main: Node2D
var models := {}
var tints := {}
var seen := {}
var nearby := []
var planned := [{}, {}]
var population := 0
var refresh := 0.0
var last := Vector2.INF
var bases := {}
var levels := {}
var plans := {}
var preview_height := 0.0

func setup(stage: Node3D) -> void:
	scene = stage
	main = scene.main
	for tint: Color in [Color("81e9bd97"), Color("ff734cbf"), Color("81c4d48c")]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		tints[tints.size()+1] = mat

## A house needs one level sill even though each post is on different ground.
## Index all its occupied cells so the inhabitants and later furnishings agree.
func _footings() -> void:
	bases.clear()
	levels.clear()
	plans.clear()
	for o: Dictionary in nearby:
		var plan: String = o.data.get("plan", "")
		if not Buildings.KINDS.get(plan,{}).has("parts"): continue
		var job: int = o.data.project
		var y: float = scene.terrain.y_at(o.pos)
		bases[job] = maxf(bases.get(job, y),y)
		if not o.data.get("done",false): continue
		var b: Dictionary = Buildings.KINDS[o.kind]
		if b.get("snap","") in ["cell","roof"]:
			plans[Frame.cell(o.kind,o.pos)] = job
	for cell: Vector2i in plans:
		levels[cell] = bases[plans[cell]]

func lift(at: Vector2) -> float:
	if levels.is_empty(): return 0.0
	var q: Vector2i = main.mod.build.square(at)
	if not levels.has(q): return 0.0
	return maxf(0.0, levels[q] - scene.terrain.y_at(at))

func _roof(kind: String, p: Vector2, d: Dictionary, preview: bool) -> Dictionary:
	var data := d.duplicate()
	var level: int = d.get("level",0)
	var covers: Dictionary = planned[level] if preview else main.mod.build.frame.covers[level]
	var cell := Frame.cell(kind, p)
	var front := cell
	var back := cell
	while covers.get(front + Vector2i.DOWN, {}).get("kind") == kind: front += Vector2i.DOWN
	while covers.get(back + Vector2i.UP, {}).get("kind") == kind: back += Vector2i.UP
	data.roof_depth = front.y - back.y + 1
	data.roof_row = front.y - cell.y
	data.roof_left = covers.get(cell + Vector2i.LEFT, {}).get("kind") == kind
	data.roof_right = covers.get(cell + Vector2i.RIGHT, {}).get("kind") == kind
	return data

func _model(key: Variant, kind: String, at: Vector2, data: Dictionary, tint := 0) -> Node3D:
	seen[key] = true
	var turn: int = data.get("t",0)
	if kind == "laid" and data.get("item","") in ["spear", "dart", "arrow"]: kind = data.item
	if kind == "nest": kind = "nest" + str(clampi(data.get("eggs",0),0,3))
	if kind in ["roof","tile_roof"]: data = _roof(kind, at, data, key is String)
	var change := hash([kind,turn,tint,data.get("style",0),data.get("open"), data.get("sprung"),data.get("crop"),
		Architecture.stage(data) if kind in ["plot","planter"] else 0, data.get("wet",false),
		not data.get("q",[]).is_empty(), not data.get("out",{}).is_empty(), data.get("servings",0)>0,
		data.get("reserve",0)>0, data.get("roof_row"), data.get("roof_depth"), data.get("roof_left"), data.get("roof_right")])
	var n: Node3D = models.get(key)
	if n and n.get_meta("change") != change:
		n.queue_free()
		n = null
	if not n:
		n = Architecture.model(kind, turn, data) if Architecture.supports(kind) else Props.make(kind)
		models[key] = n
		n.set_meta("change",change)
		if tint:
			for mesh: MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
				if tint == 1 and data.get("style", 0) > 0:
					mesh.material_overlay = tints[tint]
				else: mesh.material_override = tints[tint]
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	n.position = scene.ground(at, STOREY * data.get("level", 0) + (.035 if tint else 0.0))
	if key is String and key.begins_with("preview") and main.mod.build.preview().size() > 1:
		n.position.y = preview_height + STOREY * data.get("level",0) + .035
	elif data.has("project") and bases.has(data.project):
		n.position.y = bases[data.project] + STOREY * data.get("level",0) + (.035 if tint else 0.0)
	elif not levels.is_empty() and (Buildings.KINDS.has(kind) or kind in ["campfire","pile","planted_torch"]):
		n.position.y += lift(at)
	if kind in Boats.KIND or kind == "ship":
		n.rotation.y = -data.get("turn", 0) * PI * .25
		n.rotation.x = .03 * sin(scene.elapsed * 2.2 + n.position.x)
		n.position.y += .035 * cos(scene.elapsed*2.5+n.position.z)
	return n

func step(dt: float) -> void:
	seen.clear()
	var here: Vector2 = main.viewed()
	refresh -= dt
	if refresh <= 0 or here.distance_squared_to(last) > 1600 or population != main.mod.objects.all.size():
		nearby = main.mod.objects.near(here, maxf(910, main.view.reach().length() * 1.05))
		population = main.mod.objects.all.size()
		_footings()
		refresh = .10
		last = here
	var build: Module = main.mod.build
	for o: Dictionary in nearby:
		if not main.mod.objects.all.has(o.id): continue
		var kind: String = o.kind
		var plan := Buildings.KINDS.has(kind)
		var tint := 2 if o.id == build.removing() else 3 if plan and not o.data.get("done", true) else 0
		var n := _model(o.id, kind, o.pos, o.data, tint)
		n.visible = not plan or not build.cutaway(o)
		if kind == "big_log": Props.sync_log(n, o, scene)
		elif kind == "bone_chime": Props.sync_chime(n, main.mod.objects.nodes.get(o.id), scene.elapsed, main.mod.sky.wind)
		if kind == "pile": n.position += main.mod.hands.launch_offset(o)
		if not n.visible or tint: continue
		if kind == "planted_torch" or plan and build.burning(o) and Buildings.KINDS[kind].has("flame"):
			var top := Architecture.flame(kind).rotated(Vector3.UP,-o.data.get("t",0)*PI*.5)
			scene.effects.flame(n.position + top, .56 if kind != "firepit" else 1.14)
	for id: int in main.fires:
		var f: Thing = main.fires[id]
		if f.position.distance_to(here) > 1000: continue
		var stand := _model("fire%d" % id, "campfire", f.position, {})
		if f.fuel > 0:
			scene.effects.flame(stand.position + Architecture.flame("campfire"), clampf(f.fuel / 25.,.36,1.15))
	var sky: Weather = main.mod.sky
	if not sky.burning.is_empty():      # a wildfire, nearest places first while there is room
		var shown := 0
		for c: Vector2i in sky.burning:
			var middle := sky.middle(c)
			if middle.distance_to(here) > 900.0: continue
			for k in 3:
				var at := middle + Vector2.from_angle(k * 2.1 + absi(hash(c)) % 7) * (12.0 + 8.0 * k)
				scene.effects.flame(Vector3(at.x / Art.M, scene.terrain.y_at(at), at.y / Art.M), (1.2 + 0.4 * (absi(hash(c + Vector2i(k, 0))) % 5) / 4.0) * clampf(sky.burning[c] / 4.0, 0.35, 1.0))
			shown += 1
			if shown > 70: break
	var i := 0
	if not build.preview().is_empty():
		for level in 2: planned[level] = build.frame.covers[level].duplicate()
		preview_height = -INF
		for ghost: Dictionary in build.preview():
			preview_height = maxf(preview_height, scene.terrain.y_at(ghost.pos))
			if ghost.kind in ["roof","tile_roof"]: planned[ghost.data.get("level",0)][Frame.cell(ghost.kind,ghost.pos)] = ghost
	for ghost: Dictionary in build.preview():
		_model("preview%d" % i, ghost.kind, ghost.pos, ghost.data, 1 if ghost.valid else 2)
		i += 1
	for key: String in main.mod.caves.ends:
		var source: Node2D = main.mod.caves.ends[key]
		var e: Dictionary = source.get_meta("opening", {})
		if not e.is_empty():
			var kind := ("mouth" if e.way.sort == "mouth" else "sink") if e.down else "exit"
			var cave := _model("cavern" + key, kind, e.at, {})
			if not e.down and e.way.sort == "mouth": scene.effects.glow(cave.position + Vector3.UP, 1.15 - main.dark(), Color("d4eaff"))
	for key: Variant in models.keys():
		if not seen.has(key):
			models[key].queue_free()
			models.erase(key)
