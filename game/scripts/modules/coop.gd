class_name Coop extends Module
## Helping each other: down instead of dead while a friend can come, carrying, sharing, keeping watch, heavy logs for two.

const HELP := 4200.0           # a friend within this can still save you
const DOWN := 90.0             # seconds until it is too late
const NEAR := 80.0
const WATCH := 320.0

var downed := {}               # host: network number -> seconds left
var helped := {}               # host: network number -> how far the revival is, 0 to 1
var friend := 0                # this computer: whose screen is open
var seen := {}                 # what the host said about them: {"id", "body", "hp"}
var sawed := {}                # host: log -> [who, when]
var send := 0.0

func _ready() -> void:
	Items.add("saw", "Two-man saw", {"weight": 1.6, "tags": ["blade"]})
	Items.recipe("saw", {"wood": 2, "stone": 4, "fibre": 4}, {"group": "Tools"})
	Items.RECIPE_NOTE.get_or_add("saw", "")
	Objects.KINDS["big_log"] = {
		"node": _draw_log, "change": func(n: Node2D, o: Dictionary) -> void: n.rotation = o.data.get("turn", 0.0),
		"reach": 54.0, "say": func(_a: Actor, o: Dictionary) -> String: return "Saw log" if o.data.held.is_empty() else "", "use": _saw,
	}

func begin() -> void:
	main.hud.add_screen("friend", {"title": "Friend", "build": func() -> Control: return HealthScreen.new(main, friend), "refresh": func(c: Control) -> void:
		main.ask("coop_look", friend)
		c.refresh()})

func clear() -> void:
	downed.clear()
	helped.clear()
	sawed.clear()
	seen = {}
	friend = 0

# ------------------------------------------------------------ for the other modules
func is_down(a: Actor) -> bool: return a.traits.has("down")

func save_player(a: Actor) -> Variant:
	if not downed.has(a.id): return null
	return [downed[a.id], helped.get(a.id, 0.0)]

func load_player(a: Actor, d: Variant) -> void:
	if not (d is Array and d.size() == 2): return
	downed[a.id] = clampf(d[0], 0.0, DOWN)
	helped[a.id] = clampf(d[1], 0.0, 1.0)
	_signal_help(a)

func _signal_help(a: Actor) -> void:
	a.traits.down = clampf(ceili(downed[a.id]) / DOWN, 1.0 / DOWN, 1.0)
	a.traits.rescue = snappedf(helped.get(a.id, 0.0), 0.01)

## Somebody awake close by, who looks out while this one sleeps
func watcher(a: Actor) -> Actor:
	for b: Actor in main.players():
		if b != a and b.position.distance_to(a.position) < WATCH and main.mod.medical.awake(b): return b
	return null

func can_act(a: Actor) -> bool: return not a.traits.has("down") and not a.traits.has("carrying") and not a.traits.has("hauling")
func can_move(a: Actor) -> bool: return not a.traits.has("down") and not a.traits.has("carried")
func speed(a: Actor) -> float:
	if a.traits.has("carrying"): return 0.55
	if a.traits.has("hauling"):
		var o: Dictionary = main.mod.objects.all.get(a.traits.hauling, {})
		return 0.8 if not o.is_empty() and o.data.held.size() > 1 else 0.4
	return 1.0

# ------------------------------------------------------------ down, not dead (host)
func hurt_player(a: Actor, n: float, how: Dictionary) -> float:
	if downed.has(a.id):
		if how.get("kind", "") == "too late": return n
		downed[a.id] -= n * 2.0      # whatever still hurts you shortens the time
		return 0.0
	if a.hp - n > 0.0: return n
	var could: bool = main.players().any(func(b: Actor) -> bool: return b != a and not downed.has(b.id) and not b.dead and b.position.distance_to(a.position) < HELP)
	if not could: return n
	downed[a.id] = DOWN
	helped[a.id] = 0.0
	a.hp = 1.0
	a.moving = false
	a.running = false
	let_go(a)
	_signal_help(a)
	main.mod.medical.wake(a)
	main.tell_all("hurt", [a.id, a.position, roundi(n)])
	main.tell_all("note", a.title + " is down")
	return 0.0

