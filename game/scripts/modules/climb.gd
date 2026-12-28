class_name Climb extends Module
## Ropes, pitons and falling. Steps in caves come from cave.gd, cliffs on the surface from island.cliff(p) when the land has them.

const TALL := 11.0             # units on the screen for a metre of rock (as in cave_view.gd)

var steps := []                # steps close to me
var look := 0.0
var from := Vector2.INF        # I am climbing from here
var to := Vector2.INF
var part := 0.0
var takes := 1.0
var fell := {}                 # a step I just ran off
var climbing := {}             # host, seconds left before both hands are free

func _ready() -> void:
	Items.add("rope", "Rope", {"weight": 1.2})
	Items.add("piton", "Piton", {"weight": 0.2})
	if not Items.RECIPES.has("rope"): Items.recipe("rope", {"fibre": 6}, {"group": "Tools"})
	Items.recipe("piton", {"stick": 1, "stone": 1}, {"group": "Tools", "makes": 2})
	for k: String in ["rope", "piton"]: Items.RECIPE_NOTE[k] = ""
	Objects.KINDS["ledge_rope"] = {"node": func(o: Dictionary) -> Node2D:
		var n := Node2D.new()
		n.add_child(Caves.picture("cave_post"))
		var line := Line2D.new()
		var high: float = o.data.high * TALL
		line.points = PackedVector2Array([Vector2(1, -8), Vector2(3, 8), Vector2(1, high * 0.5), Vector2(4, high + 14.0)])
		line.width = 2.2
		line.default_color = Color(0.50, 0.40, 0.25)
		line.z_index = 1
		n.add_child(line)
		return n}

func clear() -> void:
	steps.clear()
	to = Vector2.INF
	fell = {}
	climbing.clear()
	look = 0.0

func can_move(a: Actor) -> bool: return a != main.me or to == Vector2.INF

func top(e: Dictionary) -> float: return e.y - e.high * TALL
func rope_at(e: Dictionary) -> bool: return not main.mod.objects.near(Vector2((e.left + e.right) * 0.5, top(e)), 260.0, "ledge_rope").filter(func(o: Dictionary) -> bool: return o.data.id == e.id).is_empty()

## One cannot walk through a step. Who runs over the edge falls
func passable(a: Actor, p: Vector2) -> int:
	if a != main.me: return 0
	for e: Dictionary in steps:
		if p.x < e.left or p.x > e.right or p.y <= top(e) or p.y >= e.y or a.position.y > top(e) and a.position.y < e.y: continue
		if a.position.y <= top(e) and a.running: fell = e
		return -1
	return 0

func step(dt: float) -> void:
	look -= dt
	if look <= 0.0:
		look = 0.3
		steps = Island.cave.ledges_near(main.me.position, 500.0) if Island.cave and Island.cave.zone(main.me.position) else []
	if not fell.is_empty():
		var e := fell
		fell = {}
		main.me.position = _foot(e, main.me.position.x)
		main.me.goal = main.me.position
		main.mod.fx.shake(0.4)
		main.ask("climb_fall", e.id)
	if to == Vector2.INF: return
	part += dt / takes
	# Pull up in alternating reaches, with a brief pause to replant each foot.
	var beats := float(maxi(2, roundi(takes * 2.7)))
	var t := clampf(part, 0.0, 1.0)
	main.me.position = from.lerp(to, t - sin(t * TAU * beats) * 0.48 / (TAU * beats))
	main.me.goal = main.me.position
	main.me.moving = true
	if part >= 1.0 or main.me.dead: to = Vector2.INF

func _foot(e: Dictionary, x: float) -> Vector2: return _clear(e, Vector2(x, e.y + 16.0), 1.0)
func _head(e: Dictionary, x: float) -> Vector2: return _clear(e, Vector2(x, top(e) - 14.0), -1.0)
func _clear(e: Dictionary, p: Vector2, way: float) -> Vector2:
	var mid: float = (e.left + e.right) * 0.5
	for i in 10:
		if main.island.walkable(p): return p
		p = Vector2(lerpf(p.x, mid, 0.35), p.y + way * 4.0)
	return p

# ------------------------------------------------------------ what can be climbed
func _step_by(a: Actor, far := 46.0) -> Dictionary:
	if Island.cave == null or not Island.cave.zone(a.position): return {}
	for e: Dictionary in Island.cave.ledges_near(a.position, 400.0):
		if a.position.x < e.left - 10.0 or a.position.x > e.right + 10.0: continue
		if absf(a.position.y - e.y) < far and a.position.y >= e.y - 2.0: return {"e": e, "up": true}
		if absf(a.position.y - top(e)) < far and a.position.y <= top(e) + 2.0: return {"e": e, "up": false}
	return {}

## On the surface: the far side of a cliff in front of somebody, or INF
func _over_cliff(a: Actor) -> Vector2:
	if not main.island.has_method("cliff") or Island.cave and Island.cave.zone(a.position): return Vector2.INF
	var seen := false
	for i in range(1, 14):
		var p := a.position + a.ahead() * i * 18.0
		var steep: float = main.island.cliff(p)
		if steep > 0.5 or not main.island.walkable(p) and steep > 0.1: seen = true
		elif not seen and i > 4: return Vector2.INF
		elif seen and main.island.walkable(p): return p + a.ahead() * 10.0
	return Vector2.INF

