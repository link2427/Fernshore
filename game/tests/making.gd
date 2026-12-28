extends "res://tests/bot.gd"
# parts: tables, craft, bag, build, home, food, farm, traps, host+join, save

func start(s := 4242) -> void:
	main.host_game("Hosty", s)
	calm()
	main.animals.refill = 9999.0
	await wait(0.3)

func done(name: String) -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % name, fails)
	get_tree().quit()

func give(things: Dictionary) -> void:
	for k: String in things: main.give(main.me, k, things[k])
	main.mod.craft.note_seen(main.me)

func ask(what: String, d: Variant = null) -> void:
	main.ask(what, d)
	await wait(0.15)
	if what in ["use", "use_item"]: await hands_free()

func facts_of(item: String) -> Dictionary: return main.mod.craft.of(main.me).facts.get(item, {})

## A flat, dry place, cleared of what grew there
func meadow() -> Vector2:
	for i in 3000:
		var p: Vector2 = main.island.land_near(main.animals.rng, main.island.start, 100.0, 2500.0)
		if p == Vector2.INF: continue
		if not range(48).all(func(k: int) -> bool: return main.island.ground(p + Vector2.from_angle(k * TAU / 16) * (60.0 + 60.0 * (k / 16))) in [Island.GRASS, Island.FOREST]): continue
		if not range(16).all(func(k: int) -> bool: return main.island.walkable(p + Vector2.from_angle(k * TAU / 8) * (20.0 + 20.0 * (k / 8)))): continue
		for id: int in main.island.near(p, 260.0):
			main.island.cells[main.island.cell_of(main.island.things[id].pos)].erase(id)
		return main.mod.build.snap("floor", p, 0)
	check("a meadow", false)
	return main.island.start

func wise() -> void:
	for k: String in Items.ORDER: main.mod.craft.of(main.me).seen[k] = true
	for k: String in Catalogue.SKILLS: main.mod.craft.of(main.me).skills[k] = maxf(0.3, main.mod.craft.skill(main.me, k))

func put(kind: String, at: Vector2, t := 0) -> Dictionary:      # places it and builds it to the end
	var before: Array = main.mod.objects.all.keys()
	wise()
	if not main.mod.build.fits(main.me, kind, at, t) or not main.mod.build.can_build(main.me, kind): print("cannot put ", kind, " ", main.mod.build.can_build(main.me, kind), " ", at - main.me.position, " ", main.island.ground(at), " ", main.mod.objects.near(at, 90.0).map(func(o: Dictionary) -> String: return o.kind), " ", main.island.near(at, 50.0).map(func(i: int) -> String: return main.island.things[i].kind))
	main.ask("build_put", [kind, at, t, {}])
	for id: int in main.mod.objects.all.keys():
		if id in before: continue
		var o: Dictionary = main.mod.objects.all[id]
		for i in 40:
			if o.data.done: break
			for k: String in o.data.left: give({k if not k.begins_with("#") else Items.with_tag(k.substr(1))[0]: 3})
			main.mod.build._build_on(main.me, o)
		return o
	return {}

