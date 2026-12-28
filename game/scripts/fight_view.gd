extends CanvasLayer
## Thin world-space combat cues projected through the active camera.
## The same curves define the visible edge and the sweep on the host.
const Fight := preload("res://scripts/fight.gd")
const IVORY := Color("ffeccb")
const GUARD := Color("80e6ca")
const HEAVY := Color("ffc16a")
const DANGER := Color("ff764f")
const DARK := Color("271e1bdd")
var pen := Node2D.new()
var hunt: Module
var main: Node2D
var trails := {}
var warnings := {}
var contacts := []
var screen := false

func setup(h: Module) -> void:
	hunt = h
	main = h.main
	# Keep lettering and the aim reticle clear of the weather post-process.
	layer = 6
	add_child(pen)
	pen.draw.connect(_draw)
	screen = DisplayServer.get_name() != "headless"

func reset() -> void:
	trails.clear()
	warnings.clear()
	contacts.clear()
	pen.queue_redraw()

func start(a: Actor, d: Array) -> void:
	if screen: trails[a.id] = {"aim": d[3].normalized(), "reach": d[4], "arc": d[5], "heavy": d[6], "opening": Fight.opening(d[1])}

func warning(d: Array) -> void:
	if not screen: return
	if d[1] <= 0.0:
		warnings.erase(d[0])
		return
	warnings[d[0]] = {"left": d[1], "long": d[1], "way": d[2], "reach": d[3], "charge": d[4]}

func hit(at: Vector2, power: float, label: String) -> void:
	if not screen: return
	contacts.append({"at": at, "power": power, "label": label, "left": 0.54})

func tick(dt: float) -> void:
	for id: int in trails.keys():
		var a: Actor = main.actors.get(id)
		if a == null or a.dead or a.swing < 0.17: trails.erase(id)
	for id: int in warnings.keys():
		warnings[id].left -= dt
		if warnings[id].left <= 0.0 or not main.actors.has(id) or main.actors[id].dead: warnings.erase(id)
	for i in range(contacts.size() - 1, -1, -1):
		contacts[i].left -= dt
		if contacts[i].left < 0.0: contacts.remove_at(i)
	pen.queue_redraw()

func _p(at: Vector2, up := 0.0) -> Vector2:
	return main.screen_point(at, up)

func _stroke(a: Vector2, b: Vector2, c: Color, width: float) -> void:
	pen.draw_line(a, b, c, width, true)

