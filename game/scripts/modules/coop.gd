class_name Coop extends Module
## Helping each other: down instead of dead while a friend can come, carrying, sharing, keeping watch, heavy logs for two.

const HELP := 4200.0           # a friend within this can still save you
const DOWN := 90.0             # seconds until it is too late
const NEAR := 80.0
const WATCH := 320.0

var downed := {}               # host: network number -> seconds left
var helped := {}               # host: network number -> how far the revival is, 0 to 1
var causes := {}               # the original wound or illness, never an Actor reference
var friend := 0                # this computer: whose screen is open
var seen := {}                 # what the host said about them: {"id", "body", "hp"}
var sawed := {}                # host: log -> [who, when]
var falling := {}              # log -> seconds until touchdown on this screen
var send := 0.0

func _ready() -> void:
	Items.add("saw", "Two-man saw", {"weight": 1.6, "tags": ["blade"]})
	Items.recipe("saw", {"wood": 2, "stone": 4, "fibre": 4}, {"group": "Tools"})
	Items.RECIPE_NOTE.get_or_add("saw", "")
	Objects.KINDS["big_log"] = {
		"node": _draw_log, "change": func(n: Timber, o: Dictionary) -> void: n.sync(o),
		"reach": 84.0, "say": func(a: Actor, o: Dictionary) -> String: return "Saw log" if _can_saw(a, o) else "", "use": _saw,
	}

func begin() -> void:
	main.hud.add_screen("friend", {"title": "Friend", "build": func() -> Control: return HealthScreen.new(main, friend), "refresh": func(c: Control) -> void:
		main.ask("coop_look", friend)
		c.refresh()})

func clear() -> void:
	downed.clear()
	helped.clear()
	causes.clear()
	sawed.clear()
	falling.clear()
	seen = {}
	friend = 0

# ------------------------------------------------------------ for the other modules
func is_down(a: Actor) -> bool: return a.traits.has("down")

func save_player(a: Actor) -> Variant:
	if not downed.has(a.id): return null
	return [maxf(0.0, downed[a.id]), helped.get(a.id, 0.0), causes.get(a.id, "")]

func load_player(a: Actor, d: Variant) -> void:
	if not (d is Array and d.size() >= 2): return
	downed[a.id] = clampf(d[0], 0.0, DOWN)
	helped[a.id] = clampf(d[1], 0.0, 1.0)
	causes[a.id] = d[2] if d.size() > 2 else ""
	a.moving = false
	a.running = false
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
		downed[a.id] = maxf(0.0, downed[a.id] - n * 2.0)
		return 0.0
	if a.hp - n > 0.0: return n
	var could: bool = main.players().any(func(b: Actor) -> bool: return b != a and not downed.has(b.id) and not b.dead and b.position.distance_to(a.position) < HELP)
	if not could: return n
	downed[a.id] = DOWN
	helped[a.id] = 0.0
	causes[a.id] = how.get("kind", "")
	a.hp = 1.0
	a.moving = false
	a.running = false
	let_go(a)
	_signal_help(a)
	main.mod.medical.wake(a)
	main.tell_all("hurt", [a.id, a.position, roundi(n)])
	main.tell_all("note", a.title + " is down")
	return 0.0

func _forget(id: int) -> void:
	downed.erase(id)
	helped.erase(id)
	causes.erase(id)

func _end_rescue(a: Actor) -> void:
	let_go(a)
	_forget(a.id)
	a.traits.erase("down")
	a.traits.erase("rescue")

func up(a: Actor, health := 20.0) -> void:
	_end_rescue(a)
	a.hp = maxf(a.hp, health)
	var p: Dictionary = main.mod.medical.of(a)
	p.blood = maxf(p.blood, 55.0)
	p.core = clampf(p.core, 34.5, 39.5)
	p.faint = 0.0
	p.adapt.aftercare = 60.0
	a.traits.erase("faint")
	for w: Dictionary in p.wounds: w.bleed *= 0.25
	main.mod.medical._seen(a, p)
	main.tell(a.id, "note", "Back on your feet. Rest to recover your strength.")
	main.tell_stats(a)

func died(a: Actor) -> void:
	if a.kind != "player": return
	_end_rescue(a)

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
	if downed.has(b.id):
		if downed[b.id] <= 0.0: return true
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
			_hand_over(a, b, d[1], d[2])
			main.tell_stats(a)
			main.tell_stats(b)
	return true

