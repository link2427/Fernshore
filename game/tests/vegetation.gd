extends "res://tests/world3.gd"
# parts: groves

# Counts from 0.7 at 45e6949, including colonies and excluding pebbles and coral.
const SITES := {Vector2i(-43, -59): 4030, Vector2i(-74, 20): 1617, Vector2i(-195, -4): 3338,
	Vector2i(38, -13): 4192, Vector2i(32, 62): 1121, Vector2i(122, 138): 113}

func groves() -> void:
	var w := World3.new(4242)
	var forms := {}
	var counted := 0
	var mesh := Understory.stand()
	check("two triangles for each plant", mesh.surface_get_array_index_len(0) == Understory.COUNT * 6)
	for pic: String in ["understory", "understory_n", "strata", "strata_n"]:
		var tex: Texture2D = load("res://art/%s.png" % pic)
		var size := Vector2(2560, 2048) if pic.begins_with("understory") else Vector2(2112, 1056)
		check("atlas size " + pic, tex.get_size() == size, tex.get_size())
	for site: Vector2i in SITES:
		var stands := 0
		var current := Scenery.Undergrowth.new().grow(site, w.work(site), w)
		check("repeatable foliage at %s" % site, current == Scenery.Undergrowth.new().grow(site, w.work(site), w))
		for batch: Array in current:
			if batch[0] != "understory": continue
			var data: PackedFloat32Array = batch[1]
			stands += data.size() / Understory.STRIDE
			for i in range(8, data.size(), Understory.STRIDE):
				var model := floori(data[i] * Understory.FORMS)
				forms[model] = true
		check("at least twenty times as many plants at %s" % site, stands * Understory.COUNT >= SITES[site] * 20)
		counted += stands * Understory.COUNT
	check("varied forms in six chunks", forms.size() >= 260 and forms.keys().max() < 320, [forms.size(), counted])
	var complete := true
	for group: Array in Thing.CANOPY.values():
		for tree: String in group:
			var family := Art.family(tree)
			for name: String in [tree, Thing.CUT.get(family, family + "_cut")]:
				for suffix: String in ["", "_n", "_shadow"]: complete = complete and Art.has(name + suffix)
	check("living and bare tree pictures, normals and shadows", complete)
	for old: Island in [Island.new(4242), World.new(4242)]:
		var near := old.chunk_of(old.start)
		check("legacy seed %d" % old.sort, old.work(near).decor == old.work(near).decor)
	# Let Scenery collect the outstanding threaded texture requests before exit.
	await until(func() -> bool: return main.scenery.loading.is_empty())
	print("[groves] failures: ", fails)
	get_tree().quit()

## Use --bot=vegetation:edges to see the narrow sides of drops and the routes across them.
func edges() -> void:
	await wait(0.3)
	bare_world(4242)
	main.clock = 0.42
	main.hud.game.hide()
	var w: World3 = main.island
	for k: String in ["back", "side", "pass", "forest", "snow"]:
		var p := place(w, "plains" if k in ["back", "side", "pass"] else k, func(q: Vector2) -> bool:
			if k == "pass": return w.level(q) != w.level(q + Vector2(0, 70)) and absf(w.paths.get_noise_2dv(q)) < 0.04
			var way := Vector2.RIGHT if k == "side" else Vector2.DOWN
			return w.cliff(q + way * 36.0) == 2 and w.level(q) < w.level(q + way * 54.0))
		if p == Vector2.INF: continue
		print(k, " ", p)
		go(p)
		await wait(0.55)
		await shot("edge_" + k)
	done()
