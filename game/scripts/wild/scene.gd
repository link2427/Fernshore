extends Node3D
## Shared orthographic stage. The simulation uses island coordinates in 1/26 metres.
const Portrait := preload("res://scripts/wild/portrait.gd")
const PITCH := deg_to_rad(53.0)
const RADIUS := 54.0
const DIM := Color("6e96c4")
const NOON := Color("ffedd0")
const DUSK := Color("ffac6b")
var terrain := preload("res://scripts/wild/terrain.gd").new()
var foliage := preload("res://scripts/wild/foliage.gd").new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var air := Environment.new()
var main: Node2D
var scenery: Node3D
var effects: Node3D
var bodies := {}
var focus := 0.0
var initialized := false
var overlay := CanvasLayer.new()
var markers := Control.new()
var darkness := 0.0
var below := false
var span := Vector2.ZERO
var elapsed := 0.0

func setup(game: Node2D) -> void:
	main = game
	process_priority = 2
	name = "Archipelago"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation.x = -PITCH
	camera.near = 0.25
	camera.far = 112
	camera.environment = air
	add_child(camera)
	camera.make_current()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("275061")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.4
	add_child(sun)
	add_child(terrain)
	terrain.setup(main)
	add_child(foliage)
	foliage.setup(main, terrain)
	effects = load("res://scripts/wild/effects.gd").new()
	add_child(effects)
	effects.setup(self)
	scenery = load("res://scripts/wild/places.gd").new()
	add_child(scenery)
	scenery.setup(self)
	overlay.layer = 4
	add_child(overlay)
	overlay.add_child(markers)
	markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	markers.draw.connect(_labels)
	main.entities.hide()
	main.scenery.hide()
	if main.mod.caves.view: main.mod.caves.view.hide()
	_aim(0.0)
	_light()

func retire() -> void:
	set_process(false)
	main.entities.show()
	main.scenery.show()
	if main.mod.caves.view: main.mod.caves.view.show()
	hide()
	overlay.hide()

func _process(dt: float) -> void:
	if not main or not main.me: return
	if main.paused(): dt = 0.0
	elapsed += dt
	below = main.mod.caves.below(main.me.position)
	terrain.step(dt)
	_aim(dt)
	_light()
	foliage.step(dt)
	effects.start(dt)
	_people()
	scenery.step(dt)
	effects.finish()
	markers.queue_redraw()

func ground(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x / Art.M, terrain.y_at(p) + height, p.y / Art.M)

func project(p: Vector2, up: float) -> Vector2:
	return camera.unproject_position(ground(p, up))

func pick(screen: Vector2, up: float) -> Vector2:
	var start := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var y := focus
	var p := Vector2.ZERO
	for i in 6:
		var point := start + ray * ((y - start.y) / ray.y)
		p = Vector2(point.x, point.z) * Art.M
		var h := terrain.y_at(p) + up
		if absf(h - y) < 0.003: break
		y = h
	return p

func _aim(dt: float) -> void:
	var anchor: Vector2 = main.camera.position + main.camera.offset
	var level: float = main.mod.build.feet(main.me)
	var target: float = terrain.y_at(anchor) + .74 + level + scenery.lift(anchor)
	if not initialized or absf(focus - target) > 4.0: focus = target
	else: focus = lerpf(focus, target, 1.0 - exp(-9 * dt))
	initialized = true
	span = main.get_viewport_rect().size / main.camera.zoom
	camera.size = span.y / Art.M
	camera.position = Vector3(anchor.x / Art.M, focus, anchor.y / Art.M) + camera.basis.z * RADIUS

