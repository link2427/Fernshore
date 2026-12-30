extends "res://tests/bot.gd"
# parts: kinds, senses, creep, inside, giants, nest, herds, pack, warn, wounds, shooting, bodies, named, traps, thieves, water, tracks, tame, life, king, keep1>keep2, see1+see2, many
## How the animals behave. --bot=beasts:gallery (in a window) puts all of them in a row for a picture.

var spot := Vector2.ZERO
var start_day := 5

## An island without animals, by day, on open ground, with a player who cannot be starved
func open(n := 4242) -> void:
	main.host_game("Hosty", n)
	main.days = start_day
	main.clock = 0.45
	main.mod.food.past = main.mod.build.now()      # those days did not go by for the food
	empty()
	main.animals.refill = 99999.0
	main.mod.hunt.king = {"at": Vector2(9e6, 9e6), "to": Vector2(9e6, 9e6), "hp": 900.0, "name": "Nobody", "roar": 99999.0, "mind": {}, "dead": 0.0}
	main.mod.sky.force({"rain": 0.0, "snow": 0.0, "storm": 0.0})      # it would muffle steps and wash away tracks
	spot = clearing()
	await stand(spot)

func empty() -> void:
	for a: Actor in main.actors.values():
		if a.kind != "player": main.drop_actor(a.id)
	main.animals.stored.clear()

func clearing() -> Vector2:
	var best := Vector2.ZERO
	var most := INF
	for i in 700:
		var p: Vector2 = main.island.land_near(main.animals.rng, main.island.start.lerp(main.island.heart(), 0.2), 100.0, 5000.0)
		if p == Vector2.INF or main.island.ground(p) != Island.GRASS or main.island.can_drink(p): continue
		var n := 0.0
		for k in 8:
			for far: float in [200.0, 420.0]:
				var g: int = main.island.ground(p + Vector2.from_angle(k * TAU / 8.0) * far)
				if g not in [Island.GRASS, Island.FOREST]: n += 60.0
			for near: float in [30.0, 60.0, 100.0, 150.0]:      # no ledge to stumble over
				if not main.island.walkable(p + Vector2.from_angle(k * TAU / 8.0) * near): n += 60.0
		n += main.island.near(p, 300.0).size()
		for id: int in main.island.near(p, 230.0):
			if main.island.things[id].kind in ["rock", "tree"]: n += 40.0      # these stop a stone, and a trunk stops a lunge
		if n < most:
			most = n
			best = p
	return best

## Not even a stump is left in the way
func bare(far: float) -> void:
	for id: int in main.island.near(spot, far):
		main.island.things[id].left = 0
		main.island.things[id].solid = 0.0

func put(kind: String, at: Vector2, age := 5.0) -> Actor:
	var a: Actor = main.animals.make(kind, spot + at, age)
	a.mind.bold = 0.0
	a.mind.male = false
	main.animals._count_all()
	return a

func watch(test: Callable, limit := 10.0) -> bool:
	return await until(test, limit)

func done() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

func kinds() -> void:
	await open()
	check("all kinds are registered", Species.ids.all(func(k: String) -> bool: return Actor.FULL.has(k) and Actor.PICTURE.has(k) and Gait.knows(Species.of(k).rig)))
	check("every original slot has a model", Species.ORDER.all(func(k: String) -> bool: return DinoMesh.model(k).shape.get_surface_count() > 0))
	check("everything they give is an item", Species.ids.all(func(k: String) -> bool: return Species.ALL[k].loot.keys().all(func(i: String) -> bool: return Items.NAMES.has(i))))
	var i := 0
	for k: String in Species.ORDER:
		put(k, Vector2.from_angle(i * TAU / 14.0) * 380.0)
		i += 1
	main.me.hp = 100.0
	for t in 40:
		main.me.hp = 100.0
		main.me.dead = false
		await wait(0.1)
	check("fourteen live side by side", main.actors.values().filter(func(a: Actor) -> bool: return a.kind != "player").size() >= 13)
	main.mod.rules.choose("peaceful")
	empty()
	main.mod.medical.people.clear()      # without the wounds from before
	put("duskrunner", Vector2(90, 0))
	put("mirehorn", Vector2(-120, 0))
	main.me.hp = 100.0
	main.clock = 0.98
	await wait(5.0)
	check("peaceful means peaceful", main.me.hp >= 99.0, main.me.hp)
	await done()

