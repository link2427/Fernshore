extends Module
## The player steers locally. The host owns hands, transfers and what lies on the ground.
## What you have in either hand is part of your bag until it actually leaves you.

const LEFT := ["torch", "shield", "basket"]
const REACH := 48.0
const PUSH := 28.0
const VAULT_TIME := 0.48
const BRAKE := 560.0       # Stop a full sprint in one fifth of a second.
const REVERSE := 640.0     # Plant the leading foot harder on a deliberate about-turn.

var crawling := false
var flights := {}             # pile id -> origin, travel time and time left
var vaults := {}              # actor id -> start, end and time in the air
var slope := 0.0
var stride := 0.0
var breath_delay := 0.0
var last_wind := 0.0

func _ready() -> void:
	Objects.KINDS["planted_torch"] = {"node": _torch_node, "reach": REACH, "say": _torch_text, "use": _reclaim}

func _torch_node(_o: Dictionary) -> Node2D:
	var n := Node2D.new()
	if main.wild and main.wild.visible: return n
	# Islands from earlier versions still use the canvas renderer.
	var stick := Line2D.new()
	stick.points = PackedVector2Array([Vector2.ZERO, Vector2(1.5, -17.0)])
	stick.default_color = Color("765035")
	stick.width = 2.0
	n.add_child(stick)
	var tip := Art.flame(n, 12.0, 19.0)
	tip.position = Vector2(1.5, -15.0)
	Art.glow(n, 1.8, Color(1, 0.68, 0.39), tip.position)
	return n

func clear() -> void:
	crawling = false
	flights.clear()
	vaults.clear()
	slope = 0.0
	stride = 0.0
	breath_delay = 0.0
	last_wind = 0.0

func save_player(a: Actor) -> Variant:
	return [a.traits.get("offhand", ""), _carried(a)]

func load_player(a: Actor, d: Variant) -> void:
	if not d is Array or d.size() != 2: return
	if d[0] in LEFT: a.traits.offhand = d[0]
	if d[1] is String and d[1] != "" and a.bag.get(d[1], 0) > 0: _lift(a, d[1])
	check(a)

func died(a: Actor) -> void:
	if not a.person(): return
	_release(a)
	if _carried(a) != "": a.traits.erase("carry")
	for k: String in ["offhand", "crawl", "vault"]: a.traits.erase(k)
	vaults.erase(a.id)
	if a == main.me: crawling = false

func _carried(a: Actor) -> String:
	var what: Variant = a.traits.get("carry")
	return what if what is String else ""

func _two(a: Actor) -> bool:
	return Items.DATA.get(a.hold, {}).get("hands", 1) >= 2 or a.held_kind() == "bow"

func _dragging(a: Actor) -> bool:
	return a.traits.has("grip") or a.traits.has("drag") or a.traits.has("pull")

func _taking(a: Actor) -> bool:
	return a.traits.has("carry") or _dragging(a)

func can_act(a: Actor) -> bool:
	return not (a.traits.has("grip") or a.traits.has("vault") or a.traits.has("climb") or a.traits.has("dive") or a.traits.has("crawl") or _carried(a) != "")

func can_move(a: Actor) -> bool:
	return not vaults.has(a.id)

func _mass(a: Actor, item: String) -> float:
	return main.mod.craft.facts(a, item).get("kg", Items.weight(item))

func speed(a: Actor) -> float:
	if a.traits.has("crawl"): return 0.54
	var carried := _carried(a)
	if carried != "": return clampf(0.91 - _mass(a, carried) * 0.025, 0.39, 0.91)
	if a.traits.has("grip"):
		var load_: Dictionary = main.mod.objects.all.get(a.traits.grip, {})
		var data: Dictionary = load_.get("data", {})
		return clampf(0.78 - Craft.weigh(data.get("bag", {}), data.get("about", {})) * 0.012, 0.2, 0.78)
	if a.traits.has("pull"): return 0.73
	return 1.0

