class_name Atmosphere extends Module
## The weather in sky.gd is island-wide. Here it settles into hollows, shines
## between the trees and stirs the air just above the ground. All local.

const FIELD := Vector2i(24, 16)
const SPACING := 64.0
const COUNT := 192
const TICK := 0.14
enum { POLLEN, DRIP, STEAM, BREATH, DUST, SMOKE, FIREFLY, BUTTERFLY }

var air: ShaderMaterial
var low: Image
var hollow: ImageTexture
var base := Vector2i.ZERO
var samples := {}
var flecks: MultiMeshInstance2D
var born := PackedFloat64Array()
var next := 0
var old := 0
var now := 0.0
var wait := 0.0
var canopy_wait := 0.0
var crowns := PackedVector2Array()
var wet := 0.0
var drift := Vector2.ZERO
var snow_drift := Vector3.ZERO
var last := Vector2.INF
var rng := RandomNumberGenerator.new()

func begin() -> void:
	if DisplayServer.get_name() == "headless": return
	air = main.mod.sky.air.material
	low = Image.create_empty(FIELD.x, FIELD.y, false, Image.FORMAT_R8)
	hollow = ImageTexture.create_from_image(low)
	air.set_shader_parameter("hollows", hollow)
	# One draw for every drifting particle. The shader moves and fades each
	# instance from its birth time, diameter, kind and direction of travel.
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, -1)
	mesh.mesh = q
	mesh.instance_count = COUNT
	mesh.custom_aabb = AABB(Vector3(-2e5, -2e5, -1), Vector3(4e5, 4e5, 2))
	born.resize(COUNT)
	born.fill(-1.0)
	for i in COUNT: mesh.set_instance_color(i, Color.TRANSPARENT)
	flecks = MultiMeshInstance2D.new()
	flecks.multimesh = mesh
	flecks.z_index = 4
	var paint := ShaderMaterial.new()
	paint.shader = load("res://art/eddies.gdshader")
	flecks.material = paint
	add_child(flecks)
	rng.seed = main.world_seed + 5519

func clear() -> void:
	if flecks != null:
		flecks.queue_free()
		flecks = null
		air.set_shader_parameter("hollows", null)
		air.set_shader_parameter("shafts", 0.0)
		air.set_shader_parameter("valley", 0.0)
		air = null
	low = null
	hollow = null
	samples.clear()
	crowns.clear()
	now = 0.0
	next = 0
	old = 0
	drift = Vector2.ZERO
	snow_drift = Vector3.ZERO
	last = Vector2.INF

# Snapped to the island, so moving the camera never slides the mist.
# Only the newly exposed edge needs any terrain queries after a move.
func _hollows(center: Vector2) -> void:
	var start := Vector2i((center / SPACING).floor()) - FIELD / 2
	if start == base and not samples.is_empty(): return
	base = start
	var seen := {}
	var land: Island = main.island
	for y in FIELD.y:
		for x in FIELD.x:
			var c := start + Vector2i(x, y)
			if not samples.has(c):
				var p := (Vector2(c) + Vector2(0.5, 0.5)) * SPACING
				var h := land.height(p)
				var trough := 1.0 - smoothstep(0.04, 0.65, h)
				if land is World3:
					var world := land as World3
					var relief := world.relief(p, h)
					var damp := smoothstep(-0.22, 0.28, world.damp(p))
					trough = (0.18 + 0.4 * trough + 0.42 * damp) * (1.0 - smoothstep(0.6, 2.6, relief))
					if world.river(p) > -0.14: trough = maxf(trough, 0.9)
				samples[c] = trough * smoothstep(-0.36, -0.03, h)
			seen[c] = samples[c]
			low.set_pixel(x, y, Color(samples[c], 0, 0))
	samples = seen
	hollow.update(low)
	air.set_shader_parameter("hollow_rect", Vector4(base.x, base.y, FIELD.x, FIELD.y) * SPACING)