func _draw() -> void:
	if not main.playing or not main.me: return
	var me: Actor = main.me
	var names: bool = main.hud.game.visible and main.hud.open == "" and not Prefs.get_it("immersive")
	for id: int in warnings:
		var a: Actor = main.actors.get(id)
		if a: _warn(a, warnings[id])
	for a: Actor in main.actors.values():
		if names and a.traits.has("name") and not a.person() and not a.dead:
			if a.id != me.traits.get("ride", 0) and a.position.distance_squared_to(me.position) < 90000.0:
				_name(a)
		if a.person() or not (a.traits.has("shafts") or a.traits.has("wounds")) or a.position.distance_squared_to(me.position) > 950000.0: continue
		var spec := Species.of(a.kind)
		var height: float = clampf(spec.wide * 0.042, 0.36, 1.9) * (0.37 if a.dead else 1.0) * a.traits.get("size", 1.0)
		if not a.dead: height += a.altitude()
		if a.traits.has("wounds"): _wounds(a, height)
		for shaft: Array in a.traits.get("shafts", []):
			_shaft(shaft[0], a.position + shaft[1].rotated(a.view) * 0.64, Vector2.from_angle(a.view + shaft[2]), height, true)
	for s: Dictionary in hunt.shots.values():
		var t: float = 1.0 - clampf(s.left / s.duration, 0.0, 1.0)
		var h := Fight.shot_height(s)
		var way: Vector2 = s.vel.normalized()
		var head := _p(s.pos, h)
		_stroke(_p(s.pos - way * 12.0, 0.04), _p(s.pos, 0.04), Color(DARK, 0.28), 2.1)
		_stroke(_p(s.pos - s.vel * 0.075, h), head, Color(IVORY, 0.42), 1.6)
		if s.kind in ["stone", "bola"]:
			pen.draw_circle(head, 4.0, DARK)
			pen.draw_circle(head, 2.8, Color("d1c5a0"))
			if s.kind == "bola":
				for i in 3:
					var end := head + Vector2.from_angle(t * 20.0 + TAU * i / 3.0) * 10.0
					_stroke(head, end, IVORY, 1.3)
					pen.draw_circle(end, 3.1, DARK)
		else: _shaft(s.kind, s.pos, way, h, false)
	for id: int in trails:
		var a: Actor = main.actors.get(id)
		if a: _trail(a, trails[id])
	for c: Dictionary in contacts: _hit(c)
	if me.dead: return
	if hunt.brace:
		var arc := 0.76 if hunt.long_weapon(me) else 1.16
		var old := Vector2.ZERO
		for i in 25:
			var p := _p(me.position + Vector2.from_angle(hunt.brace_way + arc * (i / 12.0 - 1.0)) * 32.0, 0.10)
			if i: _stroke(old, p, Color(GUARD, 0.78), 2.2)
			old = p
	if hunt.draw >= 0.0:
		var altitude: float = hunt.aim_height + 0.55
		var cursor: Vector2 = main.pointer(altitude)
		var aim := cursor - me.position
		var end := _p(cursor, altitude)
		var distance := minf(aim.length(), 110.0 + 440.0 * hunt.draw)
		var spread := lerpf(0.145, 0.027, hunt.draw) * (0.28 if hunt.steady else 1.0) * (1.8 if me.moving else 1.0)
		var color := GUARD if hunt.steady else IVORY
		for side: float in [-spread, spread]:
			var dir := aim.normalized().rotated(side)
			_stroke(_p(me.position + dir * 23.0, 1.10), _p(me.position + dir * distance, altitude), Color(color, 0.58), 1.2)
		pen.draw_arc(end, 10.0, 0, TAU, 36, DARK, 3.8, true)
		pen.draw_arc(end, 10.0, -PI * 0.5, TAU * hunt.draw - PI * 0.5, 36, color, 2.2, true)
		pen.draw_circle(end, 1.9, color)

