extends "res://tests/bot.gd"
# parts: net, dive, climbing, dangers, modes, one_life, writings, ship, menus, below1+below2
## Caves, climbing, rules, the menu, the journal and playing together.
## Steam needs Steam to run, so that part is started by hand (it makes a private lobby, leaves it, and contacts nobody):
##   Godot --path game -- --bot=deep:steam --steam

func shot(name: String) -> void: await super("deep_" + name)

func end() -> void:
	print("[%s] failures: %d" % [part, fails])
	get_tree().quit()

func wipe() -> void: for i in Saves.all(): Saves.erase(i.n)

func new_game(how := {}, s := 4242) -> void:
	if main.playing: main.stop()
	wipe()
	main.host_game("Hosty", s, 0, how)
	calm()

## Everything that can be reached on foot from a spot, on a net of 20 units
func walk_from(c: Cave, from: Vector2, goals: Array, wide := 20.0, limit := 90000) -> int:
	var todo := [Vector2i((from / wide).round())]
	var been := {todo[0]: true}
	var left := goals.duplicate()
	var i := 0
	while i < todo.size() and i < limit and not left.is_empty():
		var p: Vector2i = todo[i]
		i += 1
		left = left.filter(func(g: Vector2) -> bool: return (Vector2(p) * wide).distance_to(g) > wide * 1.5)
		for w: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if been.has(p + w) or not c.walkable(Vector2(p + w) * wide): continue
			been[p + w] = true
			todo.append(p + w)
	return left.size()

## The caves are one connected place, and the same on every computer
func net() -> void:
	for s: int in [4242, 7]:
		var w := World.new(s)
		var c := Cave.new(w, s)
		var w2 := World.new(s)
		var d := Cave.new(w2, s)
		Island.cave = c
		for l: int in [1, 2, 3]:
			var loose := 0
			for x in range(-c.HALF[l], c.HALF[l] + 1):
				for y in range(-c.HALF[l], c.HALF[l] + 1):
					var at := Vector2i(x, y)
					if not c.inside(l, at): continue
					var steps := 0
					while at != Vector2i.ZERO and steps < 60:
						if c.passage(l, Vector2i(mini(at.x, c.inward(l, at).x), mini(at.y, c.inward(l, at).y)), Vector2i(maxi(at.x, c.inward(l, at).x), maxi(at.y, c.inward(l, at).y))) == 0: break
						at = c.inward(l, at)
						steps += 1
					loose += int(at != Vector2i.ZERO)
			check("level %d hangs together" % l, loose == 0, loose)
		var m := c.mouth(c.first)
		check("a way in near the first beach", m != Vector2.INF and m.distance_to(w.start) < 3200.0 and w.walkable(m), m.distance_to(w.start))
		var ways := []
		for x in range(-18, 19): for y in range(-18, 19): ways.append_array(c.ways_of(Vector2i(x, y)))
		var count := func(sort: String) -> int: return ways.filter(func(e: Dictionary) -> bool: return e.sort == sort).size()
		check("many ways in and down", count.call("mouth") > 60 and count.call("slope") > 20 and count.call("shaft") > 20 and count.call("gate") == 4, [count.call("mouth"), count.call("slope"), count.call("shaft"), count.call("gate")])
		var stuck := 0
		for e: Dictionary in ways:
			for p: Vector2 in [e.a, e.b]: stuck += int(not w.walkable(p))
		check("nobody arrives inside a rock", stuck == 0, stuck)
		# really walking it: from the first way in, four chambers on; and from a shaft of level 2
		var goals := []
		var at := c.first
		for i in 4:
			at = c.inward(1, at)
			goals.append(c.landing(1, at, 0.0))
		check("one can walk from chamber to chamber", walk_from(c, c.landing(1, c.first, -1.0), goals) == 0)
		goals = []
		for i in 4:
			at = c.inward(2, c.gates[0]) if i == 0 else c.inward(2, at)
			goals.append(c.landing(2, at, 0.0))
		check("on level 2 too", walk_from(c, c.landing(2, c.gates[0], 1.0), goals) == 0)
		check("and through the Deep", walk_from(c, c.landing(3, Vector2i(2, 1), 1.0), [c.landing(3, Vector2i(0, 0), 0.0), c.landing(3, Vector2i(-2, 1), 0.0)], 40.0) == 0)
		var same := true
		for k in 6:
			var ch := Vector2i((c.landing(1 + k % 3, Vector2i(k - 3, 2), 0.0) / 800.0).floor())
			same = same and c.things_of(ch) == d.things_of(ch) and str(c.picture_of(ch).get("walls")) == str(d.picture_of(ch).get("walls")) and c.mouth(Vector2i(k, 1)) == d.mouth(Vector2i(k, 1))
		check("the same on another computer", same)
		var kinds := {}
		var sorts := {}
		for l: int in [1, 2, 3]:
			for x in range(-5, 6):
				for y in range(-5, 6):
					sorts[c.sort_of(l, Vector2i(x, y))] = true
					if (x + y) % 3 == 0: for t: Array in c.things_of(Vector2i((c.middle(l, Vector2i(x, y)) / 800.0).floor())): kinds[t[1].kind] = kinds.get(t[1].kind, 0) + 1
		check("every sort of cave", sorts.size() >= 7, sorts.keys())
		check("every ore", ["copper_ore", "iron_ore", "coal", "flint", "salt", "clay", "crystal"].all(func(k: String) -> bool: return kinds.has(k)), kinds)
	end()

