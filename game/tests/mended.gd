extends "res://tests/bot.gd"
# parts: carcass, mount, bench, fires, clocks, rower, cliffs, sails, fallen, mouth, give1+give2, boat1+boat2
## Things that were broken once and have to stay mended

func start(s := 4242) -> void:
	main.host_game("Hosty", s)
	calm()
	for a: Actor in main.actors.values():
		if a.kind != "player": main.drop_actor(a.id)

func done() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: %d" % [part, fails])
	get_tree().quit()

## A click on a carcass gives everything that is in it, not only the meat
func carcass() -> void:
	start()
	var me: Actor = main.me
	var b: Actor = main.animals.make("fernback", me.position + Vector2(20, 0), 5.0)
	main.animals._die(b, null)
	await wait(0.3)
	me.position = b.position - Vector2(20, 0)
	var offers: Array = main.all_reach(me).filter(func(r: Dictionary) -> bool: return r.get("id") == b.id)
	check("a carcass is offered once, to butcher", offers.size() == 1 and offers[0].do == "butcher", offers)
	var loot: Dictionary = b.mind.loot.duplicate()
	me.bag = {"axe": 1}
	me.hold = "axe"
	for i in 60:
		if not main.actors.has(b.id) or b.mind.loot.is_empty(): break
		var r: Dictionary = main.mod.hunt.reach(me)
		if r.get("do") != "butcher": break
		main.finish_use(me, r)
	loot.erase("hide")      # a beginner may ruin it
	check("all of it ends up in the bag", loot.keys().all(func(k: String) -> bool: return me.bag.get(k, 0) >= loot[k]), [loot, me.bag])
	done()

## Host and guest offer the same thing for a trained mount, with food in the bag
func mount() -> void:
	start()
	var taming: Module = main.mod.taming
	var g: Actor = main.add_player(77, "Guest")
	g.character_id = "guest-character-id-0001"
	var b: Actor = main.animals.make("mirehorn", main.me.position + Vector2(60, 0), 5.0)
	taming.own(b, g.character_id)
	b.mind.tame.learnt.append("ride")
	g.position = b.position + Vector2(10, 0)
	g.bag = {"berries": 5}
	for full: float in [110.0, 62.0, -40.0]:
		b.mind.full = full
		taming.mine = taming.stats(g)
		var here: Dictionary = taming.reach(g)
		main.hosting = false
		var there: Dictionary = taming.reach(g)
		main.hosting = true
		check("same offer at %d" % full, here.get("do") == there.get("do") and here.get("do") == ("tame_ride" if full > 100.0 else "tame_feed" if full < 0.0 else here.get("do")), [here, there])
	done()

func pile_of(before: Array) -> Dictionary:
	for o: Dictionary in main.mod.objects.of("pile"): if not o.id in before: return o.data
	return {"bag": {}, "about": {}}

## Taking a workplace down gives back what was being made there
func bench() -> void:
	start()
	var build: Build = main.mod.build
	var objects: Objects = main.mod.objects
	for job: Array in [
			[{"from": {"iron_ore": 3, "charcoal": 2}, "what": "iron_bloom", "make": {"iron_bloom": 1}, "about": {}}, {"iron_ore": 3, "charcoal": 2}],
			[{"what": "flour", "make": {"flour": 4}, "about": {}}, {"grain": 4}],
			[{"what": "axe", "make": {"axe": 1}, "about": {"wear": 0.25}}, {"axe": 1}]]:
		var before: Array = objects.of("pile").map(func(o: Dictionary) -> int: return o.id)
		var id := objects.add("workbench", main.me.position + Vector2(90, 0), {"t": 0, "done": true, "hp": 50.0, "of": {}, "q": [job[0].merged({"left": 50.0, "for": 60.0, "end": 0.0})], "out": {}})
		build._dismantle(objects.all[id], 0.5)
		var got := pile_of(before)
		check("%s comes back" % job[0].what, got.bag == job[1], got)
		if job[0].what == "axe": check("with its wear", got.about.get("axe", [{}])[0].get("wear") == 0.25, got.about)
	# a field has nothing that could be repaired, so the weather must leave it alone
	var field := objects.add("plot", main.me.position + Vector2(0, 90), {"t": 0, "done": true, "hp": 60.0})
	main.mod.sky.rain = 1.0
	for i in 40:
		main.mod.sky.rain = 1.0
		build.wait = 0.0
		build.host_tick()
	check("rain does not wear a field away", objects.all.has(field) and objects.all[field].data.hp == 60.0, objects.all.get(field))
	done()

