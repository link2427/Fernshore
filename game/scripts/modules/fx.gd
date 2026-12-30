class_name Fx extends Module
## Things that are only seen: marks on the ground, sparks, dust, screen shake. Call these anywhere; use everywhere() from the host to show all.
## Also how the whole picture looks: light of the hour, pain, cold, fear (feel()). And what people look like: their choice of appearance, beards, mud.
## Every sort is one MultiMesh with a fixed number of places that are used in turn, moved by the graphics card.

## [picture, seconds, how many, size, layer, glows, more for the shader]
const MARKS := {
	"footprint": [0, 50.0, 360, 6.4, -5, false, {"hold": 0.5}], "claw": [1, 60.0, 300, 11.0, -5, false, {"hold": 0.5}], "blood": [2, 420.0, 260, 9.0, -5, false, {"hold": 0.8}],
	"pool": [2, 480.0, 40, 9.0, -5, false, {"hold": 0.85, "soak": 14.0}],
	"scorch": [3, 160.0, 40, 44.0, -5, false, {"hold": 0.6}], "ring": [4, 1.5, 120, 10.0, -5, false, {"grow": 3.4}], "mud": [0, 90.0, 120, 6.6, -5, false, {"hold": 0.5}],
}
## the same, then: how many at once, speed, how wide they spread, colour
const BURSTS := {
	"dust": [6, 0.9, 200, 11.0, 4, false, {"grow": 2.4, "drag": 3.0, "gravity": -12.0, "spin": 0.4}, 5, 34.0, 1.6, Color(0.66, 0.57, 0.42, 0.34)],
	"splash": [8, 0.55, 240, 3.4, 4, false, {"grow": 0.6, "drag": 0.8, "gravity": 260.0}, 10, 84.0, 0.9, Color(0.78, 0.90, 0.96, 0.8)],
	"leaves": [5, 1.7, 200, 6.0, 4, false, {"drag": 2.2, "gravity": 46.0, "spin": 1.6, "wander": 0.5, "hold": 0.6}, 7, 72.0, 1.9, Color(0.44, 0.56, 0.22)],
	"chips": [11, 0.8, 160, 5.8, 4, false, {"drag": 1.0, "gravity": 300.0, "spin": 3.0, "hold": 0.6}, 7, 105.0, 1.0, Color(0.94, 0.73, 0.44)],
	"stones": [9, 0.7, 160, 4.0, 4, false, {"drag": 1.0, "gravity": 330.0, "spin": 3.0, "hold": 0.6}, 7, 110.0, 1.0, Color(0.62, 0.61, 0.58)],
	"spark": [7, 0.5, 240, 5.0, 5, true, {"grow": 0.3, "drag": 1.4, "gravity": 190.0, "along": 1.0}, 8, 150.0, 1.1, Color(1.0, 0.75, 0.35)],
	"ember": [8, 2.6, 260, 2.2, 5, true, {"grow": 0.4, "drag": 0.5, "gravity": -20.0, "wander": 0.55}, 1, 26.0, 0.7, Color(1.0, 0.50, 0.16)],
	"smoke": [6, 3.4, 220, 11.0, 4, false, {"grow": 4.2, "drag": 0.6, "gravity": -9.0, "spin": 0.35}, 1, 20.0, 0.5, Color(0.34, 0.33, 0.33, 0.17)],
	"drops": [8, 1.8, 240, 2.1, 4, false, {"grow": 0.7, "drag": 1.0, "gravity": 320.0}, 13, 80.0, 1.0, Color(0.42, 0.018, 0.018)],
	"bubble": [4, 1.3, 120, 4.0, 4, false, {"grow": 1.5, "drag": 1.0, "gravity": -30.0, "wander": 0.3}, 4, 16.0, 1.5, Color(0.80, 0.92, 1.0, 0.6)],
	"fly": [10, 2.2, 160, 2.6, 4, false, {"drag": 0.1, "wander": 1.0, "hold": 0.8}, 1, 5.0, 3.1, Color(0.05, 0.05, 0.05, 0.9)],
	"breath": [6, 1.3, 60, 4.0, 4, false, {"grow": 2.8, "drag": 1.4, "gravity": -10.0}, 1, 16.0, 0.4, Color(0.92, 0.95, 1.0, 0.22)],
	"snowdust": [6, 0.8, 120, 8.0, 4, false, {"grow": 2.0, "drag": 3.0, "gravity": 10.0}, 4, 36.0, 1.5, Color(0.93, 0.96, 1.0, 0.5)],
}
const ALSO := {"blood": "drops", "scorch": "smoke", "ring": "splash", "embers": "ember", "stone": "stones", "wood": "chips", "leaf": "leaves", "flies": "fly"}      # other names for the same
const NEAR := 1100.0

