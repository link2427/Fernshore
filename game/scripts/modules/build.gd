class_name Build extends Module
## Buildings and workstations. What there is stands in Buildings.KINDS; each one is an object of that kind with data:
## {"t": turn, "done", "left": {need: how many}, "all": how many at first, "hp": 0 to 1, ...}
## and, for some: "open", "burn" (when the fuel ends), "q" (waiting work), "out" (finished work), "bag" (contents), "sprung", "catch"

## What a click does with other kinds: kind -> {"say": func(a, o) -> String, "use": func(a, o)}. Food and Farm add theirs
static var ACTS := {}
const FUELS := ["wood", "driftwood", "stick", "bamboo", "dung", "charcoal", "coal", "tallow"]
const STOREY := 2.35
const Frame := preload("res://scripts/making/settle_frame.gd")
const ARM := 170.0             # how far away something can be placed
const DRIVES := {"workbench": "Millstones", "forge": "Bellows", "loom": "Shuttle", "smithy": "Bellows", "grain_mill": "Millstones"}
const MILL_BATCH := 12

var frame := Frame.new()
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
var exposed := {}              # overhead pieces hidden by the local cutaway
var remove_id := 0
var warning_count := 0
var warning_time := 0
var planned := []
var failure := ""
var last_ghost := []
var ghost_tick := 0
var hint: PanelContainer
var hint_text: Label
var cycle := 0
var finish := 0
var climbs := {}             # actor id -> active stair traversal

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
	frame.clear()
	for d: Dictionary in [edges, roofs, bridges, floors, known, held, last, exposed, climbs]: d.clear()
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
		"roof": return Vector2(floorf(q.x) + 0.5, ceilf(q.y)) * c
		"edge": return Vector2(floorf(q.x) + 0.5, roundf(q.y)) * c if t == 0 else Vector2(roundf(q.x), floorf(q.y) + 0.5) * c
	if Buildings.KINDS[kind].has("parts"): return q.round() * c
	return p.round()

func edge_of(p: Vector2, t: int) -> Vector3i:
	var q := p / Buildings.CELL
	return Vector3i(floori(q.x), roundi(q.y), 0) if t == 0 else Vector3i(roundi(q.x), floori(q.y), 1)

func _index(force := false) -> void:
	if not force and Time.get_ticks_msec() - indexed < 300: return
	indexed = Time.get_ticks_msec()
	frame.rebuild(main.mod.objects.all.values())
	edges = frame.walls[0]
	roofs = frame.covers[0]
	bridges.clear()
	floors.clear()
	known.clear()
	for q: Vector2i in frame.surfaces:
		if kind_of(frame.surfaces[q]).has("over"): bridges[q] = frame.surfaces[q]
		if frame.surfaces[q].kind in ["bridge", "floor", "dock", "boardwalk", "jetty"]: floors[q] = true
	for layer: Dictionary in frame.covers:
		for q: Vector2i in layer:
			if layer[q].kind != "roof": continue
			var n: Node2D = main.mod.objects.nodes.get(layer[q].id)
			if n: _change(n, layer[q])

func storey(a: Actor) -> int: return a.traits.get("storey", 0)
func feet(a: Actor) -> float:
	if stepping(a): return 0.10 + STOREY * climbs[a.id].rise
	if a.traits.has("up"): return 2.8
	if storey(a): return STOREY + 0.10
	_index()
	var floor_piece: Dictionary = frame.surfaces.get(square(a.position), {})
	if floor_piece.is_empty(): return 0.0
	match floor_piece.kind:
		"bridge", "dock", "jetty": return 0.20
		"boardwalk", "foundation", "floor": return 0.10
		"path": return 0.04
	return 0.0

## Is there a wall, a closed door or a fence here? For animals too
func blocks(p: Vector2, near := 8.0) -> bool: return not _wall_at(p, near).is_empty()

func _wall_at(p: Vector2, near: float, level := 0) -> Dictionary:
	_index()
	var walls: Dictionary = frame.walls[level]
	if walls.is_empty(): return {}
	var c := square(p)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for t in 2:
				var o: Dictionary = walls.get(Vector3i(c.x + dx, c.y + dy, t), {})
				if o.is_empty(): continue
				var half: Vector2 = Vector2(26, 0) if t == 0 else Vector2(0, 20)
				var at := Geometry2D.get_closest_point_to_segment(p, o.pos - half, o.pos + half)
				if at.distance_to(p) >= near: continue
				if o.data.get("open", false) and at.distance_to(o.pos) < 17.0: continue
				return o
	return {}

func passable(a: Actor, p: Vector2) -> int:
	_index()
	var level := storey(a)
	if level and not frame.decks.has(square(p)): return -1
	if not _wall_at(p, 8.0, level).is_empty() and _wall_at(a.position, 7.5, level).is_empty(): return -1
	if level or bridges.has(square(p)): return 1
	return 0

func speed(a: Actor) -> float:
	_index()
	var pace := 0.8 if a.traits.has("pull") else 1.0
	var q := square(a.position)
	if storey(a) or not frame.surfaces.has(q): return pace
	pace *= float(kind_of(frame.surfaces[q]).get("pace", 1.0))
	if bridges.has(q) and main.island.ground(a.position) in [Island.SHALLOW, Island.RIVER]: pace *= 1.6
	return pace

func stamina(a: Actor) -> float:
	return 1.15 if a.traits.get("rested", 0.0) > now() else 1.0

