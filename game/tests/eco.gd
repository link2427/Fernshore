extends "res://tests/bot.gd"
# parts: plants, energy, water, needs, sowing, days1, days2, days3, drought
## Soil, plants and what animals need. days1 to 3 let a piece of land live for days, without people.

func done() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

func alone() -> void:
	for a: Actor in main.actors.values(): if a != main.me: main.drop_actor(a.id)
	main.animals.refill = 99999.0
	main.set_process(false)
	main.mod.sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0}

func plants() -> void:
	main.host_game("Hosty", 4242)
	alone()
	var n: Nature = main.mod.nature
	var isl: Island = main.island
	n._round()
	var tuft := -1
	for id: int in isl.things:
		var q := isl.cell_of(isl.things[id].pos)
		if isl.things[id].kind == "tuft" and n._facts(q)[0] < 0.4 and Nature.shade(isl, q) == 0.0 and n.active.has(q): tuft = id
	check("found a plant", tuft >= 0 and n.tends(tuft))
	var c := isl.cell_of(isl.things[tuft].pos)
	var regrow := func(water: float, food: float, hour: float) -> int:      # seconds until the plant has grown back by one
		isl.set_left(tuft, 1, 80.0)
		n.life[tuft] = [0.05, 1.0]
		main.clock = hour
		n.skies = {isl.chunk_of(n.middle(c)): [0.0, 1.0]}
		n.cell(c)
		for i in 3000:
			n.soil[c][0] = water
			n.soil[c][1] = food
			n.time += 1.0
			n._live(c, n.soil[c], 1.0)
			if isl.things[tuft].left != 1: return i if isl.things[tuft].left == 2 else -i
		return 9999
	var good: int = regrow.call(0.6, 0.6, 0.5)
	check("a plant grows with sun, water and soil", good > 10 and good < 120, good)
	check("dry soil slows it", regrow.call(0.06, 0.6, 0.5) > good * 2)
	check("poor soil slows it", regrow.call(0.6, 0.1, 0.5) > good * 2)
	check("nothing grows in the dark", regrow.call(0.6, 0.6, 0.0) <= 0 or isl.things[tuft].left == 1)
	check("without water it withers", regrow.call(0.0, 0.6, 0.5) < 0)
	check("cold slows it", Nature.warmth(-8.0) < 0.1 and Nature.warmth(18.0) == 1.0)
	n.soil[c][0] = 0.2
	n.skies = {isl.chunk_of(n.middle(c)): [1.0, 1.0]}
	n._live(c, n.soil[c], 60.0)
	check("rain wets the soil", n.soil[c][0] > 0.35, n.soil[c][0])
	await done()

## Leaves make energy, energy makes leaves and fruit
func energy() -> void:
	main.host_game("Hosty", 4242)
	alone()
	var n: Nature = main.mod.nature
	var isl: Island = main.island
	n._round()
	var bush := -1
	for id: int in isl.things:
		var q := isl.cell_of(isl.things[id].pos)
		if isl.things[id].kind == "bush" and Nature.shade(isl, q) == 0.0 and n.active.has(q): bush = id
	check("found a bush", bush >= 0)
	var c := isl.cell_of(isl.things[bush].pos)
	var live := func(days: float, water: float, hour: float) -> void:
		main.clock = hour
		n.skies = {isl.chunk_of(n.middle(c)): [0.0, 1.0]}
		for i in int(days * main.DAY / 5.0):
			if water >= 0.0: n.soil[c][0] = water
			n.soil[c][1] = 0.7
			n.time += 5.0
			n._live(c, n.soil[c], 5.0)
	n.cell(c)
	n.life[bush] = [0.2, 1.0]
	live.call(0.2, 0.6, 0.5)
	check("sunlight becomes energy", n.life[bush][0] > 0.6, n.life[bush])
	live.call(0.4, 0.6, 0.0)
	check("the night costs some", n.life[bush][0] < 1.45, n.life[bush])
	var had: float = n.leaf_of(bush)
	var ate := n.browse(bush, 0.3)
	check("an animal takes leaves", ate > 0.2 and n.leaf_of(bush) < had - 0.4, [ate, n.leaf_of(bush)])
	var store: float = n.life[bush][0]
	var stripped := n.leaf_of(bush)
	live.call(0.03, 0.6, 0.5)
	check("new leaves grow, a few at a time", n.leaf_of(bush) > stripped + 0.02 and n.leaf_of(bush) < stripped + 0.1, [store, stripped, n.life[bush]])
	live.call(0.5, 0.6, 0.5)
	check("and it is green again", n.leaf_of(bush) > 0.95, n.life[bush])
	var fruit: int = isl.things[bush].left
	live.call(0.5, 0.0, 0.5)
	check("a dry spell takes leaves first", n.leaf_of(bush) < 0.7 and isl.things[bush].left == fruit, [n.life[bush], isl.things[bush].left])
	live.call(1.5, 0.0, 0.5)
	check("then the fruit", isl.things[bush].left < fruit and n.leaf_of(bush) == 0.0, [n.life[bush], isl.things[bush].left])
	n.life[bush][0] = 0.4
	live.call(1.0, 0.6, 0.5)
	check("rain brings it back", n.leaf_of(bush) > 0.9, n.life[bush])
	check("sand is no place for a bush", Nature.makes(Nature.NEEDS.bush, 1.0, [1.0, 1.0], 1.0, "sand") < Nature.makes(Nature.NEEDS.bush, 1.0, [1.0, 1.0], 1.0, "loam"))
	check("reeds want it wetter than grass", Nature.makes(Nature.NEEDS.reed, 1.0, [0.35, 1.0], 1.0, "loam") < Nature.makes(Nature.NEEDS.tuft, 1.0, [0.35, 1.0], 1.0, "loam"))
	await done()