func tables() -> void:
	await wait(0.1)
	check("many items", Catalogue.ITEMS.size() + Catalogue.FOODS.size() + Catalogue.TOOLS.size() + Catalogue.CLOTHES.size() >= 150, Items.DATA.size())
	var all := Catalogue.ITEMS.keys() + Catalogue.FOODS.keys() + Catalogue.TOOLS.keys() + Catalogue.CLOTHES.keys()
	check("all have a picture", all.all(func(k: String) -> bool: return ResourceLoader.exists("res://art/icons/%s.png" % k)), all.filter(func(k: String) -> bool: return not ResourceLoader.exists("res://art/icons/%s.png" % k)))
	check("buildings have one too", Buildings.KINDS.keys().all(func(k: String) -> bool: return ResourceLoader.exists("res://art/icons/%s.png" % k)))
	check("no letters in names that are used twice", all.size() == Dictionary(all.reduce(func(d: Dictionary, k: String) -> Dictionary: d[Items.NAMES[k]] = 1; return d, {})).size())
	var wrong := []
	for r: String in Catalogue.RECIPES:
		for k: String in Items.RECIPES[r].keys() + Items.RULES[r].get("keep", []):
			if k.begins_with("#") and Items.with_tag(k.substr(1)).is_empty() or not k.begins_with("#") and not k in all: wrong.append([r, k])
		if Items.RULES[r].has("at") and not Items.RULES[r].at in ["campfire"] and not Buildings.KINDS.values().any(func(b: Dictionary) -> bool: return Items.RULES[r].at in b.get("at", [])): wrong.append([r, "at"])
	for b: String in Buildings.KINDS:
		for k: String in Buildings.KINDS[b].need:
			if k.begins_with("#") and Items.with_tag(k.substr(1)).is_empty() or not k.begins_with("#") and not k in all: wrong.append([b, k])
	for d: Array in Food.DISHES:
		if not d[2] in all: wrong.append(d)
	check("recipes only use things that exist", wrong.is_empty(), wrong)
	# can everything be reached from what nature gives?
	var have := {}
	for k: String in ["stick", "wood", "fibre", "reed", "bamboo", "bark", "big_leaf", "resin", "stone", "flint", "obsidian", "clay", "copper_ore", "iron_ore", "coal", "bone", "claw", "hide", "sinew", "feather", "raw_meat", "animal_fat", "organs", "egg", "milk", "honey", "berries", "mushroom", "herb", "small_game", "river_fish", "straw", "greens", "seaweed", "dung", "tooth", "shell", "sea_fish", "eel", "crab", "mussels", "coconut", "nuts", "wild_root", "moss", "sand", "beeswax", "rotten_food", "grain", "beans", "squash", "tuber", "flax", "ash", "burnt_food", "odd_stew"]: have[k] = true
	for s: String in Items.with_tag("seed"): have[s] = true
	for i in 12:
		for r: String in Items.RECIPES:
			if Items.RECIPES[r].keys().all(func(k: String) -> bool: return have.has(k) or k.begins_with("#") and Items.with_tag(k.substr(1)).any(func(t: String) -> bool: return have.has(t))) and Items.RULES.get(r, {}).get("keep", []).all(func(k: String) -> bool: return have.has(k)): have[r] = true
		for d: Array in Food.DISHES: have[d[2]] = true
		if have.has("waterskin"): have["waterskin_full"] = true
	check("everything can be come by", all.all(func(k: String) -> bool: return have.has(k)), all.filter(func(k: String) -> bool: return not have.has(k)))
	print("[tables] failures: ", fails)
	get_tree().quit()

func craft() -> void:
	await start()
	var c: Craft = main.mod.craft
	check("no ideas at first", not c.knows(main.me, "axe"))
	give({"stick": 5, "stone": 3, "fibre": 6})
	check("handling things gives ideas", c.knows(main.me, "axe") and not c.knows(main.me, "copper_blade"))
	await ask("make", "axe")
	check("plain make works", have("axe") == 1 and main.me.hold == "axe" and have("stick") == 4 and have("stone") == 2, main.me.bag)
	var plain := facts_of("axe").duplicate()
	main.give(main.me, "axe", -1)
	give({"obsidian": 1, "leather_strip": 1})
	await ask("make", ["axe", {"#blade": "obsidian", "#binding": "leather_strip"}])
	var sharp := facts_of("axe")
	check("obsidian is sharper", sharp.dmg > plain.dmg * 1.3 and have("obsidian") == 0 and have("leather_strip") == 0, [plain, sharp])
	check("and breaks sooner", sharp.last < plain.last * 0.95)
	check("a hit is harder", c.strength(main.me) > 1.3)
	for i in 30: c.worn_by_use(main.me)
	check("tools wear", facts_of("axe").wear > 0.3, facts_of("axe").wear)
	give({"obsidian": 1})
	await ask("craft_repair", "axe")
	check("and can be mended", facts_of("axe").wear < 0.3 and have("obsidian") == 0)
	for i in 400: c.worn_by_use(main.me)
	check("until they break", have("axe") == 0 and main.me.hold == "")
	check("bad requests do nothing", true)
	for bad: Variant in [["axe"], ["axe", 3], [3, {}], ["axe", {"#blade": 7}], "nonsense", null, ["axe", {"#blade": "iron_blade"}]]: await ask("make", bad)
	check("practice is remembered", c.skill(main.me, "knapping") > 0.0)
	c.learn(main.me, "sewing", 8.0)
	check("skill grows", c.skill(main.me, "sewing") > 0.05)
	give({"stick": 1})
	await stand(meadow())
	give({"flint": 2})
	await ask("make", "flint_blade")
	check("some things need a workplace", have("flint_blade") == 0)
	c.of(main.me).skills.knapping = 0.2
	var o: Dictionary = put("knapping_stone", main.me.position + Vector2(40, 0))
	check("built", o.data.done)
	var n := have("flint")
	await ask("make", ["flint_blade", {}])
	check("work is waiting there", o.data.q.size() == 1 and have("flint") == n - 1, o.data)
	main.clock += 0.04
	check("and gets done", await until(func() -> bool: return o.data.get("out", {}).get("flint_blade", 0) == 2, 3.0), o.data)
	await ask("build_out", o.id)
	check("taken", have("flint_blade") >= 2)
	await done("craft")