var pools := {}                # kind -> {"mesh", "node", "next", "born", "life", "cycle", "many"}
var sheet: Texture2D
var now := 0.0
var pulse := 0.0
var rng := RandomNumberGenerator.new()
var steps := {}                # actor -> [place of the last footprint, left or right]
var bleeding := 0.0
var slow := 0.0
var trauma := 0.0
var felt := {}                 # what others asked for with feel(): name -> how much
var is_felt := {}              # the same, following slowly
var over := CanvasLayer.new()
var post := ColorRect.new()
var look := ShaderMaterial.new()
var on := true                 # false without a screen: nothing is drawn
var today := 0

func _ready() -> void:
	on = DisplayServer.get_name() != "headless"
	over.hide()
	add_child(over)
	over.add_child(post)
	if not on: return
	sheet = _pictures()
	look.shader = load("res://art/post.gdshader")
	look.set_shader_parameter("grain", load("res://art/noise.png"))
	over.layer = 5
	post.material = look
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _pictures() -> Texture2D:
	var soft := '<radialGradient id="s"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset=".45" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>'
	var cells := [
		'<ellipse cx="38" cy="32" rx="13" ry="7.500" fill="#fff"/><ellipse cx="19" cy="32" rx="7" ry="6" fill="#fff"/>',
		'<path d="M14 32c6-7 12-6 18-3l20-15-12 16 19 2-19 2 12 16-20-15c-6 3-12 4-18-3z" fill="#fff"/>',
		'<path d="M20 30c2-9 12-13 20-9s13 11 7 18-9 5-15 7-15-6-12-16z" fill="#fff"/><circle cx="52" cy="18" r="3.500" fill="#fff"/><circle cx="12" cy="46" r="3" fill="#fff"/><circle cx="50" cy="50" r="2.500" fill="#fff"/><circle cx="14" cy="16" r="2" fill="#fff"/>',
		soft + '<circle cx="32" cy="32" r="31" fill="url(#s)"/>',
		'<ellipse cx="32" cy="32" rx="26" ry="20" fill="none" stroke="#fff" stroke-width="3"/>',
		'<path d="M8 34C16 16 38 12 56 28 44 46 22 50 8 34z" fill="#fff"/><path d="M12 34 50 29" stroke="#000" stroke-opacity=".3" stroke-width="2"/>',
		soft + '<circle cx="32" cy="32" r="30" fill="url(#s)"/>',
		'<path d="M4 32 32 26 60 32 32 38z" fill="#fff"/>',
		'<circle cx="32" cy="32" r="24" fill="#fff"/>',
		'<path d="M12 24 40 10 54 32 30 54 14 44z" fill="#fff"/>',
		'<ellipse cx="32" cy="34" rx="12" ry="9" fill="#fff"/><ellipse cx="20" cy="24" rx="12" ry="6" fill="#fff" fill-opacity=".45" transform="rotate(30 20 24)"/><ellipse cx="44" cy="24" rx="12" ry="6" fill="#fff" fill-opacity=".45" transform="rotate(-30 44 24)"/>',
		'<path d="M4 37L44 23 59 25 54 30 59 36 34 40 17 38Z" fill="#fff"/><path d="M4 37L54 30 59 36 34 40Z" fill="#ac906b"/>',
	]
	var all := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for i in cells.size():
		var im := Image.new()
		im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">%s</svg>' % cells[i])
		im.convert(Image.FORMAT_RGBA8)
		all.blit_rect(im, Rect2i(0, 0, 64, 64), Vector2i(i % 4 * 64, i / 4 * 64))
	return ImageTexture.create_from_image(all)