# ------------------------------------------------------------ shelter
## How sheltered a place is: {"roof": 0..1, "walls": 0..1, "warm": degrees added, "smoke": 0..1}
func shelter(p: Vector2, level := 0) -> Dictionary:
	_index()
	var c := square(p)
	var cache := Vector3i(c.x, c.y, level)
	if known.has(cache): return known[cache]
	var tops: Dictionary = frame.covers[level]
	var walls: Dictionary = frame.walls[level]
	var vented := false
	var insulated := false
	var s := {"roof": 0.0, "walls": 0.0, "warm": 0.0, "smoke": 0.0}
	var room := []
	if tops.has(c):
		room = room_of(c, level)
		var shut := 0.0
		var open := 0.0
		var leak := 0.0
		for q: Vector2i in room:
			leak += clampf(1.0 - tops[q].data.hp * 1.6, 0.0, 1.0)
			if frame.flues[level].has(q): vented = true
			if frame.rugs[level].has(q): insulated = true
			for e: Array in _sides(q):
				var w: Dictionary = walls.get(e[0], {})
				if not w.is_empty() and (kind_of(w).has("span") or w.kind in ["palisade", "gate"]):
					var gap := 0.65 if w.data.get("open", false) else 0.0
					shut += 1.0 - gap
					open += gap
				elif not tops.has(e[1]): open += 1.0
		s.roof = 1.0 - leak / room.size()
		s.walls = shut / maxf(1.0, shut + open)
		s.warm = (7.0 * s.walls * s.walls + (1.5 if insulated else 0.0)) * s.roof
	for o: Dictionary in main.mod.objects.near(p, 90.0):
		var b := kind_of(o)
		if b.is_empty() or not built(o) or o.data.get("level", 0) != level: continue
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
		if level == 0 and f.fuel > 0.0 and square(f.position) in room:
			s.warm += 9.0 * s.walls
			s.smoke = maxf(s.smoke, smoothstep(0.55, 0.95, s.walls))
	if vented: s.smoke *= 0.12
	known[cache] = s
	return s

func _sides(q: Vector2i) -> Array: return [[Vector3i(q.x, q.y, 0), q + Vector2i(0, -1)], [Vector3i(q.x, q.y + 1, 0), q + Vector2i(0, 1)], [Vector3i(q.x, q.y, 1), q + Vector2i(-1, 0)], [Vector3i(q.x + 1, q.y, 1), q + Vector2i(1, 0)]]

## All squares under one roof that are not walled off from this one
func room_of(c: Vector2i, level := 0) -> Array:
	var room := [c]
	var i := 0
	while i < room.size() and room.size() < 90:
		for e: Array in _sides(room[i]):
			if not frame.walls[level].has(e[0]) and frame.covers[level].has(e[1]) and not e[1] in room: room.append(e[1])
		i += 1
	return room

func fire_near(p: Vector2, far: float) -> Vector2:      # somewhere built that burns, or INF. For animals that fear fire
	for o: Dictionary in main.mod.objects.near(p, far):
		if o.data.get("burn", 0.0) > now() and kind_of(o).has("flame"): return o.pos
	return Vector2.INF

## Kinds of workstation within reach, such as ["campfire", "kiln"]
func stations(p: Vector2, level := 0) -> Array:
	var s := []
	for f: Thing in main.fires.values():
		if level == 0 and f.fuel > 0.0 and f.position.distance_to(p) < 90.0 and not "campfire" in s: s.append("campfire")
	for o: Dictionary in main.mod.objects.near(p, 90.0):
		var b := kind_of(o)
		if o.data.get("level", 0) != level or not b.has("at") or not built(o) or b.has("burn") and not burning(o): continue
		for k: String in b.at:
			if not k in s: s.append(k)
	return s

func station(p: Vector2, what: String, level := 0) -> Dictionary:      # the nearest one that does this, or {}
	for o: Dictionary in main.mod.objects.near(p, 95.0):
		if o.data.get("level", 0) == level and what in kind_of(o).get("at", []) and built(o) and (not kind_of(o).has("burn") or burning(o)): return o
	return {}

# ------------------------------------------------------------ work that takes time (host)
func put_in_line(o: Dictionary, what: String, make: Dictionary, seconds: float, about := {}, from := {}) -> void:
	o.data.get_or_add("q", []).append({"what": what, "make": make, "left": seconds, "for": seconds, "end": 0.0, "about": about, "from": from})
	_work(o)
	main.mod.objects.changed(o.id)

## Work in the queue is measured at normal speed. Small ripples shouldn't reschedule every job.
func wheel(o: Dictionary) -> float:
	return snappedf(main.mod.rivers.power(o.pos), 0.05) if o.kind in DRIVES and o.data.get("level", 0) == 0 else 0.0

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
	put_in_line(o, "flour", {"flour": n}, mill_time(n), {}, {"grain": n})
	main.mod.sound.everywhere("stone", o.pos, 0.75, 0.45)

static func remaining(w: Dictionary, t: float) -> float:
	return w.left if w.end == 0.0 else maxf(0.0, (w.end - t) * w.get("rate", 1.0))

## Starts, stops and finishes what lies in a workplace. True when something changed
func _work(o: Dictionary) -> bool:
	var q: Array = o.data.get("q", [])
	if q.is_empty(): return false
	var b := kind_of(o)
	var go := not b.has("burn") or burning(o)
	if o.kind == "drying_rack" and main.mod.sky.rain > 0.3 and shelter(o.pos, o.data.get("level", 0)).roof < 0.5: go = false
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
		if Items.FUEL.has(f) and a.bag.get(f, 0) > 0: return f
	for f: String in Items.FUEL:
		if a.bag.get(f, 0) > 0: return f
	return ""

func add_fuel(a: Actor, o: Dictionary, f := "") -> void:
	if f == "": f = fuel_for(a)
	var most: float = kind_of(o).get("burn", 0.0)
	if not Items.FUEL.has(f) or a.bag.get(f, 0) < 1 or most <= 0.0 or o.data.get("burn", 0.0) - now() >= most - 1.0: return
	main.give(a, f, -1)
	o.data.burn = minf(now() + most, maxf(now(), o.data.get("burn", 0.0)) + Items.FUEL[f])
	_work(o)
	main.mod.objects.changed(o.id)
	main.mod.sound.everywhere("ignite", o.pos)
	known.clear()