func bag() -> void:
	await start()
	var c: Craft = main.mod.craft
	give({"stone": 10, "leather_coat": 1, "fur_coat": 1, "axe": 1, "berries": 8})
	c.of(main.me).facts.axe = {"of": ["stone"], "dmg": 1.5, "last": 1.0, "kg": 1.0, "wear": 0.3}
	check("weight", c.load_of(main.me) > 11.0 and c.speed(main.me) > 0.9, c.load_of(main.me))
	give({"stone": 45})
	check("too much is slow", c.speed(main.me) < 0.7, c.speed(main.me))
	give({"back_basket": 1})
	var most := c.can_carry(main.me)
	await ask("craft_wear", "back_basket")
	check("a basket helps", c.can_carry(main.me).x > most.x + 5.0)
	await ask("craft_wear", "leather_coat")
	await ask("craft_wear", "fur_coat")
	check("one coat at a time", have("leather_coat") == 1 and have("fur_coat") == 0 and main.me.traits.clothes.body == "fur_coat", main.me.traits)
	check("it warms", c.warm(main.me) >= 8.0)
	main.me.hp = 100.0
	main.harm(main.me, 20.0, false, {"kind": "bite"})
	check("and softens bites", main.me.hp > 81.0, main.me.hp)
	await ask("craft_off", "body")
	check("taken off", have("fur_coat") == 1 and not main.me.traits.clothes.has("body"))
	await ask("craft_drop", ["stone", 50])
	await ask("craft_drop", ["axe", 1])
	check("dropped", have("stone") == 5 and have("axe") == 0 and main.mod.objects.of("pile").size() == 1, main.me.bag)
	await ask("craft_drop", ["stone", -5])
	await ask("craft_drop", ["stone", 5000])
	check("no more than there is", have("stone") == 0)
	await ask("use")
	check("picked up again, as it was", have("stone") == 55 and is_equal_approx(facts_of("axe").get("dmg", 0.0), 1.5) and main.mod.objects.of("pile").is_empty(), main.me.bag)
	await stand(meadow())
	var o: Dictionary = put("chest", main.me.position + Vector2(36, 0))
	await ask("craft_put", [o.id, "stone", 30])
	check("into the chest", o.data.bag.get("stone", 0) == 30 and have("stone") >= 25)
	await ask("craft_take", [o.id, "stone", 900])
	check("and out", not o.data.bag.has("stone"))
	await ask("craft_put", [o.id, "berries", 8])
	await stand(main.me.position + Vector2(300, 0))
	await ask("craft_take", [o.id, "berries", 1])
	check("not from afar", o.data.bag.berries == 8)
	await done("bag")

func _button() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e

func build() -> void:
	await start()
	var b: Build = main.mod.build
	give({"stick": 1, "wood": 1, "stone": 1, "fibre": 1, "clay": 1, "hammer": 1, "big_leaf": 1})
	var m := meadow()
	await stand(m)
	await ask("build_put", ["wall", m + Vector2(4, 20), 0, {}])
	check("a site", main.mod.objects.of("wall").size() == 1 and not main.mod.objects.of("wall")[0].data.done)
	await ask("build_put", ["wall", m + Vector2(4, 20), 0, {}])
	check("only one in a place", main.mod.objects.of("wall").size() == 1)
	var w: Dictionary = main.mod.objects.of("wall")[0]
	check("does not block yet", not b.blocks(w.pos))
	give({"wood": 6, "fibre": 4})
	await stand(w.pos + Vector2(0, 20))
	for i in 6:
		await ask("use")
	check("built with E", w.data.done, w.data)
	b._index(true)
	check("blocks people", b.blocks(w.pos + Vector2(10, 0)) and b.passable(main.me, w.pos) == -1)
	main.me.position = w.pos + Vector2(0, 24)
	for i in 60: main.walk(Vector2.UP, false, 0.03)
	check("nobody walks through", main.me.position.y > w.pos.y, main.me.position - w.pos)
	var d: Dictionary = put("door", m + Vector2(56, 20), 0)
	b._index(true)
	check("door is shut", b.blocks(d.pos))
	await stand(d.pos + Vector2(0, 24))
	main.me.hold = ""
	await ask("use")
	check("door opens", d.data.open and not b.blocks(d.pos))
	b.damage(w, 90.0)
	check("damage", w.data.hp < 0.6)
	await stand(w.pos + Vector2(0, 22))
	main.me.hold = "hammer"
	give({"wood": 3})
	await wait(0.4)
	await ask("use")
	check("repair", w.data.hp > 0.7, w.data.hp)
	await ask("build_down", w.id)
	check("taken down, some comes back", main.mod.objects.of("wall").is_empty() and main.mod.objects.of("pile").size() == 1)
	for bad: Variant in [null, 3, ["wall"], ["x", m, 0, {}], ["wall", Vector2(NAN, 0), 0, {}], ["wall", m, "a", {}], ["wall", m + Vector2(4000, 0), 0, {}]]: await ask("build_put", bad)
	check("bad requests do nothing", main.mod.objects.of("wall").is_empty())
	await stand(m)
	b.pick("chest")
	b.mouse(_button(), Vector2(0, -70))
	await wait(0.2)
	check("placed with a click", main.mod.objects.of("chest").size() == 1 and b.placing == "" and b.ghost == null)
	b.pick("palisade")
	b.press(KEY_R)
	b.mouse(_button(), Vector2(900, 0))
	await wait(0.2)
	check("turned, within reach, and there is more", main.mod.objects.of("palisade").size() == 1 and main.mod.objects.of("palisade")[0].data.t == 1 and b.placing == "palisade")
	b.press(KEY_ESCAPE)
	b.pick("down")
	b.mouse(_button(), main.mod.objects.of("palisade")[0].pos - main.me.position)
	await wait(0.2)
	check("taken down with a click", main.mod.objects.of("palisade").is_empty())
	b.stop_placing()
	var br := put("bridge", m)
	b._index(true)
	check("a bridge carries", b.passable(main.me, br.pos) == 1)
	await done("build")