## Screen-space lettering keeps the same size for a hatchling and a giant.
## Leave the space above its health bar free while damage numbers float up.
func _name(a: Actor) -> void:
	if a.since - a.hurt_at < 0.88: return
	var scale: float = main.hud.scale.x
	var font: Font = main.hud.game.get_theme_default_font()
	var words: String = a.traits.name
	var size := maxi(8, roundi(13.0 * scale))
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := _p(a.position, hunt.damage_height(a.id)) / scale - Vector2(0, 26)
	p = (main.hud.game.name_point(p, width / scale) * scale + Vector2(-width * 0.5, size * 0.35)).round()
	var color := UI.INK if a.traits.has("tame") else UI.WARN
	pen.draw_string_outline(font, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(3, roundi(5 * scale)), DARK)
	pen.draw_string(font, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _warn(a: Actor, w: Dictionary) -> void:
	if w.way.length_squared() < 0.001: return
	var t: float = 1.0 - w.left / w.long
	var alpha := 0.35 + 0.6 * t
	var length: float = w.reach
	var side: Vector2 = w.way.orthogonal()
	var width := minf(32.0, length * 0.42)
	var fill := PackedVector2Array()
	for signum: float in [-1.0, 1.0]:
		var start := _p(a.position + side * width * signum * 0.58, 0.08)
		var end := _p(a.position + side * width * signum + w.way * length, 0.08)
		if signum < 0.0: fill.append_array(PackedVector2Array([start, end]))
		else: fill.append_array(PackedVector2Array([end, start]))
	pen.draw_colored_polygon(fill, Color(DANGER, 0.055 + 0.09 * t))
	for signum: float in [-1.0, 1.0]:
		var p := _p(a.position + side * width * signum * 0.58, 0.08)
		var q := _p(a.position + side * width * signum + w.way * length, 0.08)
		_stroke(p, q, Color(DANGER, 0.23), 1.5)
		_stroke(p, p.lerp(q, t), Color(DANGER, alpha), 2.6)
		_stroke(q, _p(a.position + w.way * (length + 8.0), 0.08), Color(DANGER, alpha), 1.8)
	var height := clampf(Species.of(a.kind).wide * 0.09, 1.48, 4.0)
	var p := _p(a.position, height)
	pen.draw_arc(p, 8.0, 0.0, TAU, 32, DARK, 4.0, true)
	pen.draw_arc(p, 8.0, -PI * 0.5, t * TAU - PI * 0.5, 32, DANGER, 2.3, true)

func _wounds(a: Actor, height: float) -> void:
	var along := Vector2.from_angle(a.view)
	var full: float = Species.of(a.kind).pic[0] * Art.M * 0.36 * a.traits.get("size", 1.0)
	var zoom := _p(a.position + Vector2.RIGHT * Art.M).distance_to(_p(a.position)) / 54.0
	if zoom < 0.58: return
	for part: String in a.traits.wounds:
		var bad: float = a.traits.wounds[part]
		if bad < 0.05: continue
		var offset: float = {"head": 0.63, "eye": 0.70, "tail": -0.58, "leg": -0.24}.get(part, 0.0)
		var loc := a.position + along * full * offset
		var p := _p(loc, height * (0.45 if part == "leg" else 1.0))
		var axis := (_p(loc + along * 6.0, height) - _p(loc, height)).normalized().rotated(0.92)
		var cut := axis * zoom * clampf(2.2 + bad * 4.0, 2.0, 5.2)
		_stroke(p - cut, p + cut, Color("641b19dc"), zoom * 2.7)
		_stroke(p - cut * 0.64, p + cut * 0.78, Color("c7472be6"), zoom * 1.0)

func _shaft(kind: String, tip: Vector2, way: Vector2, up: float, stuck: bool) -> void:
	var spear := kind == "spear"
	var base := tip - way * (48.0 if spear else 19.0) * (0.78 if stuck else 1.0)
	var p := _p(tip, up)
	var q := _p(base, up + (0.33 if stuck else 0.08))
	var dir := (p - q).normalized()
	var normal := dir.orthogonal()
	var w := 3.5 if spear else 2.1
	_stroke(q, p, DARK, w + 1.6)
	_stroke(q, p, Color("c39965"), w)
	if not stuck:
		pen.draw_colored_polygon(PackedVector2Array([p + dir * w * 1.7, p - dir * w + normal * w, p - dir * w - normal * w]), Color("ded4b9"))
	if not spear:
		for s: float in [-1.0, 1.0]: _stroke(q + normal * s * 2.7, q + dir * 6.0, IVORY, 1.7)
	else: _stroke(q + dir * 2.0, q + dir * 8.0, Color("9d412c"), w + 0.5)

func _trail(a: Actor, m: Dictionary) -> void:
	var phase := inverse_lerp(m.opening, Fight.CLOSE, 1.0 - a.swing)
	if phase <= 0.0: return
	var last := Vector2.ZERO
	for i in 15:
		var t := phase - (14 - i) / 23.0
		if t <= 0.0 or t > 1.0: continue
		var world := a.position + Fight.tip(m.aim, m.reach, m.arc, t)
		var p := _p(world, lerpf(1.58, 0.54, t) if m.heavy and m.arc < 0.4 else 1.04)
		if last != Vector2.ZERO:
			var strength := i / 14.0
			var color := HEAVY if m.heavy else IVORY
			_stroke(last, p, Color(color, 0.19 * strength), 10.5 * strength)
			_stroke(last, p, Color(color, 0.86 * strength), 3.1 * strength)
		last = p

func _hit(c: Dictionary) -> void:
	var p := _p(c.at, 0.96)
	var t: float = (0.54 - c.left) / 0.15
	var color := GUARD if c.label in ["Block", "Parry"] else HEAVY if c.power > 0.62 else IVORY
	if t < 1.0:
		for i in 4:
			var dir := Vector2.from_angle(PI * (i * 0.5 + 0.25))
			_stroke(p + dir * (4.0 + t * 11.0), p + dir * (11.0 + c.power * 9.0 + t * 8.0), Color(color, 1.0 - t), 2.5)
	if c.label != "" and not Prefs.get_it("immersive"):
		var font := ThemeDB.fallback_font
		var at := p - Vector2(65, 32 + t * 5.0)
		var alpha := clampf(c.left * 5.0, 0.0, 1.0)
		pen.draw_string_outline(font, at, c.label, HORIZONTAL_ALIGNMENT_CENTER, 130, 14, 4, Color(DARK, alpha))
		pen.draw_string(font, at, c.label, HORIZONTAL_ALIGNMENT_CENTER, 130, 14, Color(color, alpha))