# ------------------------------------------------------------ clicks
func _say(a: Actor, o: Dictionary) -> String:
	var b := kind_of(o)
	var d: Dictionary = o.data
	if d.get("level", 0) != storey(a) and not (o.kind == "stairs" and built(o)): return ""
	if not built(o):
		var left: Dictionary = d.get("left", {})
		if not left.is_empty() and not _has_supplies(o, a.bag):
			var k: String = left.keys()[0]
			var item: String = d.get("like", {}).get(k, k)
			return "%s needs %d %s" % [b.name, left[k], Items.NAMES.get(item, item).to_lower()]
		return "Build %s  %d/%d" % [b.name.to_lower(), d.all - _sum(left), d.all]
	if a.hold == "hammer" and d.hp < 0.97 and not b.need.is_empty(): return "Repair %s  %d%%" % [b.name.to_lower(), roundi(d.hp * 100.0)]
	if not d.get("out", {}).is_empty(): return "Take " + Items.NAMES.get(d.out.keys()[0], "").to_lower()
	if ACTS.has(o.kind):
		var t: String = ACTS[o.kind].say.call(a, o)
		if t != "": return t
	if b.has("seat"): return "Rest"
	if b.has("process"):
		if d.get("q", []).size() >= Buildings.LINE: return "Queue full"
		return "Mill grain" if o.kind == "grain_mill" else "Dress game"
	match o.kind:
		"stairs":
			if stepping(a): return ""
			for i in range(1, 5):
				if not _wall_at(a.position.lerp(o.pos, i * 0.2), 5.0, storey(a)).is_empty(): return ""
			return "Go downstairs" if storey(a) else "Go upstairs"
		"totem": return "Set home" if a.camp != o.pos else ""
		"banner": return "View projects"
	if b.get("opens", false): return "Close" if d.get("open", false) else "Open"
	if b.has("burn") and not b.has("at"): return "Manage fuel"
	if b.has("at"): return "Cook" if "campfire" in b.at or "oven" in b.at else "Use"
	if b.has("holds"): return "Open"
	match o.kind:
		"bed": return "" if a.camp == o.pos and a.traits.get("home_bed", o.id) == o.id else "Set home"
		"watchtower": return "Climb down" if a.traits.get("up", 0) == o.id else "Climb up"
	if b.has("trap") and d.get("sprung", false): return "Take catch" if d.has("catch") else "Set again"
	return ""

func _use(a: Actor, o: Dictionary) -> void:
	var b := kind_of(o)
	var d: Dictionary = o.data
	var say := _say(a, o)
	if say == "": return
	if not built(o): _build_on(a, o)
	elif say.begins_with("Repair "): _repair(a, o)
	elif not d.get("out", {}).is_empty(): _take_out(a, o)
	elif ACTS.has(o.kind) and ACTS[o.kind].say.call(a, o) != "": ACTS[o.kind].use.call(a, o)
	elif b.has("seat"):
		var table: bool = main.mod.objects.near(o.pos, 60.0, "table").any(func(m: Dictionary) -> bool: return built(m) and m.data.get("level", 0) == storey(a))
		a.traits.rested = now() + (180.0 if table else 90.0)
		main.tell(a.id, "build_rest", a.traits.rested)
	elif o.kind == "stairs": _stairs(a, o)
	elif o.kind == "banner": main.tell(a.id, "build_projects")
	elif b.has("process"):
		var recipe: Array = b.process
		if d.get("q", []).size() >= Buildings.LINE: return
		if a.bag.get(recipe[0], 0) < recipe[1]:
			main.tell(a.id, "note", "Needs %d %s" % [recipe[1], Items.NAMES[recipe[0]].to_lower()])
			return
		main.give(a, recipe[0], -recipe[1])
		put_in_line(o, recipe[2].keys()[0], recipe[2].duplicate(), recipe[3], {}, {recipe[0]: recipe[1]})
		main.mod.sound.everywhere("craft", o.pos)
	elif b.get("opens", false):
		d.open = not d.get("open", false)
		main.mod.objects.changed(o.id)
		_index(true)
		main.mod.sound.everywhere("door", o.pos)
	elif say == "Manage fuel": main.tell(a.id, "craft_open", ["cook", o.id])
	elif b.has("at"): main.tell(a.id, "craft_open", ["cook" if say == "Cook" else "craft", o.id])
	elif b.has("holds"): main.tell(a.id, "craft_open", ["bag", o.id])
	elif o.kind in ["bed", "totem"]:
		a.camp = o.pos
		a.traits.camp = o.pos
		if o.kind == "bed": a.traits.home_bed = o.id
		else: a.traits.erase("home_bed")
		main.tell(a.id, "build_home", [o.pos, o.kind == "bed"])
	elif o.kind == "watchtower": _climb(a, o)
	elif b.has("trap"):
		if d.has("catch"):
			main.gained(a, d["catch"])
			main.mod.craft.learn(a, "hunting", 2.0)
			d.erase("catch")
		d.sprung = false
		_arm(o)
		main.mod.objects.changed(o.id)

## A project ID belongs to one blueprint drop, even after its first piece
## is finished or removed. Any player near the site can help fund the build.
func projects(a: Actor) -> Dictionary:
	var sites := {}
	for o: Dictionary in main.mod.objects.near(a.position, ARM):
		if kind_of(o).is_empty() or built(o) or not o.data.has("left"): continue
		var id: int = o.data.get("project", o.id)
		if sites.has(id): continue
		sites[id] = {"id": id, "kind": o.data.get("plan", o.kind), "by": o.data.get("by", ""), "pos": o.pos, "style": o.data.get("style", 0),
			"left": {}, "all": 0, "pieces": [], "complete": 0, "contributors": {}, "ready": false}
	if sites.is_empty(): return sites
	for o: Dictionary in main.mod.objects.all.values():
		var id: int = o.data.get("project", o.id)
		if not sites.has(id): continue
		var site: Dictionary = sites[id]
		site.all += o.data.get("all", 0)
		for name_: String in o.data.get("crew", {}): site.contributors[name_] = site.contributors.get(name_, 0) + o.data.crew[name_]
		if built(o):
			site.complete += 1
			continue
		for k: String in o.data.get("left", {}):
			var item: String = o.data.get("like", {}).get(k, k)
			site.left[item] = site.left.get(item, 0) + o.data.left[k]
		if _has_supplies(o, a.bag): site.ready = true
		site.pieces.append(o)
	return sites

func _has_supplies(o: Dictionary, bag: Dictionary) -> bool:
	for k: String in o.data.get("left", {}):
		if not Items.pick({k: 1}, bag, o.data.get("like", {})).has(""): return true
	return false

func cancel_plan(a: Actor, id: int) -> void:
	var site: Dictionary = projects(a).get(id, {})
	if site.is_empty() or site.by != a.title: return
	for o: Dictionary in site.pieces: _dismantle(o, 1.0)
	main.tell(a.id, "note", "Unfinished plans removed")

func deliver(a: Actor, id: int) -> void:
	var site: Dictionary = projects(a).get(id, {})
	if site.is_empty(): return
	var moved := 0
	var reason := "No matching supplies"
	for o: Dictionary in site.pieces:
		var why := _needs_support(o)
		if why != "":
			reason = why
			continue
		var n := _supply(a, o, 24 - moved)
		if n > 0:
			moved += n
			# Resolve load-bearing pieces before accepting upper floor work.
			if built(o): _index(true)
		if moved >= 24: break
	if moved == 0:
		main.tell(a.id, "note", reason)
		return
	_effort(a, site.pos, ceilf(moved / 4.0))
	main.tell(a.id, "note", "Delivered %d materials" % moved)
	main.tell_all("swing", a.id)