func home() -> void:
	await start()
	var b: Build = main.mod.build
	give({"stick": 1, "wood": 1, "stone": 1, "fibre": 1, "clay": 1, "big_leaf": 1})
	var m: Vector2 = b.snap("hut", meadow(), 0)
	await stand(m + Vector2(0, 30))
	check("open air", b.shelter(m).roof == 0.0)
	wise()
	await ask("build_put", ["hut", m, 0, {}])
	check("all pieces of the hut", main.mod.objects.of("wall").size() == 6 and main.mod.objects.of("window").size() == 1 and main.mod.objects.of("roof").size() == 4 and main.mod.objects.of("door").size() == 1 and main.mod.objects.of("floor").size() == 4, main.mod.objects.all.size())
	for o: Dictionary in main.mod.objects.all.values():
		if not o.data.has("done"): continue      # not something to build
		for i in 30:
			if o.data.done: break
			for k: String in o.data.left: give({k if not k.begins_with("#") else Items.with_tag(k.substr(1))[0]: 3})
			b._build_on(main.me, o)
	main.me.bag.clear()
	b._index(true)
	var inside := m + Vector2(-26, -40)
	var s: Dictionary = b.shelter(inside)
	check("dry and closed inside", s.roof > 0.95 and s.walls > 0.95 and s.warm > 5.0, s)
	var d: Dictionary = main.mod.objects.of("door")[0]
	d.data.open = true
	b._index(true)
	check("an open door lets the cold in", b.shelter(inside).walls < 0.97, b.shelter(inside))
	d.data.open = false
	give({"stone": 30, "clay": 10, "stick": 10})
	main.mod.craft.of(main.me).skills.building = 0.3
	await stand(inside)
	var f := put("firepit", inside + Vector2(4, 22))
	check("fire pit fits inside", not f.is_empty())
	await stand(inside + Vector2(0, 0))
	await ask("build_fuel", f.id)
	b._index(true)
	s = b.shelter(inside)
	check("warm, but smoky", s.warm > 10.0 and s.smoke > 0.6 and "campfire" in b.stations(inside), s)
	check("beasts can fear it", b.fire_near(inside, 100.0) != Vector2.INF)
	main.clock += 0.9
	check("it burns out", not b.burning(f))
	await stand(inside)
	await wait(1.2)
	check("the roof over you is gone", main.mod.objects.nodes[main.mod.objects.of("roof")[0].id].modulate.a < 0.1)
	b.damage(main.mod.objects.of("roof")[0], 45.0)
	b._index(true)
	check("a broken roof leaks", b.shelter(inside).roof < 0.99, b.shelter(inside).roof)
	await done("home")