func begin() -> void:
	today = main.days
	var mine: Dictionary = UIAppearance.chosen(main.hud)
	if not mine.is_empty(): main.ask("fx_look", mine)
	if not on: return
	over.show()
	for k: String in MARKS: _make(k, MARKS[k])
	for k: String in BURSTS: _make(k, BURSTS[k])

func _make(k: String, s: Array) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_2D
	m.use_colors = true
	m.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, -1)
	m.mesh = q
	m.instance_count = s[2]
	m.custom_aabb = AABB(Vector3(-1e6, -1e6, -1), Vector3(2e6, 2e6, 2))
	var away := Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO)
	for i in s[2]: m.set_instance_transform_2d(i, away)
	var n := MultiMeshInstance2D.new()
	n.multimesh = m
	n.texture = sheet
	n.z_index = s[4]
	var sm := ShaderMaterial.new()
	sm.shader = load("res://art/fx_glow.gdshader" if s[5] else "res://art/fx.gdshader")
	var cycle := maxf(16.0, s[1] * 3.0)
	sm.set_shader_parameter("cell", float(s[0]))
	sm.set_shader_parameter("life", s[1])
	sm.set_shader_parameter("cycle", cycle)
	for p: String in s[6]: sm.set_shader_parameter(p, s[6][p])
	n.material = sm
	add_child(n)
	pools[k] = {"mesh": m, "node": n, "next": 0, "born": PackedFloat64Array(), "life": s[1], "cycle": cycle, "many": s[2], "old": 0}
	pools[k].born.resize(s[2])
	pools[k].born.fill(-1.0)

func clear() -> void:
	for p: Dictionary in pools.values(): p.node.queue_free()
	pools.clear()
	steps.clear()
	pulse = 0.0
	felt.clear()
	is_felt.clear()
	trauma = 0.0
	over.hide()

func _put(kind: String, at: Vector2, way: float, wide: float, fly: Vector2, size: float, c: Color) -> void:
	if main.get("wild") and main.wild.visible:
		main.wild.particles(kind, at, way, wide, fly, size, c)
		return
	var p: Dictionary = pools[kind]
	var i: int = p.next
	p.next = (i + 1) % p.many
	p.born[i] = now
	p.mesh.set_instance_transform_2d(i, Transform2D(way, Vector2.ONE * wide, 0.0, at))
	p.mesh.set_instance_custom_data(i, Color(fmod(now, p.cycle) / p.cycle, fly.x, fly.y, size))
	p.mesh.set_instance_color(i, c)

func seen(at: Vector2) -> bool: return on and main.me != null and at.distance_to(main.viewed()) < NEAR

# ------------------------------------------------------------ for everybody
## kind: "footprint", "claw", "blood", "scorch", "ring", "mud" (or one that bursts)
func mark(kind: String, at: Vector2, way := Vector2.RIGHT, size := 1.0) -> void:
	if not MARKS.has(kind):
		burst(kind, at, way, size)
		return
	if not seen(at): return
	var c: Color = {"footprint": Color(0.10, 0.07, 0.04, 0.34), "claw": Color(0.10, 0.07, 0.04, 0.34), "blood": Color(0.32, 0.015, 0.015, 0.78), "pool": Color(0.27, 0.010, 0.010, 0.86), "scorch": Color(0.02, 0.02, 0.02, 0.7), "ring": Color(0.85, 0.94, 1.0, 0.40), "mud": Color(0.16, 0.10, 0.05, 0.6)}[kind]
	_put(kind, at, way.angle() if kind not in ["blood", "pool"] else rng.randf() * TAU, 1.0, Vector2.ZERO, MARKS[kind][3] * size, c)