## A tool can also be worn out, crafted, eaten, put away or used by another module.
func check(a: Actor) -> void:
	var left: String = a.traits.get("offhand", "")
	if left != "" and (_two(a) or a.hold == left or a.bag.get(left, 0) <= 0):
		a.traits.erase("offhand")
	var held := _carried(a)
	if held != "" and (a.bag.get(held, 0) <= 0 or a.hold != "" or a.traits.has("swim")): a.traits.erase("carry")
	# Only the visible edge goes over the wire. The full build stays private.
	var parts: Dictionary = main.mod.craft.facts(a, a.hold).get("parts", {}) if a.hold != "" else {}
	var edge: String = parts.get("#blade", parts.get("#tip", parts.get("#hafting", "")))
	if edge == "": a.traits.erase("edge")
	else: a.traits.edge = edge

func made(a: Actor, _what: String) -> void: check(a)

func host_tick() -> void:
	for torch: Dictionary in main.mod.objects.of("planted_torch"):
		if torch.data.get("out_at", INF) <= main.mod.build.now(): main.mod.objects.remove(torch.id)
	for a: Actor in main.players():
		check(a)
		if not a.traits.has("grip"): continue
		var load_: Dictionary = main.mod.objects.all.get(a.traits.grip, {})
		if load_.is_empty() or a.position.distance_to(load_.pos) > 64.0 or not main.mod.medical.awake(a) or a.traits.has("swim"): _release(a)

func _left(a: Actor, item: String) -> void:
	if item != "" and (item not in LEFT or a.bag.get(item, 0) < 1): return
	if item == "": a.traits.erase("offhand")
	else:
		if a.hold == item or _two(a): a.hold = ""
		a.traits.offhand = item
	main.mod.sound.everywhere("craft", a.position, 1.22, 0.45)

func _lift(a: Actor, item: String) -> void:
	if item == "" or a.bag.get(item, 0) < 1: return
	a.hold = ""
	a.traits.erase("offhand")
	a.traits.carry = item

func _same_level(a: Actor, o: Dictionary) -> bool:
	return a.traits.get("storey", 0) == o.data.get("level", 0)

func _reachable(a: Actor, at: Vector2) -> bool:
	var count := maxi(1, ceili(a.position.distance_to(at) / 7.0))
	for i in count:
		var p := a.position.lerp(at, float(i + 1) / count)
		if main.mod.build.passable(a, p) < 0: return false
	return true

func _torch_text(a: Actor, o: Dictionary) -> String:
	return "Take torch" if _same_level(a, o) and _reachable(a, o.pos) else ""

func _reclaim(a: Actor, o: Dictionary) -> void:
	if not _same_level(a, o) or not _reachable(a, o.pos) or not main.mod.objects.all.has(o.id): return
	if a.bag.get("torch", 0) > 0:
		main.tell(a.id, "note", "Already carrying a torch")
		return
	main.mod.craft.receive(a, {"torch": 1}, o.data.get("about", {}))
	var left: float = o.data.get("out_at", INF) - main.mod.build.now()
	main.mod.caves.burnt.get_or_add(a.id, {})["torch"] = clampf(Caves.TORCH - left, 0.0, Caves.TORCH)
	a.traits.erase("unlit")
	main.mod.objects.remove(o.id)
	if not a.traits.has("offhand") and not _two(a): _left(a, "torch")
	main.mod.craft.dirty[a.id] = true

func _loose(a: Actor) -> Dictionary:
	for o: Dictionary in main.mod.objects.near(a.position, REACH):
		if o.kind not in ["big_log", "pile"] or not _same_level(a, o) or flights.has(o.id) or not _reachable(a, o.pos): continue
		if o.kind == "big_log" and o.data.held.size() < 2: return o
		if o.kind != "pile" or o.data.bag.is_empty(): continue
		if not main.players().any(func(who: Actor) -> bool: return who.traits.get("grip") == o.id): return o
	return {}

func _friend(a: Actor, way: Vector2, item: String) -> Actor:
	var target: Actor
	var near := REACH + 10.0
	for b: Actor in main.players():
		if a == b or b.dead or a.traits.get("storey", 0) != b.traits.get("storey", 0): continue
		var d := b.position - a.position
		if d.length() > near or d.normalized().dot(way) < 0.68: continue
		if Items.one_only(item) and b.bag.get(item, 0) > 0: continue
		if not _reachable(a, b.position): continue
		target = b
		near = d.length()
	return target

func _what(a: Actor) -> String:
	if _carried(a) != "": return _carried(a)
	if a.traits.get("offhand", "") == "torch": return "torch"
	return a.hold if a.hold != "" else a.traits.get("offhand", "")