## Pools and rivers sink without rain
func water() -> void:
	main.host_game("Hosty", 4242)
	alone()
	var sky: Weather = main.mod.sky
	var isl: World3 = main.island
	var q := isl.pond_near(isl.start)
	var mid := Vector2(q.x, q.y)
	var bank := mid
	while isl.ground(bank) == Island.POND: bank += Vector2(4, 0)
	bank -= Vector2(10, 0)
	check("a pool to drink from", isl.can_drink(mid) and isl.can_drink(bank) and not isl.walkable(bank))
	sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "cloud": 0.0}
	var days := 0.0
	var half := 0.0
	while sky.reserve > 0.0 and days < 30.0:
		main.clock = fposmod(days, 1.0)
		sky._basin(30.0)
		sky._season()
		days += 30.0 / main.DAY
		if half == 0.0 and isl.walkable(bank): half = days
	print("[water] the edge is dry after %.1f days, all of it after %.1f" % [half, days])
	check("the edge dries first", half > 0.7 and half < days - 0.5, half)
	check("and the pool within days", days > 2.0 and days < 9.0 and not isl.can_drink(mid) and isl.walkable(mid), days)
	check("the land looks parched", sky.parched() == 1.0)
	sky.forced = {"rain": 1.0, "snow": 0.0}
	days = 0.0
	while not isl.can_drink(bank) and days < 9.0:
		sky._basin(30.0)
		sky._season()
		days += 30.0 / main.DAY
	check("rain fills it again", days < 1.5, days)
	var kept := sky.reserve
	var number: int = main.number
	main.save()
	main.stop()
	main.set_process(true)
	main.host_game("Hosty", 0, number)
	main.set_process(false)
	check("a save keeps the water level", absf(main.mod.sky.reserve - kept) < 0.02, [kept, main.mod.sky.reserve])
	await done()

## A plant comes up, is saved, and is known when the land is seen again
func sowing() -> void:
	main.host_game("Hosty", 4242)
	alone()
	var n: Nature = main.mod.nature
	var isl: World = main.island
	n._round()
	for c: Vector2i in n.active:
		n.cell(c)
		n.soil[c][0] = 0.6
		n.soil[c][1] = 0.8
	var before := isl.sown.size()
	for i in 4000:
		var ids: Array = isl.things.keys()
		var t: Dictionary = isl.things[ids[n.rng.randi() % ids.size()]]
		if t.kind in ["tree", "bush", "tuft"]: n._spread(t)
	check("plants spread", isl.sown.size() > before + 5, isl.sown.size())
	var id: int = isl.sown.keys()[0]
	check("and start small", isl.things[id].left == 1 and isl.things[id].has("sown"), isl.things[id])
	var number: int = main.number
	var many := isl.sown.size()
	var grass := {}
	for c: Vector2i in n.soil: grass[c] = n.soil[c][2]
	main.save()
	main.stop()
	main.set_process(true)
	main.host_game("Hosty", 0, number)
	main.set_process(false)
	main.island.need(main.island.chunk_of(main.island.sown[id][1]))
	check("a save keeps them", main.island.sown.size() == many and main.island.things.has(id) and main.island.things[id].left == 1, main.island.sown.size())
	var same := 0
	for c: Vector2i in grass: same += int(absf(main.mod.nature.soil.get(c, [0, 0, -1])[2] - grass[c]) < 0.05)
	check("and the soil", same > grass.size() * 0.9, [same, grass.size()])
	main._told("unsow", id)
	check("one that dies is gone", not main.island.things.has(id) and not main.island.sown.has(id))
	await done()