## Creeping up: slow and low with the wind in your face gets you there, anything else does not
func _key(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _approach(low: bool, wind: Vector2) -> float:
	empty()
	await wait(0.1)
	main.animals._count_all()
	main.mod.sky.wind = wind
	main.me.position = spot + Vector2(-300, 0)
	main.me.goal = main.me.position
	main.ask("hunt_crouch", low)
	var a := put("fernback", Vector2(0, 0))
	a.mind.full = 20.0
	a.mind.known = {}
	var gap := INF
	for i in 600:
		main.mod.sky.wind = wind
		a.turn = 0
		if a.mind.do == "flee" or a.mind.panic > 0.0: break
		var d: float = main.me.position.distance_to(a.position)
		gap = minf(gap, d)
		if d < 34.0: break
		_key(KEY_D, not (low and a.mind.wary > 0.35))      # freeze when it looks up
		main.me.position.y = lerpf(main.me.position.y, a.position.y, 0.2)
		main.me.goal = main.me.position
		await wait(0.05)
	_key(KEY_D, false)
	main.ask("hunt_crouch", false)
	print("[creep] low ", low, " wind ", wind, " closest ", roundi(gap), " wary ", snappedf(a.mind.wary, 0.01), " do ", a.mind.do)
	return gap

func creep() -> void:
	await open()
	bare(400.0)
	var good := await _approach(true, Vector2(-0.7, 0))
	var upright := await _approach(false, Vector2(-0.7, 0))
	var upwind := await _approach(true, Vector2(0.9, 0))
	check("creeping against the wind gets close", good < 45.0, good)
	check("walking up does not", upright > good + 30.0, upright)
	check("nor with the wind behind you", upwind > good + 30.0, upwind)
	empty()
	var a := put("fernback", Vector2(90, 0))
	a.mind.wait = 99.0
	main.mod.sky.wind = Vector2.ZERO
	main.me.position = spot
	main.me.moving = false
	main.me.traits["crouch"] = true
	a.turn = 4
	var open_: float = main.animals.notices(a, main.me)
	var bush: Dictionary = main.island.things[main.island.near(spot, 700.0)[0]]
	bush.kind = "bush"
	bush.left = 3
	check("bushes hide", not main.animals.covered(main.me))
	main.me.position = bush.pos + Vector2(10, 0)
	check("next to one you are covered", main.animals.covered(main.me), open_)
	main.me.traits.erase("crouch")
	await done()

## What a point reaches depends on where it goes in and how deep
func inside() -> void:
	await open()
	var Anatomy := preload("res://scripts/anatomy.gd")
	var a := put("fernback", Vector2(60, 0))
	var king := put("old_king", Vector2(-400, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var many := func(b: Actor, part: String, along: float, deep: float) -> Dictionary:
		var n := {}
		for i in 400:
			var w: String = Anatomy.reach(b, part, along, deep, rng).what
			n[w] = n.get(w, 0) + 1
		return n
	var chest: Dictionary = many.call(a, "body", 0.3, 25.0)
	var belly: Dictionary = many.call(a, "body", -0.4, 25.0)
	var scratch: Dictionary = many.call(a, "body", 0.3, 1.0)
	var tough: Dictionary = many.call(king, "body", 0.3, 14.0)
	check("the chest holds heart and lungs", chest.get("heart", 0) > 40 and chest.get("lung", 0) > 120, chest)
	check("the belly holds guts, not a heart", belly.get("gut", 0) > 200 and not belly.has("heart"), belly)
	check("a shallow cut reaches nothing", not scratch.has("heart") and not scratch.has("lung"), scratch)
	check("a giant's heart lies deep", not tough.has("heart"), tough)
	var animals: Animals = main.animals
	var fall := func(what: String) -> float:
		var b := put("bellower", Vector2(0, 300))
		b.mind.inside = {what: 0.8, "at": Vector2.ZERO}
		var t := 0.0
		while not b.dead and t < 400.0:
			animals._live(b, 0.5)
			t += 0.5
		if not b.dead: main.drop_actor(b.id)
		return t
	var heart: float = fall.call("heart")
	var vessel: float = fall.call("vessel")
	var gut: float = fall.call("gut")
	check("heart fast, artery soon, gut slowly", heart < 20.0 and vessel > heart * 2.0 and vessel < 120.0 and gut > vessel * 2.0, [heart, vessel, gut])
	var c := put("bellower", Vector2(0, 300))
	c.mind.inside = {"lung": 0.8, "at": Vector2.ZERO}
	animals._live(c, 0.5)
	check("no breath with a pierced lung", c.mind.wind < 40.0 and c.traits.has("froth"), c.mind.wind)
	c.mind.inside = {"vessel": 0.3, "at": Vector2.ZERO}
	c.mind.full = 90.0
	for i in 300: animals._live(c, 0.5)
	check("a small one closes", not c.mind.inside.has("vessel") and not c.dead, c.mind.inside)
	await done()

## Seconds of fighting until it falls: so many people with spears, one of them always at its back when there are more
func _slay(kind: String, people: int, cunning: String) -> Array:
	var animals: Animals = main.animals
	var total := 0.0
	var hits := 0
	for round in 6:
		var b := put(kind, Vector2(0, 300))
		b.mind.wait = 1e9
		b.mind.full = 90.0
		b.mind.prey = main.me.id if people == 1 else 999
		b.mind.do = "graze" if cunning == "sneak" else "fight"
		main.me.position = b.position + (b.ahead() if people == 1 else -b.ahead()) * 40.0
		main.me.traits.erase("crouch")
		if cunning == "sneak": main.me.traits["crouch"] = true
		if cunning == "pit":
			main.mod.build.held[b.id] = [b.position, INF]
			animals.hurt(b, main.mod.build.fall_of(b, 34.0), null, {"kind": "trap", "part": "body"})
		var t := 0.0
		while not b.dead and t < 1200.0:
			for i in people:
				if b.dead: break
				b.mind.do = "fight" if t > 0.0 else b.mind.do
				animals.hurt(b, 21.0, main.me, {"part": "body", "kind": "pierce", "weapon": "spear", "way": Vector2.RIGHT})
				hits += 1
			b.mind.panic = 0.0
			animals._live(b, 0.72)
			t += 0.72
		main.mod.build.held.erase(b.id)
		main.me.traits.erase("crouch")
		total += t
		main.drop_actor(b.id)
	return [roundi(total / 6.0), roundi(hits / 6.0)]

func giants() -> void:
	await open()
	main.mod.rules.choose("peaceful")
	var r := {}
	for kind: String in ["fernback", "bellower", "mirehorn", "thornwall", "longshade", "old_king"]:
		r[kind] = [_slay(kind, 1, ""), _slay(kind, 3, ""), _slay(kind, 1, "pit")]
		print("[giants] ", kind, "  alone ", r[kind][0], "  three ", r[kind][1], "  in a pit ", r[kind][2], "   seconds, stabs")
	check("small game falls quickly", r.fernback[0][0] < 6, r.fernback)
	check("a giant alone is long work", r.old_king[0][0] > 60 and r.longshade[0][0] > 40, [r.old_king, r.longshade])
	check("but not without end", r.old_king[0][0] < 400 and r.longshade[0][0] < 400)
	check("three together are far quicker", r.old_king[1][0] * 2.2 < r.old_king[0][0] and r.longshade[1][0] * 2.2 < r.longshade[0][0])
	check("a pit helps", r.old_king[2][0] < r.old_king[0][0] * 0.8, r.old_king)
	await done()

## Nests lie on dry ground
func nest() -> void:
	await open()
	var hunt: Module = main.mod.hunt
	var wet := 0
	var found := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 1500:
		var p: Vector2 = main.island.start + Vector2(rng.randf_range(-9000, 9000), rng.randf_range(-9000, 9000))
		if not main.island.walkable(p): continue
		var a := put("tidejaw" if i % 3 == 0 else "fernback", p - spot)
		a.position = p
		var at: Vector2 = hunt._nest_spot(a)
		main.drop_actor(a.id)
		if at == Vector2.INF: continue
		found += 1
		main.island.flood = 1.0
		if main.island.ground(at) not in [Island.GRASS, Island.FOREST, Island.SAND]: wet += 1
		main.island.flood = 0.0
	check("nests stay dry, even in a flood", wet == 0 and found > 100, [wet, found])
	for i in 400:
		var p: Vector2 = main.island.start + Vector2(rng.randf_range(-9000, 9000), rng.randf_range(-9000, 9000))
		if main.island.ground(p) != Island.SHALLOW: continue
		var id: int = main.mod.objects.add("nest", p, {"kind": "fernback", "eggs": 2, "left": 900.0})
		hunt._nests(0.1)
		check("the water takes one that is in it", not main.mod.objects.all.values().any(func(o: Dictionary) -> bool: return o.kind == "nest" and o.pos == p), id)
		break
	await done()

func senses() -> void:
	await open()
	var animals: Animals = main.animals
	var a := put("fernback", Vector2(180, 0))
	a.mind.wait = 99.0
	a.turn = 4
	main.mod.sky.wind = Vector2.ZERO
	main.me.moving = true
	var plain: float = animals.notices(a, main.me)
	main.me.traits["crouch"] = true
	var low: float = animals.notices(a, main.me)
	check("crouching hides", plain > 0.2 and low < plain * 0.5, [plain, low])
	a.turn = 0
	main.me.traits.erase("crouch")
	main.me.moving = false
	var behind: float = animals.notices(a, main.me)
	check("not seen from behind", behind < 0.1, behind)
	main.mod.sky.wind = Vector2(1, 0)
	var smelled: float = animals.notices(a, main.me)
	check("the wind carries your smell", smelled > behind + 0.2, smelled)
	main.me.traits["mud"] = true
	check("mud covers it", animals.notices(a, main.me) < 0.05)
	main.me.traits.erase("mud")
	main.mod.sky.wind = Vector2.ZERO
	var g := put("gloomfang", Vector2(0, 220))
	g.mind.wait = 99.0
	main.me.moving = false
	main.me.running = false
	var quiet: float = animals.notices(g, main.me)
	main.me.moving = true
	main.me.running = true
	check("the blind one hears you run, not stand", quiet <= 0.0 and animals.notices(g, main.me) > 0.4, animals.notices(g, main.me))
	a.mind.eyes = 2      # left eye gone
	a.turn = 0
	main.me.moving = true
	main.me.running = false
	main.me.position = a.position + Vector2(90, -110)
	var blind: float = animals.notices(a, main.me)
	main.me.position = a.position + Vector2(90, 110)
	check("a lost eye is a blind side", animals.notices(a, main.me) > blind + 0.1, [blind, animals.notices(a, main.me)])
	check("danger is felt", main.mod.hunt.danger_near(g.position + Vector2(50, 0)) > 0.6 and main.mod.hunt.danger_near(g.position + Vector2(5000, 0)) == 0.0)
	await done()

func herds() -> void:
	await open()
	var all := []
	for i in 5:
		var a := put("fernback", Vector2(330 + i * 35, (i % 3) * 40 - 40))
		a.mind.herd = 77
		all.append(a)
	var far: Array = all.map(func(a: Actor) -> float: return a.position.distance_to(spot))
	await wait(1.0)
	check("one keeps watch", all.filter(func(a: Actor) -> bool: return main.animals._sentry(a)).size() == 1)
	main.me.running = true
	main.me.moving = true
	await stand(all[0].position - Vector2(70, 0))
	check("the whole herd runs", await watch(func() -> bool: return all.all(func(a: Actor) -> bool: return a.mind.panic > 0.0), 4.0))
	await wait(2.5)
	check("away from me", range(5).filter(func(i: int) -> bool: return all[i].position.distance_to(main.me.position) > 200.0).size() >= 4)
	empty()
	main.mod.sky.season = Weather.SPRING
	await stand(spot + Vector2(0, -900))
	var b := put("fernback", Vector2(0, 0))
	var c := put("fernback", Vector2(90, 0))
	for x: Actor in [b, c]:
		x.mind.male = true
		x.mind.herd = 5
	main.animals._duel(b, c)
	await wait(1.0)
	check("bulls fight in spring", b.mind.do == "fight" and c.mind.do == "fight")
	check("and one gives up", await watch(func() -> bool: return b.mind.do == "flee" or c.mind.do == "flee", 14.0))
	empty()
	var bell := put("bellower", Vector2(300, 0))
	var asleep := put("thornwall", Vector2(900, 300))
	asleep.mind.do = "sleep"
	asleep.mind.sleepy = 99.0
	main.animals._count_all()
	main.animals._alarm(bell, main.me)
	check("the alarm wakes everything", asleep.mind.do != "sleep")
	await done()

func pack() -> void:
	await open()
	main.clock = 0.98
	main.me.hp = 100.0
	var all := []
	for i in 3:
		var a := put("duskrunner", Vector2(-200, i * 50 - 50))
		a.mind.herd = 9
		a.turn = 0
		all.append(a)
	var ring := [false]
	var hurt_me := await watch(func() -> bool:
		var way: Array = all.map(func(a: Actor) -> float: return (a.position - main.me.position).angle())
		if absf(angle_difference(way[0], way[1])) > 1.2 and absf(angle_difference(way[1], way[2])) > 1.2: ring[0] = true
		return main.me.hp < 70.0, 22.0)
	check("the pack comes", hurt_me, [main.me.hp, all.map(func(a: Actor) -> Array: return [a.mind.do, roundi(a.position.distance_to(main.me.position)), a.mind.prey, snappedf(a.mind.tired, 0.1), snappedf(a.mind.full, 1.0), snappedf(main.animals.notices(a, main.me), 0.01)])])
	check("from several sides", ring[0])
	# a fire holds them off, less and less as it dies
	main.me.hp = 100.0
	await stand(spot)
	main._set_fire(900, spot + Vector2(20, 0), 300.0)
	main.animals._count_all()
	for a: Actor in all: a.position = spot + Vector2.from_angle(a.id) * 260.0
	await wait(3.0)
	main.mod.medical.people.clear()      # what they did before no longer bleeds
	main.me.hp = 100.0
	var close := INF
	for i in 40:
		for a: Actor in all: close = minf(close, a.position.distance_to(spot + Vector2(20, 0)))
		await wait(0.1)
	check("fire keeps them out", close > 105.0 and main.me.hp > 95.0, close)
	main.fires[900].fuel = 12.0
	await wait(3.0)
	var near_by := INF
	for i in 30:
		for a: Actor in all: near_by = minf(near_by, a.position.distance_to(spot + Vector2(20, 0)))
		await wait(0.1)
	check("a dying one lets them closer", near_by < close, near_by)
	await done()

func warn() -> void:
	await open()
	bare(420.0)
	var a := put("mirehorn", Vector2(-108, 0))
	a.turn = 0
	a.mind.rest = 100.0      # wide awake
	check("it warns first", await watch(func() -> bool: return a.mind.do == "threat" or a.traits.get("pose", 0) == 2, 4.0))
	check("then charges", await watch(func() -> bool: return a.mind.do == "charge", 9.0), [a.mind.do, a.mind.mad, a.mind.tired, a.position.distance_to(main.me.position)])
	main.me.bag["spear"] = 1
	main.me.hold = "spear"
	a.mind.do = "idle"
	a.mind.mad = 20.0
	a.mind.bluffed = true
	a.mind.tired = 0.0
	a.position = spot + Vector2(-200, 0)
	await stand(spot)
	main.me.hp = 100.0
	main.ask("hunt_brace", [true, PI])
	var hp := a.hp
	check("a braced spear stops it", await watch(func() -> bool: return a.hp < hp - 40.0, 8.0), [a.hp, a.mind.do, a.mind.mad, a.position - main.me.position, main.me.traits.get("brace"), main.me.hp])
	check("and I am whole", main.me.hp > 90.0, main.me.hp)
	main.ask("hunt_brace", [false, 0.0])
	# rolling aside
	main.ask("hunt_dodge")
	var h: float = main.me.hp
	main.animals._land(a, main.me, true)
	check("a roll gets me out of the way", main.me.hp == h)
	await wait(0.6)
	a.position = main.me.position + Vector2(-40, 0)
	main.animals._land(a, main.me, true)
	check("standing still does not", main.me.hp < h, main.me.hp)
	await done()

func wounds() -> void:
	await open()
	var animals: Animals = main.animals
	var a := put("bellower", Vector2(60, 0))
	a.mind.wait = 99.0
	a.turn = 0
	var span: float = Species.of(a.kind).length_m * Art.M * a.traits.get("size", 1.0)
	var parts := [animals.part_at(a, Vector2.RIGHT * span * 0.30), animals.part_at(a, Vector2.LEFT * span * 0.33), animals.part_at(a, Vector2(2, 0))]
	check("parts", parts[0] in ["head", "eye"] and parts[1] == "tail" and parts[2] == "body", parts)
	animals.hurt(a, 25.0, main.me, {"part": "leg"})
	check("a hit leg limps", a.traits.get("limp", 0.0) > 0.1 and a.mind.blood > 0.05, a.traits)
	animals.hurt(a, 15.0, main.me, {"part": "eye"})
	check("a hit eye is gone", a.traits.get("eyes", 3) in [1, 2])
	var t := put("thornwall", Vector2(0, 100))
	t.mind.wait = 99.0
	animals.hurt(t, 20.0, main.me, {"part": "body"})
	check("armour holds", t.hp > 210.0, t.hp)
	var hp := a.hp
	a.mind.wait = 0.0
	await wait(3.0)
	check("it bleeds", a.hp < hp, a.hp)
	# a blow with a tool lands on the part aimed at
	empty()
	var f := put("fernback", Vector2(40, 0))
	f.turn = 4
	f.mind.stuck = 9.0
	main.me.bag["spear"] = 1
	main.me.hold = "spear"
	await stand(spot)
	f.position = main.me.position + Vector2(62, 0)
	f.goal = f.position
	main.me.wind = 100.0
	main.swing_at(Vector2(32, 0))
	check("costs breath", main.me.wind < 99.0)
	check("no damage at the start of a thrust", f.hp == 45.0)
	await until(func() -> bool: return not main.mod.hunt.active.has(main.me.id), 0.6)
	check("a spear to the head", f.hp < 45.0 - 28.0, f.hp)
	check("the point stays in for a moment", main.mod.hunt.stabs.size() == 1 and main.me.busy > 0.2, main.me.busy)
	await wait(0.6)
	check("and comes out", main.mod.hunt.stabs.is_empty())
	await done()

func shooting() -> void:
	await open()
	for id: int in main.island.near(spot, 300.0): main.island.things[id].left = 0      # nothing in the way
	var guns := {"bow": "arrow", "sling": "stone", "atlatl": "dart", "bola": "bola", "blowgun": "poison_dart"}
	check("they exist", guns.keys().all(func(k: String) -> bool: return Items.DATA.get(k, {}).has("ranged") and Items.TOOLS.has(k) or k == "bola"), Items.DATA.get("bola"))
	for g: String in guns:
		empty()
		var a := put("bellower", Vector2(150, 0))
		a.turn = 0
		a.mind.wait = 999.0
		a.mind.stuck = 0.0
		var ammo: String = Items.DATA[g].ranged.ammo
		main.me.bag = {g: 1}
		main.me.bag[ammo] = 6
		main.me.hold = g
		main.me.busy = 0.0
		for i in 5:
			if a.hp < 120.0 and (g != "bola" or a.mind.stuck > 0.0): break
			a.position = spot + Vector2(150, 0)
			main.mod.hunt.shoot(Vector2(150, 0), 1.0, true)
			await wait(0.65)
		check(g + " hits", a.hp < 120.0, a.hp)
		if g == "bola": check("and ties its legs", a.mind.stuck > 1.0)
		if g == "blowgun": check("and poisons", a.mind.poison > 1.0)
		check(g + " uses what it shoots", main.me.bag.get(ammo, 0) < 6)
	check("nothing left in the air", await watch(func() -> bool: return main.mod.hunt.shots.is_empty(), 3.0))
	await done()

func bodies() -> void:
	await open()
	var a := put("thornwall", Vector2(20, 0))
	main.animals.hurt(a, 9999.0, main.me, {"kind": "poison"})
	check("dead", a.dead)
	main.me.bag = {}
	main.me.hold = ""
	Engine.time_scale = 5.0
	for i in 12:
		await use_hands()
	check("bare hands get the meat", have("raw_meat") == 6 and have("bone") == 0, main.me.bag)
	check("the rest needs a blade", main.in_reach(main.me).get("say", "") == "Needs a blade", main.in_reach(main.me))
	main.me.bag["axe"] = 1
	main.me.hold = "axe"
	var id := a.id
	for i in 18:
		if a.mind.loot.is_empty(): break
		await use_hands()
	Engine.time_scale = 1.0
	check("a blade gets everything", have("bone") > 0 and have("sinew") > 0 and have("animal_fat") > 0 and a.mind.loot.is_empty(), main.me.bag)
	check("bare bones stay", main.actors.has(id) and main.in_reach(main.me).get("id", 0) != id)
	# others eat too
	var b := put("fernback", Vector2(500, 0))
	main.animals.hurt(b, 999.0, main.me)
	var r := put("rotback", Vector2(700, 0))
	r.mind.full = -10.0
	var left := b.meat
	check("a rotback finds the body", await watch(func() -> bool: return r.mind.do == "eat", 12.0), r.mind.do)
	check("and eats", await watch(func() -> bool: return b.meat < left, 14.0))
	await done()

func named() -> void:
	await open()
	var a := put("duskrunner", Vector2(60, 0))
	main.animals.hurt(a, 52.0, main.me, {"part": "body"})
	check("it runs", a.mind.do == "flee", a.hp)
	a.mind.blood = 0.0
	a.mind.fled = 1.0
	a.position = spot + Vector2(900, 0)
	check("and gets a name", await watch(func() -> bool: return a.mind.name != "", 6.0), a.mind.name)
	check("scars and a memory", a.mind.scars == 1 and a.mind.known.has(main.me.character_id) and a.traits.has("name"), a.mind.known)
	var p: Array = main.animals.pack(a)
	main.drop_actor(a.id)
	main.animals.put_back(p)
	var b: Actor = main.actors.values().filter(func(x: Actor) -> bool: return x.kind == "duskrunner")[0]
	check("kept", b.mind.name == p[7].name and b.mind.known.has(main.me.character_id) and b.traits.name == b.mind.name)
	await done()

func traps() -> void:
	await open()
	for k: String in ["snare", "pit", "deadfall", "spikes"]:
		empty()
		var had := Objects.KINDS.has(k)
		if not had: Objects.KINDS[k] = {}
		var a := put("fernback", Vector2(300, 0))
		a.mind.wait = 99.0
		var hp := a.hp
		main.mod.objects.add(k, a.position)
		check(k + " works", await watch(func() -> bool: return a.mind.stuck > 0.0 or a.dead, 3.0), a.mind.stuck)
		if k != "snare": check("and hurts", a.hp < hp, a.hp)
	await done()

func thieves() -> void:
	await open()
	main.me.bag = {"raw_meat": 3, "berries": 5}
	main.clock = 0.02
	main.mod.food.past = main.mod.build.now()
	var a := put("nestrobber", Vector2(-170, 0))
	a.mind.full = -30.0
	main.me.turn = 0
	check("it steals", await watch(func() -> bool: return a.mind.carry != "", 10.0), [a.mind.do, main.me.bag])
	check("something of mine", have("raw_meat") + have("berries") == 7, main.me.bag)
	var before: int = main.mod.objects.of("laid").size()
	main.animals.hurt(a, 5.0, main.me)
	check("a hit makes it drop that", a.mind.carry == "" and main.mod.objects.of("laid").size() == before + 1)
	main.clock = 0.45
	main.mod.food.past = main.mod.build.now()
	main.me.bag = {"raw_meat": 3}
	empty()
	var s := put("skyrake", Vector2(250, 0))
	s.mind.full = -30.0
	check("a skyrake flies", await watch(func() -> bool: return s.traits.get("alt", 0) == 1, 4.0))
	check("and takes meat", await watch(func() -> bool: return s.mind.carry == "raw_meat", 16.0), s.mind.do)
	await done()

func water() -> void:
	await open()
	var q: Vector3 = main.island.pond_near(spot)
	var mid := Vector2(q.x, q.y)
	spot = mid
	await stand(mid + Vector2(0, q.z + 700.0))
	var a := put("tidejaw", Vector2.ZERO)
	a.mind.full = 0.0
	await wait(2.0)
	check("it waits under water", a.traits.has("hid"), a.mind.do)
	var edge := mid
	for i in 80:
		edge = mid + Vector2(0, i * 5.0)
		if main.island.walkable(edge): break
	main.me.hp = 100.0
	a.position = edge - Vector2(0, 90)      # it lies near the drinking place
	a.mind.home = a.position
	main.me.position = edge + Vector2(0, 8)
	check("and takes who comes to drink", await watch(func() -> bool: return main.me.hp < 90.0, 9.0), [main.me.hp, a.mind.do])
	main.me.position = edge + Vector2(0, 700)
	await wait(6.0)
	check("but stays near the water", a.position.distance_to(mid) < 330.0)
	await done()

func tracks() -> void:
	await open()
	for id: int in main.island.near(spot, 1100.0): main.island.things[id].left = 0      # nothing else to pick up
	var a := put("mirehorn", Vector2(500, 0))
	a.mind.do = "walk"
	a.mind.way = Vector2.RIGHT
	a.mind.pace = 60.0
	a.mind.wait = 99.0
	a.mind.blood = 0.5
	await wait(5.0)
	var t: Tracks = main.mod.tracks
	check("footprints stay", t.all.values().filter(func(p: Array) -> bool: return p[0] == "mirehorn").size() >= 3, t.all.size())
	main.drop_actor(a.id)
	var p: Array = t.all.values().filter(func(x: Array) -> bool: return x[0] == "mirehorn")[0]
	await stand(p[1])
	main.ask("hunt_crouch", true)
	await wait(0.2)
	check("they can be read", main.in_reach(main.me).get("do", "") == "track", main.in_reach(main.me))
	await use_hands()
	check("a card says what", t.card != null and t.follow == p[8])
	main.ask("hunt_crouch", false)
	await done()

func tame() -> void:
	await open()
	var a := put("bellower", Vector2(70, 0))
	main.me.bag = {"berries": 40, "stone": 5}
	main.ask("hunt_crouch", true)
	a.mind.trust = {main.me.character_id: 0.4}      # it has been fed before
	for i in 12:
		if not a.mind.tame.is_empty(): break
		main.me.position = a.position + Vector2(-50, 0)
		main.me.goal = main.me.position
		await use_hands()
	check("fed until it trusts me", a.mind.tame.get("owner", "") == main.me.character_id and a.traits.get("tame", "") == main.me.character_id, [a.mind.trust, a.mind.do])
	main.ask("hunt_crouch", false)
	a.mind.tame.points = 9
	main.ask("taming_train", [a.id, "ride"])
	main.ask("taming_train", [a.id, "carry"])
	main.ask("taming_train", [a.id, "hunt"])
	check("learns what it can", a.mind.tame.learnt == ["ride", "carry"], a.mind.tame.learnt)
	main.ask("taming_load", [a.id, "stone", 3])
	check("carries", a.mind.tame.load.get("stone", 0) == 3 and have("stone") == 2)
	main.ask("taming_load", [a.id, "stone", 99])
	main.ask("taming_load", [a.id, "stone", -99])
	check("and gives back", have("stone") == 5 and a.mind.tame.load.is_empty(), main.me.bag)
	await stand(spot + Vector2(-500, 0))
	check("follows", await watch(func() -> bool: return a.position.distance_to(main.me.position) < 160.0, 10.0), a.position.distance_to(main.me.position))
	main.ask("taming_ride", [a.id])
	await wait(0.3)
	check("I ride it", main.me.traits.get("ride", 0) == a.id and main.mod.taming.speed(main.me) > 1.1)
	main.me.position += Vector2(200, 0)
	await wait(0.4)
	check("it is under me", a.position.distance_to(main.me.position) < 5.0)
	main.hud.toggle_screen("animals")
	await wait(0.7)
	check("the list shows it", main.mod.taming.mine.size() == 1 and main.hud.open == "animals")
	main.hud.close_screen()
	main.ask("taming_ride", [a.id])
	main.ask("taming_order", [a.id, "stay"])
	await stand(spot + Vector2(900, 0))
	await wait(2.0)
	check("stays when told", a.position.distance_to(main.me.position) > 700.0)
	main.animals.hurt(a, 999.0, null)
	# from an egg
	main.me.bag = {"egg_duskrunner": 1}
	main._set_fire(901, main.me.position + Vector2(30, 0), 300.0)
	main.ask("taming_warm", ["egg_duskrunner"])
	await wait(0.2)
	check("egg by the fire", main.mod.objects.of("nest").size() == 1 and have("egg_duskrunner") == 0)
	main.mod.objects.of("nest")[0].data.left = 1.0
	check("it hatches, mine", await watch(func() -> bool: return main.actors.values().any(func(x: Actor) -> bool: return x.kind == "duskrunner" and x.mind.tame.get("owner", "") == main.me.character_id and x.traits.size < 0.5), 9.0))
	var d: Array = main.actors.values().filter(func(x: Actor) -> bool: return x.kind == "duskrunner")
	if not d.is_empty():
		d[0].mind.age = 3.0
		d[0].mind.tame.learnt = ["guard"]
		var foe := put("duskrunner", Vector2(900, 140))
		foe.mind.herd = 0
		check("it guards me", await watch(func() -> bool: return foe.hp < 70.0, 12.0), [d[0].mind.do, foe.mind.do])
	await done()

func life() -> void:
	await open()
	var a := put("fernback", Vector2(420, 0))
	var b := put("fernback", Vector2(470, 0))
	b.mind.male = true
	main.mod.objects.add("nest", spot + Vector2(420, 60), {"kind": "fernback", "eggs": 2, "left": 2.0, "herd": 3, "mother": a.id})
	check("eggs hatch", await watch(func() -> bool: return main.actors.values().filter(func(x: Actor) -> bool: return x.kind == "fernback" and x.mind.age < 1.0).size() == 2, 9.0))
	var y: Actor = main.actors.values().filter(func(x: Actor) -> bool: return x.kind == "fernback" and x.mind.age < 1.0)[0]
	var small: float = y.traits.size
	y.mind.age = 1.99
	await wait(1.5)
	check("and grow", y.traits.get("size", 1.0) > small + 0.3, y.traits.get("size", 1.0))
	var land := spot + Vector2(300, 40)
	for i in 9:
		var x := put("fernback", Vector2(300, 40))
		main.animals.hurt(x, 999.0, main.me)
	check("hunting leaves fewer", main.animals.people_of("fernback", land) < 0.3 and main.animals.hunger_of(land) > 0.4, main.animals.people_of("fernback", land))
	main.animals.recover(main.DAY * 3.0)
	check("which grows back slowly", main.animals.people_of("fernback", land) > 0.3 and main.animals.people_of("fernback", land) < 0.6)
	var c := put("ashstrider", Vector2(-400, 0))
	c.mind.wait = 99.0
	main.mod.objects.add("nest", spot + Vector2(10, 0), {"kind": "ashstrider", "eggs": 3, "left": 900.0})
	await stand(spot)
	await use_hands()
	check("an egg taken", have("egg_ashstrider") == 1, main.me.bag)
	await done()

func king() -> void:
	main.host_game("Hosty", 4242)
	main.days = 5
	var h: Hunt = main.mod.hunt
	check("there is one king", h.king.has("name") and h.king.at.distance_to(main.island.start) > 5000.0, h.king)
	empty()
	main.animals.refill = 9999.0
	var from: Vector2 = h.king.at
	await wait(3.0)
	check("he walks his land unseen", h.king.at.distance_to(from) > 20.0)
	main.me.position = main.animals.spot("old_king", h.king.at, 1400.0, 1900.0)
	main.me.goal = main.me.position
	check("and is there when you come", await until(func() -> bool: return h.king.has("id") and main.actors.has(h.king.id), 8.0))
	var a: Actor = main.actors.get(h.king.get("id", 0))
	if a:
		main.animals.hurt(a, 100.0, null)
		main.me.position += Vector2(9000, 0)
		main.animals.refill = 0.0
		check("he goes on without you", await until(func() -> bool: return not h.king.has("id"), 5.0))
		check("and stays hurt", h.king.hp < 1090.0, h.king.hp)
	await done()

func keep1() -> void:
	for i in Saves.all(): Saves.erase(i.n)
	await open(777)
	var a := put("thornwall", Vector2(500, 0))
	main.mod.taming.own(a, "Hosty")
	a.mind.name = "Moss"
	a.mind.tame.learnt = ["carry"]
	a.mind.tame.load = {"stone": 4}
	a.mind.tame.order = "stay"
	var b := put("duskrunner", Vector2(900, 0))
	b.mind.name = "Ashjaw"
	b.mind.known = {main.me.character_id: 1.0}
	b.mind.scars = 2
	main.animals.fewer("fernback", spot, 0.7)
	main.mod.objects.add("nest", spot + Vector2(0, 300), {"kind": "bellower", "eggs": 2, "left": 400.0})
	main.mod.hunt.king.name = "Coldtooth"
	main.me.position = spot + Vector2(20000, 0)      # everybody goes to wait
	main.animals.refill = 0.0
	await wait(0.5)
	check("they wait where they were", main.animals.stored.values().any(func(l: Array) -> bool: return not l.is_empty()))
	main.me.position = spot
	main.stop()
	print("[keep1] failures: ", fails)
	get_tree().quit()

func keep2() -> void:
	main.host_game("Hosty", 0, Saves.all()[0].n)
	main.animals.refill = 0.0
	var by := func(n: String) -> Array: return main.actors.values().filter(func(a: Actor) -> bool: return a.mind.get("name", "") == n)
	check("my animal is there", await until(func() -> bool: return by.call("Moss").size() == 1, 8.0))
	if fails == 0:
		var a: Actor = by.call("Moss")[0]
		check("with its load and lessons", a.mind.tame.load == {"stone": 4} and a.mind.tame.learnt == ["carry"] and a.mind.tame.owner == main.me.character_id, a.mind.tame)
	check("so is the one that got away", by.call("Ashjaw").size() == 1 and by.call("Ashjaw")[0].mind.scars == 2)
	check("the land remembers", main.animals.people_of("fernback", main.me.position) < 0.4)
	check("the nest", main.mod.objects.of("nest").size() >= 1)
	check("the king", main.mod.hunt.king.name == "Coldtooth")
	await done()

func see1() -> void:
	await open(4242)
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 20.0))
	var f: Actor = main.players()[1]
	await wait(1.0)
	spot = f.position
	var a := put("longshade", Vector2(400, 0), 1.0)
	a.mind.name = "Longneck"
	main.animals.ready(a)
	var s := put("skyrake", Vector2(-300, 0))
	var t := put("bellower", Vector2(200, 100))
	main.mod.taming.own(t, f.title)
	t.mind.tame.learnt = ["ride"]
	t.mind.full = 170.0      # a hungry one is fed first
	main.give(f, "sling", 1)
	main.give(f, "stone", 3)
	main.tell_stats(f)
	check("friend rides", await until(func() -> bool: return f.traits.has("ride"), 15.0))
	check("friend shoots", await until(func() -> bool: return main.mod.hunt.next_shot > 1, 15.0))
	check("friend left", await until(func() -> bool: return main.players().size() == 1, 25.0))
	check("nobody is left riding", await until(func() -> bool: return not t.mind.tame.has("rider"), 3.0))
	await done()

func see2() -> void:
	await wait(3.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	var find := func(k: String) -> Actor:
		for a: Actor in main.actors.values():
			if a.kind == k: return a
		return null
	check("sees the giant", await until(func() -> bool: return find.call("longshade") != null and find.call("longshade").traits.has("name"), 15.0))
	var g: Actor = find.call("longshade")
	if g: check("young, so smaller", g.traits.get("size", 1.0) < 0.9 and g.scale.x < 0.9, g.traits)
	check("sees it fly", await until(func() -> bool: return find.call("skyrake") != null and find.call("skyrake").get_meta("alt", 0.0) > 50.0, 10.0))
	check("sees footprints", await until(func() -> bool: return not main.mod.tracks.all.is_empty(), 15.0))
	check("knows it is mine", await until(func() -> bool: return main.mod.taming.mine.size() == 1, 5.0), main.mod.taming.mine)
	var b: Actor = find.call("bellower")
	if b:
		await stand(b.position + Vector2(0, 20))
		main.ask("taming_ride", [b.id])
		check("rides", await until(func() -> bool: return main.me.traits.has("ride"), 4.0))
		await wait(0.3)
		check("on top of it", b.position.distance_to(main.me.position) < 4.0)
		main.ask("taming_ride", [b.id])
	await wait(0.5)
	main.ask("hunt_shoot", [Vector2(100, 0), 1.0, false])
	await wait(0.5)
	check("no shot with an empty hand", main.mod.hunt.shots.is_empty())
	check("got a sling", await until(func() -> bool: return have("sling") == 1, 4.0))
	main.ask("hold", "sling")
	await wait(0.3)
	var way := Vector2.RIGHT
	for i in 16:      # past the trees and rocks
		way = Vector2.from_angle(i * TAU / 16.0)
		if range(1, 9).all(func(k: int) -> bool: return main.island.near(main.me.position + way * k * 35.0, 40.0).is_empty()): break
	main.ask("hunt_shoot", [way * 100.0, 1.0, true])
	check("sees the stone fly", await until(func() -> bool: return not main.mod.hunt.shots.is_empty(), 3.0))
	print("[see2] failures: ", fails)
	main.ask("hunt_shoot", [Vector2.INF, 1.0, false])
	await wait(1.0)
	main.stop()
	get_tree().quit()

## Two hundred animals at once
func many() -> void:
	await open()
	for i in 200: put(Species.ORDER[i % 13], Vector2.from_angle(i * 2.4) * (300.0 + i * 11.0))
	main.me.hp = 100.0
	var worst := 0
	var sum := 0
	for i in 200:
		var t := Time.get_ticks_usec()
		main.animals.step(0.016)
		var n := Time.get_ticks_usec() - t
		main.me.hp = 100.0
		main.me.dead = false
		worst = maxi(worst, n)
		sum += n
		if i % 10 == 0: await get_tree().process_frame
	check("thinks fast enough", sum / 200 < 6000, "average %.2f ms, worst %.1f ms" % [sum / 200000.0, worst / 1000.0])
	await done()

## All of them in a row, to look at
func gallery() -> void:
	await open()
	main.mod.rules.choose("peaceful")
	main.hud.hide()
	main.zoom = 1.0
	main.camera.zoom = Vector2.ONE * 1.0
	for page in 3:
		empty()
		var list: Array = [["fernback", "duskrunner", "nestrobber", "palecrest", "rotback", "gloomfang", "ashstrider"], ["thornwall", "mirehorn", "bellower", "tidejaw", "skyrake"], ["longshade", "old_king"]][page]
		for i in list.size():
			for r in 2:
				var wide: float = [150.0, 220.0, 420.0][page]
				var a := put(list[i], Vector2((i - (list.size() - 1) / 2.0) * wide, (r - 0.5) * [170.0, 210.0, 300.0][page]))
				a.mind.wait = 999.0
				a.turn = [1, 3][r] if i % 2 == 0 else [5, 0][r]
				if r == 1: main.animals.pose(a, 1 + i % 3)
		main.me.position = spot + Vector2(0, 60)
		await wait(1.2)
		await shot("gallery%d" % page)
	main.clock = 0.0
	await done()

## Footprints, the card, a mount, a nest and the list, to look at
func look() -> void:
	await open()
	main.mod.rules.choose("peaceful")
	for id: int in main.island.near(spot, 700.0): main.island.things[id].left = 0
	var t: Tracks = main.mod.tracks
	for i in 14: t._leave("mirehorn", spot + Vector2(-330 + i * 44, -60 + i * 5), 0.1, 1, 0.3, 1 if i % 2 else 0, 1.0, 50, i % 2)
	for i in 20: t._leave("duskrunner", spot + Vector2(-300 + i * 30, 70 - i * 3), -0.1, 2, 0.0, 0, 1.0, 51, i % 2)
	main.mod.objects.add("nest", spot + Vector2(-130, -120), {"kind": "ashstrider", "eggs": 3, "left": 900.0})
	main.me.turn = 0
	main.ask("hunt_crouch", true)
	main.me.position = spot + Vector2(-60, 40)
	main.me.goal = main.me.position
	await wait(0.4)
	await use_hands()
	await shot("look_tracks")
	main.ask("hunt_crouch", false)
	var a := put("thornwall", Vector2(20, 120))
	var b := put("bellower", Vector2(60, 0))
	var c := put("skyrake", Vector2(-120, -40))
	for x: Actor in [a, b]:
		main.mod.taming.own(x, "Hosty")
		x.mind.tame.learnt = ["carry", "ride"]
		x.mind.tame.points = 2
	a.mind.tame.load = {"stone": 6, "wood": 3}
	main.me.bag = {"berries": 6, "stick": 4, "egg_duskrunner": 1}
	main.me.position = b.position
	main.me.goal = b.position
	main.ask("taming_ride", [b.id])
	c.mind.panic = 9.0
	c.mind.do = "flee"
	await wait(0.7)
	await shot("look_ride")
	main.tell_stats(main.me)
	main.hud.toggle_screen("animals")
	await wait(1.0)
	await shot("look_list")
	await done()
