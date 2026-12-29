extends "res://tests/bot.gd"
# parts: residents, feeding, defence
## Host decisions, including creatures with a catalogue index beyond one byte.

var animals: Animals
var spot := Vector2.ZERO

func _start() -> void:
	main.host_game("Hosty", 4242)
	main.set_process(false)
	animals = main.animals
	animals.rng.seed = 55
	spot = main.me.position
	main.clock = 0.5
	main.me.dead = true
	for a: Actor in main.actors.values():
		if not a.person(): main.drop_actor(a.id)
	animals._count_all()

func _finish() -> void:
	main.stop()
	Saves.erase(main.number)
	print("[%s] failures: " % part, fails)
	get_tree().quit()

func _kind(name_of: String) -> String:
	for k: String in Species.ids:
		if Species.of(k).name == name_of: return k
	return ""

func residents() -> void:
	_start()
	animals.settle(spot, true)
	var nearby := 0
	for grazer: Actor in main.actors.values():
		if grazer.kind == "fernback" and grazer.position.distance_to(spot) < 800.0: nearby += 1
	check("starter herd is within sight of a new arrival", nearby >= 4, nearby)
	for a: Actor in main.actors.values():
		if not a.person(): main.drop_actor(a.id)
	animals._count_all()
	var possible := {}
	for slot: String in Species.ORDER:
		var kinds := Species.pool(slot)
		for i in kinds.size() * 12:      # each part of the world has its own
			var k := animals.resident(slot, spot + Vector2(i % 60, i / 60) * Wilds.province(slot))
			if Species.base(k) == slot: possible[k] = true
	check("nearly every kind lives somewhere", possible.size() > Species.ids.size() * 0.97, possible.size())
	var kind: String = Species.ids.back()
	var a := animals.make(kind, spot)
	var packed := animals.pack(a)
	animals.gone(a)
	animals.put_back(packed)
	check("saved species is unchanged", main.actors.values().any(func(b: Actor) -> bool: return b.kind == kind))
	var slot := Species.base(kind)
	animals.fewer(kind, spot, 0.4)
	check("relatives share carrying capacity", animals.count(slot, spot) == 1 and is_equal_approx(animals.people_of(slot, spot), 0.6))
	var tracks: Tracks = main.mod.tracks
	tracks.told("tracks", PackedInt32Array([17, Species.index[kind], 0, 0, 0, 0, 1, 100, -8]))
	check("track keeps the full identity", Species.index[kind] > 255 and tracks.all[17][0] == kind)
	# Exercise every feeding guild without drawing the whole catalogue at once.
	var animal := animals.make(kind, spot)
	var bad := []
	for k: String in Species.ids:
		animal.kind = k
		animal.hp = Species.of(k).hp
		animal.mind = animals.fresh_mind(-65.0)
		animal.mind.home = spot
		animal.traits.clear()
		animals.ready(animal)
		animals._think(animal, 0.35)
		if animal.mind.do == "" or not is_finite(animal.mind.pace) or animal.mind.loot.is_empty(): bad.append(k)
	check("every kind can make a feeding decision", bad.is_empty(), bad)
	_finish()

func feeding() -> void:
	_start()
	var pond: Vector3 = main.island.pond_near(spot)
	var water := Vector2(pond.x, pond.y)
	var fisher := animals.make("tidejaw", water)
	fisher.mind.full = 0.0
	animals._think(fisher, 0.3)
	check("a spinosaur fishes when alone", fisher.mind.do == "fish" and fisher.traits.get("pose") == 3)
	animals._think(fisher, 10.0)
	check("a fish is a meal", fisher.mind.full > 60.0)
	var diver := animals.make(_kind("Hesperornis regalis"), water)
	check("diver swims and cannot fly", animals._may(diver, water) and not animals._may(diver, spot) and not Species.of(diver.kind).has("flies"))
	var digger := animals.make(_kind("Shuvuuia deserti"), spot)
	main.clock = 0.95
	digger.mind.full = -80.0
	animals._think(digger, 0.3)
	check("insects take time to find", digger.mind.do == "forage" and digger.mind.full == -80.0)
	animals._think(digger, 6.0)
	check("it eats after foraging", digger.mind.full > -80.0)
	var tiny := animals.make(_kind("Microraptor gui"), spot)
	tiny.mind.full = -80.0
	animals._think(tiny, 0.3)
	check("small scavengers forage without a carcass", tiny.mind.do == "forage" and animals._prize(tiny).is_empty())
	animals._answer(tiny, main.me, 1.0)
	check("small scavengers evade large opponents", tiny.mind.do == "flee" and tiny.mind.prey == 0)
	var parent := animals.make("nestrobber", spot)
	parent.mind.mated = 100.0
	parent.mind.full = 90.0
	main.mod.objects.add("nest", spot, {"kind": parent.kind, "herd": 0, "eggs": 2})
	animals._think(parent, 0.5)
	check("Oviraptor broods", parent.mind.do == "brood" and parent.traits.get("pose") == 1)
	main.mod.objects.add("nest", spot, {"kind": "fernback", "herd": 3, "eggs": 3})
	check("neighbouring eggs stay in the nest", animals._prize(parent).is_empty())
	var browser := animals.make("longshade", spot)
	for id: int in main.island.things:
		var th: Dictionary = main.island.things[id]
		if th.kind == "tree":
			browser.position = th.pos + Vector2(10, 0)
			break
	var grass: float = main.mod.nature.at(browser.position)[2]
	animals._graze(browser, browser.position, 60.0)
	check("high browse leaves the grass", browser.mind.do == "browse" and main.mod.nature.at(browser.position)[2] == grass)
	_finish()

func defence() -> void:
	_start()
	var rex := animals.make("old_king", spot)
	var young := animals.make("old_king", spot, 0.1)
	var duckbill := animals.make("bellower", spot)
	check("young hunters avoid oversized prey", animals._prey_value(rex, duckbill) > 0.0 and animals._prey_value(young, duckbill) == 0.0)
	var healthy := animals._prey_value(rex, duckbill)
	duckbill.mind.limp = 0.5
	check("limping prey is vulnerable", animals._prey_value(rex, duckbill) > healthy)
	var bird := animals.make("skyrake", spot)
	bird.traits.alt = 1
	check("a bird aloft is out of reach", animals._prey_value(rex, bird) == 0.0)
	var armoured := animals.make("thornwall", spot + Vector2(30, 0))
	animals._strike(armoured, rex)
	check("the tail faces its target", armoured.ahead().dot(rex.position - armoured.position) < 0.0)
	var calf := animals.make("bellower", spot + Vector2(10, 0), 0.2)
	duckbill.mind.herd = 33
	calf.mind.herd = 33
	calf.mind.mother = rex.id
	animals._count_all()
	check("a juvenile rejoins its own herd after actor ids change", animals._parent(calf) == duckbill)
	_finish()
