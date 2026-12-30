extends Node3D
## The stage. From above it is seen flat, from lower down in perspective (see view.gd). The simulation uses island coordinates in 1/26 metres.
const Portrait := preload("res://scripts/wild/portrait.gd")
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
var heavens := MeshInstance3D.new()
var haze := Color("255566")
var arm := 1000.0              # how far back the camera can stand before a hill is in the way
var picked := {}               # where the pointer meets the land, for this frame
var eye_height := 1.6

func setup(game: Node2D) -> void:
	main = game
	process_priority = 2
	name = "Archipelago"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation.x = -View.HOME
	camera.near = 0.25
	camera.far = 112
	camera.environment = air
	add_child(camera)
	camera.make_current()
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 2.0
	heavens.mesh = dome
	var sky_paint := ShaderMaterial.new()
	sky_paint.shader = preload("res://art/heavens.gdshader")
	sky_paint.set_shader_parameter("noise", load("res://art/noise.png"))
	heavens.material_override = sky_paint
	heavens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	heavens.hide()
	add_child(heavens)
	air.fog_mode = Environment.FOG_MODE_DEPTH
	air.fog_density = 1.0
	air.fog_depth_curve = 1.35
	air.fog_sky_affect = 0.0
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
	var at := ground(p, up)
	if camera.is_position_behind(at):      # far off the screen, to the side it is on
		var local := camera.global_transform.affine_inverse() * at
		return main.get_viewport_rect().size * 0.5 + Vector2(local.x, maxf(0.2, -local.y)).normalized() * 9000.0
	return camera.unproject_position(at)

## Pixels for one metre at a place
func scale_at(p: Vector2, up := 0.0) -> float:
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL: return main.get_viewport_rect().size.y / camera.size
	var away := maxf(0.3, -(camera.global_transform.affine_inverse() * ground(p, up)).z)
	return main.get_viewport_rect().size.y / (2.0 * away * tan(deg_to_rad(camera.fov) * 0.5))

func pick(screen: Vector2, up: float) -> Vector2:
	var start := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	if ray.y > -0.6: return _march(screen, start, ray, up)
	var y := focus
	var p := Vector2.ZERO
	for i in 6:
		var point := start + ray * ((y - start.y) / ray.y)
		p = Vector2(point.x, point.z) * Art.M
		var h := terrain.y_at(p) + up
		if absf(h - y) < 0.003: break
		y = h
	return p

## A flat look along the ground can meet a hill long before the plain behind it, or nothing at all
func _march(screen: Vector2, start: Vector3, ray: Vector3, up: float) -> Vector2:
	var key := Vector3(screen.x, screen.y, up)
	if picked.has(key): return picked[key]
	var far := View.FAR
	var t := maxf(camera.near, start.distance_to(_middle()) - far) if not main.view.first else 0.2
	var end := t + 2.0 * far
	var step := 0.35
	var before := t
	while t < end:
		var point := start + ray * t
		if point.y < terrain.y_at(Vector2(point.x, point.z) * Art.M) + up:
			for i in 7:
				var half := (before + t) * 0.5
				point = start + ray * half
				if point.y < terrain.y_at(Vector2(point.x, point.z) * Art.M) + up: t = half
				else: before = half
			break
		before = t
		t += step
		step = minf(step * 1.07, 2.4)
	var hit := start + ray * minf(t, end)
	picked[key] = Vector2(hit.x, hit.z) * Art.M
	return picked[key]

## A building around the camera
func _built(p: Vector3) -> bool:
	var at := Vector2(p.x, p.z) * Art.M
	if p.y > terrain.y_at(at) + 3.0: return false
	for o: Dictionary in main.mod.objects.near(at, 40.0):
		if Buildings.KINDS.has(o.kind) and (Buildings.KINDS[o.kind].get("solid", 0.0) > 0.0 or Buildings.KINDS[o.kind].get("block", false) or Buildings.KINDS[o.kind].get("room", 0.0) > 20.0) and o.pos.distance_to(main.camera.position) > 46.0: return true
	return false

func _middle() -> Vector3: return Vector3(main.camera.position.x / Art.M, focus, main.camera.position.y / Art.M)