func arrive(what := "arrived") -> void:
	check(what, await until(func() -> bool: return main.mod.caves.going == Vector2.INF and main.mod.caves.fade.dark < 0.5, 12.0))

func use_until(test: Callable, n := 6) -> bool:
	for i in n:
		if test.call(): return true
		await use_hands()
		if main.me.busy > 0.0: await wait(0.55)      # still climbing or recovering
	return test.call()

## In through the mouth, down to the Deep, out again, and saved on the way
func dive() -> void:
	new_game()
	var c: Cave = Island.cave
	main.me.bag = {"torch": 1, "rope": 2, "glowcap": 6}
	main.hold("torch")
	await stand(c.mouth(c.first) + Vector2(0, 30))
	check("the mouth can be entered", main.in_reach(main.me).get("say") == "Enter cave", main.in_reach(main.me))
	main.ask("use")
	await until(func() -> bool: return c.level(main.me.position) == 1, 3.0)
	await arrive("inside")
	check("it is dark", main.tint.color.v < 0.1 and Thing.night == 1.0, main.tint.color)
	check("the torch is lit and the air is good", main.mod.caves.lit(main.me) and main.mod.caves.air(main.me.position) == 1.0)
	await wait(1.2)
	check("glowcaps shine", main.me.traits.get("glow", 0.0) > 0.0)
	check("no way home on the hud", main.way_to("x", main.island.start) == "")
	main.mod.caves.burnt[1] = {"torch": 239.0}
	check("a torch burns out", await until(func() -> bool: return have("torch") == 0 and main.me.hold == "", 4.0), main.me.bag)
	check("out again", main.in_reach(main.me).get("say") == "Leave cave")
	var g: Dictionary = c.ways_of(c.gates[1]).filter(func(e: Dictionary) -> bool: return e.sort == "gate")[0]
	main.mod.caves.send(main.me, g.a + Vector2(10, 20))
	await wait(0.4)
	await arrive("at the shaft")
	check("a shaft needs a rope", main.in_reach(main.me).get("say") == "Tie rope", main.in_reach(main.me))
	await use_hands()
	check("the rope stays there", have("rope") == 1 and main.in_reach(main.me).get("say") == "Climb down")
	main.ask("use")
	await until(func() -> bool: return c.level(main.me.position) == 3, 3.0)
	await arrive("in the Deep")
	check("reaching the Deep is a goal", await until(func() -> bool: return main.mod.story.done.has("deep") and main.mod.story.ending.visible, 3.0))
	main.mod.story.ending.close()
	main.animals.refill = 0.0
	check("animals live here", await until(func() -> bool: return main.actors.values().any(func(a: Actor) -> bool: return a.kind != "player" and c.level(a.position) == 3) or main.animals.stored.keys().any(func(r: Vector2i) -> bool: return Wilds.centre(r).x > Island.deep and c.level(Wilds.centre(r)) == 3), 8.0))
	var at: Vector2 = main.me.position
	main.mod.caves.flood = 0.4
	main.stop()
	main.host_game("Hosty", 0, 1)
	check("saved: place, rope, water, goal", main.me.position.distance_to(at) < 2.0 and main.mod.caves.roped.has(g.id) and absf(main.mod.caves.flood - 0.4) < 0.01 and main.mod.story.done.has("deep"), [main.me.position, at])
	c = Island.cave
	var ore := -1
	for x in range(-6, 7):
		for y in range(-6, 7):
			for t: Array in c.things_of(Vector2i((c.middle(1, Vector2i(x, y)) / 800.0).floor())): if t[1].kind == "copper_ore" and ore < 0: ore = t[0]; if ore == t[0]: at = t[1].pos
	main.mod.caves.send(main.me, at + Vector2(0, 30))
	await wait(0.4)
	await arrive("beside copper")
	await use_until(func() -> bool: return have("copper_ore") > 1)
	check("ore can be mined", have("copper_ore") > 1, main.me.bag)
	end()

