class_name Boats extends Module
## Rafts, canoes and sailing boats, and swimming. A boat is an object; whoever sits at the helm (a.traits.boat = [id, 0]) moves it on their own
## computer, the same way they walk, and everybody else sees the boat follow them.

const KIND := {      # places, how fast (units a second), how much of that comes from the wind, kilos it holds, seats: how far along and across
	"raft": {"name": "Raft", "speed": 82.0, "sail": 0.0, "turn": 1.6, "hold": 80.0, "seats": [[-0.7, 0.0], [0.5, -0.5], [0.5, 0.5]]},
	"canoe": {"name": "Canoe", "speed": 165.0, "sail": 0.0, "turn": 3.0, "hold": 40.0, "seats": [[-0.95, 0.0], [0.45, 0.0]]},
	"sailboat": {"name": "Sailing boat", "speed": 62.0, "sail": 265.0, "turn": 1.5, "hold": 260.0, "seats": [[-1.9, 0.0], [-1.0, 0.35], [-0.5, -0.4], [1.4, 0.3], [1.4, -0.3]]},
}
const WATER := [Island.DEEP, Island.SHALLOW, Island.POND, Island.RIVER]

var moving := Vector2.ZERO      # how the boat at my helm goes
var helm := 0.0
var bearing := 0                # the eighth my boat points to. I may face elsewhere, to strike or to drink
var was_boat := 0
var tired := 0.0
var water_wait := 0.0
var count := {}                 # host: how many of a boat somebody had when they began to build one
var was_swimming := false
var diving := false
var under := {}                 # host: continuous time underwater
var searched := {}              # host: when each patch of bottom can be searched again

func _ready() -> void:
	for k: String in KIND:
		Items.add(k, KIND[k].name, {"weight": 60.0, "tags": ["boat"]})
		Items.RECIPE_NOTE[k] = ""
		Objects.KINDS[k] = {"node": _node, "reach": 74.0, "say": _say, "use": _use}
	Items.recipe("raft", {"wood": 8, "fibre": 10}, {"group": "Transport"})
	Items.recipe("canoe", {"wood": 12, "resin": 4}, {"group": "Transport"})
	Items.recipe("sailboat", {"wood": 24, "fibre": 20, "resin": 8, "bamboo": 6}, {"group": "Transport", "at": "shipyard"})

func begin() -> void:
	main.hud.add_screen("cargo", {"title": "Cargo", "build": _cargo, "refresh": _fill})

func clear() -> void:
	was_boat = 0
	moving = Vector2.ZERO
	water_wait = 0.0
	count.clear()
	under.clear()
	searched.clear()
	tired = 0.0
	was_swimming = false
	diving = false

# ------------------------------------------------------------ who is where
func aboard(a: Actor) -> int: return a.traits["boat"][0] if a.traits.has("boat") else 0
func boat_of(a: Actor) -> Dictionary: return main.mod.objects.all.get(aboard(a), {})
func water(p: Vector2) -> bool: return main.island.ground(p) in WATER
func deep(p: Vector2) -> bool: return main.island.ground(p) in [Island.DEEP, Island.POND]
func swims(a: Actor) -> bool: return aboard(a) == 0 and not a.dead and a.traits.get("storey", 0) == 0 and deep(a.position) and main.mod.build.passable(a, a.position) != 1

func crew(id: int) -> Dictionary:      # seat -> actor
	var c := {}
	for a: Actor in main.players(): if aboard(a) == id: c[int(a.traits["boat"][1])] = a
	return c

func seat(kind: String, n: int, turn: int) -> Vector2:
	var s: Array = KIND[kind].seats[n]
	var a := turn * PI / 4.0
	var p := Vector2(s[0], s[1]).rotated(a) * Art.M
	return p if main.island is World3 else p * Vector2(1.0, sin(Figure.ELEV)) + Vector2(0, -3)

func passable(a: Actor, p: Vector2) -> int:
	if aboard(a) != 0: return 1 if water(p) else -1
	if deep(p) and absf(p.x) < main.island.edge and absf(p.y) < main.island.edge: return 1
	return 0

func speed(a: Actor) -> float:
	if aboard(a) != 0: return 0.0      # step() below moves them
	if a.traits.has("drag"): return 0.45
	if not swims(a): return 1.0
	return 0.46 if a.traits.has("dive") else 0.31 if a.winded else 0.40

