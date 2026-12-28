class_name Hunt extends Module
## Fighting and hunting: dodging, bracing, crouching, shooting, taking an animal apart. Also nests, the old king, and how animals look.
## Others may use: danger_near(p), animal noise through main.animals.noise(at, far, by), lay(item, at), Items.DATA[item].ranged.

const BY_HAND := ["raw_meat", "organs", "feather"]      # what comes off without a blade
const TAKE := ["raw_meat", "organs", "animal_fat", "feather", "hide", "thick_hide", "sinew", "claw", "king_tooth", "bone"]
const LEARN := {"raw_meat": 0.3, "hide": 1.5, "thick_hide": 2.0, "sinew": 1.0}
const TONES := [Color(1, 1, 1), Color(1.07, 1.02, 0.95), Color(0.92, 0.94, 0.99), Color(1.05, 0.97, 0.92), Color(0.93, 0.91, 0.87)]
const DODGE := 24.0            # breath it costs
const SWING := 7.0
const RANGED := {      # only used for what nobody else has made
	"bow": ["Bow", {"tool": [5.0, 40.0], "weight": 1.0, "ranged": {"ammo": "arrow", "speed": 760.0, "damage": 27.0, "kind": "arrow"}}, {"stick": 3, "sinew": 2}],
	"sling": ["Sling", {"tool": [4.0, 38.0], "weight": 0.2, "ranged": {"ammo": "stone", "speed": 600.0, "damage": 15.0, "kind": "stone"}}, {"hide": 1, "fibre": 2}],
	"atlatl": ["Atlatl", {"tool": [8.0, 44.0], "weight": 0.6, "ranged": {"ammo": "dart", "speed": 680.0, "damage": 40.0, "kind": "arrow"}}, {"wood": 1, "bone": 1, "fibre": 2}],
	"bola": ["Bola", {"weight": 1.2, "ranged": {"ammo": "bola", "speed": 480.0, "damage": 4.0, "kind": "bola"}}, {"stone": 3, "fibre": 4}],
	"blowgun": ["Blowgun", {"tool": [4.0, 40.0], "weight": 0.5, "ranged": {"ammo": "poison_dart", "speed": 560.0, "damage": 4.0, "kind": "poison"}}, {"wood": 1, "fibre": 1}],
	"arrow": ["Arrow", {"weight": 0.05}, {"stick": 1, "stone": 1, "feather": 1}],
	"dart": ["Dart", {"weight": 0.2}, {"stick": 2, "bone": 1}],
	"poison_dart": ["Poison dart", {"weight": 0.02}, {"stick": 1, "organs": 1}],
}

# host
var safe := {}                 # players rolling out of the way: id -> until when
var shots := {}                # flying things, on every computer: id -> {...}
var next_shot := 1
var king := {}
var breed := 0.0
# this computer
var dash := Vector2.ZERO
var dash_for := 0.0
var shove := Vector2.ZERO
var crouch := false
var brace := false
var brace_way := 0.0
var send := 0.0
var draw := -1.0               # below 0: not drawing a bow
var drawing := ""              # putting this weapon away cancels the draw
var again := 0.0
var aim_line := Node2D.new()

func _ready() -> void:
	Species.register()
	aim_line.z_index = 6
	aim_line.draw.connect(_draw_aim)
	main.add_child.call_deferred(aim_line)
	Objects.KINDS["nest"] = {"node": _nest_node, "reach": 50.0, "say": _nest_say, "use": _nest_use}
	Objects.KINDS["laid"] = {"node": _laid_node, "reach": 40.0, "say": func(_a: Actor, o: Dictionary) -> String: return "Take " + Items.NAMES.get(o.data.item, "it").to_lower(), "use": _laid_use}

func begin() -> void:
	Species.register_items()
	for k: String in RANGED:
		var had := Items.NAMES.has(k)
		if not had or RANGED[k][1].has("ranged") and not Items.DATA.get(k, {}).has("ranged"): Items.add(k, Items.NAMES.get(k, RANGED[k][0]), RANGED[k][1])
		if not Items.RECIPES.has(k): Items.recipe(k, RANGED[k][2], {"group": "Hunting"})
	if main.hosting and king.is_empty() and main.island is World: _crown(true)

func clear() -> void:
	safe.clear()
	shots.clear()
	king = {}
	dash_for = 0.0
	shove = Vector2.ZERO
	crouch = false
	brace = false
	draw = -1.0
	drawing = ""
	aim_line.hide()