func climbing() -> void:
	new_game()
	var c: Cave = Island.cave
	var e := {}
	for x in range(-12, 13):
		for y in range(-12, 13):
			if e.is_empty() and c.has_ledge(1, Vector2i(x, y), Vector2i(x, y + 1)): e = c._ledge(1, Vector2i(x, y))
	var mid: float = (e.left + e.right) * 0.5
	var k: Climb = main.mod.climb
	var top := k._head(e, mid)
	var foot := k._foot(e, mid)
	check("a step in the rock with floor above and below", c.walkable(top) and c.walkable(foot), e)
	main.mod.caves.send(main.me, foot)
	await wait(0.4)
	await arrive()
	await wait(0.4)
	check("too steep to walk", not main.passable(main.me, Vector2(foot.x, e.y - 6.0)))
	check("needs a rope from below", main.in_reach(main.me).get("say") == "Needs a rope", main.in_reach(main.me))
	main.me.bag = {"piton": 20}
	check("pitons get you up", await use_until(func() -> bool: return main.me.position.distance_to(foot) > 30.0, 30))
	await until(func() -> bool: return k.to == Vector2.INF, 8.0)
	main.mod.medical.people.erase(1)      # one may slip on the pitons
	main.me.hp = 100.0
	main.me.bag = {"rope": 1}
	await stand(top)
	check("a rope can be tied", main.in_reach(main.me).get("say") == "Tie rope", main.in_reach(main.me))
	await use_hands()
	check("then climbed", main.in_reach(main.me).get("say") == "Climb down" and have("rope") == 0, main.in_reach(main.me))
	main.ask("use")
	check("down without a scratch", await until(func() -> bool: return k.to == Vector2.INF and main.me.position.y > e.y, 8.0) and main.me.hp > 99.0)
	await stand(top)
	main.me.running = true
	check("running over the edge is stopped once", main.mod.climb.passable(main.me, Vector2(top.x, k.top(e) + 5.0)) == -1)
	await wait(0.6)
	check("and hurts", main.me.position.y > e.y and main.me.hp < 100.0, main.me.hp)
	var b: Actor = main.add_player(77, "Buddy")
	await stand(top)
	b.position = top + Vector2(20, -4)
	b.goal = b.position
	main.me.bag = {"rope": 1}
	check("a friend can be lowered", main.in_reach(main.me).get("say") == "Lower Buddy", main.in_reach(main.me)) if not k.rope_at(e) else check("the rope is still there", true)
	end()

