class_name Build extends Module
## Buildings and workstations. What there is stands in Buildings.KINDS; each one is an object of that kind with data:
## {"t": turn, "done", "left": {need: how many}, "all": how many at first, "hp": 0 to 1, ...}
## and, for some: "open", "burn" (when the fuel ends), "q" (waiting work), "out" (finished work), "bag" (contents), "sprung", "catch"

## What E does with other kinds: kind -> {"say": func(a, o) -> String, "use": func(a, o)}. Food and Farm add theirs
static var ACTS := {}
const FUELS := ["wood", "stick", "bamboo", "dung", "charcoal", "coal", "tallow"]
const ARM := 170.0             # how far away something can be placed
const DRIVES := {"workbench": "Millstones", "forge": "Bellows", "loom": "Shuttle"}
const MILL_BATCH := 12

var edges := {}                # Vector3i(square, 0 its top side or 1 its left side) -> object
var roofs := {}                # Vector2i -> object
var bridges := {}
var floors := {}
var indexed := -1000
var known := {}                # shelter worked out a moment ago
var held := {}                 # host: animals in a trap: number -> [where, until]
var last := {}                 # host: where animals stood before they met a wall
var wait := 0.0
var trap_wait := 0.0
var haul_wait := 0.0
var puff := 0.0
var placing := ""              # this computer: the kind in hand, or "down" to take down
var turn := 0
var choice := {}
var ghost: Node2D
var zoom := 1.0
var screen := BuildScreen.new()

func _ready() -> void:
	screen.build = self
	for k: String in Buildings.KINDS:
		var b: Dictionary = Buildings.KINDS[k]
		Items.NAMES.get_or_add(k, b.name)
		if b.has("parts"): continue
		Objects.KINDS[k] = {"node": _node, "change": _change, "solid": _solid, "reach": b.get("reach", 48.0), "say": _say, "use": _use, "hurt": hit}

func begin() -> void: main.hud.add_screen("build", {"title": "Build", "key": KEY_V, "build": screen.make, "refresh": screen.refresh})

func clear() -> void:
	stop_placing()
	for d: Dictionary in [edges, roofs, bridges, floors, known, held, last]: d.clear()
	indexed = -1000

func now() -> float: return (main.days + main.clock) * main.DAY      # seconds of island time; sleeping makes it pass faster
func kind_of(o: Dictionary) -> Dictionary: return Buildings.KINDS.get(o.kind, {})
func built(o: Dictionary) -> bool: return o.data.get("done", false)
func burning(o: Dictionary) -> bool: return o.data.get("burn", 0.0) > now()
func _solid(o: Dictionary) -> float: return kind_of(o).get("solid", 0.0) if built(o) else 0.0

# ------------------------------------------------------------ the grid
func square(p: Vector2) -> Vector2i: return Vector2i((p / Buildings.CELL).floor())

func snap(kind: String, p: Vector2, t: int) -> Vector2:
	var c := Buildings.CELL
	var q := p / c
	match Buildings.KINDS[kind].get("snap", "free"):
		"cell": return (q.floor() + Vector2(0.5, 0.5)) * c
		"roof": return (q.floor() + Vector2(0.5, 1.0)) * c
		"edge": return Vector2(floorf(q.x) + 0.5, roundf(q.y)) * c if t == 0 else Vector2(roundf(q.x), floorf(q.y) + 0.5) * c
	if Buildings.KINDS[kind].has("parts"): return q.round() * c
	return p.round()

func edge_of(p: Vector2, t: int) -> Vector3i:
	var q := p / Buildings.CELL
	return Vector3i(floori(q.x), roundi(q.y), 0) if t == 0 else Vector3i(roundi(q.x), floori(q.y), 1)

func _index(force := false) -> void:
	if not force and Time.get_ticks_msec() - indexed < 300: return
	indexed = Time.get_ticks_msec()
	edges.clear()
	roofs.clear()
	bridges.clear()
	floors.clear()
	known.clear()
	for o: Dictionary in main.mod.objects.all.values():
		var b := kind_of(o)
		if b.is_empty() or not built(o): continue
		match b.get("snap", ""):
			"edge": edges[edge_of(o.pos, o.data.t)] = o
			"roof": roofs[square(o.pos - Vector2(0, 4))] = o
			"cell":
				if b.has("over"): bridges[square(o.pos)] = o
				if o.kind in ["bridge", "floor"]: floors[square(o.pos)] = true
	for q: Vector2i in roofs:      # the edge of a roof looks different from its middle
		var n: Node2D = main.mod.objects.nodes.get(roofs[q].id)
		if n: _change(n, roofs[q])

## Is there a wall, a closed door or a fence here? For animals too
func blocks(p: Vector2, near := 8.0) -> bool: return not _wall_at(p, near).is_empty()