func save_world() -> Variant:
	if king.has("id") and main.actors.has(king.id): _note_king(main.actors[king.id])
	var k := king.duplicate(true)
	k.erase("id")
	return {"animals": main.animals.save(), "king": k}
func load_world(d: Variant) -> void:
	main.animals.load_from(d.get("animals", {}))
	king = d.get("king", {})
	for a: Actor in main.actors.values():
		if a.kind == "old_king": king["id"] = a.id

# ------------------------------------------------------------ for others
## 0: nothing to fear, 1: it is right here. Works on every computer
func danger_near(p: Vector2) -> float:
	var worst := 0.0
	for a: Actor in main.actors.values():
		if a.kind == "player" or a.dead or not (Species.hunter(a.kind) or Species.base(a.kind) == "rotback") or a.traits.get("pose", 0) == 1 or a.traits.has("tame"): continue
		var s: Dictionary = Species.ALL[a.kind]
		var far := 1500.0 if a.kind == "old_king" else 850.0
		worst = maxf(worst, clampf(1.0 - a.position.distance_to(p) / far, 0.0, 1.0) * clampf(0.5 + s.damage / 30.0, 0.0, 1.0) * (0.4 if a.traits.has("hid") else 1.0))
	return worst

## Host: something lies on the ground for whoever takes it
func lay(item: String, at: Vector2, n := 1) -> void:
	if item != "" and Items.NAMES.has(item): main.mod.objects.add("laid", at, {"item": item, "n": n})

func dodging(p: Actor) -> bool: return p.kind == "player" and safe.get(p.id, 0) > Time.get_ticks_msec()
func push(p: Actor, way: Vector2, far: float) -> void:
	if p.kind == "player" and far > 0.0: main.tell(p.id, "hunt_push", way * far)

func long_weapon(a: Actor) -> bool: return Items.TOOLS.get(a.hold, [0, 0])[1] >= 65.0 or Items.DATA.get(a.hold, {}).get("tags", []).has("spear")

## Somebody holds a spear against what comes at them
func braced(p: Actor, a: Actor) -> bool:
	if p.kind != "player" or not p.traits.has("brace") or not long_weapon(p): return false
	if absf(Vector2.from_angle(p.traits.brace).angle_to(a.position - p.position)) > 0.75: return false
	main.animals.hurt(a, Items.TOOLS[p.hold][0] * main.strength(p) * 3.5, p, {"part": "head" if main.animals.rng.randf() < 0.3 else "body", "kind": "brace"})
	push(p, (p.position - a.position).normalized(), 40.0)
	main.mod.sound.everywhere("hit", p.position, 0.6, 2.0)
	main.mod.fx.everywhere("shake", "", p.position, Vector2.ZERO, 0.7)
	return true

# ------------------------------------------------------------ this computer
func ranged(item: String) -> Dictionary: return Items.DATA.get(item, {}).get("ranged", {})

func aiming() -> bool: return draw >= 0.0 or brace

## Asked by main before a blow. False: no blow now
func swing() -> bool:
	if not main.me.hand_action.is_empty() or main.me.doing in ["dodge", "climb"]: return false
	if not ranged(main.me.hold).is_empty() and main.me.bag.get(ranged(main.me.hold).ammo, 0) > 0:
		if draw < 0.0 and again <= 0.0:
			draw = 0.0
			drawing = main.me.hold
			main.ask("hunt_draw", true)
			if main.me.held_kind() == "bow": main.mod.sound.play("quiver", main.me.position, 1.0, 0.68, main.me.id)
		return false
	if main.me.wind < SWING * 0.8: return false
	main.me.wind -= SWING
	return true

func press(code: Key) -> bool:
	if code != KEY_ALT or main.me.dead or dash_for > 0.0 or main.me.wind < DODGE or not main.can_move(main.me): return false
	dodge(main.me.ahead() * (1.0 if main.me.moving else -1.0))
	return true

func dodge(way: Vector2) -> void:
	main.me.wind -= DODGE
	dash = way.normalized()
	dash_for = 0.26
	if draw >= 0.0: _lower()
	main.ask("hunt_dodge")

func _lower() -> void:
	draw = -1.0
	drawing = ""
	main.ask("hunt_draw", false)

func speed(a: Actor) -> float: return (0.5 if crouch else 1.0) * (0.3 if brace and long_weapon(a) else 1.0) * (0.55 if draw >= 0.0 else 1.0)