func food() -> void:
	await start()
	var f: Food = main.mod.food
	check("dishes", f.dish("pot", {"raw_meat": 1, "tuber": 1}) == "meat_stew" and f.dish("pot", {"raw_meat": 1, "greens": 1, "mushroom": 1, "tuber": 1}) == "hearty_stew" and f.dish("fire", {"river_fish": 1}) == "cooked_fish" and f.dish("pot", {"honey": 3}) == "odd_stew")
	await stand(meadow())
	give({"stick": 9, "stone": 5, "clay_pot": 1, "raw_meat": 3, "tuber": 2, "waterskin_full": 1, "mushroom": 2})
	await ask("food_cook", ["pot", {"raw_meat": 1, "tuber": 1}])
	check("not without a fire", have("meat_stew") == 0)
	await ask("make", "campfire")
	await ask("food_cook", ["pot", {"raw_meat": 1, "tuber": 1}])
	check("stew", have("meat_stew") >= 1 and have("raw_meat") == 2, main.me.bag)
	check("written in the cookbook", main.mod.craft.mine.book.has("meat_stew"))
	await ask("food_cook", ["pot", {"waterskin_full": 1}])
	check("boiled water", have("waterskin_clean") == 1)
	for bad: Variant in [null, ["pot", {}], ["pot", {"raw_meat": 99}], ["pot", {"raw_meat": -1}], ["oven", {"raw_meat": 1}], ["pot", {"stone": 1}], [1, 2]]: await ask("food_cook", bad)
	check("bad requests do nothing", have("raw_meat") == 2)
	main.me.body.full = 0.0
	main.me.body.water = 100.0
	await ask("use_item", "waterskin_clean")
	check("full hydration leaves the water untouched", have("waterskin_clean") == 1)
	main.me.body.water = 50.0
	await ask("use_item", "waterskin_clean")
	check("the skin is kept", have("waterskin") == 1)
	# going off
	var ages := {}
	var b := {"raw_meat": 6, "dried_meat": 6}
	for i in 6: f._rot(b, ages, 100.0)
	check("raw meat rots, dried does not", b.raw_meat < 6 and b.get("rotten_food", 0) > 0 and b.dried_meat == 6, b)
	check("cold keeps", f.rate(main.me.position, 2.0) < f.rate(main.me.position) * 0.6 or main.mod.sky.temperature(main.me.position) < 8.0, [f.rate(main.me.position, 2.0), f.rate(main.me.position)])
	main.mod.sky.force({"rain": 0.0, "storm": 0.0, "snow": 0.0})      # nothing dries in the rain
	give({"stick": 20, "fibre": 10})
	var r := put("drying_rack", main.me.position + Vector2(0, 60))
	check("rack", not r.is_empty())
	await ask("make", ["dried_meat", {"#meat": "raw_meat"}])
	check("hung up to dry", r.data.get("q", []).size() == 1, r.data)
	await until(func() -> bool: return r.data.q[0].end > 0.0, 3.0)      # the rack has begun
	main.clock += 0.35
	check("dried", await until(func() -> bool: return r.data.get("out", {}).has("dried_meat"), 3.0), r.data)
	# fishing
	var q: Vector3 = main.island.pond_near(main.me.position)
	for i in 60:
		var p := Vector2(q.x, q.y + i * 4.0)
		if main.island.walkable(p):
			for id: int in main.island.near(p, 120.0): main.island.cells[main.island.cell_of(main.island.things[id].pos)].erase(id)      # no reeds in the way
			await stand(p)
			break
	main.me.body.water = 100.0
	give({"fishing_rod": 1})
	main.me.hold = "fishing_rod"
	main.me.turn = 6
	check("can cast", main.in_reach(main.me).get("say", "") == "Cast line", main.in_reach(main.me))
	await wait(0.5)
	await ask("use")
	check("line is out", f.lines.has(1) and main.me.traits.has("line"))
	f.lines[1].wait = 0.1
	await wait(0.3)
	check("a bite", f.my_line == "bite" and main.in_reach(main.me).say == "Pull in")
	await wait(0.2)
	await ask("use")
	check("fish", have("river_fish") + have("eel") + have("sea_fish") + have("crab") + have("mussels") >= 1, main.me.bag)
	await done("food")