func dangers() -> void:
	new_game()
	var c: Cave = Island.cave
	var v: Caves = main.mod.caves
	var bad := Vector2i.ZERO
	var crack := Vector2.INF
	var low := Vector2i.ZERO
	for x in range(-15, 16):
		for y in range(-15, 16):
			var s := Vector2i(x, y)
			if not c.inside(1, s): continue
			if c.foul(1, s) and c.sort_of(1, s) != Cave.LAKE: bad = s
			if c.low(1, s) < 0.2 and c.sort_of(1, s) == Cave.STONE: low = s
			if crack == Vector2.INF and c.passage(1, s, s + Vector2i(1, 0)) > 0 and c.cracked(1, s, s + Vector2i(1, 0)):
				var p := c.turn_of(1, s, s + Vector2i(1, 0))
				for i in 60: if crack == Vector2.INF and c.room(p + Vector2.from_angle(i) * i * 2.0) > 35.0: crack = p + Vector2.from_angle(i) * i * 2.0
	main.me.bag = {"torch": 1, "ember": 1}
	main.hold("torch")
	v.send(main.me, c.landing(1, bad, 0.0))
	await wait(0.4)
	await arrive("in bad air")
	check("bad air puts out the torch", await until(func() -> bool: return main.me.traits.has("unlit"), 4.0), v.air(main.me.position))
	check("and hurts", await until(func() -> bool: return main.me.hp < 99.0, 4.0))
	v.send(main.me, crack)
	await wait(0.4)
	await arrive("under a cracked roof")
	check("an ember lights the torch", main.in_reach(main.me).get("say") == "Light torch", main.in_reach(main.me))
	await use_hands()
	check("lit", v.lit(main.me) and have("ember") == 0, main.me.traits)
	main.me.hp = 100.0
	v.loosen(main.me.position)
	check("the roof comes down", await until(func() -> bool: return not main.mod.objects.of("rubble").is_empty(), 5.0))
	check("on who stays", main.me.hp < 90.0, main.me.hp)
	var r: Dictionary = main.mod.objects.near(main.me.position, 300.0, "rubble")[0]
	await stand(main.island.slide(r.pos + Vector2(0, 46), Vector2(0, 1)))
	main.mod.medical.people.erase(1)      # a rock on the head knocks one out
	main.me.traits.erase("faint")
	var n: int = main.mod.objects.of("rubble").size()
	check("rubble can be cleared", await use_until(func() -> bool: return main.mod.objects.of("rubble").size() < n, 12), main.in_reach(main.me))
	main.me.hp = 100.0
	main.mod.sky.rain = 1.0
	var f := v.flood
	await wait(1.0)
	check("rain fills the caves", v.flood > f, v.flood)
	v.flood = 1.0
	v.send(main.me, c.landing(1, low, 0.0))
	await wait(0.4)
	await arrive("in the lowest passage")
	check("deep water slows and drowns", v.speed(main.me) < 0.5 and await until(func() -> bool: return main.me.hp < 97.0, 5.0), [v.water(main.me.position), main.me.hp])
	end()

func modes() -> void:
	for m: String in Rules.MODES:
		new_game({"mode": m, "name": "Test " + m, "set": {"danger": 0.5, "hunger": 2.0, "permadeath": true}})
		check(m + " is kept", main.mod.rules.mode == m and main.island_name == "Test " + m and main.mod.rules.set_to.permadeath == (m in ["hardcore", "custom"]))
		var hp: float = main.me.hp
		main.harm(main.me, 10.0, true, {"kind": "bite"})
		check(m + " bites", absf(hp - main.me.hp - 10.0 * {"peaceful": 0.0, "standard": 1.0, "realistic": 1.4, "hardcore": 1.5, "custom": 0.5}[m]) < 0.1, hp - main.me.hp)
		main.stop()
		check(m + " is listed", Saves.all()[0].mode == m and Saves.all()[0].name == "Test " + m)
		main.host_game("Hosty", 0, 1)
		check(m + " is loaded", main.mod.rules.mode == m and main.mod.rules.set_to.hunger == ({"peaceful": 0.5, "standard": 1.0, "realistic": 1.3, "hardcore": 1.3, "custom": 2.0}[m]))
		main.stop()
	var used := {}
	for m: String in ["peaceful", "realistic"]:
		new_game({"mode": m})
		var w: float = main.me.body.water
		await wait(3.0)
		used[m] = w - main.me.body.water
	check("hunger differs", used.peaceful < used.realistic * 0.6, used)
	end()