func _mine(dt: float) -> void:
	var me: Actor = main.me
	again -= dt
	var free: bool = not me.dead and not main.hud.typing() and main.hud.open == ""
	var c := free and Input.is_physical_key_pressed(KEY_CTRL)
	if c != crouch and DisplayServer.get_name() != "headless": sneak(c)
	free = free and me.hand_action.is_empty() and dash_for <= 0.0 and me.doing not in ["climb", "dodge"]
	var b := free and (Input.is_physical_key_pressed(KEY_F) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	send -= dt
	if DisplayServer.get_name() != "headless": hold_spear(b and long_weapon(me), (main.get_global_mouse_position() - me.position).angle())
	if draw >= 0.0 and (not free or drawing != me.hold): _lower()
	if draw >= 0.0:
		if me.held_kind() == "bow" and draw < 0.50 and draw + dt / 0.75 >= 0.50:
			main.mod.sound.play("nock", me.position, 1.12, 0.54, me.id)
		draw = minf(1.0, draw + dt / 0.75)
		me.face(main.get_global_mouse_position() - me.position)
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_physical_key_pressed(KEY_SPACE):
			shoot(main.get_global_mouse_position() - me.position, draw, b)
			_lower()
	if dash_for > 0.0:
		dash_for -= dt
		me.position = main.island.slide(me.position, dash * 300.0 * minf(dt, 0.05), 9.0, func(p: Vector2) -> bool: return main.passable(me, p))
		me.goal = me.position
	if shove.length() > 2.0:
		var go := shove * minf(1.0, dt * 7.0)
		shove -= go
		me.position = main.island.slide(me.position, go.limit_length(24.0), 9.0, func(p: Vector2) -> bool: return main.passable(me, p))
		me.goal = me.position
	aim_line.position = me.position
	aim_line.visible = aiming()
	if aim_line.visible: aim_line.queue_redraw()

func sneak(on: bool) -> void:
	crouch = on
	main.ask("hunt_crouch", on)

func hold_spear(on: bool, way: float) -> void:
	if on == brace and (not on or send > 0.0 or absf(angle_difference(way, brace_way)) < 0.12): return
	brace = on
	brace_way = way
	send = 0.15
	if on: main.me.face(Vector2.from_angle(way))
	main.ask("hunt_brace", [on, way])

func shoot(aim: Vector2, power: float, steady := false) -> void:
	again = 0.25
	if power > 0.2: main.ask("hunt_shoot", [aim, power, steady])

func _draw_aim() -> void:
	var c := Color(1, 1, 1, 0.55)
	if brace: aim_line.draw_line(Vector2.from_angle(brace_way) * 26.0 + Vector2(0, -14), Vector2.from_angle(brace_way) * 74.0 + Vector2(0, -14), c, 1.5)
	if draw < 0.0: return
	var aim: Vector2 = main.get_global_mouse_position() - main.me.position
	var wide := lerpf(0.16, 0.025, draw)
	for s: float in [-wide, wide]: aim_line.draw_line(aim.normalized().rotated(s) * 34.0, aim.normalized().rotated(s) * minf(aim.length(), 90.0 + 260.0 * draw), c, 1.0)
	aim_line.draw_arc(aim, 9.0, 0.0, TAU * draw, 20, c, 1.5)

# ------------------------------------------------------------ messages
func asked(a: Actor, what: String, d: Variant) -> bool:
	match what:
		"hunt_crouch":
			if d is bool: main.animals.show(a, "crouch", d, false)
		"hunt_brace":
			if d is Array and d.size() == 2 and d[0] is bool and d[1] is float and is_finite(d[1]): main.animals.show(a, "brace", snappedf(d[1], 0.05) if d[0] and long_weapon(a) else INF, INF)
		"hunt_draw":
			if d is bool:
				var aim: bool = d and a.hand_action.is_empty() and not ranged(a.hold).is_empty() and main.can_act(a)
				main.animals.show(a, "drawing", a.hold if aim else "", "")
		"hunt_dodge":
			if Time.get_ticks_msec() > safe.get(a.id, 0) + 350:
				safe[a.id] = Time.get_ticks_msec() + 430
			# The dash can be repeated sooner than its protection from damage.
			if a.doing != "dodge" or a.doing_for <= 0.12:
				main.tell_all("fx_pose", [a.id, "dodge", 0.38])
		"hunt_shoot":
			if d is Array and d.size() == 3 and d[0] is Vector2 and d[0].is_finite() and d[1] is float and d[2] is bool and main.can_act(a): _shoot(a, d[0], clampf(d[1], 0.2, 1.0), d[2])
		_: return false
	return true

func told(what: String, d: Variant) -> bool:
	match what:
		"hunt_push": shove += d
		"hunt_shot":
			var n := Node2D.new()
			n.z_index = 4
			var kind: String = d[4]
			n.draw.connect(func() -> void: _draw_shot(n, kind))
			n.position = d[1] + Vector2(0, -16)
			n.rotation = d[2].angle()
			main.entities.add_child(n)
			shots[d[0]] = {"node": n, "pos": d[1], "vel": d[2], "left": d[3], "kind": kind}.merged(shots.get(d[0], {}), true)
			match kind:
				"stone": main.mod.sound.play("sling_cast", d[1])
				"bola": main.mod.sound.play("bola_cast", d[1], 0.78)
				_: main.mod.sound.play("bow", d[1], 1.0 if kind == "arrow" else 1.4, 1.0)
		"hunt_stop":
			if shots.has(d):
				shots[d].node.queue_free()
				shots.erase(d)
		_: return false
	return true

func _draw_shot(n: Node2D, kind: String) -> void:
	match kind:
		"stone": n.draw_circle(Vector2.ZERO, 2.4, Color(0.55, 0.53, 0.50))
		"bola":
			for i in 3:
				var p := Vector2.from_angle(i * TAU / 3.0) * 8.0
				n.draw_line(Vector2.ZERO, p, Color(0.62, 0.55, 0.40), 1.0)
				n.draw_circle(p, 2.6, Color(0.45, 0.43, 0.40))
		"poison": n.draw_line(Vector2(-7, 0), Vector2(5, 0), Color(0.50, 0.62, 0.30), 1.4)
		_:
			n.draw_line(Vector2(-17, 0), Vector2(8, 0), Color(0.50, 0.38, 0.24), 1.6)
			n.draw_line(Vector2(8, 0), Vector2(13, 0), Color(0.70, 0.70, 0.72), 2.6)
			n.draw_line(Vector2(-17, -2), Vector2(-11, 0), Color(0.90, 0.88, 0.82), 1.4)
			n.draw_line(Vector2(-17, 2), Vector2(-11, 0), Color(0.90, 0.88, 0.82), 1.4)

func _shoot(a: Actor, aim: Vector2, power: float, steady: bool) -> void:
	var r := ranged(a.hold)
	if a.busy > 0.0 or not a.hand_action.is_empty() or a.doing in ["climb", "dodge"] or r.is_empty() or a.bag.get(r.ammo, 0) <= 0 or aim.length() < 4.0: return
	a.busy = 0.5
	a.body.effort(0.8)
	main.give(a, r.ammo, -1)
	var skill: float = main.mod.craft.skill(a, "hunting")
	var wild := lerpf(0.15, 0.02, power) * lerpf(1.0, 0.35, skill) * (0.5 if steady else 1.0) * (1.6 if a.moving else 1.0)
	var way := aim.normalized().rotated(main.animals.rng.randfn(0.0, wild * 0.5))
	var id := next_shot
	next_shot += 1
	if a.held_kind() == "bow": main.tell_all("fx_pose", [a.id, "bow", 0.22])
	else: main.tell_all("swing", a.id)
	var from := a.position + way * 20.0
	shots[id] = {"by": a.id, "damage": r.damage * power * main.strength(a), "ammo": r.ammo}
	var v: Vector2 = way * r.speed * lerpf(0.5, 1.0, power)
	main.tell_all("hunt_shot", [id, from, v, 0.8, r.kind])
	if a.hold == r.ammo and a.bag.get(a.hold, 0) <= 0: a.hold = ""
	main.tell_stats(a)

func _fly(dt: float) -> void:
	for id: int in shots.keys():
		var s: Dictionary = shots[id]
		if not s.has("node"): continue
		var step: Vector2 = s.vel * dt
		s.left -= dt
		s.pos += step
		s.node.position = s.pos + Vector2(0, -16.0 * clampf(s.left / 0.3, 0.1, 1.0))
		if s.kind == "bola": s.node.rotation += dt * 22.0
		if not main.hosting:
			if s.left < -0.5: told("hunt_stop", id)
			continue
		var hit := _hit_by(s, step)
		if hit or s.left <= 0.0 or _blocked(s.pos): _end(id, s, hit)

func _hit_by(s: Dictionary, step: Vector2) -> Actor:
	var by: Actor = main.actors.get(s.by)
	# A titanosaur's hit region can extend more than 350 units from the hips.
	for a: Actor in main.animals.near(s.pos, 480.0 + step.length()):
		if a.kind == "player" or a.dead: continue
		if by and a.mind.get("tame", {}).get("owner", "") == by.title and by.title != "": continue      # over one's own
		var spec := Species.of(a.kind)
		var size: float = a.traits.get("size", 1.0)
		var mid := a.position - Vector2(0, spec.get("flies", 0.0) * a.traits.get("alt", 0) + spec.wide * 0.3)
		for k in 3:
			var l: Vector2 = (s.pos - step * (k / 3.0) - mid).rotated(-a.ahead().angle())
			if pow(l.x / (spec.pic[0] * Art.M * 0.36 * size), 2.0) + pow(l.y / ((spec.wide + 5.0) * size), 2.0) < 1.0: return a
	return null

func _blocked(p: Vector2) -> bool:
	for id: int in main.island.near(p, 13.0):
		var t: Dictionary = main.island.things[id]
		if t.left > 0 and t.kind == "tree" or t.kind == "rock": return true
	for o: Dictionary in main.mod.objects.near(p, 60.0):
		if main.mod.objects.solid(o) > o.pos.distance_to(p): return true
	return false

func _end(id: int, s: Dictionary, hit: Actor) -> void:
	var by: Actor = main.actors.get(s.by)
	var rng: RandomNumberGenerator = main.animals.rng
	main.tell_all("hunt_stop", id)
	if hit == null:
		if s.left > 0.0:
			main.mod.sound.everywhere("ricochet", s.pos, 1.2 if s.kind == "stone" else 0.78, 0.83)
		elif main.island.ground(s.pos) in [Island.RIVER, Island.POND, Island.DEEP, Island.SHALLOW]:
			main.mod.sound.everywhere("splash", s.pos, 1.35, 0.65)
		if rng.randf() < 0.75 or s.kind == "bola": lay(s.ammo, s.pos)
		return
	var m := hit.mind
	var falls := clampf(0.6 + s.left, 0.6, 1.0)      # weaker at the end of its flight
	match s.kind:
		"bola":
			if Species.of(hit.kind).mass <= 5.0: m.stuck = 7.0
			lay(s.ammo, hit.position)
		"poison": m.poison = 11.0
		_: if rng.randf() < 0.65: m.arrows[s.ammo] = m.arrows.get(s.ammo, 0) + 1
	main.animals.hurt(hit, s.damage * falls, by, {"aim": s.pos - hit.position, "kind": s.kind})

# ------------------------------------------------------------ bodies
func blade(a: Actor) -> bool:
	if a.hold in ["axe", "spear"]: return true
	var tags: Array = Items.DATA.get(a.hold, {}).get("tags", [])
	return tags.has("blade") or tags.has("knife") or "knife" in a.hold

func reach(a: Actor) -> Dictionary:
	for b: Actor in main.actors.values():
		if b.kind == "player" or not b.dead: continue
		var d: float = b.position.distance_to(a.position) - Species.of(b.kind).wide * b.traits.get("size", 1.0) * 0.8
		if d < 46.0: return {"do": "butcher", "id": b.id, "say": "Butcher" if not b.traits.get("bare", false) or blade(a) else "Needs a blade", "near": minf(b.position.distance_to(a.position), maxf(d, 0.0))}
	if crouch_of(a) and not a.traits.get("mud", false) and (main.island.can_drink(a.position) or Species.biome(main.island, a.position) == "swamp"): return {"do": "mud", "say": "Smear mud", "near": 49.0}
	return {}

func crouch_of(a: Actor) -> bool: return a.traits.get("crouch", false) or (a == main.me and crouch)

func use(a: Actor, r: Dictionary) -> bool:
	if r.do == "mud":
		main.animals.show(a, "mud", true, false)
		a.set_meta("mud", 260.0)
		main.mod.sound.everywhere("splash", a.position, 0.8, 0.6)
		return true
	if r.do != "butcher": return false
	var b: Actor = main.actors.get(r.id)
	if b and b.dead: butcher(a, b)
	return true

func butcher(a: Actor, b: Actor) -> void:
	var loot: Dictionary = b.mind.get("loot", {})
	var sharp := blade(a)
	var skill: float = main.mod.craft.skill(a, "butchering")
	for k: String in TAKE:
		if loot.get(k, 0) <= 0 or not (sharp or k in BY_HAND): continue
		var n := mini(loot[k], 2 if skill > 0.5 else 1)
		loot[k] -= n
		if loot[k] <= 0: loot.erase(k)
		main.mod.craft.learn(a, "butchering", LEARN.get(k, 0.5))
		main.mod.sound.everywhere("chop", b.position, 1.5, 0.4)
		if k in ["hide", "thick_hide"] and main.animals.rng.randf() > 0.65 + skill * 0.35 + (0.1 if not a.hold in ["axe", "spear"] else 0.0): main.tell(a.id, "note", "Hide ruined")
		else: main.gained(a, k, n)
		if k == "bone" and Items.NAMES.has("marrow") and (a.hold == "axe" or "hammer" in a.hold): main.gained(a, "marrow")
		break
	for k: String in b.mind.get("arrows", {}): main.gained(a, k, b.mind.arrows[k])
	b.mind["arrows"] = {}
	b.mind["stripped"] = true
	main.mod.tracks.bleed(b.position, 0.3)
	main.animals.ready(b)
	if loot.is_empty(): main.animals.gone(b)

# ------------------------------------------------------------ nests and things on the ground
func _picture(name: String, wide: float, foot := 0.62) -> Node2D:
	var n := Node2D.new()
	for sh: bool in [true, false]:
		var s := Sprite2D.new()
		s.name = "shadow" if sh else "art"
		s.texture = Art.picture(name + ("_shadow" if sh else ""))
		var w := wide * (1.6 if sh else 1.0)
		s.scale = Vector2.ONE * w * Art.M / s.texture.get_width()
		s.offset = Vector2(0, (0.5 - foot) * s.texture.get_height())
		if sh: Art.as_shadow(s)
		n.add_child(s)
	return n

func _nest_node(o: Dictionary) -> Node2D: return _picture("nest%d" % clampi(o.data.eggs, 0, 3), 1.5 * clampf(sqrt(Species.of(o.data.kind).mass) * 0.6, 0.7, 2.4))
func _laid_node(o: Dictionary) -> Node2D:
	return _picture("nest_egg" if o.data.item.begins_with("egg") else "nest_bundle", 0.8)
func _laid_use(a: Actor, o: Dictionary) -> void:
	main.gained(a, o.data.item, o.data.n)
	main.mod.objects.remove(o.id)

func nest_changed(o: Dictionary) -> void: main.mod.objects.changed(o.id)

func _nest_say(a: Actor, o: Dictionary) -> String:
	return "Take egg" if o.data.eggs > 0 and (o.data.get("owner", "") in ["", a.title]) else ""
func _nest_use(a: Actor, o: Dictionary) -> void:
	if o.data.eggs <= 0: return
	o.data.eggs -= 1
	main.gained(a, "egg_" + o.data.kind)
	nest_changed(o)
	if o.data.get("owner", "") != "": return
	var parent: Actor
	for b: Actor in main.animals.near(o.pos, 460.0):      # the parents
		if b.kind != o.data.kind or b.dead or b.mind.age < Species.GROWN: continue
		if parent == null or b.id == o.data.get("mother", 0): parent = b
		main.animals.wake(b)
		if Species.of(b.kind).temper == "flee" and Species.of(b.kind).mass < 3.0 and Species.base(b.kind) != "ashstrider": continue
		b.mind.mad = 9.0
		b.mind.prey = a.id
		if Species.base(b.kind) in ["ashstrider", "bellower"]:
			b.mind.panic = 0.0
			main.animals._charge(b, a, false)
	if parent: main.animals.calls.say(parent, "alarm", "player")
	else: main.mod.sound.everywhere("leaves", o.pos, 1.1, 0.6)

func _nests(t: float) -> void:
	var animals: Animals = main.animals
	for o: Dictionary in main.mod.objects.of("nest"):
		var mine: String = o.data.get("owner", "")
		if o.data.eggs <= 0:
			o.data["left"] = minf(o.data.get("left", 0.0), 60.0) - t
			if o.data.left <= 0.0: main.mod.objects.remove(o.id)
			continue
		if mine != "" and not main.fires.values().any(func(f: Thing) -> bool: return f.fuel > 0.0 and f.position.distance_to(o.pos) < 130.0): continue      # it needs warmth
		o.data["left"] = o.data.get("left", 200.0) - t
		if o.data.left > 0.0 or not main.players().any(func(p: Actor) -> bool: return p.position.distance_to(o.pos) < Animals.GONE - 300.0): continue
		for i in o.data.eggs:
			var a := animals.make(o.data.kind, o.pos + Vector2.from_angle(i * 2.1) * 16.0, 0.02)
			a.mind.herd = o.data.get("herd", 0)
			a.mind.mother = o.data.get("mother", 0)
			a.mind.full = 60.0
			animals.births += 1
			if mine != "": main.mod.taming.own(a, mine)
			if i == 0: animals.calls.say(a, "offspring")
		animals.fewer(o.data.kind, o.pos, -0.12)
		o.data.eggs = 0
		o.data.left = 90.0
		nest_changed(o)

func _breed() -> void:
	var animals: Animals = main.animals
	var spring: bool = main.mod.sky.season == Weather.SPRING
	for a: Actor in main.actors.values():
		if a.kind == "player" or a.dead or a.mind.is_empty() or a.mind.male or a.mind.age < Species.GROWN or a.mind.mated > 0.0 or a.mind.panic > 0.0 or a.mind.full < 40.0 or a.mind.wet < 40.0 or a.mind.age > Species.OLD * 0.9: continue
		var s := Species.of(a.kind)
		if not s.has("young") or s.temper == "ambush" or animals.rng.randf() > (0.10 if spring else 0.025) * s.get("nests", 1.0): continue
		var mate := animals.near(a.position, 600.0).filter(func(b: Actor) -> bool: return b.kind == a.kind and not b.dead and b.mind.male and b.mind.age > Species.GROWN and b.mind.tame.get("owner", "") == a.mind.tame.get("owner", ""))
		if mate.is_empty() or main.mod.objects.near(a.position, 900.0, "nest").size() > 2 or animals.count(a.kind, a.position) > s.around * 1.5 + 2: continue
		var p: Vector2 = a.position + Vector2.from_angle(animals.rng.randf() * TAU) * (s.wide + 20.0)
		if not main.island.walkable(p) or not main.island.near(p, 40.0).is_empty(): continue
		a.mind.mated = main.DAY * (1.0 if s.eats == "plants" else 2.4)
		animals.calls.say(a, "courtship")
		a.mind.full -= 40.0
		a.mind.home = p
		var d := {"kind": a.kind, "eggs": animals.rng.randi_range(1, s.young), "left": main.DAY * 0.6, "herd": a.mind.herd, "mother": a.id}
		if not a.mind.tame.is_empty(): d["owner"] = a.mind.tame.owner
		main.mod.objects.add("nest", p, d)

# ------------------------------------------------------------ the old king
func land_of_king() -> Vector2:
	var s: Vector2 = main.island.start
	return s * maxf(0.0, 1.0 - 17000.0 / maxf(1.0, s.length()))
const REALM := 14500.0

func _crown(first := false) -> void:
	var animals: Animals = main.animals
	for i in 60:
		var p := land_of_king() + Vector2.from_angle(animals.rng.randf() * TAU) * animals.rng.randf() * REALM * 0.8
		if not main.island.walkable(p) or p.distance_to(main.island.start) < 9000.0: continue
		king = {"at": p, "to": p, "hp": Species.ALL.old_king.hp, "name": Animals.FIRST[animals.rng.randi() % Animals.FIRST.size()] + Animals.LAST[animals.rng.randi() % Animals.LAST.size()], "roar": 60.0, "mind": {"age": 9.0, "scars": 2, "male": true}, "dead": 0.0, "since": 0.0 if first else main.days}
		return

func _note_king(a: Actor) -> void:
	king.at = a.position
	king.hp = a.hp
	king.mind = main.animals.pack(a)[7]

func king_away(a: Actor) -> void:
	if not a.dead: _note_king(a)
	king.erase("id")
	main.animals.gone(a)

func _king(t: float) -> void:
	if king.is_empty(): return
	var animals: Animals = main.animals
	if king.dead > 0.0:      # another one grows into his place
		king.dead -= t
		if king.dead <= 0.0: _crown()
		return
	var a: Actor = main.actors.get(king.get("id", 0))
	if a: king.at = a.position
	else:
		var d: Vector2 = king.to - king.at
		if d.length() < 80.0:
			for i in 12:
				var p := land_of_king() + Vector2.from_angle(animals.rng.randf() * TAU) * sqrt(animals.rng.randf()) * REALM
				if main.island.walkable(p):
					king.to = p
					break
		else: king.at += d.limit_length(55.0 * t)
		king.hp = minf(Species.ALL.old_king.hp, king.hp + t * 0.8)
		for p: Actor in main.players():
			if p.position.distance_to(king.at) > 2300.0 or (main.days <= 1 and p.position.distance_to(main.island.start) < 5000.0): continue
			var at := animals.spot("old_king", king.at, 0.0, 500.0)
			if at == Vector2.INF or main.players().any(func(q: Actor) -> bool: return q.position.distance_to(at) < 900.0): continue
			a = animals.make("old_king", at, 9.0)
			a.mind.merge(king.mind.duplicate(true), true)
			a.mind.name = king.name
			a.hp = king.hp
			a.mind.home = at
			animals.ready(a)
			king["id"] = a.id
			break
	if a and not a.dead and a.mind.do in ["idle", "walk"]: a.mind.home = a.mind.home.lerp(king.to, 0.004)
	king.roar -= t
	if king.roar > 0.0: return
	king.roar = animals.rng.randf_range(80.0, 170.0)
	if a and a.mind.do == "sleep": return
	# Heard well beyond the distance at which the king has a live actor.
	main.mod.sound.everywhere("roar_old_king", a.position if a else king.at, 0.92, 1.4, a.id if a else 0)
	if a: animals.noise(a.position, 1400.0, a)

func died(a: Actor) -> void:
	if a.kind == "old_king":
		king.erase("id")
		king["dead"] = main.DAY * 6.0
		main.tell_all("note", king.get("name", "The old king") + " is dead.")
	if a.kind == "player":
		for k: String in ["crouch", "brace", "mud"]: a.traits.erase(k)

# ------------------------------------------------------------ steps
func host_step(_dt: float) -> void: pass

func host_tick() -> void:
	breed += 0.5
	_king(0.5)
	for p: Actor in main.players():
		if p.dead or p.traits.get("drawing", p.hold) != p.hold: p.traits.erase("drawing")
		if not p.traits.get("mud", false): continue
		var left: float = p.get_meta("mud", 0.0) - 0.5 * (1.0 + 6.0 * main.mod.sky.rain)
		p.set_meta("mud", left)
		if left <= 0.0 or main.island.ground(p.position) == Island.RIVER and p.moving: main.animals.show(p, "mud", false, false)
	if breed < 5.0: return
	_nests(breed)
	_breed()
	main.animals.recover(breed)
	breed = 0.0

func gathered(a: Actor, t: Dictionary) -> void:
	if t.kind in ["tree", "rock"]: main.animals.noise(a.position, 420.0 if a.hold == "axe" else 200.0, a)

func step(dt: float) -> void:
	if main.me == null: return
	_mine(dt)
	_fly(dt)
	for a: Actor in main.actors.values():
		if a.kind != "player": _dress(a, dt)
		else:
			a.scale.y = 0.88 if crouch_of(a) and not a.dead else 1.0
			a.art.self_modulate = Color(0.72, 0.62, 0.50) if a.traits.get("mud", false) else Color.WHITE

## What stands in the traits of an animal, made visible
func _dress(a: Actor, dt: float) -> void:
	var t := a.traits
	var size: float = t.get("size", 1.0)
	a.scale = Vector2.ONE * size
	var s := Species.of(a.kind)
	if s.has("flies"):
		var alt := move_toward(a.get_meta("alt", 0.0), s.flies * t.get("alt", 0) if not a.dead else 0.0, dt * 110.0)
		a.set_meta("alt", alt)
		a.art.position.y = -alt / size
		a.over.position.y = -alt / size
		a.art.z_index = 7 if alt > 30.0 else 0
		if alt > 6.0: a.moving = true
	a.shadow.visible = not t.has("hid")
	var c: Color = TONES[t.get("tone", 0) % TONES.size()]
	if t.get("scars", 0) > 0: c = c * Color(0.86, 0.80, 0.80)
	if t.has("hid"): c *= Color(0.72, 0.88, 0.91, 0.84)
	a.art.self_modulate = a.art.self_modulate.lerp(c, minf(1.0, dt * 6.0))
	a.art.rotation = sin(a.walk * 0.8) * 0.09 * t.get("limp", 0.0) if a.moving else 0.0
	var tag: Label = a.get_meta("tag") if a.has_meta("tag") else null
	var shown: bool = t.has("name") and not a.dead and a.position.distance_to(main.me.position) < 300.0
	if shown and tag == null:
		tag = UI.text(t.name, "small", UI.WARN if not t.has("tame") else UI.INK)
		tag.z_index = 6
		tag.add_theme_constant_override("outline_size", 4)
		a.add_child(tag)
		a.set_meta("tag", tag)
	if tag:
		tag.visible = shown
		if shown:
			tag.text = t.name
			tag.scale = Vector2.ONE / size
			tag.position = Vector2(-tag.size.x / 2.0 / size, -s.pic[0] * 7.0 - 26.0 / size)
