class_name Caves extends Module
## What happens underground: ways in and out, darkness, torches, air, floods, falling roofs. cave.gd knows how the land lies.

const ORES := {"copper_ore": "copper", "iron_ore": "iron", "coal": "coal", "flint": "flint", "salt": "salt", "clay": "clay"}
const DARK := [Color.WHITE, Color(0.030, 0.032, 0.042), Color(0.026, 0.026, 0.034), Color(0.56, 0.62, 0.56)]
const TORCH := 240.0           # seconds a torch burns underground
const EMBER := 300.0
const LINKS := {"mouth": "cave_mouth", "slope": "cave_steps", "shaft": "cave_hole", "gate": "cave_hole"}

var view: CaveView
var fade := Fade.new()
var flood := 0.0               # 0 to 1, how high the water stands in the lowest passages
var told_flood := 0.0
var roped := {}                # ways that have a rope for good
var stale := {}                # used-up air, by square
var fallen := {}               # places where the roof already came down
var due := []                  # roofs about to fall: [where, seconds]
var burnt := {}                # host: seconds a player's torch has burned underground; the same for embers
var ends := {}                 # drawings of ways in and out
var lamps := {}
var going := Vector2.INF       # I am on my way to here
var going_for := 0.0
var look := 0.0
var last := Vector2.INF

func _ready() -> void:
	view = CaveView.new(main)
	main.add_child.call_deferred(view)
	main.add_child.call_deferred(fade)
	for e: Array in [["stalagmite", 2.0, 0.74], ["crystal", 2.0, 0.72], ["glowcap", 1.6, 0.66], ["giantcap", 3.4, 0.80], ["icespike", 2.0, 0.74], ["bones", 2.4, 0.60], ["mouth", 6.6, 0.66],
		["hole", 4.0, 0.50], ["steps", 4.0, 0.50], ["rubble", 2.8, 0.62], ["post", 1.4, 0.68], ["fish", 1.6, 0.52], ["camp", 3.8, 0.62], ["wreck", 9.0, 0.60], ["grave", 2.8, 0.58], ["sitter", 2.0, 0.66],
		["painting", 3.8, 0.66], ["stub", 1.4, 0.60], ["spent", 1.6, 0.60], ["ship", 9.6, 0.76], ["copper", 2.0, 0.66], ["iron", 2.0, 0.66], ["coal", 2.0, 0.66], ["flint", 2.0, 0.66], ["salt", 2.0, 0.66], ["clay", 2.0, 0.66]]:
		Art.SIZE["cave_" + e[0]] = [e[1], e[1], e[2]]      # metres, and where they stand
		Art.SHADOW_WIDER["cave_" + e[0]] = 2.4 if e[0] == "giantcap" else 1.6
	for k: Array in [["copper_ore", "Copper ore", {"weight": 1.2}], ["iron_ore", "Iron ore", {"weight": 1.5}], ["coal", "Coal", {"fuel": 260.0, "weight": 0.6}], ["flint", "Flint", {"weight": 0.4}],
		["salt", "Salt", {"weight": 0.3}], ["clay", "Clay", {"weight": 1.0}], ["crystal", "Crystal", {"weight": 0.5}], ["glowcap", "Glowcap", {"weight": 0.1}], ["cap_flesh", "Cap flesh", {"food": [140.0, 6.0, 10.0, 12.0, 0.0], "weight": 0.4}],
		["cave_fish", "Pale fish", {"food": [180.0, 22.0, 4.0, 12.0, 0.0], "weight": 0.4}], ["ice", "Ice", {"food": [0.0, 0.0, 16.0, 4.0, 0.0], "weight": 0.5}], ["bone", "Bone", {"weight": 0.4}], ["ember", "Carried ember", {"weight": 0.2}]]:
		Items.add(k[0], k[1], k[2])
	Items.recipe("ember", {"stick": 1, "glowcap": 1}, {"at": "campfire", "group": "Tools"})
	Items.RECIPE_NOTE["ember"] = ""
	for k: String in ORES:
		var pic: String = "cave_" + ORES[k]
		if Items.THINGS.get(k, {}).has("biomes"):      # it lies on the island too (world3kinds.gd): there it stays as it is, only below it looks like ours
			var above: Callable = Items.THINGS[k].picture
			Items.THINGS[k].picture = func(t: Thing) -> String:
				if Island.cave == null or not Island.cave.zone(t.position): return above.call(t)
				return pic + str(t.look % 2) if t.left > 0 else "cave_spent"
			continue
		Items.THINGS[k] = {"left": 5, "gives": k, "back": 5000.0, "solid": 18.0, "say": "Mine " + Items.NAMES[k].to_lower() if k.ends_with("_ore") else "Take " + k, "picture": func(t: Thing) -> String: return pic + str(t.look % 2) if t.left > 0 else "cave_spent"}
	for e: Array in [["crystal", 4, "crystal", 9000.0, 14.0, "Break crystal", 3, "cave_spent"], ["glowcap", 3, "glowcap", 700.0, 0.0, "Pick glowcaps", 3, "cave_stub"], ["giantcap", 4, "cap_flesh", 1400.0, 13.0, "Cut cap flesh", 3, "cave_stub"],
		["icespike", 3, "ice", 900.0, 14.0, "Break ice", 2, "cave_stub"], ["bones", 3, "bone", 9000.0, 0.0, "Take bone", 3, "cave_spent"], ["stalagmite", 3, "stone", 9000.0, 15.0, "Break off stone", 3, "cave_spent"]]:
		Items.THINGS[e[0]] = {"left": e[1], "gives": e[2], "back": e[3], "solid": e[4], "say": e[5], "picture": func(t: Thing) -> String: return "cave_%s%d" % [e[0], t.look % e[6]] if t.left > 0 else e[7]}
	Items.THINGS["cave_fish"] = {"left": 3, "gives": "cave_fish", "back": 800.0, "say": "Catch fish", "picture": func(t: Thing) -> String: return "cave_fish%d" % (t.look % 2)}
	Objects.KINDS["rubble"] = {
		"node": func(o: Dictionary) -> Node2D: return picture("cave_rubble%d" % (int(o.id) % 2), 0.7 + 0.1 * float(o.data.get("left", 4))),
		"solid": 34.0, "reach": 62.0, "say": func(_a: Actor, _o: Dictionary) -> String: return "Clear rubble",
		"use": func(a: Actor, o: Dictionary) -> void:
			a.body.effort(2.0)
			main.tell_all("swing", a.id)
			main.mod.sound.everywhere("stone", o.pos)
			o.data["left"] = o.data.get("left", 4) - 1
			main.gained(a, "stone")
			if o.data.left <= 0: main.mod.objects.remove(o.id)
			else: main.mod.objects.changed(o.id)}