func _wall_at(p: Vector2, near: float) -> Dictionary:
	_index()
	if edges.is_empty(): return {}
	var c := square(p)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for t in 2:
				var o: Dictionary = edges.get(Vector3i(c.x + dx, c.y + dy, t), {})
				if o.is_empty(): continue
				var half: Vector2 = Vector2(26, 0) if t == 0 else Vector2(0, 20)
				var at := Geometry2D.get_closest_point_to_segment(p, o.pos - half, o.pos + half)
				if at.distance_to(p) >= near: continue
				if o.data.get("open", false) and at.distance_to(o.pos) < 17.0: continue
				return o
	return {}

func passable(a: Actor, p: Vector2) -> int:
	_index()
	if bridges.has(square(p)): return 1
	if blocks(p) and not blocks(a.position, 7.5): return -1
	return 0

func speed(a: Actor) -> float:
	if a.traits.has("pull"): return 0.8
	return 1.6 if bridges.has(square(a.position)) and main.island.ground(a.position) in [Island.SHALLOW, Island.RIVER] else 1.0

# ------------------------------------------------------------ shelter
## How sheltered a place is: {"roof": 0..1, "walls": 0..1, "warm": degrees added, "smoke": 0..1}
func shelter(p: Vector2) -> Dictionary:
	_index()
	var c := square(p)
	if known.has(c): return known[c]
	var s := {"roof": 0.0, "walls": 0.0, "warm": 0.0, "smoke": 0.0}
	var room := []
	if roofs.has(c):
		room = room_of(c)
		var shut := 0.0
		var open := 0.0
		var leak := 0.0
		for q: Vector2i in room:
			leak += clampf(1.0 - roofs[q].data.hp * 1.6, 0.0, 1.0)
			for e: Array in _sides(q):
				var w: Dictionary = edges.get(e[0], {})
				if not w.is_empty():
					var gap := 0.65 if w.data.get("open", false) else 0.0
					shut += 1.0 - gap
					open += gap
				elif not roofs.has(e[1]): open += 1.0
		s.roof = 1.0 - leak / room.size()
		s.walls = shut / maxf(1.0, shut + open)
		s.warm = 7.0 * s.walls * s.walls * s.roof
	for o: Dictionary in main.mod.objects.near(p, 90.0):
		var b := kind_of(o)
		if b.is_empty() or not built(o): continue
		if b.has("cover"):
			var d: Vector2 = (o.pos - p).abs()
			if d.x < b.cover.size.x and d.y < b.cover.size.y:
				s.roof = maxf(s.roof, b.cover.roof * minf(1.0, o.data.hp * 1.6))
				s.walls = maxf(s.walls, b.cover.walls)
				s.warm = maxf(s.warm, b.cover.warm)
		if b.has("heat") and burning(o):
			var same: bool = square(o.pos) in room
			s.warm += b.heat * (maxf(1.0 - o.pos.distance_to(p) / 90.0, s.walls * 0.7) if same or room.is_empty() else 0.0)
			if same: s.smoke = maxf(s.smoke, b.get("smoke", 0.0) * smoothstep(0.55, 0.95, s.walls))
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and square(f.position) in room:
			s.warm += 9.0 * s.walls
			s.smoke = maxf(s.smoke, smoothstep(0.55, 0.95, s.walls))
	known[c] = s
	return s

func _sides(q: Vector2i) -> Array: return [[Vector3i(q.x, q.y, 0), q + Vector2i(0, -1)], [Vector3i(q.x, q.y + 1, 0), q + Vector2i(0, 1)], [Vector3i(q.x, q.y, 1), q + Vector2i(-1, 0)], [Vector3i(q.x + 1, q.y, 1), q + Vector2i(1, 0)]]

## All squares under one roof that are not walled off from this one
func room_of(c: Vector2i) -> Array:
	var room := [c]
	var i := 0
	while i < room.size() and room.size() < 90:
		for e: Array in _sides(room[i]):
			if not edges.has(e[0]) and roofs.has(e[1]) and not e[1] in room: room.append(e[1])
		i += 1
	return room

func fire_near(p: Vector2, far: float) -> Vector2:      # somewhere built that burns, or INF. For animals that fear fire
	for o: Dictionary in main.mod.objects.near(p, far):
		if o.data.get("burn", 0.0) > now() and kind_of(o).has("flame"): return o.pos
	return Vector2.INF

## Kinds of workstation within reach, such as ["campfire", "kiln"]
func stations(p: Vector2) -> Array:
	var s := []
	for f: Thing in main.fires.values():
		if f.fuel > 0.0 and f.position.distance_to(p) < 90.0 and not "campfire" in s: s.append("campfire")
	for o: Dictionary in main.mod.objects.near(p, 90.0):
		var b := kind_of(o)
		if not b.has("at") or not built(o) or b.has("burn") and not burning(o): continue
		for k: String in b.at:
			if not k in s: s.append(k)
	return s

func station(p: Vector2, what: String) -> Dictionary:      # the nearest one that does this, or {}
	for o: Dictionary in main.mod.objects.near(p, 95.0):
		if what in kind_of(o).get("at", []) and built(o): return o
	return {}