func _intent(a: Actor, way: Vector2, shift: bool) -> Dictionary:
	if a.traits.has("grip") or a.traits.has("hauling"): return {"verb": "release", "say": "Let go"}
	if a.dead or a.traits.has("swim") or _dragging(a) or a.traits.has("boat"): return {}
	if _carried(a) == "" and not main.can_act(a): return {}
	var item := _what(a)
	if _carried(a) == "":
		var o := _loose(a)
		if not o.is_empty():
			if o.kind == "big_log": return {"verb": "log", "say": "Haul log", "o": o}
			if shift or Craft.weigh(o.data.bag, o.data.get("about", {})) > 15.0: return {"verb": "drag", "say": "Drag pile", "o": o}
			var k: String = o.data.bag.keys()[0]
			return {"verb": "lift", "say": "Lift " + Items.NAMES[k].to_lower(), "o": o, "item": k}
	if item == "" or a.bag.get(item, 0) < 1: return {}
	var label: String = Items.NAMES.get(item, item).to_lower()
	if shift: return {"verb": "throw", "say": "Toss " + label, "item": item}
	var other := _friend(a, way, item)
	if other: return {"verb": "pass", "say": "Pass to " + other.title, "item": item, "who": other}
	if item == "torch" and not a.traits.has("unlit"): return {"verb": "plant", "say": "Plant torch", "item": item}
	return {"verb": "drop", "say": "Set down " + label, "item": item}

func _aim(a: Actor) -> Vector2:
	var way: Vector2 = main.pointer() - a.position
	return way if way.length_squared() > 1.0 and way.is_finite() else a.ahead() * 80.0

func hint(a: Actor) -> String:
	return _intent(a, _aim(a).normalized(), main.down(KEY_SHIFT)).get("say", "")

func press(code: Key) -> bool:
	if main.me.dead: return false
	match code:
		KEY_G: main.ask("hands_cycle")
		KEY_B: main.ask("hands_use", [_aim(main.me), main.down(KEY_SHIFT)])
		_: return false
	return true

func asked(a: Actor, what: String, d: Variant) -> bool:
	if what == "hold" and _carried(a) != "" and d is String and (d == "" or Items.TOOLS.has(d) and a.bag.get(d, 0) > 0):
		a.traits.erase("carry")
	if not what.begins_with("hands_"): return false
	if what == "hands_crawl":
		if d is bool:
			if not d: a.traits.erase("crawl")
			elif not _taking(a) and main.can_move(a) and not main.mod.boats.swims(a) and not a.traits.has("boat") and not a.traits.has("ride"):
				a.traits.crawl = true
		return true
	if what == "hands_vault":
		if d is Vector2 and d.is_finite() and d.length_squared() > 0.01: _vault(a, d.normalized())
		return true
	if not main.mod.medical.awake(a): return true
	if _carried(a) != "" and what == "hands_cycle":
		a.traits.erase("carry")
	elif what == "hands_use":
		if not (d is Array and d.size() == 2 and d[0] is Vector2 and d[0].is_finite() and d[1] is bool): return true
		if a.busy > 0.0 or d[0].length_squared() <= 0.01: return true
		var intent := _intent(a, d[0].normalized(), d[1])
		if intent.is_empty(): return true
		_use_hands(a, intent, d[0])
	elif main.can_act(a) and not _taking(a):
		match what:
			"hands_lift": if d is String and Items.NAMES.has(d): _lift(a, d)
			"hands_left": if d is String: _left(a, d)
			"hands_cycle":
				var next := [""]
				for k: String in LEFT:
					if a.bag.get(k, 0) > 0: next.append(k)
				if next.size() == 1: main.tell(a.id, "note", "No offhand gear")
				else: _left(a, next[(next.find(a.traits.get("offhand", "")) + 1) % next.size()])
	check(a)
	main.tell_stats(a)
	main._send_traits()
	return true

func _release(a: Actor) -> void:
	if not a.traits.has("grip"): return
	var o: Dictionary = main.mod.objects.all.get(a.traits.grip, {})
	a.traits.erase("grip")
	if not o.is_empty(): main.mod.objects.move(o.id, o.pos)