## A picture from art/ with its shadow, standing on the ground
static func picture(name: String, size := 1.0) -> Node2D:
	var n := Node2D.new()
	for s: Sprite2D in [Sprite2D.new(), Sprite2D.new()]:
		Art.dress(s, name, n.get_child_count() == 0)
		s.scale *= size
		n.add_child(s)
	return n

func cave() -> Cave: return Island.cave
func below(p: Vector2) -> bool: return Island.cave != null and Island.cave.zone(p)
func level(p: Vector2) -> int: return Island.cave.level(p) if Island.cave else 0

func begin() -> void:
	last = main.me.position
	arrive()

func clear() -> void:
	view.clear()
	for d: Dictionary in [ends, lamps]:
		for n: Variant in d.values(): if is_instance_valid(n): n.queue_free()
		d.clear()
	for d: Dictionary in [roped, stale, fallen, burnt]: d.clear()
	due.clear()
	flood = 0.0
	told_flood = 0.0
	going = Vector2.INF
	fade.dark = 0.0

# ------------------------------------------------------------ what the place is like
## 1 is fresh, below 0.45 a flame dies, below 0.3 people fall ill
func air(p: Vector2) -> float:
	if not below(p): return 1.0
	var c := cave().square(p)
	var l := cave().level(p)
	var bad := smoothstep(620.0, 300.0, p.distance_to(cave().middle(l, c))) if cave().foul(l, c) else 0.0
	return 1.0 - maxf(bad, stale.get(Vector3i(c.x, c.y, l), 0.0))