# ------------------------------------------------------------ work that takes time (host)
func put_in_line(o: Dictionary, what: String, make: Dictionary, seconds: float, about := {}) -> void:
	o.data.get_or_add("q", []).append({"what": what, "make": make, "left": seconds, "for": seconds, "end": 0.0, "about": about})
	_work(o)
	main.mod.objects.changed(o.id)

## Work in the queue is measured at normal speed. Small ripples shouldn't reschedule every job.
func wheel(o: Dictionary) -> float:
	return snappedf(main.mod.rivers.power(o.pos), 0.05) if o.kind in DRIVES else 0.0

static func mill_time(n: int) -> float: return 2.0 + 0.6 * n

func _mill(a: Actor, o: Dictionary, unload: bool) -> void:
	var q: Array = o.data.get("q", [])
	if unload:
		if wheel(o) > 0.0: return
		for w: Dictionary in q.duplicate():
			if w.what != "flour": continue
			main.give(a, "grain", w.make.flour)
			q.erase(w)
		main.mod.objects.changed(o.id)
		return
	var n := mini(MILL_BATCH, a.bag.get("grain", 0))
	if n <= 0 or wheel(o) <= 0.0 or q.size() >= Buildings.LINE: return
	main.give(a, "grain", -n)
	put_in_line(o, "flour", {"flour": n}, mill_time(n))
	main.mod.sound.everywhere("stone", o.pos, 0.75, 0.45)

static func remaining(w: Dictionary, t: float) -> float:
	return w.left if w.end == 0.0 else maxf(0.0, (w.end - t) * w.get("rate", 1.0))

## Starts, stops and finishes what lies in a workplace. True when something changed
func _work(o: Dictionary) -> bool:
	var q: Array = o.data.get("q", [])
	if q.is_empty(): return false
	var b := kind_of(o)
	var go := not b.has("burn") or burning(o)
	if o.kind == "drying_rack" and main.mod.sky.rain > 0.3 and shelter(o.pos).roof < 0.5: go = false
	var news := false
	var power := wheel(o)
	var t := now()
	for i in q.size():
		var w: Dictionary = q[i]
		var rate := power if o.kind == "workbench" and w.what == "flour" else 1.0 + power
		if not go or i >= b.get("wide", 1): rate = 0.0
		if w.end > 0.0 and w.end <= t: continue
		if rate == (w.get("rate", 1.0) if w.end > 0.0 else 0.0): continue
		w.left = remaining(w, t)
		w.rate = rate
		w.end = t + w.left / rate if rate > 0.0 else 0.0
		news = true
	for w: Dictionary in q.duplicate():
		if w.end == 0.0 or w.end > t: continue
		var out: Dictionary = o.data.get_or_add("out", {})
		for k: String in w.make: out[k] = out.get(k, 0) + w.make[k]
		if not w.about.is_empty(): o.data.get_or_add("about", {})[w.what] = [w.about]
		q.erase(w)
		news = true
	return news

func _take_out(a: Actor, o: Dictionary) -> void:
	main.mod.craft.receive(a, o.data.get("out", {}), o.data.get("about", {}), true)
	main.mod.craft.note_seen(a)
	o.data.erase("out")
	main.mod.objects.changed(o.id)

func fuel_for(a: Actor) -> String:
	for f: String in FUELS:
		if a.bag.get(f, 0) > 0: return f
	return ""

func add_fuel(a: Actor, o: Dictionary) -> void:
	var f := fuel_for(a)
	var most: float = kind_of(o).get("burn", 0.0)
	if f == "" or most <= 0.0 or o.data.get("burn", 0.0) - now() > most * 0.95: return
	main.give(a, f, -1)
	o.data.burn = minf(now() + most, maxf(now(), o.data.get("burn", 0.0)) + Items.FUEL.get(f, 30.0) * 1.6)
	_work(o)
	main.mod.objects.changed(o.id)
	main.mod.sound.everywhere("ignite", o.pos)

# ------------------------------------------------------------ E
func _say(a: Actor, o: Dictionary) -> String:
	var b := kind_of(o)
	var d: Dictionary = o.data
	if not built(o): return "Build " + b.name.to_lower()
	if a.hold == "hammer" and d.hp < 0.97: return "Repair"
	if not d.get("out", {}).is_empty(): return "Take " + Items.NAMES.get(d.out.keys()[0], "").to_lower()
	if ACTS.has(o.kind):
		var t: String = ACTS[o.kind].say.call(a, o)
		if t != "": return t
	if b.get("opens", false): return "Close" if d.get("open", false) else "Open"
	if b.has("burn"):
		var left: float = d.get("burn", 0.0) - now()
		if left < b.burn * (0.35 if b.has("at") else 0.9) and fuel_for(a) != "": return "Add fuel"
	if b.has("at"): return "Cook" if "campfire" in b.at or "oven" in b.at else "Use"
	if b.has("holds"): return "Open"
	match o.kind:
		"bed": return "" if a.camp == o.pos else "Sleep here"
		"watchtower": return "Climb down" if a.traits.get("up", 0) == o.id else "Climb up"
	if b.has("trap") and d.get("sprung", false): return "Take catch" if d.has("catch") else "Set again"
	return ""