func up(a: Actor, health := 20.0) -> void:
	let_go(a)
	downed.erase(a.id)
	helped.erase(a.id)
	a.traits.erase("down")
	a.traits.erase("rescue")
	a.hp = maxf(a.hp, health)
	var p: Dictionary = main.mod.medical.of(a)
	p.blood = maxf(p.blood, 55.0)
	p.core = clampf(p.core, 34.5, 39.5)
	p.faint = 0.0
	p.adapt.aftercare = 60.0
	for w: Dictionary in p.wounds: w.bleed *= 0.25
	main.mod.medical._seen(a, p)
	main.tell(a.id, "note", "Back on your feet. Rest to recover your strength.")
	main.tell_stats(a)

func died(a: Actor) -> void:
	if a.kind != "player": return
	downed.erase(a.id)
	helped.erase(a.id)
	a.traits.erase("down")
	a.traits.erase("rescue")
	let_go(a)

# ------------------------------------------------------------ E and X
func reach(a: Actor) -> Dictionary:
	if a.traits.has("carrying") or a.traits.has("hauling"): return {}
	var best := {}
	var near := 60.0
	for b: Actor in main.players():
		var d := b.position.distance_to(a.position)
		if b == a or b.dead or d > near or b.traits.has("carried"): continue
		var say := "Revive" if b.traits.has("down") else "Wake up" if b.traits.has("faint") or b.traits.has("sleep") else ""
		if say == "": continue
		near = d
		var prompt := "%s %s" % [say, b.title]
		if b.traits.has("down"): prompt += "  %d%%   ·   %d s" % [roundi(100.0 * b.traits.get("rescue", 0.0)), roundi(DOWN * b.traits.down)]
		best = {"do": "coop_help", "id": b.id, "say": prompt, "near": minf(d, 5.0)}
	return best

func use(a: Actor, r: Dictionary) -> bool:
	if r.do != "coop_help": return false
	var b: Actor = main.actors.get(r.id)
	if b == null: return true
	main.tell_all("swing", a.id)
	if downed.has(b.id):
		downed[b.id] = maxf(downed[b.id], 8.0)
		helped[b.id] += 0.17 + 0.12 * main.mod.craft.skill(a, "healing")
		if helped[b.id] >= 1.0:
			up(b)
			main.mod.craft.learn(a, "healing", 3.0)
		else: _signal_help(b)
	else:
		var p: Dictionary = main.mod.medical.of(b)
		p.faint = maxf(0.0, p.faint - 5.0)
		main.mod.medical.wake(b)
	return true

func press(code: Key) -> bool:
	if code != KEY_X or main.me.dead: return false
	main.ask("coop_x", main.down(KEY_SHIFT))
	return true

func asked(a: Actor, what: String, d: Variant) -> bool:
	if not what.begins_with("coop_"): return false
	match what:
		"coop_x": if main.mod.medical.awake(a): _x(a, d is bool and d)
		"coop_look":
			var b := _friend(a, d)
			if b: main.tell(a.id, "coop_seen", {"id": b.id, "hp": b.hp, "body": main.mod.medical.of(b)})
		"coop_give":      # [who, item, how many]
			if not (d is Array and d.size() == 3 and d[1] is String and d[2] is int) or d[2] < 1 or not main.can_act(a): return true
			var b := _friend(a, d[0])
			if b == null or a.bag.get(d[1], 0) < d[2] or not Items.NAMES.has(d[1]): return true
			main.give(a, d[1], -d[2])
			if a.bag.get(a.hold, 0) <= 0: a.hold = ""
			main.gained(b, d[1], d[2])
			main.tell_stats(a)
			main.tell_stats(b)
	return true

func _friend(a: Actor, id: Variant) -> Actor:
	var b: Actor = main.actors.get(id) if id is int else null
	return b if b and b != a and b.kind == "player" and b.position.distance_to(a.position) < NEAR + 20.0 else null