## What is special about a tool, and how old food is, goes along with it
func _hand_over(a: Actor, b: Actor, item: String, n: int) -> void:
	var craft: Craft = main.mod.craft
	var have: int = b.bag.get(item, 0)
	if Items.one_only(item) and have > 0:
		main.tell(a.id, "note", b.title + " already carries one")
		return
	if Items.one_only(item): n = 1
	var ages: Dictionary = craft.of(b).age
	ages[item] = (ages.get(item, 0.0) * have + craft.of(a).age.get(item, 0.0) * n) / (have + n)
	var info: Dictionary = craft._facts_out(a, item).duplicate(true)
	main.give(a, item, -n)
	if a.bag.get(a.hold, 0) <= 0: a.hold = ""
	if a.traits.get("offhand", "") == item and not a.bag.has(item): a.traits.erase("offhand")
	if Items.one_only(item): craft.of(b).facts.erase(item)
	craft.receive(b, {item: n}, {item: [info]} if not info.is_empty() else {}, true)
	main.mod.food.remember_transfer(b, item)
	for who: Actor in [a, b]: craft.dirty[who.id] = true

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
	for o: Dictionary in main.mod.objects.near(a.position, 90.0, "big_log"):
		if o.data.held.size() > 1 or falling.has(o.id) or a.position.distance_to(log_point(a, o)) > 60.0: continue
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
		"timber":
			falling[d[0]] = d[1]
			if main.mod.objects.nodes.has(d[0]): main.mod.objects.nodes[d[0]].hide()
		"coop_seen": seen = d
		"coop_open":
			friend = d
			seen = {}
			main.hud.close_screen(false)
			main.hud.toggle_screen("friend")
		_: return false
	return true

# ------------------------------------------------------------ every frame
func step(dt: float) -> void:
	if main.me == null: return
	for id: int in falling.keys():
		falling[id] -= dt
		if falling[id] <= 0.0:
			falling.erase(id)
			if main.mod.objects.nodes.has(id): main.mod.objects.nodes[id].show()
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
		var log_: Timber = main.mod.objects.nodes.get(o.id)
		var angle: float = o.data.get("turn", 0.0)
		if log_ and not is_equal_approx(log_.rotation, angle):
			log_.rotation = angle
			log_.queue_redraw()

func host_step(dt: float) -> void:
	for id: int in downed.keys():
		var a: Actor = main.actors.get(id)
		if a == null:
			_forget(id)
			continue
		# A carrier buys time to reach cover, but cannot stop the clock.
		downed[id] -= dt * (0.6 if a.traits.has("carried") else 1.0)
		a.hp = maxf(1.0, minf(a.hp, 5.0))
		if downed[id] <= 0.0:
			# Expiry is a state transition, independent of all damage modifiers.
			main.kill_player(a, {"kind": "too late", "cause": causes.get(id, "")})
		else: _signal_help(a)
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
	# Craft may already have broken the axe on this blow.
	if t.kind != "tree" or t.left > 0 or a.hand_action.get("tool", a.hold) != "axe": return
	var way := Thing.Harvest.direction(t.pos - a.position)
	# Save the log immediately. Only the short fall is local, so joining or
	# loading a save mid-fall gives a settled log instead of losing the trunk.
	var id: int = main.mod.objects.add("big_log", t.pos + way * 33.0, {"left": 8, "held": [], "turn": way.angle()})
	main.tell_all("timber", [id, Thing.Harvest.fall_time(t.get("solid", 0.0) > 20.0)])

static func log_point(a: Actor, o: Dictionary) -> Vector2:
	return on_log(a.position, o)

static func on_log(p: Vector2, o: Dictionary) -> Vector2:
	var end := Vector2.from_angle(o.data.get("turn", 0.0)) * 30.0
	return Geometry2D.get_closest_point_to_segment(p, o.pos - end, o.pos + end)

func _can_saw(a: Actor, o: Dictionary) -> bool:
	return not falling.has(o.id) and o.data.held.is_empty() and a.position.distance_to(log_point(a, o)) <= 54.0