## kind: "dust", "splash", "leaves", "chips", "stones", "spark", "ember", "smoke", "blood", "bubble", "fly", "breath", "snowdust"
func burst(kind: String, at: Vector2, way := Vector2.UP, much := 1.0) -> void:
	kind = ALSO.get(kind, kind)
	if not BURSTS.has(kind) or not seen(at): return
	var s: Array = BURSTS[kind]
	for i in maxi(1, roundi(s[7] * much)):
		var v: Vector2 = way.normalized().rotated(rng.randf_range(-s[9], s[9])) * s[8] * rng.randf_range(0.35, 1.0)
		_put(kind, at + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), 0.0, 1.0, v, s[3] * rng.randf_range(0.6, 1.25), (s[10] as Color).lerp(Color(s[10].r * 0.7, s[10].g * 0.7, s[10].b * 0.7, s[10].a), rng.randf()))

## 0.2 a knock, 1 a giant beside you
func shake(much: float) -> void:
	if on: trauma = minf(1.0, trauma + much * Prefs.get_it("shake"))

## Something the player feels, from 0 to 1, until it is set to 0 again: "fear", "blur", "cold", "heat", "deep", "low"
func feel(what: String, much: float) -> void: felt[what] = much

func everywhere(what: String, kind: String, at: Vector2, way := Vector2.RIGHT, much := 1.0) -> void:
	main.tell_all("fx", [what, kind, at, way, much])

func told(what: String, d: Variant) -> bool:
	match what:
		"fx":
			if d[0] == "mark": mark(d[1], d[2], d[3], d[4])
			elif d[0] == "burst": burst(d[1], d[2], d[3], d[4])
			elif main.me and main.me.position.distance_to(d[2]) < 900.0: shake(d[4] * (1.0 - main.me.position.distance_to(d[2]) / 900.0))
			return true
		"fx_pose":
			if main.actors.has(d[0]): main.actors[d[0]].play(d[1], d[2])
			return true
		"hurt":
			var much := clampf(float(d[2]) / 18.0, 0.3, 1.8)
			var way: Vector2 = d[4] if d.size() > 4 and d[4] is Vector2 else Vector2.UP
			var where: Vector2 = d[1] if main.get("wild") and main.wild.visible else d[1] + Vector2(0, -20)
			if d.size() > 3 and d[3] == "stone_hit":
				burst("spark", where, -way, much)
			else:
				burst("drops", where, way, much)
				# In the island the drops themselves leave the stains, where they come down
				if not (main.get("wild") and main.wild.visible): for i in 1 + int(much * 2.0): mark("blood", d[1] + way.rotated(rng.randf_range(-0.9, 0.9)) * rng.randf_range(1, 21), way, rng.randf_range(0.5, 1.1) * much)
			if main.me and d[0] == main.me.id:
				is_felt["pain"] = clampf(float(d[2]) / 22.0, 0.35, 1.0)
				shake(0.20 + float(d[2]) / 70.0)
		"left":
			if d.size() >= 4: _gathered(d[0], d[1], d[2], d[3])
	return false

func _gathered(id: int, n: int, from: Vector2, action: String) -> void:
	var t: Dictionary = main.island.things.get(id, {})
	if t.is_empty() or n >= t.left: return
	var prop: Thing = main.spots.get(id)
	if prop:
		if t.kind == "tree" and n <= 0 and action in ["chop", "trample"] and not prop.landed.is_connected(_landed):
			prop.landed.connect(_landed, CONNECT_ONE_SHOT)
		prop.struck(from, action, n)
	if not seen(t.pos): return
	var near_side := (t.pos as Vector2).direction_to(from)
	var scatter := Vector2(near_side.x * 0.8, -1.0)
	match t.kind:
		"tree":
			burst("leaves", t.pos + Vector2(0, -52), scatter, 0.6)
			if action == "chop":
				burst("chips", t.pos + Vector2(0, -16) + near_side * 5.0, scatter)
				if main.me.position.distance_to(from) < 60.0: shake(0.12)
		"clay", "driftwood", "shell", "coconut": burst("dust", t.pos, scatter, 0.38)
		"cave_fish": burst("splash", t.pos, scatter, 0.7)
		_ when action == "mine" or t.kind in ["rock", "flint", "salt", "obsidian"]:
			var cut: Vector2 = t.pos + Vector2(0, -7.5) + near_side * 9.0
			burst("stones", cut, scatter, 0.85)
			if action == "mine": burst("spark", cut, scatter, 0.5)
			burst("dust", t.pos, Vector2.UP, 0.5)
		_: burst("leaves", t.pos + Vector2(0, -10), scatter, 0.5)