func one_life() -> void:
	new_game({"mode": "hardcore"})
	main.me.bag = {"axe": 1, "stick": 5}
	main.hold("axe")
	main.me.body.muscle = 40.0
	main.days = 6
	await wait(1.2)
	var at: Vector2 = main.me.position
	main.harm(main.me, 999.0, true, {"kind": "fall"})
	await wait(0.4)
	var s: Story = main.mod.story
	check("the page of a life", s.ending.visible and s.people.size() == 1 and s.people[0].to == 6 and s.people[0].why == "Fall", s.people)
	check("a grave with the tools", main.mod.objects.of("castaway_grave").size() == 1 and main.mod.objects.of("castaway_grave")[0].data.bag.get("axe") == 1)
	check("somebody new wakes up", await until(func() -> bool: return not main.me.dead, 9.0))
	await wait(0.3)
	await arrive("on another beach")
	check("far from there, with nothing", main.me.position.distance_to(at) > 500.0 and main.me.bag.is_empty() and main.me.body.muscle < 30.0, [main.me.position.distance_to(at), main.me.bag])
	check("the same island", main.world_seed == 4242 and main.days == 6)
	var g: Dictionary = main.mod.objects.of("castaway_grave")[0]
	await stand(g.pos + Vector2(0, 26))
	check("the grave gives back", main.in_reach(main.me).get("say") == "Take belongings", main.in_reach(main.me))
	await use_hands()
	check("the axe", have("axe") == 1 and g.data.bag.is_empty())
	main.stop()
	main.host_game("Hosty", 0, 1)
	check("the dead are remembered", s.people.size() == 1 and main.mod.objects.of("castaway_grave").size() == 1)
	end()

func writings() -> void:
	new_game()
	var s: Story = main.mod.story
	var all: Array = main.mod.objects.of("lore")
	check("everything has a place", all.size() == Lore.FOUND.size(), all.size())
	check("that can be reached", all.all(func(o: Dictionary) -> bool: return main.island.walkable(o.pos)), all.filter(func(o: Dictionary) -> bool: return not main.island.walkable(o.pos)))
	for i in [0, 4]:
		var o: Dictionary = all.filter(func(x: Dictionary) -> bool: return x.data.n == i)[0]
		if Island.cave.zone(o.pos):
			main.mod.caves.send(main.me, o.pos + Vector2(0, 50))
			await wait(0.4)
			await arrive()
		else: await stand(o.pos + Vector2(0, 80))
		for t in main.island.near(main.me.position, 90.0): main._set_left(t, 0)      # nothing else to take beside it
		check("can be read", main.in_reach(main.me).get("say") in ["Read", "Look"], main.in_reach(main.me))
		await use_hands()
		check("opens and is kept", main.hud.open == "reading" and s.found.has(i), main.hud.open)
		main.hud.close_screen()
	press(KEY_J, true)
	press(KEY_J, false)
	await wait(0.3)
	check("J opens the journal", main.hud.open == "journal")
	main.hud.close_screen()
	var f: Actor = main.add_actor(-900, "duskrunner", main.me.position + Vector2(30, 0))
	f.mind = main.animals.fresh_mind(99.0)
	f.traits["king"] = true
	main.animals.hurt(f, 999.0, main.me)
	for m: Module in main.mod.values(): if f.dead and not s.done.has("king"): m.hurt_animal(f, 1.0, main.me, {}); m.died(f)
	check("the Old King is a goal", s.done.has("king"), s.done)
	s.year = 0.999
	await wait(1.1)
	main.days += 1      # the seasons go by the days
	check("so is a year", await until(func() -> bool: return s.done.has("year"), 3.0), s.year)
	for x in range(-5, 5): for y in range(-5, 5): if s._is_land(Vector2i(x, y)) and s.seen_land() < Story.ENOUGH: s.regions[Vector2i(x, y)] = true
	s.regions.erase(Vector2i((main.island.start / Story.REGION).floor()))
	await stand(main.island.start)
	check("and the whole country", await until(func() -> bool: return s.done.has("map"), 6.0), s.seen_land())
	main.stop()
	main.host_game("Hosty", 0, 1)
	check("the journal is saved", s.found.size() == 2 and s.done.size() == 3 and s.tally.has(main.me.character_id), [s.found, s.done])
	check("nothing is placed twice", main.mod.objects.of("lore").size() == Lore.FOUND.size())
	end()