func step(dt: float) -> void:
	if flecks == null or main.me == null: return
	var sky: Weather = main.mod.sky
	var center: Vector2 = main.camera.get_screen_center_position()
	var size: Vector2 = main.get_viewport_rect().size / main.camera.zoom
	var outside: bool = main.mod.fx.over.visible and not World3.in_cave(main.me.position)
	flecks.visible = outside and main.view.plain()
	now += dt
	drift += sky.wind * dt
	var travel := sky.wind * (130.0 + 420.0 * sky.storm)
	snow_drift += Vector3(travel.x, travel.y, 46.0 + 60.0 * sky.storm) * dt
	air.set_shader_parameter("advection", drift)
	air.set_shader_parameter("snow_drift", snow_drift)
	# Expire old slots before the 32-second GPU clock can wrap.
	for i in 4:
		if born[old] >= 0.0 and now - born[old] > 9.0:
			born[old] = -1.0
			flecks.multimesh.set_instance_color(old, Color.TRANSPARENT)
		old = (old + 1) % COUNT
	if not outside:
		air.set_shader_parameter("valley", 0.0)
		air.set_shader_parameter("shafts", 0.0)
		last = Vector2.INF
		return
	if last.distance_to(center) > 1600.0:
		wet = sky.rain
		canopy_wait = 0.0
		wait = 0.0
	last = center
	wet = move_toward(wet, sky.rain, dt * (0.55 if sky.rain > wet else 0.024))
	var sun: Vector3 = main.mod.sunlight.sun
	var gold: Vector3 = main.mod.sunlight.gold
	var clear_day := gold.y * (1.0 - gold.z) * (1.0 - maxf(sky.snow, sky.rain))
	var dawn := 1.0 - smoothstep(0.01, 0.115, absf(main.clock - 0.275))
	var valley := dawn * (1.0 - sky.rain) * (1.0 - sky.fog) * (1.0 - sky.snow)
	if not main.view.plain(): valley = 0.0      # both are painted for the usual view
	var shafts := 0.0 if crowns.is_empty() or not main.view.plain() else clear_day * (0.32 + 0.68 * gold.x)
	if valley > 0.01: _hollows(center)
	air.set_shader_parameter("valley", valley)
	air.set_shader_parameter("shafts", shafts)
	# Keep a little of the vertical even at low angles so early light reads
	# as falling through a canopy rather than crossing at ground level.
	air.set_shader_parameter("toward_sun", Vector2(sun.x, -maxf(0.32, sun.z * cos(Actor.TILT) - sun.y * 0.4)))
	if valley + shafts > 0.01: sky.air.visible = true
	var light: Color = main.tint.color
	flecks.material.set_shader_parameter("lamp", Vector3(light.r, light.g, light.b))
	flecks.material.set_shader_parameter("now", fmod(now, 32.0))
	flecks.material.set_shader_parameter("wind", sky.wind)
	wait -= dt
	if wait > 0.0: return
	wait = TICK
	var area := Rect2(center - size * 0.5, size)
	canopy_wait -= TICK
	if canopy_wait <= 0.0:
		canopy_wait = 0.85
		_trees(area.grow(88.0))
	var temp := sky.temperature(center)
	_animals(area.grow(65.0), temp)
	_weather(area, sky, clear_day, temp)

func _put(kind: int, p: Vector2, size: float, c: Color, angle := 0.0) -> void:
	var mesh := flecks.multimesh
	mesh.set_instance_transform_2d(next, Transform2D(0.0, p))
	mesh.set_instance_custom_data(next, Color(fmod(now, 32.0) / 32.0, kind, size, angle))
	mesh.set_instance_color(next, c)
	born[next] = now
	next = (next + 1) % COUNT