## How fast wind drives a sail: not against it, best from the side
func pull(way: Vector2, wind: Vector2) -> float:
	if wind.length() < 0.02: return 0.0
	var c := way.normalized().dot(wind.normalized())
	return wind.length() * (lerpf(0.12, 1.0, smoothstep(-0.75, 0.15, c)) - 0.22 * smoothstep(0.5, 1.0, c))

func step(dt: float) -> void:
	var me: Actor = main.me
	if me == null: return
	var swimming := swims(me)
	if swimming != was_swimming:
		main.mod.sound.play("splash", me.position, 0.87 if swimming else 1.15)
		was_swimming = swimming
	var plunge: bool = swimming and main.down(KEY_CTRL) and not me.winded and me.wind > 12.0 and main.can_move(me)
	if plunge != diving:
		diving = plunge
		main.ask("boats_dive", diving)
		main.mod.sound.play("splash", me.position, 0.69 if diving else 1.12)
	var id := aboard(me)
	if id != was_boat:
		was_boat = id
		moving = Vector2.ZERO
		_take_helm(main.mod.objects.all.get(id, {}).get("data", {}).get("turn", me.turn))
		if id == 0 and main.hud.open == "cargo": main.hud.close_screen()
	if id != 0 and main.mod.objects.all.has(id):
		if int(me.traits["boat"][1]) == 0: _steer(me, main.mod.objects.all[id], minf(dt, 0.05))
	elif swimming:
		var cost := 11.0 if me.running else 5.1 if me.moving else 2.2
		if diving: cost += 6.7
		me.wind = maxf(0.0, me.wind - dt * cost)
		if me.wind <= 0.0: me.winded = true
		var drift: Vector2 = main.island.current(me.position) * dt if main.island is World3 else Vector2.ZERO
		# Tuck under the surface to duck the strongest part of the current.
		if diving: drift *= 0.26
		if water(me.position + drift) and main.passable(me, me.position + drift): me.position += drift
		me.goal = me.position
		if me.wind <= 0.0:
			tired -= dt
			if tired <= 0.0:
				tired = 1.0
				main.ask("boats_sink")
	# every boat follows whoever steers it, and every passenger follows the boat
	var at_helm := {}
	for a: Actor in main.players():
		if aboard(a) != 0 and int(a.traits["boat"][1]) == 0: at_helm[aboard(a)] = a
	for a: Actor in main.players():
		var b := boat_of(a)
		if b.is_empty(): continue
		var n: int = a.traits["boat"][1]
		if n == 0:
			var points: int = bearing if a == me else b.data.get("turn", a.turn) if _busy(a) else a.turn
			var at := a.position - seat(b.kind, 0, points)
			if at != b.pos: main.mod.objects.told("obj_move", [b.id, at])
			if b.data.get("turn", -1) != points:
				b.data["turn"] = points
				_turn(b)
		elif not at_helm.has(b.id) or at_helm[b.id] != a:
			a.position = b.pos + seat(b.kind, mini(n, KIND[b.kind].seats.size() - 1), b.data.get("turn", 0))
			a.goal = a.position
	for a: Actor in main.players():
		if a.traits.has("drag") and main.mod.objects.all.has(a.traits["drag"]):
			main.mod.objects.told("obj_move", [a.traits["drag"], a.position - a.ahead() * 58.0])
	water_wait -= dt
	if water_wait <= 0.0:
		water_wait = 0.06
		_waterline()

## Striking, drinking and such turn the body, not the boat
func _busy(a: Actor) -> bool: return a.swing > 0.0 or not a.hand_action.is_empty()

func _take_helm(turn: int) -> void:
	bearing = turn
	helm = turn * PI / 4.0

func _steer(me: Actor, b: Dictionary, dt: float) -> void:
	var k: Dictionary = KIND[b.kind]
	var way := Vector2.ZERO
	if not me.dead and not main.hud.typing():
		way = main.move_axis()
	if want != Vector2.ZERO: way = want
	row(me, b, way, k, dt)
var want := Vector2.ZERO        # for tests: where to steer