func _needs_support(o: Dictionary, support: Frame = frame) -> String:
	if not o.data.get("structural", false): return ""
	return support.bearing(o.kind, o.pos, o.data.get("t", 0), o.data.get("level", 0), o.data.get("pier", false))

func _build_on(a: Actor, o: Dictionary) -> void:
	if built(o): return
	_index()
	var why := _needs_support(o)
	if why != "":
		main.tell(a.id, "note", why)
		return
	var hands := 2 + int(3.0 * main.mod.craft.skill(a, "building")) + (1 if a.hold == "hammer" else 0)
	if not _supply(a, o, hands):
		main.tell(a.id, "note", _say(a, o))
		return
	_effort(a, o.pos, 1.0)
	if built(o): _index(true)

func _effort(a: Actor, pos: Vector2, work: float) -> void:
	a.body.effort(work)
	main.mod.craft.learn(a, "building", work)
	if a.hold == "hammer": main.mod.craft.worn_by_use(a, "", work * 0.5)
	main.mod.sound.everywhere("hammer", pos)
	main.mod.fx.everywhere("burst", "dust", pos)

func _supply(a: Actor, o: Dictionary, hands: int) -> int:
	var left: Dictionary = o.data.left
	var gave := 0
	for k: String in left.keys():
		while left[k] > 0 and gave < hands:
			var used := Items.pick({k: 1}, a.bag, o.data.get("like", {}))
			if used.has(""): break
			var item: String = used[k]
			var count := mini(mini(left[k], a.bag[item]), hands - gave)
			main.give(a, item, -count)
			var used_up: Dictionary = o.data.get_or_add("of", {})
			used_up[item] = used_up.get(item, 0) + count
			left[k] -= count
			gave += count
		if left[k] <= 0: left.erase(k)
	if gave > 0:
		var crew: Dictionary = o.data.get_or_add("crew", {})
		crew[a.title] = crew.get(a.title, 0) + gave
		if left.is_empty(): _finish(o)
		main.mod.objects.changed(o.id)
	return gave

func _finish(o: Dictionary) -> void:
	o.data.done = true
	o.data.hp = 1.0
	o.data.erase("left")
	o.data.since = now()
	var b := kind_of(o)
	if b.has("holds"): o.data.bag = {}
	if b.has("capacity"): o.data.reserve = 0.0
	if b.has("fodder"): o.data.servings = 0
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
	if by and by.kind == "player" and storey(by) != o.data.get("level", 0): return
	if by and by.kind == "player" and built(o) and not by.hold in ["axe", "hammer", "pickaxe", "club"]: return
	damage(o, n)
	if main.mod.objects.all.has(o.id):
		main.mod.fx.everywhere("burst", "dust", o.pos)
		main.mod.sound.everywhere("hit", o.pos, 0.8)

func damage(o: Dictionary, n: float) -> void:
	if not main.mod.objects.all.has(o.id): return
	if kind_of(o).has("span") and frame.reinforced(o): n *= 0.65
	var was: float = o.data.get("hp", 0.1)
	o.data.hp = was - n / kind_of(o).get("hp", 100.0)
	if o.data.hp <= 0.0: take_down(o, 0.4)
	elif int(was * 8.0) != int(o.data.hp * 8.0): main.mod.objects.changed(o.id)

## Preview every dependent piece before dismantling. Losing a deck can drop
## an upper wall and then a roof, so resolve stable sets from the ground up.
func collapse_after(o: Dictionary) -> Array:
	var b := kind_of(o)
	if not built(o) or not (b.has("span") or b.has("over") or b.get("snap", "") == "roof" or b.get("slot", "") == "deck"): return []
	var remaining := []
	for other: Dictionary in main.mod.objects.all.values():
		if other.id != o.id and built(other) and not kind_of(other).is_empty(): remaining.append(other)
	var trial := Frame.new()
	var lost := []
	while true:
		trial.rebuild(remaining)
		var standing := []
		for other: Dictionary in remaining:
			if _needs_support(other, trial) == "": standing.append(other)
			else: lost.append(other)
		if standing.size() == remaining.size(): break
		remaining = standing
	return lost

func take_down(o: Dictionary, part: float) -> void:
	if not main.mod.objects.all.has(o.id): return
	var fallen := collapse_after(o)
	_dismantle(o, part)
	for other: Dictionary in fallen:
		_dismantle(other, 0.35)
		main.mod.fx.everywhere("burst", "dust", other.pos)
	main.mod.sound.everywhere("crack", o.pos, 0.75 if fallen.is_empty() else 0.9)
	_index(true)
	if not built(o): return
	for a: Actor in main.players():
		if storey(a) and not frame.decks.has(square(a.position)):
			a.traits.erase("storey")
			main.harm(a, 9.0, true, {"kind": "fall"})
			main.tell(a.id, "note", "The floor gave way")

func _dismantle(o: Dictionary, part: float) -> void:
	var back := {}
	for k: String in o.data.get("of", {}):
		var n := int(o.data.of[k] * (part if built(o) else 1.0))
		if n > 0: back[k] = n
	for from: String in ["bag", "out"]:
		for k: String in o.data.get(from, {}): back[k] = back.get(k, 0) + o.data[from][k]
	var about: Dictionary = o.data.get("about", {}).duplicate()
	for w: Dictionary in o.data.get("q", []):      # what was still being made
		var into: Dictionary = w.get("from", {"grain": w.make.flour} if w.what == "flour" else w.make)      # older saves do not say what went in
		for k: String in into: back[k] = back.get(k, 0) + into[k]
		if not w.has("from") and not w.get("about", {}).is_empty(): about[w.what] = [w.about]
	if o.data.has("catch"): back[o.data["catch"]] = back.get(o.data["catch"], 0) + 1
	for a: Actor in main.players():
		if a.traits.get("up", 0) == o.id: _climb(a, o)
		if a.traits.get("pull", 0) == o.id: a.traits.erase("pull")
	main.mod.objects.remove(o.id)
	if not back.is_empty(): main.mod.objects.add("pile", o.pos, {"bag": back, "about": about, "age": o.data.get("age", {})})