## Water over the floor after rain, in metres
func water(p: Vector2) -> float:
	if flood <= 0.0 or not below(p): return 0.0
	return maxf(0.0, (flood * 1.1 - cave().lowness(p)) * 2.6)

func lit(a: Actor) -> bool: return (a.hold == "torch" or a.traits.get("offhand") == "torch") and not a.dead and not a.traits.has("unlit")

func speed(a: Actor) -> float:
	var w := water(a.position)
	return 1.0 if w <= 0.05 else 0.6 if w < 0.8 else 0.35

func stamina(a: Actor) -> float: return 1.0 if not below(a.position) else clampf(air(a.position) * 1.6, 0.35, 1.0)
func can_move(a: Actor) -> bool: return a != main.me or going == Vector2.INF

func passable(a: Actor, p: Vector2) -> int:
	if cave() == null or not nearest.get("hole", false): return 0
	var gap := 58.0 if nearest.sort == "mouth" else 34.0
	var at: Vector2 = nearest.at + (Vector2(0, -78) if nearest.sort == "mouth" else Vector2.ZERO)
	return -1 if a == main.me and p.distance_to(at) < gap and p.distance_to(at) < a.position.distance_to(at) else 0
var nearest := {}

# ------------------------------------------------------------ going in, out, up and down
func reach(a: Actor) -> Dictionary:
	if cave() == null: return {}
	if (a.hold == "torch" or a.traits.get("offhand") == "torch") and a.traits.has("unlit") and air(a.position) > 0.5 and _flame_for(a) != "": return {"do": "relight", "say": "Light torch", "near": 5.0}
	for e: Dictionary in cave().ends_near(a.position, 66.0):
		var need := needs_rope(e.way)
		var say: String = {"mouth": ["Enter cave", "Leave cave"], "slope": ["Go down", "Go up"], "shaft": ["Climb down", "Climb up"], "gate": ["Climb down", "Climb up"]}[e.way.sort][0 if e.down else 1]
		if need: say = "Tie rope" if a.bag.get("rope", 0) > 0 else "Needs a rope"
		return {"do": "way", "say": say, "near": e.at.distance_to(a.position), "id": e.way.id, "to": e.to, "rope": need}
	return {}

func needs_rope(w: Dictionary) -> bool: return w.sort in ["shaft", "gate"] and not roped.has(w.id)

func _flame_for(a: Actor) -> String:
	if not main.mod.objects.near(a.position, 90.0, "planted_torch").is_empty(): return "torch"
	for f: Thing in main.fires.values(): if f.fuel > 0.0 and f.position.distance_to(a.position) < 90.0: return "fire"
	for b: Actor in main.players(): if b != a and lit(b) and b.position.distance_to(a.position) < 80.0: return "friend"
	return "ember" if a.bag.get("ember", 0) > 0 else ""

func use(a: Actor, r: Dictionary) -> bool:
	if r.do == "relight":
		if _flame_for(a) == "ember": main.give(a, "ember", -1)
		a.traits.erase("unlit")
		main.mod.sound.everywhere("fire", a.position)
		return true
	if r.do != "way": return false
	if r.rope:
		if a.bag.get("rope", 0) <= 0: return true
		main.give(a, "rope", -1)
		main.tell_all("cave_rope", r.id)
		main.mod.craft.learn(a, "climbing", 2.0)
		return true
	send(a, r.to)
	return true

## Host: moves somebody a long way, behind a dark screen
func send(a: Actor, to: Vector2) -> void: main.tell(a.id, "cave_go", to)

func told(what: String, d: Variant) -> bool:
	match what:
		"cave_go":
			going = d
			going_for = 0.0
		"cave_rope":
			roped[d] = true
			_forget_ends()
		"cave_flood": flood = d
		"cave_crack":
			main.mod.fx.burst("dust", d, Vector2.DOWN, 1.5)
			main.mod.sound.play("rumble", d)
			if main.me.position.distance_to(d) < 700.0: main.mod.fx.shake(0.5)
		"cave_fall":
			main.mod.fx.burst("dust", d, Vector2.UP, 3.0)
			main.mod.sound.play("collapse", d)
			if main.me.position.distance_to(d) < 900.0: main.mod.fx.shake(1.0)
		_: return false
	return true