func row(me: Actor, b: Dictionary, way: Vector2, k: Dictionary, dt: float) -> void:
	var fast := 0.0
	if way.length() > 0.1:
		helm = rotate_toward(helm, way.angle(), k.turn * dt)
		var ahead := Vector2.from_angle(helm)
		fast = k.speed * (1.0 + 0.45 * (1.0 if main.down(KEY_SHIFT) and k.sail == 0.0 and not me.winded else 0.0))
		if k.sail > 0.0: fast += k.sail * pull(ahead, main.mod.sky.wind)
		if fast > k.speed * 1.2 and k.sail == 0.0: me.wind = maxf(0.0, me.wind - 14.0 * dt)
		fast *= 1.0 - 0.35 * clampf(load_of(b) / k.hold, 0.0, 1.0)
	moving = moving.lerp(Vector2.from_angle(helm) * fast, 1.0 - exp(-(1.1 if fast > 0.0 else 0.6) * dt))
	var go := moving * dt
	if main.island is World3: go += main.island.current(b.pos) * dt
	var bow := moving.normalized() * 30.0
	for step_to: Vector2 in [go, Vector2(go.x, 0), Vector2(0, go.y)]:
		if step_to != Vector2.ZERO and floats(b.pos + step_to + bow) and floats(b.pos + step_to):
			me.position += step_to
			break
		moving *= 0.96
	var turn := posmod(roundi(helm / (PI / 4.0)), 8)
	if turn != bearing:
		me.position += seat(b.kind, 0, turn) - seat(b.kind, 0, bearing)
		bearing = turn
	if me.turn != turn and not _busy(me): me.turn = turn
	me.goal = me.position
	me.moving = false

func floats(p: Vector2) -> bool: return water(p) and main.island.cliff(p) == 0 and not (main.island is World3 and main.island.blocked(p))
func load_of(b: Dictionary) -> float:
	var n := 0.0
	for k: String in b.data.get("cargo", {}): n += b.data.cargo[k] * float(Items.DATA.get(k, {}).get("weight", 0.4))
	return n

# ------------------------------------------------------------ what one sees
func _node(o: Dictionary) -> Node2D:
	var n := Node2D.new()
	for dark: bool in [true, false]:
		var s := Sprite2D.new()
		s.name = "Shadow" if dark else "Art"
		s.hframes = 8
		n.add_child(s)
		var m: Array = Art.SIZE[o.kind]
		s.texture = Art.picture(o.kind + ("_shadow" if dark else ""))
		var px := Vector2(s.texture.get_width() / 8.0, s.texture.get_height())
		s.scale = Vector2(m[0], m[1]) * (2.4 if dark else 1.0) * Art.M / px
		s.offset = Vector2(0, (0.5 - m[2]) * px.y)
		s.z_index = -4
		if dark: Art.as_shadow(s)
		else: s.material = Thing.dressed("still", 0)
		s.frame = o.data.get("turn", 0)
	return n

func _turn(o: Dictionary) -> void:
	if not main.mod.objects.nodes.has(o.id): return
	for s: Sprite2D in main.mod.objects.nodes[o.id].get_children(): s.frame = o.data.turn

## Only the part of a figure below the surface fades into the actual water behind it.
func _waterline() -> void:
	for a: Actor in main.actors.values():
		if not a.figure or a.unseen > 0.0: continue
		var line := Vector3.ZERO
		if not a.dead and a.air < 0.1 and aboard(a) == 0 and not a.traits.has("ride") and not a.traits.has("hid"):
			var g: int = main.island.ground(a.position)
			if g in WATER:
				line.x = 12.0 if g in [Island.DEEP, Island.POND] else 5.0
				if g == Island.SHALLOW and main.island is World3:
					line.x *= smoothstep(0.0, 0.020, main.island.tide + main.island.flood * 0.05 - main.island.height(a.position))
				if not a.person():
					line.y = sin(a.view * 2.0) * 0.58
					if Species.base(a.kind) == "tidejaw":
						line.x = 9.0 * a.scale.y
						line.z = 0.24
					# A swimming bird or hatchling floats close to the surface.
					var height := a.figure.bounds.size.y * a.figure.proportions.y * a.figure.unit
					line.x = minf(line.x, height * Art.M * a.scale.y * cos(Actor.TILT) * 0.4)
		a.look.set_shader_parameter("waterline", line)

# ------------------------------------------------------------ getting in and out (host)
func shore(p: Vector2, far := 110.0) -> Vector2:
	for r in range(16, int(far), 12):
		for k in 16:
			var q := p + Vector2.from_angle(k * TAU / 16.0) * r
			if main.island.walkable(q) and not deep(q): return q
	return Vector2.INF

