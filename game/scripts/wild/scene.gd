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
		var up: float = a.altitude()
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
		if a.dead and not a.person(): _come_apart(a, holder)
	_pull(get_process_delta_time())
	for id: int in bodies.keys():
		if not seen.has(id):
			bodies[id].queue_free()
			bodies.erase(id)

## A limb that has been cut from a carcass is missing there, and comes away towards whoever cut it
func _come_apart(a: Actor, holder: Node3D) -> void:
	var much: float = a.traits.get("opened", 0.0)
	var paint: ShaderMaterial = a.figure.paint
	var was: float = paint.get_meta("opened", -1.0)
	if was == much: return
	paint.set_meta("opened", much)
	var parts := Gait.parts(a.figure.rig)
	var off := 0
	var stumps := PackedVector4Array()
	var rest: Array = Pose.bones(a.figure.rig, Pose.rest(a.figure.rig))
	for i in parts.size():
		if much < (i + 1.0) / (parts.size() + 1.2): break
		var mask := 0
		for bone: int in parts[i]: mask |= 1 << bone
		off |= mask
		var root: Array = rest[parts[i][0]]
		stumps.append(Vector4(root[0].x, root[0].y, root[0].z, root[2] * 1.75))
		if was >= 0.0 and was < (i + 1.0) / (parts.size() + 1.2) and holder.get_child_count() > 0: _piece(a, holder, mask)
	paint.set_shader_parameter("severed", off)
	paint.set_shader_parameter("stump_count", stumps.size())
	while stumps.size() < 5: stumps.append(Vector4.ZERO)
	paint.set_shader_parameter("stumps", stumps)
	paint.set_shader_parameter("opened", much)

var pieces := []               # [node, where from, whose hands, age]

func _piece(a: Actor, holder: Node3D, mask: int) -> void:
	var body: MeshInstance3D = holder.get_child(0)
	var n := MeshInstance3D.new()
	n.mesh = body.mesh
	n.custom_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 7, 8))
	var look: ShaderMaterial = a.figure.paint.duplicate()
	look.set_shader_parameter("severed", 0)
	look.set_shader_parameter("alone", mask)
	n.material_override = look
	add_child(n)
	n.transform = holder.transform * body.transform
	var who: Actor = null
	for p: Actor in main.players():
		if not p.dead and (who == null or p.position.distance_to(a.position) < who.position.distance_to(a.position)): who = p
	pieces.append([n, n.position, who.position if who and who.position.distance_to(a.position) < 160.0 else a.position + Vector2(20, 14), 0.0, a.position])

func _pull(dt: float) -> void:
	for i in range(pieces.size() - 1, -1, -1):
		var o: Array = pieces[i]
		o[3] += dt
		var u := smoothstep(0.0, 1.0, minf(1.0, o[3] / 1.1))
		var way: Vector3 = (ground(o[2]) - ground(o[4])) * 0.8
		o[0].position = o[1] + way * u + Vector3.UP * (0.34 * sin(u * PI))
		if o[3] > 2.6: o[0].material_override.set_shader_parameter("fading", smoothstep(2.6, 3.4, o[3]))
		if o[3] > 3.4:
			o[0].queue_free()
			pieces.remove_at(i)

func particles(kind: String, at: Vector2, way: float, wide: float, fly: Vector2, size: float, c: Color) -> void:
	if effects: effects.spawn(kind, at, way, wide, fly, size, c)

func _labels() -> void:
	if not main or not main.playing or Prefs.get_it("immersive"): return
	for id: int in bodies:
		var a: Actor = main.actors.get(id)
		if not a or a.person() or id == main.me.traits.get("ride",0) or a.dead or a.hp >= Actor.FULL[a.kind] or a.since - a.hurt_at > 6: continue
		var fade := clampf(6 - (a.since - a.hurt_at), 0, 1)
		var origin := project(a.position, main.mod.hunt.damage_height(id)) - Vector2(20,10)
		markers.draw_rect(Rect2(origin - Vector2.ONE, Vector2(42,5)), Color(.1,.06,.04,.8*fade))
		markers.draw_rect(Rect2(origin,Vector2(40*a.hp/Actor.FULL[a.kind],3)),Color(.9,.34,.19,fade))