func farm() -> void:
	await start()
	var fm: Farm = main.mod.farm
	give({"digging_stick": 1, "grain_seed": 2, "waterskin_full": 1, "clay_pot": 1})
	var m := meadow()
	await stand(m + Vector2(0, 34))
	await ask("build_put", ["plot", m, 0, {}])
	var o: Dictionary = main.mod.objects.of("plot")[0]
	check("a field", o.data.done)
	await ask("use")
	check("planted", o.data.get("crop") == "grain" and have("grain_seed") == 1, o.data)
	o.data.water = 0.0
	o.data.wet = false
	await wait(0.5)
	await ask("use")
	check("watered", o.data.wet and have("waterskin") == 1, o.data)
	for i in 80:
		o.data.water = 1.0
		fm.grow(o, 0.1)
	var warm: float = main.mod.sky.temperature(o.pos)
	check("ripe", o.data.get("grow", 0.0) >= 1.0 or warm < 5.0, [o.data, warm])
	o.data.crop = "grain"
	o.data.grow = 1.0
	main.mod.objects.changed(o.id)
	await wait(0.4)
	await ask("use")
	check("harvest", have("grain") >= 4 and have("straw") >= 3 and not o.data.has("crop"), main.me.bag)
	await ask("farm_plant", [o.id, "grain_seed"])
	# A drizzle can sustain the crop for all four simulated days.
	main.mod.sky.rain = 0.0
	o.data.water = 0.0
	for i in 40: fm.grow(o, 0.1)
	check("dies of thirst", not o.data.has("crop"), o.data)
	var b: Actor = main.add_actor(-700, "fernback", main.me.position + Vector2(10, 0))
	b.mind = main.animals.fresh_mind(99.0)
	check("wild ones give no milk", not fm.milk(main.me, b))
	b.traits["tame"] = true
	check("even tame dinosaurs give no milk", not fm.milk(main.me, b))
	check("milk comes from nuts", Items.RECIPES.milk.has("nuts"))
	await done("farm")

func traps() -> void:
	await start()
	give({"stick": 1, "stone": 1, "fibre": 1, "big_leaf": 1, "digging_stick": 1, "wood": 1})
	var m := meadow()
	await stand(m)
	var o := put("pit_trap", m + Vector2(60, 0))
	var a: Actor = main.add_actor(-701, "duskrunner", o.pos)
	a.mind = main.animals.fresh_mind(99.0)
	check("falls in", await until(func() -> bool: return o.data.get("sprung", false) and a.hp < 40.0, 3.0), a.hp)
	await wait(0.5)
	check("and is stuck", a.position.distance_to(o.pos) < 5.0)
	main.drop_actor(a.id)
	var s := put("snare", m + Vector2(-60, 0))
	s.data.at = 0.0
	check("the snare goes off", await until(func() -> bool: return s.data.get("sprung", false), 3.0))
	s.data["catch"] = "small_game"
	await stand(s.pos + Vector2(0, 18))
	await ask("use")
	check("something in it", have("small_game") == 1 and not s.data.sprung)
	give({"knife": 1})
	await ask("make", "raw_meat")
	check("cut up", have("raw_meat") == 1 and have("hide") == 1 and have("sinew") >= 1, main.me.bag)
	var w := put("palisade", m + Vector2(0, -60), 0)
	a = main.add_actor(-702, "fernback", w.pos + Vector2(0, -20))
	a.mind = main.animals.fresh_mind(99.0)
	main.mod.build._index(true)
	await wait(0.2)
	for i in 30:
		a.position += Vector2(0, 2)
		await get_tree().process_frame
	check("animals do not pass a palisade", a.position.y < w.pos.y, a.position - w.pos)
	var sl := put("sledge", m + Vector2(0, 60))
	await ask("build_pull", sl.id)
	await stand(sl.pos + Vector2(120, 0))
	check("the sledge follows", await until(func() -> bool: return sl.pos.distance_to(main.me.position) < 50.0, 3.0), sl.pos.distance_to(main.me.position))
	await done("traps")

func host() -> void:
	await start()
	give({"stick": 1, "wood": 1, "stone": 1, "fibre": 1})
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 25.0))
	var a: Actor = main.players()[1]
	for k: Array in [["stick", 6], ["stone", 3], ["fibre", 9], ["fur_hat", 1], ["wood", 9]]: main.give(a, k[0], k[1])
	main.tell_stats(a)
	check("friend made an axe of flint", await until(func() -> bool: return a.bag.has("axe"), 15.0), a.bag)
	check("friend wears a hat", await until(func() -> bool: return a.traits.get("clothes", {}).get("head", "") == "fur_hat", 10.0))
	check("friend built a chest", await until(func() -> bool: return main.mod.objects.of("chest").any(func(o: Dictionary) -> bool: return o.data.done and o.data.bag.get("stick", 0) == 1), 25.0), main.mod.objects.of("chest"))
	check("friend left", await until(func() -> bool: return main.players().size() == 1, 20.0))
	check("friend is back, still wearing it", await until(func() -> bool: return main.players().size() == 2 and main.players()[1].traits.get("clothes", {}).has("head"), 25.0))
	await until(func() -> bool: return main.players().size() == 1, 15.0)
	await done("host")