func sea(p: Vector2, far := 150.0) -> Vector2:
	for r in range(0, int(far), 14):
		for k in 16:
			var q := p + Vector2.from_angle(k * TAU / 16.0) * r
			if water(q) and floats(q): return q
	return Vector2.INF

func _say(a: Actor, o: Dictionary) -> String:
	if aboard(a) != 0: return ""
	if a.traits.get("drag", 0) == o.id: return "Let go"
	var name: String = KIND[o.kind].name.to_lower()
	if not water(o.pos): return "Drag " + name
	return "Board " + name if crew(o.id).size() < KIND[o.kind].seats.size() else ""

func reach(a: Actor) -> Dictionary:
	if aboard(a) == 0 or not main.mod.objects.all.has(aboard(a)): return {}
	if int(a.traits["boat"][1]) != 0 and not crew(aboard(a)).has(0): return {"do": "boats_helm", "say": "Steer", "near": 0.5}
	return {"do": "boats_leave", "say": "Go ashore" if shore(a.position) != Vector2.INF else "Jump in", "near": 0.5}

func _use(a: Actor, o: Dictionary) -> void:
	if _say(a, o) == "": return
	if a.traits.get("drag", 0) == o.id:
		a.traits.erase("drag")
		main.mod.objects.move(o.id, o.pos if sea(o.pos, 60.0) == Vector2.INF else sea(o.pos, 60.0))
		return
	if not water(o.pos):
		var near := sea(o.pos, 90.0)
		if near == Vector2.INF:
			a.traits["drag"] = o.id
			return
		main.mod.objects.move(o.id, near)
	var there := crew(o.id)
	for n in KIND[o.kind].seats.size():
		if there.has(n): continue
		a.traits.erase("drag")
		if n == 0: _to_helm(a, o)
		a.traits["boat"] = [o.id, n]
		main._send_traits()
		return

func _to_helm(a: Actor, o: Dictionary) -> void:
	_put(a, o.pos + seat(o.kind, 0, o.data.get("turn", 0)))
	main.tell_all("boats_turn", [a.id, o.data.get("turn", 0)])

func _put(a: Actor, at: Vector2) -> void:
	a.position = at
	a.goal = at
	main.tell(a.id, "put", at)

func use(a: Actor, r: Dictionary) -> bool:
	if r.do == "boats_helm":
		_to_helm(a, boat_of(a))
		a.traits["boat"] = [aboard(a), 0]
		main._send_traits()
		return true
	if r.do != "boats_leave": return false
	var at := shore(a.position)
	leave(a)
	_put(a, at if at != Vector2.INF else a.position + Vector2(0, 46))
	if at == Vector2.INF: main.mod.sound.everywhere("splash", a.position, 0.85)
	return true

func leave(a: Actor) -> void:
	var b := boat_of(a)
	a.traits.erase("boat")
	if not b.is_empty():
		main._send_traits()      # first, or their own computer still moves the boat along with them
		main.mod.objects.changed(b.id)
		main.mod.objects.move(b.id, b.pos)

func died(a: Actor) -> void:
	if a.kind != "player": return
	leave(a)
	a.traits.erase("drag")
	a.traits.erase("swim")
	a.traits.erase("dive")
	under.erase(a.id)

## Touching down takes two seconds. One find per patch per day, shared by all divers.
func host_step(dt: float) -> void:
	for a: Actor in main.players():
		var swim := swims(a)
		if swim: a.traits.swim = true
		else:
			a.traits.erase("swim")
			a.traits.erase("dive")
			under.erase(a.id)
		if not under.has(a.id): continue
		var before: float = under[a.id]
		under[a.id] = before + dt
		a.traits.dive = clampf(snappedf(under[a.id] / 1.2, 0.1), 0.1, 1.0)
		if before < 2.0 and under[a.id] >= 2.0:
			var patch := Vector2i((a.position / 105.0).floor())
			var day: float = main.days + main.clock
			if searched.get(patch, 0.0) > day: continue
			searched[patch] = day + 1.0
			var find := "clay" if main.island.ground(a.position) == Island.POND else "shell" if hash(patch) % 2 == 0 else "seaweed"
			main.gained(a, find)
			main.tell_stats(a)
			main.mod.sound.everywhere("splash", a.position, 0.78, 0.52)