func needs() -> void:
	main.host_game("Hosty", 4242)
	alone()
	main.clock = 0.45
	var n: Nature = main.mod.nature
	n._round()
	var spot := Vector2.INF
	for c: Vector2i in n.active:
		if n.cell(c)[2] > 0.5 and main.island.walkable(n.middle(c)) and n.middle(c).distance_to(main.me.position) > 1000.0: spot = n.middle(c)
	check("there is a meadow", spot != Vector2.INF)
	main.me.dead = true
	main.me.back = 1e9
	var live := func(a: Actor, secs: float, test: Callable) -> float:
		for i in int(secs * 10.0):
			main.animals.step(0.1)
			if a.dead or test.call(): return i / 10.0
		return -1.0
	var a: Actor = main.animals.make("fernback", spot, 4.0)
	a.mind.full = 0.0
	a.mind.wet = 90.0
	a.mind.rest = 90.0
	var grass: float = n.at(spot)[2]
	check("a hungry one grazes", live.call(a, 60.0, func() -> bool: return a.mind.do == "graze") >= 0.0, a.mind.do)
	check("and gets full", live.call(a, 200.0, func() -> bool: return a.mind.full > 60.0) >= 0.0, a.mind.full)
	n.time += 0.0
	check("the grass is shorter", n.soil[main.island.cell_of(spot)][2] < grass or a.position.distance_to(spot) > 64.0, [grass, n.soil[main.island.cell_of(spot)][2]])
	a.mind.wet = 10.0
	check("a thirsty one drinks", live.call(a, 250.0, func() -> bool: return a.mind.wet > 50.0) >= 0.0, a.mind.wet)
	a.mind.rest = 5.0
	a.mind.wet = 90.0
	check("a tired one sleeps", live.call(a, 60.0, func() -> bool: return a.mind.do == "sleep") >= 0.0, a.mind.do)
	check("until it is rested", live.call(a, 260.0, func() -> bool: return a.mind.do != "sleep") >= 0.0 and a.mind.rest > 55.0, a.mind.rest)
	main.animals._flee(a, a.position + Vector2(50, 0), 60.0)
	check("running costs breath", live.call(a, 40.0, func() -> bool: return a.mind.winded) >= 0.0, a.mind.wind)
	var b: Actor = main.animals.make("fernback", spot, 4.0)
	b.mind.full = -119.0
	b.mind.wet = 90.0
	for c: Vector2i in n.soil: n.soil[c][2] = 0.0
	n.fixed.clear()
	for c: Vector2i in n.active: n.fixed[c] = [0.3, 0.0, 0.0]
	for id: int in main.island.things: main.island.things[id].left = 0
	b.mind.stuck = 1e9
	live.call(b, 700.0, func() -> bool: return false)
	check("without food it starves", b.dead, [b.hp, b.mind.full])
	check("the panel knows what it needs", n.needs_of(a).has("food"))
	await done()

func days1() -> void: await _days(4242)
func days2() -> void: await _days(77)
func days3() -> void: await _days(9001)

func drought() -> void: await _days(77, true)