func _use(a: Actor, o: Dictionary) -> void:
	var b := kind_of(o)
	var d: Dictionary = o.data
	var say := _say(a, o)
	main.tell_all("swing", a.id)
	if not built(o): _build_on(a, o)
	elif say == "Repair": _repair(a, o)
	elif not d.get("out", {}).is_empty(): _take_out(a, o)
	elif ACTS.has(o.kind) and ACTS[o.kind].say.call(a, o) != "": ACTS[o.kind].use.call(a, o)
	elif b.get("opens", false):
		d.open = not d.get("open", false)
		main.mod.objects.changed(o.id)
		_index(true)
		main.mod.sound.everywhere("door", o.pos)
	elif say == "Add fuel": add_fuel(a, o)
	elif b.has("at"): main.tell(a.id, "craft_open", ["cook" if say == "Cook" else "craft", o.id])
	elif b.has("holds"): main.tell(a.id, "craft_open", ["bag", o.id])
	elif o.kind == "bed":
		a.camp = o.pos
		main.tell(a.id, "note", "Home set")
	elif o.kind == "watchtower": _climb(a, o)
	elif b.has("trap"):
		if d.has("catch"):
			main.gained(a, d["catch"])
			main.mod.craft.learn(a, "hunting", 2.0)
			d.erase("catch")
		d.sprung = false
		_arm(o)
		main.mod.objects.changed(o.id)

## One go of work: brings some of what is still needed, or finishes it
func _build_on(a: Actor, o: Dictionary) -> void:
	var left: Dictionary = o.data.left
	var hands := 2 + int(3.0 * main.mod.craft.skill(a, "building")) + (1 if a.hold == "hammer" else 0)
	var gave := false
	for k: String in left.keys():
		while left[k] > 0 and hands > 0:
			var used := Items.pick({k: 1}, a.bag, o.data.get("like", {}))
			if used.has(""): break
			main.give(a, used[k], -1)
			o.data.get_or_add("of", {})[used[k]] = o.data.get("of", {}).get(used[k], 0) + 1
			left[k] -= 1
			hands -= 1
			gave = true
		if left[k] <= 0: left.erase(k)
	if not left.is_empty() and not gave:
		var k: String = left.keys()[0]
		main.tell(a.id, "note", "Needs %d %s" % [left[k], Items.NAMES.get(k, k).to_lower()])
		return
	a.body.effort(1.0)
	main.mod.craft.learn(a, "building")
	if a.hold == "hammer": main.mod.craft.worn_by_use(a, "", 0.5)
	main.mod.sound.everywhere("dig" if o.kind == "plot" else "hammer", o.pos)
	main.mod.fx.everywhere("burst", "dust", o.pos)
	if left.is_empty(): _finish(o)
	main.mod.objects.changed(o.id)
	_index(true)

func _finish(o: Dictionary) -> void:
	o.data.done = true
	o.data.hp = 1.0
	o.data.erase("left")
	o.data.since = now()
	var b := kind_of(o)
	if b.has("holds"): o.data.bag = {}
	if b.has("trap") or b.has("water"): _arm(o)

func _repair(a: Actor, o: Dictionary) -> void:
	for k: String in kind_of(o).need:
		var used := Items.pick({k: 1}, a.bag)
		if used.has(""): continue
		main.give(a, used[k], -1)
		o.data.hp = minf(1.0, o.data.hp + 0.34)
		main.mod.craft.learn(a, "building", 0.5)
		main.mod.craft.worn_by_use(a, "", 0.5)
		main.mod.sound.everywhere("hammer", o.pos)
		main.mod.objects.changed(o.id)
		return
	main.tell(a.id, "note", "Needs " + Items.NAMES.get(kind_of(o).need.keys()[0], "").to_lower() if not kind_of(o).need.is_empty() else "")

## Somebody or something hits it. by may be null (storms)
func hit(o: Dictionary, n: float, by: Actor) -> void:
	if by and by.kind == "player" and built(o) and not by.hold in ["axe", "hammer", "pickaxe", "club"]: return
	damage(o, n)
	if main.mod.objects.all.has(o.id):
		main.mod.fx.everywhere("burst", "dust", o.pos)
		main.mod.sound.everywhere("hit", o.pos, 0.8)

func damage(o: Dictionary, n: float) -> void:
	var was: float = o.data.get("hp", 0.1)
	o.data.hp = was - n / kind_of(o).get("hp", 100.0)
	if o.data.hp <= 0.0: take_down(o, 0.4)
	elif int(was * 8.0) != int(o.data.hp * 8.0): main.mod.objects.changed(o.id)