## Only the first ground contact of a falling tree makes a thump.
func _landed(at: Vector2, heft: float) -> void:
	if not seen(at): return
	var water: bool = main.mod.boats.water(at)
	main.mod.contact.timber(at, heft, water)
	if water:
		mark("ring", at, Vector2.RIGHT, 2.0 * heft)
		burst("splash", at, Vector2.UP, 2.2 * heft)
		main.mod.sound.play("splash", at, 0.8, heft)
	else:
		burst("snowdust" if soil(at) == "snow" else "dust", at, Vector2.UP, 2.4 * heft)
	burst("leaves", at, Vector2.UP, 2.0 * heft)
	main.mod.sound.play("thump", at, 0.94 / sqrt(heft), 0.55 * heft)
	shake(0.38 * heft * (1.0 - smoothstep(0.0, 550.0, main.me.position.distance_to(at))))

# ------------------------------------------------------------ every frame
func step(dt: float) -> void:
	if not on or main.me == null: return
	now += dt
	for k: String in pools:
		var p: Dictionary = pools[k]
		p.node.material.set_shader_parameter("now", now)
		for i in 4:      # clear away what has faded, a few at a time, before its number comes round again
			var o: int = p.old
			if p.born[o] >= 0.0 and now - p.born[o] > p.life:
				p.born[o] = -1.0
				p.mesh.set_instance_transform_2d(o, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO))
			p.old = (o + 1) % p.many
	for a: Actor in main.actors.values(): if a.position.distance_to(main.viewed()) < NEAR: _walks(a)
	for id: int in steps.keys(): if not main.actors.has(id): steps.erase(id)
	slow -= dt
	if slow <= 0.0:
		slow = 0.12
		_burning()
		_alive()
	trauma = maxf(0.0, trauma - dt * 1.7)
	var s := trauma * trauma * 15.0
	main.camera.offset = Vector2(sin(now * 61.0) + sin(now * 37.0 + 1.0), sin(now * 53.0 + 2.0) + sin(now * 43.0)) * 0.5 * s
	_feelings(dt)

## What the ground is like to walk on
func soil(p: Vector2) -> String:
	var build: Build = main.mod.build
	if build.floors.has(build.square(p)): return "wood"
	if World3.in_cave(p): return "water" if main.island.ground(p) in [Island.SHALLOW, Island.RIVER, Island.POND] else "stone"
	match main.island.ground(p):
		Island.SHALLOW, Island.RIVER, Island.POND, Island.DEEP: return "water"
		Island.SAND: return "sand"
	if main.island.ground_height(p) > 0.62: return "stone"
	var sky: Object = main.mod.sky
	if main.island.climate(p) > 0.36 or sky.snow > 0.5 and sky.temperature(p) < 0.0: return "snow"
	return "leaves" if main.island.ground(p) == Island.FOREST else "grass"