func _travel(dt: float) -> void:
	if going == Vector2.INF:
		if fade.dark > 0.0: fade.dark = maxf(0.0, fade.dark - dt * 2.5)
		if last != Vector2.INF and main.me.position.distance_to(last) > 4000.0: arrive()      # woke up somewhere else
		last = main.me.position
		return
	going_for += dt
	fade.dark = minf(1.0, going_for * 4.0)
	if fade.dark < 1.0: return
	if main.me.position != going:
		main.me.position = going
		main.me.goal = going
		arrive()
	last = going
	if going_for > 5.0 or (view.ready_at(going) and main.scenery.busy.is_empty() and main.scenery.waiting.size() < 20): going = Vector2.INF

func arrive() -> void:
	main.camera.position = main.me.position + Vector2(0, -20)
	main.camera.reset_smoothing()
	last = main.me.position
	look = 0.0

# ------------------------------------------------------------ every frame
func step(dt: float) -> void:
	_travel(dt)
	if cave() == null: return
	var here: Vector2 = main.me.position
	view.step(here)
	view.set_flood(lerpf(view.flood, flood, minf(1.0, dt * 2.0)))
	look -= dt
	if look <= 0.0:
		look = 0.35
		_draw_ends(here)
		_light_things(here)
	var l := level(here)
	if l == 0: return
	main.tint.color = DARK[l]
	Thing.night = 1.0 if l < 3 else 0.45
	main.scenery.look.set_shader_parameter("night", 1.0)
	var run := cave().flow(here) if cave().wet(here) > 0.0 else Vector2.ZERO
	if run != Vector2.ZERO and not main.me.dead:      # the river pulls
		main.me.position = main.island.slide(here, run * 34.0 * minf(dt, 0.05))
		main.me.goal = main.me.position

func _forget_ends() -> void:
	for n: Node in ends.values(): n.queue_free()
	ends.clear()
	look = 0.0

func _draw_ends(here: Vector2) -> void:
	var want := {}
	nearest = {}
	for e: Dictionary in cave().ends_near(here, 1500.0):
		var k: String = e.way.id + ("a" if e.down else "b")
		want[k] = true
		if e.way.sort == "mouth" and e.down: _tidy(e.at + Vector2(0, -20))
		if nearest.is_empty(): nearest = {"at": e.at, "sort": e.way.sort, "hole": e.down}
		if not ends.has(k):
			ends[k] = _end(e)
			main.entities.add_child(ends[k])
		var day: PointLight2D = ends[k].get_node_or_null("day")
		if day: day.energy = 1.5 * (1.0 - 0.93 * main.dark()) * (1.0 - 0.4 * main.mod.sky.rain)
	for k: String in ends.keys():
		if not want.has(k):
			ends[k].queue_free()
			ends.erase(k)

## Nothing grows in front of a cave
func _tidy(at: Vector2) -> void:
	for id: int in main.island.near(at, 105.0):
		var t: Dictionary = main.island.things[id]
		main.island.cells[main.island.cell_of(t.pos)].erase(id)
		main.island.in_chunk[main.island.chunk_of(t.pos)].erase(id)
		main.island.things.erase(id)
		main.scenery.waiting.erase(id)
		main.faded.erase(id)
		if main.spots.has(id):
			main.spots[id].queue_free()
			main.spots.erase(id)

func _end(e: Dictionary) -> Node2D:
	var n: Node2D
	if e.down:
		n = picture(LINKS[e.way.sort])
		n.position = e.at
		if e.way.sort == "mouth": for s in n.get_children(): s.position.y = -30.0
		else: for s: Sprite2D in n.get_children(): s.z_index = -4 - int(s.get_index() == 0)
	else:      # from below: light and a rope or a heap of rock to climb
		n = picture("cave_rubble0", 0.9)
		n.position = e.at + Vector2(0, -22)
		if e.way.sort == "mouth":
			var day := Art.glow(n, 4.6, Color(0.80, 0.92, 1.0), Vector2(0, 16))
			day.name = "day"
			day.shadow_enabled = true
			day.height = 90.0
	if roped.has(e.way.id):
		var post := picture("cave_post")
		post.position = Vector2(46, 14) if e.down else Vector2(26, 10)
		n.add_child(post)
	n.set_meta("opening", e)
	return n