func _use_hands(a: Actor, r: Dictionary, aim: Vector2) -> void:
	var craft: Craft = main.mod.craft
	var objects: Objects = main.mod.objects
	match r.verb:
		"release":
			if a.traits.has("hauling"): main.mod.coop.let_go(a)
			_release(a)
		"log":
			r.o.data.held.append(a.id)
			a.traits.hauling = r.o.id
			a.traits.carry = true
			objects.changed(r.o.id)
		"drag":
			a.traits.grip = r.o.id
			a.face(r.o.pos - a.position)
		"lift":
			if Items.one_only(r.item) and a.bag.get(r.item, 0) > 0:
				main.tell(a.id, "note", "Already carrying one")
				return
			craft._take(a, r.o, r.item, 1)
			if r.o.data.bag.is_empty(): objects.remove(r.o.id)
			_lift(a, r.item)
			main.tell_all("hands_gesture", [a.id, "lift", 0.38, r.o.pos - a.position])
		_:
			var at := _landing(a, aim, r.verb == "throw", r.item)
			if r.verb != "pass" and at == Vector2.INF:
				main.tell(a.id, "note", "No room here")
				return
			var info: Dictionary = craft._facts_out(a, r.item).duplicate(true)
			var about := {r.item: [info]} if not info.is_empty() else {}
			var age: float = craft.of(a).age.get(r.item, 0.0)
			main.give(a, r.item, -1)
			if a.hold == r.item: a.hold = ""
			if a.traits.get("offhand") == r.item: a.traits.erase("offhand")
			a.traits.erase("carry")
			var level: int = a.traits.get("storey", 0)
			if r.verb == "pass":
				var mate: Actor = r.who
				var have: int = mate.bag.get(r.item, 0)
				var ages: Dictionary = craft.of(mate).age
				ages[r.item] = (ages.get(r.item, 0.0) * have + age) / (have + 1)
				craft.receive(mate, {r.item: 1}, about, true)
				if r.item == "torch":
					main.mod.caves.burnt.get_or_add(mate.id, {})["torch"] = main.mod.caves.burnt.get(a.id, {}).get("torch", 0.0)
					main.mod.caves.burnt.get_or_add(a.id, {}).erase("torch")
					if a.traits.has("unlit"): mate.traits.unlit = true
					else: mate.traits.erase("unlit")
					a.traits.erase("unlit")
				main.mod.food.remember_transfer(mate, r.item)
				craft.dirty[mate.id] = true
				main.tell_stats(mate)
				main.tell_all("hands_gesture", [mate.id, "receive", 0.40, a.position - mate.position])
			elif r.verb == "plant":
				var spent: Dictionary = main.mod.caves.burnt.get_or_add(a.id, {})
				var out: float = main.mod.build.now() + Caves.TORCH - spent.get("torch", 0.0)
				spent.erase("torch")
				objects.add("planted_torch", at, {"about": about, "level": level, "out_at": out})
			else:
				var id := objects.add("pile", at, {"bag": {r.item: 1}, "about": about, "age": {r.item: age}, "level": level})
				if r.verb == "throw":
					main.tell_all("hands_flight", [id, a.position, 0.26 + at.distance_to(a.position) / 490.0])
					a.body.effort(0.3 + info.get("kg", Items.weight(r.item)) * 0.09)
			main.tell_all("hands_gesture", [a.id, r.verb, 0.4, aim])
	craft.dirty[a.id] = true
	a.busy = 0.26
	main.mod.sound.everywhere("craft", a.position, 0.86, 0.5)

func _landing(a: Actor, aim: Vector2, toss: bool, item: String) -> Vector2:
	var limit := clampf(190.0 * a.body.strength() / sqrt(1.0 + _mass(a, item)), PUSH, 210.0)
	var far := clampf(aim.length(), PUSH, limit) if toss else PUSH
	var last := Vector2.INF
	var path := aim.normalized()
	for i in range(1, ceili(far / 5.0) + 1):
		var p := a.position + path * minf(i * 5.0, far)
		if not _clear(a, p, 2.0): break
		if i >= 3: last = p
	return last

func _clear(a: Actor, p: Vector2, room: float) -> bool:
	var pass_: int = main.mod.build.passable(a, p)
	if pass_ < 0 or pass_ == 0 and not main.island.walkable(p): return false
	if main.mod.caves.passable(a, p) < 0: return false
	for o: Dictionary in main.mod.objects.near(p, 62.0):
		if _same_level(a, o) and main.mod.objects.solid(o) > 0.0 and o.pos.distance_to(p) < main.mod.objects.solid(o) + room: return false
	if pass_ > 0: return true
	for i: int in main.island.near(p, 46.0):
		var t: Dictionary = main.island.things[i]
		var solid: float = t.get("solid", Items.THINGS[t.kind].get("solid", 0.0))
		if solid > 0.0 and p.distance_to(t.pos) < solid + room: return false
	return true

