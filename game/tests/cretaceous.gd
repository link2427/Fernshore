extends "res://tests/bot.gd"
# parts: models, host+join

## Live island scale and occlusion check. Run windowed with --bot=cretaceous:shore.
func shore() -> void:
	main.host_game("Rowan", 4242)
	main.mod.rules.choose("peaceful")
	main.clock = 0.44
	main.mod.sky.force({"rain": 0.0, "cloud": 0.15, "storm": 0.0})
	main.hud.hide()
	main.animals.refill = 9999.0
	main.animals.rng.seed = 158
	main.me.traits.look = Survivor.complete({"hair": 5, "frame": 3, "outfit": 1, "cloth": 8, "trim": 4, "pendant": 2})
	for a: Actor in main.actors.values():
		if not a.person(): main.drop_actor(a.id)
	var p: Vector2 = main.me.position
	for choice: Array in [["mirehorn", 9, -73, 0.52, 6.0], ["mirehorn", 31, 86, -0.14, 0.52], ["fernback", -101, 63, 0.32, 5.0], ["pbdb_96488", 175, 32, 2.42, 3.2]]:
		var a: Actor = main.animals.make(choice[0], p + Vector2(choice[1], choice[2]), choice[4])
		a.mind.wait = 999.0
		a.aim = choice[3]
		a.view = a.aim
	await wait(2.0)
	await shot("cretaceous_shore")
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()

## Build every registered animal. The guide and the island use the same cache.
func models() -> void:
	var bad := []
	var taxa := {}
	var clades := {}
	var estimated := 0
	for k: String in Species.ids:
		var s := Species.of(k)
		var data := DinoMesh.model(k)
		var shape: ArrayMesh = data.shape
		var box: AABB = data.bounds
		var valid: bool = box.is_finite() and box.has_volume() and data.proportions.is_finite()
		valid = valid and s.length_m > 0 and s.length_m < 50 and s.name in Fossils.ALL
		valid = valid and shape.surface_get_array_len(0) > 500 and data.shadow.surface_get_array_index_len(0) > 0
		valid = valid and k == Species.ids[Species.index[k]] and k in Species.pool(s.base)
		valid = valid and s.taxon not in taxa and s.country != "" and s.interval != ""
		if not valid: bad.append(k)
		taxa[s.taxon] = true
		clades[s.clade] = true
		if s.size_source != "Inferred": estimated += 1
		if taxa.size() % 32 == 0: await get_tree().process_frame
	check("all species have unique IDs and complete rigged geometry", bad.is_empty(), bad)
	check("catalogue coverage", taxa.size() == Fossils.ALL.size() and taxa.size() > 1200, taxa.size())
	check("all model groups represented", clades.size() >= 25, clades.size())
	check("sizes have sources", estimated > 750, estimated)
	check("bounded cache", DinoMesh.cache.size() <= DinoMesh.CACHE_LIMIT)
	for name_of: String in Species.FIRST:
		var k: String = Species.FIRST[name_of]
		var s := Species.of(k)
		var a := Actor.new()
		a.kind = k
		add_child(a)
		a._show(0.0)
		var f := a.figure
		check(name_of + " at scale", s.name == name_of and s.size_source != "Inferred" and is_equal_approx(f.bounds.size.z * f.proportions.z * f.unit, s.length_m))
		var head: Vector3 = a.shown.j[2 if Gait.TWO.has(f.rig) else 1]
		if s.has("flies"): a.art.position.y = -s.flies
		var projected := a.art.position + Actor.seen(f.at * head) * f.unit
		check(name_of + " can be identified at the head", a.animal_distance(projected) < 0.01)
		a.queue_free()
	await get_tree().process_frame
	get_tree().quit()

## Exercise the high byte of the species id together with the sign bit of the heading.
func host() -> void:
	main.host_game("Naturalist", 8617)
	calm()
	main.mod.rules.choose("peaceful")
	var k: String = Species.ids.back()
	var a: Actor = main.animals.make(k, main.me.position + Vector2(100, 0))
	a.aim = -PI / 2
	a.mind.wait = 999.0
	a.traits.name = "Juniper"
	check("late join", await until(func() -> bool: return main.players().size() == 2, 25.0))
	await wait(3.0)
	main.stop()
	Saves.erase(main.number)
	get_tree().quit()

func join() -> void:
	await wait(3.0)
	main.join_game("Tracker", "127.0.0.1")
	var k: String = Species.ids.back()
	check("high species index", Species.index[k] > 1023)
	check("sees animal and traits", await until(func() -> bool:
		for a: Actor in main.actors.values():
			if a.kind == k and a.traits.get("name") == "Juniper" and is_equal_approx(a.aim, -PI / 2): return true
		return false, 15.0))
	get_tree().quit()