## Fungus and crystals shine by themselves, torches throw shadows, and glowcaps in a bag give a little light
func _light_things(here: Vector2) -> void:
	var dark := below(here)
	for a: Actor in main.players():
		if a.light:
			a.light.shadow_enabled = dark
			a.light.texture_scale = 3.1 if dark else 1.9
			a.light.height = 60.0 if dark else 34.0
		var n: float = a.traits.get("glow", 0.0)
		if n > 0.0 and dark and not lamps.has(a.id): lamps[a.id] = Art.glow(a, 1.0, Color(0.35, 0.95, 0.80), Vector2(0, -10))
		if lamps.has(a.id) and is_instance_valid(lamps[a.id]):
			lamps[a.id].enabled = dark and n > 0.0
			lamps[a.id].energy = 0.25 + 0.4 * n
			lamps[a.id].texture_scale = 0.9 + 0.7 * n
	for k: int in lamps.keys(): if not is_instance_valid(lamps[k]): lamps.erase(k)
	if not dark: return
	for f: Thing in main.fires.values(): f.light.shadow_enabled = f.position.distance_to(here) < 1500.0
	for id: int in main.spots:
		var t: Thing = main.spots[id]
		if not Cave.GLOWS.has(t.kind): continue
		var s: Sprite2D = t.get_node_or_null("glow")
		if s == null:
			s = Sprite2D.new()
			s.name = "glow"
			s.material = view.shine
			s.light_mask = 0
			s.self_modulate = {"glowcap": Color(0.7, 0.75, 0.75), "giantcap": Color(0.30, 0.42, 0.48), "crystal": Color(0.55, 0.5, 0.62), "icespike": Color(0.14, 0.17, 0.20)}[t.kind]
			t.add_child(s)
		s.texture = t.art.texture.diffuse_texture if t.art.texture is CanvasTexture else t.art.texture
		s.scale = t.art.scale
		s.offset = t.art.offset
		s.visible = t.left > 0

# ------------------------------------------------------------ host
func host_step(dt: float) -> void:
	if cave() == null: return
	var rain: float = main.mod.sky.rain
	flood = clampf(flood + (rain * dt / 150.0 if rain > 0.15 else -dt / 420.0), 0.0, 1.0)
	if absf(flood - told_flood) > 0.02 or (flood == 0.0 and told_flood > 0.0):
		told_flood = flood
		main.tell_all("cave_flood", flood)
	for k: Array in due.duplicate():
		k[1] -= dt
		if k[1] <= 0.0:
			due.erase(k)
			_fall(k[0])

func host_tick() -> void:
	if cave() == null: return
	for k: Vector3i in stale.keys():
		stale[k] -= 0.5 / 300.0
		if stale[k] <= 0.0: stale.erase(k)
	for f: Thing in main.fires.values(): if f.fuel > 0.0: _use_air(f.position, 0.5 / 45.0)
	for a: Actor in main.players():
		if a.dead: continue
		var glow := roundf(clampf(a.bag.get("glowcap", 0) / 6.0, 0.0, 1.0) * 4.0) / 4.0
		if glow != a.traits.get("glow", 0.0):
			if glow > 0.0: a.traits["glow"] = glow
			else: a.traits.erase("glow")
		if not below(a.position):
			if a.traits.has("unlit") and _flame_for(a) != "": a.traits.erase("unlit")
			continue
		_below(a)

func _use_air(p: Vector2, n: float) -> void:
	if not below(p): return
	var c := cave().square(p)
	var l := cave().level(p)
	if l < 3 and cave().exits(l, c) <= 1:
		var k := Vector3i(c.x, c.y, l)
		stale[k] = minf(0.85, stale.get(k, 0.0) + n + 0.5 / 300.0)