func _x(a: Actor, inspect_only := false) -> void:
	if a.traits.has("carrying") or a.traits.has("hauling"):
		let_go(a)
		return
	var mates: Array = main.players().filter(func(b: Actor) -> bool: return b != a and not b.dead and b.position.distance_to(a.position) < NEAR)
	mates.sort_custom(func(m: Actor, n: Actor) -> bool: return m.position.distance_squared_to(a.position) < n.position.distance_squared_to(a.position))
	if inspect_only or a.traits.has("carry"):
		if not mates.is_empty(): main.tell(a.id, "coop_open", mates[0].id)
		return
	for b: Actor in mates:
		if (b.traits.has("down") or b.traits.has("faint")) and not b.traits.has("carried"):
			Medical.show(a, "carrying", b.id)
			a.traits.carry = true
			Medical.show(b, "carried", a.id)
			return
	for o: Dictionary in main.mod.objects.near(a.position, 64.0, "big_log"):
		if o.data.held.size() > 1: continue
		o.data.held.append(a.id)
		Medical.show(a, "hauling", o.id)
		a.traits.carry = true
		main.mod.objects.changed(o.id)
		return
	if not mates.is_empty(): main.tell(a.id, "coop_open", mates[0].id)

## Host: puts down whoever or whatever a carries, and gets a out of somebody's arms
func let_go(a: Actor) -> void:
	if a.traits.has("carrying") or a.traits.has("hauling"): a.traits.erase("carry")
	if a.traits.has("carrying"):
		var b: Actor = main.actors.get(a.traits.carrying)
		if b: b.traits.erase("carried")
	if a.traits.has("carried"):
		var b: Actor = main.actors.get(a.traits.carried)
		if b:
			b.traits.erase("carrying")
			b.traits.erase("carry")
	if a.traits.has("hauling"):
		var o: Dictionary = main.mod.objects.all.get(a.traits.hauling, {})
		if not o.is_empty():
			o.data.held.erase(a.id)
			main.mod.objects.move(o.id, o.pos)
			main.mod.objects.changed(o.id)
	for k: String in ["carrying", "carried", "hauling"]: a.traits.erase(k)

func told(what: String, d: Variant) -> bool:
	match what:
		"coop_seen": seen = d
		"coop_open":
			friend = d
			seen = {}
			main.hud.close_screen()
			main.hud.toggle_screen("friend")
		_: return false
	return true

# ------------------------------------------------------------ every frame
func step(_dt: float) -> void:
	if main.me == null: return
	var by: Actor = main.actors.get(main.me.traits.get("carried", 0))
	if by:
		main.me.position = by.position + Vector2(0, 1)
		main.me.goal = main.me.position
	for who: Actor in main.players():      # a held log follows its bearers; every computer works that out for itself
		if not who.traits.has("hauling"): continue
		var o: Dictionary = main.mod.objects.all.get(who.traits.hauling, {})
		if o.is_empty() or o.data.held.is_empty() or o.data.held[0] != who.id: continue
		var a: Actor = main.actors.get(o.data.held[0])
		var b: Actor = main.actors.get(o.data.held[1]) if o.data.held.size() > 1 else null
		if a == null: continue
		var at: Vector2 = (a.position + b.position) * 0.5 if b else a.position + (o.pos - a.position).limit_length(40.0)
		if at.distance_to(o.pos) > 0.5: main.mod.objects.told("obj_move", [o.id, at])
		var way: Vector2 = b.position - a.position if b else o.pos - a.position
		if way.length() > 6.0: o.data.turn = way.angle()
		if main.mod.objects.nodes.has(o.id): main.mod.objects.nodes[o.id].rotation = o.data.get("turn", 0.0)