func _walks(a: Actor) -> void:
	var airborne: bool = a.altitude() > 0.0 or a.traits.get("alt", 0) > 0
	if a.dead or airborne or a.traits.has("boat") or a.traits.has("ride") or a.traits.has("carried"):
		steps.erase(a.id)
		return
	# Pose.person puts a foot down at each half of the walk cycle, whatever the stride.
	var foot := -1.0 if a.walk < 0.5 else 1.0
	var last: Array = steps.get_or_add(a.id, [a.position, foot])
	var gone: Vector2 = a.position - last[0]
	var size: float = 1.0 if a.person() else clampf(Actor.PICTURE[a.kind][0] * a.traits.get("size", 1.0) / 3.8, 0.4, 3.0)
	if a.person():
		if last[1] == foot: return
		last[1] = foot
	else:
		if gone.length() < 17.0 * sqrt(size): return
		last[1] = -last[1]
	last[0] = a.position
	if gone.is_zero_approx() or gone.length() > 90.0: return
	var ground := soil(a.position)
	var fast := a.run > 0.5
	var at: Vector2 = a.position + gone.normalized().orthogonal() * last[1] * 3.2 * size
	var kind := "footprint" if a.person() else "claw"
	if a.much("crawl") + a.much("swim") + a.much("climb") <= 0.0:
		match ground:
			"wood": pass
			"water":
				mark("ring", at + Vector2(0, 2), Vector2.RIGHT, size)
				if fast: burst("splash", at, Vector2.UP, 0.8 * size)
			"sand":
				_print(kind, at, gone, size, Color(0.30, 0.21, 0.11, 0.42))
				if fast: burst("dust", at, -gone, 0.45 * size)
			"snow":
				_print(kind, at, gone, size * 1.1, Color(0.42, 0.52, 0.68, 0.55))
				if fast: burst("snowdust", at, -gone, 0.6)
			"stone": if fast: burst("dust", at, -gone, 0.25)
			_:
				_print(kind, at, gone, size, Color(0.09, 0.07, 0.03, 0.30 if ground == "leaves" else 0.17))
				if fast and ground == "leaves" and rng.randf() < 0.4: burst("leaves", at, -gone + Vector2(0, -20), 0.25)
	elif ground == "water": mark("ring", at, Vector2.RIGHT, size * 1.4)
	if maxf(a.much("mud"), a.traits.get("body_look", {}).get("mud", 0.0)) > 0.4 and ground != "water": mark("mud", at, gone, 0.9)
	var quiet := a.much("crouch") + a.much("crawl") + a.much("climb") > 0.0
	var loud := size * (0.30 if quiet else 1.0 if fast else 0.6)
	if not a.person(): loud *= 0.65
	main.mod.sound.play("step_" + ground, at, 1.0 / pow(size, 0.45), loud)
	if size > 1.9:      # the ground shakes under giants
		var d := a.position.distance_to(main.me.position)
		if d < 700.0: shake((size - 1.6) * 0.16 * (1.0 - d / 700.0))
		main.mod.sound.play("thump", a.position, 1.3 / size, size * 0.5)
	if a.hp < Actor.FULL[a.kind] * 0.45 and rng.randf() < 0.55 or a.traits.has("bleeding") and a.much("bleeding") > 0.1: mark("blood", at + Vector2(rng.randf_range(-3, 3), 0), Vector2.RIGHT, rng.randf_range(0.25, 0.6))

func _print(kind: String, at: Vector2, way: Vector2, size: float, c: Color) -> void:
	if seen(at): _put(kind, at, way.angle(), 1.0, Vector2.ZERO, MARKS[kind][3] * size, c)

func _burning() -> void:
	var lights := []
	for f: Thing in main.fires.values(): if f.fuel > 0.0: lights.append([f.position + Vector2(0, -14), clampf(f.fuel / 150.0, 0.4, 1.0)])
	for a: Actor in main.actors.values(): if a.flame and a.flame.visible: lights.append([a.position + a.flame.position, 0.25])
	var sky: Weather = main.mod.sky
	if not sky.burning.is_empty():
		var cells: Array = sky.burning.keys()
		for i in mini(4, cells.size()):
			var p: Vector2 = sky.middle(cells[rng.randi() % cells.size()]) + Vector2(rng.randf_range(-34, 34), rng.randf_range(-34, 34))
			if not seen(p): continue
			burst("smoke", p + Vector2(0, -26), Vector2(sky.wind.x * 1.5, -1.0), 2.0)
			if rng.randf() < 0.6: burst("ember", p, Vector2(sky.wind.x, -1.0))
	for l: Array in lights:
		if not seen(l[0]): continue
		if rng.randf() < 0.55 * l[1]: burst("ember", l[0], Vector2(main.mod.sky.wind.x, -1.0))
		if rng.randf() < 0.42 * l[1]: burst("smoke", l[0] + Vector2(0, -16), Vector2(main.mod.sky.wind.x * 1.5, -1.0))