func _spend(a: Actor, item: String, most: float) -> bool:      # half a second of burning. True: used up
	var b: Dictionary = burnt.get_or_add(a.id, {})
	b[item] = b.get(item, 0.0) + 0.5
	if b[item] < most: return false
	b[item] = 0.0
	main.give(a, item, -1)
	return true

func _below(a: Actor) -> void:
	var p := a.position
	var fresh := air(p)
	var deep := water(p)
	if lit(a):
		_use_air(p, 0.5 / 100.0)
		if fresh < 0.45 or deep > 1.0:
			a.traits["unlit"] = true
			main.tell(a.id, "note", "The flame dies")
		elif _spend(a, "torch", TORCH):
			if a.bag.get("torch", 0) <= 0:
				if a.hold == "torch": a.hold = ""
				if a.traits.get("offhand") == "torch": a.traits.erase("offhand")
			main.tell(a.id, "note", "Torch burnt out")
	if a.bag.get("ember", 0) > 0: _spend(a, "ember", EMBER)
	if a.bag.get("glowcap", 0) > 0: _spend(a, "glowcap", 90.0)      # they wilt
	if fresh < 0.3:
		main.harm(a, 1.2, true, {"kind": "air", "part": "chest"})
		if randf() < 0.05: main.mod.medical.sicken(a, "cave_lung", 0.3)
	if deep > 1.5: main.harm(a, 2.5, true, {"kind": "drown"})
	if cave().lava(p) > -0.28: main.harm(a, 4.0, true, {"kind": "burn", "part": ["left_leg", "right_leg"].pick_random()})
	var bad := cave().crack(p)
	if bad > 0.2 and a.moving and randf() < (0.055 if a.running else 0.014): loosen(p)

func gathered(a: Actor, _thing: Dictionary) -> void:
	if below(a.position) and cave().crack(a.position) > 0.05 and randf() < 0.35: loosen(a.position)

## The roof comes down in two seconds, once in every cracked place
func loosen(p: Vector2) -> void:
	var k := "%d:%d:%d" % [cave().level(p), roundi(p.x / 500.0), roundi(p.y / 500.0)]
	if fallen.has(k): return
	fallen[k] = true
	due.append([p, 2.2])
	main.tell_all("cave_crack", p)

func _fall(p: Vector2) -> void:
	main.tell_all("cave_fall", p)
	for a: Actor in main.players():
		var d := a.position.distance_to(p)
		if a.dead or d > 105.0: continue
		main.harm(a, lerpf(55.0, 18.0, d / 105.0), true, {"kind": "crush"})
		main.mod.medical.wound(a, "fracture" if d < 45.0 else "bruise", main.mod.medical.PARTS.pick_random(), 0.5)
	for o: Vector2 in [Vector2(0, 0), Vector2(62, 12), Vector2(-60, 16), Vector2(8, 54), Vector2(-6, -52)]:
		var at := p + o
		if cave().room(at) > 4.0 and not main.players().any(func(a: Actor) -> bool: return a.position.distance_to(at) < 40.0): main.mod.objects.add("rubble", at, {"left": 4})

func died(a: Actor) -> void: a.traits.erase("unlit")

# ------------------------------------------------------------ saving and joining
func save_world() -> Variant: return {"flood": flood, "roped": roped.keys(), "stale": stale, "fallen": fallen.keys()}
func load_world(d: Variant) -> void:
	flood = d.flood
	told_flood = flood
	for k: String in d.roped: roped[k] = true
	for k: String in d.get("fallen", []): fallen[k] = true
	stale = d.get("stale", {}).duplicate()
func world_for(_a: Actor) -> Variant: return {"flood": flood, "roped": roped.keys()}
func world_got(d: Variant) -> void: load_world(d)
func save_player(a: Actor) -> Variant: return {"burnt": burnt.get(a.id, {}).duplicate(), "unlit": a.traits.has("unlit")}
func load_player(a: Actor, d: Variant) -> void:
	burnt[a.id] = d.burnt.duplicate()
	if d.unlit: a.traits["unlit"] = true