## Gives back part of what it was made of, and all of what is in it, as a pile
func take_down(o: Dictionary, part: float) -> void:
	var back := {}
	for k: String in o.data.get("of", {}):
		var n := int(o.data.of[k] * (part if built(o) else 1.0))
		if n > 0: back[k] = n
	for from: String in ["bag", "out"]:
		for k: String in o.data.get(from, {}): back[k] = back.get(k, 0) + o.data[from][k]
	if o.kind == "workbench":
		for w: Dictionary in o.data.get("q", []):
			if w.what == "flour": back.grain = back.get("grain", 0) + w.make.flour
	for a: Actor in main.players():
		if a.traits.get("up", 0) == o.id: _climb(a, o)
		if a.traits.get("pull", 0) == o.id: a.traits.erase("pull")
	main.mod.objects.remove(o.id)
	if not back.is_empty(): main.mod.objects.add("pile", o.pos, {"bag": back, "about": o.data.get("about", {}), "age": o.data.get("age", {})})
	main.mod.sound.everywhere("crack", o.pos, 0.75)
	_index(true)

# ------------------------------------------------------------ towers and sledges
func _climb(a: Actor, o: Dictionary) -> void:
	var up: bool = a.traits.get("up", 0) == o.id
	if up: a.traits.erase("up")
	else: a.traits["up"] = o.id
	var at: Vector2 = o.pos + (Vector2(0, 40) if up else Vector2(0, 2))
	a.position = at
	a.goal = at
	main.tell(a.id, "put", at)

func can_move(a: Actor) -> bool: return not a.traits.has("up")
func hurt_player(a: Actor, n: float, how: Dictionary) -> float: return 0.0 if a.traits.has("up") and how.get("kind", "bite") in ["bite", "claw", "charge", "tail"] else n
func died(a: Actor) -> void:
	a.traits.erase("up")
	a.traits.erase("pull")
	held.erase(a.id)

func sledge_of(a: Actor) -> Dictionary: return main.mod.objects.all.get(a.traits.get("pull", 0), {})

func _haul() -> void:
	for a: Actor in main.players():
		var o := sledge_of(a)
		if o.is_empty():
			a.traits.erase("pull")
			continue
		var d: Vector2 = o.pos - a.position
		if d.length() > 46.0: main.mod.objects.move(o.id, (a.position + d.normalized() * 42.0).round())

# ------------------------------------------------------------ traps (host)
func _arm(o: Dictionary) -> void: o.data.at = now() + randf_range(0.3, 1.0) * main.DAY

func _traps() -> void:      # often: something that runs is over a trap in a moment
	for o: Dictionary in main.mod.objects.all.values():
		var b := kind_of(o)
		if not b.has("trap") or not built(o) or o.data.get("sprung", false): continue
		var t: Dictionary = b.trap
		for a: Actor in main.actors.values():
			if a.kind == "player" or a.dead or a.traits.has("tame") or a.traits.has("owner") or held.has(a.id): continue
			if absf(a.position.x - o.pos.x) > 24.0 or absf(a.position.y - o.pos.y) > 19.0: continue
			if t.get("small", false) and Actor.FULL.get(a.kind, 50.0) > 90.0: continue
			var knows: Dictionary = a.mind.get_or_add("known", {})
			if knows.get("traps", 0.0) >= 1.0: continue      # caught twice, it steps around them
			knows["traps"] = minf(1.0, knows.get("traps", 0.0) + 0.5)
			if t.dmg > 0.0: main.animals.hurt(a, t.dmg, _setter(o))
			if t.has("hold"): held[a.id] = [o.pos, now() + t.hold]
			if t.get("stays", false):
				damage(o, 4.0)
				continue
			o.data.sprung = true
			main.mod.objects.changed(o.id)
			main.mod.sound.everywhere("hit", o.pos)
			break
		if t.get("small", false) and not o.data.get("sprung", false) and now() > o.data.get("at", INF):
			o.data.sprung = true
			if randf() < 0.75: o.data["catch"] = "small_game"
			main.mod.objects.changed(o.id)

func _setter(o: Dictionary) -> Actor:
	for a: Actor in main.players():
		if a.title == o.data.get("by", ""): return a
	return main.me

## Animals stop at walls, and those that hunt somebody behind one tear at it
func _keep_out(dt: float) -> void:
	for a: Actor in main.actors.values():
		if a.kind == "player" or a.dead: continue
		if held.has(a.id):
			a.position = held[a.id][0]
			a.goal = a.position
			a.moving = false
			if now() > held[a.id][1]: held.erase(a.id)
			continue
		if edges.is_empty(): continue
		var w := _wall_at(a.position, 11.0)
		if w.is_empty():
			last[a.id] = a.position
			continue
		if a.mind.get("prey", 0) is int and a.mind.get("prey", 0) != 0: damage(w, 9.0 * dt)
		if last.has(a.id):
			a.position = last[a.id]
			a.goal = a.position

# ------------------------------------------------------------ time (host)
func host_step(dt: float) -> void:
	trap_wait -= dt
	haul_wait -= dt
	if haul_wait <= 0.0:
		haul_wait = 0.12
		_haul()
	if trap_wait <= 0.0:
		trap_wait = 0.05
		_traps()