func _stairs(a: Actor, o: Dictionary) -> void:
	if a.traits.has("ride") or a.traits.has("pull") or a.traits.has("up"):
		main.tell(a.id, "note", "Dismount and release the sledge")
		return
	if stepping(a): return
	main.tell_all("build_stairs", [a.id, o.id, a.position, storey(a) == 0])

func stepping(a: Actor) -> bool: return climbs.has(a.id)

func _start_climb(a: Actor, o: Dictionary, origin: Vector2, up: bool) -> void:
	var along := Vector2.UP.rotated(PI * 0.5 * o.data.get("t", 0))
	var half := along * Buildings.CELL * (0.415 if up else -0.415)
	var start: Vector2 = o.pos - half
	var end: Vector2 = o.pos + half
	climbs[a.id] = {"stairs": o.id, "origin": origin, "start": start, "end": end, "up": up,
		"time": 0.0, "approach": clampf(origin.distance_to(start) / 145.0, 0.05, 0.38), "rise": 0.0 if up else 1.0}
	a.speed = Vector2.ZERO
	a.running = false

func _walk_stairs(dt: float) -> void:
	for id: int in climbs.keys():
		var c: Dictionary = climbs[id]
		var a: Actor = main.actors.get(id)
		if not a or a.dead or not main.mod.objects.all.has(c.stairs):
			climbs.erase(id)
			continue
		c.time += dt
		var run := clampf((c.time - c.approach) / 0.72, 0.0, 1.0)
		var t := smoothstep(0.0, 1.0, run)
		var entry: Vector2 = c.origin.lerp(c.start, smoothstep(0.0, c.approach, c.time))
		var at: Vector2 = entry.lerp(c.end, t)
		c.rise = t if c.up else 1.0 - t
		if c.rise >= 0.5: a.traits.storey = 1
		else: a.traits.erase("storey")
		a.face(c.end - c.start if run > 0.0 else c.start - c.origin)
		a.position = at
		a.goal = at
		a.moving = run < 1.0
		if run >= 1.0:
			climbs.erase(id)
			if main.hosting:
				main.tell(a.id, "put", at)
				main.tell(a.id, "note", "Upper floor" if c.up else "Ground floor")

func save_player(a: Actor) -> Variant:
	if a.traits.has("home_bed"): return [storey(a), a.traits.home_bed]
	return storey(a)

func load_player(a: Actor, d: Variant) -> void:
	if d is Array:
		a.traits.home_bed = d[1]
		d = d[0]
	if d == 1: a.traits.storey = 1

func revived(a: Actor) -> void:
	# A bed can be above another room. Never respawn in midair if the
	# upper floor has been taken down while the player was away.
	if not a.traits.has("home_bed"): return
	var bed: Dictionary = main.mod.objects.all.get(a.traits.home_bed, {})
	if bed.is_empty() or bed.kind != "bed" or bed.pos != a.camp or not built(bed):
		a.traits.erase("home_bed")
		return
	_index()
	if bed.data.get("level", 0) == 1 and frame.decks.has(square(bed.pos)):
		a.traits.storey = 1

# ------------------------------------------------------------ towers and sledges
func _climb(a: Actor, o: Dictionary) -> void:
	var up: bool = a.traits.get("up", 0) == o.id
	if up: a.traits.erase("up")
	else: a.traits["up"] = o.id
	var at: Vector2 = o.pos + (Vector2(0, 40) if up else Vector2(0, 2))
	a.position = at
	a.goal = at
	main.tell(a.id, "put", at)

func can_move(a: Actor) -> bool: return not a.traits.has("up") and not stepping(a)
func can_act(a: Actor) -> bool: return not stepping(a)
func hurt_player(a: Actor, n: float, how: Dictionary) -> float: return 0.0 if a.traits.has("up") and how.get("kind", "bite") in ["bite", "claw", "charge", "tail"] else n
func died(a: Actor) -> void:
	climbs.erase(a.id)
	a.traits.erase("storey")
	a.traits.erase("rested")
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

## The heavier it is, the harder it falls
func fall_of(a: Actor, dmg: float) -> float: return dmg * clampf(sqrt(Species.of(a.kind).mass / 3.0) * a.traits.get("size", 1.0), 0.6, 4.0)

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
			if t.dmg > 0.0: main.animals.hurt(a, fall_of(a, t.dmg) if o.kind == "pit_trap" else t.dmg, _setter(o), {"kind": "trap", "part": "leg" if o.kind == "spikes" else "body"})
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
		if a.mind.get("prey", 0) is int and a.mind.get("prey", 0) != 0:
			if w.kind == "barricade" and a.mind.get("barbs", 0.0) < now():
				main.animals.hurt(a, 7.0, _setter(w))
				a.mind.barbs = now() + 1.2
			damage(w, 9.0 * dt)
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
		if b.is_empty() or not built(o) or b.get("hp", 0.0) >= 200.0 or b.need.is_empty(): continue      # bare ground does not fall apart
		var n: float = storm * 1.1 + main.mod.sky.rain * 0.12 + main.mod.sky.snow * 0.15
		if frame.protected_by_levee(square(o.pos)): n *= 0.45
		if n > 0.0 and (b.get("snap", "") == "roof" or shelter(o.pos, o.data.get("level", 0)).roof < 0.5): damage(o, n * randf())
	for a: Actor in main.players():
		if storey(a) and not frame.decks.has(square(a.position)): a.traits.erase("storey")
		if shelter(a.position, storey(a)).smoke > 0.6 and not a.dead:
			main.tell(a.id, "note", "Too much smoke")
			main.harm(a, 2.0, false, {"kind": "smoke"})

# ------------------------------------------------------------ placing
func pick(kind: String, like := {}, style := 0) -> void:
	stop_placing()
	turn = 0
	placing = kind
	cycle = 0
	choice = like
	finish = clampi(style, 0, Buildings.STYLES.size() - 1)
	hint_text = UI.text("", "small")
	hint = UI.card(hint_text, "Glass")
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.game.add_child(hint)
	main.hud.close_screen()
	_new_ghost()

func _redden(which: int) -> void:      # what would be taken down
	for id: int in main.mod.objects.nodes:
		var n: Node2D = main.mod.objects.nodes[id]
		n.modulate = Color(Color(1.5, 0.5, 0.4) if id == which else Color.WHITE, n.modulate.a)