func _light() -> void:
	var sky: Weather = main.mod.sky
	var time: float = main.clock
	var high := clampf(-cos(time * TAU), 0, 1)
	var dusk := 1.0 - smoothstep(0.0, .48, high)
	var grey := clampf(sky.storm * .6 + sky.rain * .35 + sky.snow * .35 + sky.ash * .5, 0, 1)
	darkness = 1.0 if below else main.dark()
	var moon := clampf(darkness - sky.flash * .65, 0, 1)
	var eclipse: float = 1.0 - sky._power("eclipse") * .83
	var angle := lerpf(-1.24, 1.24, smoothstep(.22, .78, time))
	sun.rotation = Vector3(-deg_to_rad(lerpf(21, 58, high + moon * .4)), angle - .32, 0)
	sun.light_color = NOON.lerp(DUSK, dusk * .85).lerp(DIM, moon).lerp(Color.WHITE, grey * .35)
	sun.light_energy = (1.25 - dusk * .38) * (1 - grey * .86) * (1.0 - .78 * moon) * eclipse
	sun.shadow_opacity = .85 - .4 * grey
	sun.visible = not below
	air.background_color = Color("05090c") if below else Color("255566").lerp(Color("102234"), moon)
	air.ambient_light_color = Color("dae5ff").lerp(Color("84aaed"), moon).lerp(Color("74bab1"), main.me.much("dive") * .6)
	air.ambient_light_energy = .145 if below else (.57 + .12 * grey - .29 * moon + sky.flash * .8) * eclipse

func in_view(a: Actor) -> bool:
	var d: Vector2 = (a.position - main.camera.position).abs()
	return a.visible and d.x < span.x * .5 + 105 and d.y < span.y * .64 + 215

func _people() -> void:
	var seen := {}
	for a: Actor in main.actors.values():
		if not a.figure or not in_view(a) or a.traits.get("hid", false): continue
		seen[a.id] = true
		var holder: Node3D = bodies.get(a.id)
		if not holder:
			holder = Node3D.new()
			bodies[a.id] = holder
			add_child(holder)
		Portrait.display(a, holder)
		var up: float = a.traits.get("fly", 0.0)
		if a.person():
			up = main.mod.build.feet(a) + scenery.lift(a.position)
			var mount: Actor = main.actors.get(a.traits.get("ride", 0))
			if mount: up += Species.of(mount.kind).pic[0] * .26 * mount.scale.x
			elif a.traits.has("carried"): up += 1.04
			elif a.traits.has("boat"): up += .25
			elif a.much("swim") > 0.0:
				up -= minf(a.much("dive") * 1.4, maxf(.12, terrain.depth_at(a.position) - .1))
		var transform3 := a.figure.turn3.transform.scaled(Vector3.ONE * a.figure.unit * a.scale.x)
		transform3.origin += ground(a.position, up)
		holder.transform = transform3
		if a.person():
			if below and a.much("glow") > 0.0:
				effects.glow(ground(a.position, up + .59), .34*a.much("glow"), Color("59f0c8"))
			var tip: Vector3 = a.torch_tip()
			if tip.is_finite(): effects.flame(ground(a.position, up) + tip, .58)
	for id: int in bodies.keys():
		if not seen.has(id):
			bodies[id].queue_free()
			bodies.erase(id)

func particles(kind: String, at: Vector2, way: float, wide: float, fly: Vector2, size: float, c: Color) -> void:
	if effects: effects.spawn(kind, at, way, wide, fly, size, c)

func _labels() -> void:
	if not main or not main.playing or Prefs.get_it("immersive"): return
	for id: int in bodies:
		var a: Actor = main.actors.get(id)
		if not a or a.person() or a.dead or a.hp >= Actor.FULL[a.kind] or a.since - a.hurt_at > 6: continue
		var fade := clampf(6 - (a.since - a.hurt_at), 0, 1)
		var origin := project(a.position, a.traits.get("fly", 0.0) + clampf(Actor.PICTURE[a.kind][0] * .55, .75, 3.2)) - Vector2(20,10)
		markers.draw_rect(Rect2(origin - Vector2.ONE, Vector2(42,5)), Color(.1,.06,.04,.8*fade))
		markers.draw_rect(Rect2(origin,Vector2(40*a.hp/Actor.FULL[a.kind],3)),Color(.9,.34,.19,fade))