func _days(world: int, dry := false) -> void:
	seed(world)
	main.host_game("Hosty", world)
	main.set_process(false)
	for m: Module in main.mod.values(): m.set_process(false)
	main.animals.rng.seed = world
	main.mod.nature.rng.seed = world
	main.me.dead = true
	main.me.back = 1e9
	main.save_wait = 1e9
	var mid: Vector2 = main.me.position
	for i in 200:      # somewhere green
		var p: Vector2 = main.island.land_near(main.animals.rng, main.island.start, 200.0, 6000.0)
		if p != Vector2.INF and main.island.biome(p) in ["plains", "forest", "alpine"]: mid = p
	main.me.position = mid
	main.me.goal = mid
	var c0: Vector2i = main.island.chunk_of(mid)
	for x in range(-4, 5):
		for y in range(-4, 5): main.island.need(c0 + Vector2i(x, y))
	main.animals.settle(mid, true)
	for a: Actor in main.actors.values(): a.set_process(false)
	var dt := 0.25
	var low := 1.0
	var high := 0.0
	var least := 999
	var most := 0
	var hunters := 0
	var t0 := Time.get_ticks_msec()
	var day := 0
	var line := []
	if dry:      # the end of a long dry summer
		main.mod.sky.reserve = 0.12
		var some := 0
		for a: Actor in main.actors.values(): if a.kind != "player" and Species.of(a.kind).eats == "plants": some += 1
		line.append([0.12, 0.75, 1.0, some, 0])
	while Time.get_ticks_msec() - t0 < (100000 if dry else 62000) and day < (6 if dry else 12):
		day += 1
		if dry:
			main.mod.sky.event = ""
			main.mod.sky.last_quarter = 1 << 30
			main.mod.sky.forced = {"rain": 0.0, "snow": 0.0, "storm": 0.0, "cloud": 0.0} if day < 5 else {"rain": 0.7, "snow": 0.0, "storm": 0.0}
		for i in int(main.DAY / dt):
			main.clock += dt / main.DAY
			if main.clock >= 1.0:
				main.clock -= 1.0
				main.days += 1
			if i % 40 == 0:
				main.mod.sky._season()
				if dry and main.mod.sky.event != "": main.mod.sky.event = ""
			main._host_step(dt)
			if i % 600 == 0: await get_tree().process_frame
		var wet := 0.0
		var grass := 0.0
		var n := 0
		for c: Vector2i in main.mod.nature.active:
			var s: Array = main.mod.nature.soil.get(c, [])
			if s.is_empty() or main.mod.nature._facts(c)[1] < 0.2: continue
			wet += s[0]
			grass += s[2] / main.mod.nature._facts(c)[1]
			n += 1
		low = minf(low, grass / maxi(n, 1))
		high = maxf(high, grass / maxi(n, 1))
		var many := {}
		for a: Actor in main.actors.values(): if a.kind != "player" and not a.dead: many[a.kind] = many.get(a.kind, 0) + 1
		var eaters := 0
		var preds := 0
		for k: String in many:
			if Species.of(k).eats == "plants": eaters += many[k]
			elif Species.hunter(k): preds += many[k]
		least = mini(least, eaters)
		most = maxi(most, eaters + preds)
		hunters = maxi(hunters, preds)
		var green := 0.0
		for id: int in main.mod.nature.life: green += main.mod.nature.life[id][1]
		green /= maxi(1, main.mod.nature.life.size())
		line.append([main.mod.sky.reserve, grass / maxi(n, 1), green, eaters, preds])
		print("[%s] reserve %.2f leaves %.2f" % [part, main.mod.sky.reserve, green])
		print("[%s] day %d %s eaters %d hunters %d water %.2f grass %.2f new %d thinned %d  %s" % [part, day, main.island.biome(mid), eaters, preds, wet / maxi(n, 1), grass / maxi(n, 1), main.island.sown.size(), main.island.changed.size(), many])
	print("[%s] born %d died %s seconds %d" % [part, main.animals.births, main.animals.deaths, (Time.get_ticks_msec() - t0) / 1000])
	if dry:
		var worst: Array = line[mini(4, line.size() - 1)]
		check("without rain the water goes", worst[0] < 0.05, worst)
		check("then the plants", worst[1] < line[0][1] * 0.6 and worst[2] < line[0][2] * 0.75, [line[0], worst])
		check("then the animals", worst[3] < line[0][3] * 0.6 and (main.animals.deaths.keys().any(func(k: String) -> bool: return "hunger" in k or "thirst" in k)), [line[0], worst, main.animals.deaths])
		if line.size() > 6: check("rain makes it green again", line[-1][1] > worst[1] or line[-1][2] > worst[2], [worst, line[-1]])
		await done()
		return
	check("grass neither gone nor untouched", low > 0.12 and high < 0.99, [low, high])
	check("plant eaters carry on", least >= 4, least)
	check("and do not fill the land", most < 110, most)
	await done()