func host_step(dt: float) -> void:
	for id: int in downed.keys():
		var a: Actor = main.actors.get(id)
		if a == null:
			downed.erase(id)
			helped.erase(id)
			continue
		# A carrier buys time to reach cover, but cannot stop the clock.
		downed[id] -= dt * (0.6 if a.traits.has("carried") else 1.0)
		a.hp = maxf(1.0, minf(a.hp, 5.0))
		_signal_help(a)
		if downed[id] <= 0.0: main.harm(a, 999.0, false, {"kind": "too late"})
	for a: Actor in main.players():
		if a.traits.has("carrying"):
			var b: Actor = main.actors.get(a.traits.carrying)
			if b == null or b.dead or main.mod.medical.awake(b) or not main.mod.medical.awake(a): let_go(a)
			else:
				b.goal = a.goal + Vector2(0, 1)
				b.position = a.position + Vector2(0, 1)
				b.moving = false
				b.running = false
		elif a.traits.has("carried") and not main.actors.has(a.traits.carried): a.traits.erase("carried")
		if a.traits.has("hauling"):
			var o: Dictionary = main.mod.objects.all.get(a.traits.hauling, {})
			if o.is_empty() or not main.mod.medical.awake(a) or o.pos.distance_to(a.goal) > 120.0: let_go(a)

func host_tick() -> void:
	for o: Dictionary in main.mod.objects.of("big_log"):
		for id: int in o.data.held.duplicate():
			if main.actors.has(id) and main.actors[id].traits.get("hauling", 0) == o.id: continue
			o.data.held.erase(id)
			main.mod.objects.changed(o.id)

# ------------------------------------------------------------ logs
func gathered(a: Actor, t: Dictionary) -> void:      # the last of a tree is its trunk
	if t.kind.begins_with("tree") and t.left <= 0 and a.hold == "axe": main.mod.objects.add("big_log", t.pos + Vector2(16, 22), {"left": 8, "held": [], "turn": 0.2})

## Alone it gives a little wood. Two at once get more, a saw doubles it
func _saw(a: Actor, o: Dictionary) -> void:
	var last: Array = sawed.get(o.id, [0, 0])
	var now := Time.get_ticks_msec()
	var both: bool = last[0] != 0 and last[0] != a.id and now - last[1] < 1500 and main.actors.has(last[0])
	var saw: bool = a.bag.get("saw", 0) > 0 or both and main.actors[last[0]].bag.get("saw", 0) > 0
	a.body.effort(0.6 if both else 1.2)
	main.tell_all("swing", a.id)
	main.mod.sound.everywhere("chop", o.pos)
	sawed[o.id] = [a.id, now]
	main.gained(a, "wood", (2 if both else 1) * (2 if saw else 1))
	o.data.left -= 1
	if o.data.left <= 0: main.mod.objects.remove(o.id)
	else: main.mod.objects.changed(o.id)

static func _draw_log(o: Dictionary) -> Node2D:
	var n := Node2D.new()
	n.rotation = o.data.get("turn", 0.0)
	n.draw.connect(func() -> void:
		n.draw_circle(Vector2(4, 7), 9.0, Color(0.05, 0.06, 0.08, 0.35))
		n.draw_rect(Rect2(-30, -2, 66, 13), Color(0.05, 0.06, 0.08, 0.30))
		for k in 15:      # round, lit from above
			var h := (k - 7) / 7.0
			var light := 0.45 + 0.75 * sqrt(1.0 - h * h) * (0.62 - h * 0.38)
			n.draw_line(Vector2(-33, k - 7), Vector2(33, k - 7), Color(0.40 * light, 0.29 * light, 0.19 * light), 1.3)
		for k in 26:
			var x := -31.0 + (k * 37 % 62)
			var y := -6.0 + (k * 23 % 12)
			n.draw_line(Vector2(x, y), Vector2(x + 5 + k % 6, y), Color(0.17, 0.12, 0.08, 0.7), 1.0)
		n.draw_set_transform(Vector2(33, 0), 0.0, Vector2(0.55, 1.0))
		for r: Array in [[7.5, Color(0.30, 0.22, 0.14)], [6.4, Color(0.80, 0.64, 0.42)], [4.4, Color(0.68, 0.51, 0.32)], [3.6, Color(0.80, 0.64, 0.42)], [1.6, Color(0.62, 0.45, 0.28)]]: n.draw_circle(Vector2.ZERO, r[0], r[1]))
	return n