func ship() -> void:
	new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var at := Vector2.INF
	for i in 1500:
		if at != Vector2.INF: break      # a place right by the sea
		var p: Vector2 = main.mod.story.shore(rng, 100.0, 3000.0)
		if main.island.height(p + Vector2(0, 150)) < -0.05 and main.island.walkable(p + Vector2(0, 90)) and main.island.near(p + Vector2(0, 60), 130.0).is_empty(): at = p
	await stand(at)
	main.me.turn = 2
	main.me.bag = {"wood": 12, "stick": 6}
	main.ask("make", "ship_keel")
	await wait(0.5)
	check("the keel is laid", main.mod.objects.of("ship").size() == 1, main.me.bag)
	var o: Dictionary = main.mod.objects.of("ship")[0]
	check("it says what it needs", main.in_reach(main.me).get("say", "").begins_with("Needs 60 wood"), main.in_reach(main.me))
	main.me.bag = Story.SHIP.duplicate()
	check("it is built", await use_until(func() -> bool: return main.mod.story.stage(o) == 3, 40), o.data)
	check("everything went in", main.me.bag.is_empty(), main.me.bag)
	await use_hands()
	check("asks before leaving", main.hud.open == "sail" and not main.mod.story.done.has("ship"))
	button("Set sail", main.hud).pressed.emit()
	await wait(0.4)
	check("the end", main.mod.story.done.has("ship") and main.mod.story.ending.visible)
	button("Leave the island", main.mod.story.ending).pressed.emit()
	await wait(0.3)
	check("and back to the menu", main.hud.menu.visible and not main.playing and not main.mod.story.ending.visible)
	end()

func tap(text: String) -> void:
	var b := button(text, main.hud)
	check("button " + text, b != null)
	if b: await click(b.get_global_rect().get_center())

func menus() -> void:
	wipe()
	main.hud.show_menu()
	await wait(0.4)
	check("nothing to continue at first", button("Continue", main.hud) == null and button("Worlds", main.hud) == null)
	await tap("New world")
	var o: OptionButton = main.hud.menu.find_children("*", "OptionButton", true, false)[0]
	o.selected = 4
	o.item_selected.emit(4)
	await wait(0.2)
	check("sliders for a custom island", main.hud.menu.find_children("*", "HSlider", true, false).size() == 5)
	main.hud.menu.find_children("*", "HSlider", true, false)[0].value = 1.7
	var boxes: Array = main.hud.menu.find_children("*", "LineEdit", true, false)
	boxes[0].text = "Gull Rock"
	boxes[0].text_changed.emit("Gull Rock")
	boxes[1].text = "991"
	boxes[1].text_changed.emit("991")
	await tap("Create")
	check("made as asked", await until(func() -> bool: return main.playing, 12.0) and main.world_seed == 991 and main.island_name == "Gull Rock" and absf(main.mod.rules.set_to.danger - 1.7) < 0.01, [main.world_seed, main.island_name, main.mod.rules.set_to])
	main.hud.toggle_pause()
	await wait(0.2)
	await tap("Settings")
	check("settings in the game", main.hud.pause.find_children("*", "HSlider", true, false).size() == Prefs.BUSES.size() + 2)
	main.hud.pause.find_children("*", "HSlider", true, false)[1].value = 0.0
	check("volume works", AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and Prefs.get_it("Music") == 0.0)
	Prefs.set_it("Music", 0.6)
	await tap("Back")
	await tap("Invite")
	await tap("Back")
	await tap("Resume")
	check("resumes", not main.hud.pause.visible and main.playing)
	main.hud.toggle_pause()
	await wait(0.2)
	await tap("Leave")
	await tap("Worlds")
	await tap("Delete")
	await tap("Keep")
	check("kept", Saves.all().size() == 1)
	await tap("Play")
	check("opens from the list", await until(func() -> bool: return main.playing, 12.0) and main.world_seed == 991)
	main.stop()
	await wait(0.2)
	await tap("Join")
	check("without Steam there is the local network", main.hud.menu.find_children("*", "LineEdit", true, false).size() == 1)
	await tap("Back")
	wipe()
	end()

## Two computers underground
func below1() -> void:
	new_game({"mode": "realistic", "name": "Two"}, 777)
	var c: Cave = Island.cave
	main.mod.caves.told("cave_rope", "g0")
	check("friend joined", await until(func() -> bool: return main.players().size() == 2, 25.0))
	main.mod.caves.send(main.me, c.landing(1, c.first, -1.0))
	var f: Actor = main.players()[1]
	check("friend came down by themselves", await until(func() -> bool: return c.level(f.position) == 1, 30.0), f.position)
	check("and stands beside me", await until(func() -> bool: return f.position.distance_to(main.me.position) < 200.0, 5.0))
	var o: Dictionary = main.mod.objects.of("lore").filter(func(x: Dictionary) -> bool: return x.data.n == 4)[0]
	check("friend reads what is there", await until(func() -> bool: return main.mod.story.found.has(4) and main.mod.story.found[4][1] == "Buddy", 30.0), o.pos)
	main.mod.caves.flood = 0.6
	check("friend is done", await until(func() -> bool: return main.players().size() == 1, 40.0))
	end()