## Alone it gives a little wood. Two at once get more, a saw doubles it
func _saw(a: Actor, o: Dictionary) -> void:
	if not _can_saw(a, o): return
	var last: Array = sawed.get(o.id, [0, 0])
	var now := Time.get_ticks_msec()
	var both: bool = last[0] != 0 and last[0] != a.id and now - last[1] < 1500 and main.actors.has(last[0])
	var saw: bool = a.bag.get("saw", 0) > 0 or both and main.actors[last[0]].bag.get("saw", 0) > 0
	a.body.effort(0.6 if both else 1.2)
	var cut := log_point(a, o)
	main.mod.sound.everywhere("chop", cut)
	main.mod.fx.everywhere("burst", "chips", cut + Vector2.UP * 5.0, Vector2.UP, 0.6)
	sawed[o.id] = [a.id, now]
	main.gained(a, "wood", (2 if both else 1) * (2 if saw else 1))
	o.data.kerf = (cut - o.pos).dot(Vector2.from_angle(o.data.get("turn", 0.0)))
	o.data.left -= 1
	if o.data.left <= 0:
		sawed.erase(o.id)
		main.mod.objects.remove(o.id)
	else: main.mod.objects.changed(o.id)

func _draw_log(o: Dictionary) -> Node2D:
	var n := Timber.new()
	n.visible = not falling.has(o.id)
	n.sync(o)
	return n

## The shadow stays on the ground as one end or both are lifted.
class Timber extends Node2D:
	var height := Vector2.ZERO
	var velocity := Vector2.ZERO
	var held := 0
	var stock := 0
	var kerf := INF

	func _ready() -> void: set_process(held > 0)

	func sync(o: Dictionary) -> void:
		rotation = o.data.get("turn", 0.0)
		held = o.data.held.size()
		kerf = o.data.get("kerf", INF)
		if stock > o.data.left: velocity[0 if kerf < 0.0 else 1] = 27.0
		stock = o.data.left
		set_process(true)
		queue_redraw()

	func _process(dt: float) -> void:
		for i in 2:
			if i < held:
				height[i] = lerpf(height[i], 17.0, 1.0 - exp(-13.0 * dt))
				if height[i] > 16.96: height[i] = 17.0
				velocity[i] = 0.0
			elif height[i] > 0.0 or velocity[i] > 0.0:
				height[i] += (velocity[i] - 0.5 * 255.0 * dt) * dt
				velocity[i] -= 255.0 * dt
				if height[i] <= 0.0:
					height[i] = 0.0
					velocity[i] = -0.22 * velocity[i] if velocity[i] < -32.0 and dt < 0.15 else 0.0
		queue_redraw()
		if velocity == Vector2.ZERO and height == Vector2(17.0 if held > 0 else 0.0, 17.0 if held > 1 else 0.0): set_process(false)

	func _draw() -> void:
		var up := Vector2.UP.rotated(-rotation)
		draw_set_transform(-up * 5.0)
		for edge in 4:
			draw_line(Vector2(-31 - edge, 0), Vector2(31 + edge, 0), Color(0.05, 0.06, 0.08, 0.09 - (height.x + height.y) * 0.0014), 10.0 + edge * 2.0, true)
		var start := Vector2(-33, 0) + up * height.x
		var end := Vector2(33, 0) + up * height.y
		var angle := (end - start).angle()
		draw_set_transform((start + end) * 0.5, angle, Vector2(start.distance_to(end) / 66.0, 1.0))
		for k in 15:      # round, lit from above
			var h := (k - 7) / 7.0
			var light := 0.45 + 0.75 * sqrt(1.0 - h * h) * (0.62 - h * 0.38)
			draw_line(Vector2(-33, k - 7), Vector2(33, k - 7), Color(0.40 * light, 0.29 * light, 0.19 * light), 1.3)
		for k in 26:
			var x := -31.0 + (k * 37 % 62)
			var y := -6.0 + (k * 23 % 12)
			draw_line(Vector2(x, y), Vector2(minf(x + 5 + k % 6, 33), y), Color(0.17, 0.12, 0.08, 0.7), 1.0)
		if is_finite(kerf):
			var notch := Vector2(kerf, -7)
			draw_line(notch, notch + Vector2.DOWN * (12.0 - stock), Color("38261b"), 2.2, true)
			draw_line(notch + Vector2.RIGHT, notch + Vector2(1, 10.0 - stock), Color("dcb57b"), 0.8, true)
		draw_set_transform(end, angle, Vector2(0.55, 1.0))
		for r: Array in [[7.5, Color(0.30, 0.22, 0.14)], [6.4, Color(0.80, 0.64, 0.42)], [4.4, Color(0.68, 0.51, 0.32)], [3.6, Color(0.80, 0.64, 0.42)], [1.6, Color(0.62, 0.45, 0.28)]]: draw_circle(Vector2.ZERO, r[0], r[1])