func host_tick() -> void:
	wait -= 0.5
	var storm: float = main.mod.sky.storm
	for o: Dictionary in main.mod.objects.all.values():
		if _work(o): main.mod.objects.changed(o.id)
	if wait > 0.0: return
	wait = 6.0
	for o: Dictionary in main.mod.objects.all.values():      # wood and straw suffer in storms, stone does not
		var b := kind_of(o)
		if b.is_empty() or not built(o) or b.get("hp", 0.0) >= 200.0: continue
		var n: float = storm * 1.1 + main.mod.sky.rain * 0.12 + main.mod.sky.snow * 0.15
		if n > 0.0 and (o.kind == "roof" or shelter(o.pos).roof < 0.5): damage(o, n * randf())
	for a: Actor in main.players():
		if shelter(a.position).smoke > 0.6 and not a.dead:
			main.tell(a.id, "note", "Too much smoke")
			main.harm(a, 2.0, false, {"kind": "smoke"})

# ------------------------------------------------------------ placing
func pick(kind: String, like := {}) -> void:
	stop_placing()
	placing = kind
	choice = like
	main.hud.close_screen()
	_new_ghost()

func _redden(which: int) -> void:      # what would be taken down
	for id: int in main.mod.objects.nodes:
		var n: Node2D = main.mod.objects.nodes[id]
		n.modulate = Color(Color(1.5, 0.5, 0.4) if id == which else Color.WHITE, n.modulate.a)

func stop_placing() -> void:
	if placing == "down": _redden(0)
	placing = ""
	if ghost: ghost.queue_free()
	ghost = null

func _new_ghost() -> void:
	if ghost: ghost.queue_free()
	ghost = Node2D.new()
	ghost.z_index = 20
	main.entities.add_child(ghost)
	if placing == "down": return
	for p: Array in _parts(placing, Vector2.ZERO, turn):
		var n := Node2D.new()
		n.position = p[2]
		if p[0] != "roof" or not Buildings.KINDS[placing].has("parts"): Buildings.dress(n, picture({"kind": p[0], "pos": Vector2.INF, "data": {"t": p[1], "done": true}}))
		ghost.add_child(n)

## What is really put down: one thing, or all the pieces of a house: [kind, turn, where]
func _parts(kind: String, at: Vector2, t: int) -> Array:
	if not Buildings.KINDS[kind].has("parts"): return [[kind, t, at]]
	var size: Array = Buildings.KINDS[kind].parts
	var list := []
	for p: Array in Buildings.pieces(kind):
		var c := Vector2(p[2] - Vector2i(size[0] / 2, size[1])) * Buildings.CELL + at
		var middle: Vector2 = {"cell": Vector2(0.5, 0.5), "roof": Vector2(0.5, 1.0), "edge": Vector2(0.5, 0) if p[1] == 0 else Vector2(0, 0.5)}[Buildings.KINDS[p[0]].snap]
		list.append([p[0], p[1], c + middle * Buildings.CELL])
	return list

func fits(a: Actor, kind: String, at: Vector2, t: int) -> bool:
	if a.position.distance_to(at) > ARM: return false
	return _parts(kind, at, t).all(func(p: Array) -> bool: return _fits_one(p[0], p[2], p[1]))

func _fits_one(kind: String, at: Vector2, t: int) -> bool:
	var b: Dictionary = Buildings.KINDS[kind]
	# A dry earthwork still occupies its bed. Bridges can span the cut.
	if kind != "bridge" and main.mod.rivers.flow.works.has(RiverFlow.cell(at)): return false
	var g: int = main.island.ground(at)
	if b.has("water"):
		if not g in [Island.SHALLOW, Island.RIVER] and not main.mod.craft.near_water(at): return false
	elif not b.has("over") and (not main.island.walkable(at) or g in [Island.SHALLOW, Island.RIVER]): return false
	var snaps: String = b.get("snap", "")
	var room: float = b.get("room", 0.0)
	for o: Dictionary in main.mod.objects.near(at, 90.0):
		var c := kind_of(o)
		if c.is_empty(): continue
		if snaps == "": 
			if c.has("room") and o.pos.distance_to(at) < (room + c.room) * 0.72: return false
			if o.kind == "plot" and o.pos.distance_to(at) < room + 14.0: return false
			if c.get("block", false) and o.pos.distance_to(at) < room * 0.6: return false
		elif c.get("snap", "") == snaps and o.pos.distance_to(at) < 3.0 and (snaps != "edge" or o.data.t == t): return false
		elif snaps == "cell" and kind == "plot" and c.has("room") and o.pos.distance_to(at) < c.room + 14.0: return false
	for id: int in main.island.near(at, 34.0 if snaps in ["cell", "roof"] else 20.0 if snaps == "edge" else room + 12.0):
		var thing: Dictionary = main.island.things[id]
		if Items.THINGS[thing.kind].get("solid", 0.0) > 0.0 and (thing.left > 0 or thing.kind == "tree"): return false
	return true