func told(what: String, d: Variant) -> bool:
	match what:
		"hands_flight": flights[d[0]] = {"from": d[1], "total": d[2], "left": d[2]}
		"hands_gesture":
			var a: Actor = main.actors.get(d[0])
			if a:
				a.face(d[3])
				a.play(d[1], d[2])
		"hands_vault":
			var a: Actor = main.actors.get(d[0])
			if a:
				vaults[a.id] = {"from": d[1], "to": d[2], "left": VAULT_TIME}
				a.play("vault", VAULT_TIME)
				if a == main.me: a.wind = maxf(0.0, a.wind - 8.0)
		_: return false
	return true

func launch_offset(o: Dictionary) -> Vector3:
	var f: Dictionary = flights.get(o.id, {})
	if f.is_empty(): return Vector3.ZERO
	var t: float = 1.0 - f.left / f.total
	var d: Vector2 = (f.from - o.pos) * (1.0 - t) / Art.M
	return Vector3(d.x, 1.04 * (1.0 - t) + 4.9 * f.total * f.total * t * (1.0 - t), d.y)

func step(dt: float) -> void:
	for id: int in flights.keys():
		flights[id].left -= dt
		if flights[id].left > 0.0: continue
		flights.erase(id)
		var o: Dictionary = main.mod.objects.all.get(id, {})
		if not o.is_empty(): main.mod.sound.play("step", o.pos, 0.74, 0.78)
	for id: int in vaults.keys():
		var v: Dictionary = vaults[id]
		var a: Actor = main.actors.get(id)
		v.left -= dt
		if a and not a.dead and a == main.me:
			var t := clampf(1.0 - v.left / VAULT_TIME, 0.0, 1.0)
			a.position = v.from.lerp(v.to, t * 0.6 + smoothstep(0.0, 1.0, t) * 0.4)
			a.goal = a.position
		if a and not a.dead and v.left > 0.0: continue
		vaults.erase(id)
		if not a: continue
		if main.hosting: a.traits.erase("vault")
		if a == main.me:
			main.mod.fx.shake(0.07)
			main.mod.sound.play("step", a.position, 0.83, 0.96)
	for a: Actor in main.players():
		if not a.traits.has("grip"): continue
		var o: Dictionary = main.mod.objects.all.get(a.traits.grip, {})
		if o.is_empty(): continue
		var delta: Vector2 = a.position + a.ahead() * PUSH - o.pos
		if delta.length() < 0.4: continue
		var next: Vector2 = o.pos + delta.limit_length(76.0 * dt)
		if _clear(a, next, 6.0): main.mod.objects.told("obj_move", [o.id, next])


## We decide if a vault is possible again on the host. A wall, a drop or a second
## obstacle behind a low rock always cancels it, even on a running approach.
func _over(a: Actor, forward: Vector2) -> Vector2:
	var far := 0.0
	for o: Dictionary in main.mod.objects.near(a.position, 60.0, "big_log"):
		if not o.data.held.is_empty() or not _same_level(a, o): continue
		var axis := Vector2.from_angle(o.data.get("turn", 0.0))
		var span: Vector2 = Geometry2D.get_closest_point_to_segment(a.position, o.pos - axis * 32.0, o.pos + axis * 32.0) - a.position
		if span.length() > 22.0 or span.dot(forward) < 4.0 or absf(axis.dot(forward)) > 0.76: continue
		far = 42.0
		break
	if far <= 0.0 and a.traits.get("storey", 0) == 0:
		for id: int in main.island.near(a.position, 36.0):
			var t: Dictionary = main.island.things[id]
			if t.kind != "rock" and not (t.kind == "tree" and t.left <= 0): continue
			var span: Vector2 = t.pos - a.position
			if span.normalized().dot(forward) < 0.92: continue
			far = span.length() + 29.0
			break
	if far <= 0.0: return Vector2.INF
	var to := a.position + forward * far
	if not _clear(a, to, 9.0) or absf(elevation(to) - elevation(a.position)) > 0.90: return Vector2.INF
	for i in range(1, 8):
		var at := a.position.lerp(to, i / 8.0)
		if not main.island.walkable(at) or not main.passable(a, at): return Vector2.INF
		for o: Dictionary in main.mod.objects.near(at, 50.0):
			if o.kind == "big_log" or not _same_level(a, o): continue
			var solid: float = main.mod.objects.solid(o)
			if solid > 0.0 and at.distance_to(o.pos) < solid + 8.0: return Vector2.INF
		for k: int in main.island.near(at, 26.0):
			var obstacle: Dictionary = main.island.things[k]
			if obstacle.kind == "tree" and obstacle.left > 0: return Vector2.INF
	return to