func host_tick() -> void:
	for patch: Vector2i in searched.keys():
		if searched[patch] <= main.days + main.clock: searched.erase(patch)
	for a: Actor in main.players():
		if a.traits.has("boat") and not main.mod.objects.all.has(aboard(a)): a.traits.erase("boat")
		if a.traits.has("drag") and not main.mod.objects.all.has(a.traits["drag"]): a.traits.erase("drag")
		if swims(a) and main.mod.sky.temperature(a.position) < 7.0: main.harm(a, 0.8, false, {"kind": "cold"})
	if main.mod.sky.storm > 0.7:      # an empty boat is not safe from a storm, but it only drifts
		for k: String in KIND:
			for o: Dictionary in main.mod.objects.of(k):
				if not crew(o.id).is_empty(): continue
				var to: Vector2 = o.pos + main.mod.sky.wind * 9.0
				if floats(to): main.mod.objects.move(o.id, to)

func made(a: Actor, what: String) -> void:
	if not KIND.has(what): return
	if a.bag.get(what, 0) > count.get(a.id, 0): main.give(a, what, -1)
	var at := sea(a.position, 170.0)
	main.mod.objects.add(what, at if at != Vector2.INF else a.position + a.ahead() * 60.0, {"turn": a.turn, "cargo": {}})

func asked(a: Actor, what: String, data: Variant) -> bool:
	match what:
		"boats_dive":
			if data is bool and data and swims(a) and main.mod.medical.awake(a):
				under[a.id] = 0.0
				a.traits.dive = 0.1
			else:
				under.erase(a.id)
				a.traits.erase("dive")
		"make":
			if data is String and KIND.has(data): count[a.id] = a.bag.get(data, 0)
			return false
		"boats_sink": if swims(a): main.harm(a, 7.0, true, {"kind": "drown"})
		"boats_put", "boats_take":
			var b := boat_of(a)
			if b.is_empty() or not data is String: return true
			var cargo: Dictionary = b.data.get_or_add("cargo", {})
			if what == "boats_put":
				var n: int = a.bag.get(data, 0)
				var each := maxf(0.01, float(Items.DATA.get(data, {}).get("weight", 0.4)))
				n = mini(n, floori((KIND[b.kind].hold - load_of(b)) / each))
				if n <= 0: return true
				main.give(a, data, -n)
				if a.hold == data and a.bag.get(data, 0) <= 0: a.hold = ""
				cargo[data] = cargo.get(data, 0) + n
			elif cargo.has(data):
				main.give(a, data, cargo[data])
				cargo.erase(data)
			main.mod.objects.changed(b.id)
			main.tell_stats(a)
		_: return false
	return true

func told(what: String, d: Variant) -> bool:
	if what != "boats_turn": return false
	if main.actors.has(d[0]):
		main.actors[d[0]].turn = d[1]
		if main.actors[d[0]] == main.me: _take_helm(d[1])
	return true

func save_player(a: Actor) -> Variant: return a.traits.get("boat")
func save_world() -> Variant: return searched.duplicate()
func load_world(d: Variant) -> void:
	if d is Dictionary: searched = d.duplicate()
func load_player(a: Actor, d: Variant) -> void:
	if d is Array and not crew(d[0]).has(d[1]): a.traits["boat"] = d

# ------------------------------------------------------------ cargo: R while aboard
func press(code: Key) -> bool:
	if code != KEY_R or aboard(main.me) == 0: return false
	main.hud.toggle_screen("cargo")
	return true

var shown := ""
func _cargo() -> Control:
	shown = "?"
	return UI.column([UI.column([]), UI.bar(0.0, 1.0), UI.column([])])

func _fill(c: Control) -> void:
	var b := boat_of(main.me)
	if b.is_empty(): return
	var cargo: Dictionary = b.data.get("cargo", {})
	var now := str(cargo) + str(main.me.bag)
	if now == shown: return
	shown = now
	c.get_child(1).value = load_of(b) / KIND[b.kind].hold
	c.get_child(1).tooltip_text = "%d of %d kg" % [roundi(load_of(b)), KIND[b.kind].hold]
	for part: Array in [[c.get_child(0), cargo, "boats_take", "On board"], [c.get_child(2), main.me.bag, "boats_put", "Bag"]]:
		for n: Node in part[0].get_children(): n.queue_free()
		part[0].add_child(UI.text(part[3], "heading"))
		var slots := []
		for k: String in part[1]: slots.append(UI.slot(k, part[1][k], func() -> void: main.ask(part[2], k)))
		part[0].add_child(UI.grid(slots, 8) if not slots.is_empty() else UI.text("Empty", "small", UI.QUIET))