func fires() -> void:
	start()
	var p: Vector2 = main.me.position + Vector2(40, 0)
	var id: int = main.mod.objects.add("hearth", p, {"t": 0, "done": true, "hp": 500.0, "burn": 0.0})
	check("a cold hearth is no fire", not main.mod.medical.near_fire(main.me.position))
	main.mod.objects.all[id].data.burn = main.mod.build.now() + 100.0
	check("a burning hearth is one", main.mod.medical.near_fire(main.me.position))
	done()

## Looking at a region twice in a row must not stop its clock
func clocks() -> void:
	main.host_game("Hosty", 4242)
	var w: Wilds = main.animals.wilds
	var r := Vector2i(3, 3)
	if not main.animals.stored.has(r): main.animals.stored[r] = []
	w.live(r)
	main.clock += 0.5 / 900.0
	w.live(r)
	check("still a time", is_finite(w.looked[r]), w.looked[r])
	main.clock += 0.0001 / 900.0
	w.live(r)
	check("and after an instant", is_finite(w.looked[r]), w.looked[r])
	done()

func open_water() -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400000:
		var p: Vector2 = main.island.start + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(500, 40000)
		if main.island.ground(p) == 0 and main.mod.boats.floats(p) and main.mod.boats.shore(p) != Vector2.INF: return p
	return Vector2.INF

## Striking to one side turns the rower, not the canoe
func rower() -> void:
	start()
	var boats: Boats = main.mod.boats
	var at := open_water()
	main.me.position = at
	main.me.goal = at
	var id: int = main.mod.objects.add("canoe", at, {"turn": 0, "cargo": {}})
	var o: Dictionary = main.mod.objects.all[id]
	boats._use(main.me, o)
	await wait(0.4)
	var from: Vector2 = o.pos
	await wait(1.0)
	var drift := from.distance_to(o.pos)      # the current of the sea
	from = o.pos
	var turned := false
	for i in 4:
		main.swing_at(Vector2(-60, 0))
		await wait(0.25)
		turned = turned or o.data.turn != 0
	check("the canoe keeps its heading", not turned and boats.bearing == 0, o.data.turn)
	check("and goes no further than the current takes it", from.distance_to(o.pos) < drift + 12.0, [drift, from.distance_to(o.pos)])
	check("still afloat", boats.floats(o.pos))
	done()

func cliffs() -> void:
	start(55)
	var climb: Module = main.mod.climb
	var me: Actor = main.me
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tried := 0
	var good := 0
	for i in 60000:
		if tried == 3: break
		var p: Vector2 = main.island.start + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2000, 90000)
		if not main.island.walkable(p): continue
		me.position = p
		me.goal = p
		me.aim = rng.randf() * TAU - PI
		me.bag = {"rope": 1}
		var r: Dictionary = main.mod.climb.reach(me)
		if r.get("how", "") not in ["scramble", "cliff"]: continue
		tried += 1
		me.hp = 100.0
		me.body.energy = 2000.0
		me.body.water = 90.0
		main.ask("use", ["climb", null, null, r.how])
		good += int(await until(func() -> bool: return climb.to != Vector2.INF, 2.0))
		await until(func() -> bool: return climb.to == Vector2.INF and not me.traits.has("climb"), 12.0)
		await hands_free()
	check("every climb that is offered begins", tried == 3 and good == 3, [good, tried])
	done()

func sails() -> void:
	start()
	var story: Module = main.mod.story
	var ship: int = main.mod.objects.add("ship", main.me.position + Vector2(80, 0), {"have": story.SHIP.duplicate()})
	for n in 2:
		story.sail_pending = true
		main.ask("story_sail", ship)
		await wait(0.2)
		check("sailing away, time %d" % (n + 1), story.ending.visible)
		story.ending.close()
	done()

## Whoever dies and leaves wakes up at their camp, with the world already there
func fallen() -> void:
	start()
	var camp: Vector2 = main.me.position
	main.me.camp = camp
	main.me.position = camp + Vector2(400, 0)
	main.me.dead = true
	check("saved while dead", main.save())
	var n: int = main.number
	main.stop()
	await wait(0.5)
	main.host_game("Hosty", 0, n)
	await wait(0.3)
	check("alive again", main.playing and not main.me.dead and main.me.hp > 50.0, main.me.hp)
	check("at the camp", main.me.position.distance_to(camp) < 60.0, main.me.position - camp)
	done()