func _vault(a: Actor, forward: Vector2) -> void:
	if a.busy > 0.0 or _taking(a) or not main.can_act(a) or not main.can_move(a) or a.traits.has("boat") or a.traits.has("ride") or main.mod.boats.swims(a): return
	var to := _over(a, forward)
	if to == Vector2.INF: return
	a.busy = VAULT_TIME
	a.traits.vault = true
	a.body.effort(0.7)
	main.tell_all("hands_vault", [a.id, a.position, to])

func elevation(p: Vector2) -> float:
	if "wild" in main and main.wild and main.wild.visible and main.wild.terrain: return main.wild.terrain.y_at(p)
	if not main.island is World3 or p.x > Island.deep: return 0.0
	return main.island.relief(p, main.island.height(p)) * 4.0

func _grade(a: Actor, way: Vector2) -> float:
	if a.traits.get("storey", 0) > 0 or a.traits.has("boat") or a.traits.has("swim"): return 0.0
	var sample := way.normalized() * 11.0
	return clampf((elevation(a.position + sample) - elevation(a.position - sample)) * Art.M / 22.0, -0.8, 0.8)

func _breath(a: Actor, swim: bool, dt: float) -> void:
	if swim: return # The boats module handles both swimming and holding breath.
	var most: float = main.most_breath(a)
	breath_delay = maxf(0.0, breath_delay - dt)
	if last_wind - a.wind > 2.0: breath_delay = 0.42
	var change := (7.0 if a.moving else 14.0) if breath_delay <= 0.0 else 0.0
	if a.running:
		change = -7.0 - maxf(0.0, slope) * 10.0
		breath_delay = 0.32
	elif a.moving and (_taking(a) or slope > 0.47): change = 1.25 - maxf(slope, 0.0) * 4.8
	a.wind = clampf(a.wind + change * dt, 0.0, most)
	last_wind = a.wind
	if a.wind <= 0.0: a.winded = true
	elif a.wind > most * 0.25: a.winded = false

func _slide(a: Actor, step_to: Vector2) -> Vector2:
	var upper: bool = a.traits.get("storey", 0) > 0
	var may := func(p: Vector2) -> bool: return main.passable(a, p)
	var at := a.position
	if upper:
		for delta: Vector2 in [step_to, Vector2(step_to.x, 0), Vector2(0, step_to.y)]:
			if may.call(at + delta):
				at += delta
				break
	else: at = main.island.slide(at, step_to, 9.0, may)
	for o: Dictionary in main.mod.objects.near(at, 90.0):
		if not _same_level(a, o): continue
		if o.kind == "big_log" and o.data.held.is_empty():
			var axis := Vector2.from_angle(o.data.get("turn", 0.0)) * 32.0
			var closest := Geometry2D.get_closest_point_to_segment(at, o.pos - axis, o.pos + axis)
			if at.distance_to(closest) < 13.0 and at.distance_squared_to(closest) < a.position.distance_squared_to(closest):
				var edge := closest + closest.direction_to(at) * 13.0
				if may.call(edge): at = edge
			continue
		var gap: float = main.mod.objects.solid(o)
		var away: Vector2 = at - o.pos
		if gap <= 0.0 or away.length() >= gap + 9.0: continue
		var out: Vector2 = o.pos + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * (gap + 9.0)
		if may.call(out): at = out
	return at