func stop_placing() -> void:
	if placing == "down": _redden(0)
	placing = ""
	remove_id = 0
	planned = []
	last_ghost.clear()
	failure = ""
	if ghost: ghost.queue_free()
	ghost = null
	if is_instance_valid(hint): hint.queue_free()
	hint = null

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

## Rotate in integer grid space so rectangular cells still line up. The
## front of the entrance cell stays anchored under the cursor.
func _parts(kind: String, at: Vector2, t: int, level := 0) -> Array:
	if not Buildings.KINDS[kind].has("parts"): return [[kind, t, at, level]]
	var size: Array = Buildings.KINDS[kind].parts
	var list := []
	for p: Array in Buildings.pieces(kind):
		var b: Dictionary = Buildings.KINDS[p[0]]
		var c := Vector2(p[2] - Vector2i(size[0] / 2, size[1]))
		var edge: bool = b.get("snap", "") == "edge"
		c += (Vector2(0.5, 0) if p[1] == 0 else Vector2(0, 0.5)) if edge else Vector2(0.5, 0.5)
		for i in t: c = Vector2(-c.y, c.x)
		if b.get("snap", "") == "roof": c.y += 0.5
		list.append([p[0], (p[1] + t) % b.get("turns", 1), at + c * Buildings.CELL, p[3]])
	return list

func fits(a: Actor, kind: String, at: Vector2, t: int, ignore_id := 0) -> bool:
	return problem(a, kind, at, t, ignore_id) == ""

func problem(a: Actor, kind: String, at: Vector2, t: int, ignore_id := 0) -> String:
	if not at.is_finite() or a.position.distance_to(at) > ARM: return "Move closer"
	if not Buildings.KINDS.has(kind): return "Unknown plan"
	_index()
	var kit: bool = Buildings.KINDS[kind].has("parts")
	if kit and storey(a): return "Place plans at ground level"
	for p: Array in _parts(kind, at, t, storey(a)):
		var why := _problem_one(p[0], p[2], p[1], p[3], kit, ignore_id)
		if why != "": return why
	return ""

func _wet(pos: Vector2) -> bool:
	return main.island.ground(pos) in [Island.DEEP, Island.SHALLOW, Island.POND, Island.RIVER]

func _problem_one(kind: String, at: Vector2, t: int, level: int, kit: bool, ignore_id: int) -> String:
	var b: Dictionary = Buildings.KINDS[kind]
	var snaps: String = b.get("snap", "")
	var q := Frame.cell(kind, at)
	var pos := at - Vector2(0, Buildings.CELL.y * 0.5) if snaps == "roof" else at
	if level and b.has("ground"): return "Build this on the ground"
	if not kit:
		var why := frame.bearing(kind, at, t, level)
		if why != "": return why
	if not level:
		# A dry earthwork still occupies its bed. Bridges can span a cut.
		var chart: Dictionary = main.mod.rivers.flow.works
		if chart.has(q) and (kind not in ["bridge", "boardwalk", "jetty", "dock"] or chart[q].kind not in Rivers.CUTS): return "Riverworks occupy this site"
		var water := _wet(pos)
		if b.has("water"):
			if not water and not main.mod.craft.near_water(at): return "Find the water's edge"
		elif b.has("over"):
			if kind == "foundation" and main.island.ground(at) in [Island.DEEP, Island.POND]: return "Use a dock in deep water"
			if not water and not main.island.walkable(at): return "The slope is too steep"
		elif water:
			if kind in ["plot", "well", "cellar", "pit_trap", "channel", "drain"] or not frame.on_pier(kind, at, t): return "Needs dry land or a dock"
		elif not main.island.walkable(at): return "Find level ground"
	var room: float = b.get("room", 0.0)
	for o: Dictionary in main.mod.objects.near(at, 90.0):
		var c := kind_of(o)
		if c.is_empty() or o.id == ignore_id or o.data.get("level", 0) != level: continue
		var other: String = c.get("snap", "")
		var d := at.distance_to(o.pos)
		if snaps == other and snaps != "" and d < 3.0:
			if snaps == "edge" and o.data.t != t: continue
			if snaps != "cell" or b.get("slot", "") == c.get("slot", ""): return "Already occupied"
		if (snaps == "roof" and c.get("slot", "") == "deck" or other == "roof" and b.get("slot", "") == "deck") and Frame.cell(o.kind, o.pos) == q: return "Remove the ceiling first"
		if b.has("room") and c.has("room") and d < (room + c.room) * 0.72: return "Leave more room"
		if kind == "plot" and c.has("room") and d < c.room + 14.0 or o.kind == "plot" and b.has("room") and d < room + 14.0: return "Keep the field clear"
		if c.has("block") and b.has("room") and d < room * 0.6 or b.has("block") and c.has("room") and d < c.room * 0.6: return "Too close to an obstacle"
	if level: return ""
	for id: int in main.island.near(pos, 32.0 if snaps in ["cell", "roof"] else 20.0 if snaps == "edge" else room + 12.0):
		var thing: Dictionary = main.island.things[id]
		if thing.get("solid", Items.THINGS.get(thing.kind, {}).get("solid", 0.0)) > 0.0 and thing.left > 0: return "Clear trees and rocks first"
	return ""

func can_build(a: Actor, kind: String) -> bool: return locked(a, kind) == ""

func locked(a: Actor, kind: String) -> String:
	var b: Dictionary = Buildings.KINDS[kind]
	if b.has("tool") and not Buildings.DIGGERS.any(func(i: String) -> bool: return a.bag.get(i, 0) > 0): return "Carry a spade or digging stick"
	if b.has("skill") and main.mod.craft.skill(a, b.skill[0]) < b.skill[1]: return "Requires %d%% %s" % [roundi(b.skill[1] * 100.0), b.skill[0]]
	if b.has("parts"):
		var checked := {}
		for p: Array in Buildings.pieces(kind):
			if checked.has(p[0]): continue
			checked[p[0]] = true
			var reason := locked(a, p[0])
			if reason != "": return reason
	var seen: Dictionary = main.mod.craft.of(a).seen
	for k: String in b.need:
		if seen.has(k): continue
		if k.begins_with("#"):
			var options := Items.with_tag(k.substr(1))
			if options.any(func(i: String) -> bool: return seen.has(i)): continue
			# Use the same concrete examples as the material picker.
			var examples := PackedStringArray()
			for item: String in options.slice(0, 2): examples.append(Items.NAMES.get(item, item).to_lower())
			return "Find " + " or ".join(examples)
		return "Discover " + Items.NAMES.get(k, k).to_lower()
	return ""