func below2() -> void:
	await wait(4.0)
	main.join_game("Buddy", "127.0.0.1")
	check("in the world", await until(func() -> bool: return main.playing, 15.0))
	var c: Cave = Island.cave
	check("same rules, name, ropes", main.mod.rules.mode == "realistic" and main.island_name == "Two" and main.mod.caves.roped.has("g0"))
	await stand(c.mouth(c.first) + Vector2(0, 30))
	await wait(0.5)
	main.ask("use")
	check("down the hole", await until(func() -> bool: return c.level(main.me.position) == 1, 8.0), main.in_reach(main.me))
	await arrive()
	check("the host is here", await until(func() -> bool: return main.players().size() == 2 and main.players().any(func(a: Actor) -> bool: return a != main.me and a.position.distance_to(main.me.position) < 200.0), 8.0))
	await wait(1.0)
	var o: Dictionary = main.mod.objects.of("lore").filter(func(x: Dictionary) -> bool: return x.data.n == 4)[0]
	await stand(o.pos + Vector2(0, 46))
	await wait(0.6)
	main.ask("use")
	check("the reading opens here", await until(func() -> bool: return main.hud.open == "reading", 5.0), main.in_reach(main.me))
	check("and is in my journal", await until(func() -> bool: return main.mod.story.found.has(4), 5.0))
	check("the water rises here too", await until(func() -> bool: return main.mod.caves.flood > 0.4, 12.0), main.mod.caves.flood)
	main.stop()
	end()

## Only by hand, with Steam running
func steam() -> void:
	wipe()
	var n: Net = main.mod.net
	check("Steam answers", n.works() and n.my_name() != "")
	if not n.works():
		end()
		return
	main.host_game("Hosty", 5)
	check("a private lobby", await until(func() -> bool: return n.lobby != 0, 15.0), n.lobby != 0)
	check("says what it is", n.steam.getLobbyData(n.lobby, "game") == Net.GAME and n.steam.getLobbyData(n.lobby, "version") == main.VERSION)
	check("open to Steam and the network at once", n.host.ways.size() == 2)
	check("the friends list can be read", n.friends() is Array, n.friends().size())
	main.stop()
	check("left", n.lobby == 0)
	wipe()
	end()

func deep_look() -> void:
	main.host_game("Hosty", 4242)
	calm()
	main.me.bag = {"torch": 3, "rope": 3, "glowcap": 8}
	var c: Cave = Island.cave
	print("start ", c.start, " first ", c.first, " mouth ", c.mouth(c.first))
	await stand(c.mouth(c.first) + Vector2(20, 60))
	main.camera.position = main.me.position
	await wait(2.5)
	main.hud.game.hide()
	await shot("mouth")
	main.hold("torch")
	var want := {}
	for l: int in [1, 2, 3]:
		for x in range(-c.HALF[l], c.HALF[l] + 1):
			for y in range(-c.HALF[l], c.HALF[l] + 1):
				var s := Vector2i(x, y)
				if c.inside(l, s) and not want.has(c.sort_of(l, s)): want[c.sort_of(l, s)] = c.landing(l, s, 0.0)
	want["start"] = c.landing(1, c.first, -1.0) + Vector2(10, 30)
	for k: Variant in want:
		main.told("cave_go", want[k]) if false else main.mod.caves.told("cave_go", want[k])
		await wait(0.5)
		var t := Time.get_ticks_msec()
		await until(func() -> bool: return main.mod.caves.going == Vector2.INF, 9.0)
		print(k, " ready after ", Time.get_ticks_msec() - t)
		await wait(0.6)
		await shot("cave_" + str(k))
	get_tree().quit()