func _friend_by(a: Actor) -> Actor:
	for b: Actor in main.players(): if b != a and not b.dead and b.position.distance_to(a.position) < 48.0: return b
	return null

func reach(a: Actor) -> Dictionary:
	if a.traits.has("climb") or a.traits.get("storey", 0) > 0: return {}
	var s := _step_by(a)
	if s.is_empty():
		var over := _over_cliff(a)
		if over == Vector2.INF: return {}
		if a.position.distance_to(over) <= 86.0 and absf(main.mod.hands.elevation(over) - main.mod.hands.elevation(a.position)) <= 1.65:
			return {"do": "climb", "how": "scramble", "say": "Scramble", "near": 39.0, "to": over}
		if a.bag.get("rope", 0) > 0 or a.bag.get("piton", 0) > 0: return {"do": "climb", "how": "cliff", "say": "Climb", "near": 44.0, "to": over}
		return {"do": "climb", "how": "", "say": "Needs a rope", "near": 57.0}
	var e: Dictionary = s.e
	var r := {"do": "climb", "near": 38.0, "e": e, "up": s.up}
	if rope_at(e): return r.merged({"how": "rope", "say": "Climb up" if s.up else "Climb down"})
	if not s.up and a.bag.get("rope", 0) > 0:
		var b := _friend_by(a)
		if b and b.position.y < e.y: return r.merged({"how": "lower", "say": "Lower " + b.title, "who": b.id})
		return r.merged({"how": "tie", "say": "Tie rope"})
	if a.bag.get("piton", 0) > 0: return r.merged({"how": "piton", "say": "Climb up" if s.up else "Climb down"})
	return r.merged({"how": "", "say": "Needs a rope"}) if s.up else r.merged({"how": "bare", "say": "Climb down"})

func use(a: Actor, r: Dictionary) -> bool:
	if r.do != "climb": return false
	match r.how:
		"": pass
		"tie":
			main.give(a, "rope", -1)
			main.mod.objects.add("ledge_rope", Vector2(a.position.x, top(r.e) - 4.0), {"id": r.e.id, "high": r.e.high})
			main.mod.craft.learn(a, "climbing", 1.0)
		"lower":
			var b: Actor = main.actors[r.who]
			_climb(b, _foot(r.e, b.position.x), r.e.high * 0.7)
			a.body.effort(3.0)
		"scramble":
			_climb(a, r.to, 0.83)
			main.mod.craft.learn(a, "climbing", 0.2)
			a.body.effort(1.3)
		"cliff":
			var high: float = a.position.distance_to(r.to) / Art.M
			if a.bag.get("rope", 0) <= 0: main.give(a, "piton", -1)
			_go(a, r.to, high, 0.02 if a.bag.get("rope", 0) > 0 else 0.22)
		_:
			if r.how == "piton": main.give(a, "piton", -1)
			_go(a, _head(r.e, a.position.x) if r.up else _foot(r.e, a.position.x), r.e.high, {"rope": 0.0, "piton": 0.22, "bare": 0.55}[r.how])
	return true

## Host: starts a climb, or a fall
func _go(a: Actor, where: Vector2, high: float, risk: float) -> void:
	a.body.effort(high * 0.6)
	var skill: float = main.mod.craft.skill(a, "climbing")
	if randf() < risk * (1.0 - 0.8 * skill):
		var down := where if where.y > a.position.y else a.position
		main.tell(a.id, "climb_go", [down, 0.4])
		_land(a, high * randf_range(0.5, 1.0))
		return
	_climb(a, where, high * lerpf(0.55, 0.35, skill))
	main.mod.craft.learn(a, "climbing", high * 0.2)

func _climb(a: Actor, where: Vector2, duration: float) -> void:
	a.busy = maxf(0.2, duration)
	a.traits.climb = true
	climbing[a.id] = a.busy
	main.tell_all("fx_pose", [a.id, "climb", a.busy])
	main.tell(a.id, "climb_go", [where, a.busy])
	main._send_traits()

func host_step(dt: float) -> void:
	for id: int in climbing.keys():
		var a: Actor = main.actors.get(id)
		climbing[id] -= dt
		if climbing[id] > 0.0 and a and not a.dead: continue
		climbing.erase(id)
		if a: a.traits.erase("climb")

func _land(a: Actor, high: float) -> void:
	var n := pow(maxf(0.0, high - 1.5), 1.55) * 3.6
	if n < 1.0: return
	var leg: String = ["left_leg", "right_leg"].pick_random()
	main.mod.sound.everywhere("hurt", a.position)
	main.harm(a, n, true, {"kind": "fall", "part": leg})
	main.mod.medical.wound(a, "fracture" if high > 4.5 else "bruise", leg, clampf(high / 9.0, 0.2, 1.0), 0.0)

func asked(a: Actor, what: String, d: Variant) -> bool:
	if what != "climb_fall": return false
	if not d is String or Island.cave == null: return true
	for e: Dictionary in Island.cave.ledges_near(a.position, 700.0):
		if e.id == d:
			_land(a, e.high)
			break
	return true

func told(what: String, d: Variant) -> bool:
	if what != "climb_go": return false
	from = main.me.position
	to = d[0]
	main.me.face(to - from)
	main.me.speed = Vector2.ZERO
	takes = maxf(0.2, d[1])
	main.me.wind = maxf(0.0, main.me.wind - takes * 4.5)
	part = 0.0
	return true