func asked(a: Actor, what: String, d: Variant) -> bool:
	if not what.begins_with("build_"): return false
	if not main.can_act(a): return true
	match what:
		"build_put":
			if not d is Array or d.size() not in [4, 5] or not d[0] is String or not d[1] is Vector2 or not d[1].is_finite() or not d[2] is int or not d[3] is Dictionary: return true
			if d.size() == 5 and (not d[4] is int or d[4] < 0 or d[4] >= Buildings.STYLES.size()): return true
			if not Buildings.KINDS.has(d[0]) or not can_build(a, d[0]): return true
			var t: int = posmod(d[2], Buildings.KINDS[d[0]].get("turns", 1))
			var at := snap(d[0], d[1], t)
			var reason := problem(a, d[0], at, t)
			if reason != "":
				main.tell(a.id, "note", reason)
				return true
			var project: int = main.mod.objects.next_id
			for p: Array in _parts(d[0], at, t, storey(a)):
				var b: Dictionary = Buildings.KINDS[p[0]]
				var need: Dictionary = b.need
				var data := {"t": p[1], "level": p[3], "style": d[4] if d.size() == 5 else 0, "done": false, "hp": 0.2, "left": need.duplicate(), "all": _sum(need), "by": a.title, "like": _clean(d[3], need), "structural": true, "plan": d[0], "project": project}
				if p[3] == 0 and not b.has("water") and not b.has("over"):
					data.pier = _wet(p[2] - (Vector2(0, 20) if b.get("snap", "") == "roof" else Vector2.ZERO))
				var id: int = main.mod.objects.add(p[0], p[2], data)
				if need.is_empty():
					_finish(main.mod.objects.all[id])
					main.mod.objects.changed(id)
			main.mod.sound.everywhere("dig" if d[0] == "plot" else "hammer", at)
			_index(true)
		"build_descend":
			if storey(a):
				a.traits.erase("storey")
				main.harm(a, 5.0, true, {"kind": "fall"})
		"build_deliver":
			if d is int: deliver(a, d)
			main.tell_stats(a)
		"build_cancel":
			if d is int: cancel_plan(a, d)
		"build_down":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if o.is_empty() or kind_of(o).is_empty() or o.pos.distance_to(a.position) > ARM or o.data.get("level", 0) != storey(a): return true
			take_down(o, 0.6)
		"build_fuel":
			var chosen := ""
			var id := 0
			if d is int: id = d
			elif d is Array and d.size() == 2 and d[0] is int and d[1] is String and Items.FUEL.has(d[1]):
				id = d[0]
				chosen = d[1]
			else: return true
			var o: Dictionary = main.mod.objects.all.get(id, {})
			if not o.is_empty() and built(o) and o.data.get("level", 0) == storey(a) and o.pos.distance_to(a.position) < Craft.FAR: add_fuel(a, o, chosen)
			main.tell_stats(a)
		"build_mill", "build_unload":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if o.get("kind") != "workbench" or not built(o) or o.data.get("level", 0) != storey(a) or o.pos.distance_to(a.position) >= Craft.FAR: return true
			_mill(a, o, what == "build_unload")
			main.tell_stats(a)
		"build_out":
			var o: Dictionary = main.mod.objects.all.get(d, {}) if d is int else {}
			if not o.is_empty() and built(o) and o.data.get("level", 0) == storey(a) and o.pos.distance_to(a.position) < Craft.FAR: _take_out(a, o)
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
		if k.begins_with("#") and like.get(k) is String and Items.has_tag(like[k], k.substr(1)): c[k] = like[k]
	return c

func press(code: Key) -> bool:
	if placing == "": return false
	if code == KEY_ESCAPE: stop_placing()
	elif code == KEY_R:
		if placing == "down": cycle += 1
		elif main.down(KEY_SHIFT):
			finish = (finish + 1) % Buildings.STYLES.size()
			screen.finish = finish
		else: turn = (turn + 1) % Buildings.KINDS[placing].get("turns", 1)
		if placing != "down": _new_ghost()
	else: return false
	return true

func mouse(e: InputEventMouseButton, aim: Vector2) -> bool:
	if placing == "" or not e.pressed: return false
	if e.button_index == MOUSE_BUTTON_RIGHT:
		stop_placing()
		return true
	if e.button_index != MOUSE_BUTTON_LEFT: return false
	# Preserve explicit aim for input events without screen coordinates.
	var p: Vector2 = main.me.position + aim
	if e.position != Vector2.ZERO:
		var y := STOREY * storey(main.me)
		p = main.wild.pick(e.position, y) if main.wild and main.wild.visible else main.pointer(y)
	if placing == "down":
		var o := _under(p)
		if o.is_empty(): return true
		var count := collapse_after(o).size()
		if count == 0: main.ask("build_down", o.id)
		else:
			stop_placing()
			var detail := "One more piece will collapse." if count == 1 else "%d more pieces will collapse." % count
			UI.confirm("Remove the %s?" % Buildings.name_of(o.kind).to_lower(), "Take down", func() -> void: main.ask("build_down", o.id), detail + " Stored goods will fall to the ground.")
		return true
	var t: int = turn % Buildings.KINDS[placing].get("turns", 1)
	var at := snap(placing, _in_arm(p), t)
	var why := problem(main.me, placing, at, t)
	if why != "":
		main.hud.note(why)
		return true
	main.ask("build_put", [placing, at, t, choice, finish])
	if not Buildings.KINDS[placing].has("snap"): stop_placing()
	return true

func _in_arm(p: Vector2) -> Vector2: return main.me.position + (p - main.me.position).limit_length(ARM - 34.0)

func _under(p: Vector2) -> Dictionary:
	var choices := []
	for o: Dictionary in main.mod.objects.near(p, 34.0):
		if not kind_of(o).is_empty() and o.pos.distance_to(main.me.position) <= ARM and o.data.get("level", 0) == storey(main.me): choices.append(o)
	return {} if choices.is_empty() else choices[cycle % choices.size()]

func preview() -> Array: return planned
func removing() -> int: return remove_id