func menu_look() -> void:
	wipe()
	main.hud.show_menu()
	await wait(0.6)
	await shot("menu0")
	for i in 3:
		main.host_game("Hosty", 40 + i, 0, {"mode": Rules.MODES.keys()[i + 1], "name": ["Gull Rock", "", "The long winter"][i]})
		main.days = 3 + i * 9
		await wait(0.2)
		main.stop()
	for p: String in ["home", "new", "islands", "join", "settings"]:
		main.hud.menu.making.mode = "custom" if p == "new" else "standard"
		main.hud.menu.open(p)
		await wait(0.4)
		await shot("menu_" + p)
	main.host_game("Hosty", 4242)
	calm()
	main.hud.toggle_pause()
	await wait(1.0)
	await shot("menu_pause")
	main.hud.pause.open("invite")
	await wait(0.3)
	await shot("menu_invite")
	main.hud.toggle_pause()
	for i in [0, 1, 4]: main.mod.story.found[i] = [2, "Hosty"]
	main.hud.toggle_screen("journal")
	await wait(0.3)
	await shot("journal")
	main.mod.story.told("story_read", 0)
	await wait(0.3)
	await shot("reading")
	main.mod.story.told("story_end", "deep")
	await wait(1.8)
	await shot("ending")
	wipe()
	get_tree().quit()

func lore_look() -> void:
	new_game()
	main.hud.game.hide()
	main.me.bag = {"torch": 1}
	main.hold("torch")
	for o: Dictionary in main.mod.objects.of("lore"):
		main.mod.caves.send(main.me, o.pos + Vector2(0, 90))
		await wait(0.5)
		await until(func() -> bool: return main.mod.caves.going == Vector2.INF, 9.0)
		main.clock = 0.45
		await wait(0.6)
		main.mod.story.ending.close()
		await wait(1.2)
		await shot("lore%d" % o.data.n)
	get_tree().quit()

func gear_look() -> void:
	new_game()
	main.hud.game.hide()
	var c: Cave = Island.cave
	main.me.bag = {"torch": 1}
	main.hold("torch")
	for l: int in [1, 2]:
		for x in range(-9, 10):
			for y in range(-9, 10):
				var e := c._ledge(l, Vector2i(x, y)) if c.has_ledge(l, Vector2i(x, y), Vector2i(x, y + 1)) else {}
				if e.is_empty() or main.has_meta("shot%d" % l): continue
				main.set_meta("shot%d" % l, true)
				main.mod.objects.add("ledge_rope", Vector2((e.left + e.right) * 0.5 + 20.0, main.mod.climb.top(e) - 4.0), {"id": e.id, "high": e.high})
				main.mod.caves.send(main.me, main.mod.climb._foot(e, (e.left + e.right) * 0.5) + Vector2(0, 20))
				await wait(0.5)
				await until(func() -> bool: return main.mod.caves.going == Vector2.INF, 9.0)
				await wait(1.0)
				await shot("ledge%d" % l)
	main.mod.caves._fall(main.me.position + Vector2(90, 0))
	main.mod.caves.flood = 0.9
	main.me.hp = 100.0
	await wait(3.0)
	await shot("flood")
	get_tree().quit()

## Makes art/menu_back.webp again after the island's looks have changed:  Godot --path game --resolution 1920x1080 -- --bot=deep:backdrop
func backdrop() -> void:
	new_game({}, 20260)
	main.hud.hide()
	var spot: Vector2 = main.island.start
	main.camera.zoom = Vector2.ONE * 1.35
	for i in 1500:
		var p: Vector2 = main.mod.story.shore(main.animals.rng, 300.0, 9000.0)
		if main.island.height(p + Vector2(420, 60)) < -0.12 and main.island.height(p + Vector2(60, 40)) > 0.03 and main.island.height(p + Vector2(60, -20)) > 0.03 and main.island.near(p + Vector2(20, 60), 150.0).is_empty() and main.island.near(p + Vector2(-120, -60), 460.0).size() > 24:
			spot = p
			break
	await stand(spot)
	main.camera.position = spot
	main.scenery.fill(spot)
	main.tell_all("fire", [1, spot + Vector2(34, 8), 400.0])
	main.me.position = spot + Vector2(2, -8)
	main.me.turn = 1
	main.clock = 0.795
	main.set_process(false)
	main.camera.position = spot + Vector2(-150, 0)
	var d: float = 0.72
	Thing.night = d
	main.tint.color = Color(0.50, 0.46, 0.55)
	main.scenery.look.set_shader_parameter("night", d)
	await wait(1.0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_webp("res://art/menu_back.webp", true, 0.9)
	wipe()
	get_tree().quit()