var pools_of := {}             # dead animals that already lie in their blood

func _alive() -> void:
	for id: int in pools_of.keys(): if not main.actors.has(id): pools_of.erase(id)
	for a: Actor in main.actors.values():
		if not seen(a.position): continue
		if a.dead and not a.person() and a.fall > 0.95 and not pools_of.has(a.id):
			pools_of[a.id] = true
			var wide: float = Species.of(a.kind).wide * a.traits.get("size", 1.0)
			if not main.mod.boats.water(a.position):
				# It runs out from under the body on both sides
				for i in 4: mark("pool", a.position + a.ahead().orthogonal() * wide * (0.9 if i % 2 else -0.9) + a.ahead() * wide * rng.randf_range(-0.8, 0.8), Vector2.RIGHT, clampf(wide / 6.0, 0.8, 6.0) * rng.randf_range(0.7, 1.15))
		if a.dead and not a.person():
			if rng.randf() < 0.5: burst("fly", a.position + Vector2(rng.randf_range(-22, 22), rng.randf_range(-22, 0)))
		elif a.person() and not a.dead:
			if a.much("wet") > 0.5 and rng.randf() < 0.25: burst("splash", a.position + Vector2(rng.randf_range(-6, 6), -14), Vector2.DOWN, 0.12)
			if a.much("swim") > 0.0: mark("ring", a.position, Vector2.RIGHT, 1.6)
			if fmod(now + a.id % 7, 2.6) < 0.12 and main.mod.sky.temperature(a.position) < 3.0: burst("breath", a.position + Vector2(0, -36) + a.ahead() * 5.0, a.ahead() + Vector2(0, -0.3))
	if main.hud.top.get_child_count() == 0 and main.mod.sky.wind.length() > 0.55 and rng.randf() < 0.12:      # leaves on the wind
		var p: Vector2 = main.me.position + Vector2(rng.randf_range(-600, 600), rng.randf_range(-350, 350))
		if soil(p) in ["leaves", "grass"]: burst("leaves", p, main.mod.sky.wind, 0.2)

## danger from 0 to 1 near a place, from whoever knows
func danger(p: Vector2) -> float:
	for o: Variant in [main.mod.hunt, main.animals]:
		if o != null and o.has_method("danger_near"): return o.danger_near(p)
	var most := 0.0
	for a: Actor in main.actors.values():
		if a.kind == "duskrunner" and not a.dead: most = maxf(most, 1.0 - a.position.distance_to(p) / 420.0)
	return most