func told(what: String, d: Variant) -> bool:
	match what:
		"build_stairs":
			var player: Actor = main.actors.get(d[0])
			var stairs: Dictionary = main.mod.objects.all.get(d[1], {})
			if player and not stairs.is_empty(): _start_climb(player, stairs, d[2], d[3])
		"build_home":
			main.me.camp = d[0]
			main.hud.note("Home set   ·   %s to rest" % main.hud.key_name(KEY_Z) if d[1] else "Home set")
		"build_rest":
			main.me.traits.rested = d
			main.me.wind = main.most_breath(main.me)
			main.me.winded = false
			main.hud.note("Rested · 15% more stamina")
		"build_projects":
			screen.group = "Projects"
			main.hud.toggle_screen("build")
		_: return false
	return true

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
	if Buildings.Catalog.EXTRA.has(n): return n
	if b.get("turns", 1) == 2: n += "_%d" % d.get("t", 0)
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
	if not main.playing: return
	if main.hosting: _keep_out(dt)
	# Input is locked on stairs, but the climbing player's gait stays active.
	for id: int in climbs:
		if main.actors.has(id): main.actors[id].moving = true

func step(dt: float) -> void:
	if main.me == null: return
	_walk_stairs(dt)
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
	hint.visible = main.hud.open.is_empty() and not main.hud.pause.visible
	var p: Vector2 = main.pointer(STOREY * storey(main.me))
	if placing == "down":
		var item := _under(p)
		if item.get("id", 0) != remove_id or Time.get_ticks_msec() > warning_time:
			warning_time = Time.get_ticks_msec() + 450
			warning_count = 0 if item.is_empty() else collapse_after(item).size()
			remove_id = item.get("id", 0)
			_redden(remove_id)
		var phrase := "Point at a building" if item.is_empty() else "Remove " + Buildings.name_of(item.kind)
		if warning_count > 0: phrase += "   ·   %d at risk" % warning_count
		_hint(phrase + "   ·   %s cycle   ·   RMB cancel" % main.hud.key_name(KEY_R), UI.WARN)
		return
	var t: int = turn % Buildings.KINDS[placing].get("turns", 1)
	ghost.position = snap(placing, _in_arm(p), t)
	var key_ := [placing, ghost.position, t, storey(main.me), finish]
	if last_ghost != key_ or Time.get_ticks_msec() > ghost_tick:
		last_ghost = key_
		ghost_tick = Time.get_ticks_msec() + 160
		failure = problem(main.me, placing, ghost.position, t)
		planned = []
		for part: Array in _parts(placing, ghost.position, t, storey(main.me)):
			planned.append({"kind": part[0], "pos": part[2], "data": {"done": true, "hp": 1.0, "t": part[1], "level": part[3], "style": finish}, "valid": failure == ""})
	var message := "Place " + Buildings.name_of(placing) if failure == "" else failure
	var keyname: String = main.hud.key_name(KEY_R)
	if Buildings.KINDS[placing].get("turns", 1) > 1: message += "   ·   %s rotate" % keyname
	if failure == "": message += "   ·   %s + %s   %s" % [main.hud.key_name(KEY_SHIFT), keyname, Buildings.STYLES[finish]]
	_hint(message + "   ·   RMB cancel", UI.INK if failure == "" else UI.WARN)
	ghost.modulate = Color(0.75, 1.1, 0.75, 0.75) if failure == "" else Color(1.3, 0.45, 0.40, 0.65)

func _hint(words: String, tint: Color) -> void:
	if hint_text.text != words:
		hint_text.text = words
		hint_text.add_theme_color_override("font_color", tint)
		hint.reset_size()
	var size: Vector2 = main.hud.game.size
	hint.position = Vector2((size.x - hint.size.x) * 0.5, size.y - hint.size.y - 96.0).round()

## Hide the room ceiling, upstairs furniture and the near wall. Staircases
## remain visible as an exit even when the loft is cut away.
func cutaway(o: Dictionary) -> bool:
	if not main.me or o.get("id", 0) == remove_id and remove_id != 0: return false
	var b := kind_of(o)
	if b.is_empty(): return false
	var level := storey(main.me)
	var layer: int = o.data.get("level", 0)
	var c := Frame.cell(o.kind, o.pos)
	if layer > level:
		if exposed.has(c): return true
		if b.get("snap", "") == "edge":
			for cell: Vector2i in Frame.footprint(o.kind, o.pos, o.data.get("t", 0)):
				if exposed.has(cell): return true
	if level != layer: return false
	if b.get("snap", "") == "roof" or o.kind == "loft": return exposed.has(c)
	if b.has("block") and not main.view.first:      # walls between you and the camera
		var d: Vector2 = o.pos - main.me.position
		var eye: Vector2 = main.view.to_land(Vector2.DOWN)
		if o.data.get("t", 0) % 2 == 0: return absf(eye.y) > 0.4 and d.y * signf(eye.y) > 0.0 and absf(d.y) < 44.0 and absf(d.x) < 40.0
		return absf(eye.x) > 0.4 and d.x * signf(eye.x) > 0.0 and absf(d.x) < 44.0 and absf(d.y) < 40.0
	return false

func _see_inside(dt: float) -> void:
	_index()
	var c := square(main.me.position)
	var level := storey(main.me)
	exposed.clear()
	if frame.covers[level].has(c):
		for q: Vector2i in room_of(c, level): exposed[q] = true
	var k := 1.0 - exp(-9.0 * dt)
	for layer: Dictionary in frame.covers:
		for o: Dictionary in layer.values():
			var n: Node2D = main.mod.objects.nodes.get(o.id)
			if n: n.modulate.a = lerpf(n.modulate.a, 0.0 if cutaway(o) else 1.0, k)
	for walls: Dictionary in frame.walls:
		for o: Dictionary in walls.values():
			var n: Node2D = main.mod.objects.nodes.get(o.id)
			if n: n.modulate.a = lerpf(n.modulate.a, 0.45 if cutaway(o) else 1.0, k)

func _smoke(dt: float) -> void:
	puff -= dt
	if puff > 0.0: return
	puff = 0.7
	for id: int in main.mod.objects.nodes:
		var o: Dictionary = main.mod.objects.all[id]
		var b := kind_of(o)
		if b.has("smoke_out") and burning(o): main.mod.fx.burst("smoke", o.pos + Vector2(b.smoke_out[0], b.smoke_out[1]), Vector2.UP, 0.6)