## A cave mouth is known by a word, an animal by a number. With an animal about, pointing still has to work
func mouth() -> void:
	start(4242)
	var labour: Module = main.mod.labour
	var way := {}
	for i in 4000:
		var p: Vector2 = main.island.start + Vector2.from_angle(i * 2.4) * (200.0 + i * 12.0)
		if Island.cave == null: break
		for e: Dictionary in Island.cave.ends_near(p, 600.0):
			main.me.position = e.at
			main.me.goal = e.at
			way = main.in_reach(main.me)
			if way.get("do") == "way": break
		if way.get("do") == "way": break
	check("a cave mouth", way.get("do") == "way" and way.id is String, way)
	main.animals.make("fernback", main.me.position + Vector2(0, -300), 5.0)
	check("a click does what the prompt says", labour._nearest(main.me).get("do") == "way" or labour.focus(main.me).get("do") == "way", labour.focus(main.me))
	done()

# two players
func give1() -> void:
	start()
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 45.0))
	var f: Actor = main.players()[1]
	await wait(1.0)
	main.me.position = f.position + Vector2(30, 0)
	var craft: Craft = main.mod.craft
	main.me.bag = {"axe": 1, "berries": 4}
	craft.of(main.me).facts["axe"] = {"wear": 0.4}
	craft.of(main.me).age["berries"] = 100.0
	f.bag = {"berries": 4}
	craft.of(f).age["berries"] = 0.0
	main.ask("coop_give", [f.id, "axe", 1])
	check("the axe keeps its wear", f.bag.get("axe", 0) == 1 and not have("axe") and is_equal_approx(craft.facts(f, "axe").get("wear", 0.0), 0.4), craft.facts(f, "axe"))
	main.ask("coop_give", [f.id, "berries", 4])
	check("food keeps its age", f.bag.berries == 8 and absf(craft.of(f).age.berries - 50.0) < 5.0, craft.of(f).age)
	main.me.bag = {"axe": 1}
	main.ask("coop_give", [f.id, "axe", 1])
	check("a second axe is not lost", have("axe") == 1 and f.bag.axe == 1)
	await wait(1.0)
	done()

func give2() -> void:
	await wait(2.0)
	main.join_game("Buddy", "127.0.0.1")
	if not await until(func() -> bool: return main.playing and main.me != null, 45.0):
		check("in the world", false)
		get_tree().quit()
		return
	check("has the axe", await until(func() -> bool: return have("axe") == 1, 12.0))
	print("[give2] failures: ", fails)
	get_tree().quit()

func boat1() -> void:
	start(55)
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 45.0))
	var f: Actor = main.players()[1]
	await wait(1.0)
	var at := open_water()
	var id: int = main.mod.objects.add("canoe", at, {"turn": 3, "cargo": {}})
	f.position = at
	main.tell(f.id, "put", at)
	main.mod.boats._use(f, main.mod.objects.all[id])
	check("friend rows", await until(func() -> bool: return at.distance_to(main.mod.objects.all[id].pos) > 60.0, 12.0))
	main.mod.boats.leave(f)
	main.mod.objects.all[id].data["left"] = true
	main.mod.objects.changed(id)
	await wait(1.5)
	var f_ := FileAccess.open("user://test_islands/boat_left", FileAccess.WRITE)
	f_.store_var(main.mod.objects.all[id].pos)
	f_.close()
	await wait(3.0)
	done()

func boat2() -> void:
	DirAccess.remove_absolute("user://test_islands/boat_left")
	await wait(2.0)
	main.join_game("Buddy", "127.0.0.1")
	if not await until(func() -> bool: return main.playing and main.me != null, 45.0):
		check("in the world", false)
		get_tree().quit()
		return
	check("aboard", await until(func() -> bool: return main.mod.boats.aboard(main.me) != 0, 12.0))
	var id: int = main.mod.boats.aboard(main.me)
	main.mod.boats.want = Vector2.RIGHT
	check("ashore", await until(func() -> bool: return main.mod.boats.aboard(main.me) == 0, 15.0))
	main.mod.boats.want = Vector2.ZERO
	check("host wrote it down", await until(func() -> bool: return FileAccess.file_exists("user://test_islands/boat_left"), 6.0))
	await wait(0.3)
	var there: Vector2 = FileAccess.open("user://test_islands/boat_left", FileAccess.READ).get_var()
	check("both see the boat in one place", there.distance_to(main.mod.objects.all[id].pos) < 2.0, there - main.mod.objects.all[id].pos)
	print("[boat2] failures: ", fails)
	get_tree().quit()