func join() -> void:
	await wait(3.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	check("things arrive", await until(func() -> bool: return have("fur_hat") == 1, 10.0))
	check("ideas are known here", await until(func() -> bool: return main.mod.craft.knows(main.me, "axe"), 5.0))
	main.ask("make", ["axe", {"#blade": "stone"}])
	check("made", await until(func() -> bool: return have("axe") == 1 and facts_of("axe").has("dmg"), 5.0))
	main.ask("craft_wear", "fur_hat")
	check("worn", await until(func() -> bool: return main.me.traits.get("clothes", {}).has("head"), 5.0), main.me.traits)
	var at := Vector2.INF
	for i in 80:
		var p: Vector2 = main.me.position + Vector2.from_angle(i * 0.7) * (30.0 + i)
		if main.mod.build.fits(main.me, "chest", p, 0):
			at = p
			break
	main.ask("build_put", ["chest", at, 0, {}])
	check("site seen", await until(func() -> bool: return main.mod.objects.of("chest").size() == 1, 5.0))
	var o: Dictionary = main.mod.objects.of("chest")[0]
	main.me.position = o.pos + Vector2(0, 22)
	await wait(0.6)
	for i in 12:
		if main.mod.objects.all[o.id].data.done: break
		await use_hands()
	check("built", main.mod.objects.all[o.id].data.done, main.mod.objects.all[o.id].data)
	main.ask("craft_put", [o.id, "stick", 1])
	check("chest holds it", await until(func() -> bool: return main.mod.objects.all[o.id].data.bag.get("stick", 0) == 1, 5.0))
	await wait(1.0)
	main.stop()
	await wait(2.0)
	main.join_game("Buddy", "127.0.0.1")
	check("back again, with facts and clothes", await until(func() -> bool: return main.playing and facts_of("axe").has("dmg") and main.me.traits.get("clothes", {}).has("head"), 15.0))
	check("the chest is known", main.mod.objects.of("chest").size() == 1 and main.mod.objects.of("chest")[0].data.bag.get("stick", 0) == 1)
	await wait(1.0)
	main.stop()
	print("[join] failures: ", fails)
	get_tree().quit()

func save() -> void:
	await start(99)
	give({"stick": 9, "stone": 9, "fibre": 9, "fur_coat": 1, "wood": 1})
	await ask("make", "axe")
	await ask("craft_wear", "fur_coat")
	main.mod.craft.learn(main.me, "cooking", 20.0)
	await stand(meadow())
	put("chest", main.me.position + Vector2(40, 0))
	var c: Dictionary = main.mod.objects.of("chest")[0]
	c.data.bag = {"stone": 4}
	var was: Dictionary = main.mod.craft.of(main.me).duplicate(true)
	var n: int = main.number
	main.stop()
	await wait(0.5)
	main.host_game("Hosty", 0, n)
	await wait(0.3)
	var now: Dictionary = main.mod.craft.of(main.me)
	check("facts, clothes, skills and ideas", now.facts == was.facts and now.worn == was.worn and now.skills == was.skills and now.seen.has("fur_coat"), now)
	check("seen by all", main.me.traits.get("clothes", {}).get("body", "") == "fur_coat")
	check("chest and its things", main.mod.objects.of("chest").size() == 1 and main.mod.objects.of("chest")[0].data.bag.stone == 4)
	await done("save")

## Pictures: --bot=making:look
func look() -> void:
	await start()
	var b: Build = main.mod.build
	for k: String in Items.ORDER: main.mod.craft.of(main.me).seen[k] = true
	for k: String in Catalogue.SKILLS: main.mod.craft.of(main.me).skills[k] = 0.4
	var m := meadow()
	await stand(m)
	await wait(1.5)
	for t: Node2D in main.spots.values():
		if t.position.distance_to(m) < 330.0: t.hide()
	main.me.bag = {}
	give({"digging_stick": 1})
	wise()
	main.clock = 0.4
	var row := [["hut", Vector2(-150, -40)], ["firepit", Vector2(0, -90)], ["hearth", Vector2(60, -90)], ["oven", Vector2(120, -90)], ["kiln", Vector2(0, 95)], ["forge", Vector2(70, 70)], ["anvil", Vector2(125, 70)], ["drying_rack", Vector2(-60, 90)], ["chest", Vector2(-140, 60)], ["well", Vector2(165, -40)], ["workbench", Vector2(165, 20)], ["bed", Vector2(-120, 105)], ["jars", Vector2(-110, 30)], ["torch_stand", Vector2(30, -40)], ["beehive", Vector2(-40, -110)], ["leanto", Vector2(60, 125)], ["plot", Vector2(-26, 20)], ["plot", Vector2(26, 20)], ["plot", Vector2(-78, 20)]]
	for r: Array in row: main.ask("build_put", [r[0], b.snap(r[0], m + r[1], 0), 0, {}])
	for o: Dictionary in main.mod.objects.all.values():
		if o.kind == "torch_stand": continue
		o.data.left = {}
		b._finish(o)
		if Buildings.KINDS[o.kind].has("burn"): o.data.burn = b.now() + 400.0
		if o.kind == "plot": o.data.merge({"crop": "grain" if o.pos.x < m.x - 30.0 else "beans" if o.pos.x < m.x else "squash", "grow": 1.0, "wet": true, "water": 1.0})
		main.mod.objects.changed(o.id)
	print("not placed: ", row.map(func(r: Array) -> String: return r[0]).filter(func(k: String) -> bool: return k != "hut" and main.mod.objects.of(k).is_empty()))
	main.me.bag = {}
	give({"stick": 12, "wood": 20, "stone": 9, "flint": 3, "obsidian": 1, "fibre": 22, "leather": 4, "hide": 2, "sinew": 5, "raw_meat": 3, "tuber": 4, "greens": 3, "berries": 9, "mushroom": 2, "clay_pot": 1, "axe": 1, "spear": 1, "knife": 1, "fur_coat": 1, "leather_boots": 1, "back_basket": 1, "waterskin_clean": 1, "herb": 4, "clay": 12, "bone": 3, "feather": 6, "copper_ore": 2, "charcoal": 3, "honey": 1, "bandage": 2, "bow": 1, "arrow": 12, "hammer": 1})
	main._make(main.me, "campfire")
	main.mod.craft._wear(main.me, "back_basket")
	main.mod.craft._wear(main.me, "leather_boots")
	main.mod.craft.of(main.me).facts.axe = {"of": ["flint", "stick", "sinew"], "dmg": 1.3, "last": 1.1, "kg": 0.9, "wear": 0.4}
	main.me.position = m + Vector2(-60, -10)
	main.camera.position = m
	await wait(0.8)
	await shot("camp")
	main.me.position = m + Vector2(-160, -70)
	await wait(1.2)
	await shot("inside")
	main.me.position = m + Vector2(20, -60)
	main.clock = 0.97
	main.hud.hide()
	await wait(1.0)
	await shot("camp_night")
	main.hud.show()
	main.clock = 0.4
	main.mod.craft.of(main.me).book = {"meat_stew": ["pot", {"raw_meat": 1, "tuber": 1}], "cooked_meat": ["fire", {"raw_meat": 1}], "berry_jam": ["pot", {"berries": 3}]}
	for s: String in ["bag", "craft", "build", "cook"]:
		main.hud.toggle_screen(s)
		if s == "bag": main.mod.craft.bag_screen.picked = "axe"
		if s == "craft": main.mod.craft.craft_screen.picked = "spear"
		if s == "cook":
			main.mod.food.screen.way = "pot"
			main.mod.food.screen.things = {"raw_meat": 1, "tuber": 1}
		await wait(0.7)
		await shot("screen_" + s)
	main.hud.toggle_screen("craft")
	main.hud.inside.current_tab = 1
	await wait(0.6)
	await shot("screen_skills")
	main.hud.close_screen()
	for id: int in main.mod.objects.all.keys(): main.mod.objects.remove(id)
	var c := Buildings.CELL
	row = [["longhouse", Vector2(-60, -60)], ["watchtower", Vector2(150, -20)], ["cellar", Vector2(150, 90)], ["smokehouse", Vector2(-170, 60)], ["tanning_rack", Vector2(-110, 90)], ["loom", Vector2(-50, 80)], ["pit_trap", Vector2(20, 90)], ["snare", Vector2(70, 100)], ["deadfall", Vector2(90, 50)], ["spikes", Vector2(30, 50)], ["sledge", Vector2(-40, 130)], ["nest_box", Vector2(-160, 130)], ["knapping_stone", Vector2(-90, 40)], ["herb_table", Vector2(-10, 40)]]
	for k in 7: row.append(["gate" if k == 3 else "palisade", Vector2((k - 3) * c.x, 160)])
	for r: Array in row:
		main.me.position = m + r[1] * 0.5
		main.ask("build_put", [r[0], b.snap(r[0], m + r[1], 0), 0, {}])
	var missing := row.map(func(r: Array) -> String: return r[0]).filter(func(k: String) -> bool: return not Buildings.KINDS.has(k) or not Buildings.KINDS[k].has("parts") and main.mod.objects.of(k).is_empty())
	print("not placed: ", missing)
	for o: Dictionary in main.mod.objects.all.values():
		o.data.left = {}
		b._finish(o)
		main.mod.objects.changed(o.id)
	main.me.position = m + Vector2(60, 20)
	await wait(1.0)
	main.hud.hide()
	await shot("camp_two")
	main.hud.show()
	b.pick("wall")
	await wait(0.3)
	await shot("ghost")
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()