func can_build(a: Actor, kind: String) -> bool:      # knows how, and has the tool in the bag
	var b: Dictionary = Buildings.KINDS[kind]
	if b.has("parts"): return ["wall", "door", "window", "roof", "floor"].all(func(k: String) -> bool: return can_build(a, k)) and main.mod.craft.knows(a, kind, {}, b)
	if b.has("tool") and not Buildings.DIGGERS.any(func(i: String) -> bool: return a.bag.get(i, 0) > 0): return false
	return main.mod.craft.knows(a, kind, b.need, b)

func asked(a: Actor, what: String, d: Variant) -> bool:
	if not what.begins_with("build_"): return false
	if not main.can_act(a): return true
	match what:
		"build_put":
			if not d is Array or d.size() != 4 or not d[0] is String or not d[1] is Vector2 or not d[1].is_finite() or not d[2] is int or not d[3] is Dictionary: return true
			if not Buildings.KINDS.has(d[0]) or not can_build(a, d[0]): return true
			var t: int = posmod(d[2], Buildings.KINDS[d[0]].get("turns", 1))
			var at := snap(d[0], d[1], t)
			if not fits(a, d[0], at, t): return true
			for p: Array in _parts(d[0], at, t):
				var need: Dictionary = Buildings.KINDS[p[0]].need
				var data := {"t": p[1], "done": false, "hp": 0.2, "left": need.duplicate(), "all": _sum(need), "by": a.title, "like": _clean(d[3], need)}
				var id: int = main.mod.objects.add(p[0], p[2], data)
				if need.is_empty():
					_finish(main.mod.objects.all[id])
					main.mod.objects.changed(id)
			main.mod.sound.everywhere("dig" if d[0] == "plot" else "hammer", at)
			_index(true)
		"build_down":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if o.is_empty() or kind_of(o).is_empty() or o.pos.distance_to(a.position) > ARM: return true
			take_down(o, 0.6)
		"build_fuel":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if not o.is_empty() and built(o) and o.pos.distance_to(a.position) < Craft.FAR: add_fuel(a, o)
			main.tell_stats(a)
		"build_mill", "build_unload":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if o.get("kind") != "workbench" or not built(o) or o.pos.distance_to(a.position) >= Craft.FAR: return true
			_mill(a, o, what == "build_unload")
			main.tell_stats(a)
		"build_out":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if not o.is_empty() and built(o) and o.pos.distance_to(a.position) < Craft.FAR: _take_out(a, o)
			main.tell_stats(a)
		"build_pull":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if a.traits.has("pull"): a.traits.erase("pull")
			elif not o.is_empty() and o.kind == "sledge" and built(o) and o.pos.distance_to(a.position) < Craft.FAR and not main.players().any(func(b: Actor) -> bool: return b.traits.get("pull", 0) == o.id): a.traits["pull"] = o.id
	return true

func _sum(need: Dictionary) -> int:
	var n := 0
	for k: String in need: n += need[k]
	return n

func _clean(like: Dictionary, need: Dictionary) -> Dictionary:
	var c := {}
	for k: String in need:
		if like.get(k) is String: c[k] = like[k]
	return c

func press(code: Key) -> bool:
	if placing == "": return false
	if code == KEY_ESCAPE: stop_placing()
	elif code == KEY_R:
		if placing != "down": turn = (turn + 1) % Buildings.KINDS[placing].get("turns", 1)
		if placing != "down": _new_ghost()
	else: return false
	return true

func mouse(e: InputEventMouseButton, aim: Vector2) -> bool:
	if placing == "" or not e.pressed: return false
	if e.button_index == MOUSE_BUTTON_RIGHT:
		stop_placing()
		return true
	if e.button_index != MOUSE_BUTTON_LEFT: return false
	var p: Vector2 = main.me.position + aim
	if placing == "down":
		var o := _under(p)
		if not o.is_empty(): main.ask("build_down", o.id)
		return true
	var t: int = turn % Buildings.KINDS[placing].get("turns", 1)
	var at := snap(placing, _in_arm(p), t)
	if not fits(main.me, placing, at, t): return true
	main.ask("build_put", [placing, at, t, choice])
	if not Buildings.KINDS[placing].has("snap"): stop_placing()
	return true

func _in_arm(p: Vector2) -> Vector2: return main.me.position + (p - main.me.position).limit_length(ARM - 34.0)

func _under(p: Vector2) -> Dictionary:
	for o: Dictionary in main.mod.objects.near(p + Vector2(0, 8), 34.0):
		if not kind_of(o).is_empty(): return o
	return {}