## Integrate the velocity ramp and the remainder of the frame separately.
## Crossing zero during a reversal ends braking and starts normal acceleration.
static func _travel(a: Actor, want: Vector2, traction: float, swim: bool, dt: float) -> Vector2:
	if swim: return a.push(want, 105.0, dt) * dt
	var delta := Vector2.ZERO
	var start := a.speed
	if start.dot(want) < 0.0:
		var turn := start.direction_to(want)
		var brake_time := minf(dt, -start.dot(want) / (turn.dot(want) * REVERSE * traction))
		a.push(want, REVERSE * traction, brake_time)
		delta = (start + a.speed) * (0.5 * brake_time)
		start = a.speed
		dt -= brake_time
	var grip := (BRAKE if want.is_zero_approx() else Actor.GRIP) * traction
	var ramp := minf(dt, start.distance_to(want) / grip)
	a.push(want, grip, dt)
	return delta + (start + a.speed) * (0.5 * ramp) + a.speed * (dt - ramp)

func walk(way: Vector2, sprint: bool, dt: float) -> void:
	var a: Actor = main.me
	dt = minf(dt, 0.05)
	if a.dead or not main.can_move(a):
		a.speed = Vector2.ZERO
		a.running = false
		if not a.traits.has("climb"): a.moving = vaults.has(a.id)
		if not a.dead and not (a.moving or a.traits.has("climb")): _breath(a, main.mod.boats.swims(a), dt)
		return
	var swim: bool = main.mod.boats.swims(a)
	var low: bool = not swim and (main.down(KEY_CTRL) or a.traits.has("crouch"))
	var crawl: bool = low and sprint and not _taking(a) and not a.traits.has("boat") and not a.traits.has("ride")
	if crawl != crawling:
		crawling = crawl
		main.ask("hands_crawl", crawl)
	var aim: bool = not swim and (a.traits.has("brace") or a.traits.has("drawing") or a.traits.has("aim") or a.swing > 0.0)
	a.moving = way.length_squared() > 0.01
	a.running = a.moving and sprint and not low and not aim and not _taking(a) and not a.winded and a.body.water > 5.0 and not a.traits.has("boat")
	stride = minf(stride + dt, 1.0) if a.moving else maxf(0.0, stride - dt * 4.0)
	slope = lerpf(slope, _grade(a, way) if a.moving else 0.0, 1.0 - exp(-12.0 * dt))
	_breath(a, swim, dt)
	if not a.moving and a.speed.length() < 1.0:
		a.speed = Vector2.ZERO
		return
	var pace := (Actor.RUN if a.running else Actor.WALK) * a.body.speed()
	var g: int = main.island.ground(a.position)
	if g in [Island.SHALLOW, Island.RIVER] and a.traits.get("storey", 0) == 0: pace *= 0.6
	for m: Module in main.mod.values(): pace *= m.speed(a)
	if pace <= 0.0:
		a.moving = false
		a.speed = Vector2.ZERO
		return
	if not swim:
		# Short taps are steps, a sustained stride becomes a jog. Holding Shift
		# breaks into a sprint, with more run-out under load or on loose ground.
		if not a.running and not (low or aim or _taking(a)):
			pace *= lerpf(0.91, 1.23, smoothstep(0.18, 0.78, stride))
		pace *= clampf(1.0 - slope * (0.96 if slope > 0.0 else 0.38), 0.35, 1.15)
		if a.winded: pace *= 0.79
	if a.running and not swim and not a.traits.has("ride") and a.wind > 10.0 and a.busy <= 0.0 and a.speed.length() > 50.0 and a.speed.normalized().dot(way) > 0.75:
		if _over(a, way.normalized()) != Vector2.INF:
			main.ask("hands_vault", way.normalized())
			if vaults.has(a.id): return
	if not a.hand_action.is_empty() and a.hand_action.verb != "eat": a.face(a.hand_action.target - a.position)
	elif not aim and not a.traits.has("grip") and a.doing not in ["pass", "throw", "plant", "drop", "lift", "receive"]: a.face(way)
	elif aim and a.swing > 0.0: a.face(a.get_meta("swing_aim", a.ahead()))
	if aim and a.ahead().dot(way) < -0.35: pace *= 0.79
	var want := way.limit_length(1.0) * pace if a.moving else Vector2.ZERO
	var traction := 0.85 if g == Island.SAND or g == Island.SHALLOW else 1.0
	if _taking(a): traction *= 0.72
	var start := a.position
	a.position = _slide(a, _travel(a, want, traction, swim, dt))
	a.goal = a.position
	if a.position.distance_to(start) < a.speed.length() * dt * 0.5: a.speed = (a.position - start) / maxf(dt, 0.001)