func _aim(dt: float) -> void:
	picked.clear()
	var view: View = main.view
	var deep := view.depth()
	var anchor: Vector2 = main.camera.position + main.camera.offset
	var level: float = main.mod.build.feet(main.me)
	var target: float = terrain.y_at(anchor) + lerpf(.74, 1.32, deep) + level + scenery.lift(anchor)
	if not initialized or absf(focus - target) > 4.0: focus = target
	else: focus = lerpf(focus, target, 1.0 - exp(-9 * dt))
	initialized = true
	span = main.get_viewport_rect().size / main.camera.zoom
	camera.rotation = Vector3(-view.pitch, view.yaw, 0.0)
	var middle := Vector3(anchor.x / Art.M, focus, anchor.y / Art.M)
	heavens.visible = deep > 0.0 and not below
	air.fog_enabled = deep > 0.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if deep < 0.6 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if deep <= 0.0:
		arm = 1000.0
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = span.y / Art.M
		camera.near = 0.25
		camera.far = 112.0
		camera.position = middle + camera.basis.z * RADIUS
		sun.directional_shadow_max_distance = 80.0
		sun.directional_shadow_fade_start = 0.8
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = view.lens()
	var back := 0.0
	if view.first: camera.position = _eyes(dt)
	else:
		back = span.y / Art.M * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
		if deep > 0.35:      # a hill or a cave wall in between brings the camera closer
			var free := back
			var t := 0.8
			while t < back:
				var p := middle + camera.basis.z * t
				if p.y < terrain.y_at(Vector2(p.x, p.z) * Art.M) + 0.30 or t > 1.6 and _built(p):
					free = maxf(0.8, t - 0.4)
					break
				t += 0.4
			arm = free if free < arm else lerpf(minf(arm, back), free, 1.0 - exp(-4.0 * dt))
			back = minf(back, arm)
		camera.position = middle + camera.basis.z * back
		var floor_y: float = terrain.y_at(Vector2(camera.position.x, camera.position.z) * Art.M) + 0.3
		camera.position.y = maxf(camera.position.y, floor_y)
	camera.near = maxf(0.08, back - 60.0)
	var sky: Weather = main.mod.sky
	var thick := clampf(sky.fog * .55 + sky.snow * sky.storm * .6 + sky.dust * .5 + sky.ash * .4 + sky.rain * .16, 0.0, 0.8)
	var clear := View.FAR * (1.0 - thick)
	if below: clear = 34.0
	air.fog_depth_begin = back + clear * 0.22
	air.fog_depth_end = back + clear
	camera.far = back + View.FAR + 40.0
	sun.directional_shadow_max_distance = back + 58.0
	sun.directional_shadow_fade_start = (back + 40.0) / (back + 58.0)
	heavens.position = camera.position
	heavens.scale = Vector3.ONE * (camera.far * 0.94)

## Your own eyes, a little in front of the head so that it never gets in the way
func _eyes(dt: float) -> Vector3:
	var a: Actor = main.me
	var high := 1.62
	if a.dead or a.much("down") > 0.0 or a.much("faint") > 0.0 or a.much("sleep") > 0.0: high = 0.35
	elif a.traits.get("crawl", false): high = 0.42
	elif a.much("swim") > 0.0: high = 0.22 - minf(a.much("dive") * 1.4, maxf(.12, terrain.depth_at(a.position) - .1))
	elif a.traits.get("crouch", false): high = 1.05
	elif a.traits.has("boat"): high = 1.25
	var mount: Actor = main.actors.get(a.traits.get("ride", 0))
	if mount: high += Species.of(mount.kind).pic[0] * .26 * mount.scale.x - 0.45
	eye_height = lerpf(eye_height, high, 1.0 - exp(-9.0 * dt))
	var p: Vector3 = ground(a.position, main.mod.build.feet(a) + scenery.lift(a.position) + eye_height)
	focus = p.y
	var ahead: Vector2 = main.view.forward()
	return p + Vector3(ahead.x, 0.0, ahead.y) * 0.24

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
	if main.view.depth() > 0.0: _horizon(sky, moon, dusk, grey)
	air.ambient_light_color = Color("dae5ff").lerp(Color("84aaed"), moon).lerp(Color("74bab1"), main.me.much("dive") * .6)
	air.ambient_light_energy = .145 if below else (.57 + .12 * grey - .29 * moon + sky.flash * .8) * eclipse

## The land fades into the colour of the sky above it
func _horizon(sky: Weather, moon: float, dusk: float, grey: float) -> void:
	haze = Color("a9c0c8").lerp(Color("d9a981"), dusk * .7 * (1.0 - moon)).lerp(Color("8f999c"), grey * .8)
	haze = haze.lerp(Color("2b2622"), clampf(sky.ash, 0.0, 1.0) * .5).lerp(Color("b8976b"), clampf(sky.dust, 0.0, 1.0) * .7)
	haze = haze.lerp(Color("121d2c"), moon * .96)
	var top := Color("3f79ad").lerp(Color("5d6d8d"), dusk * .6).lerp(Color("7d878c"), grey * .85).lerp(Color("040914"), moon)
	if below: haze = Color("05090c")
	air.background_color = haze
	air.fog_light_color = haze
	var paint: ShaderMaterial = heavens.material_override
	for k: Array in [["haze", haze], ["top", top], ["glow", DUSK if dusk > .3 else NOON]]: paint.set_shader_parameter(k[0], Vector3(k[1].r, k[1].g, k[1].b))
	paint.set_shader_parameter("sun", sun.global_basis.z)
	paint.set_shader_parameter("night", moon)
	paint.set_shader_parameter("cloud", clampf(grey + sky.here.get("cloud", 0.0) * .4 + .15, 0.0, 1.0))
	paint.set_shader_parameter("drift", elapsed * .12)

func in_view(a: Actor) -> bool:
	if not main.view.plain():
		if not a.visible: return false
		var gap: Vector2 = a.position - main.camera.position
		var wide: Vector2 = main.view.reach() + Vector2.ONE * 330.0
		if absf(gap.x) > wide.x or absf(gap.y) > wide.y: return false
		if main.view.depth() <= 0.0 or gap.length_squared() < 250.0 * 250.0: return true
		var at := camera.global_transform.affine_inverse() * ground(a.position, 1.0)      # nothing behind the camera
		var side := tan(deg_to_rad(camera.fov) * .5) * span.x / span.y
		return at.z < 12.0 and absf(at.x) < -at.z * side + 14.0
	var d: Vector2 = (a.position - main.camera.position).abs()
	return a.visible and d.x < span.x * .5 + 105 and d.y < span.y * .64 + 215

func _people() -> void:
	var seen := {}
	for a: Actor in main.actors.values():
		if not a.figure or not in_view(a) or a.traits.get("hid", false) or not main.mod.fog.sees(a): continue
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