# ------------------------------------------------------------ how it looks
func picture(o: Dictionary) -> String:
	var b := kind_of(o)
	var d: Dictionary = o.data
	if o.kind == "roof":
		if o.pos == Vector2.INF: return "roof_one"
		var c := square(o.pos - Vector2(0, 4))
		var up := _roof_at(c + Vector2i(0, -1))
		var low := _roof_at(c + Vector2i(0, 1))
		return "roof_" + ("mid" if up and low else "low" if up else "top" if low else "one")
	if o.kind == "plot": return "plot_wet" if d.get("wet", false) else "plot"
	var n: String = o.kind
	if b.get("turns", 1) > 1: n += "_%d" % d.get("t", 0)
	if d.get("open", false): n += "_open"
	if b.get("full", false) and not (d.get("q", []).is_empty() and d.get("out", {}).is_empty()): n += "_full"
	if b.has("trap") and d.get("sprung", false): n += "_sprung"
	return n

func _roof_at(c: Vector2i) -> bool: return not main.mod.objects.near((Vector2(c) + Vector2(0.5, 1.0)) * Buildings.CELL, 3.0, "roof").is_empty()

func _node(o: Dictionary) -> Node2D:
	var n := Node2D.new()
	_change(n, o)
	return n

func _change(n: Node2D, o: Dictionary) -> void:
	var b := kind_of(o)
	var name := picture(o)
	if n.get_meta("name", "") != name:
		n.set_meta("name", name)
		for k: String in ["Art", "Shadow"]:
			var old := n.get_node_or_null(k)
			if old:
				n.remove_child(old)
				old.free()
		var art := Buildings.dress(n, name)
		if b.get("flat", false): art.z_index = -6
		if o.kind == "roof": n.get_node("Shadow").visible = false
	var art: Sprite2D = n.get_node("Art")
	if built(o):
		art.modulate = Color(1, 1, 1).lerp(Color(0.62, 0.56, 0.50), clampf((0.75 - o.data.hp) * 1.4, 0.0, 1.0))
		if b.has("flame") and not n.has_node("Fire"):
			var f := BuiltFire.new()
			f.name = "Fire"
			f.setup(b.flame, func() -> bool: return burning(o))
			n.add_child(f)
	else:
		var part: float = 1.0 - _sum(o.data.get("left", {})) / maxf(1.0, o.data.get("all", 1))
		art.modulate = Color(0.85, 0.93, 1.0, 0.32 + 0.45 * part)
		n.get_node("Shadow").modulate.a = 0.35 * part
	n.get_node("Shadow").modulate.a = 1.0 if built(o) else 0.3
	if ACTS.get(o.kind, {}).has("look"): ACTS[o.kind].look.call(n, o)

func _process(dt: float) -> void:      # after the animals have moved
	if main.playing and main.hosting: _keep_out(dt)

func step(dt: float) -> void:
	if main.me == null: return
	_ghost_step()
	_see_inside(dt)
	_smoke(dt)
	for a: Actor in main.players():      # up in a tower
		var h := -72.0 if a.traits.has("up") else 0.0
		for s: Node2D in [a.art, a.held, a.over]:
			if h != 0.0 or s.position.y == -72.0: s.position.y = h
	var far := 0.66 if main.me.traits.has("up") else 1.0
	if zoom != far:
		var was := zoom
		zoom = move_toward(zoom, far, dt * 0.7)
		main.camera.zoom *= zoom / was

func _ghost_step() -> void:
	if ghost == null: return
	if main.me.dead:
		stop_placing()
		return
	var p: Vector2 = main.get_global_mouse_position()
	if placing == "down":
		_redden(_under(p).get("id", 0))
		return
	var t: int = turn % Buildings.KINDS[placing].get("turns", 1)
	ghost.position = snap(placing, _in_arm(p), t)
	ghost.modulate = Color(0.75, 1.1, 0.75, 0.75) if fits(main.me, placing, ghost.position, t) else Color(1.3, 0.45, 0.40, 0.65)

## The roof over your head goes away, and so does a wall you stand behind
func _see_inside(dt: float) -> void:
	_index()
	var c := square(main.me.position)
	var room := room_of(c) if roofs.has(c) else []
	var k := 1.0 - exp(-9.0 * dt)
	for q: Vector2i in roofs:
		var n: Node2D = main.mod.objects.nodes.get(roofs[q].id)
		if n: n.modulate.a = lerpf(n.modulate.a, 0.0 if q in room else 1.0, k)
	for e: Vector3i in edges:
		var o: Dictionary = edges[e]
		var n: Node2D = main.mod.objects.nodes.get(o.id)
		if n == null: continue
		var d: Vector2 = o.pos - main.me.position
		n.modulate.a = lerpf(n.modulate.a, 0.45 if e.z == 0 and d.y > 0.0 and d.y < 44.0 and absf(d.x) < 40.0 else 1.0, k)

func _smoke(dt: float) -> void:
	puff -= dt
	if puff > 0.0: return
	puff = 0.7
	for id: int in main.mod.objects.nodes:
		var o: Dictionary = main.mod.objects.all[id]
		var b := kind_of(o)
		if b.has("smoke_out") and burning(o): main.mod.fx.burst("smoke", o.pos + Vector2(b.smoke_out[0], b.smoke_out[1]), Vector2.UP, 0.6)