func _animals(area: Rect2, temp: float) -> void:
	for a: Actor in main.actors.values():
		if a.dead or a.person() or a.figure == null or a.traits.has("hid") or not area.has_point(a.position): continue
		var scale_factor := clampf(sqrt(Actor.PICTURE[a.kind][0] / 3.6) * a.scale.x, 0.6, 2.2)
		if temp < 4.0 and fmod(a.since, 1.9 + scale_factor * 0.6) < TICK:
			var mouth := a.position + a.scale * (a.art.position + Actor.seen(a.figure.at * a.figure.muzzle * a.figure.unit))
			_put(BREATH, mouth, 13.0 * scale_factor, Color(0.9, 0.96, 1.0, 0.28 * smoothstep(4.0, -2.0, temp)), a.view)
		if a.run < 0.65 or a.air > 0.1 or wet > 0.17 or rng.randf() > 0.42 * scale_factor: continue
		if main.mod.fx.soil(a.position) not in ["grass", "sand", "stone"]: continue
		var behind := Vector2.from_angle(a.view + PI + rng.randf_range(-0.45, 0.45))
		_put(DUST, a.position + behind * 9.0 * scale_factor, 26.0 * scale_factor, Color(0.88, 0.74, 0.54, 0.19), behind.angle())

func _trees(area: Rect2) -> void:
	crowns.clear()
	for t: Thing in main.spots.values():
		if t.kind == "tree" and t.left > 0 and area.has_point(t.position): crowns.append(t.position)
	if crowns.is_empty(): return
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and area.has_point(f.position): _smoke(f.position)
	for id: int in main.mod.objects.nodes:
		var o: Dictionary = main.mod.objects.all[id]
		if o.kind in ["firepit", "oven", "kiln", "smokehouse"] and area.has_point(o.pos) and main.mod.build.burning(o): _smoke(o.pos)

func _smoke(p: Vector2) -> void:
	for q in crowns:
		if p.distance_squared_to(q) < 72.0 * 72.0:
			_put(SMOKE, p + Vector2(0, -64), 88.0, Color(0.57, 0.55, 0.53, 0.13))
			return

func _weather(area: Rect2, sky: Weather, sun: float, temp: float) -> void:
	var dry := 1.0 - maxf(sky.rain, sky.snow)
	var spring := 1.0 - smoothstep(0.10, 0.28, absf(sky.year_part - 0.16))
	var warm := smoothstep(5.0, 16.0, temp)
	var night: float = main.dark()
	var attempts := clampi(ceili(area.get_area() / 135000.0), 1, 5)
	for i in attempts:
		var p := area.position + area.size * Vector2(rng.randf(), rng.randf())
		if wet > 0.1 and not crowns.is_empty() and rng.randf() < wet * (0.35 + dry):
			var tree := crowns[rng.randi_range(0, crowns.size() - 1)]
			_put(DRIP, tree + Vector2(rng.randf_range(-34.0, 34.0), -43.0), 4.5, Color(0.86, 0.94, 1.0, 0.62))
		if wet > 0.1 and rng.randf() < wet * sun * warm:
			_put(STEAM, p, rng.randf_range(46.0, 72.0), Color(0.85, 0.93, 0.92, 0.13))
		if rng.randf() > warm * dry: continue
		var g: int = main.island.ground(p)
		if g not in [Island.GRASS, Island.FOREST, Island.RIVER]: continue
		if night > 0.55 and sky.season in [Weather.SPRING, Weather.SUMMER]:
			if g != Island.GRASS and rng.randf() < 0.13: _put(FIREFLY, p, 7.0, Color(0.81, 1.0, 0.35, 0.96))
		elif rng.randf() < spring * (0.18 + 0.64 * sun) * (1.0 - night):
			_put(POLLEN, p, rng.randf_range(1.3, 2.5), Color(1.0, 0.94, 0.64, 0.7))
			if g == Island.GRASS and rng.randf() < 0.021:
				var tint := Color(1.0, 0.69, 0.22) if rng.randf() < 0.5 else Color(0.77, 0.9, 0.99)
				_put(BUTTERFLY, p, rng.randf_range(4.0, 6.0), tint, rng.randf() * TAU)