func _feelings(dt: float) -> void:
	var a: Actor = main.me
	var sky: Object = main.mod.sky
	var air: float = sky.temperature(a.position)
	var under := World3.in_cave(a.position)
	var want := {
		"low": clampf(1.0 - a.hp / 34.0, 0.0, 1.0) if not a.dead else 0.4,
		"gone": 1.0 if a.dead else 0.0,
		"blur": maxf(a.much("concussion"), a.much("faint") * 0.8),
		"fear": maxf(a.much("fear"), clampf(danger(a.position) * 1.2 - 0.5, 0.0, 0.6)),
		"cold": maxf(a.much("cold"), clampf((-6.0 - air) / 30.0, 0.0, 0.35)),
		"heat": clampf((air - 29.0) / 12.0, 0.0, 1.0) * (1.0 - main.dark()) * (0.0 if under else 1.0),
		"deep": 1.0 if under else 0.0, "pain": 0.0}
	for k: String in felt: if want.has(k): want[k] = maxf(want[k], felt[k])
	for k: String in want: is_felt[k] = lerpf(is_felt.get(k, 0.0), want[k], 1.0 - exp(-(5.0 if k == "pain" else 1.6) * dt))
	for k: String in is_felt: look.set_shader_parameter(k, is_felt[k])
	var rate := lerpf(1.1, 2.0, maxf(is_felt.low, is_felt.fear))
	pulse = fmod(pulse + dt * rate, 1.0)
	var b := pulse
	look.set_shader_parameter("beat", exp(-b * 6.0) + 0.6 * exp(-absf(b - 0.24) * 14.0))
	# the light of the hour
	var c := cos((main.clock - 0.5) * TAU)      # 1 at noon, -1 at midnight
	var low_sun := clampf(1.0 - absf(c) * 2.4, 0.0, 1.0) * (0.0 if under else 1.0)
	var grey := clampf(maxf(sky.rain, maxf(sky.snow, sky.storm)) + sky.fog * 0.5, 0.0, 1.0)
	var gain := Vector3.ONE.lerp(Vector3(1.07, 0.99, 0.95), low_sun).lerp(Vector3(0.91, 0.98, 1.06), grey * 0.7)
	if main.clock < 0.5: gain = gain.lerp(Vector3(1.02, 1.0, 1.0), low_sun * 0.5)      # mornings are cooler than evenings
	look.set_shader_parameter("gain", gain)
	look.set_shader_parameter("lift", Vector3(0.018, 0.012, 0.030) * low_sun + Vector3(0.020, 0.026, 0.034) * grey * (1.0 - main.dark()))
	look.set_shader_parameter("saturation", 1.045 + 0.03 * low_sun - 0.12 * grey - 0.19 * main.dark())
	look.set_shader_parameter("palette", Vector3(sky._hill(0.13, 0.20), sky._hill(0.63, 0.19), Thing.cover(main.island.climate(a.position)) / 3.0))
	look.set_shader_parameter("middle", main.camera.get_screen_center_position())
	look.set_shader_parameter("across", main.get_viewport_rect().size / main.camera.zoom)
	look.set_shader_parameter("turn", Vector2(cos(main.view.yaw), sin(main.view.yaw)))
	look.set_shader_parameter("clouds", 0.0 if under else 0.9 * (1.0 - main.view.depth()) * (1.0 - main.dark()) * (1.0 - grey))
	look.set_shader_parameter("aspect", post.size.x / maxf(1.0, post.size.y))
	over.visible = main.hud.settings.get_value("look", "effects", true)
	if (is_felt.low > 0.25 or is_felt.fear > 0.35) and b < dt * rate and not a.dead: main.mod.sound.play("heart", Vector2.INF, 1.0, maxf(is_felt.low, is_felt.fear * 0.6))

# ------------------------------------------------------------ appearance (host)
func asked(a: Actor, what: String, d: Variant) -> bool:
	if what == "fx_shave":
		main.mod.medical.asked(a, "medical_care", "beard")
		return true
	if what != "fx_look": return false
	if not d is Dictionary: return true
	var l := Survivor.clean(d)
	if l.get("whiskers", 0) > 0 and l.whiskers != a.traits.get("look", {}).get("whiskers", 0):
		var p: Dictionary = main.mod.medical.of(a)
		p.adapt.beard = 4.0
		main.mod.medical._seen(a, p)
	a.traits.look = l
	return true

func host_tick() -> void:
	if main.days == today: return
	today = main.days
	for a: Actor in main.players():
		if a.dead: continue
		var p: Dictionary = main.mod.medical.of(a)
		p.adapt.beard = minf(4.0, p.adapt.beard + 1.0)
		main.mod.medical._seen(a, p)

func ate(a: Actor, _what: String) -> void: main.tell_all("fx_pose", [a.id, "eat", 0.8])
func save_player(a: Actor) -> Variant: return [a.traits.get("look", {}), int(main.mod.medical.of(a).adapt.beard)]
func load_player(a: Actor, d: Variant) -> void:
	if not d is Array or d.size() < 2: return
	var l := Survivor.clean(d[0])
	if not l.is_empty(): a.traits.look = l
	# Prior islands stored days since the last shave only in the FX record.
	var p: Dictionary = main.mod.medical.of(a)
	p.adapt.beard = clampf(d[1], 0.0, 4.0) if d[1] is int or d[1] is float else 0.0
	main.mod.medical._seen(a, p)
